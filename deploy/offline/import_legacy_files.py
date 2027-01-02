"""One-time offline copy of an immutable file.db snapshot into a migrated PG clone.

Run with Python 3 and psycopg2. Set libpq connection parameters in the environment.
The named target must be offline. No deletes, metadata rewrites or remote object calls.
"""
import argparse
import datetime as dt
import hashlib
import json
from pathlib import Path
import sqlite3
import sys

import psycopg2


FIELDS = ("id", "name", "assert_type", "user_id", "file_size", "storage_status",
          "image_width", "image_height", "image_variants", "parent_name",
          "direct_upload_source_name", "created_at", "updated_at")
COLUMNS = ", ".join(FIELDS)
INSERT = (f"INSERT INTO file_data ({COLUMNS}, content) VALUES ("
          + ",".join(["%s"] * (len(FIELDS) + 1)) + ")")
VERIFY = f"SELECT {COLUMNS}, encode(sha256(content),'hex') FROM file_data ORDER BY id"


class ArchiveError(ValueError):
    """Static diagnostics only. Never include source rows or database messages."""


def instant(value):
    if value is None:
        return None
    stamp = dt.datetime.fromisoformat(value)
    if stamp.tzinfo is None:
        raise ArchiveError("timestamps require an explicit offset")
    return stamp.astimezone(dt.timezone.utc)


def copy(source, target, verify_only):
    # Reject an uncheckpointed WAL before using immutable mode, which ignores it.
    source = source.resolve(strict=True)
    for suffix in ("-wal", "-journal"):
        pending = Path(str(source) + suffix)
        if pending.exists() and pending.stat().st_size:
            raise ArchiveError("checkpoint or back up the legacy database first")
    old = sqlite3.connect(source.as_uri() + "?mode=ro&immutable=1", uri=True)
    try:
        if old.execute("PRAGMA integrity_check").fetchall() != [("ok",)]:
            raise ArchiveError("corrupt source")
        with target, target.cursor() as dst:
            dst.execute("SET LOCAL lock_timeout = '5s'")
            dst.execute("LOCK TABLE file_data IN SHARE ROW EXCLUSIVE MODE")
            dst.execute(VERIFY)
            existing = {row[0]: row for row in dst.fetchall()}
            manifest = {}
            size = mismatches = imported = external = 0
            for row in old.execute(f"SELECT {COLUMNS}, content FROM file_data ORDER BY id"):
                key, data = row[0], row[-1]
                expected = (*row[:-3], instant(row[-3]), instant(row[-2]))
                digest = None if data is None else hashlib.sha256(data).hexdigest()
                manifest[key] = (*expected, digest)
                size += len(data or b"")
                mismatches += int(bool(data) and len(data) != row[4])
                external += int(not data)
                if key in existing:
                    if existing[key] != manifest[key]:
                        raise ArchiveError("destination conflict")
                elif verify_only:
                    raise ArchiveError("missing destination row")
                else:
                    dst.execute(INSERT, (*expected, data))
                    imported += 1
            if not manifest:
                raise ArchiveError("empty source")
            dst.execute(VERIFY)
            if {row[0]: row for row in dst.fetchall()} != manifest:
                raise ArchiveError("unexpected rows or verification mismatch")
            if imported:
                # RESTART is transactional. Keep all writers offline until cutover.
                dst.execute("SELECT pg_get_serial_sequence('file_data','id')::regclass::text")
                sequence = dst.fetchone()[0]
                if sequence != "file_data_id_seq":
                    raise ArchiveError("unexpected file id sequence")
                dst.execute("SELECT last_value FROM file_data_id_seq")
                first = max(max(manifest), dst.fetchone()[0]) + 1
                dst.execute("ALTER SEQUENCE file_data_id_seq RESTART WITH %s", (first,))
            return dict(rows=len(manifest), inserted=imported, bytes=size,
                        external_only=external, legacy_size_differences=mismatches)
    finally:
        old.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("snapshot", type=Path)
    parser.add_argument("--target", required=True, help="exact name of the offline clone")
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    target = psycopg2.connect("")
    try:
        with target.cursor() as cur:
            cur.execute("SELECT current_database(), current_schema()")
            if cur.fetchone() != (args.target, "public"):
                raise ArchiveError("unexpected database or schema")
        print(json.dumps(copy(args.snapshot, target, args.verify_only)))
    finally:
        target.close()


if __name__ == "__main__":
    try:
        main()
    except ArchiveError as err:
        print("Import stopped", err, file=sys.stderr)
        sys.exit(1)
    except Exception as err:
        # Integrity exceptions can include private names or even entire rows.
        print("Import stopped:", type(err).__name__, getattr(err, "pgcode", None), file=sys.stderr)
        sys.exit(1)
