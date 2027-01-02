# Contracts, Data & Derived Projections

> Doc type: architecture
>
> Status: Active (contract pipeline `Partial`)
>
> Owner: Platform maintainers
>
> Last verified: 2026-11-12

## Contract status

The contract capability is **Partial** (all JSON routes are described; generated Dart and a few
protocol surfaces remain open). The controlled OpenAPI 3.1 entry point is
`packages/api-contract/openapi.yaml`. Every `/api` JSON route is covered by an OpenAPI operation —
the [coverage report entry](../../packages/api-contract/coverage-matrix.md) explains how to generate
the route-by-route list and find the report for a CI run,
and CI rejects any route that is neither contracted nor listed. By domain:

- auth and account: password login, login public key, TOTP (verify + management), logout,
  registration/password recovery, mobile OIDC exchange, session management, captcha, user-card,
  profile/email/username/avatar/badge settings, upload-avatar, change-password, OAuth
  bindings/unbind, and the user content lifecycle (my-content, deleted-content, restore,
  batch-delete, purge, content-event, account-close);
- forum: topic write, post CRUD/window/revisions, topic status/delete, link-preview resolution, like/bookmark/watch on
  topics and posts, follow-user, report, aggregate search, site statistics, notifications/unread,
  chat, and the moderator workbench (`/api/forum/moderation/*`);
- independent status: `apps/status/api/openapi.yaml` owns the Worker `/api/status` response;
  TypeScript is generated into `apps/status/src/generated/`, with fixture and handler validation in
  that application's tests. This API is outside Gin and the forum/mobile client contract.
- admin console (`/api/admin/*`): user/role/category/moderator management, topic/post moderation,
  agent administration, operation records, traffic overview, content contribution statistics
  (`paths/admin-stats.yaml`: `/api/admin/stats/{category-summary,category-trend,user-ranking,user-detail}`,
  admin-only reads over published content and like relations), page settings, site settings, and
  data import/export;
- Agent public API (`/api/v1/agent/*`), course catalog + reviews + moderation, and the PK
  scheduler (`/api/pk/*`: public read-only dictionaries/catalog/details plus the login-gated
  `/api/pk/plan-items` schedule-plan cloud sync GET/PUT/DELETE — independent integer revisions,
  conditional single-plan writes/deletes, at most ten plans and 1 MB per plan; content is erased on
  account close. Legacy `/api/pk/plans` becomes unavailable after migration);
- Wiki 域（`paths/wiki.yaml` + `paths/wiki-sync.yaml`，GitHub 唯一真实源模型）：公开读
  `GET /api/wiki/{tree,namespaces,home}`；管理端 `/api/admin/wiki/*`（PageManager：只读树 +
  `sync/status` / `sync` / `sync/runs` / `sync/webhook-secret` 读写 + asset CDN 设置）与公开
  `POST /api/wiki/webhook`（GitHub push 事件，HMAC-SHA256 验签）。写即发布/CAS/版本历史/回滚/
  diff/编辑者/命名空间 CRUD 等站内写端点均已**退役**（编辑/审核/历史/贡献者走 GitHub PR，
  命名空间由仓库顶层目录同步驱动），不得重新加入契约——覆盖门禁会拦下任何未申报的路由变化。
  公开读与 `/api/admin/wiki/{tree,sync/status,sync/runs}` 在数据库查询失败时返回
  **HTTP 500 + `wiki.readFailed`**（契约已声明 500 响应），与真实空 wiki（200 + 空结果）
  严格区分（issue #287）；GitHub SSOT 下站内无「编辑者」概念，`wiki.home` 的 `recent[]` 与
  详情负载的 `editorId`/`editorName` 字段已移除；Git 作者信息由详情页 `contributors[]` 提供
  （无论坛数字用户 ID）：同步器从仓库 `git log` 按 email 聚合贡献者与提交数，GitHub noreply
  隐私邮箱解析出 `username` → 前端拼 `avatarUrl`（`github.com/{user}.png`）与 `githubUrl`
  外链；自定义邮箱贡献者两者为空（前端降级首字母占位）（issues #291/#310）。

- Wiki 局内搜索 `GET /api/wiki/search` 使用 Meilisearch 的 `wiki_pages` 段落索引：每个段落
  一个文档，公开 API 再按页面聚合结果。`q` 最长 100 个字符，`limit` 默认 12、最大 20；
  `total` 是去重后的公开页面数，不是段落命中数；Meilisearch 不可用时返回 HTTP 200、空
  `items` 与 `searchUnavailable: true`。结果中的 `anchors` 来源于 `wiki_pages.para_anchors`
  投影，前端用 `#s-<n>` 精确跳转。页面更新、无段落页面和 Wiki 软删都会先清理该页面旧
  段落文档，搜索索引只作为可重建投影。

The remaining **Partial** gaps are not missing routes but: the OIDC Provider standard endpoint
suite (separate OAuth/OIDC contract track), AI-readable text surfaces (`/llms.txt` etc.), and
remaining hand-maintained Dart mirrors (generation is `Partial` for an explicit model registry).

Paths are split per domain under `packages/api-contract/paths/` (for example `auth.yaml`,
`auth-sessions.yaml`, `forum-topics.yaml`); new coverage adds a new per-domain file instead of
extending an existing one, so parallel contract PRs only meet in the `openapi.yaml` entry point and
the generated TypeScript output.

The first coverage intentionally describes the current legacy wire behavior. A business failure commonly
uses HTTP `200` with `{ "code": 1, "result": null, "messageCode": ... }`; consumers must inspect the
JSON envelope rather than treating every 2xx status as application success. Middleware-owned failures
such as unauthenticated access, frozen or unresolvable authenticated accounts, and rate limiting remain
HTTP `401`, `403`, and `429` with the same failure envelope. Topic write's current permissive `UpButterReq`
wrapper reports malformed or incomplete JSON as
an HTTP `200` validation failure, not a guaranteed `400`.

Guard failures are declared per operation, not copied from a neighboring write.
The account decoration catalog, anonymous identity state and owner appeal-history GETs
require a session but have no writable-account guard; GET bypasses cookie CSRF checks,
so these reads do not declare HTTP `403`. Admin decoration GETs retain `403` because
their account and administration permission guards can reject the request.
Author appeal GET/POST ownership or missing-target/version failures use HTTP `200`
with `content.appeal.notFound`, hiding whether another author's target exists.
The moderator endpoints retain their `permission.denied` examples for missing
moderator-access permission; scoped review failures have their own moderation codes.

Chat send and read mutations commit message rows, conversation summaries and unread counters in one
database transaction. `POST /api/forum/chat/mark-visible` accepts 1–100 explicit incoming message IDs;
it validates the entire batch before changing any state, acknowledges duplicate/already-read IDs
idempotently and subtracts only newly read rows from the stored recipient counter; sends increment
that counter under the same conversation lock. Neither operation recounts the unread backlog.
It does not infer that earlier IDs were seen. `POST /api/forum/chat/message-read-states` returns flags
for selected incoming or outgoing IDs
without message bodies, reading flags and the stored counter under that same lock for a consistent
snapshot. Legacy counter drift is not automatically recounted by this bounded lookup. The legacy
`mark-read` route remains compatible and still clears the whole conversation when older clients call it. These operations use the existing message `is_read` rows;
there is no persisted highest-read watermark or schema migration.

`GET /api/forum/events` is a `text/event-stream` invalidation channel for an authenticated foreground
client. The `hello` frame has `resync: true` on every connection; `chat.changed`,
`notifications.changed` and `unread.changed` carry owner-scoped hints only. The client reconciles
via REST cursors after hello, reconnection or an interrupted stream; SSE has no replay IDs and never
carries message bodies, previews or authoritative unread counts. Chat write/read hints are published
only after their transaction commits, and notification hints after persisted notification mutations.
Each subscription has a bounded queue; overflow closes the stream, forcing a REST resync rather
than silently losing an event. The server permits at most five streams per user and 10,000 per
process. Session rows and token versions are checked without the profile cache at handshake and
every five minutes, independently of the 15-second transport heartbeat;
a database failure closes the stream for retry without declaring logout. This hub is process-local:
serving the same forum from multiple processes requires a shared invalidation transport before
this stream can guarantee prompt cross-instance updates. REST remains correct independently. The
delivery and scaling tradeoffs are recorded in [MADR 0036](../decisions/0036-foreground-realtime-invalidation.md).

## HTTP method contract: HEAD vs GET (issue #411)

The single-binary app is served directly by Gin behind a CDN / reverse proxy
(1Panel + Cloudflare in production; no in-compose nginx). Probes, cache
warmers, and CDN origin checks frequently use `HEAD`; this section is the
contract for what `HEAD` means on the forum's own listener
(`apps/gooseforum/app/http/routes/bridge.go` → `RegisterByGin`).

### Mechanism: Gin v1.12 does not synthesize HEAD for GET

Gin registers and routes methods **exactly** as declared: a `HEAD` request
only matches a route explicitly registered for `HEAD`. In this codebase the
complete explicit HEAD surface on the **production** listener is produced by
two calls and one helper:

- `StaticFS("assets", ...)` and `StaticFS("static", ...)` register
  `GET` **and** `HEAD` for `/assets/*filepath` and `/static/*filepath`
  (`route4api.go` `assertRouter`);
- `mcpRoute.go` explicitly registers `HEAD` for `/mcp` alongside `GET`, `POST`,
  `PUT`, `PATCH`, `OPTIONS`, `DELETE`, `CONNECT` and `TRACE`. Other methods
  such as `QUERY` return 404 before MCP authentication.

In dev mode (`app.env != production`) `assertRouter` additionally
registers a Vite reverse proxy via `Any("assets/*path")` (`route4api.go`),
which answers HEAD for `/assets/*` as well. The contract tests and the
tables below exercise the production listener.

Everything else — SSR pages (`/`, `/p/post/:id`, ...), `/health`,
`/robots.txt` / `/sitemap.xml` / `/rss.xml`, JSON APIs (`/api/...`), and the
file download route `/file/img/*filename` — is GET-only. `HEAD` on those
paths is not a route error but the plain NoRoute handler, i.e. the same
`404` JSON envelope an unregistered method gets. The Go `net/http` server
then strips the response body on the wire (RFC 9110: HEAD responses never
carry a body), so a CDN or proxy never sees NoRoute's JSON payload on a HEAD
request.

### Supported HEAD surface (static assets)

The two static mounts answer HEAD, and each carries its own production cache
header via a mount-level subgroup in `assertRouter` (`AssetsCache` on
`/assets`, `BrowserCache` on `/static`; Gin captures group middleware when
each route is registered, so neither header leaks to the other mount). The
contract therefore promises:

- `/static/*filepath`: HEAD == GET status and headers, **including** the
  long-public `Cache-Control` (`public, max-age=18144000`);
- `/assets/*filepath`: HEAD == GET status and headers, **including** the
  immutable `Cache-Control` (`public, max-age=31536000, immutable` — Vite
  filenames carry a content hash, so a byte change always changes the URL);

both with an empty body on the wire.

| Request | Status | Body | Content-Length | Content-Type / Cache-Control |
|---|---|---|---|---|
| `GET /static/...` | 200 | full file | set | set |
| `HEAD /static/...` | 200 (same as GET) | empty (never sent) | set, same as GET | same as GET |
| `HEAD /static/...` with `Accept-Encoding: gzip` | 200 | empty | unset (no body was written, so the gzip middleware cannot size it) | Content-Type present; no Content-Encoding |
| `GET` / `HEAD /assets/...` (built entry) | 200 | full file / empty | set, same across methods | Content-Type set; immutable `Cache-Control` |

`HEAD` for an existing asset is therefore safe for cache existence checks
(both mounts guarantee their production `Cache-Control`).
`HEAD`/`GET` for a *missing* asset are both the same NoRoute 404: gin's
StaticFS handler hands failed file opens to the engine's NoRoute chain
(`controllers.NotFound`), so both methods answer the identical 404 JSON
envelope — HEAD simply never sends the body on the wire. Failure responses
carry `Cache-Control: no-store`, never a mount max-age: both cache
middlewares defer the header decision to the final response status
(`httputil.DeferCacheHeader`), so a missing content-hashed chunk during a
deploy rollback cannot be pinned into browser or shared caches. The `/assets`
contract tests probe a file the Vite build actually emits
(`static/dist/.vite/manifest.json`, site entry) and skip when the build
output is absent — `dist/` is never committed and CI never builds the
frontend.

### Unsupported HEAD surface (dynamic GET routes)

| Request | GET status | HEAD status |
|---|---|---|
| `/health` | 200 (db ping ok) / 503 | **404** |
| `/robots.txt`, `/sitemap.xml`, `/.well-known/mcp/server-card.json` | 200 | **404** |
| `/` (SSR home) | 200 | **404** |
| `/api/login-public-key`, `/api/forum/get-site-statistics`, ... | 200 | **404** |
| `/file/img/:filename` (existing upload) | 200 | **404** (no HEAD route registered) |
| write-only endpoints (`POST /api/forum/topics/write`, `POST /file/img-upload`, ...) | 404 (method not routed for anonymous GET) | **404** — the controller never executes |

Consequences for operators and integrators:

- **Probes must use `GET`.** `deploy.sh`, compose health checks, and 1Panel /
  Cloudflare health endpoints already use `GET /health` (curl `-fsS`). Do not
  switch monitor probes to `HEAD /health`: they would receive the stable
  404 NoRoute response even when the service is healthy.
- **HEAD has no *business* side effects — but it is not free on `/mcp`.**
  Write controllers are reachable only via their registered method
  (`POST`/`PATCH`/`DELETE`/`PUT`). No write route has a HEAD registration, so
  a HEAD request never triggers a write; unregistered methods on write paths
  answer the stable 404 envelope. `/mcp` explicitly registers HEAD, so
  `HEAD /mcp` runs the `mcp.auth` per-IP rate limiter and consumes the same
  quota as any other `/mcp` request — repeated HEAD probes can exhaust the
  quota and make legitimate MCP calls answer 429. Health probes must use
  `GET /health`, which is outside the MCP rate limits. If a future change
  needs HEAD on a dynamic route, register it explicitly and run the
  routes-snapshot gate (`TestRoutesSnapshot`) — the snapshot carries HEAD
  only for the two static mounts (`/assets/*filepath`, `/static/*filepath`)
  and `/mcp` today, and `TestHeadRouteRegistrationContract` pins that exact
  surface.
- **CDN origin checks**: if a CDN is configured to validate origin
  availability with HEAD against a page or API URL, point it at a `/static`
  or `/assets` asset (both mounts carry their production cache header) or at
  `GET /health` (use GET).

### Guard tests

`apps/gooseforum/app/http/routes/contract_head_http_test.go` asserts this
contract against the real `RegisterByGin` assembly over a real HTTP server:
the registered HEAD route set is exactly the static mounts + `/mcp`; `/static`
HEAD equals GET in status and headers (including the long-public
`Cache-Control`); `/assets` HEAD equals GET including the immutable
`Cache-Control`, probed against a manifest-emitted file and skipped without
`pnpm build`; missing assets on both mounts answer 404 with
`Cache-Control: no-store` (`TestHeadContractMissingAssetsAreNotCacheable`);
dynamic GET routes and write-only endpoints answer 404 to HEAD; and no body
ever reaches the wire on HEAD. The
tests pin `server.gzip` on, so the gzip assertions hold under any local
`[server].gzip` setting.

## Contract pipeline (Partial)

```
Go controller, route wrapper, and Gin middleware (current behavior)
   │  manually maintained operation descriptions
   ▼
packages/api-contract/openapi.yaml + paths/ + components/
   │  Redocly lint and bundle             │  openapi-typescript
   ▼                                      ▼
packages/api-contract/fixtures/      @gooseforum/client/openapi types
   │                                      │
   └──── route-level httptest assertions ──┴──── CI generated-output no-diff gate
```

- **Go behavior is the fact source**: controllers, route wrappers, middleware, and their `httptest`
  coverage establish the behavior being documented.
- **OpenAPI is the controlled protocol source**: each covered operation documents that behavior in a
  reviewable, consumable format. It is split into entry point, paths, and schemas but linted and bundled
  as one contract.
- **Generated Web types are artifacts**: `@gooseforum/client/openapi` exports only the generated OpenAPI
  types under `src/gen/`; it does not replace the existing hand-written page payload contracts or create
  a request client. CI regenerates the types and rejects an uncommitted diff.
- **Fixtures are representative wire samples**: committed JSON fixtures capture stable envelope shape,
  message codes, and rate-limit metadata. The route-level Go tests exercise real Gin route chains and
  assert the actual status, envelope, result shape, and `Retry-After` behavior against those fixtures.
  Push subscription/device writes include missing-session, frozen/pending-account, CSRF and shared
  `interact` rate-limit responses. Their HTTP fixtures exercise the production `apiRoute` assembly;
  contract script tests also require the 429 header/schema and the pending-account example.
- **Mobile/Dart generation is `Partial`**: [the selected model registry](../../packages/api-contract/dart-models.json)
  generates `ActivationStatus`, `RegisterPushDeviceInput`, and `UnregisterPushDeviceInput` into
  `core/lib/src/gen/openapi_models.dart` from `components/schemas.yaml`. Existing import paths re-export
  those classes. `pnpm generate:dart` updates the artifact; `pnpm check:dart` compares it without writing
  and is part of the contract gate. Changes anywhere under the mobile core `gen/` directory select
  that CI gate, including output-only edits. The generator accepts closed, flat objects with
  string/integer/boolean fields; optional fields are nullable and omitted from request JSON when null.
  Unsupported selected schemas fail generation rather than silently guessing. String enums and
  bounds remain server-validated; this is wire-model generation, not runtime schema validation or
  an HTTP client. Unlisted models, tolerant parsing, and custom getters remain manually maintained.
  See the [tooling guide](../../packages/api-contract/README.md) and
  [generation decision](../decisions/0129-selected-dart-wire-model-generation.md).
- **Link-preview fixtures are cross-client policy inputs**: `link-preview-markdown-candidates.json`
  is consumed directly by Web and Flutter tests, while the resolver response fixture pins the
  `/api/link-previews/resolve` envelope. The operation accepts at most five URLs; clients render at most
  five standalone-paragraph previews and keep the raw Markdown as the only editable source.
- **Blank-line fixtures are cross-renderer policy inputs**: `markdown-blank-lines.json` is consumed
  directly by Go, Web and Flutter tests and pins where extra blank lines between Markdown blocks render
  as empty-line spacers ([MADR 0133](../decisions/0133-visible-blank-lines.md)).
- **Image-width fixtures are cross-renderer policy inputs**: `markdown-image-width.json` is consumed
  by Web and Flutter tests and pins the `#w=<preset>` destination fragment, its 160px minimum and
  editor snapping ([MADR 0131](../decisions/0131-relative-image-width.md)).
- **Math-segment fixtures are cross-renderer policy inputs**: `markdown-math-segments.json` is consumed
  by Go, Web and Flutter tests and pins which text becomes math (delimiters, whitespace guards,
  escapes, brace balance) and whether it is display math. Offsets are left out because Go counts
  bytes while Web and Flutter count UTF-16 units.
- **Route coverage is gated**: `TestRoutesSnapshot` (`apps/gooseforum/app/http/routes/routes_dump_test.go`)
  dumps every route `RegisterByGin` registers under the default config into
  `packages/api-contract/fixtures/routes-snapshot.json` (OIDC `/api/oauth/*` endpoints are excluded —
  they are only registered with `oidc.enabled=true` and are tracked in their own slice). After a route
  change, regenerate with `YOURTJ_UPDATE_ROUTES_SNAPSHOT=1 go test ./app/http/routes/ -run TestRoutesSnapshot`;
  `go test ./...` fails on snapshot drift. `scripts/check-route-coverage.mjs` (part of `pnpm run check`)
  then requires every snapshot route to be either an OpenAPI operation or listed in
  `packages/api-contract/route-coverage.json` (`excluded` for non-JSON-API routes such as SSR pages and
  static assets, `knownUncovered` with an owning slice for pending `/api` routes), rejects stale or
  dangling list entries and contract operations with no matching route, and generates the ignored
  `packages/api-contract/.tmp/coverage-matrix.md`. CI publishes this report in the contract job summary
  and `api-route-coverage` artifact with the checked-out source commit. Only generated TypeScript
  types require a committed diff; route snapshots, coverage exceptions and contracts remain committed
  inputs. Independent route changes may still require merging those inputs; regenerate the report
  after merging rather than resolving generated rows. A failed coverage check removes the previous
  local report. Net effect: a new route that is neither contracted nor listed turns CI red.

Breaking-change comparison is not a current gate. Enable a base-versus-head bundled-spec breaking
gate (for example `oasdiff` against the bundled base and head specs) in a separate change; that gate
must compare the PR base and head contracts rather than a hand-maintained duplicate baseline. Route
coverage reached 100% of `/api` routes with issue #277, so both sides of a PR comparison now carry
complete operation coverage and the precondition for such a gate is met.

## Data model

- Migrations: upstream `app/migration` (Go migrations, run at startup/CLI); PostgreSQL 16+ owns business data and `file_data`. The [offline procedure](../operations/academy.md) covers existing files and review evidence.
- Post revisions: `post_revisions` retains immutable body/rendered HTML, content type and first-post
  title/categories/gallery snapshots. Review status, reason, actor and time are mutable results.
  `posts.latest_revision_id` selects the latest submission; `published_revision_id` records the approved
  version. After a direct owner edit `latest_revision_id` becomes 0 while `published_revision_id` keeps
  the last approved snapshot, so a zero `latest_revision_id` means the row itself is the public
  projection. Normal public rows remain unchanged while a new candidate is pending or rejected. The
  owner overlay is built on copies and never enters a shared public cache. Legacy public rows get a
  baseline from the current row on their next moderated edit; existing active pending rows are adopted
  by data migration 31, in bounded batches, idempotently. A legacy overwritten public version is not
  reconstructed from incomplete history.
- Moderated saves commit the revision, private `post_revision` file usages and `content-review` task
  atomically. The worker and human review use the same version-checked transaction, locking post then
  topic; only the latest active pending revision can change publication. Approval replaces all fields,
  public file references and search/counter projections together. Transfer to human review, human approval,
  and rejection each record an owner notification in that transaction; automatic approval is quiet.
  Pending revisions with `reviewed_at` already have a human-queue receipt, so retries do not repeat it
  and late automatic results cannot override the handoff. `content-published` tasks deliver existing publication events/pushes after commit;
  realtime `content.changed` carries no content and asks the author to reconcile via authenticated REST.
- Revision history remains read-only. Pending/rejected bodies are excluded from public history;
  the author reads the latest rejected candidate through content management. Deletion/retention guards
  apply to revision projections and files as well as ordinary posts. Final deletion retains audit bodies
  under [the retention decision](../decisions/0021-deletion-final-state-data-retention.md), while normal
  read/export/review paths cannot expose or republish them.
- Manual topic/post rejection requires a nonblank author-visible plain-text reason, bounded to 512
  Unicode characters. The existing revision stores the reason, actor and review time; operation logs
  reference the revision without duplicating its private explanation. Compatibility rejection of an
  unversioned row creates this decision snapshot under the post/topic locks in the same transaction as
  its blocked status, retaining its already registered inline/gallery image references as private
  revision references. Appeal approval can then publish those same references without losing image
  read access; it grants no new URL ownership. Rollback removes both, and a later reviewer cannot overwrite it. Author views and
  appeals reuse this record; notification, push and external HTTP payloads omit the explanation.
- State machines: business lifecycles use explicit state machines (e.g. topic:
  draft/published/archived/deleted), not ambiguous boolean combinations (product principle 9).
- Soft/hard delete policy is decided with the database migration decision; record in the note.
- Agent model: `users.actor_type` (0 human / 1 bot) plus `agents` (user_id PK-join, token_prefix,
  token_hash, webhook_endpoint, enabled, created_by, last_used_at); `users.username` has one database
  unique index shared by human and bot accounts. Bearer tokens are stored only as hashes; independent Webhook signing keys are encrypted.
  The token prefix is a non-secret lookup key. Token rotation is a compare-and-swap on the current prefix
  (concurrent rotations fail loudly); disable clears the token hash, so re-enabling requires an
  explicit rotation. Rotation, disablement, and profile changes use column-scoped updates rather
  than saving stale snapshots; successful authentication touches `last_used_at` at most once per
  minute.
- Agent public API coverage is `Current` under `/api/v1/agent`: identity, topic list/create,
  post list/create and search are described in [agent.yaml](../../packages/api-contract/paths/agent.yaml);
  event inbox/cursor reads, individual event reads and ACK are described in
  [agent-events.yaml](../../packages/api-contract/paths/agent-events.yaml). These Agent operations use
  the `Agent` tag and `agentBearerAuth` security scheme. Route-level tests cover the core forum operations and
  canonical `auth.required` 401 envelope, plus event ownership, cursor reset, ACK and withdrawal.
  Agent content writes reuse the human topic/post rate limits; browser-only honeypot, captcha,
  and new-user cooldown gates are skipped.
- `Current`: Agent mention candidates, durable interaction and broadcast events, cursor/ACK,
  signed Webhooks, and source-linked idempotent writes are covered by the Agent event contract.
  Content transactions freeze source intents and subscription generations; workers materialize
  events and bounded delivery tasks. The [Agent runbook](../operations/agents.md) owns activation,
  retry, retention and restore rules. External-runner and device acceptance remain `Partial`.
- SQL connections enable GORM error translation so uniqueness races map to stable domain errors. The
  structured GORM logger implements `ParamsFilter`; parameterized logging therefore keeps bind values
  out of rendered SQL instead of relying on an otherwise inert configuration flag.
- Search index sync is event-driven: topic publish/update/delete events keep Meilisearch documents in
  sync; the index is a rebuildable projection (`rebuild-search-index` CLI), not the only truth.
- Wiki paragraph search follows the same projection rule: `wiki_pages.para_anchors` is derived from
  rendered Wiki Markdown, and the `wiki_pages` Meilisearch index is rebuilt from the database or
  incrementally replaced per page. Public search applies the page visibility boundary both in the
  index filter and in the service aggregation defense check.
- Course aggregation & lineage (2026 课程沿革): `course.review_scope`（teacher/team/course 三档）
  与 `course.team_key`（教学团队键）驱动课评聚合口径——team 档在详情读取时按团队全部卡
  实时聚合评分/分布/教师名单（无独立投影表）；`offering.teaching_class_id` 构成
  唯一索引，是排课物化与历史数据包导入共享的 offering 定位键（物化为权威写入源，导入
  从属复用；两源均不写 `offering.status`）；`instructor.teacher_code` 落库工号供规则引擎
  跨学期匹配。物化以一致性快照读取 PK，拒绝活动同步或未完整抓取的数据；同步租约覆盖
  时间片重建和课评物化。教学班换教师保持 offering ID、评价及人工隐藏状态，修正可迁移的
  onesystem 班号别名并入队旧/新课程统计和搜索重建。多人班保留仍在授课的原身份教师，
  新班按工号/姓名稳定选择；团队评价范围仍由 `review_scope/team_key` 显式维护。
  `course_relations` 沿革表（from_course_id → to_course_id，relation_type
  EQUIVALENT/RENAMED_FROM/SPLIT_FROM/MERGED_FROM/RELATED，source rule/manual，status
  pending/approved/ignored/merged，evidence_json 证据快照；同 (from,to,type) 唯一）只表达
  语义、不参与课程身份。人工确认等价（EQUIVALENT/RENAMED_FROM）后 `MergeCourses` 物理
  合并：offering（评价/教师关联随行零丢失）与别名（冲突跳过并记录）迁移到 to 卡、from 卡
  隐藏、evidence_json 写入合并快照（`UndoMergeCourse` 按快照反向迁移恢复）；合并/撤销/审核
  均写 `opt_record` 审计。候选由确定性规则引擎 `courseservice/lineage` 产出：
  教学班级级 `course-lineage-scan` CLI（R1-R5，dry-run JSON，输入 pk_course_detail.id）
  与卡级 `course-lineage-seed` CLI（E1-E3，装配课程目录可见卡在 course.id 层面配对，
  默认 dry-run，`--write`/`--write-family` 幂等写 pending，不复活已处置关系），
  或管理端手动创建；审核面板
  （`/api/forum/moderation/course-relation-*`、`course-merge(-undo)`，OpenAPI 覆盖）按状态
  （pending/approved/ignored/merged）与类型（EQUIVALENT/RENAMED_FROM/SPLIT_FROM/
  MERGED_FROM/RELATED）过滤，支持批准/忽略/撤回处理决定（approved/ignored →
  pending；merged 只能走 `course-merge-undo`）/合并/撤销。

## Task queue & background workers

- `task_queue` rows carry a `type` string; workers poll by **type prefix** so task types never leak
  across handlers:
  - `email.*` (activation/reset_password; legacy `activation` / `reset_password` rows are whitelisted)
  - `export` (data export)
  - `import` (staged, checksum-addressed JSON import)
  - `file-migrate` (BLOB → object storage migration)
  - `topic-search.*`, `user-search.*`, `category-search.*`, and `course-search.*` (search projections)
  - `webpush.*` (Web Push notification/chat-message sources; VAPID endpoints, 404/410 cleanup)
  - `nativepush.*` (native APNs/JPush/FCM notification/chat-message sources; terminal-task
    cleanup cron at `12 3 * * *`)

Push tasks carry a recipient and a typed committed source (`notification` or `chat_message`).
Nullable unique `dedup_key` values bind channel/source/id/recipient without constraining other task
families. Chat queue rows participate in the message/forward transaction; a savepoint isolates queue
failure, and workers cannot see rolled-back rows. Activity enqueue follows persisted notification IDs.
Delivery rechecks ownership, visibility, blocks, read state, mute and account policy. Sparse user
`push_preferences` JSON distinguishes selective defaults from explicit group choices. New notification
rows persist a separate direct-mention reason for portable SQL filtering; historical rows default false.
Push is a best-effort projection, not a read or delivery fact. Clients reconcile through REST/SSE.

- Task claiming is **atomic with a lease** (issue #138): a worker claims a row via a CAS update
  (`pending/retrying → running`, `RowsAffected = 1`), so concurrent workers/processes never execute
  the same task simultaneously from the queue's perspective. Each claim generates a fresh,
  non-reusable fencing token (`lease_token`); `processed_at` only tracks the lease start for
  expiry-based reclaim. Every write back — terminal state (`success/failed/retrying`), retry
  counter, deletion, and progress payload (`task_json`) — is fenced on the fencing token
  (`status = running AND lease_token = ?`), so a worker whose lease was reclaimed can neither
  overwrite the new owner's cursor nor flip its state. Workers periodically reclaim `running` tasks
  whose lease expired (crashed process), so no task stays stuck in `running` forever.
  **Delivery semantics are at-least-once, not exactly-once**: fencing protects DB state writes but
  cannot cancel a handler's external side effects once a lease is lost — the heartbeat only notices
  loss up to `leaseRenewInterval` (30s) later, a heartbeat `err` (DB blip) branch keeps the handler
  running, and email handlers take no context (`DialAndSend` is uninterruptible). A reclaimed task
  can therefore be executed by the stale worker and then again by its new owner; the fencing token
  only prevents the stale worker from writing terminal state over the new owner.
- Export and migration tasks update `task_json` with progress payloads (`processed/total/errorCount`,
  cursor `lastId`) so the admin panel can render live progress and resume after restarts.
- Import requests are bounded at 50 MiB and staged with mode `0600`; the task payload stores only the
  filename, format, and SHA-256. The worker rechecks the digest, runs row validation and invariant
  rebuilding in one transaction, and keeps the source file on failure. `POST
  /api/admin/data/import/tasks/{taskId}/replay` resets a failed task after the operator has fixed the
  cause. Identical uploads reuse the same task instead of overwriting a failed task's source.
- Search projection rows are transaction-bound for the main topic/category/wiki write paths. User
  profile, likes/follows, and content delete/restore event paths enqueue after the business commit;
  they therefore have a short crash window but remain idempotent, retryable, and rebuildable. A
  worker re-reads current database state before upserting or deleting the external document, so an
  unavailable Meilisearch instance only delays a rebuildable projection.
- Export files land in `data/export/` and are retained 7 days (daily cron cleanup).
- Push registrations: `push_subscriptions` (browser Web Push subscriptions) and `push_device`
  (native APNs/FCM device tokens; token UNIQUE index, per-user 20-device cap with oldest-row
  eviction on new registration). Both tables are purged on account close; dead registrations are
  removed by their workers on delivery failure (web push 404/410, APNs 410/BadDeviceToken,
  FCM 404 UNREGISTERED). Native device routes require login; `push/config` exposes the
  `native` capability gate (`apnsEnabled`/`fcmEnabled`) so clients hide the channel when the
  server has no credentials configured.

## Config-driven features (pageConfig)

New page config types added with this admin backlog work (all persisted in `page_config`, cached in
`hotdataserve`, editable from the admin panel):

| pageType | Struct | Purpose |
|---|---|---|
| `storageSettings` | `pageConfig.StorageSettings` | provider local/s3, endpoint/bucket/region, bucket lookup (auto/dns/path), credentials, optional public URL prefix, optional `internalEndpoint` (S3 mode: routes server-side data-plane operations; empty or same host as `endpoint` → single client) |
| `termsOfService` | `pageConfig.TermsOfServiceConfig` | markdown ToS rendered at `/terms` |
| `securitySettings` (extended) | `pageConfig.SecurityAndRegistration` | + reservedUsernames / bannedUsernames / sensitiveWords / sensitiveAction (block\|review)。reserved 同时约束 username 与 nickname（归一化全等）；banned 含新增词冻结存量；sensitiveWords 经归一化子串扫描覆盖话题/回复/私信/课评/个人资料自由文本。内置默认词库见 `defaultconfig/pageconfig/security.json`（来源 fwwdn/sensitive-stop-words，Apache-2.0），存量空数组由 v27 数据迁移补齐，banned 默认恒为空（防误冻结） |
| `postingSettings` (extended) | `pageConfig.PostingContent` | `llms.enabled`, `llms.fullText`, and `llms.files` gate the public AI-readable projections |

Object storage addressing notes: Alibaba OSS and Tencent COS (buckets created after 2024-01-01)
require virtual-hosted style — use `bucketLookup: dns` with an explicit region; MinIO/R2 accept
`auto`/`path`. Endpoint may include a scheme; it is stripped before building the minio-go client
(`Secure` is derived from the scheme).

## Derived projections

| Projection | Source | Rebuildable |
|---|---|---|
| Search index | Meilisearch | ✅ full rebuild (rebuild-search-index CLI; reconciles with DB by removing documents missing from DB) |
| Counters (replies/likes) | DB aggregate or cache | ✅ recompute |
| Hot lists / feeds | derived queries | ✅ |
| Notification read/unread | user pointer table | ✅ |
| AI-readable exports (`llms.txt`, full text, per-topic Markdown) | published topics and normal, non-deleted posts in the DB | ✅ generated on demand; 10-second cache cleared by topic/reply/category events, direct clear on moderation/reply-edit/topic-category/unpublish paths, and relevant setting changes; full export capped at 5000 topics / 8 MiB / 30 s (truncated with marker) |

Principle: projections must be rebuildable from the fact source; never treat a projection as the only truth.

The AI-readable exports are public text representations, not JSON API operations in the controlled
OpenAPI surface. The homepage adds a `text/markdown` representation of the same llms index when
`Accept` prefers that type and the index is enabled; with the index disabled the markdown body is
only the site heading and description. While the index is enabled, that homepage response uses the
`llms.index` rate limit so it cannot bypass `/llms.txt`. Both homepage representations, including the
JSON page payload, link `rel="describedby"` to `/llms.txt` and `/llms-full.txt`. `GET
/.well-known/mcp/server-card.json` is a separate public discovery document for the existing `/mcp`
streamable HTTP server and its static Bearer authentication. It is excluded from the OpenAPI
surface, contains no credential, and does not publish OAuth metadata. Export visibility follows the
existing forum publication and moderation state:
draft, blocked, pending-review, soft-deleted, or first-post-blocked content is excluded. The index and
full-text exports cover forum topics only and never list wiki pages (`topics.topic_type = 1`), whose
content is the read-only GitHub-synced projection served under `/wiki` (MADR-0005); content statistics
also keep that boundary and never count wiki pages. The per-topic document (`GET /p/posts/{id}.md`)
is the exception: it exports wiki pages again (issue #1166, restoring what #1160 turned into a 404),
so a wiki page with a visible first post is served as Markdown, while the same publication,
moderation and first-post conditions still apply. The index follows
the llms.txt Markdown structure (site heading, optional description, and a `Topics` link list); full-text
and per-topic documents preserve the stored Markdown source. After the first post's content fence, full-text and
per-topic documents list the topic gallery (`topics.image_urls`, or the legacy `first_image_url` when empty;
at most nine) in an `Images` section at the same heading
level as reply headings. Each entry is a `- ![image N](<absolute URL>)` line. Site-relative paths are joined to
the configured site URL, absolute http(s) URLs are kept, and unsafe or unresolvable entries are skipped.
It lists at most the first nine images, like the Agent API. The web topic page can show more for
older topics or galleries extracted from the body. The section is counted in the output byte budget. When the first post is excluded, so is the gallery.

## Contract change discipline

- For an OpenAPI-covered operation, backend behavior, `openapi.yaml`, generated TypeScript output, and
  representative fixtures/route-level contract tests ship in the same PR.
- Operations outside the current coverage remain manually synchronized with their consumers until they
  are added to the controlled contract. `@gooseforum/client` must stay in sync with Go structs.
- The mobile client consumes contracts under `apps/mobile/packages/core/lib/src/gen/*.dart`.
  For schemas in `dart-models.json`, regenerate and commit `openapi_models.dart` in the same PR as
  contract changes. For unlisted models, update the hand-maintained mirror in that PR. Shared
  contract fixtures back runtime deserialization; the existing import paths remain compatible.
- Dart generation remains `Partial`; route coverage is a current contract gate as described above.
- Docs status words updated in step (docs/README.md).

`Current`: the read-only admin contribution statistics operations ship through that same chain — the
four `/api/admin/stats/*` operations are defined in `paths/admin-stats.yaml`, with generated
TypeScript types, committed fixtures and route-level HTTP tests in the same change, so a new field,
filter or validation rule cannot land backend-only. They read published content rows and like
relations only: feed analytics events, exposure/seen records and experiment data are not an input,
and that telemetry's 30-day retention is unchanged. Product rules and the counting definitions live
in [forum](../product/forum.md#content-contribution-statistics).

PK plan synchronization is `Current` and follows [issue #714](https://github.com/YourTongji/YourTJ-Hub/issues/714):
`pk_plan_item` is keyed by numeric user ID and plan ID, with payload JSON, independent integer revision
and diagnostic `updated_at`. A scheduler-owned owner row serializes quota checks, lazy migration and
legacy writes. First access copies all legacy plans, including recovery copies, then marks migration
complete atomically; old snapshot reads/writes/deletes return 410 thereafter. Deleting every plan does
not clear this marker. Account erasure deletes all payloads and retains only a closed-owner marker so
already-authorized in-flight requests cannot recreate data.

A zero `baseRevision` creates only an absent ID. Positive revisions update or delete only the matching
plan; a stale write returns 409 with the current item, a missing positive-revision write returns 410,
and a missing delete succeeds idempotently. Quota failures return 409 with null data. IDs use random
128-bit values and are never intentionally reused. No per-plan tombstones, history, merge workers or
persistent connections are needed. Server writes do not merge client content. Each account has at most ten plans, each bounded by
the existing 1 MiB JSON validation limit; all operations share the dedicated `pk.plans` rate quota.

Clients persist each account's plans, last acknowledged base per plan and independent recovery drafts.
Three-way merge treats a course and its selected teaching classes as one unit to avoid selecting two
incompatible classes; custom events merge by stable event ID and field. Same-field divergence or
unbased ID collisions require explicit choices. Optional null wire fields do not create false edits.
Deleted dirty content is archived only after the recovery copy persists, and restoration uses a new
ID. Overflow locals remain in device recovery drafts outside the ten cloud slots. These private
local drafts persist until restored or the browser/App storage is cleared; they are never uploaded
as archives. UI preferences
(`activePlanId`, `majorSelected`, `weekView`) never enter a content revision. Shared merge fixtures,
HTTP contracts and PostgreSQL concurrency tests pin these rules.

Edits schedule a three-second debounce. Entry, focus after thirty seconds and network restoration
trigger reconciliation; only dirty data retries with bounded backoff. Flutter uses
[connectivity_plus 7.3.1](https://pub.dev/packages/connectivity_plus/versions/7.3.1) for foreground network
change events while retaining transport-error handling and resume reconciliation. Network type alone
does not establish reachability. Clean state never runs a fixed synchronization timer.

PK source records are isolated by audience. Undergraduate external numeric IDs retain their
value; graduate IDs use bit 52, and ingestion rejects external IDs outside `1..2^52-1` so both
namespaces remain exact in browser JSON numbers. `external_id` retains the source value.
Audience schema upgrades commit column, primary-key and index changes atomically; a failed
upgrade rolls back so retrying cannot skip legacy index cleanup. Catalog materialization reads
one audience through a consistent transaction, including its calendars, dictionaries, teachers
and fetch lease. The admin materialization request carries the selected audience and defaults
to undergraduate for existing clients.

## Course catalog keyword retrieval

`Current` PostgreSQL owns both the stable identities and their projections. The [Academy decision](../decisions/0142-academy-projections.md) explains the boundary.

| Record | Invariant |
| --- | --- |
| `academy_course` | Audience, normalized title (NFKC, whitespace removed, lowercase), exact tenths of a credit and discriminator. Missing credit requires disambiguation. |
| `academy_teacher` | Identity is issued by a known source. Source names are retained on the roster. |
| `academy_section`, `academy_section_version`, `academy_section_teacher` | A stable external class within an audience and calendar. The active batch defines codes, schedule and membership. |
| `academy_batch`, `academy_publication`, `pk_catalog_archive` | One published batch per scope. Publishing compares the expected base under a transaction lock. Rollback publishes a new revision. |
| `academy_evidence`, `academy_history_teacher`, `academy_course_binding` | Evidence and compatibility IDs remain distinct. Manual one-hop related links have no statistical effect. |
| `academy_review_target`, `academy_visible_review`, `academy_stats` | One attribution per review. Visibility combines course, class and moderation state. Counts, rating sums and sample sizes are rebuilt without author data. |

Web workers read the primary watermark before serving a course search. A repeatable-read snapshot and atomic swap publish the same revision for both roster and statistics. A bounded change log supports score-only updates. A missing revision, full catalog event or gap over 256 versions requires a full snapshot. Notifications accelerate refresh. A periodic check repairs missed signals. A stale client version or roster selection returns 409. A failed refresh returns an error. Public catalog entries exclude review text, raw staff codes and viewer state. Review bodies are read with current permissions.

The legacy card catalog validates exact filters and visibility in PostgreSQL. Its fallback search path is described in the [operations reference](../operations/deployment.md#course-catalog-search-operations). See the [offline migration procedure](../operations/academy.md) before serving an upgraded database.

## Managed search reconciliation

**Current**: `searchservice` owns versioned projections and the shared settings
definitions for all five Meili indexes. Source reads use owner-model APIs and
primary-key cursors. The admin maintenance worker replaces documents, removes
revalidated ghosts, then compares document digests and settings. Managed displayed
attributes exclude version metadata and search helper fields from public hits.

`task_queue` holds the actor, operation, progress and aggregate results. Partial
indexes support recent-job lookup and one active maintenance task per database.
The existing lease/retry worker resumes interrupted work by repeating reconciliation;
each batch checks ownership. Jobs bind to the configured server origin and require
`meilisearch.maintenance_enabled`, preventing main snapshot tasks from running on dev.
Status responses omit raw errors, document bodies and the instance fingerprint.
See the [maintenance decision](../decisions/0024-admin-search-index-maintenance.md).

## Profile section privacy

`Current`: `user_privacy_settings` keeps one row per member (`user_id` primary key) with a
`varchar(16)` audience for each profile section, defaulting to `everyone`; a missing row reads as
all defaults, so existing accounts need no backfill. Writes lock the row, merge a validated partial
update and upsert only the supplied columns in one transaction, so two first saves of different
sections both persist; the response is re-read from storage. `profileprivacyservice` evaluates the viewer once per
profile request (follow state in one query, blocks fail closed) before section queries, and the
timeline query filters `action IN (...)` so hidden actions cannot surface through rows or cursors.
Account closure deletes the row in the same transaction as private notes and blocks. Anonymous
profiles never read it, so a persona's page cannot echo its owner's audiences.
See [0088](../decisions/0088-profile-section-privacy.md).

## Private user-name overlays

`Current`: `user_private_notes` uses `(owner_id, target_user_id)` as its composite primary key.
Both identities are numeric forum IDs. Writes serialize on the two live user rows in ID order,
including the owner's 1000-note quota. Account closure deletes notes owned by or targeting the
account in the same transaction as marking the user closed. Private reads obtain current canonical
usernames from the users domain and exclude closed targets. Public user models/caches do not carry
viewer notes; Web and native renderers apply a private in-memory overlay without changing saved
content or identity values. A noted display name uses the current nickname, falling back to the
canonical username. Actor-shaped payloads that feed user-name surfaces — notification actors,
moderation reports/logs, conversation peers and the admin user/topic/category-moderator/review-queue
lists — expose the current nickname as an optional field (absent without one), so renderers resolve
`note(display name)` from batch-loaded users instead of a per-row lookup. The authenticated
`/api/user-notes` and `/api/user-note` operations are
covered by OpenAPI, generated TS, Dart mirrors and route/fixture tests.

## Native post mentions

**Current**: `PostPayload.mentions` maps visible raw Markdown occurrences to current numeric
user IDs. Each entry includes the username and an exclusive UTF-16 source range. The service
resolves a payload's names in one batch after body redaction; clients validate the exact source
slice and render ordinary internal links without persisting the expansion. Older responses
without mappings remain readable as plain text.

## Personalized Home page channel

`Current`: `GET /?sort=following` uses the existing `X-Goose-Page: true` page channel and
`HomeProps`; it adds no `/api` route or payload field. The server publishes a localized
`following` tab, so Flutter can display it through the existing server-defined sort rail.
Web guest navigation points to login; direct guest page-channel requests return HTTP 401
with `auth.required`, and ordinary HTML requests redirect to login with a return address.

The feed queries active follow relationships on every request and preserves the public
forum-topic and first-post visibility filters. It bypasses the shared public-feed cache.
Responses use `no-store`; personalized metadata uses `noindex, nofollow`. The opaque cursor
is a viewer-scoped `(created_at, id)` boundary in descending order, carried in
`pagination.nextUrl`; clients must follow that URL instead of constructing page offsets.
Malformed or other-viewer cursors, cursor IDs outside the positive signed 64-bit database range,
and page numbers greater than one without a cursor return HTTP 400. Failures of the initial topic
selection query return HTTP 500 rather than a successful empty feed. Author, first-post and
interaction enrichment retains the shared Home renderer's best-effort behavior; its storage failures
may produce incomplete fields in an HTTP 200 response. The cursor
is only a position: changing it cannot bypass the current follow and visibility filters.

Refreshing drops both `page` and `cursor`, re-queries current follows and replaces retained
Following rows. Existing rows may remain on screen after an unfollow until explicit refresh;
continuation pages filter the current relationships immediately. Newly followed content above
the current cursor appears on refresh. This is a live filtered feed, not a frozen snapshot.

## Profile content previews

`Current`: the existing `X-Goose-Page` profile channel adds optional `author`, `excerpt` and
`thumbnailUrl` presentation fields to liked-topic entries, and optional `author`/`thumbnailUrl`
to bookmark entries. These are hand-written page contracts in Go, TypeScript and Dart; no new
`/api` operation or schema migration is involved. Authors are fetched once per batch, content
visibility requires an active published topic and a matching, active, normal, undeleted first post,
resolved in one batch. Anonymous reply bookmarks omit author identity. Reply excerpts are
plain-text previews: in prose, Markdown escapes and HTML entities resolve to the final characters
and sticker tokens are dropped; tokens inside code spans, code blocks, link targets and math keep
their literal source, matching rendering. Topic list descriptions (`description`/`excerpt`) are
image-capable: prose sticker tokens stay in the stored excerpt so cards and hover previews render
resolvable names as images, while small-text surfaces (list rows, pinned strip, crawler/no-JS SSR
list) show them as `[name]` text. Unknown and disabled names are omitted in previews, while
personal `u_*` names render in Web/App client previews (the resolve API keys on the enabled state,
matching the in-topic rendering) and are omitted only in crawler SSR pages, where public
indexable HTML must not hotlink personal storage assets. Truncation never splits a token; the
text-only projections of the same value (liked-topic and bookmark lists, my-content and
deleted-content lists, draft lists, the admin topic list, moderator review-queue excerpts, the Agent
topic list, meta/OG descriptions, RSS, share cards, llms export, notification text) strip the
tokens. Report evidence snapshots strip them before storage, and stored snapshots are stripped
again when read back into the moderator operation log, report-list excerpts and quick-action
preview; the admin topic editor source (`TopicSource`) keeps the stored excerpt unchanged. Missing
fields on older servers remain valid. Bookmark ordering and cursor semantics are unchanged;
activity reply URLs include the post number when known.

`Current`: profile topics use the same batched current-viewer interaction hydration as the home
feed. Activity entries optionally expose `liked`, `bookmarked` and `likeCount`; comment activities
resolve reply state, while topic publication/like activities resolve topic state. Guests and
unavailable targets omit personal state. These additions use the existing hand-written page
contracts, with no API route or database schema change.

`Current`: follow activities in the same timeline store no preview; `contentPreview` is resolved at
read time from the followed user's `nickname`, falling back to `username`. `UserConnectionPayload.isMutualFollowing`
is part of the same hand-written page contract and is a viewer-perspective flag: the server decides
mutuality, so a one-way follow reports `false`.

`Current`: notification `actor.avatarUrl` is populated from current public user presentation in
one batch. The existing `content` field uses a visible reply's readable preview for likes with no
stored content. Deleted/blocked replies, retained deletion tombstones, and hidden or mismatched
parent topics (including hidden first posts) are not hydrated;
stored event snapshots and read-state semantics are unchanged. OpenAPI examples and the shared
notification fixture cover the enriched response without introducing fields.

### 私信转发快照

`Current`: `/api/forum/chat/forward` 在一次收件人事务内核验源会话成员、全部消息归属与互动权限，
复用普通消息写入、未读计数和提交后的实时失效提示。`individual` 复制正文，`merged` 将版本 1
的有界快照写入现有 `messages.content`，`msgType=4`；不新增数据库列。普通 send 的类型仍为 1/2/3。
读取返回可读 `content` 及可选 `forwarded`，旧客户端可显示文字，新 Web/Flutter 客户端可显示卡片。
快照条目的可选 `avatarUrl` 保存转发时的公开头像 URL；旧快照省略该字段，客户端显示圆形占位。
OpenAPI、TypeScript 和 Dart 镜像同步维护，路由覆盖包含此操作。

`Current`: 操作标识绑定操作者、规范排序的源消息 ID、收件人和方式。每位收件人独立提交/重试，
避免跨收件人的部分成功被伪装成整批失败。个别消息插入失败会回滚该收件人的整批记录、会话与计数。
请求体最多 8 KiB；快照保留嵌套卡片，条目以可选 `forwarded` 保存子快照，`msgType=4` 必须有子快照。
整个树最多 4 层、50 个条目（含卡片）、编码后 64 KiB，解析与写入均校验；文字回退与审核递归包含子记录。
逐条转发直接复制原卡片，不额外增加层数；64 KiB 限制适用于单个合并快照，不限制逐条转发批次的正文总量。副本的隐私、生命周期和客户端队列边界见
[决策 0044](../decisions/0044-nested-private-message-history.md)。

## 站内信领域模型（inboxmail）

`Partial`：已具备数据模型、迁移、消息发布与修订服务、管理员内容预览接口和 Web/App 正文组件。
单次任务支持异步分批投递。管理端编辑和用户收件界面尚未接入。

`app/service/inboxmailservice` 的 `PublishMessage` 在同一事务中创建消息、写入草稿并冻结首版。
`PublishRevision` 要求消息已有发布版本，每次修订写入新版本。调用方负责鉴权。
`ReadVersion` 只按指定版本 ID 读取已发布内容。调用方须先验证投递归属。站内信编辑人员可通过
`POST /api/admin/inbox-mail/message-preview` 预览最多 2 MiB 的请求，不写草稿、不投递、不发奖。
预览和历史读取均保留 Markdown 源文，并通过帖子的 Goldmark 渲染链生成 `renderedHTML`。
Web 和 App 共用 [预览样例](../../packages/api-contract/fixtures/inbox-message-preview.json)，按顺序在正文后
渲染最多 64 个卡片。未知块或不兼容的版本降级为本地化提示，不转发未知载荷。内容 schema 1 接受以下结构化块。

| 类型 | payload 字段 | 约束 |
|---|---|---|
| `badge_card` | `badgeCode` | 徽章代码 |
| `reward_bundle` | `attachmentKeys` | 1 至 64 个不重复的附件键，引用本身不授予奖励 |
| `action_card` | `label`、`url` | 纯文本标签和以单个斜杠开头的站内路径 |

徽章代码和附件键限 1 至 64 个 ASCII 字母、数字、下划线、点、冒号或连字符。
未知块、额外字段和重复字段均拒绝发布。重复字段在不同解析器中可能产生不同结果，
参见 [RFC 8259 第 4 节](https://www.rfc-editor.org/rfc/rfc8259#section-4)。

### 受众规则与预览

`Current`：可写账号的站内信编辑人员通过 `POST /api/admin/inbox-mail/audience-preview` 提交最多 32 KiB
的受众规则。服务端在同一只读事务计算 `evaluationAt`、人数和排除数。仅 Admin 可见至多 10 个升序样本 ID。
排除数只统计匹配条件的候选人，先去除软删除账号，再默认去除机器人。仅过滤模式允许显式
`includeBots: true`。`kind: all` 表示全体未删除真人，不隐含激活或未冻结条件。

```json
{"kind":"filter","payload":{"where":{"all":[
  {"field":"auth.has_password","op":"eq","value":false},
  {"field":"last_active","op":"within_days","value":30}
]}}}
```

字段、逻辑数据源、隐私级别和运算符见 [AudienceFields](../../apps/gooseforum/app/service/inboxmailservice/audience.go)。
`auth.has_password` 仅判断真人账号是否设置了非空本地凭据，不校验凭据有效性，不投影凭据。
角色采用角色 ID，徽章按授予、撤销时间判断；无统计或积分行时计数为零，未知活跃时间不命中时间条件。
`all` / `any` 组合最多三层、24 个叶子、合计 100 个 `in` 值。时间支持 RFC 3339 或相对评估时间的
1 至 3650 天闭区间。禁止任意字段、脚本和客户端选列。

`CompileAudience` 同时提供 `Preview`、`Count`、`Batch`，共用注册时间上界和相对时间基准。
批量查询按主键推进，每次最多 1000 人，统计和积分按需连接，徽章走用户和代码的复合索引。
评估时间不冻结账号状态，后续批次会读到新的状态；预览不是收件承诺。

### Campaign 发布与控制

`Current`：`POST /api/admin/inbox-mail/campaigns/{create,update,publish,pause,resume,cancel,retract}`
需要具备相应权限的可写账号，Cookie 会话还需 CSRF 校验。创建与完整替换最多 2 MiB，状态命令最多 4 KiB。
创建请求的 `requestId` 在同一操作者范围内幂等，相同键换配置返回 409。仅 `draft` 可编辑。替换需要
`id` 和 `revision`，状态命令还需显式回传当前配置的 `confirmHash` 与 prepare 签发的 `token`，版本或摘要不符时刷新后再操作。

发布事务将正文版本、受众、展示策略、定时与截止时间、优先级、分类、去重策略、限额及有序附件
绑定到同一配置。摘要按规范化 JSON 取 SHA-256。普通投递按 Campaign、版本号和收件人去重。
发布只估算人数，写入一个挂起的 Run 和一个 `inboxmail.dispatch.once` 出站任务，不在请求中展开投递。
旧活动缺少配置摘要时，根据已存版本、附件和活动配置计算，下一次有审计的变更会同时保存该摘要。仍须核对非空摘要、修订号和确认凭证。草稿的定时或投递有效期在确认后已过，发布返回 409。
重复发布返回已有状态。草稿重复提交、并发发布、队列插入失败回滚在 PostgreSQL 上有回归测试。

- `immediate` 不传定时值，`scheduled` 必须传将来的 `scheduledAt`。`startsAt` 是额外的最早时间。
  时间按 RFC 3339 输入。队列截止时间与领取查询使用同一时区。
- `scheduled` 在到期前不领取，`running` 表示活动中，终态为 `completed`、`cancelled` 或 `failed`。
  `endsAt` 限制新增投递，`expiresAt` 限制收件人可见性，`maxRecipients=0` 表示不限人数。
- `pause` 在批次边界使租约失效并挂起 Run，`resume` 复用原任务、原进度并保留未来的定时。
  `cancel` 停止后续工作，已收信件仍然可见。`retract` 以 Campaign 的 `retracted_at` 一次性屏蔽历史信件，
  不重写投递或领取记录，不追回已发奖励。

### 单次任务的批量投递

`Current`：服务启动迁移完成后通过 `backgroundservice.RunManagedWorker` 处理
`inboxmail.dispatch.`。同一 Run 默认每批按升序主键读取 500 个候选人，最多连续处理四批后让出队列，
单次数据库写入最多 100 行。事务之外不占用连接。插入以 `dedupe_key` 为冲突目标，不覆盖旧信件的已读、
弹窗或领取状态。人数上限包括重放命中的既有投递。已过 `endsAt` 或已过期的活动停止新增投递。
站内信队列按等待起点从早到晚选取到期任务，同一时刻按任务 ID 升序。调度与退避从到期时刻计，
主动让出的任务从最近一次提交计，与积压监测共用排序。后续任务无需等待大活动全部发完，单个活动也无需额外等待。

锁顺序为 Campaign、Run、队列，使用队列领取令牌作为写入凭证。首个提交的批次固定评估时间；
`processed_count` 为已扫描候选人数，`delivered_count` 为本次新建，`skipped_count` 为已存在。
投递、游标、计数和终态在同一事务提交。暂停、取消和撤回在批次之间使旧令牌失效，恢复从最近一次已提交的
游标继续。领取后进程中断由现有心跳和超时回收机制处理。

数据库错误回滚整批并按 5、10、20 秒间隔重试，第四次失败后停止自动重试。无效任务或配置直接终止。
仅单次批量投递的数据库重试耗尽后，发布者可在失败后 30 天内、投递窗口关闭前通过原有的确认与恢复操作继续。
准备和执行都检查同一 Run、任务与游标。任务已清理、已提交进度缺少游标、配置无效或活动已撤回都返回 409。
恢复沿用原任务、评估时刻和人数上限，保留已提交计数，重置上次失败批次的计数、重试次数和错误分类。
`failed_count` 只计终止批次中已选出的失败人数，无法确定人数时保留零，`last_error` 只记录分类。
若连失败状态都不能写入，保留当前租约供超时回收，避免队列和活动被分别判定为不同终态。
可在独立 PostgreSQL 测试库设置 `YOURTJ_TEST_PG_URL` 和 `YOURTJ_INBOX_STRESS=1`，
执行 `go test ./app/service/inboxmailservice -run TestPostgreSQLDispatchPoolHeadroom -count=1 -v` 验证
十万收件人和双连接池下的并发读取。

### 事件触发投递

`Current`：配置 `scheduleType: event` 时必须填写注册的 `trigger`，不传 `scheduledAt`。
发布创建一个持续运行的 Run，不生成全站展开任务。触发器按事件名和运行状态索引匹配；
每次只为事件所属的一个用户求值，并复用受众逻辑检查当前账号状态。管理员不能从 HTTP 发出事件。
活动的 `estimatedRecipients` 是发布当时的受众人数，不能用来预测未来注册的人数。

```json
{"scheduleType":"event","trigger":{"event":"user.signup","schemaVersion":1},"audience":{"kind":"all"}}
```

注册流程已有的 `UserSignUpEvent` 只转交用户 ID，使用账号创建时间判断活动发布与开始时间，
避免重放旧事件补发新活动。v1 内部载荷为 `{"userId":42}`。每个活动按
`event_occurrence_user` 去重，注册事实键为 `first`。可选 `filter` 为精确匹配的数值字段。
投递与 Run 计数同事务写入。暂停期间不投递，恢复不主动扫描历史事件；截止时间、撤回和人数上限
在逐次处理时生效。当前注册事件本身沿用既有事件总线的可靠性语义。

`Planned`：`user.level_up` 只预留 v1 协议和测试，示例为
`{"userId":42,"fromLevel":1,"toLevel":2}`。目标等级对应事实键 `level-2`，再次到达同一级别
不会重复发信。没有新增业务事件生产者、XP 变更或升级计算。

### 持久化不变量

主模型固定为 `Message → Message Version → Campaign → Campaign Run → Delivery → Claim`，包含七张业务表和一张短期频控表。
`inbox_message`、`inbox_message_version`、`inbox_campaign`、`inbox_campaign_attachment`、
`inbox_campaign_run`、`inbox_delivery`、`inbox_claim`、`inbox_popup_impression`（`app/models/forum/inboxmail`，注册于
`app/migration` 的 `SchemaModels`，PostgreSQL 建表）。

硬性不变量：

- **已发布 Message Version 不可变**：`status = published` 之后内容、block JSON、内容哈希、
  schema 版本与版本号不得原地修改或删除；修订必须新建 `version_no + 1` 的行。模型 hook 与
  仓储函数（`UpdateDraftContentTx` / `PublishVersionTx`）共同拦截，历史 Delivery 固定引用
  发布时的 `message_version_id`。
- **投递幂等**：`inbox_delivery.dedupe_key` 为 NOT NULL + 全局唯一 + 非空 CHECK
  （`chk_inbox_delivery_dedupe_key`）。Campaign 投递使用
  `campaign:<campaign_id>:<version_no>:user:<uid>`，事件触发使用
  `trigger:<campaign_id>:<event>:<event_id>:user:<uid>`（`CampaignDedupeKey` /
  `TriggerDedupeKey`）；trigger 投递同样写入真实 `campaign_id`，供按 Campaign
  排查收件人与领取率统计。Worker 重试与事件重放不会重复发信；漏传 key 的零值 `''`
  在第一次写入就被 CHECK 拒绝，而不是到第二次才表现为「重复」并被幂等语义吞掉。
- **领取双重幂等**：`inbox_claim` 同时受 `UNIQUE (delivery_id, attachment_id)` 与
  `UNIQUE source_key`（`inbox:<delivery_id>:attachment:<attachment_id>`，`ClaimSourceKey`）保护，
  `source_key` 同样 NOT NULL + 非空 CHECK（`chk_inbox_claim_source_key`）。key 含
  `attachment_id`，因此同一投递的两个附件即使解析出同一个 handler key（附件唯一性只在
  `(campaign_id, attachment_key)` 粒度上成立）也能各自领取一行。用户已拥有该奖励时记为
  `already_owned` 成功终态。
- **业务键非空**：`inbox_message.code`（`uniq_inbox_message_code`）与
  `inbox_campaign_attachment.attachment_key`（`uniq_inbox_campaign_attachment_key`）是
  Trigger Registry 与管理端引用的稳定身份，同样带命名 CHECK
  （`chk_inbox_message_code` / `chk_inbox_campaign_attachment_key`），空串不是合法身份。
- **状态分离**：已读（`is_read` / `read_at`）、归档（`is_archived` / `archived_at`）、弹窗
  （`popup_state` / `popup_snooze_until`）与领取（`claim_state`）各自独立，弹窗关闭、收纳或
  Snooze 不删除信件，三类指标各有独立分母。`claim_state` 是按 Delivery 物化的展示投影
  （`none` / `unclaimed` / `partial` / `claimed` / `expired`），逐 claim 的真源是
  `inbox_claim.status`（`pending` / `granted` / `already_owned` / `failed` / `expired`）；
  领取流程跳过成功和已过期项。仅 `pending` 与 `failed` 可在有效期内重试。

核心列表查询的索引：`(user_id, id)` 游标分页、`(user_id, is_read, id)` 未读、
`(user_id, is_archived, id)` 归档、`(user_id, claim_state, id)` 待领取、
`(user_id, popup_state, id)` 弹窗候选、`(campaign_id, status)` Campaign 维度统计。

用户注销与 `DeleteUserDataTx`（删除投递与领取）或 `AnonymizeUserDataTx`（保留事实、剥离身份、轮换唯一键）在同一事务执行。两个模式都会删除会话频控记录。
该域不扩展 `event_notification` 或私信表，存量通知/私信的行与表结构不因升级改变。

### 用户信箱与未读聚合

`Current`：登录用户通过 `POST /api/inbox-mail/{list,detail,read,read-all,archive,unarchive}`
操作自己的投递。所有请求拒绝未知字段，读取和写入都在 SQL 中限定会话用户、已投递且未撤回或过期的信件。
越权与不存在的 ID 返回同一个 404。`list` 默认 20 条，上限 50 条，按投递 ID 倒序；
`nextCursor` 非零时传给下一页的 `cursor` 作为开区间上界。`all/unread/claimable` 不含已归档信件，
`archived` 只返回已归档信件。详情按固定版本渲染，预取不改变状态，正文实际可见后客户端调用 `read`。

`read-all` 仅标记未归档的可见信件。重复操作不改首次时间戳，归档独立于已读和领取。
`unread-status` 和初始页面增加可选的 `inboxMail`（存在未读）、`unreadCount`、`claimable`（有可领取附件）。
三者均不含归档信件，使用同一时刻的最新数据库事实，跳过通知与私信的 TTL 缓存；
查询失败时一起省略。`claimable` 按附件截止时间及领取终态过滤，客户端无需推测是否能领取。
列表和详情均返回 `claimState`、`claimable`，有限期时另含 `expiresAt`。

### 奖励附件与展示快照

`Current`：`RewardHandler` 负责校验配置、冻结展示、估计发放上限、事务内授予与查询结果。
只注册 `badge`；`points` 与 `inventory` 是预留名称。未知种类返回 400 与
`params.reason=unsupportedReward`，不合法的奖励返回 `invalidReward`。
发布事务重新读取手动授予名单对应的实时定义（含系统默认及数据库覆盖），拒绝无效、停用或自动授予的徽章，
将真实名称、描述及图标写入附件快照。草稿配置哈希用于发布确认，展示快照不再随徽章定义变化。

信件详情的 `attachments` 只包含冻结后的用户展示字段、数量、有效截止时间和领取状态，
不返回 handler 配置、内部错误或领取凭据。徽章数量固定为 1。
授予在同一数据库事务内复用 `user_badges` 唯一约束及手动授予语义。
`metadata.sourceKey` 标记来源，来自其他渠道的有效持有记录按 `already_owned` 成功处理，
同一来源的重试不会重复授予或恢复管理员后来撤销的徽章。

### 一键领取与截止时间

`Current`：`POST /api/inbox-mail/claim-all` 只接受 `deliveryId`。需要可写登录账号并消耗互动限流配额。
不存在、非本人、试发、非成功投递、已撤回或已过期且从未领取时统一返回无详情的 403。
投递或活动已过期时，只有本人可以凭投递 ID 重读已有的领取回执。已成功的项目保持原状态，其余项目按截止时间展示，不新增授予，不恢复信件可见性。
新投递从活动复制可空的 `inbox_delivery.expires_at`；旧记录保持 NULL 并继续受活动约束。
活动、投递、附件三者中最早的非空时间是排他截止点。归档、阅读与领取互不写入。

按附件独立提交。每次先以共享锁防止活动在发奖时被撤回，再锁定当前用户的投递，重新检查归属与时间。
事务内按投递、附件持久化领取事实，处理器以同一来源键授予。若处理器失败或执行中越过截止点，
回滚保存点内的授予，记录 `failed` 或 `expired`。已提交的其他附件不受影响。
后续附件事务失败时，重新锁定并确认归属、撤回状态，按已提交事实重读回执。若无任何提交或无法复核，返回错误。
回执不包含失败事务内的临时结果。客户端可对仍可领取的项目重试。
`granted` 和 `already_owned` 都是成功，重放时与 `expired` 一起跳过。内部扫描可见过期记录，
并不赋予用户过期后重新领取的权限。

返回 `claimState`、`claimable` 和权威的逐项结果。没有附件为 `none`，全成功为 `claimed`，
有成功也有其他状态为 `partial`，全过期为 `expired`，其余为 `unclaimed`。
成功与过期混合时 `partial` 也可能没有可重试项。客户端只在 `claimable` 为真时提供重试；
HTTP 200 不能单独用作所有附件均已领取的判断。

### 管理端发信向导

`Current`：`/admin/inbox-mail` 是管理后台的发信入口。内容、受众、时间、展示、附件、
预览与发布确认七步共用一份草稿。正文预览沿用站点的 Markdown 排版和主题，包含标题层级、列表标记、表格及链接。
全新草稿的默认受众为当前管理员，服务器拒绝任意发送者字段。
浏览器会话只记住最近步骤编号，正文和受众仅在明确保存、试发或进入发布确认时写到服务端草稿。
已发布的内容、受众和奖励为只读。确认页再次读取服务端版本、修订号、配置哈希和最新受众预估。
预估不锁定未来受众；没有配置人数上限时明确标出未设上限，避免将估算当成发奖上界。

`POST /api/admin/inbox-mail/campaigns/{list,detail,options,test-send}` 与写入接口共用登录、
可写账号和站内信编辑权限检查。列表使用 ID 倒序游标，默认 20 条、最多 50 条。
`options` 只提供已审核的受众字段、可手动授予的徽章及固定官方身份。
展示策略接受 `dailyLimit`（最多 2）、`maxImpressions`（最多 3）及 `snoozeDays`（1 或 7）；
缺省沿用全局策略。建议提醒间隔不限制收件人选择。

试发创建独立的 `test` 活动与私有投递。按编辑人、草稿、修订号、UTC 日期去重，24 小时后不可见。
试发不计正式活动、不派发任务、不自动弹窗，附件只保留展示快照且返回 `dry_run`，
不能通过领取接口发奖。前端回归使用 `resource/test/admin-inbox.browser.mjs`，只连接本地 Vite
和模拟的 API。真实 HTTP 中间件和 SQL 事务由 Go 的 TestInboxCampaignAdminContract、
TestInboxComposer 和 TestPostgreSQLInboxComposer 覆盖。

### Inbox Mail：投递进度与排障（#784，Current）

- 后台通过 `POST /api/admin/inbox-mail/campaigns/report` 刷新进度。仅 Admin 可读取完整报告（含互动指标、内部游标和故障原因）。SiteManager 仅获取最近 20 次执行的进度，不查询互动统计，拒绝非零游标，避免从小样本反推单人行为。Admin 每页最多 20 个 Run，按 ID 倒序，游标只影响运行记录。scanned、created、deduped、failed 与扫描游标取自已提交的批次检查点。运行中几个计数可能继续变化。失败只返回稳定原因码，不返回原始异常或租约。
- 统计粒度是一封已投递的正式信，跨 Run 查询 Delivery，排除试发、拦截、取消、失败。重试不累加 Run 计数，多个成功的附件先按投递聚合。已读、首次弹窗曝光、有效操作卡片点击、有任一领取、全部领取和过期未领，以对应 Campaign 已投递信件数为分母。关闭和稍后提醒的分母是有过曝光的信件数。每个指标每封至多计一次。同一封可以既关闭过又稍后提醒过。
- 领取成功包括已拥有。过期未领表示没有成功项，且整封或全部附件已到期，无需用户触发领取。没有附件、弹窗或操作卡片时省略对应指标。低于 5 封只显示总量与基数，省略比例。不提供细分、批量名单或导出。
- `campaigns/recipient` 仅允许有权排障的管理员通过完整用户 ID 或用户名查询一人。受众说明复用当前时刻的编译器，只反映当前条件。历史结果看 Delivery；事件、时段和投递上限也会影响收件。仅管理端可查声明式来源键和脱敏失败原因，普通信箱不含这些字段。
- `POST /api/inbox-mail/cta` 验证本人可见且含有效 action_card 的正式信件，只接受 deliveryId。只保留首次点击时间，不接受链接和任意事件载荷。首次曝光、关闭、延后和点击使用 Delivery 的可空字段，旧数据不推断历史行为。新索引按 Campaign、用户、投递 ID 服务精确定位。弹窗提交与跨端消费见 #786、#780、#782。

### 站内信权限和操作审计（#785）

`Current`：管理端从登录账号读取数据库角色。先做路由权限检查再解析 JSON，在锁定活动后重新核对角色、受众和奖励。未登录返回 401，角色不足返回 403。

| 能力 | P0 站点权限 | 范围 |
| --- | --- | --- |
| InboxMailEditor | PageManager | 编写、预览与试发自己的草稿。可以拟定奖励，但不能发布。 |
| InboxMailPublisher | SiteManager | 包含编辑能力，可接手普通草稿，查看最近 20 次运行各自的序号、状态和扫描、创建、去重、失败计数，发布、暂停、继续或终止无奖励活动。 |
| InboxMailRewardPublisher | Admin | 包含发布能力，可管理奖励活动、撤回、排查单个收件人并使用受限字段。 |

只有 Admin 可取得受众样本和使用凭据状态、积分、声望条件。其他角色的样本返回空数组。新增字段必须在 `audiencePrivacy` 明确审核键、来源及隐私级别，否则既不能列出也不能编译。官方身份固定为 `official`。自定义头像和发件人、手动重跑和放宽弹窗上限均未开放。

对发布、暂停、恢复、终止和撤回，先向 `POST /api/admin/inbox-mail/campaigns/prepare` 提交 action、id、revision、confirmHash，核对服务端估计人数、硬上限、附件数量和预计发放量。确认后在对应动作请求中带上 token。确认准备请求使用站点互动限流规则，超过限额返回 429 与 Retry-After。每个活动只有一个有效确认，五分钟后到期。服务端仅保存绑定操作者、操作和配置的摘要及到期时间。重新核对、修改配置或成功执行会使旧确认失效。过时操作返回 409，需要刷新确认。已发布的相同请求可重取结果，不再创建任务。估算不冻结以后符合条件的人数。

创建、修改和状态变更在同一事务写入 `opt_record`（系统目标，操作编号 15），记录操作者、时间、活动、版本、动作、修订、前后配置哈希与状态、撤回标记、受众估算和附件估算。草稿未发布时人数尚未计算。日志不包含正文、筛选条件、抽样名单和确认令牌。审计落库失败时连同版本、任务和配置一起回滚。撤回只取消可见性和后续领取，不改写已发奖励。

`Planned`：独立授权上线时，在权限枚举末尾追加三项并按上表回填授权，核对有效角色和审计记录后切换 `ResolveOperator` 与后台路由映射。保留原有权限编号，撤掉过渡映射前先验证降权、失效与撤回场景。

### 站内信跨端契约和弹窗频控（#786）

`Current`  用户端投递 ID、附件 ID 和信箱游标取数据库有符号 64 位正整数，游标还允许 0。响应在 2⁵³−1 以内保持 JSON 数字，超过时使用十进制字符串。请求可使用规范的十进制字符串，大于安全整数上限的裸数字、前导零、小数、科学计数法和溢出均按解析错误处理。Web 原样回传 ID，Flutter 原生端通过 `inboxMailIdForJson` 编码。管理端仍按原有数值 ID 契约操作，录入超出安全整数范围时应拒绝提交。

服务端空集合始终用 `[]`。旧数据返回缺省或 null 集合时，客户端按空集合读取。未知 block 不渲染原始 payload，未知领取状态展示为 unknown，是否可重试单独看 `claimable`。无候选返回 `{"available":false}`。客户端分支以 HTTP 状态、`messageCode` 和业务状态为准。典型错误包括 400 的 `common.request.parseFailed` 或 `common.request.invalidParams`、404 的 `page.notFound`、403 的 `permission.denied`。用户端不能提交 userId、计数或展示时间。

1. Web/App 为每个界面会话生成 16 到 96 位随机标识（字母、数字、下划线或连字符），登出时轮换，最长 30 天。禁止使用设备号或登录令牌。调用 `POST /api/inbox-mail/popup-candidate` 只查询。候选限未读、未归档、未撤回、未过期且达到展示延时的正式投递，按优先级、投递时间、投递 ID 降序取一封。
2. 客户端在编辑、登录、键盘打开或有其他模态时抑制展示。准备好展示时向 `POST /api/inbox-mail/popup-action` 提交 session、deliveryId 和 `impression`。服务端锁定收件人后复核排序、有效期和限额，接受一次才返回 `changed=true` 和 `state=shown`。请求重放或过期候选不能再次自动打开。展示与走完正文的 read 互相独立。
3. 每会话最多一次，任意滚动 24 小时最多两次，单封最多三次。活动可进一步下调。满 24 小时时旧记录退出窗口。频控表只存用户、投递、会话摘要和接受时间，按用户和摘要唯一，生命周期清理时删除。单封累计数和首次互动时间另存在投递上，不随频控清理重置。
4. `collapse` 收纳后可在当前会话手动展开，`dismiss` 结束本次呈现，`snooze_1d` / `snooze_7d` 表示自服务端接受起 24 / 168 小时后重新参与排序，`never_show` 永久屏蔽本封。只接受最近一次成功展示的会话操作。重试不延长休眠，旧操作不能解除屏蔽。以上操作均不修改已读、归档和奖励状态。

`Partial`  浏览器和 App 的交互与安全展示时机分别由 #780、#782 落地。OpenAPI、路由快照与 `packages/api-contract/fixtures/inbox-*.json` 经契约检查校验。Go 路由测试、Web 的 `inbox-contract.test.ts` 和 Flutter 的 `inbox_mail_test.dart` 共用大整数、空集合、弹窗与错误样例。

### 站内信运行监测和保留（#787）

`Current`  服务沿用结构化日志和现有 `cron.enabled`。调度器开启时每个进程每分钟采样一次，每五分钟清理一次。采样和清理分别设 3 秒、4 秒超时，不占用 HTTP 请求执行流程。监控故障记录 `inbox.queue.unavailable`。四类清理各用独立事务和最多 1 秒预算，失败的类别单独回滚并记录 `inbox.cleanup.failed`，下一轮重试。记录失败阶段、错误分类和成功提交计数。关闭 cron 会停掉这两项工作，值班时应检查最近一次成功日志。

| 日志事件 | 口径 | 排查方法 |
|---|---|---|
| `inbox.queue` | pending、retrying、running、failed 来自同一个数据库队列。worker_lag_seconds 从最早应运行时刻计，未来调度与退避不算积压，让出队列后从上次检查点重新计时 | 按 oldest_task / oldest_campaign / oldest_run 定位最早到期项，按 failed_task / failed_campaign / failed_run 定位最近失败项。多副本看同一库的单次快照，不累加副本 |
| `inbox.dispatch.batch` | 每批记录 campaign_id、run_id、batch_us 和结果。committed 只统计本批创建与去重，rolled_back 的 failed 是本次尝试人数，无法确定时为零 | 查同批次后续提交与后台 Run 终态。不要把重试失败次数当作最终失败人数 |
| `inbox.activity` | 每进程窗口内，按附件事务提交计数 granted、already_owned、failed、expired，重复返回的成功不再计数。popup 为候选，read 包括详情、已读和全部已读。记录调用数、HTTP 4xx/5xx、总微秒和最大微秒 | 总微秒除以调用数得到平均延迟。只统计进入路由的请求。进程重启会丢弃尚未输出的窗口，账务与分析以数据库为准 |
| `inbox.cleanup` | 输出耗时、清理任务数、会话频控行数、移除的运行游标数和匿名投递数 | 每类每轮最多选择 500 行。持续触顶时核对保留期外积压和下轮日志 |

日志采用固定字段，不收集正文、筛选条件、用户 ID、会话值、扫描游标、令牌或原始异常。普通发布者查看进度，单人排障限 Admin。无需新增对外监控 API。

| 对象 | 保留与回收 |
|---|---|
| `inboxmail.dispatch.once` 队列 | 以 processed_at 为准，成功超过 7 天、失败超过 30 天可清理。只要仍有关联的非终态运行就保留，特别是暂停后用于恢复的成功任务。其他任务类型不受影响 |
| 运行和活动 | 已完成、失败或取消的 Run 结束超过 30 天清空可能含收件人 ID 的游标。聚合计数、配置、消息版本和审计记录保留作追溯依据 |
| 弹窗 | 会话频控摘要超过 30 天删除。单封累计次数和首次互动仍保留，不另存点击流 |
| 投递和领取 | 无截止时间的信件按长期信箱保留。仅对活动已终止、单封过期超过 180 天、投影状态已知且无待处理、可重试或未知的领取记录时移除身份和触发事件标识，保留统计与审计事实。已过保留期且已无可领取项目的信件即使未打开或只部分领取也可匿名化。有效、无期限、活跃或暂停中的记录不清理 |
| 账号注销 | delete 移除该账号的投递、领取和弹窗摘要。anonymize 清空收件人、触发事件标识和错误信息，轮换唯一键并删除弹窗摘要。投递写入前对收件账号加共享锁，注销拿到账号写锁后执行清理，避免重新写入已注销账号。此处不撤回已授予的徽章，不修改其他域的内容治理规则 |

过期匿名化、注销匿名化与删除都在同一事务中，先锁定或修改投递，再按领取记录中的收件人及来源键匹配徽章。
只移除对应徽章元数据中的 `sourceKey`，保留已授予或撤销的状态、其他元数据以及其他来源的奖励。
完成后再轮换或删除领取键。任一步失败即回滚这一批，避免残留可反向关联账号的来源键。

定期清理的天数均为当前实现选用的默认值。新任务类型、奖励状态或活动状态必须显式评估终态语义后再纳入清理。

### 站内信跨端与故障回归（#788）

`Current`  [验证范围、运行条件与压测结果](../operations/inbox-regression.md)覆盖两端状态同步、权限、并发领奖、进程退出恢复与投递期间的前台查询。

## Persistent anonymous personas

`Current`: `anonymous_personas` owns public UID/name, server-persisted `show_content` (default true),
and private avatar seed/lock/status. The owner-only `POST /api/forum/anonymous/privacy` accepts
a required boolean `showContent`, infers the persona through the authenticated binding and keeps
privacy management available under publishing restrictions. `/a/` exposes the display flag but
omits streams, counts and pagination when false; its public query never joins private bindings.
`anonymous_bindings` maps a numeric owner primary key to a unique persona UID.
`anonymous_name_quotas` uses owner/day as its composite key; batches have a unique owner/day/request
key and persist the exact ten-word sample. Owner-row write locks serialize quota and confirmation
on PostgreSQL. The account, persona and content writer checks share that lock for
anonymous writes. `anonymous_reveal_audits` stores restricted reveal and governance facts. Bindings
and audits survive closure; cleanup removes expired candidate batches and old daily quotas while
retaining the current quota and the seven-day cutoff window.

`Current`: topics/posts keep their internal numeric owner plus an optional `persona_uid`. Public
DTOs project the persona with numeric ID zero and a `/a/` URL. Public main-profile, Following and
participation queries exclude anonymous ownership. Persona participant queries batch and bound their
results. Notification `private_actor_id` supports private eligibility; payload actor ID zero and
`actorPersonaUid` support safe hydration and pushes. Public exports redact anonymous authors and
editors and cannot reconstruct private ownership. Missing personas never resolve through users.

Admin contribution statistics follow the same attribution boundary: per-user figures resolve public
human ownership only — persona-owned and legacy anonymous rows are excluded from contributor counts,
ranking and detail, while still counting toward aggregate category and site content volumes. The
report exposes no owner binding and adds no reveal path beyond the audited one above.

The private anonymous settings/governance and restricted admin list/governance operations live in
the controlled OpenAPI contract. The admin list paginates at most 50 private mappings and commits
one restricted `admin.list` audit per returned mapping (or one access audit for an empty page).
Current-role user management and explicit reveal grants are checked inside the transaction.
List and governance responses are no-store and excluded from ordinary access/panic logging context;
Web generated types and Dart mirrors change together. `/a/` is a three-mode page and its SVG avatar
is a static response, recorded as route-coverage exclusions. Product semantics live in
[anonymous identity](../product/anonymous-identity.md); permissions, retention and consistent backup
recovery live in [operations](../operations/anonymous-identity.md).
## Feed ranking projection and observation boundary

`Current`: publication time is stamped only at actual first public approval; legacy timestamps are
explicit estimates. Ranking columns and internal anonymous-contributor projections are rebuildable,
with one serving worker, bounded owner queries and transactionally coalesced dirtiness. Account-close
fences raw ingestion before cleanup. The default parameter and period records contain no credentials.

The page protocol negotiates exact feed capability v2 and carries optional actualSort/degradeReason,
feedTrace/position/reason, snapshotId and grouped seenProofs. Seen proofs bind owner, public topic positions,
process epoch and displayed-content cutoff, independently of analytics. The shared events transport
commits functional seen claims before ACK; legacy metric-only requests still return boolean acceptance.
Refresh confirms pending claims before creating a new snapshot; reconciliation hydrates only loaded IDs
and never applies seen suppression to them. `feed_seen_state` stores one owner/topic aggregate, expires
30 days after qualified exposure, participates in account-close fencing/cleanup and is excluded from
regular backups. It neither extends the global detail-visit unread state nor creates public rank credits.
Personal cursors bind account, hash, offset and process epoch. New observation
and admin aggregate routes are covered in OpenAPI, route snapshots, TS and Dart mirrors. Native actions
carry optional signed source headers; absent context remains unclassified or separately inferred.
[Feed product](../product/feed-ranking.md) and [operations](../operations/feed-ranking.md) own the
behavior and lifecycle; schema definitions remain in models/migrations.

## Moderation appeal audit

`Current`: one `moderation_appeals` row binds an explanation and terminal review to one immutable
post revision. The database unique revision key prevents duplicate submissions. Owner history and
moderator queue/action routes are covered by OpenAPI, generated Web types and Dart mirrors; responses
omit internal author identity and are private. Publication and appeal resolution share the existing
revision transaction, including lifecycle/version/scope fences, attachment promotion, search and
notification tasks. A stale appeal never restores deleted content or publishes a later submission.
My-content items expose `canAppeal` and the owner's `appeal` summary for the latest revision; queue
items include the `originalReviewReason`. Failures use specific `content.appeal.*` and
`moderation.appeal.*` message codes. Appeal receipts and outcomes keep the review event types and
set `notifications.templates.appeal{Submitted,Approved,Rejected,Stale}` template keys.
Audit records follow [governance retention](../decisions/0021-deletion-final-state-data-retention.md);
product limits and tradeoffs live in [0098](../decisions/0098-moderation-appeals.md).

## Topic summary projection

`Current`: Markdown summaries retain every nonempty readable text block, including one-character
paragraphs and headings. Images and code blocks do not supply summary text. The existing 200-rune
limit remains. Versioned data migration v34 repairs empty persisted summaries of public forum topics
from the effective public first post, without reading pending revision candidates or changing
publication/update timestamps. Existing nonempty summaries and nonpublic topics are preserved.
