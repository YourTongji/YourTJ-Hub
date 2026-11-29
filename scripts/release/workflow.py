#!/usr/bin/env python3
"""Internal trusted Actions commands. Use cli.py for the public interface."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from model import ID, FILES, require, validate_candidate, validate_approval, digest
from github import GitHub, git
from controller import (plan, prepare, create_pr, authorize, reserve, emit_outputs, write_json,
                        candidate_path, load_candidate, verify_reservation, notes_banner)
from state import reservations, baselines, latest_receipt, record
from notes import draft_notes, render, render_structured
from catalog import publish_catalog
from cycle_control import production_gate
from cycle_store import load as load_cycle
from cycle import current
from build_identity import reserve_number, reserve_display_id


def web_recovery_needs_build(github, manifest, details):
    """Repeat only a failed attempt that never saved or published its build."""
    build_run = details['buildRunId']
    artifacts = [item for item in github.pages(f'actions/runs/{build_run}/artifacts', key='artifacts')
                 if item.get('name') == 'web-' + manifest['tag']]
    if artifacts:
        require(len(artifacts) == 1 and artifacts[0].get('expired') is False,
                'Original web archives expired or are ambiguous; prepare a new release')
        return False
    require(not details.get('binarySha256'), 'Original web binary is missing; prepare a new release')
    original = github.api(f'actions/runs/{build_run}')
    require(original.get('status') == 'completed' and original.get('conclusion') in {'failure', 'cancelled', 'timed_out'},
            'Original web build has not failed; refuse another build')
    jobs = [job for job in github.pages(f'actions/runs/{build_run}/jobs?filter=all', key='jobs')
            if job.get('name', '').endswith('web / assets')]
    for job in jobs:
        uploads = [step for step in job.get('steps', []) if step.get('name') == 'Preserve original distribution archives']
        require(len(uploads) == 1 and uploads[0].get('conclusion') == 'skipped',
                'Original web archives were saved or upload is uncertain; prepare a new release')
    require(jobs, 'Original web build steps are unavailable; refuse another build')
    require(github.api('releases/tags/' + manifest['tag'], missing=True) is None,
            'Web release already exists; refuse another build')
    return True


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("command", choices=["prepare", "create-pr", "draft-notes", "render", "render-structured", "publish-catalog", "authorize", "reserve", "receipt", "validate-pr", "review-check", "discover", "start", "verify-apple", "verify-publication", "verify-deploy"])
    parser.add_argument("--candidate", default=os.environ.get("CANDIDATE"))
    parser.add_argument("--folder", type=Path, default=Path(".release-approved"))
    parser.add_argument("--pr", type=int)
    parser.add_argument("--apple-state", type=Path)
    parser.add_argument("--replace-structured", action="store_true")
    args = parser.parse_args()
    github = GitHub()
    if os.environ.get('RC_BUILD') == 'true':
        from rc import handle
        handle(args.command, github, args.candidate, args.folder)
        return
    if args.command == "publish-catalog":
        catalog = publish_catalog(github)
        print(json.dumps({"schemaVersion": catalog["schemaVersion"], "releaseCount": len(catalog["releases"])}))
        return
    if args.command == "render-structured":
        require(args.candidate, "Structured rendering requires --candidate")
        folder = Path(candidate_path(args.candidate))
        manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
        require(manifest.get("candidateId") == args.candidate and manifest.get("schemaVersion") in {2, 3, 4}
                and manifest.get("product") == "mobile",
                "Structured rendering applies to schema-2 mobile candidates")
        render_structured(manifest, folder, replace=args.replace_structured)
        return
    if args.command == "prepare":
        apple = json.loads(args.apple_state.read_text(encoding='utf-8')) if args.apple_state else None
        existing_id = os.environ.get("EXISTING_RELEASE")
        if existing_id:
            original, original_binding = authorize(existing_id, github, args.folder / "original")
            require(original['schemaVersion'] == 4 and original['rcRun'],
                    'New existing-build promotions require an original schema-4 RC; recover legacy requests through their original workflow')
            cycle = None if original['schemaVersion'] >= 3 else production_gate(
                github, original['sourceSha'], ['ios-app-store'], manifest=original,
                binding=original_binding, promotion=True)
            receipt = latest_receipt(github, existing_id, "ios-testflight")
            require(receipt and receipt["status"] and receipt["status"]["state"] == "success", "Promotion requires successful original TestFlight receipt")
            build_id = receipt["deployment"]["payload"]["details"]["buildId"]
            found = (apple or {}).get('validBuilds', {}).get(build_id)
            require(found and found['version'] == original['version']
                    and str(found['buildNumber']) == str(original.get('iosBuildNumber') or original['buildNumber']),
                    'Discover the exact valid original Apple build before promotion')
            manifest = original | {"candidateId": original["candidateId"] + f"-store-{os.environ['GITHUB_RUN_ID']}",
                         "operation": "promote-ios", "existingRelease": {"candidateId": existing_id, "buildId": build_id},
                         "channels": ["ios-app-store"], "notes": {"ios-app-store": FILES["ios-app-store"]},
                         "baselines": baselines(github, ["ios-app-store"], reservations(), apple), "requiredDisclosures": []}
            if manifest['schemaVersion'] == 3:
                manifest['rcRun'] = None
        else:
            source = os.environ.get('SOURCE', 'main')
            cycle = None
            manifest = plan(os.environ["SCOPE"], os.environ["BUMP"], source,
                            os.environ.get("IOS_DESTINATION", "testflight"), github, apple,
                            version=os.environ.get('VERSION') or None,
                            extend_candidate=os.environ.get('EXTEND_CANDIDATE') or None)
            if manifest['schemaVersion'] >= 4:
                manifest['displayBuild'] = reserve_display_id(github, manifest['sourceSha'], 'production')
                manifest['iosBuildNumber'] = manifest['displayBuild'] if any(c.startswith('ios-') for c in manifest['channels']) else None
            if manifest['product'] == 'mobile':
                # Planning has resolved symbolic main to the immutable application source.
                reserve_number(github, manifest['sourceSha'], manifest['version'], manifest['buildNumber'], 'production',
                               **({k: manifest[v] for k, v in [('display_build', 'displayBuild'), ('ios_build_number', 'iosBuildNumber')]}
                                  if manifest['schemaVersion'] >= 4 else {}))
        request = prepare(manifest, github, args.folder / "candidate")
        write_json(args.folder / "oryn-input.json", request)
        write_json(args.folder / 'cycle.json', {key: cycle[key] for key in ['id', 'issue', 'owner']} if cycle else None)
        with open(os.environ["GITHUB_OUTPUT"], "a") as out:
            out.write(f"candidate={manifest['candidateId']}\n")
        return
    if args.command == "draft-notes":
        folder = args.folder / "candidate"
        model_input = (args.folder / "oryn-input.json").resolve()
        output = (args.folder / "oryn-output.json").resolve()

        def run_oryn(timeout):
            # Let Oryn terminate its detached worker before the outer retry deadline.
            # Later attempts may have much less budget than the configured first attempt.
            env = {**os.environ, "ORYN_TASK_TIMEOUT_SECONDS": str(max(10, int(timeout) - 60))}
            subprocess.run(["bun", "script/release-notes.ts", str(model_input), str(output)],
                           cwd=".oryn-runtime", check=True, timeout=timeout, env=env)
        status = draft_notes(json.loads((folder / "manifest.json").read_text(encoding='utf-8')), folder,
                             model_input.read_bytes(), output, run_oryn,
                             attempts=int(os.environ.get("ORYN_NOTES_ATTEMPTS", "3")),
                             budget=float(os.environ.get("ORYN_NOTES_BUDGET_SECONDS", "2400")),
                             task_timeout=float(os.environ.get("ORYN_TASK_TIMEOUT_SECONDS", "1800")) + 60)
        write_json(args.folder / "notes-status.json", status)
        print(json.dumps(status, ensure_ascii=False))
        require(status["status"] == "complete", f"Oryn notes {status['status']}; missing: {', '.join(status['missing'])}")
        return
    if args.command == "render":
        folder = args.folder / "candidate"
        render(json.loads((folder / "manifest.json").read_text(encoding='utf-8')), folder,
               json.loads((args.folder / "oryn-output.json").read_text(encoding='utf-8')), (args.folder / "oryn-input.json").read_bytes())
        return
    if args.command == "create-pr":
        folder = args.folder / "candidate"
        status_path = args.folder / "notes-status.json"
        status = json.loads(status_path.read_text(encoding='utf-8')) if status_path.is_file() else None
        manifest = json.loads((folder / "manifest.json").read_text(encoding='utf-8'))
        cycle = json.loads((args.folder / 'cycle.json').read_text(encoding='utf-8'))
        result = create_pr(manifest, folder, github, status, cycle=cycle)
        print(json.dumps(result))
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as out:
            out.write(f"Release request: {result.get('html_url', result.get('url'))}\n\n{notes_banner(manifest, status)}\n\n"
                      "Human review is required before publishing.\n")
        return
    if args.command == "discover":
        event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text(encoding='utf-8'))
        head = os.environ["GITHUB_SHA"]
        paths = git("diff", "--name-only", "--no-renames", event["before"], head, "--", "releases/requests/").splitlines()
        ids = sorted({p.split("/")[2] for p in paths})
        require(len(ids) <= 1, "Publish one candidate per release-data merge")
        with open(os.environ["GITHUB_OUTPUT"], "a") as out:
            out.write("candidate=" + (ids[0] if ids else "") + "\n")
        return
    if args.command in {"review-check", "validate-pr"}:
        event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text(encoding='utf-8'))
        pr_number = args.pr or event.get("pull_request", {}).get("number")
        if args.command == "validate-pr":
            # Read-only PR CI; actual authorization comes from the trusted target controller.
            pr = event.get('pull_request')
            if pr:
                sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'ci'))
                from select_inputs import pr_base
                base = pr_base(pr['base']['sha'], pr['head']['sha'])
            paths = (git('diff', '--name-only', '--no-renames',
                         base + '...' + pr['head']['sha'], '--') if pr else
                     git('diff', '--name-only', '--no-renames', 'HEAD^', 'HEAD', '--')).splitlines()
            ids = {p.split("/")[2] for p in paths if p.startswith("releases/requests/") and len(p.split("/")) > 3}
            for candidate_id in ids:
                if pr:
                    # A queued check's synthetic merge can contain newer main code.
                    # Validate the proposed candidate bytes and branch diff directly.
                    with tempfile.TemporaryDirectory() as temporary:
                        load_candidate(candidate_id, pr['head']['sha'], Path(temporary))
                else:
                    folder = Path(candidate_path(candidate_id))
                    validate_candidate(json.loads((folder / "manifest.json").read_text(encoding='utf-8')), folder)
            if pr_number and event["pull_request"]["head"]["ref"].startswith("codex/release/"):
                require(len(ids) == 1 and all(p.startswith(candidate_path(next(iter(ids))) + "/") for p in paths), "Release PR includes unrelated changes")
            return
        require(pr_number, "Review check requires a PR")
        pr = github.api(f"pulls/{pr_number}")
        paths = github.files(pr_number, pr["changed_files"])
        ids = {p.split("/")[2] for p in paths if p.startswith("releases/requests/") and len(p.split("/")) > 3}
        conclusion, summary = "success", "No release request changes; approval gate does not apply."
        try:
            if ids:
                require(len(ids) == 1, "One release request per PR")
                candidate_id = next(iter(ids))
                git('fetch', 'origin', f"refs/pull/{pr_number}/head", '--tags')
                with tempfile.TemporaryDirectory() as temp:
                    manifest, folder = load_candidate(candidate_id, pr['head']['sha'], Path(temp), draft=True)
                    if manifest['schemaVersion'] == 4:
                        from confirmation import read_confirmation
                        from controller import candidate_binding
                        from model import validate_request_paths
                        validate_request_paths(pr, paths, candidate_id, False)
                        validate_candidate(manifest, folder)
                        snapshot = candidate_binding(manifest, folder, {})
                        read_confirmation(github, manifest, pr, snapshot['contentDigest'])
                        summary = 'Operator Confirm sealed this exact RC and release-note head.'
                    else:
                        reviews = github.pages(f"pulls/{pr_number}/reviews")
                        validate_approval(pr, reviews, paths, candidate_id, github.maintainers(reviews), False)
                        summary = "An eligible human approved the current release request head."
        except ValueError as error:
            conclusion, summary = "failure", str(error)
        github.api("check-runs", method="POST", data={"name": "release-authorized", "head_sha": pr["head"]["sha"],
                   "status": "completed", "conclusion": conclusion, "output": {"title": "Release authorization", "summary": summary}})
        return
    manifest, binding = authorize(args.candidate, github, args.folder)
    # Receipts must still record failures after a cancellation/timeout. Every
    # external publication path independently rechecks the cycle before acting.
    cycle = None
    if manifest['schemaVersion'] >= 3:
        from build_identity import verify_production_number
        verify_production_number(github, manifest)
        if args.command != 'receipt' and manifest['operation'] == 'release' and not manifest['rcRun']:
            require(not github.pages('git/matching-refs/tags/rc-' + manifest['candidateId'] + '-'),
                    'An RC already owns this build identity; select its successful run before formal publication')
    elif args.command != 'receipt':
        cycle = production_gate(github, manifest['sourceSha'], manifest['channels'], manifest=manifest, binding=binding)
    if args.command == "authorize":
        if manifest.get('rcRun'):
            from rc import read_record, reusable
            rc_record = read_record(github, manifest['rcRun'], manifest)
            for channel in manifest['channels']:
                reusable(rc_record, channel)
        if os.environ.get('INITIAL_PUBLICATION') == 'true':
            for channel in manifest['channels']:
                require(latest_receipt(github, args.candidate, channel) is None,
                        'Publication already started; use Recover for the original artifacts')
        selected = os.environ.get('REQUESTED_CHANNEL', '')
        require(not selected or (selected.removesuffix('-alias') if selected == 'android-alias' else selected)
                in manifest['channels'], 'Requested channel is outside the approved request')
        emit_outputs(manifest, binding)
        if os.environ.get('GITHUB_OUTPUT'):
            with open(os.environ['GITHUB_OUTPUT'], 'a') as out:
                out.write(f"cycle={cycle['id'] if cycle else ''}\n")
                out.write(f"content_digest={binding['contentDigest']}\n")
    elif args.command in {'verify-publication', 'verify-deploy'}:
        # Run again after a potentially long native build: revoked reviews, changed notes or
        # a moved reservation must stop the next external publication operation.
        verify_reservation(manifest, binding, github)
        if args.command == 'verify-deploy':
            receipt = latest_receipt(github, args.candidate, 'web')
            require(receipt and manifest['channels'] == ['web'], 'No approved web image receipt')
            payload = receipt['deployment']['payload']
            require(payload['binding']['contentDigest'] == binding['contentDigest'], 'Image belongs to different approved content')
            details = payload['details']
            require(os.environ['IMAGE_REF'] == details['image'] and os.environ['BINARY_SHA'] == details['binarySha256']
                    and os.environ['SOURCE_SHA'] == manifest['sourceSha'] and os.environ['VERSION'] == manifest['version'],
                    'Deployment inputs differ from the approved image/binary identity')
    elif args.command == 'verify-apple':
        require(args.apple_state, 'Authenticated current Apple state is required')
        apple = json.loads(args.apple_state.read_text(encoding='utf-8'))
        for channel in json.loads(os.environ['APPLE_CHANNELS']):
            require(channel in manifest['channels'], 'Unapproved Apple channel')
            live = baselines(github, [channel], reservations(), apple)[channel]
            # A previous uncertain attempt may already have distributed this exact candidate.
            same = live.get('tag') == manifest['tag'] and live.get('sourceSha') == manifest['sourceSha']
            require(same or all(live.get(k) == manifest['baselines'][channel].get(k) for k in ('tag', 'sourceSha', 'buildId')),
                    'Apple distribution advanced while awaiting review; refresh the request')
    elif args.command == "reserve":
        # Reconcile baselines immediately before the first public side effect. A same-candidate
        # completed channel is a retry, not a new baseline. Apple is discovered in its publisher.
        for channel in [c for c in manifest["channels"] if not c.startswith("ios-")]:
            prior = latest_receipt(github, args.candidate, channel)
            if prior is None:
                live = baselines(github, [channel], reservations())[channel]
                require(all(live.get(k) == manifest["baselines"][channel].get(k) for k in ("tag", "sourceSha")), "Distribution advanced while awaiting review; refresh the request")
        reserve(manifest, binding, github)
    elif args.command == "start":
        channel = os.environ["CHANNEL"]
        require(channel in manifest["channels"], "Channel is outside the approved request")
        if not channel.startswith('ios-'):
            # Reserve can precede the platform queue. Recheck inside the publisher lock as well,
            # including recovery, so an older candidate cannot overwrite a newer distribution.
            live = baselines(github, [channel], reservations())[channel]
            same = live.get('tag') == manifest['tag'] and live.get('sourceSha') == manifest['sourceSha']
            require(same or all(live.get(k) == manifest['baselines'][channel].get(k) for k in ('tag', 'sourceSha')),
                    'Distribution advanced while queued; prepare a refreshed request')
        prior = latest_receipt(github, args.candidate, channel)
        recover = os.environ.get("RECOVER") == "true"
        if prior:
            require(recover, "Execution already started; use Recover to reuse its original artifacts")
            previous = prior["deployment"]["payload"]
            require(previous["binding"]["contentDigest"] == binding["contentDigest"], "Recovery approval/content changed")
            build_run = previous.get('details', {}).get('buildRunId')
            require(build_run, 'Original build receipt is missing buildRunId; reconcile before recovery')
        else:
            require(not recover or manifest["operation"] == "promote-ios", "No original build receipt for recovery")
            build_run = os.environ["GITHUB_RUN_ID"]
        prior_details = prior["deployment"]["payload"]["details"] if prior else {}
        build_required = not recover and manifest['operation'] != 'promote-ios'
        reuse_rc = manifest.get('rcRun') and manifest['operation'] in {'release', 'extend'}
        if reuse_rc:
            from rc import read_record, reusable
            selected = reusable(read_record(github, manifest['rcRun'], manifest), channel)
            prior_details = selected | prior_details
            build_run = selected['buildRunId']
            build_required = False
        if channel == 'web' and recover and not prior_details.get('image'):
            build_required = web_recovery_needs_build(github, manifest, prior_details)
            if build_required:
                build_run = os.environ['GITHUB_RUN_ID']
        if channel == 'harmony-apptest':
            prior_details.setdefault('receiptRunId', prior_details.get('runId', build_run))
        record(github, manifest, binding, channel, "in_progress", prior_details | {
            "buildRunId": build_run, "runId": os.environ["GITHUB_RUN_ID"], "availability": "executing",
            "cycleId": cycle['id'] if cycle else None})
        with open(os.environ["GITHUB_OUTPUT"], "a") as out:
            out.write('build_required=' + str(build_required).lower() + '\n')
            out.write('reuse_rc=' + str(bool(reuse_rc)).lower() + '\n')
            out.write("binary=" + str(prior_details.get("binarySha256", "")) + "\n")
            out.write("image=" + str(prior_details.get("image", "")) + "\n")
            out.write(f"build_run_id={build_run}\n")
            out.write(f"receipt_run_id={prior_details.get('receiptRunId', prior_details.get('runId', build_run))}\n")
            out.write(f"app_sha256={prior_details.get('appSha256', '')}\n")
            existing_build = manifest['existingRelease'] or {}
            out.write(f"existing_build_id={existing_build.get('buildId', prior_details.get('buildId', ''))}\n")
    elif args.command == "receipt":
        channel = os.environ["CHANNEL"]
        details_file = Path(os.environ.get("RECEIPT_DETAILS", ".release-result.json"))
        details = json.loads(details_file.read_text(encoding='utf-8')) if details_file.exists() else {}
        details = details.get(channel, {}) if set(details).intersection(FILES) else details
        previous = latest_receipt(github, args.candidate, channel)
        require(previous, "Cannot finish an execution that never started")
        require(previous['deployment']['payload'].get('binding', {}).get('contentDigest') == binding['contentDigest'],
                'Receipt approval/content changed')
        details = previous["deployment"]["payload"]["details"] | {k: v for k, v in details.items() if v != ""}
        details.update({"runId": os.environ["GITHUB_RUN_ID"], "attempt": os.environ["GITHUB_RUN_ATTEMPT"]})
        record(github, manifest, binding, channel, os.environ["RELEASE_STATE"], details)


if __name__ == "__main__":
    main()
