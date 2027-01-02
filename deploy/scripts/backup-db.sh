#!/usr/bin/env bash
# backup-db.sh — 实例部署前数据库一致性备份, 保留最近 KEEP 份。
# PostgreSQL pg_dump + gzip, 0600 受限权限。
# usage: backup-db.sh [instance]
set -euo pipefail
umask 077

ROOT="${YOURTJ_ROOT:-/opt/yourtj}"
INSTANCE="${1:-main}"
KEEP="${KEEP:-7}"
PG_CONTAINER="${PG_CONTAINER:-yourtj-postgres}"
BACKUP_DIR="$ROOT/snapshots/$INSTANCE"
TS="$(date +%Y%m%d_%H%M%S)"

# 共享 PostgreSQL DSN 解析库(支持 postgres:// URL 与 key=value 两种格式, issue #134)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pgdsn.sh
source "$SCRIPT_DIR/pgdsn.sh"

mkdir -p "$BACKUP_DIR"
chmod 0700 "$BACKUP_DIR"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/yourtj-backup-${INSTANCE}.XXXXXX")"
chmod 0700 "$TMP_DIR"
trap 'rm -rf "$TMP_DIR"' EXIT

# 从 config.toml 提取 [db.default] url 值, 经 pg_dsn_dbname 解析数据库名。
# URL 与 key=value 两种格式均支持; 解析失败输出错误并返回非零(调用方须在
# 任何 DB 操作之前检查, 避免"先操作再报错"留下中间状态)。
# 注: pg_toml_url 同时负责剥离 TOML 行尾内联注释(review W1)。
pg_dbname() {
  local cfg="$ROOT/$INSTANCE/config.toml" url
  url="$(pg_toml_url "$cfg")"
  [ -n "$url" ] || { echo "backup-db: $cfg 未配置 [db.default].url" >&2; return 1; }
  pg_dsn_dbname "$url"
}

pg_user() {
  local user="${POSTGRES_USER:-}"
  if [ -z "$user" ] && [ -f "$ROOT/.env" ]; then
    user="$(grep -E '^POSTGRES_USER=' "$ROOT/.env" | head -1 | cut -d= -f2- || true)"
  fi
  echo "${user:-yourtj}"
}

pg_require_config "$ROOT/$INSTANCE/config.toml"
pg_require_converted_source "$ROOT/$INSTANCE/config.toml"
# 解析失败时 pg_dbname 已输出错误并返回非零(set -e 下即终止),
# 与 sync-db-from-main.sh 的 pg_dbname || exit 1 语义一致。
PG_DB="$(pg_dbname)" || exit 1
PG_USER="$(pg_user)"
TMP="$TMP_DIR/backup-${PG_DB}.sql.gz"
# 脱敏 flag 是备份的前置依赖: 脚本缺失/执行失败/输出为空都必须硬失败。
# 进程替换(< <(...))里的失败不会触发 set -e, 会静默产出未脱敏备份(issue #1284)。
FEED_PRIVACY="$SCRIPT_DIR/feed-privacy.py"
[ -f "$FEED_PRIVACY" ] || { echo "backup-db: $FEED_PRIVACY not found" >&2; exit 1; }
FEED_FLAGS_RAW="$(python3 "$FEED_PRIVACY" --pg-flags)" || { echo "backup-db: feed-privacy.py 提取脱敏 flag 失败" >&2; exit 1; }
[ -n "$FEED_FLAGS_RAW" ] || { echo "backup-db: feed-privacy.py 返回空脱敏 flag" >&2; exit 1; }
FEED_PG_FLAGS=()
while IFS= read -r flag; do
  [ -n "$flag" ] && FEED_PG_FLAGS+=("$flag")
done <<< "$FEED_FLAGS_RAW"

if docker exec "$PG_CONTAINER" pg_dump --exclude-table-data=public.shared_flow --exclude-table-data=public.shared_kv --exclude-table-data=public.shared_feed_session --exclude-table-data=public.shared_captcha --exclude-table-data=public.shared_request_window "${FEED_PG_FLAGS[@]}" -U "$PG_USER" -d "$PG_DB" | gzip -c > "$TMP"; then
  if [ ! -s "$TMP" ] || ! gzip -t "$TMP"; then
    echo "backup-db: pg_dump produced empty or invalid gzip for $PG_DB" >&2
    exit 1
  fi
  chmod 0600 "$TMP"
  mv -f "$TMP" "$BACKUP_DIR/pg-${PG_DB}-${TS}.sql.gz"
  echo "backup-db: $INSTANCE pg dump ($PG_DB) backed up (gzip, 0600)"
else
  echo "backup-db: pg_dump failed for $PG_DB" >&2
  exit 1
fi
# 清理旧 PG 备份(兼容历史未压缩 .sql 与新 .sql.gz, 每库保留 KEEP 份;
# nullglob 避免无历史 .sql 文件时未匹配 glob 让 ls 返回 2 中断备份)
shopt -s nullglob
PG_BACKUPS=( "$BACKUP_DIR"/pg-"${PG_DB}"-*.sql.gz "$BACKUP_DIR"/pg-"${PG_DB}"-*.sql )
shopt -u nullglob
if [ "${#PG_BACKUPS[@]}" -gt "$KEEP" ]; then
  ls -1t "${PG_BACKUPS[@]}" | tail -n +$((KEEP + 1)) | xargs -r rm -f
fi
echo "backup-db: $INSTANCE pg backups done (keep $KEEP)"
