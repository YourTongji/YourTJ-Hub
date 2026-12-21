#!/usr/bin/env python3
"""render_config_test.py — deploy/render_config.py 的单元测试（assert 风格，仿 pgdsn_test.sh）。

运行: python3 deploy/render_config_test.py  （退出码非 0 = 失败，无需外部依赖）
覆盖: token 解析 / 占位替换 / TOML 转义 / 残留拒绝 / 空必需值拒绝 / allow-empty 白名单 /
      PG_DSN dbname 跨库校验 / stdout 纯 TOML / example↔tmpl 键集一致性 / dev 端到端渲染。
"""

from __future__ import annotations

import os
import re
import subprocess
import sys
import tempfile
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import render_config as rc  # noqa: E402

PASS = 0
FAIL = 0


def check(desc, cond):
    global PASS, FAIL
    if cond:
        PASS += 1
        print(f"ok  - {desc}")
    else:
        FAIL += 1
        print(f"FAIL- {desc}")


def check_eq(desc, want, got):
    check(f"{desc}: want {want!r}, got {got!r}", want == got)


def expect_exit(desc, fn):
    try:
        fn()
        check(desc, False)
    except SystemExit:
        check(desc, True)


# --- 1. token 解析与渲染（string / array / 转义） ---
tmpl_src = "url = {{SERVER_URL}}\narr = {{TRUSTED_PROXIES}}\ntxt = {{GH_SECRET}}\n"
check_eq(
    "tokens_in 收集",
    {"SERVER_URL", "TRUSTED_PROXIES", "GH_SECRET"},
    rc.tokens_in(tmpl_src),
)

out = rc.render(
    tmpl_src,
    {
        "SERVER_URL": "https://f.yourtj.de",
        "TRUSTED_PROXIES": ["172.16.0.0/12", "::1"],
        "GH_SECRET": 'p"a\\b\nc',
    },
)
parsed = tomllib.loads(out)
check_eq("string 渲染", "https://f.yourtj.de", parsed["url"])
check_eq("array 渲染", ["172.16.0.0/12", "::1"], parsed["arr"])
check_eq("转义保留(引号/反斜杠/换行)", 'p"a\\b\nc', parsed["txt"])

# --- 2. 残留 / 未知 token 拒绝 ---
expect_exit(
    "未知 token 应失败",
    lambda: rc.render("a = {{SERVER_URL}}\nbad = {{UNKNOWN}}", {"SERVER_URL": "x"}),
)
expect_exit("残留 {{ 应失败", lambda: rc.render('a = "x{{BROKEN"', {}))
expect_exit(
    "渲染后仍含 }} 应失败",
    lambda: rc.render("a = {{SERVER_URL}} }}\n", {"SERVER_URL": "x"}),
)

# --- 2.5 PG_DSN dbname 解析与跨库校验 ---
check_eq(
    "dsn key=value 解析",
    "yourtj_dev",
    rc.dsn_dbname(
        "host=postgres user=yourtj password=x dbname=yourtj_dev port=5432 sslmode=disable"
    ),
)
check_eq(
    "dsn URL 解析",
    "yourtj_main",
    rc.dsn_dbname("postgres://yourtj:x@postgres:5432/yourtj_main?sslmode=disable"),
)
check_eq(
    "dsn URL 空库返回 None", None, rc.dsn_dbname("postgres://yourtj:x@postgres:5432")
)
check_eq("dsn 空串返回 None", None, rc.dsn_dbname(""))
check_eq("dsn 无 dbname 返回 None", None, rc.dsn_dbname("host=postgres user=yourtj"))

inst_dev = {"pg_dbname": "yourtj_dev"}
rc.validate_pg_dsn({"PG_DSN": "host=x dbname=yourtj_dev"}, inst_dev)  # 不抛
expect_exit(
    "PG_DSN dbname 与实例不符应拒绝",
    lambda: rc.validate_pg_dsn({"PG_DSN": "host=x dbname=yourtj_main"}, inst_dev),
)
expect_exit(
    "PG_DSN 无法解析 dbname 应拒绝",
    lambda: rc.validate_pg_dsn({"PG_DSN": "host=x port=5432"}, inst_dev),
)

# --- 3. 真实模板 token 分类与空值 fail-closed ---
fake_instance = {
    "instance": "dev",
    "server_url": "https://dev.yourtj.de",
    "trusted_proxies": ["172.16.0.0/12"],
    "pg_dbname": "yourtj_dev",
}
with open(rc.DEFAULT_TMPL, encoding="utf-8") as f:
    real_tmpl = f.read()
real_tokens = rc.tokens_in(real_tmpl)


# --- 3.0 app 本地模板 ⊆ deploy 模板：app 会读的配置节必须能出现在实例渲染产物里 ---
# 回归 #1188: config.templ.toml 早就有 [passkeys]，deploy/config.toml.tmpl 却没有，
# 于是每次部署渲染出的 config.toml 都不含该节，dev 的 Passkey 开关永远无法打开。
# 这条断言先于各节的取值断言，缺节时报明确失败而不是 KeyError。
def dummy_render_keys(text):
    return rc.flatten_keys(tomllib.loads(rc.dummy_render(text)))


app_templ_path = os.path.join(
    HERE, "..", "apps", "gooseforum", "app", "bundles", "preferences", "config.templ.toml"
)
with open(app_templ_path, encoding="utf-8") as f:
    app_templ_keys = dummy_render_keys(f.read())
missing_from_deploy = sorted(app_templ_keys - dummy_render_keys(real_tmpl))
check(
    f"deploy 模板覆盖 app 本地模板的全部配置键（缺: {missing_from_deploy}）",
    not missing_from_deploy,
)
required_nonempty = sorted(real_tokens - rc.INSTANCE_TOKENS - rc.optional_tokens("dev"))
check(
    "模板必需非空 secret 含 SIGNING_KEY/PG_DSN/MEILI/WIKI",
    {"SIGNING_KEY", "PG_DSN", "MEILI_MASTER_KEY", "WIKI_WEBHOOK_SECRET"}
    <= set(required_nonempty),
)
check(
    "main 的 GH_CLIENT_ID 必填（不在 allow-empty）",
    "GH_CLIENT_ID" not in rc.optional_tokens("main"),
)
check("dev 的 GH_CLIENT_ID 允许空", "GH_CLIENT_ID" in rc.optional_tokens("dev"))
check(
    "Google OAuth 凭据在 main/dev 均允许空",
    {"GOOGLE_CLIENT_ID", "GOOGLE_CLIENT_SECRET"}
    <= rc.optional_tokens("main")
    and {"GOOGLE_CLIENT_ID", "GOOGLE_CLIENT_SECRET"}
    <= rc.optional_tokens("dev"),
)

check("Apple login credentials are optional", {"APPLE_CLIENT_ID", "APPLE_TEAM_ID", "APPLE_KEY_ID", "APPLE_PRIVATE_KEY_BASE64"} <= rc.optional_tokens("main"))

env_empty = {tok: "" for tok in real_tokens}
expect_exit(
    "空必需 secret 应拒绝（dev）",
    lambda: rc.build_values(
        "dev", fake_instance, env_empty, real_tokens, rc.optional_tokens("dev")
    ),
)

# --- 4. allow-empty 白名单生效 + main GH 必填 ---
env_partial = dict(env_empty)
env_partial.update(
    {
        "SIGNING_KEY": "s" * 32,
        "PG_DSN": "host=postgres user=yourtj dbname=yourtj_dev port=5432 sslmode=disable",
        "MEILI_MASTER_KEY": "m" * 32,
        "WIKI_WEBHOOK_SECRET": "w" * 64,
    }
)
values, summary = rc.build_values(
    "dev", fake_instance, env_partial, real_tokens, rc.optional_tokens("dev")
)
check_eq("dev 空 GH_CLIENT_ID 渲染为空串", "", values.get("GH_CLIENT_ID", "<missing>"))
check_eq("dev 空 GOOGLE_CLIENT_ID 渲染为空串", "", values.get("GOOGLE_CLIENT_ID", "<missing>"))
check_eq("dev 空 AI_API_KEY 渲染为空串", "", values.get("AI_API_KEY", "<missing>"))
check_eq("dev 渲染 signingKey 正确", "s" * 32, values["SIGNING_KEY"])
secret_toks = {t for t, _, src in summary if src == "secret"}
check(
    "summary 标记 secret",
    "SIGNING_KEY" in secret_toks and "GH_CLIENT_ID" not in secret_toks,
)
# summarize() 输出（stderr）不得含任何 secret 值或前缀（防日志泄露部分密钥）
import contextlib
import io

buf = io.StringIO()
with contextlib.redirect_stderr(buf):
    rc.summarize(summary)
sum_text = buf.getvalue()
check(
    "summarize 输出不含 secret 值前缀",
    "s" * 4 not in sum_text and "Ov23" not in sum_text,
)
check("summarize 输出含键名与长度", "SIGNING_KEY" in sum_text and "len=32" in sum_text)

# Native channels remain disabled without credentials and preserve escaped server secrets.
native_empty = tomllib.loads(rc.render(real_tmpl, values))["push"]
check_eq("unconfigured APNs path", "", native_empty["apns"]["key_path"])
check_eq("unconfigured JPush secret", "", native_empty["jpush"]["master_secret"])
push_values = {**values, "APNS_KEY_PATH": "/app/storage/push/AuthKey.p8", "APNS_KEY_ID": "KEY", "APNS_TEAM_ID": "TEAM", "APNS_BUNDLE_ID": "tj.yourtj.forumApp", "APNS_ENVIRONMENT": "production", "JPUSH_APP_KEY": "test-app-key", "JPUSH_MASTER_SECRET": 'test-secret"with\\escapes'}
native = tomllib.loads(rc.render(real_tmpl, push_values))["push"]
check_eq("production APNs environment", "production", native["apns"]["environment"])
check_eq("JPush secret round trip", push_values["JPUSH_MASTER_SECRET"], native["jpush"]["master_secret"])

# Shared engine ownership: main can maintain; dev snapshots cannot execute writes.
for instance_name, expected in [("dev", False), ("main", True)]:
    instance = rc.load_instance(instance_name, rc.DEFAULT_INSTANCES_DIR)
    flags, _ = rc.build_values(instance_name, instance, {}, {"SEARCH_MAINTENANCE_ENABLED"}, set())
    check_eq(f"{instance_name} index maintenance ownership", expected, flags["SEARCH_MAINTENANCE_ENABLED"])
    rendered_flag = tomllib.loads(rc.render("enabled = {{SEARCH_MAINTENANCE_ENABLED}}", flags))
    check_eq(f"{instance_name} maintenance renders a TOML bool", expected, rendered_flag["enabled"])

# Per-instance local SQLite backup retention: main keeps 3 local copies; dev disables redundant file.db backups.
for instance_name, want_enabled, want_keep in [("main", True, 3), ("dev", False, 1)]:
    instance = rc.load_instance(instance_name, rc.DEFAULT_INSTANCES_DIR)
    bvals, _ = rc.build_values(instance_name, instance, {}, {"DB_BACKUP_SQLITE", "DB_BACKUP_KEEP"}, set())
    check_eq(f"{instance_name} db.backupSqlite", want_enabled, bvals["DB_BACKUP_SQLITE"])
    check_eq(f"{instance_name} db.keep", want_keep, bvals["DB_BACKUP_KEEP"])
    rendered_b = tomllib.loads(rc.render("backupSqlite = {{DB_BACKUP_SQLITE}}\nkeep = {{DB_BACKUP_KEEP}}", bvals))
    check_eq(f"{instance_name} rendered backupSqlite", want_enabled, rendered_b["backupSqlite"])
    check_eq(f"{instance_name} rendered keep", want_keep, rendered_b["keep"])
for bad_keep in (0, -1, True, "3"):
    expect_exit(
        f"invalid db_backup.keep ({bad_keep!r}) rejected",
        lambda bad_keep=bad_keep: rc.build_values(
            "main", {**fake_instance, "db_backup": {"keep": bad_keep}}, {}, {"DB_BACKUP_KEEP"}, set()
        ),
    )

# Real instance metadata must preserve enabled feeds across deployments.
# Feed ranking/for_you/metrics come from instances/*.json
# (main: ranking #1307, for_you+metrics #1308 — both instances currently True).
for instance_name, expected in [("dev", True), ("main", True)]:
    instance = rc.load_instance(instance_name, rc.DEFAULT_INSTANCES_DIR)
    feed_env = {
        **env_partial,
        "PG_DSN": f"host=postgres user=yourtj dbname={instance['pg_dbname']} port=5432 sslmode=disable",
        "GH_CLIENT_ID": "test-github-client",
        "GH_CLIENT_SECRET": "test-github-secret",
    }
    feed_values, _ = rc.build_values(
        instance_name, instance, feed_env, real_tokens, rc.optional_tokens(instance_name)
    )
    feed_config = tomllib.loads(rc.render(real_tmpl, feed_values))
    check_eq(
        f"{instance_name} rendered ranking/recommendation/metrics switches",
        (expected, expected, expected),
        (
            feed_config["ranking"]["enabled"],
            feed_config["feed"]["for_you"]["enabled"],
            feed_config["feed"]["metrics"]["enabled"],
        ),
    )
    check_eq(f"{instance_name} default-entry rollout", 20, feed_config["feed"]["for_you"]["rollout_percent"])
    check_eq(f"{instance_name} raw retention", 30, feed_config["feed"]["metrics"]["raw_retention_days"])
    if instance_name == "dev":
        check_eq(
            "dev uses its own active experiment period and salt",
            ("dev-for-you-v1", "dev-for-you-v1"),
            (feed_config["feed"]["experiments"]["period"], feed_config["feed"]["experiments"]["salt"]),
        )

# Passkey relying-party identity is public through the well-known association documents,
# so it is instance metadata (reviewed in JSON), never a secret env value.
passkey_tokens = {t for t in real_tokens if t.startswith("PASSKEY_")}
check(
    "passkey tokens come from instance metadata, not secrets",
    passkey_tokens <= rc.INSTANCE_TOKENS and not (passkey_tokens & rc.BASE_OPTIONAL_TOKENS),
)

# Both instances render a passkeys section; neither is enabled until its signing owners confirm
# identities, and each RP ID stays inside its own hostname boundary.
for instance_name, expected_rp_id in [("dev", "dev.yourtj.de"), ("main", "f.yourtj.de")]:
    instance = rc.load_instance(instance_name, rc.DEFAULT_INSTANCES_DIR)
    passkey_env = {
        **env_partial,
        "PG_DSN": f"host=postgres user=yourtj dbname={instance['pg_dbname']} port=5432 sslmode=disable",
        "GH_CLIENT_ID": "test-github-client",
        "GH_CLIENT_SECRET": "test-github-secret",
    }
    passkey_values, _ = rc.build_values(
        instance_name, instance, passkey_env, real_tokens, rc.optional_tokens(instance_name)
    )
    passkey_cfg = tomllib.loads(rc.render(real_tmpl, passkey_values))["passkeys"]
    check_eq(f"{instance_name} passkeys ship disabled", False, passkey_cfg["enabled"])
    check_eq(f"{instance_name} uses only its configured Harmony identity",
             instance.get("passkeys", {}).get("harmony_app_identifier", ""), passkey_cfg["harmony_app_identifier"])
    harmony_instance = {**instance, "passkeys": {
        **instance.get("passkeys", {}), "harmony_app_identifier": "1234567890",
    }}
    harmony_values, _ = rc.build_values(
        instance_name, harmony_instance, passkey_env, real_tokens, rc.optional_tokens(instance_name)
    )
    harmony_config = tomllib.loads(rc.render(real_tmpl, harmony_values))["passkeys"]
    check_eq(f"{instance_name} preserves Harmony app identity", "1234567890", harmony_config["harmony_app_identifier"])
    check_eq(f"{instance_name} pins its own RP ID", expected_rp_id, passkey_cfg["rp_id"])
    check_eq(
        f"{instance_name} web origin stays on the instance hostname",
        [instance["server_url"]],
        passkey_cfg["web_origins"],
    )
    # Signing identities are deliberately not asserted here: filling them is the documented
    # next step once the iOS/Android owners confirm them, and only `enabled` gates the feature.

# Disabled passkeys skip identity validation; enabled ones mirror LoadConfig fail-closed so a
# malformed config is rejected at render time instead of surfacing as a silent "disabled" status.
valid_passkeys = {
    "PASSKEY_ENABLED": True,
    "PASSKEY_RP_ID": "dev.yourtj.de",
    "PASSKEY_DISPLAY_NAME": "YourTJ",
    "PASSKEY_WEB_ORIGINS": ["https://dev.yourtj.de"],
    "PASSKEY_APPLE_TEAM_ID": "ABCDE12345",
    "PASSKEY_IOS_BUNDLE_ID": "tj.yourtj.forumApp",
    "PASSKEY_ANDROID_PACKAGE_NAME": "tj.yourtj.forum_app",
    "PASSKEY_ANDROID_SHA256_CERT_FINGERPRINTS": ["AB:" * 31 + "CD"],
}
rc.validate_passkeys({"PASSKEY_ENABLED": False})  # disabled: identity values may stay empty
rc.validate_passkeys(valid_passkeys)  # colon-separated fingerprint is accepted
rc.validate_passkeys(
    {**valid_passkeys, "PASSKEY_ANDROID_SHA256_CERT_FINGERPRINTS": ["ab" * 32]}
)  # compact lowercase hex is accepted
rc.validate_passkeys(
    {**valid_passkeys, "PASSKEY_WEB_ORIGINS": ["https://app.dev.yourtj.de"]}
)  # a subdomain of the RP ID is allowed, as in the Go validator
for desc, override in [
    ("missing RP ID", {"PASSKEY_RP_ID": ""}),
    ("missing display name", {"PASSKEY_DISPLAY_NAME": ""}),
    ("missing web origin", {"PASSKEY_WEB_ORIGINS": []}),
    ("malformed Apple Team ID", {"PASSKEY_APPLE_TEAM_ID": "short"}),
    ("missing iOS bundle ID", {"PASSKEY_IOS_BUNDLE_ID": ""}),
    ("missing Android package name", {"PASSKEY_ANDROID_PACKAGE_NAME": ""}),
    ("no Android fingerprint", {"PASSKEY_ANDROID_SHA256_CERT_FINGERPRINTS": []}),
    ("non-hex Android fingerprint", {"PASSKEY_ANDROID_SHA256_CERT_FINGERPRINTS": ["not-hex"]}),
    ("short Android fingerprint", {"PASSKEY_ANDROID_SHA256_CERT_FINGERPRINTS": ["abcd"]}),
    ("web origin outside the RP ID", {"PASSKEY_WEB_ORIGINS": ["https://evil.example"]}),
    ("non-HTTPS web origin", {"PASSKEY_WEB_ORIGINS": ["http://dev.yourtj.de"]}),
    ("web origin with a path", {"PASSKEY_WEB_ORIGINS": ["https://dev.yourtj.de/settings"]}),
    ("web origin carrying userinfo", {"PASSKEY_WEB_ORIGINS": ["https://u:p@dev.yourtj.de"]}),
    ("web origin carrying a query", {"PASSKEY_WEB_ORIGINS": ["https://dev.yourtj.de/?x=1"]}),
]:
    expect_exit(
        f"enabled passkeys reject {desc}",
        lambda override=override: rc.validate_passkeys({**valid_passkeys, **override}),
    )

# main 场景: GH 凭据未设 → 必须失败（fail-closed 生产）
fake_main = {
    "instance": "main",
    "server_url": "https://f.yourtj.de",
    "trusted_proxies": ["172.16.0.0/12"],
    "pg_dbname": "yourtj_main",
}
expect_exit(
    "main 缺 GH_CLIENT_SECRET 应拒绝",
    lambda: rc.build_values(
        "main", fake_main, env_partial, real_tokens, rc.optional_tokens("main")
    ),
)

# OIDC issuer is derived from instance metadata, never a database snapshot or secret.
for instance in (fake_instance, fake_main):
    values, _ = rc.build_values("dev", instance, {}, {"OIDC_ISSUER"}, set())
    check_eq("instance OIDC issuer", instance["server_url"] + "/api/oauth", values["OIDC_ISSUER"])

# --- 5. example ↔ tmpl 键集一致性（仓库实际文件） ---
rc_ok = rc.main(["compare-example"])
check("compare-example: example 键集覆盖 tmpl", rc_ok == 0)

# --- 6. dev 端到端渲染（CLI 子进程, 注入完整 env）: 产物可解析、值正确、无残留 ---
with tempfile.TemporaryDirectory() as td:
    out_path = os.path.join(td, "config.toml")
    env_full = dict(os.environ)
    env_full.update(
        {
            "SIGNING_KEY": "k" * 32,
            "PG_DSN": "host=postgres user=yourtj password=x dbname=yourtj_dev port=5432 sslmode=disable",
            "MEILI_MASTER_KEY": "m" * 32,
            "WIKI_WEBHOOK_SECRET": "w" * 64,
        }
    )
    proc = subprocess.run(
        [
            sys.executable,
            os.path.join(HERE, "render_config.py"),
            "render",
            "--env",
            "dev",
            "--out",
            out_path,
        ],
        env=env_full,
        capture_output=True,
        text=True,
    )
    check(
        f"dev 渲染 exit 0（stderr: {proc.stderr.strip()[:60]}）", proc.returncode == 0
    )
    if proc.returncode == 0:
        with open(out_path, encoding="utf-8") as f:
            cfg = tomllib.loads(f.read())
        check_eq("dev OIDC enabled", True, cfg["oidc"]["enabled"])
        check_eq("dev OIDC issuer", "https://dev.yourtj.de/api/oauth", cfg["oidc"].get("issuer"))
        check_eq("mobile callback", ["yourtj://callback"], cfg["oidc"]["clients"][0]["redirect_uris"])
        check_eq("dev server_url", "https://dev.yourtj.de", cfg["server"]["url"])
        check_eq("dev github client_id 空", "", cfg["github"]["client_id"])
        check_eq("dev signingKey", "k" * 32, cfg["app"]["signingKey"])
        dbname = cfg["db"]["default"]["url"].split("dbname=")[1].split()[0]
        check_eq("dev dsn dbname", "yourtj_dev", dbname)
        rendered_txt = open(out_path, encoding="utf-8").read()
        check(
            "dev 产物无 {{ 残留", "{{" not in rendered_txt and "}}" not in rendered_txt
        )
    # stderr 诊断不得包含 secret 值前缀
    check(
        "stderr 不含 secret 前缀",
        "k" * 4 not in proc.stderr and "Ov23" not in proc.stderr,
    )

    # 6.5 stdout 模式（--out -）: stdout 只含 TOML, 诊断全在 stderr
    proc_stdout = subprocess.run(
        [
            sys.executable,
            os.path.join(HERE, "render_config.py"),
            "render",
            "--env",
            "dev",
            "--out",
            "-",
        ],
        env=env_full,
        capture_output=True,
        text=True,
    )
    check("stdout 模式 exit 0", proc_stdout.returncode == 0)
    if proc_stdout.returncode == 0:
        stdout_cfg = tomllib.loads(proc_stdout.stdout)
        check(
            "stdout 是纯 TOML（可解析）",
            stdout_cfg["server"]["url"] == "https://dev.yourtj.de",
        )
    check("stdout 模式诊断在 stderr", "render:" in proc_stdout.stderr)

    # 6.6 跨库 DSN（dev 指向 yourtj_main）端到端拒绝
    env_cross = dict(env_full)
    env_cross["PG_DSN"] = (
        "host=postgres user=yourtj password=x dbname=yourtj_main port=5432 sslmode=disable"
    )
    proc_cross = subprocess.run(
        [
            sys.executable,
            os.path.join(HERE, "render_config.py"),
            "render",
            "--env",
            "dev",
            "--out",
            "-",
        ],
        env=env_cross,
        capture_output=True,
        text=True,
    )
    check("跨库 DSN 端到端拒绝（exit != 0）", proc_cross.returncode != 0)
    check("跨库错误信息含 dbname", "dbname" in proc_cross.stderr)

SQLITE_DAILY_BACKUP = {
    "migration": "on",
    "backupSqlite": True,
    "backupDir": "./storage/databasebackup/",
    "keep": 3,
    "spec": "0 3 * * *",
}
DEFAULT_DB_POOL = {
    "maxIdleConnections": 8,
    "maxOpenConnections": 20,
    "maxLifeSeconds": 300,
}
FILE_DB_POOL = {
    "maxIdleConnections": 3,
    "maxOpenConnections": 5,
    "maxLifeSeconds": 300,
}


def render_deployed_config(env_name, dbname, extra):
    with tempfile.TemporaryDirectory() as td:
        out_path = os.path.join(td, "config.toml")
        env_full = dict(os.environ)
        env_full.update(
            {
                "SIGNING_KEY": "k" * 32,
                "PG_DSN": (
                    "host=postgres user=yourtj password=x "
                    f"dbname={dbname} port=5432 sslmode=disable"
                ),
                "MEILI_MASTER_KEY": "m" * 32,
                "WIKI_WEBHOOK_SECRET": "w" * 64,
            }
        )
        env_full.update(extra)
        proc = subprocess.run(
            [
                sys.executable,
                os.path.join(HERE, "render_config.py"),
                "render",
                "--env",
                env_name,
                "--out",
                out_path,
            ],
            env=env_full,
            capture_output=True,
            text=True,
        )
        check(
            f"{env_name} daily backup render exit 0 ({proc.stderr.strip()[:80]})",
            proc.returncode == 0,
        )
        if proc.returncode != 0:
            return None
        with open(out_path, encoding="utf-8") as f:
            return tomllib.loads(f.read())


def check_sqlite_daily_backup(label, db, dbname, backup_sqlite=True, keep=3):
    expected = {**SQLITE_DAILY_BACKUP, "backupSqlite": backup_sqlite, "keep": keep}
    for key, want in expected.items():
        check_eq(f"{label} db.{key}", want, db[key])
    check_eq(f"{label} db.default.connection", "postgres", db["default"]["connection"])
    check_eq(
        f"{label} db.default.path",
        "./storage/database/sqlite.db",
        db["default"]["path"],
    )
    for key, want in DEFAULT_DB_POOL.items():
        check_eq(f"{label} db.default.{key}", want, db["default"][key])
    check_eq(f"{label} db.file.connection", "sqlite", db["file"]["connection"])
    check_eq(
        f"{label} db.file.path",
        "./storage/database/file.db",
        db["file"]["path"],
    )
    for key, want in FILE_DB_POOL.items():
        check_eq(f"{label} db.file.{key}", want, db["file"][key])
    if dbname is not None:
        check_eq(
            f"{label} dsn dbname",
            dbname,
            db["default"]["url"].split("dbname=")[1].split()[0],
        )


for env_name, dbname, extra, want_sqlite, want_keep in (
    ("main", "yourtj_main", {"GH_CLIENT_ID": "gh-id", "GH_CLIENT_SECRET": "gh-secret"}, True, 3),
    ("dev", "yourtj_dev", {}, False, 1),
):
    rendered = render_deployed_config(env_name, dbname, extra)
    if rendered is not None:
        check_sqlite_daily_backup(env_name, rendered["db"], dbname, backup_sqlite=want_sqlite, keep=want_keep)

with open(os.path.join(HERE, "config.toml.example"), encoding="utf-8") as example_file:
    example_cfg = tomllib.loads(example_file.read())
check_sqlite_daily_backup("init example", example_cfg["db"], None)
check_eq(
    "init example db url stays a placeholder",
    "REPLACE_POSTGRES_DSN",
    example_cfg["db"]["default"]["url"],
)

# Sliding session defaults: 30d idle TTL, 24h refresh throttle, 180d absolute cap.
for cfg_label, cfg_obj in [("example", example_cfg), ("template", tomllib.loads(rc.dummy_render(real_tmpl)))]:
    check_eq(f"{cfg_label} jwtopt.validTime = 30d", 2592000, cfg_obj["jwtopt"]["validTime"])
    check_eq(f"{cfg_label} jwtopt.refreshInterval = 24h", 86400, cfg_obj["jwtopt"]["refreshInterval"])
    check_eq(f"{cfg_label} jwtopt.maxSessionLifetime = 180d", 15552000, cfg_obj["jwtopt"]["maxSessionLifetime"])

# --- 7. 坏模板端到端拒绝（fail-closed 不产文件） ---
with tempfile.TemporaryDirectory() as td:
    bad_tmpl = os.path.join(td, "bad.tmpl")
    with open(bad_tmpl, "w", encoding="utf-8") as f:
        f.write("url = {{SERVER_URL}}\nleftover = {{STRAY}}\n")
    env_bad = dict(os.environ)
    env_bad.update({"SERVER_URL": "https://x.de"})
    bad_out = os.path.join(td, "out.toml")
    proc = subprocess.run(
        [
            sys.executable,
            os.path.join(HERE, "render_config.py"),
            "render",
            "--env",
            "dev",
            "--tmpl",
            bad_tmpl,
            "--out",
            bad_out,
        ],
        env=env_bad,
        capture_output=True,
        text=True,
    )
    check("坏模板端到端拒绝（exit != 0）", proc.returncode != 0)
    check("坏模板不产出文件", not os.path.exists(bad_out))

# Both production entry points must preserve provider configuration; a config-only
# apply otherwise silently disables push. Dev must not contact production devices.
workflow_dir = os.path.join(HERE, "..", ".github", "workflows")
with open(os.path.join(workflow_dir, "deploy-main.yml")) as f:
    deploy_workflow = f.read()
with open(os.path.join(workflow_dir, "apply-config.yml")) as f:
    apply_workflow = f.read()
push_bindings = re.findall(
    r"^\s+((?:apns|jpush)-[\w-]+): \$\{\{ secrets\.(\w+) \}\}$",
    deploy_workflow,
    re.MULTILINE,
)
check("production deploy exposes push configuration", bool(push_bindings))
for field, secret in push_bindings:
    check(
        f"config apply preserves {field} only for main",
        f"{field}: ${{{{ github.event.inputs.env == 'main' && secrets.{secret} || '' }}}}"
        in apply_workflow,
    )

print(f"\n{'-' * 40}\nrender_config_test: {PASS} passed, {FAIL} failed")
raise SystemExit(1 if FAIL else 0)
