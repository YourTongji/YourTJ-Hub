"""Trusted release preparation and approval controller; source code is a separate checkout."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time
from model import (CHANGELOG, FILES, ID, SHA, NOTES_FORMAT_VERSION, REPOSITORY, ReleaseError, require, digest, channels_for,
                   next_identity, validate_candidate, validate_approval, validate_note_text, validate_request_paths)
from github import GitHub, git, run
from collect import collect
from state import reservations, baselines, latest_receipt, record, successful_tag_receipt

ROOT = Path(__file__).resolve().parents[2]


def write_json(path, value):
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding='utf-8')


def candidate_path(candidate_id):
    require(isinstance(candidate_id, str) and ID.fullmatch(candidate_id), "Invalid candidate ID")
    # The pre-pipeline Harmony package is an archive, never an automatic publication request.
    directory = 'history' if candidate_id == 'mobile-1.0.18-36' else 'requests'
    return f"releases/{directory}/{candidate_id}"


def load_candidate(candidate_id, ref="HEAD", destination=None, draft=False):
    prefix = candidate_path(candidate_id)
    paths = git("ls-tree", "-r", "--name-only", ref, "--", prefix).splitlines()
    require(paths and all(p.rsplit("/", 1)[0] == prefix for p in paths), "Missing/invalid candidate tree")
    folder = Path(destination) if destination else ROOT / prefix
    # Only approved, regular blob files are materialized; never follow symlinks.
    names = {p.rsplit('/', 1)[1] for p in paths}
    require(names <= {'manifest.json', 'evidence.json', 'operators.zh-CN.md', CHANGELOG, *FILES.values()},
            'Unknown candidate files')
    require(not folder.is_symlink(), 'Candidate directory must not be a symlink')
    folder.mkdir(parents=True, exist_ok=True)
    require(all(p.name in names and p.is_file() and not p.is_symlink() for p in folder.iterdir()),
            'Materialization directory contains unreviewed or unsafe files')
    for path in paths:
        mode = git("ls-tree", ref, "--", path).split()[0]
        require(mode == "100644", "Candidate files must be regular non-executable blobs")
        # git() trims command output; approved blobs must retain every byte, including whitespace.
        (folder / path.rsplit("/", 1)[1]).write_bytes(subprocess.check_output(['git', 'show', f'{ref}:{path}']))
    manifest = json.loads((folder / "manifest.json").read_text(encoding='utf-8'))
    require(manifest["candidateId"] == candidate_id, "Directory/manifest identity mismatch")
    validate_candidate(manifest, folder, draft)
    evidence = json.loads((folder / "evidence.json").read_text(encoding='utf-8'))
    require(evidence.get("schemaVersion") == 1 and evidence.get("sourceSha") == manifest["sourceSha"],
            "Evidence/source mismatch")
    return manifest, folder


def source_sha(source):
    git("fetch", "origin", "main", "--tags")
    source = "origin/main" if source == "main" else source
    require(source == "origin/main" or SHA.fullmatch(source), "Source must be main or a full main-history SHA")
    sha = git("rev-parse", f"{source}^{{commit}}")
    git("merge-base", "--is-ancestor", sha, "origin/main")
    return sha


def trusted_request(pr, github):
    """A release-looking fork branch never owns a preparation slot or identity."""
    head = pr.get('head') or {}
    return (head.get('repo') or {}).get('full_name', '').lower() == github.repository.lower()


def open_request(github, product):
    for pr in github.pages("pulls?state=open&base=main"):
        if not trusted_request(pr, github):
            continue
        branch = pr["head"]["ref"]
        if branch.startswith(f"codex/release/{product}-"):
            return {"number": pr["number"], "url": pr["html_url"], "candidateId": branch.split("/")[-1]}
    return None


def plan(scope, bump, source, destination, github, apple=None, version=None, extend_candidate=None):
    if scope not in {'ios', 'mobile'}:
        destination = 'testflight'  # The iOS-only selector has no effect on Web/APK requests.
    channels = channels_for(scope, destination)
    product = "web" if scope == "web" else "mobile"
    pending = open_request(github, product)
    require(pending is None, f"An undecided {product} release request already exists: {pending}")
    original = None
    if extend_candidate:
        require(product == "mobile" and scope == "harmonyos",
                "Channel extension currently adds only the HarmonyOS channel")
        with tempfile.TemporaryDirectory() as temporary:
            original, _ = load_candidate(extend_candidate, "origin/main", Path(temporary))
        require(original["operation"] == "release" and original["rcRun"]
                and original["schemaVersion"] == 4,
                "Channel extension requires a completed schema-4 original release")
        receipts = [latest_receipt(github, original["candidateId"], channel)
                    for channel in original["channels"]]
        require(any(receipt and receipt.get("status", {}).get("state") == "success"
                    for receipt in receipts),
                "Channel extension requires a successfully published original release")
        require(not set(channels) & set(original["channels"]),
                "Channel extension must add only channels absent from the original release")
        require(not successful_tag_receipt(github, channels[0], original["tag"]),
                "This marketing version already has a successful receipt for the requested channel")
        require(version in {None, "", original["version"]},
                "Channel extension cannot change the original marketing version")
        source = original["sourceSha"]
    sha = source_sha(source)
    tags = reservations()
    identities = tags.copy()
    # Closed requests release the preparation slot but their version is not reused: a retained
    # branch may contain human edits or an uncertain attempt. Include all trusted identities.
    # REST head filtering requires an exact branch; a prefix query would miss reservations.
    for pr in github.pages("pulls?state=closed&base=main"):
        if not trusted_request(pr, github):
            continue
        branch = pr["head"]["ref"]
        match = re.fullmatch(r"codex/release/(web|mobile)-(\d+\.\d+\.\d+)(?:-([1-9]\d*))?", branch)
        if match:
            identities.append({"tag": ("v" if match[1] == "web" else "mobile-v") + match[2],
                         "buildNumber": int(match[3]) if match[3] else None})
    floor, floor_build = "1.0.0", 1
    if product == "mobile":
        pubspec = git("show", f"{sha}:apps/mobile/packages/forum_app/pubspec.yaml")
        match = re.search(r"(?m)^version:\s*(\d+\.\d+\.\d+)\+([1-9]\d*)\s*$", pubspec)
        require(match, "Mobile pubspec must define the version/build floor")
        floor, floor_build = match[1], int(match[2])
    next_version, number = next_identity(product, bump, identities, floor, floor_build)
    if original:
        require(original["sourceSha"] == sha, "Channel extension source differs from the original release")
        version = original["version"]
        tag = original["tag"]
        existing_release = {"candidateId": original["candidateId"]}
    else:
        tag = ("v" if product == "web" else "mobile-v") + (version or next_version)
        existing_release = None
    if version:
        from model import VERSION
        require(VERSION.fullmatch(version), 'Version must be X.Y.Z')
        prefix = 'v' if product == 'web' else 'mobile-v'
        if extend_candidate is None:
            require(not any(row['tag'] == prefix + version for row in tags), 'Final version tag already reserved')
            require(all(tuple(map(int, version.split('.'))) > tuple(map(int, row['tag'][len(prefix):].split('.')))
                        for row in tags if re.fullmatch(re.escape(prefix) + r'\d+\.\d+\.\d+', row['tag'])),
                    'Version must advance the final release namespace')
        require(product != 'mobile' or tuple(map(int, version.split('.'))) >= tuple(map(int, floor.split('.'))),
                'Version below source floor')
    else:
        version = next_version
    candidate_id = f"{product}-{version}" + (f"-{number}" if number else "")
    if product == 'web' and os.environ.get('GITHUB_RUN_ID'):
        candidate_id += '-' + os.environ['GITHUB_RUN_ID']
    return {"schemaVersion": 4, "candidateId": candidate_id, "sourceSha": sha, "rcRun": None,
            'displayBuild': None, 'iosBuildNumber': None,
            "product": product, "version": version, "tag": tag,
            "buildNumber": number, "channels": channels, "operation": "extend" if extend_candidate else "release",
            "existingRelease": existing_release,
            "baselines": baselines(github, channels, tags, apple), "notes": {c: FILES[c] for c in channels},
            "serverRequirement": None, "requiredDisclosures": []}


def prepare(manifest, github, folder):
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=False)
    request, evidence = collect(manifest, github)
    # Mandatory disclosures are explicit reviewed policy, never inferred from keyword matches
    # in patches. A change mentioning "enabled" cannot establish collection behavior.
    request["requiredDisclosures"] = manifest["requiredDisclosures"]
    write_json(folder / "manifest.json", manifest)
    write_json(folder / "evidence.json", evidence)
    for filename in [*manifest["notes"].values()] + (["operators.zh-CN.md"] if manifest["product"] == "web" else []):
        (folder / filename).write_text("[DRAFT: human review required — complete from evidence.json]\n", encoding='utf-8')
    if manifest["product"] == "mobile":
        if manifest["operation"] == "extend":
            seed_extended_notes(manifest, evidence, folder)
        else:
            write_json(folder / CHANGELOG, {"schemaVersion": 1, "notesFormatVersion": NOTES_FORMAT_VERSION, "version": manifest["version"],
                       **({'displayBuild': manifest['displayBuild']} if manifest.get('displayBuild') else {}),
                       "buildNumber": manifest["buildNumber"], "highlights": [], "breaking": [],
                       "requiredActions": [], "evidence": {}, "testflightNotes": []})
    return request


def seed_extended_notes(manifest, evidence, folder):
    """Reuse reviewed notes while adding only channels supported by shared mobile paths."""
    original_id = manifest["existingRelease"]["candidateId"]
    with tempfile.TemporaryDirectory() as temporary:
        original, original_folder = load_candidate(original_id, "origin/main", Path(temporary))
        changelog_text = (original_folder / CHANGELOG).read_text(encoding="utf-8")
        evidence_text = (original_folder / "evidence.json").read_text(encoding="utf-8")
    require(original["sourceSha"] == manifest["sourceSha"]
            and original["version"] == manifest["version"]
            and original["tag"] == manifest["tag"], "Original release identity changed")
    changelog = json.loads(changelog_text)
    original_evidence = json.loads(evidence_text)
    original_by_id = {item["id"]: item for item in original_evidence.get("evidence", [])
                      if isinstance(item, dict) and isinstance(item.get("id"), str)}
    new_by_id = {item["id"]: item for item in evidence.get("evidence", [])
                 if isinstance(item, dict) and isinstance(item.get("id"), str)}
    collected_ids = set(new_by_id)
    requested = set(manifest["channels"])
    retained_ids = set()
    retained_evidence = {}
    for group in ("highlights", "breaking", "requiredActions"):
        retained = []
        for entry in changelog.get(group, []):
            references = changelog.get("evidence", {}).get(entry["id"], [])
            shared_references = [
                reference for reference in references
                if original_by_id.get(reference) is not None
                and not all("/ios/" in path or "/android/" in path
                            for path in original_by_id[reference].get("paths", []))
            ]
            safe_for_channel = True
            try:
                validate_note_text(
                    f"{entry.get('title', '')}\n{entry.get('summary', '')}",
                    f"extension {entry['id']}", "harmony-apptest", draft=True)
            except ReleaseError:
                safe_for_channel = False
            if shared_references and safe_for_channel:
                entry["platforms"] = sorted(requested)
                retained.append(entry)
                retained_ids.add(entry["id"])
                retained_evidence[entry["id"]] = shared_references
        changelog[group] = retained
    changelog["evidence"] = retained_evidence
    changelog["testflightNotes"] = []
    for references in changelog.get("evidence", {}).values():
        for reference in references:
            item = original_by_id.get(reference)
            if item is None:
                continue
            if not all("/ios/" in path or "/android/" in path for path in item.get("paths", [])):
                new_by_id[reference] = dict(
                    item, channels=sorted(set(item.get("channels", [])) | requested))
    changelog["buildNumber"] = manifest["buildNumber"]
    changelog["version"] = manifest["version"]
    if manifest.get("displayBuild"):
        changelog["displayBuild"] = manifest["displayBuild"]
    else:
        changelog.pop("displayBuild", None)
    from notes import render_changelog, render_structured
    while True:
        rendered = render_changelog(changelog, "harmony-apptest")
        if not rendered or len(rendered) <= 1024:
            break
        for group in ("highlights", "breaking", "requiredActions"):
            if changelog[group]:
                removed = changelog[group].pop()
                retained_evidence.pop(removed["id"], None)
                break
        else:
            break
    changelog["evidence"] = retained_evidence
    referenced_ids = {reference for references in retained_evidence.values()
                      for reference in references}
    evidence["evidence"] = [item for item_id, item in new_by_id.items()
                            if item_id in collected_ids or item_id in referenced_ids]
    write_json(folder / CHANGELOG, changelog)
    write_json(folder / "evidence.json", evidence)
    render_structured(manifest, folder, replace=True)


def notes_banner(manifest, status):
    """Summarize the automated draft; incomplete notes stay blocked by candidate validation."""
    if manifest.get("operation") == "extend":
        return (f"Release notes: reused shared entries from `{manifest['existingRelease']['candidateId']}`. "
                "Platform-specific original entries were omitted; review the generated channel note before Confirm.")
    if status and status["status"] == "complete":
        return (f"Release notes: Oryn drafted every channel (attempt {len(status['attempts'])}). "
                "Review wording, kind and evidence before approval.")
    if status is None:
        reason, missing = "Automatic drafting was disabled or unavailable", list(manifest["notes"])
    else:
        reason = f"Oryn returned no usable draft after {len(status['attempts'])} attempt(s)" \
            if status["status"] == "failed" else f"Oryn's best draft after {len(status['attempts'])} attempt(s) is partial"
        missing = status["missing"]
        errors = [a["error"] for a in status["attempts"] if a.get("error")] + [status.get("stopped")]
        last = next((e for e in reversed(errors) if e), None)
        if last:
            reason += f" (last error: {last.replace('`', chr(39))})"
    return (f"> [!WARNING]\n> **Release notes incomplete.** {reason}. Missing: {', '.join(missing)}.\n"
            "> Complete changelog.json from evidence.json, then run `render-structured`. "
            "CI and every publisher refuse a channel without reviewed notes.")


def create_pr(manifest, folder, github, notes_status=None, cycle=None):
    candidate_id = manifest["candidateId"]
    pending = open_request(github, manifest["product"])
    if pending:
        require(pending["candidateId"] == candidate_id, "Another pending candidate owns this product's preparation slot")
        return pending
    base = github.api("git/ref/heads/main")["object"]["sha"]
    # Use Git Data APIs, never push a main branch or execute candidate-supplied scripts.
    tree_entries = []
    for path in sorted(Path(folder).iterdir()):
        require(path.name in {"manifest.json", "evidence.json", "operators.zh-CN.md", CHANGELOG, *FILES.values()} and path.is_file() and not path.is_symlink(), "Invalid prepared file")
        blob = github.api("git/blobs", method="POST", data={"content": path.read_text(encoding='utf-8'), "encoding": "utf-8"})
        tree_entries.append({"path": candidate_path(candidate_id) + "/" + path.name, "mode": "100644", "type": "blob", "sha": blob["sha"]})
    base_tree = github.api(f"git/commits/{base}")["tree"]["sha"]
    tree = github.api("git/trees", method="POST", data={"base_tree": base_tree, "tree": tree_entries})
    commit = github.api("git/commits", method="POST", data={"message": f"chore: prepare {candidate_id}", "tree": tree["sha"], "parents": [base]})
    branch = f"codex/release/{candidate_id}"
    existing = github.api(f"git/ref/heads/{branch}", missing=True)
    if existing:
        raise ReleaseError("Preparation branch already exists; inspect it before retrying (human edits are never overwritten)")
    github.api("git/refs", method="POST", data={"ref": f"refs/heads/{branch}", "sha": commit["sha"]})
    previews = "\n\n".join(f"### {channel}\n\n{(Path(folder) / filename).read_text(encoding='utf-8')}" for channel, filename in manifest["notes"].items())
    body = (f"Release request `{candidate_id}`\n\n{notes_banner(manifest, notes_status)}\n\nSource: `{manifest['sourceSha']}`\n\n"
            f"Targets: {', '.join(manifest['channels'])}\n\n"
            "Edit changelog.json with evidence refs from evidence.json, then run `python3 scripts/release/workflow.py render-structured --candidate ID` to derive separate platform files. Review TestFlight English, disclosures and server prerequisites. "
            + ("After the RC finishes and final notes are ready, run `python3 scripts/release/cli.py confirm --candidate " + candidate_id + " --apply`. Confirm seals this exact head and RC, merges this request and promotes original artifacts. It does not compile again.\n\n"
               if manifest['schemaVersion'] == 4 else
               "An eligible human must approve the final head before merge. The publisher independently verifies that GitHub review.\n\n") +
            f"Baselines:\n```json\n{json.dumps(manifest['baselines'], indent=2)}\n```\n\n{previews}\n\n"
            "Evidence and uncertainties: `evidence.json`. Source, targets and note edits invalidate the previous confirmation.")
    if cycle:
        body += (f"\n\nRelease tracking: #{cycle['issue']} · cycle `{cycle['id']}` · "
                 f"owner at preparation: @{cycle['owner']}.\n"
                 "The tracking issue owns device QA and channel follow-up; it is not release approval.")
    return github.api("pulls", method="POST", data={"title": f"chore: release {candidate_id}", "head": branch, "base": "main", "body": body})


def candidate_binding(manifest, folder, binding):
    return binding | {"sourceSha": manifest["sourceSha"],
                    "notesDigests": {name: hashlib.sha256((folder / name).read_bytes()).hexdigest() for name in manifest['notes'].values()},
                    "changelogDigest": hashlib.sha256((folder / CHANGELOG).read_bytes()).hexdigest()
                    if manifest['product'] == 'mobile' and manifest['schemaVersion'] >= 2 else None,
                    "evidenceDigest": hashlib.sha256((folder / 'evidence.json').read_bytes()).hexdigest()
                    if manifest['product'] == 'mobile' and manifest['schemaVersion'] >= 2 else None,
                    "contentDigest": digest({p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(folder.iterdir())}),
                    "controllerSha": git("rev-parse", "HEAD")}


def authorize(candidate_id, github, folder, require_merged=True):
    prs = github.pages(f"pulls?state=all&base=main&head={github.repository.split('/')[0]}:codex/release/{candidate_id}")
    prs = [p for p in prs if p.get("merged_at") or not require_merged]
    require(len(prs) == 1, "Expected exactly one reviewed Release PR; direct pushes cannot publish")
    pr = github.api(f"pulls/{prs[0]['number']}")
    require(pr["head"]["repo"]["full_name"].lower() == github.repository.lower(), "Release PR must belong to this repository")
    git("fetch", "origin", "main", f"refs/pull/{pr['number']}/head", "--tags")
    head = pr["head"]["sha"]
    manifest, folder = load_candidate(candidate_id, head, folder)
    paths = github.files(pr['number'], pr['changed_files'])
    if manifest['schemaVersion'] == 4:
        from confirmation import read_confirmation
        validate_request_paths(pr, paths, candidate_id, require_merged)
        snapshot = candidate_binding(manifest, folder, {})
        binding = read_confirmation(github, manifest, pr, snapshot['contentDigest'])
    else:
        reviews = github.pages(f"pulls/{pr['number']}/reviews")
        binding = validate_approval(pr, reviews, paths, candidate_id, github.maintainers(reviews), require_merged)
    git("merge-base", "--is-ancestor", manifest["sourceSha"], "origin/main")
    if require_merged:
        merge = pr["merge_commit_sha"]
        git("merge-base", "--is-ancestor", merge, "origin/main")
        require(not git("diff", "--name-only", head, merge, "--", candidate_path(candidate_id)), "Merged candidate differs from reviewed head")
    checks = github.pages(f"commits/{head}/check-runs", "check_runs")
    required = [c for c in checks if c["name"] == "ci-required" and c.get("app", {}).get("slug") == "github-actions"]
    require(required and max(required, key=lambda c: c["id"])["conclusion"] == "success", "Release PR needs successful ci-required on its final head")
    binding = candidate_binding(manifest, folder, binding | {'pr': pr['number']})
    dependency = manifest["serverRequirement"]
    if dependency:
        deployed = baselines(github, ["web"], reservations())["web"]["sourceSha"]
        git("merge-base", "--is-ancestor", dependency["sourceSha"], deployed)
    return manifest, binding


def verify_reservation(manifest, binding, github, existing=None):
    tag = manifest['tag']
    existing = existing or github.api(f'git/ref/tags/{tag}', missing=True)
    require(existing and existing['object']['type'] == 'tag', 'An approved annotated reservation is required')
    require(git('rev-parse', f'refs/tags/{tag}^{{commit}}') == manifest['sourceSha'], 'Existing tag has different source')
    annotation = github.api(f"git/tags/{existing['object']['sha']}")
    metadata = json.loads(annotation['message'])
    require(metadata.get('version') == manifest['version'], 'Tag version identity differs from approved request')
    if manifest['operation'] == 'extend':
        require(manifest['channels'] == ['harmony-apptest'],
                'Channel extension currently supports only HarmonyOS')
        require(metadata.get('candidateId') == manifest['existingRelease']['candidateId'],
                'Existing tag belongs to another original release')
        with tempfile.TemporaryDirectory() as temporary:
            original, _ = load_candidate(
                manifest['existingRelease']['candidateId'], 'origin/main', Path(temporary))
        require(original['operation'] == 'release' and original['schemaVersion'] == 4
                and original['sourceSha'] == manifest['sourceSha']
                and original['version'] == manifest['version']
                and original['tag'] == manifest['tag']
                and not set(original['channels']) & set(manifest['channels']),
                'Channel extension differs from the original release')
        receipts = [latest_receipt(github, original['candidateId'], channel)
                    for channel in original['channels']]
        require(any(receipt and receipt.get('status', {}).get('state') == 'success'
                    for receipt in receipts),
                'Channel extension requires a successfully published original release')
        require(not successful_tag_receipt(github, manifest['channels'][0], manifest['tag']),
                'This marketing version already has a successful receipt for the requested channel')
        return
    require(metadata.get('buildNumber') == manifest['buildNumber'],
            'Tag build identity differs from approved request')
    if manifest['operation'] != 'promote-ios':
        require(metadata.get('candidateId') == manifest['candidateId'] and metadata.get('contentDigest') == binding['contentDigest'],
                'Existing tag belongs to another approval identity')
    else:
        require(metadata.get('candidateId') == manifest['existingRelease']['candidateId'], 'Promotion tag does not belong to original request')


def reserve(manifest, binding, github):
    tag = manifest["tag"]
    existing = github.api(f"git/ref/tags/{tag}", missing=True)
    if existing:
        verify_reservation(manifest, binding, github, existing)
        return
    require(manifest["operation"] == "release",
            "Missing original immutable tag for promotion or channel extension")
    metadata = {"schema": 1, "version": manifest["version"], "buildNumber": manifest["buildNumber"],
                "candidateId": manifest["candidateId"], "contentDigest": binding["contentDigest"]}
    if manifest['schemaVersion'] >= 4:
        metadata.update({k: manifest[k] for k in ['displayBuild', 'iosBuildNumber']})
    annotated = github.api("git/tags", method="POST", data={"tag": tag, "message": json.dumps(metadata),
                            "object": manifest["sourceSha"], "type": "commit"})
    github.api("git/refs", method="POST", data={"ref": f"refs/tags/{tag}", "sha": annotated["sha"]})


def emit_outputs(manifest, binding):
    outputs = {"candidate": manifest["candidateId"], "sha": manifest["sourceSha"], "version": manifest["version"],
               "number": str(manifest["buildNumber"] or ""), "tag": manifest["tag"], "channels": json.dumps(manifest["channels"]),
               "approved_head": binding["approvedHead"], "binding": json.dumps(binding, separators=(",", ":")),
               "notes_digests": json.dumps(binding['notesDigests'], separators=(',', ':')),
               "changelog_digest": binding.get('changelogDigest') or '',
               "evidence_digest": binding.get('evidenceDigest') or '',
               "promotion": str(manifest["operation"] == "promote-ios" or bool(manifest.get('rcRun'))).lower()}
    outputs['display_build'] = manifest.get('displayBuild') or ''
    outputs['ios_number'] = manifest.get('iosBuildNumber') or str(manifest['buildNumber'] or '')
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"], "a") as out:
            for k, v in outputs.items():
                out.write(f"{k}={v}\n")
    return outputs
