import json
import os
import pathlib
import subprocess
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).with_name('sync-db-from-main.sh')
ROOT_NAME = 'snapshots/dev-prev'


def write_executable(path, body):
    path.write_text(body)
    path.chmod(0o755)


class SyncWithoutDevPrevTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = pathlib.Path(self.tmp.name)
        self.commands = self.root / 'bin'
        self.commands.mkdir()
        self.docker_log = self.root / 'docker.log'
        write_executable(
            self.commands / 'docker',
            '#!/bin/sh\nprintf "%s\\n" "$*" >> "$DOCKER_LOG"\ncat >/dev/null\nexit 0\n',
        )
        self.env = {
            'PATH': str(self.commands) + os.pathsep + '/usr/bin:/bin',
            'YOURTJ_ROOT': str(self.root),
            'DOCKER_LOG': str(self.docker_log),
        }

    def tearDown(self):
        self.tmp.cleanup()

    def run_sync(self):
        return subprocess.run(
            ['bash', str(SCRIPT)],
            env=self.env,
            capture_output=True,
            text=True,
        )

    def docker_text(self):
        if not self.docker_log.exists():
            return ''
        return self.docker_log.read_text()

    def write_config(self, instance, connection, url):
        path = self.root / instance / 'config.toml'
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(
            '[db.default]\nconnection = "%s"\nurl = "%s"\n' % (connection, url)
        )

    def test_snapshot_includes_all_business_tables_and_skips_dev_prev(self):
        self.write_config('main', 'postgres', 'postgres://localhost/yourtj_main')
        self.write_config('dev', 'postgres', 'postgres://localhost/yourtj_dev')
        previous = self.root / ROOT_NAME
        previous.mkdir(parents=True)
        (previous / 'file-20261001_030000.db').write_text('already-there')

        result = self.run_sync()

        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            sorted(path.name for path in previous.iterdir()),
            ['file-20261001_030000.db'],
        )
        log = self.docker_text()
        self.assertLess(log.index('stop dev'), log.index('pg_dump'))
        for transient in ('shared_flow', 'shared_kv', 'shared_feed_session', 'shared_captcha', 'shared_request_window'):
            self.assertIn('--exclude-table-data=public.' + transient, log)
        self.assertIn('yourtj_main', log)
        self.assertIn('yourtj_dev', log)
        state = json.loads((self.root / 'dev/storage/agent-state/state.json').read_text())
        self.assertFalse(state['apiEnabled'])

    def test_unconverted_main_stops_before_touching_dev(self):
        self.write_config('main', 'postgres', 'postgres://localhost/yourtj_main')
        self.write_config('dev', 'postgres', 'postgres://localhost/yourtj_dev')
        with (self.root / 'main/config.toml').open('a') as config:
            config.write('  [db.file]  # legacy attachment database\n')
        result = self.run_sync()
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.docker_text(), '')
        self.assertIn("offline", result.stderr)

    def test_mode_mismatch_exits_before_stopping_dev(self):
        self.write_config('main', 'postgres', 'postgres://localhost/yourtj_main')
        self.write_config('dev', 'unsupported', 'postgres://localhost/dev')

        result = self.run_sync()

        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.docker_text(), '')
        self.assertFalse((self.root / ROOT_NAME).exists())

    def test_invalid_postgres_dsn_exits_before_stopping_dev(self):
        self.write_config('main', 'postgres', '')
        self.write_config('dev', 'postgres', 'postgres://localhost/yourtj_dev')

        result = self.run_sync()

        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.docker_text(), '')
        self.assertFalse((self.root / ROOT_NAME).exists())

    def test_identical_databases_fail_before_stop(self):
        for instance in ("main", "dev"):
            self.write_config(instance, 'postgres', 'postgres://localhost/main')
        self.assertNotEqual(self.run_sync().returncode, 0)
        self.assertEqual(self.docker_text(), "")


if __name__ == "__main__":
    unittest.main()
