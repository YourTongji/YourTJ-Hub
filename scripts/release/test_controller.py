"""Exercise the real Git approval boundary, including byte-preserving recovery."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
from controller import authorize, load_candidate, seed_extended_notes, verify_reservation, emit_outputs
from model import ReleaseError
from test_model import candidate


class ControllerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.repo = self.root / 'repo'
        self.repo.mkdir()
        self.git('init', '-q')
        self.git('config', 'user.name', 'Fixture')
        self.git('config', 'user.email', 'fixture@example.org')
        (self.repo / 'README').write_text('source\n', encoding='utf-8')
        self.git('add', '.')
        self.git('commit', '-qm', 'source')
        self.source = self.git('rev-parse', 'HEAD')
        self.manifest = candidate() | {'sourceSha': self.source}
        self.prefix = 'releases/requests/' + self.manifest['candidateId']
        folder = self.repo / self.prefix
        folder.mkdir(parents=True)
        self.bytes = b'  Human reviewed Android note.  \n\n'
        (folder / 'manifest.json').write_text(json.dumps(self.manifest), encoding='utf-8')
        (folder / 'evidence.json').write_text(json.dumps({'schemaVersion': 1, 'sourceSha': self.source}), encoding='utf-8')
        (folder / 'android.zh-CN.md').write_bytes(self.bytes)
        (folder / 'testflight.en-US.txt').write_text('Test only the iOS widget.\n', encoding='utf-8')
        self.git('add', '.')
        self.git('commit', '-qm', 'release data')
        self.head = self.git('rev-parse', 'HEAD')
        self.git('update-ref', 'refs/remotes/origin/main', self.head)

    def git(self, *args):
        if args[0] == 'fetch':
            return ''
        return subprocess.check_output(['git', '-C', str(self.repo), *args], text=True).strip()

    def test_publication_rechecks_reserved_content_and_build_number(self):
        metadata = {'version': self.manifest['version'], 'buildNumber': self.manifest['buildNumber'],
                    'candidateId': self.manifest['candidateId'], 'contentDigest': 'reviewed'}
        class Remote:
            def api(self, endpoint, **kwargs):
                return {'message': json.dumps(metadata)} if endpoint.startswith('git/tags/') else {'object': {'type': 'tag', 'sha': 'tag-id'}}
        with patch('controller.git', return_value=self.source):
            verify_reservation(self.manifest, {'contentDigest': 'reviewed'}, Remote())
            for field, value in [('contentDigest', 'changed'), ('buildNumber', 123), ('version', '1.0.16')]:
                with patch.dict(metadata, {field: value}), self.assertRaises(ReleaseError):
                    verify_reservation(self.manifest, {'contentDigest': 'reviewed'}, Remote())

    def test_channel_extension_reuses_the_original_version_tag(self):
        manifest = self.manifest | {
            "buildNumber": 16, "operation": "extend", "channels": ["harmony-apptest"],
            "existingRelease": {"candidateId": self.manifest["candidateId"]},
        }
        original = self.manifest | {"operation": "release", "schemaVersion": 4,
                                    "tag": manifest["tag"]}
        metadata = {"version": manifest["version"], "buildNumber": self.manifest["buildNumber"],
                    "candidateId": self.manifest["candidateId"], "contentDigest": "original"}
        class Remote:
            def pages(self, endpoint, key=None):
                return []
            def api(self, endpoint, **kwargs):
                return {"message": json.dumps(metadata)} if endpoint.startswith("git/tags/") else {
                    "object": {"type": "tag", "sha": "tag-id"}}
        with tempfile.TemporaryDirectory() as temporary, \
             patch("controller.git", return_value=self.source), \
             patch("controller.load_candidate", return_value=(original, Path(temporary))), \
             patch("controller.latest_receipt",
                   return_value={"status": {"state": "success"}}):
            verify_reservation(manifest, {"contentDigest": "extension"}, Remote())
            with patch.dict(metadata, {"candidateId": "mobile-1.0.15-14"}):
                with self.assertRaises(ReleaseError):
                    verify_reservation(manifest, {"contentDigest": "extension"}, Remote())
            with patch("controller.successful_tag_receipt", return_value=True):
                with self.assertRaisesRegex(ReleaseError, "already has a successful receipt"):
                    verify_reservation(manifest, {"contentDigest": "extension"}, Remote())

    def test_channel_extension_copies_only_shared_reviewed_notes(self):
        manifest = candidate() | {
            "schemaVersion": 4, "rcRun": "100", "displayBuild": "202611290001",
            "iosBuildNumber": None, "candidateId": "mobile-1.0.20-120",
            "sourceSha": self.source, "version": "1.0.20", "tag": "mobile-v1.0.20", "buildNumber": 120,
            "channels": ["harmony-apptest"],
            "notes": {"harmony-apptest": "harmony.zh-CN.md"},
            "baselines": {"harmony-apptest": {"tag": "mobile-v1.0.18", "sourceSha": "b" * 40}},
            "operation": "extend", "existingRelease": {"candidateId": "mobile-1.0.20-119"},
        }
        original = manifest | {
            "candidateId": "mobile-1.0.20-119", "version": "1.0.20", "tag": "mobile-v1.0.20",
            "buildNumber": 119, "iosBuildNumber": "202611290001",
            "channels": ["ios-testflight"], "notes": {"ios-testflight": "testflight.en-US.txt"},
            "operation": "release", "existingRelease": None,
        }
        original_folder = self.root / "original"
        original_folder.mkdir()
        (original_folder / "manifest.json").write_text(json.dumps(original), encoding="utf-8")
        (original_folder / "changelog.json").write_text(json.dumps({
            "schemaVersion": 1, "version": "1.0.20", "buildNumber": 119,
            "displayBuild": "202611290001",
            "highlights": [
                {"id": "shared", "title": "共享更新", "summary": "共享移动代码更新。",
                 "platforms": ["ios"], "kind": "improvement"},
                {"id": "ios-only", "title": "iOS 专属", "summary": "仅 Apple 客户端更新。",
                 "platforms": ["ios"], "kind": "fix"},
                {"id": "android-wording", "title": "Android 专属",
                 "summary": "仅 Android 客户端更新。", "platforms": ["ios"], "kind": "fix"},
            ],
            "breaking": [], "requiredActions": [],
            "evidence": {"shared": ["shared-proof", "mixed-ios-proof"],
                         "ios-only": ["ios-proof"],
                         "android-wording": ["android-wording-proof"]},
            "testflightNotes": [],
        }), encoding="utf-8")
        (original_folder / "evidence.json").write_text(json.dumps({
            "schemaVersion": 1, "sourceSha": self.source,
            "evidence": [
                {"id": "shared-proof", "channels": ["ios-testflight"],
                 "paths": ["apps/mobile/packages/core/lib/shared.dart"]},
                {"id": "mixed-ios-proof", "channels": ["ios-testflight"],
                 "paths": ["apps/mobile/packages/forum_app/ios/Runner/AppDelegate.swift"]},
                {"id": "ios-proof", "channels": ["ios-testflight"],
                 "paths": ["apps/mobile/packages/forum_app/ios/Runner/AppDelegate.swift"]},
                {"id": "android-wording-proof", "channels": ["ios-testflight"],
                 "paths": ["apps/mobile/packages/core/lib/shared.dart"]},
            ],
        }), encoding="utf-8")
        target = self.root / "extension"
        target.mkdir()
        (target / "harmony.zh-CN.md").write_text("[DRAFT: notes]\n", encoding="utf-8")
        evidence = {"schemaVersion": 1, "sourceSha": self.source, "evidence": []}
        with patch("controller.load_candidate", return_value=(original, original_folder)):
            seed_extended_notes(manifest, evidence, target)
        changelog = json.loads((target / "changelog.json").read_text(encoding="utf-8"))
        entries = {entry["id"]: entry for entry in changelog["highlights"]}
        self.assertEqual(entries["shared"]["platforms"], ["harmony-apptest"])
        self.assertNotIn("ios-only", entries)
        self.assertNotIn("android-wording", entries)
        self.assertEqual(changelog["evidence"]["shared"], ["shared-proof"])
        note = (target / "harmony.zh-CN.md").read_text(encoding="utf-8")
        self.assertIn("共享更新", note)
        self.assertNotIn("iOS 专属", note)
        self.assertNotIn("Android 专属", note)

    def test_channel_extension_trims_shared_notes_to_harmony_limit(self):
        manifest = candidate() | {
            "schemaVersion": 4, "rcRun": "100", "displayBuild": "202611290001",
            "iosBuildNumber": None, "candidateId": "mobile-1.0.20-120",
            "sourceSha": self.source, "version": "1.0.20", "tag": "mobile-v1.0.20",
            "buildNumber": 120, "channels": ["harmony-apptest"],
            "notes": {"harmony-apptest": "harmony.zh-CN.md"},
            "baselines": {"harmony-apptest": {"tag": "mobile-v1.0.18", "sourceSha": "b" * 40}},
            "operation": "extend", "existingRelease": {"candidateId": "mobile-1.0.20-119"},
        }
        original = manifest | {
            "candidateId": "mobile-1.0.20-119", "buildNumber": 119,
            "iosBuildNumber": "202611290001", "channels": ["ios-testflight"],
            "notes": {"ios-testflight": "testflight.en-US.txt"},
            "operation": "release", "existingRelease": None,
        }
        original_folder = self.root / "large-original"
        original_folder.mkdir()
        highlights = [
            {"id": f"shared-{index}", "title": f"共享更新 {index}",
             "summary": "共享移动代码更新。" * 12, "platforms": ["ios"],
             "kind": "improvement"}
            for index in range(12)
        ]
        (original_folder / "changelog.json").write_text(json.dumps({
            "schemaVersion": 1, "version": "1.0.20", "buildNumber": 119,
            "displayBuild": "202611290001", "highlights": highlights,
            "breaking": [], "requiredActions": [],
            "evidence": {entry["id"]: [f"proof-{index}"]
                         for index, entry in enumerate(highlights)},
            "testflightNotes": [],
        }), encoding="utf-8")
        (original_folder / "evidence.json").write_text(json.dumps({
            "schemaVersion": 1, "sourceSha": self.source,
            "evidence": [{"id": f"proof-{index}", "channels": ["ios-testflight"],
                          "paths": ["apps/mobile/packages/core/lib/shared.dart"]}
                         for index in range(len(highlights))],
        }), encoding="utf-8")
        target = self.root / "large-extension"
        target.mkdir()
        (target / "harmony.zh-CN.md").write_text("[DRAFT: notes]\n", encoding="utf-8")
        with patch("controller.load_candidate", return_value=(original, original_folder)):
            seed_extended_notes(
                manifest,
                {"schemaVersion": 1, "sourceSha": self.source, "evidence": []},
                target)
        note = (target / "harmony.zh-CN.md").read_text(encoding="utf-8")
        self.assertLessEqual(len(note.strip()), 1024)
        self.assertIn("共享更新", note)
        changelog = json.loads((target / "changelog.json").read_text(encoding="utf-8"))
        retained = {reference for references in changelog["evidence"].values()
                    for reference in references}
        evidence_ids = {item["id"] for item in json.loads(
            (target / "evidence.json").read_text(encoding="utf-8"))["evidence"]}
        self.assertEqual(evidence_ids, retained)

    def test_materialization_preserves_exact_reviewed_bytes_and_rejects_stale_files(self):
        destination = self.root / 'candidate'
        # Use the actual git blob reader in the repository under test.
        previous = Path.cwd()
        try:
            os.chdir(self.repo)
            load_candidate(self.manifest['candidateId'], self.head, destination)
            self.assertEqual((destination / 'android.zh-CN.md').read_bytes(), self.bytes)
            (destination / 'unexpected.txt').write_text('not reviewed', encoding='utf-8')
            with self.assertRaises(ReleaseError):
                load_candidate(self.manifest['candidateId'], self.head, destination)
        finally:
            os.chdir(previous)

    def test_authorize_binds_human_head_and_refuses_altered_merge_or_ci(self):
        outer = self
        class Remote:
            repository = 'YourTongji/YourTJ-Hub'
            conclusion = 'success'
            def pages(self, endpoint, key=None):
                if endpoint.startswith('pulls?'): return [{'number': 123, 'merged_at': 'today'}]
                if endpoint.endswith('/reviews'):
                    return [{'id': 1, 'state': 'APPROVED', 'commit_id': outer.head,
                             'submitted_at': 'today', 'user': {'type': 'User', 'login': 'owner'}}]
                if endpoint.endswith('/check-runs'):
                    return [{'id': 1, 'name': 'ci-required', 'app': {'slug': 'github-actions'}, 'conclusion': self.conclusion}]
                raise AssertionError(endpoint)
            def api(self, endpoint):
                return {'number': 123, 'merged': True, 'changed_files': 4, 'merge_commit_sha': outer.git('rev-parse', 'origin/main'),
                        'head': {'sha': outer.head, 'ref': 'codex/release/' + outer.manifest['candidateId'],
                                 'repo': {'full_name': self.repository}}, 'base': {'ref': 'main'}}
            def files(self, number, expected):
                return [outer.prefix + '/' + name for name in ('manifest.json', 'evidence.json', 'android.zh-CN.md', 'testflight.en-US.txt')]
            def maintainers(self, reviews): return {'owner'}
        remote = Remote()
        previous = Path.cwd()
        try:
            os.chdir(self.repo)
            with patch('controller.git', side_effect=self.git):
                _, first = authorize(self.manifest['candidateId'], remote, self.root / 'approved')
                _, second = authorize(self.manifest['candidateId'], remote, self.root / 'approved')
                self.assertEqual(first['contentDigest'], second['contentDigest'])
                self.assertEqual(first['notesDigests']['android.zh-CN.md'], hashlib.sha256(self.bytes).hexdigest())
                with patch.dict(os.environ, GITHUB_OUTPUT=''):
                    outputs = emit_outputs(self.manifest, first)
                self.assertEqual(json.loads(outputs['notes_digests']), first['notesDigests'])
                remote.conclusion = 'failure'
                with self.assertRaises(ReleaseError): authorize(self.manifest['candidateId'], remote, self.root / 'approved')
                remote.conclusion = 'success'
                (self.repo / self.prefix / 'android.zh-CN.md').write_text('Unreviewed merge edit', encoding='utf-8')
                self.git('commit', '-qam', 'altered merge')
                self.git('update-ref', 'refs/remotes/origin/main', self.git('rev-parse', 'HEAD'))
                with self.assertRaises(ReleaseError): authorize(self.manifest['candidateId'], remote, self.root / 'approved')
        finally:
            os.chdir(previous)
