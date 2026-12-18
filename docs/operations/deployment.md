# Deployment & Release

> Doc type: operations
>
> Status: Active (deployment shape decided + runbooks landed)
>
> Owner: Platform maintainers
>
> Last verified: 2026-11-26

## Deployment shape

`Current`: every dev merge automatically requests same-SHA Web and native developer delivery through
[the dev distributor](release-cycles.md). Web does not wait for mobile builds or an extra source-CI gate.

- **Single binary**: `make build` produces `bin/yourtj-hub` (frontend static/dist + GoHTML templates
  go:embed). The binary runs inside a minimal `alpine` container (`deploy/Dockerfile`).
  `Current`: Linux deploy builds use both `CGO_ENABLED=0` and `-tags nodynamic`, matching Make
  and GoReleaser. The AVIF decoder uses its WASM implementation; disabling cgo alone does not
  prevent its optional shared-library loader from introducing a glibc interpreter. Backend CI
  and the deploy build execute the artifact's `--help` in Alpine as UID 1000, read-only and
  without networking before accepting it. This checks runtime loading, not database readiness.
- Runtime deps: **PostgreSQL 16+ is the default deployment database** (`deploy/config.toml.example`
  `[db.default] connection = "postgres"`); SQLite is the local development/test default; the file
  database `[db.file]` stays SQLite; MySQL is **not supported**; optional Meilisearch; optional
  built-in OIDC Provider ([oidc] in config.toml).
- **Image pipeline**: CI builds the single binary and packages it into an OCI image pushed to GHCR
  (`ghcr.io/yourtongji/yourtj-hub:<instance>-<sha>`; repo is public, so servers pull anonymously —
  no registry credentials on the server).
- **Reverse proxy**: public TLS is terminated by the **1Panel reverse proxy** on the host
  (port 80/443), which proxies `f.yourtj.de` → `127.0.0.1:5234` (main) and
  `dev.yourtj.de` → `127.0.0.1:5235` (dev). There is no nginx container in the compose file;
  backend containers bind `127.0.0.1` only, and only 1Panel/SSH is exposed publicly.
- **Trusted proxies**: the binary only trusts `127.0.0.1`/`::1` reverse proxies by default
  (`engine.SetTrustedProxies`). 1Panel reverse-proxies from localhost, so
  `server.trusted_proxies` defaults to `["127.0.0.1", "::1"]` (`deploy/config.toml.example`);
  this lets rate-limit IP attribution use the real client IP via `X-Forwarded-For`
  without trusting arbitrary networks.
- **Two instances on one VM** (Debian 12, ssh `root`), managed as one compose project:
  - `main` — production, `/opt/yourtj/main`
  - `dev` — test line, `/opt/yourtj/dev`
  - DB sync is one-way: dev gets a consistent snapshot of main on each deploy (below).

### Single serving process check

`Current`: one `main` process serves the production database and one `dev` process serves the
development database. Their separate database names and storage directories are environment isolation,
not a multi-replica deployment. The host reverse proxy has one upstream for each environment.

After a deployment, inspect `docker compose ps main dev` in the deployment directory and the
corresponding reverse-proxy upstreams. Each environment must have exactly one serving container and
one upstream. Also account for manually started `serve` processes or other Compose projects before
moving an instance to another host: this Compose inventory cannot detect them. Stop the previous
serving process before routing traffic to its replacement. The application has no distributed
singleton lock that would reject a second serving process automatically.

Sharing PostgreSQL or S3 does not change this boundary. SSE fan-out, process-local caches, in-memory
events and scheduled jobs require separate coordination before replicas can be supported; the
`task_queue` lease only protects tasks using that queue. The current deployment uses the existing
single-process recovery procedure. Any multi-process design needs measured workload evidence and
verification of cross-process invalidation, job ownership, file access and rollback behavior.

### 服务器时区：必须无夏令时

进程按容器/宿主机的系统时区（Go 的 `time.Local`）换算「自然日」。逐日口径不止一处依赖它：
`dailyStats` 用 `time.Now().Format("2006-01-02")` 写日键，内容贡献统计（`/api/admin/stats/*`）
把请求区间换算成本地日边界，并在 SQL 里用**查询时刻的时区偏移**统一作用于整段区间
（`app/models/forum/contributionstats` 的 `localDayExpr`）。只有**无夏令时**的时区才与逐日换算
完全一致：跨 DST 边界会静默错桶，`MaxRangeDays`（366 自然日）的跨度判定也会差 1。

- 部署要求：运行容器的时区必须是固定偏移。UTC 与 `Asia/Shanghai` 都满足；`Europe/*`、
  `America/*` 等有 DST 的时区不满足。
- 当前 compose/Dockerfile 都不设置 `TZ`，容器按镜像默认运行（未挂载 `/etc/localtime`）。
  需要固定到某个偏移时显式设置 `TZ`（如 `TZ: Asia/Shanghai`）；镜像已装 `tzdata`。
- 该前提有测试兜底：`TestDeploymentTimezoneHasNoDST`
  （`apps/gooseforum/app/models/forum/contributionstats/contributionstats_rep_test.go`）在
  Jan/Jul 偏移不一致的时区直接失败，而不是让统计默默给出错误分桶。
- 接口返回的 `coverage.timezone` 就是进程实际使用的时区，管理端界面直接显示；改动部署时区会
  改变管理员看到的分日口径，切换前需说明历史对比口径。

### Foreground event stream

`GET /api/forum/events` holds one authenticated SSE connection for a foreground client. The
single-binary HTTP listener has a 10-second normal write timeout; the stream handler disables that
idle deadline and enforces a five-second deadline for each write. It emits a heartbeat every
15 seconds, rechecks session validity independently every five minutes, closes within one hour
to renew credentials, and rejects new subscriptions while closing active streams before the
five-second server shutdown window. The 1Panel reverse proxy must pass `text/event-stream`
incrementally (`proxy_buffering off` or honor `X-Accel-Buffering: no`) and keep its read timeout
above 30 seconds. Do not cache this endpoint. The first `hello` after each connection explicitly
requires REST reconciliation, so an interrupted stream does not rely on event replay.

The in-process hub is valid for each independently served `main`/`dev` instance described above.
Do not load-balance several serving processes for one forum database until a shared invalidation
transport is installed; otherwise a write on another process cannot reach this stream promptly.
Connection limits are five per user and 10,000 per process; a slow reader whose 64-event queue fills
is disconnected and must reconnect/reconcile. `401` at handshake or `session.invalidated` in-stream
means the forum session is no longer valid; a dropped connection or `503` from a database outage
is a retry condition. No token, message body or notification preview is logged by the stream.
- **Wiki 分站（论坛内嵌）**: wiki 由单二进制直接服务（`/wiki` SSR 视图），无独立部署、无独立
  nginx 容器；旧 VitePress 静态站部署（deploy-wiki.sh / wiki-dist / Waline）已废弃。按 issue
  #219 的用户决策，旧 VitePress 内容不迁移，新原生 Wiki 从空站启动。**存量服务器需退役旧
  wiki 容器/镜像**（旧 bootstrap 流程初始化过的服务器的 compose 仍可能保留
  `wiki-main`/`wiki-dev` 服务定义与运行中的 `yourtj-wiki-main`(127.0.0.1:5284)/
  `yourtj-wiki-dev`(127.0.0.1:5285) 容器）:
  - main CI 部署会先备份并覆盖 `/opt/yourtj/docker-compose.yaml`，随后
    `deploy.sh up -d --remove-orphans` 会停删不再出现在当前 compose 中的旧 wiki 容器。
  - 若要在下次 CI 部署前立即退役：`docker rm -f yourtj-wiki-main yourtj-wiki-dev`
    （`restart: unless-stopped` 不会复活已 `rm` 的容器）；残留镜像手动清理
    `docker images | awk '/yourtj-wiki/{print $3}' | xargs -r docker rmi -f`
    （`deploy.sh` 的镜像清理只保留 `yourtj-hub` 前缀 tag，不含 `yourtj-wiki:*`）。
  - 若反向代理仍把旧 wiki 域名指到 127.0.0.1:5284/5285，退役后需同步摘除路由。

### 静态资产缓存（反向代理注意事项）

单二进制自身负责静态资产与文件下载的缓存头（实现：
`app/http/httputil/cache.go` + `app/http/middleware/browsercache.go`）。
`/assets/*` 与 `/static/*` 的挂载级缓存中间件（`AssetsCache`/`BrowserCache`）
仅在 `app.env=production` 生效，本地/开发响应不带缓存头；`/file/img/*` 与
下方 PWA 文件（`servePWAStatic`）的缓存头不区分环境，恒定输出：

| 路径 | 2xx 响应头 | 说明 |
| --- | --- | --- |
| `/assets/*`（Vite 构建，文件名含内容哈希） | `public, max-age=31536000, immutable`（`AssetsCache`） | 字节变更必然换 URL，二次访问零重验证 |
| `/static/*`（内嵌静态文件） | `public, max-age=18144000`（`BrowserCache`） | 长公共缓存 |
| `/file/img/*`（用户/版面图片） | 公开图按分级 `public, max-age=86400`（头像/官方贴纸/市场）或 `public, max-age=300`（其他公开图），并带强 `ETag`；受限预览与拒绝响应为 `private, no-store` / `no-store`，无 `ETag` | 授权先于缓存头与 `304`；撤下后缓存副本按上述窗口失效 |
| `/sw.js` | `no-cache` | Service Worker 更新必须及时可见 |
| `/manifest.webmanifest` | `public, max-age=3600` | PWA manifest 短缓存 |
| `/`（SSR HTML）与 `/api/*` | 路由自控（多为 `no-store`/无缓存头） | 登录态与动态内容，禁止代理层长缓存 |
| 上述静态挂载的 404/错误 | `no-store`（`DeferCacheHeader` 按最终状态码决定） | 部署回滚窗口不得把缺失 chunk 钉进缓存 |

**反向代理（1Panel/openresty）不得对以上响应追加或覆盖 `cache-control`。**
nginx `add_header` 是追加而非覆盖：一旦代理层再发一个 `Cache-Control`
（典型事故：站点 `proxy/*.conf` 里的 `add_header Cache-Control no-cache`），
浏览器按多个头中最严格语义执行，等价于禁用全部缓存——静态资产每次导航
全量回源，长缓存完全失效。

1Panel 修复路径：网站 → 全部网站 → 站点设置 → 反向代理，逐个编辑代理条目，
删除 `add_header Cache-Control ...` 行（同时检查站点 conf.d 主配置）。
修改保存后 1Panel 自动 reload；手动重载：
`docker exec <openresty容器> nginx -t && docker exec <openresty容器> nginx -s reload`。

部署/变更后验收（每条响应必须只出现一行 `cache-control`）。统一用 GET 探测
（丢弃 body、保留响应头）：`/sw.js` 与 `/` 只注册了 GET 处理器，HEAD
（`curl -I`）会落入 NoRoute 返回 404（HEAD 契约见 `contract_head_http_test.go`）：

```bash
curl -sS -D - -o /dev/null https://f.yourtj.de/assets/assets/<当前entry>.js   # public, max-age=31536000, immutable
curl -sS -D - -o /dev/null https://f.yourtj.de/static/pic/icon.webp           # public, max-age=18144000
curl -sS -D - -o /dev/null https://f.yourtj.de/sw.js                          # no-cache
curl -sS -D - -o /dev/null https://f.yourtj.de/                               # no-store 系（HTML 不缓存）
```

排查技巧：绕过代理直打上游可二分定位注入方——`curl -sI http://127.0.0.1:5234/assets/...`
（宿主机上执行；上游无头而公网有头 ⇒ 代理层注入）。dev 实例同理
（`dev.yourtj.de` → `127.0.0.1:5235`）。

### Status data sources

**Current**：运行状态应用由 Cloudflare 独立提供，论坛侧栏链接到 `https://status.yourtj.de`。
来源配置属于 Worker 的服务端环境变量，不属于论坛实例 TOML 或部署渲染流程。
完整设置、发布与故障验收见 [Cloudflare 状态站部署](status-cloudflare.md)。

### Umami 访问统计与会话回放

生产公共论坛页面由 `apps/gooseforum/resource/templates/layout/app.gohtml` 加载自建 Umami 的
统计脚本与会话记录器；服务端仅在访客未登录、`setting.IsProduction()` 且隐私政策 `enabled=true` 时注入。登录态页面的身份选择及揭示结果不进入统计或回放，配置的注入脚本也不加载。
两份脚本均使用 website id `36750dcd-8c48-46ab-9dfb-2f09cdcef501`：

- `https://umi.yourtj.de/script.js`：页面访问、SPA 路由、基础访问统计与页面性能；模板设置 `data-performance="true"`；
- `https://umi.yourtj.de/recorder.js`：按 Umami 站点配置采样会话回放与热图数据。

统计脚本只放在公共站点布局，管理后台不加载；页面级 CSP 的 `script-src` 只额外允许
`https://umi.yourtj.de`，采集请求复用既有的 HTTPS `connect-src` 放行规则。生产环境的
`/privacy` 页面会在已保存的自定义政策缺少当前 Umami 数据范围时自动追加标准披露；对于仍保存
仓库旧版标准 InsightFlare 披露的配置，渲染时会替换为当前 Umami 披露，避免继续展示已停用服务。
如果 SPA 导航收到 `umamiEnabled` 发生变化的新 payload，前端会强制整页刷新，以卸载或重新加载
统计脚本。配置在真实页面导航或刷新时应用；空闲标签页不轮询完整 `/privacy` 页面。

Umami 服务及其数据库/反向代理配置由站外基础设施管理，本仓库不保存管理员密码、数据库凭据或
API Token。会话回放的采样比例、遮罩等级、最长记录时长、排除区域和数据保留策略应在 Umami
管理端配置，并与站点隐私政策保持一致。

部署或变更后，用 GET 验证两个脚本可达：

```bash
curl -fsSL -o /dev/null -w '%{http_code}\n' https://umi.yourtj.de/script.js
curl -fsSL -o /dev/null -w '%{http_code}\n' https://umi.yourtj.de/recorder.js
```

### 旧 VitePress wiki 内容迁移（GitHub 唯一真实源）

论坛 wiki 内容由公开 GitHub 仓库 `YourTongji/YourTJ-Wiki` 维护（PR 协作编辑），
论坛侧只读投影。旧 VitePress 静态站（`wiki-dist`/`deploy-wiki.sh`）内容如需
保留，迁移到 GitHub 仓库后由同步器自动投影：

1. 旧 VitePress 站点仓库的 `docs/`（Markdown 源文件）按新仓库结构整理：
   顶层目录 = namespace，文件 = 页面，front-matter 的 `title` 作为页面标题
   （旧站路径映射为 `<namespace>/<path>.md`）。
2. 旧站的静态资源（图片/附件）随文件一并提交到仓库。同步器只将 `.md` 作为页面投影，
   但会把页面中的仓库相对资源引用重写为论坛二进制提供的受控
   `/wiki/_assets/<repository-path>` 路由；不需要 GitHub raw URL。相对页面链接保留 `.md`
   源文件后缀，投影后会变为无后缀的 `/wiki/...` 路由。作者语义与路径限制见
   [Wiki authoring](../product/wiki-authoring.md)。
3. 旧站评论区（Waline）数据不迁移；如确有保留价值，导出 Waline 评论 JSON
   后以人工方式并入对应页面的论坛回复流（wiki 无评论表，评论走回复流）。
4. 内容提交、PR 合并后，在管理端 `/admin/wiki` → GitHub 同步面板触发一次
   同步，`/wiki` 导航树核对无误后再退役旧容器与路由（见上文 VitePress 退役）。

### Wiki GitHub 唯一真实源同步

wiki 内容由公开 GitHub 仓库 `YourTongji/YourTJ-Wiki` 维护（PR 协作编辑/审核/历史/贡献者），
论坛只保留只读投影。配置 `[wiki.git]` 后启用（见 `deploy/config.toml.example`）：

```toml
[wiki.git]
repo = "https://github.com/YourTongji/YourTJ-Wiki.git"
branch = "main"
clone_dir = "./storage/wiki-repo"
schedule = "0 3 * * *"      # 每日定时同步（默认 03:00）
webhook_secret = ""         # 兼容旧配置的明文密钥；推荐改用管理端「webhook 验签密钥」设置（securestore 加密落库）
```

- **同步触发**：进程启动时异步同步一次 + 每日定时（`[wiki.git].schedule`，默认
  `0 3 * * *`）+ 管理端 `/admin/wiki` → GitHub 同步面板「立即同步」+ GitHub webhook
  （PR merge = push 事件）。
- **命名空间/页面来源**：命名空间 = 仓库顶层目录名（支持中文等 Unicode 字符，目录
  消失自动删除命名空间）；页面 = 目录内 `.md` 文件（路径去 `.md` 后缀；frontmatter
  `title`/`order`/`description` 驱动页面标题/排序与命名空间描述，`index.md` 的
  description/order 写入命名空间元数据）。任意子目录都会在导航树中保留为可折叠目录节点，
  不要求 `index.md`；`index.md` 存在时仍是该目录下可直接访问的页面。同步完成后会重算页面
  到最近祖先索引页的 `parent_id`，所以目录新增、移动、删除或恢复不会保留已删除的父引用。
- **GitHub webhook 配置**（仓库 Settings → Webhooks → Add webhook）：
  - Payload URL：`https://f.yourtj.de/api/wiki/webhook`（dev 实例用 `https://dev.yourtj.de/api/wiki/webhook`）
  - Content type：`application/json`；Secret：与 webhook 验签密钥一致
    （优先管理端 `/admin/wiki` → 同步面板「Webhook 验签密钥」保存，securestore 加密
    落库；也可用旧 `[wiki.git].webhook_secret` 明文配置）
  - 管理端「Webhook 验签密钥」清除后，即使 config.toml 存在旧明文 `webhook_secret` 也会保持禁用（fail-closed，需删除明文配置才可重新启用）。
  - Events：仅 `push`（PR merge 触发）
  - 验签：`X-Hub-Signature-256` = HMAC-SHA256(secret, body)，验签失败/未配置返回 403/401。
- **运行要求**：服务器需可出站访问 `github.com`（:443）；容器镜像需含 `git` 二进制
  （镜像升级后首次同步会保留仓库原始大小写/Unicode——此前实现做小写归一。对混合
  大小写仓库，首次同步会软删旧的小写路径页面并以仓库实际大小写重建（新 topic，
  原评论/互动不迁移）；当前 `YourTJ-Wiki` 仓库全小写目录，零影响）。
  URL 首段 = 仓库顶层目录名，重命名目录即改变 URL（旧链接不回退解析）。
  （同步用全量 `clone --single-branch` + `fetch` + `reset --hard`，**不使用 pull**；
  全量历史用于页面贡献者统计。存量浅克隆（旧版 `--depth=1`）在下次同步自动
  `fetch --unshallow` 补全历史并重建全部页面贡献者缓存，升级首轮耗时取决于仓库大小）。
- **本地 clone**：默认 `./storage/wiki-repo`（`main`/`dev` 实例各自独立），可被 `[wiki.git].clone_dir` 覆盖。
- **同步记录**：每次同步写入 `wiki_sync_runs`（trigger/status/变更计数/错误），管理端可查最近 20 条；
  同步幂等（正文 sha256 比对），重复同步零变更；软删页面在仓库重新出现时自动恢复（含 topic 生命周期）；
  仓库移除页面 → 页面软删（评论/互动保留），仓库移除顶层目录 → 命名空间自动删除（含贡献者记录）。
- **崩溃恢复**（issue #290）：进程被杀/重启遗留的 `running` 运行行在下次启动、状态读取（管理端
  刷新 `/admin/wiki`）或下次同步开始时统一回收为 `failed`，不会永久禁用手动同步；管理端手动
  同步 accepted 后轮询 `sync/status` + `sync/runs` 直到新 run 行进入终态并刷新页面树（约 5 分钟
  上限，超时提示手动刷新）。
- **重命名/移动（issue #288）**：Git 重命名/移动文件（内容不变）后，同步器按正文 `content_hash`
  唯一匹配收养原页面行——迁移 `path`/`namespace`/`parent_id`、恢复软删并复用原 topic，回复/点赞/
  收藏/订阅与 watcher 通知全部跟随新路径，旧 URL 不再解析（无重定向）。同 hash 多候选（复制）
  或内容同时变化时不做猜测：保持「新建 + 软删旧页」的旧行为（互动保留在旧 topic 上）。

## Server layout (Docker Compose)

/opt/yourtj/
  .env                    # MAIN_PORT/DEV_PORT/MAIN_TAG/DEV_TAG/IMAGE_REPO + POSTGRES_*/MEILI_MASTER_KEY (created by init-server.sh)
  docker-compose.yaml     # main + dev + postgres + meilisearch services (created by init-server.sh)
  config.toml.example     # 人类参考副本（权威模板 = 仓库 deploy/config.toml.tmpl）
  scripts/                # deploy.sh, apply-config.sh, verify-instance.sh, backup-db.sh, sync-db-from-main.sh, pgdsn.sh …
  main/
    config.toml           # production config — CI 渲染产物原子下发，禁止人工 SSH 改（漂移守卫告警）
    .config.sha256        # 最近一次成功下发的 config SHA-256（apply-config/deploy 写入，verify 比对）
    storage/              # file.db + logs (uid 1000); PG 部署时 sqlite.db 不产生
  dev/
    config.toml           # dev config（同上，CI 下发）
    .config.sha256
    storage/
  snapshots/
    main/pg-*.sql.gz      # pre-deploy gzipped pg_dump backups (0600, keep 7) — PostgreSQL 部署
  backup/
    r2.env                # Cloudflare R2 异地备份与加密口令（0600，仅宿主机维护，不入库）
    pgbackrest/           # pgBackRest 配置（0600，挂载给 yourtj-postgres 做连续 WAL 归档与 PITR）

应用按 `[db]` 的 `backupSqlite`、`backupDir` 和 `keep` 做 SQLite 日备份。`main` 渲染为 `backupSqlite = true`、`keep = 3`（保留本地 `file.db` 兜底）；`dev` 渲染为 `backupSqlite = false`、`keep = 1`（dev 每次部署均从 main 覆盖同步，无需重复本地备份）。这和 `backup-db.sh` 部署前 `pg_dump` 的 7 份保留各自独立。

`sync-db-from-main.sh` 把 main 的数据库同步到 dev。同步前不复制旧 dev 库，也不写入 `snapshots/dev-prev`。同步范围、校验，以及停止 dev 服务的时机保持不变。

dev 部署工作流从 `main` 检出渲染这份配置，并安装 `sync-db-from-main.sh`。这两处改动进入该检出后，随后的 dev 部署才会用到它们。生产部署同样从 `main` 检出渲染配置。

生产主库的连续 WAL 归档、PITR 与 Cloudflare R2 加密异地容灾见 [Database backup, WAL archiving & disaster recovery](backup-and-recovery.md)。

## Branch model & CI/CD

- `dev` is the default development branch. Normal CI validates the affected domains independently.
  Every merged push requests the trusted-main dev distributor with that SHA. Web and native branches
  run independently; Web checks current dev head before instance mutation, syncs a consistent main DB
  snapshot and deploys with health checks. The latest pending Web transaction replaces older pending
  work without cancelling an active transaction. It keeps three recent instance image tags.
- Production release preparation and approval are owned by the [release runbook](releases.md).
  A source SHA already in main is built once by GoReleaser. The same Linux binary is used in GHCR;
  production consumes the selected version/RC image by its original SHA-256 digest, backs up the DB, applies configuration and
  waits for health plus exact running binary/image identity. The deployment is a reusable job,
  not an arbitrary tag-dispatch entry. It keeps five recent instance tags and the previous image.
- Source merges alone do not deploy production. The reviewed release-data PR authorizes its frozen
  source, notes and targets; metadata merge SHA and application source SHA are separate.
- Image/config failures restore the previous image/config transaction. This is not a DB rollback;
  assess migration compatibility before any explicit production rollback, and never automatically
  overwrite production data. Release Recover resumes the same approved image.
- Deploy and config apply use the same `instance-mutate-<instance>` concurrency group, queued without
  cancelling an active transaction. The server config lock covers the entire deployment as well.
- Why dev syncs main's db: migrations (`app/migration` AutoMigrate + versioned data migrations) run at
  startup, so each dev deploy rehearses the exact migration the next main deploy will run.
- Config is rendered in CI from `deploy/config.toml.tmpl` + `deploy/instances/<env>.json`
  + GitHub Environments secrets, and applied to the server as an artifact (`CONFIG_FILE`
  on image deploys, or the standalone `Apply / instance config` workflow / `config-drift-check`
  for config-only changes). Config changes therefore ship through PRs (template/instances)
  and Environments secret updates — never ad-hoc SSH edits on the server. The server records
  each successful apply's SHA-256 in `<instance>/.config.sha256`; `verify-instance.sh` (drift
  guard) flags manual edits or out-of-band writes.
- `sync-db-from-main.sh` hard-fails when `main`/`dev` primary DB modes differ (e.g. main already
  migrated to PG while dev is still SQLite): the sync cannot proceed, and the script refuses to
  stop the dev container in that state (parse-before-stop guarantee, issue #134). During the PG
  migration window both instances must be on the same mode before deploying dev.
- Deploy workflows checkout the repo and upload the deploy scripts (`deploy.sh` plus the ones they
  depend on: `backup-db.sh` / `sync-db-from-main.sh` and their shared DSN parser `pgdsn.sh`) to
  `/opt/yourtj/scripts/` before running them, so script fixes reach the server without a
  manual `init-server.sh` re-run. `pgdsn.sh` is a runtime dependency (`source`d by
  `backup-db.sh` / `sync-db-from-main.sh`); keep it in the scp/install list whenever deploying
  script updates.
  Both deploys install `feed-privacy.py` and `feed-raw-tables.json` — `backup-db.sh` hard-depends
  on that pair to scrub feed observations. Both upload `rotate-agent-epoch.py`, so copied Agent
  credentials are disabled without preinstalled helpers. Dev also uploads `snapshot-db.sh` for a
  manual SQLite snapshot. `sync-db-from-main.sh` copies the live databases and leaves that helper
  unused. The trusted
  `main` checkout must contain this complete script bundle before the dev workflow uses it.
  Changes to `deploy-dev.yml` select backend/frontend checks and a dev deployment, so workflow
  repairs are exercised after merge even when application source is unchanged.

## GitHub Actions Environments secrets

部署与 config 渲染 secrets 按 GitHub **Environments** 分存：`production`（生产）与 `dev`（测试）。
Deploy/apply/drift workflows 的 job 声明对应 `environment:`，自动获得该环境 secret 与部署审计时间线。

| Secret | Environments | 用途 |
|---|---|---|
| `VM_HOST` / `VM_USER` / `VM_SSH_KEY` / `VM_SSH_PORT` | both | SSH 到部署机（从运维密库或云控制台读取，不在公开文档记录源站 IP） |
| `PG_DSN` | both | `[db.default].url`（key=value 或 URL DSN；main=your**tj_main**，dev=your**tj_dev**；含库密码，勿外泄） |
| `SIGNING_KEY` | both | `[app].signingKey`（**必须与现网一致**；轮换即全线登出 + TOTP/重置链接失效） |
| `VAPID_PUBLIC_KEY` / `VAPID_PRIVATE_KEY` | both（可选） | `[webpush]` VAPID 密钥对（生成：`yourtj-hub webpush-keys`，见下方 Config & run）；为空 = Web Push 通道关闭；**dev 保持空**（快照同步的订阅/任务行绝不外发推送） |
| `APNS_KEY_PATH` / `APNS_KEY_ID` / `APNS_TEAM_ID` / `APNS_BUNDLE_ID` / `APNS_ENVIRONMENT` | both（可选） | `[push.apns]` iOS 原生推送凭据（.p8 token 认证）；为空 = APNs 通道关闭；**dev 保持空**（快照同步的 push_device/任务行绝不外发） |
| `JPUSH_APP_KEY` / `JPUSH_MASTER_SECRET` | production（可选） | Android 极光及厂商聚合通道；服务端私钥绝不打包到 APK；见 [移动端推送配置](mobile-releases.md#native-push-activation-and-verification) |
| `FCM_CREDENTIALS_PATH` / `FCM_PROJECT_ID` | both（可选） | `[push.fcm]` Android 原生推送凭据（service-account JSON 路径 + Firebase 项目 id）；为空 = FCM 通道关闭；**dev 保持空** |
| `MEILI_MASTER_KEY` | both | `[meilisearch].masterkey` |
| `WIKI_WEBHOOK_SECRET` | both | `[wiki.git].webhook_secret` |
| `GH_CLIENT_ID` / `GH_CLIENT_SECRET` | production only | GitHub OAuth（dev 因 DB siteUrl 无环境隔离保持空，渲染 allow-empty） |
| `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET` | both（可选） | Google OAuth；为空时登录入口保持关闭 |
| `AI_API_KEY` | both（可空） | `[ai_summary].api_key`（AI 总结默认关闭） |
| `RELEASE_TOKEN` | repo-level | 仅可信 main 发布控制器预留受保护 tag；PR 起草使用权限收窄的 GitHub App |

> 命名注意：GitHub 保留 `GITHUB_` 前缀 secret 名，故 GitHub OAuth 凭据用 `GH_CLIENT_ID/SECRET`。

设置：`gh secret set <KEY> --env production`（值经管道从服务器读取，勿回显终端/日志）。

**实例 ↔ GitHub Environment 映射**：部署/巡检 workflow 的 job 一律按此声明 `environment:`，
从对应环境读取 `VM_*` 与渲染 secrets（不存在仓库级 fallback）：
- `deploy-dev.yml` / `apply-config.yml(env=dev)` / `config-drift-check.yml(matrix=dev)` → `dev`
- `deploy-main.yml` / `apply-config.yml(env=main)` / `config-drift-check.yml(matrix=main)` → `production`

> 注意实例名 ≠ GitHub Environment：`main`/`dev` 是 workflow 输入里的实例名，对应 secrets 分别
> 存在 `production`/`dev` 环境（早期错误映射 `environment: main` 曾命中一个空的 `main` 环境，
> 本次修复已删除该空环境）。仓库级同名 `VM_*` 已一并移除（此前作为迁移兜底存在）——当前无任何
> workflow 引用 repo-level `VM_*`；缺环境 secret 时渲染/apply/drift 会 fail-closed，不再静默 fallback。

## First-time server setup

```bash
# on the server, as root (or sudo):
sudo bash /opt/yourtj/scripts/init-server.sh \
  https://f.yourtj.de https://dev.yourtj.de
```

This creates `/opt/yourtj/{.env,docker-compose.yaml,main,dev}` with randomized signing keys,
PG/Meili passwords, starts `postgres` + `meilisearch`, and creates the `yourtj_main`/`yourtj_dev`
databases. The script itself is deployed to the server by the first CI run (or copy `deploy/` manually).

**之后**（首次 CI 部署前）：把服务器生成/现网的值回填为 Environments secrets
（见上表；`init-server.sh` 结尾会打印需回填清单）。config 本身由 CI 渲染下发，服务器
不再人工生成/维护 `config.toml`；若需在装机阶段本地生成一次，仍可手工跑
`python3 deploy/render_config.py render --env <env>`（仅本机演练，产物不入库）。

## Build (local)

```bash
make build     # cd apps/gooseforum/resource && pnpm build → cd apps/gooseforum && go build -o ../../bin/yourtj-hub .
```

## Config & run

- Config: `apps/gooseforum/config.toml` locally; on the server `main/config.toml` / `dev/config.toml`.
- Container-internal port is always `5234`; host mapping via `MAIN_PORT` (5234) / `DEV_PORT` (5235).
- Health probe: `GET /health` returns 200 when service + main db ping succeed, else 503.
- Web Push（`[webpush]` 段，可选增强通道）：`vapid_public_key`/`vapid_private_key` 为空 = 通道关闭（dev 保持空）；密钥已配置但格式非法（base64url 解码后公钥非 65B / 私钥非 32B）时 `serve` 启动输出告警并禁用通道（fail-closed，绝不外发）。生成密钥对：`cd apps/gooseforum && go run . webpush-keys`
- 原生推送（`[push.apns]` / `[push.fcm]` / `[push.jpush]` 段，可选增强通道）：各凭据为空 = 对应通道关闭（dev 保持空，快照同步的 push_device 注册与任务行绝不外发）。APNs 走 token-based `.p8` 认证：`key_path` 指向 `.p8` 文件、`key_id`/`team_id` 取自 Apple Developer 后台、`bundle_id` 为 App Bundle ID、`environment` 为 `sandbox`（开发构建）或 `production`（App Store/TestFlight）。FCM 走 HTTP v1：`credentials_path` 指向 Firebase 项目 service-account JSON、`project_id` 为 Firebase 项目 id（OAuth2 换取 access token 后调用 `messages:send`）。密钥文件在容器内挂载（`APNS_KEY_PATH`/`FCM_CREDENTIALS_PATH` 为容器内路径）；仅填了部分字段时通道按未配置处理（fail-closed，绝不外发）。`GET /api/forum/push/config` 的 `native.apnsEnabled`/`native.fcmEnabled`/`native.jpushEnabled` 反映通道状态。

## DB migration execution and rollback

- Migrations run at service startup behind a **startup gate** (`[db] migration = "on"`, the default):
  the HTTP listener binds immediately but every request — including `GET /health` — receives
  `503 Service Unavailable` with `Retry-After: 5` and the loading page until the schema migration
  (`app/migration` AutoMigrate) and versioned data migrations complete. Only after success does
  `serve` boot the business services (workers, cron, OAuth/OIDC init, wiki sync) and open the gate.
- **Migration failures abort startup** (since the issue #8 PG fix, extended by #370): if `AutoMigrate`
  or any versioned data migration errors, `serve` reports the error, never opens the gate, shuts down
  gracefully and **exits non-zero**. exit semantics: a hard failure is fatal (non-zero exit, gate never
  opened); a deferred data migration (e.g. Meilisearch unavailable, or the cross-instance migration
  lock held by another instance) is non-fatal — the gate opens and the instance serves with degraded
  state, retrying deferred migrations on the next start. This makes deploy.sh's health-check rollback
  and container restart policies catch schema problems immediately instead of surfacing as runtime API
  failures (the original issue #8 login/register outage). It also means a deploy with an incompatible
  schema change will roll back — rehearse on dev (which syncs main's db) before main.
- **Standalone `migrate` command**: `./yourtj-hub migrate` runs schema + versioned data migrations
  explicitly, so a release step can apply them before traffic-bearing instances start. It exits with
  a non-zero code on a hard migration failure (with an actionable `lastFailed` message), and exits 0
  with a "deferred / will retry on next run" message for deferred or lock-held states.
- **Search index steps have their own watermark** (`migrationSearchIndex`, issue #1284): the two
  steps tracked by that watermark (v13 aggregate indexes, v20 topic index) keep retrying until
  Meilisearch is available, but they no longer block the database-only versions behind them — an
  instance without Meilisearch still reaches the current data-migration version. Such an instance logs
  `app migration search index steps deferred` and returns "deferred" from `migrate`. After configuring
  Meilisearch, one `./yourtj-hub rebuild-search-index` clears that state: every command except `serve`
  runs the versioned data migrations first, so the index steps run (and advance the watermark) before
  the command body. Restarting the instance retries the steps the same way; only `serve` skips the
  index steps on a newer binary — an older rolled-back binary short-circuits at its own migration
  version and needs `rebuild-search-index` instead.
- **`[db] migration = "off"`**: the operator owns schema. `serve` opens the startup gate immediately
  (readiness is not gated on migration) and the `migrate` command reports migrations are disabled and
  exits 0.
- Rollback: `deploy.sh` tags the previous image `ghcr.io/yourtongji/yourtj-hub:prev` and re-points
  the instance on health-check failure; forward-compatible migrations mean an older binary can still start.

### Upgrade note: new indexes on the large tables (`posts` / `topics`)

`AutoMigrate` creates indexes with plain `CREATE INDEX`, which on PostgreSQL takes a
`SHARE` lock and blocks writes to the table until it finishes. The `posts`/`topics` entities carry
several such indexes on the two largest tables — among them `posts.latest_revision_id`
(`idx_posts_latest_revision_id`), `posts.persona_uid` (`idx_posts_persona_uid`),
`posts.first_public_at` (`idx_posts_first_public_at`), `idx_posts_topic_public`,
`idx_posts_visibility_retention`, `idx_topics_first_public` and `idx_topics_rank`/`idx_topics_daily` —
so any build that introduces one of them spends write throughput on the index build itself.
For a large instance:

- Run the build during a low-traffic window. The startup gate already serves `503` while migrations
  run, but a long-running transaction on `posts`/`topics` also delays the index build and therefore
  keeps the gate closed — check `pg_stat_activity` before deploying.
- To avoid the blocking build entirely, pre-create the new indexes with `CREATE INDEX CONCURRENTLY`
  on the target database before deploying; `AutoMigrate` then finds them and does nothing. Use the
  GORM-generated names: the bare `index` tags on those three columns produce `idx_<table>_<column>`
  (`idx_posts_latest_revision_id`, `idx_posts_persona_uid`, `idx_posts_first_public_at`), so an index
  created under a hand-picked name is not found and both builds run.
- Which indexes a build creates depends on the deployed `posts`/`topics` entities, so the list above is
  not exhaustive. Check the actual diff against the deployed SHA before upgrading —
  `git diff <deployed-sha>..HEAD -- apps/gooseforum/app/models/forum/{posts,topics}` — and check the
  deploy duration on dev first.

### Upgrade note: `app.signingKey` is now mandatory and fail-closed

Since the issue #8 build, `serve` refuses to start with the built-in default
signing key (it exits with code 1 instead of silently continuing). The
issue #106 build tightens the guard to **fail-closed**: `serve` now also
refuses any **empty / whitespace-only** value and the deploy template
placeholder `REPLACE_SIGNING_KEY`, because each of them lets an attacker
forge password-reset tokens and take over arbitrary accounts (including
admin). A missing or weak `app.signingKey` is rejected every boot — there is
no fallback key. Existing `config.toml` files created before this change may
omit `app.signingKey`; **before upgrading an existing instance, add a random
signing key** to `main/config.toml` and `dev/config.toml`:

```toml
[app]
signingKey = "<random 32+ byte base64 string>"
```

Generate one with `openssl rand -base64 32`. Without it the new binary exits
immediately on startup; `init-server.sh` already generates a random key for
new installs.

**Rotation after a known/empty-key exposure:** if an instance ever ran with
the built-in default, the `REPLACE_SIGNING_KEY` placeholder, or an empty
`app.signingKey`, treat the signing key as compromised and rotate it. The
symmetric key is shared across three surfaces, so rotation invalidates all of
them at once: forum JWT sessions (users must sign in again), TOTP secret
encryption (AES-GCM key is derived from `app.signingKey`; re-encrypt or
re-enroll TOTP so existing secrets remain decryptable), and any outstanding
password-reset / activation links. Rotating the key is the only way to retire
tokens that were minted under the old key.

**Rotation requires a process restart — hot reload is not supported.** The
signing key feeds more surfaces than the three listed above — it also derives
the session-cookie signing key (sessionstore) and the OIDC opaque-token key
(oidcservice). The surfaces capture it at different points: JWT signing and
session cookies at process start / first use, TOTP encryption on first use, and
reset/activation and OIDC tokens on every call (fail-closed so a weak key is
never accepted). With viper's config watcher enabled, editing `app.signingKey`
at runtime does not rotate them together: the real-time surfaces switch to the
new key immediately, the captured surfaces keep the old value, and TOTP secrets
encrypted under the old key can become undecryptable if the key is swapped
before the first TOTP use. Rotate the key and **restart the process** so all
surfaces rotate consistently.

### Session Cookie `Secure` policy (`server.cookieSecure`)

The `access_token` and goth session cookies take their `Secure` flag from
`setting.CookieSecure()`, driven by `server.cookieSecure`:

- `auto` (default; also used for unrecognized values) derives the flag from
  `server.url`: `https` and loopback hosts (`localhost`, `127.0.0.1`, `::1`)
  get `Secure`; an empty, scheme-less or unparsable `server.url` keeps `Secure`
  (fail-closed, CWE-614); a plain-http non-loopback host (e.g.
  `http://192.168.1.5:5234` or `http://[2001:da8::1]:5234`) drops it, because
  browsers silently refuse to send `Secure` cookies on an http origin and web
  login would succeed at the API level yet never authenticate (issue #1277).
  `app.env = "local"` still forces the flag off so LAN-IP dev access works.
- `on` forces `Secure` regardless of `server.url`.
- `off` forces it off; a production deployment then sends session credentials
  over plaintext http (CWE-614). Use it only for LAN or temporary deployments.

Before deploying, check that `server.url` is the browser-facing public origin,
including its scheme, rather than the proxy's HTTP upstream address. An HTTPS
deployment with a legacy `http://` non-loopback `server.url` would otherwise lose
`Secure` under `auto`. Set that URL to the public `https://` origin, or set
`server.cookieSecure = "on"` before upgrading, and restart. Only deliberately
plaintext deployments should choose `auto` with a complete `http://` origin or
explicit `off`.

The repository's [main instance](../../deploy/instances/main.json) and
[dev instance](../../deploy/instances/dev.json) declare HTTPS public origins;
the renderer uses those origins and `verify-instance.sh` checks the deployed
`server.url` against them. These declared configurations retain `Secure` under
`auto`; operators of other or manually modified deployments must check their
actual configuration. At startup the binary warns when a
non-local `server.url` is non-empty but not a usable https or loopback origin —
including a scheme-less `10.0.0.5:5234` or an unparsable value — and the message
reflects the effective flag: with `Secure` on it says browsers will drop the
session cookie and requires a complete `http://` URL before choosing
`server.cookieSecure = "auto"`/`"off"` for a deliberate plaintext deployment;
with `Secure` off it warns that
credentials travel in clear text. Prefer pointing `server.url` at the https
reverse-proxy address in production. Note that `auto` needs a scheme in
`server.url`: `10.0.0.5:5234` cannot be resolved, so it stays `Secure` and
raises the startup warning.

`access_token` re-reads the decision on every write, but the goth /
`yourtj_oauth_resume` session store fixes `Options.Secure` on first use
(`apps/gooseforum/app/bundles/sessionstore/sessionstore.go`), so changing
`server.cookieSecure` requires a process restart — otherwise OAuth/OIDC web
login may keep failing with the old flag.

### Unique-index preflight (user_o_auth provider_uid)

Issue #8 added a unique index on `(provider, provider_uid)` in `user_o_auth`. On databases that
already contain rows, `AutoMigrate` fails silently if duplicates exist (the schema logger records the
error and startup continues). Before deploying a build containing this index, run the duplicate check
on the live database and clean up any duplicates:

```sql
-- SQLite / PostgreSQL
SELECT provider, provider_uid, COUNT(*) FROM user_o_auth GROUP BY provider, provider_uid HAVING COUNT(*) > 1;
```

If duplicates exist, keep the row with the earliest `created_at` (or the one owned by the active
account) and delete the rest before the upgrade; the index creation will then succeed.

### Unique username migration preflight

The `users.username` unique index is shared by human and bot accounts. Before `AutoMigrate` creates
that index, startup checks an existing `users` table for blank or duplicate usernames. The binary
does not rewrite identity data automatically: if dirty rows exist, startup exits non-zero with the
blank-row count, up to ten duplicate usernames, and an instruction to assign non-empty globally
unique usernames before restarting. Because dev receives a production snapshot, resolve the report
on the authoritative main dataset, resync dev, and rehearse the migration there before releasing to
main.

Operator checks for all supported databases:

```sql
SELECT COUNT(*) FROM users WHERE username = '';
SELECT username, COUNT(*) FROM users
WHERE username <> ''
GROUP BY username
HAVING COUNT(*) > 1;
```

## Database: PostgreSQL default

PostgreSQL 16+ is the default deployment database (`[db.default] connection = "postgres"`,
`deploy/config.toml.example`). SQLite remains the local development/test default
(`apps/gooseforum/config.toml`, in-memory tests) and the file database (`[db.file]`, attachment
BLOBs) is fixed SQLite. MySQL is **not supported** and its connection driver was removed.

### Deploy on PostgreSQL

Fresh installs default to PostgreSQL end to end — `init-server.sh` does the
provisioning automatically:

1. Generates `POSTGRES_USER` / a random `POSTGRES_PASSWORD` / `POSTGRES_DB` into
   `/opt/yourtj/.env` (missing keys are appended on existing servers; empty
   `POSTGRES_PASSWORD` is replaced with a random value).
2. Starts the `postgres` service (defined in `deploy/docker-compose.yaml`) and waits for it,
   then creates **two separate databases** — `yourtj_main` and `yourtj_dev` — so main
   (production) and dev (test) stay isolated (dev is one-way synced from main, never written
   directly). Do **not** point both instances at the same database — dev migrations/writes
   would land on production data.
3. Generates `main/config.toml` / `dev/config.toml` from `deploy/config.toml.example`,
   substituting `REPLACE_POSTGRES_DSN` with a real DSN per instance:
   ```toml
   [db.default]
   connection = "postgres"
   url = "host=postgres user=<user> password=<secret> dbname=yourtj_main port=5432 sslmode=disable"  # dev 用 yourtj_dev
   ```
   `host=postgres` is the Compose service name: the forum and postgres containers share the
   compose network, so `127.0.0.1` inside the forum container would point at the forum
   container itself and fail to connect. `url` accepts libpq key=value or URL DSN formats.
4. Start the instance (`deploy.sh` / `docker compose up -d main dev`; compose starts
   `postgres` first via `depends_on: service_healthy`). On first boot the binary runs
   AutoMigrate (all main-db models) and the versioned data migrations from scratch, then
   serves.

### SQLite → PostgreSQL data migration (manual, no automated tool)

The Blueprint explicitly does not ship an automated SQLite→PG migration tool. To move an existing
instance:

1. `pg_dump` the target schema (or let the binary AutoMigrate an empty PG database first).
2. Export data from SQLite (`sqlite3 main.db .dump`) and load it into PG with type adjustments
   (`bigint unsigned` → `bigint`, `tinyint` → `smallint`, `datetime` → `timestamp`).
3. Set `[db.default] connection="postgres"`, start the binary, verify `/health` 200 and spot-check
   topics/posts/users reads.
4. Keep the SQLite file as the rollback snapshot until the PG instance has been stable.

### Backup and sync scripts under PostgreSQL

- `backup-db.sh` / `sync-db-from-main.sh` auto-detect the main-db mode from each instance's
  `config.toml`:
  - SQLite: use the SQLite `.backup` API (unchanged legacy path, mode `0600`).
  - PostgreSQL: `backup-db.sh` runs `pg_dump | gzip` into `snapshots/<instance>/pg-<db>-<ts>.sql.gz`
    (mode `0600`, verified with `gzip -t`);
    `sync-db-from-main.sh` drops/recreates `yourtj_dev` and pipes
    `pg_dump -d yourtj_main | psql -v ON_ERROR_STOP=1 -d yourtj_dev` (`set -euo pipefail`, dev is a
    clean one-way snapshot of main).
  - For continuous WAL archiving, PITR, and offsite encrypted backups of both PostgreSQL and
    `file.db`/keys to Cloudflare R2, use `backup-r2.sh` and see
    [backup-and-recovery.md](backup-and-recovery.md).
  - PostgreSQL mode copies main's `file.db` to dev, because `[db.file]` remains SQLite even when the main database is PostgreSQL.
- Manual equivalent inside the postgres container:
  ```bash
  docker compose exec postgres sh -c \
    'pg_dump -U yourtj -d yourtj_main | psql -U yourtj -d yourtj_dev'
  ```
- `snapshot-db.sh` remains a generic SQLite snapshot helper; it is not used by PG deployments.

### Logging configuration (issue #11)

`[log]` supports `level` (debug/info/warn/error, default info), `format` (json/console, default json),
`errorPath` (WARN/ERROR go to a separate rotating file, e.g. `run.error.log`), and `logIp`
(default false — access logs omit the client IP for privacy). Changing these requires a restart.

## Storage (object storage) configuration

- Files default to SQLite BLOB (no external dependency). To move uploads to an S3-compatible
  object store (MinIO / Tencent COS / Alibaba OSS / Cloudflare R2), configure it in the admin panel
  (设置 → 存储设置): provider `s3`, endpoint, bucket, region, bucket lookup, access/secret keys,
  optional public URL prefix (CDN direct reads).
- Credentials are stored in `page_config` (same handling as SMTP password today). Keep the bucket
  private; the forum proxies reads through `/file/img/*` unless a public prefix is configured.
- Addressing: Alibaba OSS and Tencent COS (buckets created after 2024-01-01) only support
  virtual-hosted style — set bucket lookup `dns` and the bucket region explicitly. MinIO/R2 accept
  `auto`/`path`. The endpoint may include `https://`; the forum strips the scheme and derives TLS
  from it (or from the secure toggle).
- Migrating existing BLOB files: admin panel (存储设置 → 迁移文件) creates a background task with
  progress; or run `./bin/yourtj-hub migrate-files --endpoint ... --bucket ... [--clear-after-migrate]`
  on the server. Migration is cursor-driven and resumable; the BLOB column is kept unless
  `--clear-after-migrate` is set, so reads stay correct during/after migration.
- **帖子图片直传**：配置 S3 提供方后，帖子图片改为浏览器直传——浏览器向
  `POST /file/img-upload/init` 请求短时效预签名 POST 策略，直接上传到 bucket，再
  `POST /file/img-upload/complete` 由服务端校验归属与大小、按文件头判定真实类型（与声明扩展名
  冲突时把对象改名为真实类型的规范扩展名）后发布；本地提供方保持服务端代理 multipart 上传。
  bucket 需配置 CORS（精确论坛源 + POST），未完成对象 2 小时后由清理任务移除。
  详见 [Object storage](object-storage.md)。

## Anonymous identity recovery

Persistent anonymous identity requires restricted, consistent database backups; ordinary public
exports cannot restore its private binding. Permission grants, indefinite audit retention, candidate
cleanup and the unsafe downgrade boundary are owned by
[anonymous identity operations](anonymous-identity.md).

## Data export/import

- Admin panel (数据管理): export users/topics/posts (plus derived topic_category_index /
  topic_user_stat when selected) as JSON or CSV via a background task, then download;
  upload JSON (maximum 50 MiB) into a staged background task. The task is checksum-addressed and
  idempotent; identical uploads reuse the same task. The worker applies all rows and topic
  invariants (post_seq, first/last post pointers, counts, posters) in one database transaction,
  so validation failures roll back the batch rather than leaving partial data. Staged files use
  mode `0600`, are deleted after success, and are retained for an explicit replay after failure.
  Administrators can inspect `GET /api/admin/data/import/tasks` and replay a failed task with
  `POST /api/admin/data/import/tasks/:taskId/replay`.
- Export files are written to `data/export/` inside the storage dir with mode 0600
  (owner-only) and cleaned up after 7 days (daily cron). Export contains user emails —
  treat downloads as sensitive. Export creation and download are recorded in the
  operation audit log (`opt_record`, issue #324).

## 管理端设置密钥（issue #324）

- SMTP 密码、对象存储 accessKey/secretKey、HTTP 通知端点 secret 均以 securestore
  AES-256-GCM 密文落库（与一系统 Cookie / wiki webhook secret 同一模式），管理端
  GET 仅回显是否已配置，绝不回显明文或密文；保存时密钥字段留空表示保留已存值。
- 升级到包含 v25 数据迁移的版本后，存量明文密钥会在下次启动时自动加密迁移
  （幂等；迁移失败不推进版本，下次启动重试）。

## AI 图文审查（issue #975）

- 管理端「设置 → AI 图文审查」（SiteManager）配置 Jev Decisions API（OpenRouter
  `https://openrouter.ai/api/alpha/decisions` + `typesafe/jev-1.13`，或 TypeSafe
  `https://api.typesafe.ai/v1/systemone`）与 OpenAI 兼容视觉模型（如
  `inclusionai/ling-3.0-flash-vl`）。两个 API key 分别以 securestore 密文落库，GET 只回显是否已配置，
  可显式清除。配置保存后 5 秒内热生效。各区「测试连接」用当前表单值（无需保存）真实调用一次：视觉用内置
  合成测试图走完整证据提取，Jev 问一个 Noul；结果只含分类、HTTP 状态码与耗时。视觉模型必须支持图片
  输入——OpenRouter 上纯文本模型（如 `inclusionai/ling-3.0-flash`）返回 404，导致所有图片转人工。
- 视觉提示词要求证件、银行卡、票据、聊天截图等不转录姓名/号码/日期，只标注“personal data visible”；
  OCR 另有 800 字服务端截断。推理型视觉模型的 reasoning 计入输出上限（当前 4096 token）。
- 分数线：低于人工审核线发布；达到人工审核线进入人工审核；规则设为“直接拦截”时达到拦截线才拦截，
  介于两线之间仍进入人工审核（严重程度达到提级线时例外）。每条决策记录保存结论原因（如
  `between_thresholds`），管理端决策记录与审核队列直接显示“为什么是这个结果”。
- 运行方式：“仅记录”（`shadow`，默认）与“异步审核”（`deferred`）；已有 `enforce` 配置兼容映射为
  后台审核，发布请求不再等待模型。仅记录不影响发布。用人工标注样本与离线阈值回放校准规则后再启用审核。
  AI 决策携带 `revision_id`，人工结果只标注同一版本的决策，旧任务不能覆盖作者的新稿。
- 内容与 `content-review` 任务在同一事务保存，然后返回 `content.moderation.checking`（Web/App 文案“发送成功”）。
  敏感词与站外图片策略同样在保存后判定。`task_queue` worker 每 5 秒取任务，模型判定有 2 分钟上限；
  重启后排队任务继续，崩溃时的 running 任务在 10 分钟租约到期后回收。数据库错误按现有队列最多重试 3 次；
  终止失败的任务仍保留 pending 内容供人工处理。查看 `type=content-review` 的 status/last_error 排障，
  不在日志中复制正文或证据。模型故障正常产生 review，由人工处理，不作为任务基础设施错误无限重试。
- AI 通过静默公开；转人工及人工通过分别通知作者并链接内容，转人工后不再接受延迟的自动结果；拒绝产生一次站内通知，链接 `/settings?tab=content`（App 转至内容管理）。推送和发布副作用
  经 `content-published` 任务投递。SSE `content.changed` 通知作者重读，连接恢复的 hello 同样触发重读。
  已公开内容改稿期间旧版保留，拒绝改稿不会撤掉旧版。草稿保存不送审，发布草稿不能绕过审核。
- schema 先自动迁移，数据迁移的目标版本为 36：v31 将活跃的旧 pending 内容分批纳入版本和任务队列，v32 回填 Bot 徽章，
  v33 为活跃的旧被拒内容建立可申诉的不可变版本，v34 按可见首帖正文回填为空的话题摘要（#1366），v35 初始化 XP 规则，
  v36 按首帖正文重算全部存量话题摘要（修复摘要曾露出的 Markdown 转义与贴纸 token）；
  每步成功后才推进迁移版本。
  中途失败可重启重试；已有版本记录不会重复送审。旧实现已覆盖的公开正文无法可靠还原，不从历史猜测。
- 任何模型故障、拒答、无效 JSON、未配置、超出每分钟护栏、图片数超限或标题超过 300 字／可见正文超过
  4000 字（超出部分未送审，证据状态 `text_truncated`）都转人工审核，审核队列负担会
  随之上升；服务器从不抓取站外图片，含站外图片按配置转审或拦截。
- 隐私：待发布图片与正文会在推理期间发给所配置的 provider。生产须在 OpenRouter 工作区开启 Zero Data
  Retention、关闭 prompt/completion 日志并限定 provider 白名单；没有合规 provider 时保持关闭。
- 作者收到拒绝结果后，在内容管理查看原因、完整正文和图片，修改后可重新提交；Blocked 不代表账号被封禁。
  账号写权限限制独立生效。通知使用作者可理解的原因，不展示模型概率或原始证据。
- 观测：失败另输出 `ai_moderation_vision_failed` / `ai_moderation_jev_failed`（只含分类与状态码，如
  `http_404`、`jev_config_401`）；每次判定输出结构化日志 `ai_moderation_decision`（动作、证据状态、错误类型、触发政策、
  延迟、provider 返回的 cost），不含正文、OCR 或 key；待审决策只在库内保留截断的证据摘要供审核员查看。
- 审核入口：前台“版主管理 → 待审核”（`/api/forum/moderation/review-queue|review-action`）与后台相同。
  队列返回候选版本全文和 `revisionId`；版本化内容的处理请求必须带所见版本 ID，过期或遗漏返回已处理提示。
  版主须有当前分类和候选分类的管理权限。通过不通知；拒绝通知带可编辑入口。
  作者申诉走 `/api/forum/content/appeals`（内容管理里每个被拒版本一次），版主在“版主管理 → 申诉”复核
  （`/api/forum/moderation/appeals|appeal-action`），通过即公开该版本并通知作者，拒绝须写理由；目标已变更时申诉失效。
- 待审图片登记为私有 `post_revision` 引用；`/file/img` 对匿名和他人返回 404，作者、站点管理员、相关版主
  以 `private, no-store` 预览。批准仅切换有效公开引用，旧版保留期间其图片继续公开，历史候选引用始终私有。
  App 对本站图片匿名 404 后用登录态重试一次，不跟随重定向，不将授权响应写入磁盘缓存。
  尚未绑定到内容的旧上传兼容行为不变；此机制不撤销浏览器此前取得的公开文件副本。
- 删除/恢复不把版本化 pending 或 blocked 状态重置为正常；已删除内容不再被旧审核任务发布，附件引用按
  原有删除保留规则处理。恢复后未完成的内容可由作者重提或审核员处理。

## 一系统排课同步（course-pk-sync，issue #186）

将同济一系统（1.tongji.edu.cn）排课数据分页同步到 PK 域，并重建 `teacher_timeslots`。

> **管理端入口（推荐，issue #248）**：部署实例的排课器学期下拉为空，通常是因为
> `pk_calendar` 尚无数据且未同步。无需登录服务器，在**管理端 → 设置 → 一系统同步**
> 页面即可：
> 1. 分别配置本科生/研究生一系统 Cookie（加密落库，不存明文）；
> 2. 选择数据范围（本科生或研究生），输入一系统数字学期 ID（如 `121`）或已同步过的学期名（如 `2025-2026-1`）点「立即同步」；
> 3. 同步在后台执行（`POST /api/admin/pk/sync-calendar`），页面「同步状态」列表每 3s 轮询
>    `GET /api/admin/pk/sync-status`（`pk_fetch_log` 游标）直至结束，可看到行数/进度/失败原因。
>
> 未配置所选范围的 Cookie 来源（管理端设置/对应环境变量）时入口会拒绝触发。
> 本科生与研究生共用 PK 表，但通过 `audience` 与作用域 ID 隔离；同一外部
> `calendarId`、教学班或字典键可以在两个范围内同时存在。旧的单 Cookie 配置按本科生处理。
> 同一范围、同一学期同步中的并发仍受 fetchlog 1 小时 running 窗口保护（见下）。

> **定时同步（issue #569，替代外部 crontab）**：同一页面「定时同步」区块可开启
> 进程内定时任务——配置 5 段标准 cron 表达式（默认 `30 2 * * *`，即每日 02:30，
> 与下文外部 crontab 示例节奏一致），并可选目标学期（留空 = 最近已同步学期）、
> 回溯学期数与数据来源。新学期须先手动同步或明确填写目标 ID，任务不自动发现上游
> 新学期。保存即热生效，无需重启进程：
> `POST /api/admin/pk/sync-schedule-settings` 落库配置并热刷新
> `console/job` 的 cron 注册。每次触发执行与「立即同步」完全相同的管线
> （分页抓取、fetchlog 断点续跑、时间片重建、课评物化），并同样受 1 小时
> running 租约窗口的重入保护（触发重叠时自动跳过），故已配置定时同步后
> **不需要再在服务器上另配外部 crontab**；若同时保留外部 crontab 也不会互相
> 破坏——同一学期并发触发会因租约窗口被拒绝。

**凭证校验（保存前探测，issue #856）**：管理端 → 设置 → 一系统同步 每行凭证的
「校验凭证」按钮在保存前探测凭证可用性（`POST /api/admin/pk/validate-credential`）：
以目标受众最新已同步学期为真实目标最小抓取一页（pageSize=1），**不写库、不写
fetchlog、不修改任何配置**。非空输入优先；输入框留空时与同步 CLI 一致，先读取对应
环境变量，再读取管理端已保存设置。凭证失效（Cookie 过期、X-Token 失效等）返回 `valid=false` 与
脱敏后的失败原因，不触发同步；目标受众尚无已同步学期时提示先同步一个学期。

**后台物化入口（Current）**：管理端 → 设置 → 一系统同步 →「物化课评目录」，
选择已同步学期后执行。该入口调用 `POST /api/admin/pk/materialize-calendar`，仅需
SiteManager 权限，不需要一系统 Cookie；单学期事务提交后展示课程卡/教学班新增和更新数量。
正在同步或尚未完整抓取的学期会被拒绝；完整抓取后仅物化失败的学期可以独立补跑。
请求取消或两分钟执行期限到达会回滚未提交的物化事务，可重新执行；该端点将 HTTP
写期限延长至 130 秒，为事务超时响应留出余量。

管理端「立即同步」自动包含时间片重建与课评物化；这些步骤全部完成后才显示同步成功。
物化失败会显示失败原因，重试可从完整抓取游标直接补跑，无需重抓已提交页面。
CLI 的 `--materialize` 仍为显式选项。

CLI 同步（运维 cron 等自动化场景）：

```bash
# 首次同步请用数字 calendarId（或 --calendar-id）；学期名（2025-2026-1）需在 pk_calendar
# 已有记录后才可反查（同一学期同步过一次即可）
./bin/yourtj-hub course-pk-sync 121
./bin/yourtj-hub course-pk-sync 2025-2026-1 --calendar-id 121
./bin/yourtj-hub course-pk-sync 2025-2026-1   # 学期名在已同步过的实例上可用

# 同步研究生数据（使用研究生管理端 sessionStorage.sessionid / X-Token）
./bin/yourtj-hub course-pk-sync 121 --audience graduate

# 连同步前 3 个学期（选课季加频/补历史）
./bin/yourtj-hub course-pk-sync 121 --depth 3

# 同步后物化到课程目录（默认关闭；写 course/course_alias/course_instructor/offering + 课程搜索 outbox）
./bin/yourtj-hub course-pk-sync 121 --materialize
```

**物化写源（offering 权威写入源，2026 课程沿革）**：`--materialize` 以排课教学班为粒度
写入课程目录 offering 行（幂等 upsert，按 `teaching_class_id` 定位），并落库
`course_instructor.teacher_code`；学期自动创建（`term` 按 calendar_id_i18n 幂等 upsert）。
物化/导入链路**均不写 `offering.status`**（管理端隐藏的教学班不会被物化复活）。
物化在同一个数据库快照内读取教学班与教师。教师换班保留 offering ID 及评价，
同步修正本物化链维护的班号别名（人工别名及历史开课仍在使用的班号不抢占），旧/新课程
的搜索更新与评分统计重建随事务入队。多人授课优先保留仍在教师名单中的原身份教师；
新班按工号、姓名稳定选择，完整教师名单保留在 offering，不自动改变 `review_scope`。
管理端和公开目录按班号检索时也查询可见 offering 的 `class_code`，无需依赖别名存在。

历史课评数据包导入（见 `docs/operations/course-import-e2e.md`）保持兼容且从属：
导入器生成的 offering 行同样携带 `teaching_class_id`，两源共享同一 teaching_class_id
唯一索引——先物化后导入时导入器复用已有行（不重复建卡）。

**纯本地物化补跑（course-materialize，不依赖一系统 cookie）**：学期已同步到 PK 域但
物化失败/遗漏时（如 `--materialize` 当时 cookie 失效、网络不可用），无需重新抓一系统，
直接消费本地 PK 域数据补物化到课程目录：

```bash
# 物化指定学期：数字 calendarId、标准学期码、一系统中文学期名均可
# （学期名经 calendar_id_i18n 归一化反查，中文学期名 "2026-2027学年第1学期" 亦支持）
./bin/yourtj-hub course-materialize 122
./bin/yourtj-hub course-materialize 2026-2027-1
./bin/yourtj-hub course-materialize "2026-2027学年第1学期"

# 预检模式（不写库）：校验学期已同步 + 打印教学班统计
./bin/yourtj-hub course-materialize 122 --dry-run
```

行为保证：写入前全量解析校验（未同步/错拼的学期 ID 显式报错，不空成功）；重复参数
自动去重；物化幂等（同 `teaching_class_id` upsert，不写 `status`、不复活隐藏行）。
学期码规范化：中文学期标记 → 标准码 `YYYY-YYYY-N` 才建 `course_term` 行，无法识别的
标记（如短学期）保持 `term_id=0` 不建垃圾行。

一系统返回 `newCourseCode` / `newCode` 时，PK 公开查询与课程目录物化以新课号/新班号
作为当前有效编号；原 `courseCode` / `code` 仍保留为来源证据和历史输入别名。已有同步数据
无需迁移，补跑 `course-materialize <学期>` 即可按新编号刷新课程目录。

凭证优先级：研究生 `--onesystem-x-token`（兼容 `--onesystem-cookie`）/ 本科
`--onesystem-cookie` 参数 > 受众专用环境变量（本科生
`ONESYSTEM_UNDERGRADUATE_COOKIE`；研究生 `ONESYSTEM_GRADUATE_X_TOKEN` 或
`ONESYSTEM_X_TOKEN`）> 旧环境变量 `ONESYSTEM_COOKIE`（仅本科生）> 管理端对应设置
（设置 → 一系统同步；`save-onesystem-settings` 仅落库 securestore 密文，不存明文）。

本科同步继续使用一系统 `manualArrange/page?profile` 接口和 Cookie header；研究生同步
使用 `EnquiryOfCourses` 页面的 `allArrangementCourses` 接口，通过 `X-Token` 查询
`trainingLevel=4`（硕士）与 `trainingLevel=6`（博士），合并结果并按教学班 ID 去重。
研究生响应用 `teachClassId` 作为教学班 ID（本科用 `id`）；任一行的 `teachClassId` 缺失或
不在有效数值范围内时整页判为失败。当前映射只写入教学班、课程、学分、校区、学院与学期
字段，不消费教师与排课字段（如 `teacherName`、`timeTableList`），不生成教师或时间片
记录。研究生不派生 `newCode`，有效班号回退 `teachClassCode`（`code`）；`newCourseCode`
原样入库。从第 1 页开始抓取且第 1 页返回为空时同步标记 `failed` 并保留原学期数据，不
执行清空；若上游确实清空某学期，需管理员确认来源后处理。
- 运维 cron（每日，选课季加频；**推荐在管理端「定时同步」开启进程内 cron，无需外部 crontab**）：

  ```bash
  # 每日 02:30 同步当前学期；仍保留外部 crontab 时与定时同步等价（同一租约防并发）
  30 2 * * * cd /srv/yourtj-hub && ONESYSTEM_UNDERGRADUATE_COOKIE='JWTUser=…; JSESSIONID=…' ./bin/yourtj-hub course-pk-sync 121 --audience undergraduate
  45 2 * * * cd /srv/yourtj-hub && ONESYSTEM_GRADUATE_X_TOKEN='sessionid…' ./bin/yourtj-hub course-pk-sync 121 --audience graduate
  ```

应用内定时任务默认开启。若实例只运行持久化 worker、由外部 cron 触发维护命令，
可在 `config.toml` 设置 `[cron].enabled = false`；该开关会同时停用应用内 scheduler
（含排课定时同步与 wiki 定时同步），不会停用 task queue worker 或手动 CLI。

- 行为保证：同一受众、同一学期重复执行先清空再全量重写（幂等，不翻倍；研究生首批为空时
  除外，见上）；同步中断后重跑从失败批次续跑（`pk_fetch_log` 游标），不回滚已成功批次；
  研究生历史零写入（`rows_written=0`）的 failed 或过期 running 日志重跑时从第 1 页重新
  抓取，收到有效首页后才替换旧数据；Cookie 失效时报 HTTP 状态与提示并标记
  fetchlog `failed`，且不删除存量数据；无效 Cookie 不会破坏已同步数据。
- 失败告警（issue #855）：同步标记 `failed`（典型为凭证失效）后，向所有具 SiteManager
  权限（含 Admin 角色）的活跃用户发送站内系统通知（标题「一系统排课同步失败」，正文含
  本科/研究生来源与脱敏错误信息），通知按来源与接收人成功送达后 6 小时去重，避免凭证持续失效时 cron
  轮询刷屏；未送达者在下次失败事件重试，已送达者不重复通知。去重窗口为进程内缓存，
  重启后重置；Web 与移动端均按标题/正文原样渲染。
- 并发防护：同一受众、同一学期存在 1 小时内的 `running` fetchlog 时拒绝新同步（避免两个进程互相删数据）；
  进程崩溃后若需立即重跑，可等待窗口过期或手动清掉该学期 `pk_fetch_log`。
- 注意：`app.signingKey` 轮换会使管理端已存的一系统 Cookie 密文失效（与 TOTP 相同），
  需到管理端重新保存。

**卡级课程沿革候选（course-lineage-seed，2026 课改治理）**：`course-lineage-scan`
（教学班级级 dry-run JSON）产出的候选是 pk_course_detail.id，无法直接落
`course_relations`（其 from/to 为 course.id）。`course-lineage-seed` 在课程目录
卡层面（course.id）装配并配对，产出可直接进入管理端「课程沿革」审核面板的
候选：

```bash
# dry-run（默认，不写库）：装配全部可见课程卡并报告候选规模
./bin/yourtj-hub course-lineage-seed

# 把 E1 EQUIVALENT 候选写入 course_relations（status=pending，含证据快照）
./bin/yourtj-hub course-lineage-seed --write

# 额外写入 E2 SPLIT_FROM / E3 RELATED 家族标注候选（经管理端 approve 后详情页展示）
./bin/yourtj-hub course-lineage-seed --write --write-family

# 候选明细 JSON（含课程名/证据）输出到 stdout 供离线审核
./bin/yourtj-hub course-lineage-seed --json
```

规则（同教师工号组内配对，跨教师同名/同码卡是合法分班不产候选）：

- E1 EQUIVALENT（conf 0.9）：同师 + 归一名称一致 + 学分一致 + 共享一系统课程码
  （course_code / new_course_code，经 `offering.teaching_class_id` → `pk_course_detail`）
  → 冗余卡并入规范卡，可经管理端确认后合并（offering/评价/别名迁移、旧卡隐藏）。
- E2 SPLIT_FROM（conf 0.5）：同师 + 同课程家族 + 变体不同（A1/A2/B、基础/进阶、
  上/下、实验/理论、generic→A1 层次重组）→ 分层标注，绝不合并。
- E3 RELATED（conf 0.2）：同师 + 同名 + 学分巨变 → 弱关联标注，供人工核查。

写入幂等：同 (from,to,type) 已存在（含已 approved/ignored/merged）自动跳过，
不复活已处置的关系；写路径单事务完成，失败整体回滚。

### 学期起止日期（可选）

一系统 manualArrange 数据不含学期起止日期。`course-pk-sync` 读取
`config.toml [pk.semester_dates]` 写入 `pk_calendar.start_date/end_date`；配置键必须与
数据库的 `pk_calendar.calendar_id_i18n`（P1 接口的 `calendarName`）完全一致，不要将
返回的中文学期名改写为短学期码。值是 `YYYY-MM-DD`：

```toml
[pk.semester_dates."2026-2027学年第1学期"]
start = "2026-09-14"
end = "2027-01-15"
```

P1 `/api/pk/calendars` 优先返回已入库的日期；缺失的一端依次从精确匹配的配置、已核验的
公开校历补齐，并忽略倒置的候选日期区间。内置日期目前仅匹配本科 `calendarId=122` 及
「2026-2027学年第1学期」「2026-2027学年第一学期」两种已知名称（忽略首尾空白）。
该容错仅用于内置校历，配置键仍须使用接口实际返回的名称。内置起止日依据[同济大学本科生院校历](https://xxgk.tongji.edu.cn/themes/124/userfiles/download/2026/6/17/6m7litby2qhczut.pdf)。
读取时补齐日期不写数据库，已有学期无需全量重同步；配置补齐在启动后的下一次缓存加载时生效
（现有缓存 TTL 10 分钟），已入库日期（含倒置值）不会被补齐逻辑覆盖，需按现有同步流程更正。
没有可靠日期的端点仍返回 `null`；没有起始日时「当前周次」禁用，仍可手动选周。

## 服务器迁移 runbook（旧机 → 新机）

旧生产服务器（1Panel）迁移到新机（Docker Compose + GHCR）的完整步骤。
**原则：signingKey 必须原样复制，绝不重新生成**（否则全部会话 / TOTP / 重置链接失效，fail-closed）。

### 0. 前置

- 新机已装 Docker Engine + Compose + 2G swap（`deploy/scripts/init-server.sh` 会在 CI 首次部署时下发，
  也可手动拷贝 `deploy/` 后在服务器执行）。
- 仓库侧 GHCR 镜像流 PR 已合并；**合并后先在 GitHub Environments secrets 更新
  `VM_HOST`（production 与 dev 均改新机 IP）、`VM_USER` → `root`、`VM_SSH_KEY` → 新机 PEM
  内容，再触发 dev 部署**（workflows 只读 Environments，无 repo 级 fallback）。反代统一由
  1Panel 承担（自管 nginx 容器已移除, 不再有 :80 与 openresty 冲突的问题）。
- **GHCR 包可见性**：首次 build-image 推送后，GitHub Packages → `yourtj-hub` → Settings →
  Change visibility → **Public**（默认 private，服务器匿名 pull 会 401）。
- 备份 SSH 私钥妥善保存在运维本地受限路径（如 `<ssh-key.pem>`，不写入公开文档）。

### 1. 新机初始化

```bash
ssh -i <ssh-key.pem> root@<new-host>
mkdir -p /opt/yourtj && cd /opt/yourtj
# 从仓库拷贝 deploy/ 目录后:
sudo bash deploy/scripts/init-server.sh https://f.yourtj.de https://dev.yourtj.de
```

这会生成 `/opt/yourtj/{.env,docker-compose.yaml,main/config.toml,dev/config.toml}`，
启动 postgres + meilisearch，创建 `yourtj_main` / `yourtj_dev` 数据库。

### 2. 数据迁移（main + dev）

在旧机（1Panel 部署）上导出，再导入新机。**旧机 / 新机 PostgreSQL 版本一致（16）**。

> **⚠️ 旧机是 1Panel 管理**：下列命令假设 compose 项目在 `/opt/yourtj`（与仓库约定一致）。
> 实际路径以旧机 1Panel 配置为准（1Panel 项目目录可能是 `/opt/1panel/apps/...` 或自定义），
> 执行前先 `ls` 确认。`docker compose` 命令在 1Panel 的 compose 项目目录下执行；
> 1Panel 的 compose 版本若为 v1（无 `exec -T` 的 `-T` 参数），去掉 `-T`。

```bash
# 旧机: 导出主库到宿主机 /tmp(exec -T 流式输出, 重定向在宿主机执行;
#       若在容器内重定向, 文件落在容器 /tmp, 宿主机 scp 找不到)
docker compose exec -T postgres sh -c 'pg_dump -U yourtj -d yourtj_main' > /tmp/yourtj_main.sql
docker compose exec -T postgres sh -c 'pg_dump -U yourtj -d yourtj_dev' > /tmp/yourtj_dev.sql

# 旧机 → 新机: 直传
scp -i <ssh-key.pem> /tmp/yourtj_main.sql /tmp/yourtj_dev.sql \
  root@<new-host>:/tmp/

# 新机: 导入(在 postgres 容器内)
docker compose exec -T postgres sh -c 'psql -U yourtj -d yourtj_main' < /tmp/yourtj_main.sql
docker compose exec -T postgres sh -c 'psql -U yourtj -d yourtj_dev' < /tmp/yourtj_dev.sql
```

文件库 `file.db`（SQLite，附件 BLOB）直接拷贝。**注意实际路径是
`storage/database/file.db`**（见 config.toml `[db.file].path`）：

```bash
# 旧机: 用 sqlite3 .backup 做一致性快照(实例仍在运行, 直接 scp 活库会拿到 torn copy;
#       与 backup-db.sh 相同做法; 旧机已装 sqlite3, init-server.sh 也会装)
sqlite3 /opt/yourtj/main/storage/database/file.db ".backup '/tmp/main-file.db'"
sqlite3 /opt/yourtj/dev/storage/database/file.db ".backup '/tmp/dev-file.db'"
# 或直接复用旧机已有的 backup-db.sh(它已做一致性快照):
#   /opt/yourtj/scripts/backup-db.sh main && scp ... root@<old-host>:/opt/yourtj/snapshots/main/file-*.db /tmp/main-file.db

# 旧机 → 新机
scp -i <ssh-key.pem> /tmp/main-file.db /tmp/dev-file.db \
  root@<new-host>:/tmp/

# 新机: 安装 + 属主必须是容器内 app uid(1000), 否则附件写入报权限错误
install -m 0664 /tmp/main-file.db /opt/yourtj/main/storage/database/file.db
install -m 0664 /tmp/dev-file.db /opt/yourtj/dev/storage/database/file.db
chown 1000:1000 /opt/yourtj/main/storage/database/file.db /opt/yourtj/dev/storage/database/file.db
```

### 3. 配置迁移（完整拷贝 + reconcile，关键！）

**不要只复制 signingKey**：`config.toml` 还包含 GitHub OAuth `client_id`/`client_secret`、
OIDC 设置（含 signing_key_file PEM）、一系统同步 Cookie 密文等，全部需要原样迁移：

```bash
# 旧机: 完整拷贝两个 config.toml 与 OIDC 密钥文件
scp -i <ssh-key.pem> root@<old-host>:/opt/yourtj/main/config.toml /tmp/main-config.toml
scp -i <ssh-key.pem> root@<old-host>:/opt/yourtj/dev/config.toml /tmp/dev-config.toml
# 若 [oidc] signing_key_file 启用, 一并拷贝对应 PEM

# 新机: 用旧配置覆盖, 然后 reconcile 以下部署相关键:
#   - [db.default] url: host 改为 postgres(compose 服务名), 不要沿用旧机 127.0.0.1
#   - [server] trusted_proxies: 1Panel 本机回源 → ["127.0.0.1", "::1"]
#   - [meilisearch] masterkey: 与 /opt/yourtj/.env 的 MEILI_MASTER_KEY 一致
#   - [server] url: 保持 https://f.yourtj.de / https://dev.yourtj.de
install -m 0640 /tmp/main-config.toml /opt/yourtj/main/config.toml
install -m 0640 /tmp/dev-config.toml /opt/yourtj/dev/config.toml
```

### 4. 首次部署 + 健康检查

```bash
# 手动拉取并启动(等价于 CI deploy.sh main main-<sha> 5234)
cd /opt/yourtj
IMAGE_KEEP_N=5 bash scripts/deploy.sh main main-<latest-sha> 5234
IMAGE_KEEP_N=3 bash scripts/deploy.sh dev dev-<latest-sha> 5235
# 验证
curl -fsS http://127.0.0.1:5234/health && echo MAIN_OK
curl -fsS http://127.0.0.1:5235/health && echo DEV_OK
curl -fsS -H "Host: f.yourtj.de" http://127.0.0.1/ | head -5   # 经 1Panel 反代
```

### 5. Cloudflare SSL 模式 + DNS 切换

**先改 SSL/TLS 模式，再切 DNS**（否则切换瞬间 521/525）：

1. **Cloudflare SSL/TLS 模式**：新旧机均由 1Panel 反代终止 TLS（保持与旧机一致的
   模式，如 Full (strict)：Cloudflare → origin 走 HTTPS:443）。论坛容器只监听
   127.0.0.1 回源端口，不直接暴露 80/443。
2. **DNS**：`f.yourtj.de` / `dev.yourtj.de` 的 A 记录从 `<old-host>`
   改为 `<new-host>`。
3. 等 TTL 过后从外网验证 `https://f.yourtj.de` 与 `https://dev.yourtj.de` 可达、
   登录/发帖/附件/搜索 spot-check。
4. **观察期（≥7 天）内旧机保持运行**；确认稳定后退役旧机（`docker compose down`，保留数据快照）。
5. 更新 GitHub Environments secrets `VM_HOST`（production 与 dev）→ 新机 IP；旧机从 CI 摘除。

### 风险与回滚

- 迁移窗口内的新写入不会进入 dump；**切换前在旧机再跑一次 `backup-db.sh main`** 生成最新快照，
  接受分钟级数据窗口。
- **回滚不是简单的 DNS 切回**：DNS 切换到新机后，新机接受了新的发帖/注册/附件写入。
  若此时切回旧机，这些新写入会丢失。因此回滚前必须**反向同步**：
  1. 停写：临时把 Cloudflare 页面规则或新机 1Panel 反代置为维护模式（或直接切 DNS 前先接受
     "最近写入可能丢失" 的窗口）；
  2. 从新机 `pg_dump yourtj_main/yourtj_dev` 回灌旧机对应库（与 §2 相同方式反向）；
  3. 把新机 `storage/database/file.db` 拷回旧机对应路径并 `chown 1000:1000`；
  4. 再切 DNS 回旧机。
  - 若回滚发生在切换后很短时间内且写入量可忽略，可接受不回灌，但文档不承诺"数据无损"。
- Meilisearch 索引不迁移，首次启动后由 `rebuild-search-index` 重建（决策
  [0003](../decisions/0003-aggregate-search-multi-index-pinyin.md)：索引是可重建投影）。
- 搜索投影任务采用有界重试；Meilisearch 短时不可用时，`topic-search.*`、
  `user-search.*` 或 `category-search.*` 任务可能进入 `failed`，不会自动无限重试。
  Meilisearch 恢复后检查 `task_queue`，并运行 `rebuild-search-index` 做一次全量对账；
  该命令是运维恢复动作，不依赖旧任务仍处于 pending。

## Built-in OIDC configuration

`Current`: the deployment template enables the built-in provider for both instances. CI derives
`oidc.issuer` from `deploy/instances/<env>.json` (`server_url` + `/api/oauth`): production uses
`https://f.yourtj.de/api/oauth`, dev uses `https://dev.yourtj.de/api/oauth`. The explicit issuer keeps
the dev identity endpoint independent of the production database snapshot's site settings.

The registered `yourtj-mobile` client is public (no client secret), requires PKCE S256, and permits
only `yourtj://callback`. The RS256 key is generated on first initialization at
`./storage/oidc/signing_key.pem`, inside the instance's persistent storage mount. Preserve that
file across restarts, image updates and migrations; do not share the key between dev and production.
Google/GitHub retain their own provider credentials and existing HTTPS OAuth callback URLs;
enabling the built-in provider does not configure those upstream providers.

Third-party `redirect_uris_globs` match the callback after decoding the outer authorization
query exactly once. Nested page URLs retain their percent encoding: a callback containing
`redirect=https%3A%2F%2Fwiki.example.com%2Fguide` needs that encoded domain prefix in its
pattern. Pin both the callback origin and the nested destination origin (or a known relative
path prefix); do not permit arbitrary hosts or protocol-relative destinations. Check custom
client patterns against the callback actually sent by the client when updating the provider.
Exact mobile callbacks are unaffected. The deployment templates include encoded examples.

Apply through the regular image/config workflow. After the instance restarts, verify discovery:

```bash
curl --fail --silent --show-error https://dev.yourtj.de/api/oauth/.well-known/openid-configuration
curl --fail --silent --show-error https://f.yourtj.de/api/oauth/.well-known/openid-configuration
```

The response must be JSON with the matching instance issuer and authorization/token/JWKS endpoints.
A 404 means routes were not registered; check the deployed configuration and OIDC startup errors
(including issuer validation and signing-key storage permissions). To disable the provider, set
`oidc.enabled = false` in the deployment template and apply/restart through the same workflow.
Password and Web social login remain separate from that switch.

## Passkey configuration

`Partial`: passkeys ship disabled on both instances until each one has verified domain association
and production app signing identities. The forum itself is the WebAuthn relying party; it serves
Apple's `/.well-known/apple-app-site-association`, Android's `/.well-known/assetlinks.json`, and
HarmonyOS `/.well-known/applinking.json` from the configured values. HarmonyOS association is opt-in
through `passkeys.harmony_app_identifier`; an empty value returns 404. Use the signed application's
`app-identifier`, not its bundle name or an Android signing fingerprint. See
[native HarmonyOS setup](../development/mobile-harmonyos.md#外部接入边界) for the AGC/domain verification requirements. Keep the RP ID and each HTTPS web origin within the instance hostname
boundary. Main and dev use separate RP IDs/origins so their credentials remain isolated.

Configure an instance in its `deploy/instances/<env>.json` entry, under `passkeys`. The renderer
writes that block into the instance `[passkeys]` section, so the values are reviewed with the PR and
survive every deploy; editing `config.toml` on the server does not, because CI replaces it
atomically:

```json
"passkeys": {
  "enabled": true,
  "rp_id": "f.yourtj.de",
  "display_name": "YourTJ",
  "web_origins": ["https://f.yourtj.de"],
  "apple_team_id": "<Apple Developer Team ID>",
  "ios_bundle_id": "tj.yourtj.forumApp",
  "android_package_name": "tj.yourtj.forum_app",
  "android_sha256_cert_fingerprints": ["<SHA-256 app-signing certificate fingerprint>"]
}
```

`rp_id`, `display_name` and `web_origins` are non-secret; each instance pins its own so main and dev
credentials stay isolated. Keep the RP ID inside the instance hostname boundary, and treat a change to
it as breaking: existing credentials are bound to the RP ID they were created under.

`enabled = true` requires every identity below, and the renderer rejects a malformed enabled config
before it reaches the server (same rules as the running service, which fails closed and reports
`disabled` on the public status endpoint):

- `apple_team_id`: 10 uppercase alphanumerics, with a non-empty `ios_bundle_id`.
- `android_package_name` plus at least one 32-byte SHA-256 fingerprint (colon-separated or compact
  hex). Include every Android signing identity that should be accepted, such as debug and Play
  signing; do not substitute an upload-key fingerprint for Play's app-signing certificate, and verify
  values against publisher records first.
- At least one bare HTTPS `web_origins` entry on the RP ID or one of its subdomains.

The signing identities are the property of the iOS and Android signing owners; leave
`apple_team_id` and `android_sha256_cert_fingerprints` empty until those owners confirm them. While
`enabled = false` the identity values are not validated, so the non-signing values can be filled and
the association documents verified first. iOS Associated Domains include the exact main and dev
hosts, and the matching AASA `appID` must be `<TeamID>.tj.yourtj.forumApp`; each configured hostname
must serve its AASA or Digital Asset Links document directly over HTTPS without redirects. Android
association binds the package name to the configured fingerprints. Passkey credential encryption and
user handles derive from `app.signingKey`; rotating that key makes existing credentials unusable.
Keep it stable and include credential re-enrollment in any planned key rotation.

After a reviewed config rollout, verify both files and the public enabled flag:

```bash
curl --fail --silent --show-error https://f.yourtj.de/.well-known/apple-app-site-association
curl --fail --silent --show-error https://f.yourtj.de/.well-known/assetlinks.json
curl --fail --silent --show-error https://f.yourtj.de/api/auth/passkey/status
```

Check the corresponding `dev.yourtj.de` paths for dev. Keep `enabled = false` if any signing identity
or domain association is unknown; invalid enabled configuration fails closed and hides the client
entry. A `disabled` status alone cannot distinguish "not enabled" from "configured but invalid", so
read the server log before concluding that passkeys are not deployed.

Enable, disable and roll back through the same reviewed path: change `enabled` in
`deploy/instances/<env>.json`, merge, then let the next instance deploy apply it, or run the
`Apply / instance config` workflow for a config-only change. A config apply that fails its health
check restores the previous config transaction. Disabling stops every passkey ceremony while leaving
registered credentials in place, so re-enabling needs no re-enrollment unless `app.signingKey` was
rotated.

## Runbooks to write

- Meilisearch index rebuild, backup
- Logging & monitoring (config [log] slow SQL, rolling logs; health probes)

PK audience migration rebuilds the natural-key dictionaries and related projection keys in
one transaction. Failure leaves the old schema intact for a retry; rehearse it against the
dev database snapshot before production. Source ID allocation stays within the JavaScript
safe integer range, and upstream IDs outside the supported range are rejected before writes.

## Course catalog search operations

**Current**: configured deployments use the shared Meilisearch `courses` index for
catalog keywords. PostgreSQL validates visibility, exact filters, review ordering
and totals. A configured unavailable/incomplete search index returns HTTP 503 with
`Retry-After`; it does not fall back to expensive SQL text scans. Catalog execution
is limited to two concurrent requests per process and four seconds, with database
cancellation propagated through list hydration. Public filter dictionaries are
cached for five minutes.

On the authoritative instance (`maintenance_enabled = true`), startup applies managed
settings to an existing course index, including the exhaustive pagination limit. The
whole operation has a 20-second deadline including retries and task-completion checks.
Read-only shared instances do not change the index. A missing index is never created
by this settings-only repair: rebuild the projection explicitly. Failed configuration
remains observable and searches retain the retriable 503 boundary; no SQL fallback is introduced.

To refresh projection fields in an older index, run:

```bash
./bin/yourtj-hub rebuild-course-search --in-place
```

This command updates documents without emptying the live index. Full
`rebuild-course-search` still removes stale documents by clearing and rebuilding;
use the in-place refresh for additive projection upgrades. Both commands wait for
the index-settings task to succeed before changing documents and scan courses by
the last processed ID, so deletion of earlier rows cannot skip a later batch.
Failed or canceled settings tasks abort the command. Both paths retain
PostgreSQL as the source of truth. Keyword matching uses the same Meili index as
aggregate search; instructor filters and scoring remain database-owned. The index
must have `pagination.maxTotalHits` at least 20,001; queries above 20,000 candidates
fail explicitly rather than returning incorrect totals.

PostgreSQL connections default to `jit=off` for interactive workloads. An explicit
DSN `jit=on` opts in. For a running older binary, `ALTER DATABASE <database> SET jit = off`
changes the default for new connections; existing connections need to rotate before
it takes effect. This database default survives application rollback. Keep a record
of any prior database-level setting before changing it.

The instructor-to-offering lookup uses `idx_course_offering_instructor_teacher` on
`course_offering_instructor(instructor_id)`. AutoMigrate adds it on a new deployment.
For a busy existing PostgreSQL database it can be created ahead of application
replacement with `CREATE INDEX CONCURRENTLY`, using the same name and column. The
existing offering-ID indexes remain valid throughout rollback.

## Admin search index maintenance

**Current**: 站点管理权限用户从管理后台 →「搜索索引」（`/admin/search`）检查或更新
`topics`、`users`、`categories`、`courses`、`wiki_pages`。页面显示引擎版本、实时文档数、
代码要求的投影版本、上次逐条检查观察到的版本及差异；版本 0 显示「未标记」。
这些检查记录是历史观察，不保证之后发生的写入已同步。

1. 部署新二进制后打开页面，点击「检查全部」。检查会比较文档 ID、公开字段和辅助
   搜索字段、版本标记、searchable/displayed/filterable/sortable 设置及课程分页上限。
2. 对需要更新的索引点击「重建更新」，或使用「重建全部」。确认后任务在后台执行，
   不受浏览器请求时限或关闭页面影响。原有文档保持可搜索，每批替换写入确认成功后
   才推进；失效文档经数据库复核后清理，删除期间恢复的文档会重新写入。
3. 查看最近任务与检查结果。任务「执行结束」表示操作完成；只有设置匹配、文档无
   差异且扫描期间未检测到索引变化时才显示「上次检查完整」。检测到变更时再次检查，
   仍有差异时重新提交重建。失败任务最多自动重试三次，终态失败后可以手动重试；
   详细错误保留在服务器日志，页面不暴露内部地址或文档内容。

维护每个源数据批次最多读取 100 行，Meili 写入和读取每批最多 100 个文档，批次间
让出 100ms。同一数据库仅允许一个等待／运行／重试中的维护任务。单次任务最多
30 分钟，单索引扫描上限 250,000 个文档；超限或未完成的工作不会报告完整。
维护会增加负载，宜在访问低峰运行；不需要扩容或临时复制整套索引。

`[meilisearch] maintenance_enabled` 默认 `false`。配置模板从实例声明渲染，main 为
`true`，dev 为 `false`，因为二者共用 Meili。其他部署只应在该索引的权威数据库实例上
启用；不能让不同数据库同时维护相同索引。任务绑定创建时的 `server.url`，复制到其他
实例的任务会被跳过，其报告也不会显示为本实例检查结果。关闭维护开关后只读状态仍可查看。

GitHub `Deploy / main` 仅部署应用和渲染配置，不自动执行索引全量更新。后台重建与 CLI
`rebuild-course-search --in-place` 的区别是：后台流程还清理失效文档、重新检查并保存进度；
CLI 的原地刷新仅补写字段。管理页只在可见且存在活动任务时每 5 秒轮询，失败、离开页面
或任务终止后停止；点击「刷新状态」可重新获取状态。

## Agent isolation during database replacement

Agent instance identity and stream epoch are deployment state outside business database backups.
Database restore rotates the epoch before reopening; dev snapshot synchronization also revokes copied
Agent credentials/secrets, clears Agent-derived rows and disables ingress/production/outbound switches.
See the [Agent runbook](agents.md#retention-restore-and-rollback) for activation and reconciliation.


## Account email public URLs

`Current`: account-email action and recovery links use the non-blank site setting `siteUrl`; only a
blank value falls back to `server.url`. Configure the actual browser-facing public HTTP(S) site URL,
without credentials, query parameters or fragments. Do not assume a production host from the
repository, a copied database or SMTP settings. A non-empty incorrect `siteUrl` overrides a correct
`server.url`; an SMTP configuration test alone does not validate account-email links.

If an account email contains a wrong or unusable origin, correct `siteUrl` in site settings (or the
`server.url` fallback and restart when applicable), allow the settings cache to refresh, then ask the
owner to sign in through the known site address and explicitly resend from email settings. Already
delivered messages are not rewritten. Activation validity still starts at issuance and expires after
24 hours even if the queue or provider delayed delivery; requesting another message does not extend
an old token. Do not edit tokens or user activation data to compensate for URL configuration.

Activation tokens require the dedicated purpose-bound format described in the
[activation-token boundary](../product/identity-and-access.md#activation-token-purpose-boundary).
When enabling this format, previously issued and queued shared-key activation links
become unusable. Queued legacy messages are not purged or re-signed and may still be
delivered; direct affected owners to sign in at the known site and resend from
email settings. Do not restore shared-key parsing as a compatibility workaround.

`Partial`: the existing URL selection is not an origin-health or deliverability check. Operators must
verify their own host/configuration; this content recovery does not introduce a new URL validator,
queue expiry policy or delivery guarantee. See [account email recovery](../product/identity-and-access.md#account-email-content-and-recovery).
