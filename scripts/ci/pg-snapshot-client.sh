#!/usr/bin/env bash
# The runner client can be newer than PG 16 and emit unsupported
# restore statements. Use the same pg_dump as the deployment image.
set -euo pipefail
bindir="$RUNNER_TEMP/snapshot-postgres"
mkdir -p "$bindir"
# Resolve Docker here. The snapshot fixture shims the deployment CLI.
printf '#!/usr/bin/env bash\nexec %q exec -e PGUSER %q pg_dump "$@"\n' \
  "$(command -v docker)" "$PG_CONTAINER_ID" > "$bindir/pg_dump"
chmod +x "$bindir/pg_dump"
"$bindir/pg_dump" --version | grep 'PostgreSQL) 16[.]'
echo "$bindir" >> "$GITHUB_PATH"
