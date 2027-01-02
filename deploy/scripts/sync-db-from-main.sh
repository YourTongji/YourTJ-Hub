#!/usr/bin/env bash
# sync-db-from-main.sh — dev 实例从 main 同步一致性数据快照(单向)。
# Rebuild dev from the PostgreSQL snapshot, including file metadata.
# usage: sync-db-from-main.sh
set -euo pipefail

ROOT="${YOURTJ_ROOT:-/opt/yourtj}"
ENV_FILE="$ROOT/.env"
COMPOSE_FILE="$ROOT/docker-compose.yaml"

# 共享 PostgreSQL DSN 解析库(支持 postgres:// URL 与 key=value 两种格式, issue #134)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pgdsn.sh
source "$SCRIPT_DIR/pgdsn.sh"

# 从实例 config.toml 提取 [db.default] url 并解析数据库名(URL / key=value 均可)。
# 解析失败输出错误并返回非零。
# 注: pg_toml_url 同时负责剥离 TOML 行尾内联注释(review W1)。
pg_dbname() {
  local cfg="$1" url
  url="$(pg_toml_url "$cfg")"
  [ -n "$url" ] || { echo "sync-db: $cfg 未配置 [db.default].url" >&2; return 1; }
  pg_dsn_dbname "$url"
}

pg_require_config "$ROOT/main/config.toml"
pg_require_converted_source "$ROOT/main/config.toml"
pg_require_config "$ROOT/dev/config.toml"
MAIN_PG="$(pg_dbname "$ROOT/main/config.toml")" || exit 1
DEV_PG="$(pg_dbname "$ROOT/dev/config.toml")" || exit 1
if [ "$MAIN_PG" = "$DEV_PG" ]; then
  echo "sync-db: refusing to overwrite source database" >&2
  exit 1
fi

docker compose --env-file "$ENV_FILE" -f "$COMPOSE_FILE" stop dev >/dev/null

echo "sync-db: PG mode ($MAIN_PG -> $DEV_PG)"
  # 参数化(review S3): dbname 经 psql -v 变量传递, :"devpg" 由 psql 做
  # SQL 标识符引用(内部引号转义), 消除 dbname 插值进 SQL 字符串的注入面。
  # 注(fix #163 回归): psql -c 传入的 SQL 不做 psql 变量插值(官方文档:
  # -c 内容必须可被服务端完整解析、不含 psql 特有特性), :"devpg" 会被
  # 原样发给服务端报 syntax error at or near ":"; SQL 必须经 stdin 喂给
  # psql(:var 插值仅在 stdin/-f/交互输入路径生效)。ON_ERROR_STOP=1 保证
  # 任一语句失败立即非零退出, 配合 set -e 阻断后续部署。
  docker exec -i yourtj-postgres psql -U yourtj -d postgres \
    -v devpg="$DEV_PG" -v ON_ERROR_STOP=1 >/dev/null <<'SQL'
DROP DATABASE IF EXISTS :"devpg";
CREATE DATABASE :"devpg";
SQL
  # 命令注入防护(review S3): dbname 经环境变量(-e)传入容器, 内层 sh -c
  # 只做变量展开不做语法解析, 恶意 dbname(如 %22%3B touch /tmp/PWN %3B)
  # 无法逃逸引号执行任意命令; 管道两侧的 $MAIN_PG/$DEV_PG 均由容器内
  # shell 从环境变量读取, 而非拼接进命令字符串。
  docker exec -e MAIN_PG="$MAIN_PG" -e DEV_PG="$DEV_PG" yourtj-postgres sh -c \
    'set -euo pipefail; pg_dump --exclude-table-data=public.feed_seen_state --exclude-table-data=public.feed_new_topic_outcome --exclude-table-data=public.feed_action_result --exclude-table-data=public.feed_actor_work --exclude-table-data=public.feed_period_progress --exclude-table-data=public.feed_owner --exclude-table-data=public.topic_view_fact --exclude-table-data=public.topic_action_credit --exclude-table-data=public.feed_serve_log --exclude-table-data=public.feed_page_observation --exclude-table-data=public.feed_event_log --exclude-table-data=public.feed_experiment_assignment --exclude-table-data=public.feed_user_daily --exclude-table-data=public.feed_candidate_sample --exclude-table-data=public.feed_rank_snapshot --exclude-table-data=public.feed_state --exclude-table-data=public.topic_rank_schedule --exclude-table-data=public.shared_flow --exclude-table-data=public.shared_kv --exclude-table-data=public.shared_feed_session --exclude-table-data=public.shared_captcha --exclude-table-data=public.shared_request_window --exclude-table-data=public.campus_identity_bindings --exclude-table-data=public.campus_identity_reservations -U yourtj -d "$MAIN_PG" | psql -v ON_ERROR_STOP=1 -U yourtj -d "$DEV_PG"' >/dev/null
  # Copied production Agent credentials are disabled before dev can start.
  docker exec -i yourtj-postgres psql -U yourtj -d "$DEV_PG" -v ON_ERROR_STOP=1 >/dev/null <<'SQL'
DO $isolate$
DECLARE target_column text; target_table text;
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='topics' AND column_name='rank_ready') THEN
    UPDATE topics SET rank_ready=false;
  END IF;
  IF to_regclass('public.agents') IS NOT NULL THEN
    UPDATE agents SET enabled=0, token_hash='';
    FOREACH target_column IN ARRAY ARRAY['secret_ciphertext','previous_secret_ciphertext','webhook_authorization_ciphertext','webhook_paused_reason'] LOOP
      IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='agents' AND column_name=target_column) THEN
        EXECUTE format('UPDATE agents SET %I = %L', target_column, '');
      END IF;
    END LOOP;
    FOREACH target_column IN ARRAY ARRAY['events_enabled','webhook_enabled'] LOOP
      IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='agents' AND column_name=target_column) THEN
        EXECUTE format('UPDATE agents SET %I = false', target_column);
      END IF;
    END LOOP;
  END IF;
  IF to_regclass('public.task_queue') IS NOT NULL THEN
    UPDATE task_queue SET status=3,last_error='snapshot_instance_isolation' WHERE type LIKE 'agent-interaction.%' OR type LIKE 'agent-webhook.%';
  END IF;
  FOREACH target_table IN ARRAY ARRAY['agent_event_replay_states','agent_publications','agent_interaction_intents','agent_events','agent_webhook_deliveries','agent_webhook_attempts','agent_write_idempotency'] LOOP
    IF to_regclass('public.' || target_table) IS NOT NULL THEN EXECUTE format('DELETE FROM %I', target_table); END IF;
  END LOOP;
END
$isolate$;
SQL
  python3 "$SCRIPT_DIR/rotate-agent-epoch.py" "$ROOT/dev/storage/agent-state" --isolate
  echo "sync-db: dev PG db synced from main"
chown -R 1000:1000 "$ROOT/dev/storage" 2>/dev/null || true
