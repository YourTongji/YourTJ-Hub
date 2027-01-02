"""Exercise the exact uploaded dev script bundle, without preinstalled helpers."""
import json
from pathlib import Path
import re
import shutil
import subprocess
from deploy.pg_snapshot_fixture import snapshot
import unittest


ROOT = Path(__file__).resolve().parents[2]


class DevDeployBundleTest(unittest.TestCase):
    def test_snapshot_jobs_select_the_service_dump_client_before_running_fixtures(self):
        cases = {
            'ci-automation.yml': "python3 -m unittest discover -s scripts/ci",
            'ci-backend.yml': "python3 -m unittest deploy/agent_snapshot_test.py",
        }
        for filename, suite in cases.items():
            with self.subTest(workflow=filename):
                workflow = (ROOT / '.github/workflows' / filename).read_text()
                setup = workflow[:workflow.index(suite)]
                self.assertIn('PG_CONTAINER_ID: ${{ job.services.postgres.id }}', setup)
                self.assertIn('run: bash scripts/ci/pg-snapshot-client.sh', setup)

    def test_uploaded_bundle_is_self_contained_and_isolates_copied_credentials(self):
        workflow = (ROOT / '.github/workflows/deploy-dev.yml').read_text()
        sources = re.search(r'source: "(deploy/scripts/[^"\n]+)"', workflow)[1].split(',')
        uploads = {Path(source).name: ROOT / source for source in sources}
        installs = re.findall(r'install -m \d+ "\$RUN_DIR/([^"\n]+)" /opt/yourtj/scripts/(\S+)', workflow)
        with snapshot() as db:
            root = db.root
            scripts = root / 'scripts'
            scripts.mkdir()
            for source, destination in installs:
                self.assertIn(source, uploads, f'{source} is installed but not uploaded')
                self.assertTrue(uploads[source].is_file(), f'{source} is absent from the trusted checkout')
                target = scripts / destination
                shutil.copyfile(uploads[source], target)
                target.chmod(0o755)
            db.sql("main", """
                CREATE TABLE agents(enabled INTEGER, token_hash TEXT);
                INSERT INTO agents VALUES(1,'production-token');
                CREATE TABLE feed_serve_log(id TEXT);
                INSERT INTO feed_serve_log VALUES('private-observation');
            """)
            result = subprocess.run(['bash', str(scripts / 'sync-db-from-main.sh')],
                                    env=db.env, capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(db.sql("dev", "SELECT * FROM agents"), '0|')
            self.assertEqual(db.sql("dev", "SELECT count(*) FROM feed_serve_log"), '0')
            state = json.loads((root / 'dev/storage/agent-state/state.json').read_text())
            self.assertFalse(state['apiEnabled'])
            self.assertFalse(state['producerEnabled'])
            self.assertFalse(state['webhookEnabled'])
            self.assertEqual(db.sql("main", "SELECT * FROM agents"), '1|production-token')
            self.assertEqual(db.sql("main", "SELECT count(*) FROM feed_serve_log"), '1')


if __name__ == '__main__':
    unittest.main()
