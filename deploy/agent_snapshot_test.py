import json
import unittest

from deploy.pg_snapshot_fixture import snapshot


class AgentSnapshotTests(unittest.TestCase):
    def test_tokens_secrets_tasks_and_epoch_are_isolated_before_dev_restart(self):
        with snapshot() as db:
            state_dir = db.root / "dev/storage/agent-state"
            state_dir.mkdir()
            state_file = state_dir / "state.json"
            state_file.write_text(json.dumps(dict(instanceId="inst_dev", streamEpoch="old",
                                                  apiEnabled=True, producerEnabled=True, webhookEnabled=True)))
            db.sql("main", """
                CREATE TABLE agents(enabled INTEGER, token_hash TEXT, secret_ciphertext TEXT,
                    previous_secret_ciphertext TEXT, webhook_enabled boolean, events_enabled boolean);
                INSERT INTO agents VALUES (1,'production-hash','sealed','sealed-old',true,true);
                CREATE TABLE task_queue(type TEXT,status INTEGER,last_error TEXT);
                INSERT INTO task_queue VALUES('agent-webhook.deliver',0,''),('email.activation',0,'');
                CREATE TABLE agent_events(id TEXT);
                INSERT INTO agent_events VALUES('evt_production');
            """)
            db.sync()
            self.assertEqual(db.sql("dev", "SELECT * FROM agents"), "0||||f|f")
            self.assertEqual(db.sql("dev", "SELECT status FROM task_queue ORDER BY type"), "3\n0")
            self.assertEqual(db.sql("dev", "SELECT count(*) FROM agent_events"), "0")
            state = json.loads(state_file.read_text())
            self.assertEqual(state["instanceId"], "inst_dev")
            self.assertNotEqual(state["streamEpoch"], "old")
            for key in ("apiEnabled", "producerEnabled", "webhookEnabled"):
                self.assertFalse(state[key])
            self.assertEqual(db.sql("main", "SELECT enabled FROM agents"), "1")
