"""Versioned release protocol. No credentials, GitHub calls or publication here."""
import hashlib
import json
import re
from pathlib import Path

SCHEMA = 4
NOTES_FORMAT_VERSION = 2
REPOSITORY = "YourTongji/YourTJ-Hub"
FILES = {"web": "web.zh-CN.md", "android": "android.zh-CN.md",
         "ios-app-store": "ios.zh-Hans.txt", "ios-testflight": "testflight.en-US.txt",
         "harmony-apptest": "harmony.zh-CN.md"}
CHANGELOG = "changelog.json"
SHA = re.compile(r"[0-9a-f]{40}")
ID = re.compile(r"(?:web|mobile)-[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9]+)?(?:-store-[0-9]+)?")
VERSION = re.compile(r"(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)")
MAX_BUILD = 2099996000
# ReleaseNoteVersion.parse rejects a release with more entries in any group.
MAX_CHANGELOG_GROUP = 100


def _product_token(body):
    """Match a product token beside Chinese or punctuation, not inside a longer Latin word."""
    return re.compile(rf"(?<![A-Za-z0-9])(?:{body})(?![A-Za-z0-9])", re.IGNORECASE)


# Closed sets. iOS channels reject Android product tokens; Android rejects Apple/iOS product tokens.
_ANDROID_PRODUCT_TOKENS = (
    ("Android", _product_token("Android")),
    ("安卓", re.compile("安卓")),
    ("APK", _product_token("APKs?")),
)
_APPLE_PRODUCT_TOKENS = (
    ("iOS", _product_token("iOS")),
    ("iPhone", _product_token("iPhones?")),
    ("iPadOS", _product_token("iPadOS")),
    ("iPad", _product_token("iPads?")),
    ("App Store", _product_token(r"App\s*Store")),
    ("TestFlight", _product_token("TestFlight")),
    ("苹果", re.compile("苹果")),
)
# Exact merged text that already names the other platform. Catalog reload, recovery and
# publishers revalidate these bytes; rewriting them would change the approved content digest.
# The historical candidate, channel and filename must also match. Copying even
# these complete bytes into another candidate does not inherit the exception.
_FROZEN_OPPOSITE_PLATFORM_NOTES = {
    # releases/requests/mobile-1.0.17-33/ios.zh-Hans.txt
    ('mobile-1.0.17-33', 'ios-app-store', 'ios.zh-Hans.txt'): "d0d084fd441177eea1acc4b5a4b249d32265921d89383abd5c14e78582d895df",
    # releases/requests/mobile-1.0.16-17/testflight.en-US.txt
    ('mobile-1.0.16-17', 'ios-testflight', 'testflight.en-US.txt'): "1139da8cd08105cdaa140125be0ed6ee975059fffa4fe51b5ce6c72c715c4b4d",
}
_FROZEN_OPPOSITE_PLATFORM_CHANGELOGS = frozenset({
    # releases/requests/mobile-1.0.17-33/changelog.json (pr-1247 lists ios and says Android)
    ('mobile-1.0.17-33', "736e68726526c521437dd2809298d71b97ced3d790cdb5ee50eeceb13a3062cf"),
})


class ReleaseError(ValueError):
    """An invariant or prerequisite failed; callers must not infer permission."""


def require(condition, message):
    if not condition:
        raise ReleaseError(message)


def digest(value):
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":"),
                                     ensure_ascii=False).encode()).hexdigest()


def channels_for(scope, destination="testflight"):
    require(scope in {"web", "android", "ios", "harmonyos", "mobile"}, "Unknown release scope")
    require(destination in {"testflight", "app-store"}, "Unknown iOS destination")
    require(scope in {"ios", "mobile"} or destination == "testflight", "iOS destination requires an iOS scope")
    channels = ["web"] if scope == "web" else (["android"] if scope in {"android", "mobile"} else [])
    if scope in {"ios", "mobile"}:
        channels += ["ios-testflight"]
        if destination == "app-store":
            channels += ["ios-app-store"]
    if scope in {"harmonyos", "mobile"}:
        channels += ["harmony-apptest"]
    return channels


def next_identity(product, bump, reservations, floor="1.0.0", floor_build=1):
    require(product in {"web", "mobile"} and bump in {"patch", "minor", "major"}, "Invalid version request")
    prefix = "v" if product == "web" else "mobile-v"
    versions, numbers = [(0, 0, 0) if product == "web" else tuple(map(int, floor.split(".")))], [floor_build]
    for item in reservations:
        if product == 'mobile' and re.fullmatch(r'mobile-build-[1-9]\d*', item['tag']):
            require(type(item.get('buildNumber')) is int and 0 < item['buildNumber'] <= MAX_BUILD,
                    'Invalid automatic build reservation')
            numbers.append(item['buildNumber'])
            continue
        if not item["tag"].startswith(prefix):
            continue
        version = item["tag"][len(prefix):]
        if not VERSION.fullmatch(version):
            continue
        versions.append(tuple(map(int, version.split("."))))
        if product == "mobile":
            require(type(item.get("buildNumber")) is int and 0 < item["buildNumber"] <= MAX_BUILD,
                    f"Unknown build number for {item['tag']}; reconcile its immutable tag first")
            numbers.append(item["buildNumber"])
    version = list(max(versions))
    position = {"major": 0, "minor": 1, "patch": 2}[bump]
    version[position] += 1
    version[position + 1:] = [0] * (2 - position)
    number = max(numbers) + 1 if product == "mobile" else None
    require(number is None or number <= MAX_BUILD, "Mobile build-number space exhausted")
    return ".".join(map(str, version)), number


def read_note(folder, name, channel, draft=False, *, candidate_id=None):
    path = Path(folder) / name
    require(path.is_file() and not path.is_symlink(), f"Missing or symlinked note: {name}")
    text = path.read_text(encoding="utf-8").strip()
    return validate_note_text(text, name, channel, draft, candidate_id=candidate_id)


def _opposite_platform_token(platform, text):
    """Token from the other mobile platform, or None for web, operators and same-platform words."""
    if platform == "android":
        patterns = _APPLE_PRODUCT_TOKENS
    elif isinstance(platform, str) and platform.startswith("ios"):
        patterns = _ANDROID_PRODUCT_TOKENS
    elif platform == "harmony-apptest":
        patterns = _ANDROID_PRODUCT_TOKENS + _APPLE_PRODUCT_TOKENS
    else:
        return None
    return next((label for label, pattern in patterns if pattern.search(text)), None)


def validate_note_text(text, name, channel, draft=False, *, candidate_id=None):
    """Shared shape and store-channel isolation rules for candidate validation and publishers."""
    require(text and "\x00" not in text and len(text) <= (1024 if channel == "harmony-apptest" else 4000 if channel.startswith("ios-") else 16000),
            f"Empty or oversized note: {name}")
    require(draft or "[DRAFT:" not in text, f"Unfinished draft: {name}")
    if channel.startswith("ios-"):
        require(not re.search(r"(?m)^\s{0,3}(?:#{1,6}\s|```)|\[[^\]]+\]\(|<[^>]+>", text),
                f"Apple notes must be plain text: {name}")
    token = _opposite_platform_token(channel, text)
    require(token is None or _FROZEN_OPPOSITE_PLATFORM_NOTES.get((candidate_id, channel, name)) == hashlib.sha256(text.encode("utf-8")).hexdigest(),
            f"{channel} note {name} mentions {token}")
    return text


def validate_candidate(manifest, folder, draft=False):
    require(isinstance(manifest, dict), 'Manifest must be an object')
    required = {"schemaVersion", "candidateId", "sourceSha", "product", "version", "tag", "buildNumber",
                "channels", "operation", "existingRelease", "baselines", "notes", "serverRequirement", "requiredDisclosures"}
    if manifest.get('schemaVersion') in {3, 4}:
        required.add('rcRun')
    if manifest.get('schemaVersion') == 4:
        required.add('displayBuild')
        required.add('iosBuildNumber')
    require(isinstance(manifest, dict) and set(manifest) == required, "Unexpected or missing manifest fields")
    require(manifest["schemaVersion"] in {1, 2, 3, 4}, "Unsupported manifest schema")
    if manifest['schemaVersion'] >= 3:
        require(manifest['rcRun'] is None or isinstance(manifest['rcRun'], str) and manifest['rcRun'].isdigit(),
                'rcRun must be null or an explicit Actions run ID')
    if manifest['schemaVersion'] == 4:
        from datetime import datetime
        value = manifest['displayBuild']
        require(isinstance(value, str) and re.fullmatch(r'[0-9]{12}', value)
                and int(value[-4:]) > 0, 'Invalid date/daily build ID')
        try:
            datetime.strptime(value[:8], '%Y%m%d')
        except ValueError:
            require(False, 'Invalid build ID calendar date')
        ios_number = manifest['iosBuildNumber']
        require((isinstance(ios_number, str) and re.fullmatch(r'[1-9][0-9]{0,17}', ios_number))
                if any(c.startswith('ios-') for c in manifest['channels']) else ios_number is None,
                'Invalid native iOS build number')
        require(draft or manifest['rcRun'] is not None, 'A completed production RC is required before confirmation')
    legacy_candidate = manifest["schemaVersion"] == 1
    require(isinstance(manifest["candidateId"], str) and ID.fullmatch(manifest["candidateId"]), "Invalid candidate ID")
    require(isinstance(manifest["sourceSha"], str) and SHA.fullmatch(manifest["sourceSha"]), "Source must be a full commit SHA")
    product, version, channels = manifest["product"], manifest["version"], manifest["channels"]
    require(product in {"web", "mobile"} and isinstance(version, str) and VERSION.fullmatch(version), "Invalid product/version")
    require(manifest["tag"] == ("v" if product == "web" else "mobile-v") + version, "Tag/version namespace mismatch")
    number = manifest["buildNumber"]
    require(number is None if product == "web" else type(number) is int and 0 < number <= MAX_BUILD, "Invalid build number")
    require(isinstance(channels, list) and channels and len(channels) == len(set(channels))
            and set(channels) <= FILES.keys(), "Invalid channels")
    require(channels == ["web"] if product == "web" else "web" not in channels, "Channel/product mismatch")
    stem = f"{product}-{version}" + (f"-{number}" if product == "mobile" else "")
    release_id = manifest['candidateId'] == stem or (manifest['schemaVersion'] >= 3 and product == 'web'
                  and re.fullmatch(re.escape(stem) + r'-[1-9]\d*', manifest['candidateId']))
    require(release_id if manifest["operation"] in {"release", "extend"} else
            manifest["candidateId"].startswith(stem + "-store-"), "Candidate ID does not match release identity")
    require(manifest["operation"] in {"release", "promote-ios", "extend"}, "Invalid operation")
    existing = manifest["existingRelease"]
    if manifest["operation"] == "promote-ios":
        require(channels == ["ios-app-store"] and isinstance(existing, dict)
                and set(existing) == {"candidateId", "buildId"}
                and ID.fullmatch(existing["candidateId"]) and re.fullmatch(r"[A-Za-z0-9-]+", existing["buildId"]),
                "Promotion requires an exact existing Apple build and only App Store")
    elif manifest["operation"] == "extend":
        require(isinstance(existing, dict) and set(existing) == {"candidateId"}
                and ID.fullmatch(existing["candidateId"])
                and existing["candidateId"] != manifest["candidateId"],
                "Channel extension requires the original release candidate")
    else:
        require(existing is None, "New release cannot replace an existing build")
    require(isinstance(manifest["baselines"], dict) and set(manifest["baselines"]) == set(channels), "Baseline/channel mismatch")
    for channel, baseline in manifest["baselines"].items():
        require(isinstance(baseline, dict) and set(baseline) <= {"tag", "sourceSha", "buildId", "state", "deploymentId"}
                and {"tag", "sourceSha"} <= set(baseline), f"Invalid baseline: {channel}")
        require((baseline["tag"] is None and baseline["sourceSha"] is None)
                or (isinstance(baseline["sourceSha"], str) and SHA.fullmatch(baseline["sourceSha"])
                    and isinstance(baseline["tag"], str) and re.fullmatch(r"(?:mobile-)?v\d+\.\d+\.\d+", baseline["tag"])),
                f"Unresolved baseline: {channel}")
    require(manifest["notes"] == {c: FILES[c] for c in channels}, "Each channel requires its own canonical note file")
    contents = {c: read_note(folder, name, c, draft, candidate_id=manifest['candidateId']) for c, name in manifest["notes"].items()}
    changelog_digest = None
    changelog = None
    if product == "mobile" and not legacy_candidate:
        changelog_path = Path(folder) / CHANGELOG
        require(changelog_path.is_file() and not changelog_path.is_symlink(), "Missing mobile changelog.json")
        changelog_raw = changelog_path.read_bytes()
        changelog_digest = hashlib.sha256(changelog_raw).hexdigest()
        changelog = json.loads(changelog_raw)
        if manifest['schemaVersion'] >= 4:
            require(changelog.get('displayBuild') == manifest['displayBuild'], 'Changelog display build differs from the RC')
        validate_changelog(changelog, version, number, channels, draft=draft,
                           enforce_platform_isolation=(manifest['candidateId'], changelog_digest) not in _FROZEN_OPPOSITE_PLATFORM_CHANGELOGS)
        evidence_path = Path(folder) / "evidence.json"
        require(evidence_path.is_file() and not evidence_path.is_symlink(), "Missing mobile evidence.json")
        evidence_raw = evidence_path.read_bytes()
        evidence_digest = hashlib.sha256(evidence_raw).hexdigest()
        evidence_record = json.loads(evidence_raw)
        require(evidence_record.get("schemaVersion") == 1 and evidence_record.get("sourceSha") == manifest["sourceSha"],
                "Evidence/source mismatch")
        evidence_items = {item.get("id"): item for item in evidence_record.get("evidence", [])
                          if isinstance(item, dict) and isinstance(item.get("id"), str)}
        for entry_id, references in changelog["evidence"].items():
            entry = next((e for group in ("highlights", "breaking", "requiredActions")
                          for e in changelog[group] if e["id"] == entry_id), None)
            testflight_note = next((item for item in changelog["testflightNotes"]
                                    if item["id"] == entry_id), None)
            evidence_platforms = set()
            for reference in references:
                item = evidence_items.get(reference)
                require(item is not None, f"Unknown evidence {reference} for changelog entry {entry_id}")
                evidence_platforms.update(p for c in item.get("channels", [])
                                          for p in ({"ios", c} if c.startswith("ios-") else {c}))
            if entry is not None:
                require(set(entry["platforms"]) <= evidence_platforms,
                        f"Evidence does not support every changelog platform for {entry_id}")
            if testflight_note is not None:
                require("ios-testflight" in evidence_platforms,
                        f"Evidence does not support TestFlight note {entry_id}")
        for item in changelog["testflightNotes"]:
            require(item["id"] in changelog["evidence"]
                    and set(item["evidenceIds"]) <= set(changelog["evidence"][item["id"]]),
                    f"TestFlight note {item['id']} must reference the same reviewed changelog evidence")
        if not draft:
            for channel in channels:
                require(render_changelog(changelog, channel).strip(),
                        f"{channel} has no reviewed changelog entry; users must not receive an update without notes")
            if "harmony-apptest" in channels:
                require(contents["harmony-apptest"].strip() == render_changelog(changelog, "harmony-apptest").strip(),
                        "Harmony notes differ from the reviewed structured changelog; render them again")
            expected_android = render_changelog(changelog, "android")
            expected_ios = render_changelog(changelog, "ios-app-store")
            expected_testflight = render_changelog(changelog, "ios-testflight")
            if "android" in channels:
                require(contents["android"].strip() == expected_android.strip(),
                        "Android notes differ from the reviewed structured changelog; render them again")
            if "ios-app-store" in channels:
                require(contents["ios-app-store"].strip() == expected_ios.strip(),
                        "App Store notes differ from the reviewed structured changelog; render them again")
            if "ios-testflight" in channels:
                require(contents["ios-testflight"].strip() == expected_testflight.strip(),
                        "TestFlight notes differ from the reviewed structured changelog; render them again")
    else:
        evidence_digest = None
    if product == "web":
        contents["operators"] = read_note(folder, "operators.zh-CN.md", "operators", draft)
    dependency = manifest["serverRequirement"]
    require(dependency is None or (isinstance(dependency, dict) and set(dependency) == {"sourceSha", "reason"}
                                  and SHA.fullmatch(dependency["sourceSha"]) and dependency["reason"].strip()),
            "Server dependency must identify a deployed source SHA and reason")
    require(isinstance(manifest["requiredDisclosures"], list), "Invalid disclosures")
    for disclosure in manifest["requiredDisclosures"]:
        require(isinstance(disclosure, dict) and set(disclosure) == {"id", "channels", "text"}
                and isinstance(disclosure["id"], str) and disclosure["id"]
                and isinstance(disclosure["text"], str) and disclosure["text"]
                and disclosure["channels"] and set(disclosure["channels"]) <= set(channels), "Invalid disclosure")
        if not draft:
            for channel in disclosure["channels"]:
                require(disclosure["text"] in contents[channel], f"Missing disclosure {disclosure['id']} in {channel}")
    value = {"manifest": manifest, "notes": contents}
    if product == "mobile" and not legacy_candidate:
        value.update({"changelogDigest": changelog_digest, "evidenceDigest": evidence_digest})
    return digest(value)


def notes_format_version(changelog):
    # Absent means the original byte format, including during approved recovery.
    version = changelog.get("notesFormatVersion", 1)
    require(type(version) is int and version in {1, NOTES_FORMAT_VERSION}, "Unsupported notes format version")
    return version


def validate_changelog(value, version, build_number, channels, draft=False, *, enforce_platform_isolation=True):
    required = {"schemaVersion", "version", "buildNumber", "highlights", "breaking", "requiredActions", "evidence", "testflightNotes"}
    require(isinstance(value, dict) and required <= set(value) <= required | {"notesFormatVersion", 'displayBuild'},
            "Invalid structured changelog fields")
    require('displayBuild' not in value or isinstance(value['displayBuild'], str)
            and re.fullmatch(r'[0-9]{12}', value['displayBuild']), 'Invalid changelog display build')
    notes_format_version(value)
    require(value["schemaVersion"] == 1 and value["version"] == version and value["buildNumber"] == build_number,
            "Structured changelog identity differs from release candidate")
    allowed_platforms = {"android", "ios", "ios-testflight", "ios-app-store", "harmony-apptest"}
    supported = {p for channel in channels for p in ({"ios", channel} if channel.startswith("ios-") else {channel})}
    ids = set()
    for group in ("highlights", "breaking", "requiredActions"):
        require(isinstance(value[group], list), f"Invalid changelog {group}")
        require(len(value[group]) <= MAX_CHANGELOG_GROUP, f"Changelog {group} allows at most {MAX_CHANGELOG_GROUP} entries")
        for entry in value[group]:
            require(isinstance(entry, dict) and set(entry) == {"id", "title", "summary", "platforms", "kind"},
                    "Invalid changelog entry fields")
            require(isinstance(entry["id"], str) and re.fullmatch(r"[a-z0-9][a-z0-9-]{0,79}", entry["id"])
                    and entry["id"] not in ids, "Changelog entry IDs must be unique stable slugs")
            ids.add(entry["id"])
            require(entry["kind"] in {"feature", "improvement", "fix", "security"}, "Invalid changelog kind")
            require(isinstance(entry["title"], str) and entry["title"].strip() and len(entry["title"]) <= 100
                    and isinstance(entry["summary"], str) and entry["summary"].strip() and len(entry["summary"]) <= 400,
                    "Empty or oversized changelog text")
            require(draft or ("[DRAFT:" not in entry["title"] and "[DRAFT:" not in entry["summary"]),
                    "Unfinished structured changelog entry")
            require(isinstance(entry["platforms"], list) and entry["platforms"]
                    and len(entry["platforms"]) == len(set(entry["platforms"]))
                    and set(entry["platforms"]) <= allowed_platforms
                    and set(entry["platforms"]) <= supported, "Invalid or unpublished changelog platforms")
            if enforce_platform_isolation:
                blob = f"{entry['title']}\n{entry['summary']}"
                for platform in entry["platforms"]:
                    token = _opposite_platform_token(platform, blob)
                    require(token is None, f"changelog entry {entry['id']} lists {platform} but mentions {token}")
    testflight = value["testflightNotes"]
    require(isinstance(testflight, list) and ("ios-testflight" not in channels or draft or testflight),
            "TestFlight release requires structured testing notes")
    require(len(testflight) <= MAX_CHANGELOG_GROUP, f"Changelog testflightNotes allows at most {MAX_CHANGELOG_GROUP} entries")
    for item in testflight:
        require(isinstance(item, dict) and set(item) == {"id", "text", "evidenceIds"}
                and isinstance(item["id"], str) and re.fullmatch(r"[a-z0-9][a-z0-9-]{0,79}", item["id"])
                and isinstance(item["text"], str) and item["text"].strip() and len(item["text"]) <= 500
                and isinstance(item["evidenceIds"], list) and item["evidenceIds"]
                and len(item["evidenceIds"]) == len(set(item["evidenceIds"])), "Invalid TestFlight testing note")
        require(draft or "[DRAFT:" not in item["text"], "Unfinished TestFlight note")
    require(len({item["id"] for item in testflight}) == len(testflight), "Duplicate TestFlight note IDs")
    evidence = value["evidence"]
    evidence_ids = ids | {item["id"] for item in testflight}
    require(isinstance(evidence, dict) and set(evidence) == evidence_ids, "Each changelog entry needs evidence references")
    for entry_id in evidence_ids:
        references = evidence[entry_id]
        require(isinstance(references, list) and references and all(isinstance(ref, str) and ref for ref in references),
                f"Missing source evidence for changelog entry {entry_id}")
    for item in testflight:
        require(set(item["evidenceIds"]) <= set(evidence[item["id"]]),
                f"TestFlight note {item['id']} must use its reviewed evidence references")
    require(len({item["id"] for item in testflight}) == len(testflight), "Duplicate TestFlight note IDs")


# Section order and labels match the app's update prompt and history.
NOTE_SECTIONS = (("required", "重要提示"), ("security", "安全更新"), ("feature", "新功能"),
                 ("improvement", "体验改进"), ("fix", "问题修复"))


def _note_line(entry):
    """`title：summary`, or the summary alone when it only restates the title."""
    summary = entry["summary"].strip()
    if re.sub(r"[。．.！!？?]+$", "", summary) == entry["title"].strip():
        return summary, True
    return f"{entry['title']}：{summary}", False


def render_changelog(changelog, platform):
    format_version = notes_format_version(changelog)
    if platform == "ios-testflight":
        return "\n".join(item["text"] for item in changelog["testflightNotes"])
    def applies(entry):
        return platform in entry["platforms"] or (platform.startswith("ios-") and "ios" in entry["platforms"])
    required = [e for group in ("breaking", "requiredActions") for e in changelog[group] if applies(e)]
    highlights = [e for e in changelog["highlights"] if applies(e)]
    sections = [(label, required if key == "required" else [e for e in highlights if e["kind"] == key])
                for key, label in NOTE_SECTIONS]
    if platform == "android":
        def bullet(entry):
            line, restated = _note_line(entry)
            return f"- **{line}**" if restated else f"- **{entry['title']}**：{entry['summary'].strip()}"
        return "\n\n".join(f"### {label}\n\n" + "\n".join(bullet(e) for e in rows)
                            for label, rows in sections if rows)
    if format_version >= 2:
        return "\n\n".join(f"{label}\n\n" + "\n".join(f"• {_note_line(e)[0]}" for e in rows)
                            for label, rows in sections if rows)
    return "\n".join(_note_line(e)[0] for _, rows in sections for e in rows)


def validate_request_paths(pr, paths, candidate_id, require_merged=True):
    require(ID.fullmatch(candidate_id), "Invalid candidate ID")
    require(pr.get("base", {}).get("ref") == "main", "Release PR must target main")
    require(pr.get("head", {}).get("ref") == f"codex/release/{candidate_id}", "Unexpected release PR branch")
    require(not require_merged or pr.get("merged") is True, "Release PR has not merged")
    prefix = f"releases/requests/{candidate_id}/"
    allowed = {"manifest.json", "evidence.json", "operators.zh-CN.md", CHANGELOG, *FILES.values()}
    require(paths and all(p.startswith(prefix) and p[len(prefix):] in allowed for p in paths),
            "Release PR may change only this candidate's release data")
    return {"approvedHead": pr["head"]["sha"], "mergeSha": pr.get("merge_commit_sha")}


def validate_approval(pr, reviews, paths, candidate_id, maintainers, require_merged=True):
    identity = validate_request_paths(pr, paths, candidate_id, require_merged)
    latest = {}
    for review in sorted(reviews, key=lambda r: r["id"]):
        if review["state"] != "COMMENTED":
            latest[review["user"]["login"]] = review
    require(not any(r["state"] == "CHANGES_REQUESTED" for login, r in latest.items() if login in maintainers),
            "A release maintainer requested changes")
    valid = [r for login, r in latest.items() if login in maintainers and r["user"]["type"] == "User"
             and not login.endswith("[bot]") and r["state"] == "APPROVED" and r["commit_id"] == pr["head"]["sha"]]
    require(valid, "Final PR head needs an eligible human's current APPROVED review")
    return identity | {
            "reviewIds": [r["id"] for r in valid], "reviewers": [r["user"]["login"] for r in valid]}
