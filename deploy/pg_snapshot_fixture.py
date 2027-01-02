"""Exercise the deployment script using two short-lived local PostgreSQL databases."""
from contextlib import contextmanager
import os
from pathlib import Path
import secrets
import subprocess
import tempfile


class Snapshot:
    def __init__(self, root):
        self.root = root
        self.env = os.environ.copy()
        prefix = "snapshot_" + secrets.token_hex(8)
        for role in ("main", "dev"):
            name = prefix + "_" + role
            self.env[role.upper() + "_PG"] = name
            (root / role / "storage").mkdir(parents=True)
            (root / role / "config.toml").write_text(
                f'[db.default]\nconnection="postgres"\nurl="dbname={name}"\n'
            )
        self.env.update(YOURTJ_ROOT=str(root), PATH=str(root) + os.pathsep + self.env["PATH"])
        # Replace only Docker transport. Use the actual dump exclusions, SQL and role isolation.
        shim = root / "docker"
        shim.write_text("""#!/usr/bin/env bash
set -euo pipefail
if [[ $1 == compose ]]; then exit 0; fi
[[ $1 == exec ]]
shift
if [[ $1 == -e ]]; then
  [[ $2 == "MAIN_PG=$MAIN_PG" && $4 == "DEV_PG=$DEV_PG" ]]
  shift 4
  [[ $1 == yourtj-postgres && $2 == sh && $3 == -c ]]
  bash -c "${4//-U yourtj/}"
else
  [[ $1 == -i && $2 == yourtj-postgres && $3 == psql && $4 == -U && $5 == yourtj ]]
  shift 5
  exec psql -X "$@"
fi
""")
        shim.chmod(0o700)

    def sql(self, role, query):
        return subprocess.check_output(
            ["psql", "-XAt", "-v", "ON_ERROR_STOP=1", "-d", self.env[role.upper() + "_PG"]],
            input=query, env=self.env, text=True
        ).strip()

    def sync(self):
        script = Path(__file__).parent / "scripts/sync-db-from-main.sh"
        subprocess.run(["bash", str(script)], env=self.env, check=True)


@contextmanager
def snapshot():
    host = os.environ.get("PGHOST", "")
    if not os.environ.get("YOURTJ_TEST_PG_URL") or not (host.startswith("/") or host in ("127.0.0.1", "localhost")):
        raise RuntimeError("Use local PGHOST and configure YOURTJ_TEST_PG_URL for snapshot tests")
    with tempfile.TemporaryDirectory() as tmp:
        db = Snapshot(Path(tmp))
        subprocess.run(["createdb", db.env["MAIN_PG"]], check=True, env=db.env)
        try:
            yield db
        finally:
            for name in ("DEV_PG", "MAIN_PG"):
                subprocess.run(["dropdb", "--if-exists", db.env[name]], env=db.env, check=True)
