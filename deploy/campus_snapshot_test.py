import unittest

from deploy.pg_snapshot_fixture import snapshot


class CampusSnapshotTests(unittest.TestCase):
    def test_school_credentials_are_removed_before_snapshot_install(self):
        with snapshot() as db:
            db.sql("main", """
                CREATE TABLE campus_identity_bindings(user_id INTEGER, sealed TEXT);
                INSERT INTO campus_identity_bindings VALUES(1, 'fictional-secret');
                CREATE TABLE campus_identity_reservations(identity_key TEXT PRIMARY KEY);
                INSERT INTO campus_identity_reservations VALUES('fictional-fingerprint');
                CREATE TABLE file_data(name TEXT, content bytea);
                INSERT INTO file_data VALUES('keep', 'bytes');
            """)
            db.sync()
            for table in ("campus_identity_bindings", "campus_identity_reservations"):
                self.assertEqual(db.sql("dev", f"SELECT count(*) FROM {table}"), "0")
                self.assertEqual(db.sql("main", f"SELECT count(*) FROM {table}"), "1")
            self.assertEqual(db.sql("dev", "SELECT name,octet_length(content) FROM file_data"), "keep|5")
