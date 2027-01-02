# Testing Strategy & Commands

> Doc type: development guide
>
> Status: Active
>
> Owner: Platform maintainers
>
> Last verified: 2026-10-31

## Principles

- Verification strength scales with change risk (auth/PII/governance/points/search must include
  negative, replay, privacy, failure, and reconciliation cases).
- A local subset is not CI passing; report the commands actually run and their results.
- Upstream already has solid Go unit tests (controller layer, i18n rendering, SEO meta); keep them and
  add tests when modifying.
- Bug fixes start red: write the smallest failing test that reproduces the bug, run it to confirm the
  failure, then implement the fix and turn it green. Mechanical changes (rename, formatting, dependency
  bump, docs-only) are exempt; the failing test stays as a regression test.

## Commands

```bash
# Backend
# Backend and browser HTML fixtures require a disposable PostgreSQL 16 instance.
export YOURTJ_TEST_PG_URL="host=127.0.0.1 port=5432 user=postgres password=postgres dbname=postgres sslmode=disable"
export TEST_PG_DSN="$YOURTJ_TEST_PG_URL"
cd apps/gooseforum && go vet ./... && go test ./...

# Frontend (`pnpm check` = i18n gate: four-locale key consistency, static t() refs,
# and serverMessages → mobile server_message_catalog.dart mirror freshness;
# plus the line-clamp × display same-string conflict gate, see coding-conventions.md)
cd apps/gooseforum/resource && pnpm typecheck && pnpm test && pnpm check && pnpm build
# Here Node ≥26 needs vitest ≥5: Node ships localStorage/sessionStorage, vitest 4 read Node's
# during happy-dom setup → false failures; ≥5 injects happy-dom's (Node versions: local-development.md).

# Browser regressions: Go from apps/gooseforum/go.mod must be on PATH.
# Build current production assets before each run. The initial-assets suite uses the Go home template.
# Install Chromium and WebKit once (three suites also launch WebKit); Linux CI adds --with-deps.
cd apps/gooseforum/resource && pnpm build && pnpm exec playwright install chromium webkit && pnpm test:browser

# PostgreSQL tests require a disposable database with schema creation privileges.
cd apps/gooseforum
export YOURTJ_TEST_PG_URL="host=127.0.0.1 port=5432 user=postgres password=postgres dbname=postgres sslmode=disable"
export TEST_PG_DSN="$YOURTJ_TEST_PG_URL"
go test -p 1 -parallel 1 ./app/... -run 'PostgreSQL|Postgres' -count=1 -v

# Release archive licenses (from repository root): shipping config with a tiny executable fixture.
# Install GoReleaser on PATH or set YOURTJ_GORELEASER to its executable path; absent tooling skips this test.
python3 -m unittest discover -s scripts/release -p test_archive_licenses.py -v

# Action pin consistency (issue #1212): composite actions vs repository-root workflows
node scripts/verify-action-pins.mjs

# /login provider readiness: Go/Web/Dart declarations and generated JSON keys
node --test scripts/test-login-provider-mirrors.mjs
# Mobile CI also regenerates auth.freezed.dart/auth.g.dart and rejects a diff.

# Full
make test

# Contract: lint, bundle, and regenerate the committed OpenAPI TypeScript output
cd packages/api-contract && pnpm install --frozen-lockfile && pnpm run check
# Equivalent Make targets: make contract-lint, make contract-generate-ts, make contract-check

# Build smoke
make build && ./bin/yourtj-hub serve   # then curl http://localhost:5234
```

### Real object-storage upload checks

The backend workflow's `ci-backend-minio` job builds the official MinIO
`RELEASE.2025-10-15T17-29-55Z` source pinned by module version and checksum, then
starts a disposable server bound to loopback. It uses synthetic credentials and
temporary storage, requires no repository or production secrets, and stops the
server and removes its data on exit. The existing backend aggregate includes
this job's result. Changes to its runner, test or backend workflow select it.

From the repository root, in an environment that supports an unmodified MinIO
server, run `bash apps/gooseforum/scripts/run-minio-upload-e2e.sh`. This downloads
and builds the pinned official source. The opt-in `miniointegration` test tag
keeps ordinary unit tests independent of a running object store; explicitly
running the integration test without its disposable instance fails, not skips.

The real Gin route chain, metadata adapter and S3 provider exercise both PNG and
declared-JPEG/actual-PNG uploads. The test sends the returned presigned POST to
MinIO, checks size-plus-one Range behavior, completes the upload, replays the
original policy with different same-length bytes, and requires changing its key
to the final filename to receive `403 AccessDenied`. It verifies the final bytes
and type, duplicate completion, source-read denial and recovery after cleanup.
This checks the HTTP/storage protocol, not browser CORS, production credentials,
or other S3 vendors. A compile-only run or a simulated provider is not evidence
that the real-store test passed; use the exact commit's job result.

## Layers

| Layer | Test type | Tool |
|---|---|---|
| bundles | unit tests (utilities) | go test |
| models | model/migration tests | go test |
| service | business unit + transaction cases | go test + sqlmock or testcontainers (when decided) |
| http/controllers | handler + rendering tests (upstream has some) | go test + httptest |
| resource (frontend) | typecheck + component tests | vue-tsc + Vitest |
| contract | OpenAPI lint/bundle/type generation plus real Gin route-chain fixture assertions | pnpm + go test + httptest |
| mobile | widget/unit | flutter test (melos analyze + test; behavior, layout, accessibility and token assertions) |
| mobile OIDC | controller chain unit + E2E script | `auth/test/oidc_controller_test.dart` (authorize→exchange 调用链) + `scripts/oidc_e2e.sh` (本地内建 Provider → AppAuth 模拟器回跳 → exchange 验证) |

## Test layout

测试与被测代码放在一起，按语言惯例分层；**不要为迁移而迁移**，新测试遵守以下归属：

| 层 | 位置 | 约定 |
|---|---|---|
| Go 单元测试（bundles/models/service 内部逻辑） | 与被测文件同包同目录的 `*_test.go` | Go 工具链/覆盖率/重构联动依赖同包布局；白盒测试访问包内未导出符号 |
| Go 黑盒测试（外部契约/集成行为） | 同目录 `*_test.go`，`package xxx_test` | 只通过导出 API 验证行为；需要外部文件（样例输入、golden 输出）时放同包 `testdata/` |
| 前端组件/单元测试 | `apps/gooseforum/resource/test/*.test.ts` | Vitest 独立目录，避免混入 `src/`；fixtures 就近放 `test/fixtures/` |
| Flutter 测试 | 各包 `apps/mobile/packages/<pkg>/test/` | `widget_test.dart` / `*_test.dart`，fixtures 放同目录 |
| 契约测试（路由级 HTTP 断言） | `apps/gooseforum/app/http/routes/*_test.go` | 位于 Go module 内，随 `go test ./...` 运行 |
| 契约 fixtures | `packages/api-contract/fixtures/` | 只放 JSON fixture 数据；该目录不在 Go module 内，测试代码不放这里 |
| 生成 TS 类型 | `apps/gooseforum/resource/packages/client/src/gen/`（`index.ts` / `openapi.ts`） | OpenAPI 生成并提交的输出，契约变更时随 PR 同步 |

模型/迁移测试必须同时满足 PG 门禁（见下方 CI mapping 的 `ci-backend-pg`）。

运行 Go 测试前，将 `YOURTJ_TEST_PG_URL` 和 `TEST_PG_DSN` 设为同一个可销毁的 PostgreSQL 16+ 测试库。禁止指向应用库或数据副本。普通测试通过 `pgtest` 使用独立随机 schema，重连后保持相同的搜索路径。迁移测试也使用独立 schema。进程级夹具可存续至进程退出，测试结束后整体销毁测试库。

### Layout assertions

以下约定适用于新增或修改的布局测试。其余存量用例在涉及相应场景时逐步迁移。

`Current`: happy-dom 没有布局引擎。组件测试通过语义元素、可访问名称或稳定的测试标记定位内容，
验证文本、行为、状态与可访问性。清理 Tailwind 工具类断言时保留同一用例中的内容和交互检查。
布局、溢出与断点结论需要在真实浏览器中验证：`resource/test/*.browser.mjs` 默认使用 Chromium，
少数套件（`admin-translated-layout`、`badge-assets-admin`、`publish-article-hard-break`）同时覆盖
WebKit；多数套件通过 Vite 开发服务器加载组件，`line-clamp` 等少数套件读取当前提交的生产构建 CSS。
没有对应浏览器测试的断点或布局行为仍需在目标视口人工核对，不能假定已由浏览器套件覆盖。

`Current`: Flutter 布局测试使用 [共享设备配置](../../apps/mobile/packages/forum_app/test/fixtures/folded_duo.dart)
中的窗口尺寸（`duoCoverSize`、`duoInnerPortraitSize`、`duoLandscapeSize`、`largeTabletSize`）
与折痕（横屏 `duoDivision`、竖屏 `duoPortraitDivision`）。需要模拟带右侧安全区和文字缩放的
半折叠横屏时使用 `setUpFoldedDuo`。特定回归场景可保留独有尺寸。验证可用边界、折痕避让、
可点击性和溢出等不变量，避免复制实现公式。

## Isolated native backend journeys

`Current`: `apps/mobile/packages/forum_app/integration_test/local_journey_test.dart` accepts
`YOURTJ_API_BASE_URL`, `YOURTJ_TEST_USERNAME` and `YOURTJ_TEST_PASSWORD` for a seeded local
server. It explicitly selects the article route, seeds body text through Quill's public
document API, checks the document before saving a real server draft, and exercises image
crop/upload and management browser handoff. `local_registration_test.dart` additionally needs
`YOURTJ_TEST_LOCAL_REGISTRATION=true`; it creates a synthetic account and verifies the issued
session against authenticated settings. Both reject non-loopback origins and remain opt-in.
The journey waits for the app to resume after any native permission prompt; dismiss it on
the isolated device. Android captures prepare and paint the real Flutter surface before
checking foreground state and taking screenshots. Each management module gets a viewport
check and an optional capture. The badge module also checks the rendered Han text's advance
after the native writing flow: a small standalone HTML WebView does not reproduce the system
font fallback failure. `local_admin_typography_test.dart` runs the same real-server journey
with notifications denied by its test driver so font acceptance needs no OS permission prompt;
it makes no push delivery claim. These journeys
mutate only their isolated test database; external providers and physical-device delivery are
separate checks.

## CI mapping

`Current`: Web browser CI installs Chromium and WebKit. WebKit regressions cover native-browser layout differences such as long badge names inside grid cards.
The translated-admin browser suite renders six production pages in four languages and both
themes at 320 CSS pixels in both engines, including Wiki tab keyboard navigation.

`Current`: Flutter CI installs the checked-in lock with `--enforce-lockfile`, rejects any
lock changes from Flutter or Melos bootstrap, and uses `--no-pub` for native compilation.
Hosted lock sources use `pub.dev`, matching CI's default registry; normalizing those URLs
preserves package versions and hashes. This prevents a registry mismatch from silently
resolving newer dependencies than the ones tested locally. A bootstrap-policy gate runs
before job selection, with shell regressions for resolver failure and lock mutation.

`Current`: **CI / Verify** also accepts a manual run on a selected ref and validates every
CI domain, including PostgreSQL and both native platforms, without using a change-path subset.
Manual full runs use a separate concurrency group so they can validate the same source without
cancelling the push checks needed for dev deployment.
The `ci-plan` artifact records this explicit full-validation reason. Deployment still follows
its separate source/event eligibility gate. Local Twemoji CLI tests include filesystem aliases;
the generator uses Node 24's entry-module detection so macOS temporary-directory aliases and
symlink entry paths execute generation instead of silently exiting.

All CI `push` triggers are limited to `dev` and `main`, so a push to an in-repository
PR branch is validated once by its `pull_request` run rather than again by a duplicate
`push` run. CI runs for the same PR or branch supersede older in-progress runs.

[CI / Verify](../../.github/workflows/ci.yml) is the single PR/dev/main entry. The
[domain selector](../../scripts/ci/select_inputs.py) compares complete Git changes, including both
sides of renames and deleted files. Unknown executable inputs or unavailable comparisons select
conservative validation. Domain workflows are reusable and consume an explicit source SHA.
PR selection compares the proposed head against its tested target base, shared with release-data
scope validation. Main advancing while a check is queued does not add unrelated source domains to a
notes-only request. Missing comparison identities still select the conservative full matrix.
`ci-required` always runs and rejects missing, skipped, failed or cancelled selected domains;
unselected domains carry reasons. Backend's reusable result includes PG/race and mobile includes
all test shards. The old `ci-backend`, `ci-frontend`, `ci-contract` names remain compatibility aliases
while required-check settings migrate. Docs/governance and current govulncheck run on every change.

- ci-backend.yml: changed backend or contract-fixture paths run go vet + go test + go build
  (apps/gooseforum/app/**, main.go, go.mod, go.sum, embedded resource Go/GoHTML files,
  markdown compatibility fixtures, packages/api-contract/**).
  Tests and the deploy build use `nodynamic` for the production AVIF/WASM path. The build also
  disables cgo and executes the produced binary in Alpine through
  `deploy/scripts/check-runtime-binary.sh`; a missing ELF interpreter or shared library fails
  before deployment. The deploy artifact builder runs the same runtime check before upload.
- ci-backend.yml also runs `ci-backend-pg` for model, migration, service, SQL-connection or Go module
  changes. It uses a disposable `postgres:16-alpine` service, sets both `YOURTJ_TEST_PG_URL` and
  `TEST_PG_DSN`, and runs every app package's tests matching `PostgreSQL|Postgres`. New PG tests
  must include one of those names; they need no package allowlist or `TestSchema` prefix.
  The dedicated PostgreSQL pass limits concurrent DDL with `-p 1 -parallel 1`.
  The offline importer tests use synthetic inputs and their own schemas. With `psycopg2` installed,
  run `cd deploy/offline && python3 -m unittest test_import` against the same disposable instance.
  **Any model/migration change must pass this PG gate**: it validates PostgreSQL types,
  JSON comparisons, index upgrades, uniqueness or concurrency behavior. Without a test DSN these
  integration cases skip locally, so ordinary `go test ./...` is not equivalent evidence.
- ci-frontend.yml: changed frontend paths or the Go `page_component.go` registry run pnpm typecheck +
  client/site unit tests + production build + Chromium layout tests. `pnpm test` includes `packages/client/test`,
  which checks the public component registry against Go, including order and exclusion of `admin.shell`.
  Browser regressions live in `resource/test/*.browser.mjs`. Most render production Vue components
  and CSS through Vite and stub API responses. The initial-assets suite instead uses the current
  production build and the home document rendered by Go. It requires the module's Go toolchain and a
  fresh `pnpm build`. The test checks resource discovery, readable links while the entry module is
  held, formatted timestamps, focus at mount, a single interactive list, and the separate no-script
  path. Each loopback asset has 80 ms of added latency. To measure normal loads, set `YOURTJ_HOME_TIMING_RUNS=3` and
  `YOURTJ_TEST_ARTIFACTS` to an output directory and run `node --test test/initial-assets.browser.mjs`
  in `resource`. Compare positive run numbers in `home-paint.json` across the two versions of the
  same document. Run zero holds the script for assertions. The reported LCP, first contentful paint,
  first visible topic and layout shifts are local diagnostics. Avoid treating them as field data.
  The initial-module-graph suite compares two in-memory Vite production builds of the same sources
  with and without shell grouping. It follows static imports for the site, home and admin entries,
  compares Lucide and Reka module IDs, and checks that home requests fewer scripts without
  increasing the sum of their gzip sizes. These suites are separate from happy-dom component tests.
  The campus-map suite uses a separate temporary Vite `cacheDir` and removes it after closing its
  server, because its dependency optimizer differs from the other suites. The Node runner caps concurrent suites at two because each suite starts its own Vite server
  and Chromium, and the map uses software WebGL rendering in CI. This bounds process/memory and
  screenshot contention without removing cases or extending assertion timeouts. Atlas screenshots
  capture the viewport with a separate 60-second software-rendering budget; interactive assertions
  still use 15 seconds. Concurrent suites
  still need separate caches when optimizer configurations differ: sharing the default cache can
  replace Vue chunks during imports and prevent another fixture from mounting.
  The campus-map location regression checks unknown text, pending override status, cross-semester stable matching, scoped prefix/suffix time conditions and multiple-member choices with synthetic public course responses. Place-text candidate recognition is measured separately from map coverage in `resource/test/place-text-match.test.ts`. It writes desktop/375px screenshots and a source receipt
  to `CAMPUS_MAP_BROWSER_EVIDENCE_DIR` (a temporary directory by default). CI uploads
  `campus-map-browser-evidence-<workflow SHA>` for 30 days; link the current run's artifact in a PR
  when reviewing those flows. Captures remain outside Git and are browser evidence, not dev acceptance.
  The mixed-bookmark suite reuses the profile privacy fixture to mount the real profile shell, then
  exercises intercepted cursor responses through browser scrolling. Both bookmark entry points,
  both loading orders for equal IDs, 320/1280px widths and both themes produce first-page and
  after-pagination captures in `YOURTJ_BOOKMARK_SCREENSHOT_DIR`. CI preserves the PNGs, HTML
  contact sheet and source receipt as `profile-bookmark-browser-evidence-<workflow SHA>` for
  30 days. These are synthetic-data browser captures for visual review, not screenshot goldens
  or production-account/backend acceptance.
  The bookmark-excerpt suite (`resource/test/bookmark-excerpts.browser.mjs`) mounts the real
  UserPage/AppShell and Tailwind cascade with synthetic bookmarks and an initialized memory
  router, asserting the two-line reply-excerpt clamp at 320/1280px in both themes. The activity
  variant covers the retained render branch, not a current server tab. CI preserves eight PNGs
  and a source receipt (checkout SHA, PR head SHA, browser version, per-case measurements) as
  `bookmark-excerpt-evidence-<workflow SHA>` for 30 days. Like the other bookmark captures, these
  are synthetic-data browser evidence for visual review, not live-account/backend acceptance.
- ci-contract.yml: changed contract inputs install the locked `packages/api-contract` pnpm tooling, run OpenAPI
  lint + bundle + TypeScript generation, then rejects an uncommitted diff below
  `apps/gooseforum/resource/packages/client/src/gen`. It also checks selected generated Dart wire
  models without rewriting them (`pnpm check:dart`); regenerate with `pnpm generate:dart` before
  committing schema changes. Its inputs include the contract package, generated TypeScript, mobile
  core `lib/src/gen/`, client package manifest, and its own workflow configuration. The route-level
  HTTP contract fixture tests run inside the backend `go test ./...` gate; Flutter fixture and push
  repository tests verify the generated models through the existing client imports.
- ci-mobile.yml: Flutter source, tests, assets, dependency/tooling or native files trigger independent
  analysis and test jobs. Before Flutter bootstrap, its analysis job runs the dependency-free
  UI-kit Node tool tests: Twemoji inventory/Unicode input → JSON manifest + Dart map freshness
  (`generate_twemoji_manifest.mjs --check`), plus exact Web/mobile token key/value parity. The
  frontend `pnpm test` runs the same tools, so changes on either side are gated. Token comparison
  resolves root defaults and dark overrides; it normalizes opaque OKLCH/hex colors to the existing
  clipped, rounded 8-bit sRGB representation and numeric rem/px values to the 16px design baseline.
  Web-only course slots and typography sizes are explicitly excluded; mobile component roles and
  runtime text scaling are not rewritten. Unsupported value syntax fails for review rather than
  skipping parity. Run `node --test apps/mobile/packages/ui_kit/tool/*.test.mjs` from the repository
  root, or `node apps/mobile/packages/ui_kit/tool/check_token_mirror.mjs` for just token parity.
  Dart paths include `integration_test`, `test_driver` and package-local `tool`
  so these sources still receive analysis. Device integration tests are separate from these widget
  shards; most remain manual, with the native CI cases described below running on a simulator.
  Each package tests on its own runner; `forum_app` has two disjoint Flutter
  shards. All package suites run for a shared-code change, including dependent packages. The local
  `melos run test` remains serial to avoid sharing one SDK's startup lock across Flutter processes.
  After bootstrap and analysis, the analysis job runs `flutter gen-l10n` in
  `apps/mobile/packages/forum_app` and rejects tracked or untracked drift in `lib/l10n`.
  This compares the generated output against the checkout even when bootstrap/analysis already
  regenerated it; newly generated locale files cannot be missed by a tracked-only diff.
  To repair a failure, run that command with the workflow's pinned Flutter version and commit the
  generated files together with their ARB inputs. Keep this check before any filtered
  `build_runner` invocation, which can clean unrelated generated files on its first run.
  `node --test scripts/test-mobile-ci-l10n.mjs` exercises the exact workflow shell with a fixture
  generator and real Git repositories, including tracked/untracked drift and generator failure;
  the mobile job uses the real Flutter generator.
  Release-tool Python tests run in `ci-automation.yml` on Ubuntu without installing Flutter. Store metadata
  and documentation alone do not run Flutter checks.
- ci-mobile-native.yml: Android or iOS source/configuration changes build only that platform; shared
  pubspecs/lockfiles, build hooks/scripts, release tooling or the native workflow itself build both.
  Plain Dart/test/asset changes do not compile either native app. The reusable workflow accepts an explicit platform list
  from the shared selector. Android retains R8/all-push-adapter
  compilation and the arm64 size artifact, with a Gradle user-home cache. After the release APK
  build, `scripts/ci/check_android_entrypoint.py` uses the installed Android SDK's `apkanalyzer`
  to require a definition of `tj.yourtj.forum_app.MainActivity` across all DEX files. A missing
  class, missing inspector or inspector failure fails the job; a successful Flutter build alone
  cannot conceal missing app Kotlin compilation. The inspector is resolved from `PATH`, then
  `ANDROID_HOME`/`ANDROID_SDK_ROOT` under `cmdline-tools/latest/bin`. This checks the packaged
  entrypoint, not device startup or every Kotlin class. Android additionally runs the widget-projection
  JUnit tests with `./gradlew :app:testDebugUnitTest` after the release build generates the Gradle wrapper.
  This does not change the Flutter/AGP pins or Kotlin/DSL compatibility flags. Checker changes select an Android native build; fixture
  regressions run with `python3 -m unittest discover -s scripts/ci -p 'test_*.py'`.
  iOS runs the simulator
  build, native `RunnerTests` storage-policy and widget schedule regressions, and effective distribution-signing checks.
  Ordinary iOS native CI also runs the [mixed-bookmark acceptance fixture](../../apps/mobile/packages/forum_app/README.md#收藏分页原生验收)
  in both themes and preserves eight captures, execution logs and source/device metadata for 14 days.
  This synthetic-data fixture is excluded when a release candidate supplies `source`; its captures
  still require visual review and do not establish live-backend or physical-device acceptance.
  Clean checkouts use `flutter pub get` before native compilation. Signed releases separately verify the fixed application source
  and build only the selected native platforms.
- Mobile tests assert behavior, layout constraints, accessibility and design tokens without screenshot
  baselines. Screenshot golden tests and their PNG fixtures are not maintained or run locally, in PR CI,
  or during release verification. For visual changes, inspect the affected screens in a simulator or
  on a device in both themes; keep acceptance captures outside Git.

The trade-off between fast source checks and native compile coverage is recorded in
[the mobile verification decision](../decisions/0047-mobile-visual-acceptance.md).

Both mobile workflows pin external actions to full commit SHAs and disable checkout credential
persistence before running PR-controlled code. `node --test scripts/test-mobile-ci-*.mjs` checks
the Flutter input selection and these workflow security settings in automation CI.

Pins inside local composite actions are a separate case. Dependabot's `github-actions` ecosystem
scans only `.github/workflows/**` and the repository-root `action.yml`, so the pins in
`.github/actions/*/action.yml` need the extra `directories` entry in
[`.github/dependabot.yml`](../../.github/dependabot.yml) to receive scheduled version-update PRs
(issue #1212). Dependabot alerts do not cover them: GitHub Actions manifests must live under
`.github/workflows/`, and alerts are generated only for semantic-version references, not SHA pins.
`node scripts/verify-action-pins.mjs` reports a composite action whose pinned
ref differs from the same action's ref in the repository-root workflows, and reports one action
pinned at two refs inside those workflows; it ignores the nested `apps/gooseforum/.github` tree,
which GitHub never executes. Automation CI runs it as a blocking step, so a drifted pin fails
`automation / tools` while the report is still written to the job summary. Run it before changing an
action pin; the grouped entry in `.github/dependabot.yml` keeps one action upgrade in a single PR, so
if a workflow and composite-action bump ever arrive separately, both must land for the check to pass.

## Documentation and governance

`ci-docs.yml` is called by the unified entry for every PR and every push to `dev` or `main`, so renaming or deleting a linked
source file, image or configuration also triggers the gate. It needs only Git and Node, without
application dependencies:

```bash
node --test scripts/test-doc-links.mjs
node scripts/run-gates.mjs
git diff --check
```

The link gate covers root/nested READMEs, `docs/`, fork-owned GooseForum docs and governance entry
files. It checks relative link targets and heading anchors, including Chinese and repeated headings; it does not
establish that documented behavior or external URLs are current. Review prose against the owning code.

## Independent status application

`apps/status` has an isolated pnpm workspace. Run `pnpm install --frozen-lockfile`, `pnpm test`,
`pnpm build`, and `pnpm test:browser` there. `pnpm contract:generate` regenerates its local OpenAPI
TypeScript; `ci-status.yml` rejects generated drift, runs provider/snapshot/component/contract tests,
Chromium layout and fault cases, and builds both the frontend and Cloudflare Worker. It does not need
the forum, database, live provider credentials or a Cloudflare account. For real-source local verification
and production collection checks, follow the [Cloudflare runbook](../operations/status-cloudflare.md).

## Smoke checklist

```bash
curl http://localhost:5234/            # homepage HTML (three-mode rendering, GoHTML)
curl http://localhost:5234/api/...     # JSON API (per upstream routes)
# Frontend dev: http://localhost:3010
```
