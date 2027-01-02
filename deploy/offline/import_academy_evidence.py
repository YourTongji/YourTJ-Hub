"""Import identity evidence only. Run against the offline fork before academy-rebuild."""
import argparse
from decimal import Decimal
import hashlib
from pathlib import Path
import sqlite3
import sys

import psycopg2
from psycopg2.extras import execute_values


class ArchiveError(ValueError):
    """Static diagnostics only. Never include source rows or database messages."""


def credit(value):
    if value is None:
        return None
    scaled = Decimal(str(value)) * 10
    if scaled != int(scaled) or scaled < 0:
        raise ArchiveError("invalid credit")
    return int(scaled)


def digest(body):
    return hashlib.sha256((body or "").strip().encode()).digest()


def import_archive(db, archive, reference):
    if archive.execute("PRAGMA integrity_check").fetchall() != [("ok",)]:
        raise ArchiveError("corrupt source")
    with db, db.cursor() as cur:
        cur.execute("SET LOCAL lock_timeout='5s'")
        cur.execute("""SELECT x.external_id, r.rating, extract(epoch FROM r.created_at)::bigint,
                       r.content,r.status
                       FROM course_source_ref x JOIN course_review r ON r.id=x.local_id
                       WHERE x.source=%s AND x.entity_type='review' AND x.deleted_at IS NULL
                         AND r.source='legacy-import'""", (reference,))
        live = {row[0]: (row[1], row[2], digest(row[3]), row[4]) for row in cur}
        rows = []
        for row in archive.execute("""
            SELECT r.id,c.name,c.credit,c.code,t.name,t.tid,r.semester,r.is_hidden,
                r.rating,r.created_at,r.comment
            FROM reviews r JOIN courses c ON c.id=r.course_id LEFT JOIN teachers t ON t.id=c.teacher_id
        """):
            rid, title, value, code, teacher, staff, term, hidden, rating, ts, comment = row
            if rating == 0:
                rating = None
            if not (title or "").strip():
                raise ArchiveError("missing review course name")
            expected = live.get(str(rid))
            if not expected or expected[:2] != (rating, ts):
                raise ArchiveError("review identity mismatch")
            # Never re-expose a source-hidden review. Local moderation may
            # legitimately have withdrawn a previously public review.
            if hidden and expected[3] == 0:
                raise ArchiveError("source visibility mismatch")
            if expected[3] == 0 and expected[2] != digest(comment):
                raise ArchiveError("visible review text mismatch")
            rows.append(("jcourse", str(rid), title, credit(value), code or "",
                         teacher or "", str(staff or "").strip(), term or "", bool(hidden), rating, ts))
        if not rows or len(rows) != archive.execute("SELECT count(*) FROM reviews").fetchone()[0]:
            raise ArchiveError("incomplete review evidence")
        cur.execute("CREATE TEMP TABLE incoming (LIKE academy_evidence INCLUDING ALL) ON COMMIT DROP")
        execute_values(cur, "INSERT INTO incoming VALUES %s", rows, page_size=500)
        cur.execute("""INSERT INTO academy_evidence SELECT * FROM incoming ON CONFLICT DO NOTHING""")
        cur.execute("SELECT EXISTS(SELECT * FROM incoming EXCEPT SELECT * FROM academy_evidence)")
        if cur.fetchone()[0]:
            raise ArchiveError("existing review evidence differs")
        cur.execute("""CREATE TEMP TABLE roster(title text, credit integer, code text,
                    teacher text, term text) ON COMMIT DROP""")
        teachers = [(title, credit(value), str(code).strip(), teacher.strip(), str(term))
                    for title, value, code, teacher, term in archive.execute("""
                    SELECT d.courseName,d.credit,t.teacherCode,t.teacherName,d.calendarId
                    FROM teacher t JOIN coursedetail d ON d.id=t.teachingClassId""")
                    if (title or "").strip() and str(code or "").strip() and (teacher or "").strip()]
        execute_values(cur, "INSERT INTO roster VALUES %s", teachers, page_size=500)
        cur.execute("""
            INSERT INTO academy_course(audience,title,credit_x10)
            SELECT 'undergraduate',min(title),credit FROM roster WHERE credit IS NOT NULL
            GROUP BY academy_key(title),credit ORDER BY 2,3 ON CONFLICT DO NOTHING;
            INSERT INTO academy_teacher(issuer,staff_code,display_name)
            SELECT 'tongji',code,min(teacher) FROM roster GROUP BY code ORDER BY code ON CONFLICT DO NOTHING;
            INSERT INTO academy_history_teacher(course_id,teacher_id,source_name,term)
            SELECT DISTINCT c.id,t.id,r.teacher,r.term FROM roster r
            JOIN academy_course c ON c.name_key=academy_key(r.title) AND c.credit_x10=r.credit
                AND c.audience='undergraduate' AND c.discriminator=''
            JOIN academy_teacher t ON t.staff_code=r.code AND t.issuer='tongji'
            ON CONFLICT DO NOTHING;
        """)
        return len(rows), len(teachers)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--target", required=True)
    parser.add_argument("--reference", required=True, help="Original course_source_ref source")
    args = parser.parse_args()
    path = args.archive.resolve(strict=True)
    for suffix in ("-wal", "-journal"):
        if Path(str(path) + suffix).exists() and Path(str(path) + suffix).stat().st_size:
            raise ArchiveError("uncheckpointed database")
    archive = sqlite3.connect(path.as_uri() + "?mode=ro&immutable=1", uri=True)
    db = psycopg2.connect("")
    try:
        with db.cursor() as cur:
            cur.execute("SELECT current_database(), current_schema()")
            if cur.fetchone() != (args.target, "public"):
                raise ArchiveError("unexpected target")
        count, teachers = import_archive(db, archive, args.reference)
        print(f"verified {count} reviews and imported {teachers} teaching records")
    finally:
        db.close()
        archive.close()


if __name__ == "__main__":
    try:
        main()
    except ArchiveError as err:
        print("Import stopped", err, file=sys.stderr)
        sys.exit(1)
    except Exception as err:
        print("Import stopped", type(err).__name__, getattr(err, "pgcode", None), file=sys.stderr)
        sys.exit(1)
