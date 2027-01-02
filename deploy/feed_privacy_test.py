import json
from pathlib import Path
import unittest

from deploy.pg_snapshot_fixture import snapshot


class FeedPrivacyTest(unittest.TestCase):
    def test_copy_scrubbing_preserves_live_business_data(self):
        with snapshot() as db:
            tables = json.loads((Path(__file__).parent / "scripts/feed-raw-tables.json").read_text())
            db.sql("main", """CREATE TABLE topics(id INTEGER PRIMARY KEY, title TEXT, rank_ready BOOLEAN);
                              INSERT INTO topics VALUES(1, 'public discussion', true);""")
            for table in tables:
                db.sql("main", f"CREATE TABLE {table}(user_id INTEGER); INSERT INTO {table} VALUES(9);")
            db.sync()
            for table in tables:
                self.assertEqual(db.sql("dev", f"SELECT count(*) FROM {table}"), "0")
            self.assertEqual(db.sql("dev", "SELECT title, rank_ready FROM topics"), "public discussion|f")
            self.assertEqual(db.sql("main", "SELECT count(*) FROM feed_serve_log"), "1")
