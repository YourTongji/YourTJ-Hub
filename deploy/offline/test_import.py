"""Synthetic offline archives and an isolated PostgreSQL 16+ schema."""
import os
from pathlib import Path
import sqlite3
import tempfile
import unittest
import uuid

import psycopg2

from import_academy_evidence import import_archive
from import_legacy_files import copy


class OfflineTest(unittest.TestCase):
    def setUp(self):
        schema = "fixture_" + uuid.uuid4().hex
        self.db = psycopg2.connect(os.environ["YOURTJ_TEST_PG_URL"])
        self.addCleanup(self.db.close)
        self.addCleanup(self.drop_schema, schema)
        with self.db, self.db.cursor() as cur:
            cur.execute(f"CREATE SCHEMA {schema}; SET search_path TO {schema}")
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / "source.db"
        self.old = sqlite3.connect(self.path)
        self.addCleanup(self.old.close)

    def drop_schema(self, schema):
        self.db.rollback()
        with self.db, self.db.cursor() as cur:
            cur.execute(f"DROP SCHEMA IF EXISTS {schema} CASCADE")

    def test_review_evidence(self):
        with self.db, self.db.cursor() as cur:
            cur.execute("""CREATE TABLE course_source_ref(source text,entity_type text,local_id bigint,external_id text,deleted_at timestamptz);
                INSERT INTO course_source_ref VALUES('fixture','review',7,'3',NULL);
                CREATE TABLE course_review(id bigint PRIMARY KEY,rating int,created_at timestamptz,content text,status int,source text);
                INSERT INTO course_review VALUES(7,NULL,to_timestamp(100),'sample',0,'legacy-import')""")
            cur.execute((Path(__file__).resolve().parents[2] / "apps/gooseforum/app/models/forum/academy/schema.sql").read_text())
        self.old.executescript("""
            CREATE TABLE reviews AS SELECT 3 id,1 course_id,'fall' semester,0 is_hidden,0 rating,100 created_at,'sample' comment;
            CREATE TABLE courses AS SELECT 1 id,'课程' name,3 credit,'01' code,2 teacher_id;
            CREATE TABLE teachers AS SELECT 2 id,'教师' name,'001' tid;
            CREATE TABLE coursedetail AS SELECT 1 id,'课程' courseName,3 credit,42 calendarId;
            CREATE TABLE teacher AS SELECT 1 teachingClassId,'001' teacherCode,'教师' teacherName;
        """)
        for _ in range(2):
            self.assertEqual(import_archive(self.db, self.old, "fixture"), (1, 1))
        with self.db, self.db.cursor() as cur:
            cur.execute("SELECT rating FROM academy_evidence")
            self.assertEqual(cur.fetchall(), [(None,)])
        self.old.execute("UPDATE reviews SET is_hidden=1")
        with self.assertRaisesRegex(ValueError, "visibility"):
            import_archive(self.db, self.old, "fixture")
        self.old.executescript("UPDATE reviews SET is_hidden=0; UPDATE coursedetail SET courseName='  ';")
        self.assertEqual(import_archive(self.db, self.old, "fixture"), (1, 0))

    def test_files(self):
        fields = """name text,assert_type text,user_id bigint,file_size bigint,storage_status text,
            image_width integer,image_height integer,image_variants text,parent_name text,
            direct_upload_source_name text,created_at timestamptz,updated_at timestamptz,content bytea"""
        with self.db, self.db.cursor() as cur:
            cur.execute(f"CREATE TABLE file_data(id bigserial PRIMARY KEY,{fields})")
        self.old.executescript(f"""CREATE TABLE file_data(id integer PRIMARY KEY,{fields});
            INSERT INTO file_data(id,name,file_size,content) VALUES(3,'test',2,X'FFFF'),(4,'external',3,NULL);""")
        self.assertEqual(copy(self.path, self.db, False)["inserted"], 2)
        self.assertEqual(copy(self.path, self.db, True)["external_only"], 1)
        self.old.executescript("UPDATE file_data SET content=X'AAAA' WHERE id=3;")
        with self.assertRaisesRegex(ValueError, "conflict"):
            copy(self.path, self.db, False)
