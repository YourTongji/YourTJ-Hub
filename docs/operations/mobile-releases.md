# Mobile releases

> Doc type: operations runbook
>
> Status: Active
>
> Owner: Platform maintainers
>
> Last verified: 2026-11-03

`Current`: YourTJ is publicly distributed through the iPhone/iPad App Store and signed Android APKs,
linked from [the official download page](https://yourtj.de/#download). Public channel status and direct
links are maintained in [Distribution and updates](../product/mobile-experience.md#distribution-and-updates).

Each new candidate still requires the reviewed release workflow on `main`, configured
`mobile-release` environment secrets and successful platform execution. Apple review and the Android
system installer remain independent gates; a completed upload does not mean distribution approval.
The [dev delivery runbook](release-cycles.md) defines automatic same-source Web/mobile development
builds, retry identity and informational build status.
GPL source/license delivery and iOS distribution checks follow the
[licensing guide](../development/licensing.md#许可兼容与分发), including the confirmed standard EULA
configuration and the remaining GPL compatibility verification.
`Partial`: native push delivery and signed upgrade/device journeys need candidate-specific evidence;
public availability does not establish the full physical-device acceptance matrix.

Production RCs use the final production builder; RC promotion restores the
original APKs/image or selects the exact Apple build. Release workflows do not rerun source test
suites. The [release runbook](releases.md#production-rc) owns this behavior and compatibility.

## HarmonyOS APP Test

原生鸿蒙接入已有 `Release / RC` → Confirm → Recover，渠道名为 `harmony-apptest`。
RC 的 `scope=harmonyos` 只构建鸿蒙；`mobile` 同时选择移动三端。它复用同一移动构建身份，
生产 RC 使用正式地址、Release 模式并关闭预览标记。Confirm 复用原签名 APP，才创建邀请测试草稿、
上传并送审；不会调用正式上架接口。旧 `Release / HarmonyOS APP Test entry` 仅提示新入口。
应用身份和本地开发工具见[鸿蒙开发文档](../development/mobile-harmonyos.md)。

若某次生产发布先只选择了 Android 或 iOS，可对已发布候选追加缺失渠道：

```sh
python3 scripts/release/cli.py extend \
  --candidate mobile-<version>-<build> --scope harmonyos --apply
```

追加请求复用原候选的源码、营销版本和结构化更新说明，只新增缺失渠道的原生构建号并执行该渠道。
已发布渠道不会重建；共享代码的说明条目进入新渠道，平台专属条目不会复制过去。

工作流只从 `main` 控制面运行，签名和华为凭据仍在 `mobile-release` 受保护环境。
草稿继承控制台现有分类、标签、品牌和审核资料；仅更新本次原包、已审核更新说明、测试时间和
指定群组。测试开始时间取提交时刻，有效期 30 天；审核完成前不能安装。
更新说明最多 1024 字，说明和继承的应用描述不得包含“同济大学”，超限或不符时停止送审。
控制台须先准备有效审核资料，CI 不编造联系人或审核账号。

`dev` 自动投递复用 dev 的构建身份与原包恢复，使用 dev 地址和预览配置。
必须配置独立的内部 `HARMONY_DEV_TEST_GROUP_ID`，且不同于正式内测的 `HARMONY_TEST_GROUP_ID`；
缺少或相同时停止，不能回退到正式群组。显式解除其他继承群组的绑定，并在配置后及最终提交前
回读华为实际绑定，仅允许本次目标群组，否则保留回执并停止。两者共享原生 bundle，不能像独立 Android Dev 包一样并存，
加入两个群组的同一设备也可能覆盖安装，测试账号应分开。
华为要求测试版 VersionCode 不低于已发布的测试版，见
[版本号规范](https://developer.huawei.com/consumer/cn/doc/App/agc-help-apptest-release-testapp-0000002292711385/)。
如果 dev 已推进到高于待确认 RC 的构建号，旧 RC 在外部操作前停止；需准备新 RC 身份，
不能重建旧构建号、修改原包或直接降级送审。独立群组不隔离应用级版本号空间。

### 群组分发与更新

`Current`：鸿蒙邀请测试使用 AppTest 外部群组公开链接。群组级链接跨版本复用，
链接本身无有效期；每个测试版本仍有独立的测试时间和审核状态。
客户端链接的唯一配置位于 `update_host.dart` 的 `harmonyAppTestGroupUrl`。
新版本草稿必须勾选同一外部群组，审核通过且到达开始时间后，原测试用户可在
AppTest 查看新版本；用户开启自动更新时，由 AppTest 自动升级。
见华为[邀请测试 FAQ](https://developer.huawei.com/consumer/cn/doc/App/agc-help-invite-test-faq-0000002363660365/)。

从 AppGallery 邀请测试切换至 AppTest 后，应重新创建测试版本，不能直接复用切换前
的旧草稿。统一流程会创建新草稿并保存其 ID；不要为迁移重建已使用过的版本号。
群组公开链接必须保持启用，并检查人数上限和版本绑定；链接可打开并不证明账号有资格
或设备可以安装。AppTest 不支持未成年模式，见上述 FAQ。

`Current`：鸿蒙非预览构建的“检查更新”通过系统外部链接打开固定群组入口，
安装、更新授权和安装包校验均由 AppTest 与系统完成。启动和前后台恢复不会自动跳转。
打开失败时显示可重试错误，不误报“已是最新版”。开发预览仍使用原有预览分发提示。
华为[应用市场更新指南](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/store-update/)
明确排除邀请测试、公开测试和模拟器，因此本分发渠道不调用 `checkAppUpdate`。

`Partial`：旧版到新版的真实覆盖安装、用户数据保留和 AppTest 自动更新仍需真机验收。
模拟器打开链接或本地构建成功不能证明这些流程通过。

环境 Variables 需要 `HARMONY_TEST_GROUP_ID` 和独立的 `HARMONY_DEV_TEST_GROUP_ID`。
仅正式群组启用公开分享；dev 内部群组应只允许测试账号访问。

环境需要以下 Secrets：

- `HARMONY_CLI_DOWNLOAD_URL`：官方 Linux x64 Command Line Tools `26.0.0.865` 下载链接。
  PR 原生 CI 另需同名仓库级下载 Secret，经维护者明确批准后配置；fork PR 不接收 Secret，须在可信分支验证。
  签名查询参数也属于保密内容；下载器校验域名、版本和固定 SHA-256，并拒绝重定向。
- `HARMONY_KEYSTORE_BASE64`、`HARMONY_KEYSTORE_PASSWORD`：PKCS12 和密码，密钥别名为 `yourtj-release`。
- `HARMONY_CERTIFICATE_BASE64`、`HARMONY_PROFILE_BASE64`：发布证书链和同一原生包名的发布 Profile。
- `HARMONY_SERVICE_ACCOUNT_JSON`：华为下载的 Service Account 凭据，含 `private_key`。
  使用 APP 管理员角色；平台会包含开发、财务、运营和客服子角色。开发者级凭据可管理账号下其他应用，
  工作流中的目标应用固定不代表凭据本身具有应用级隔离。

编辑器使用 `READ_PASTEBOARD` ACL。先按“Flutter 开源框架”场景申请权限，审核通过后，
在发布 Profile 中包含该权限并更新对应 Secret。构建预检拒绝缺少 ACL、包名不符或非发布类型的 Profile。
待审核申请和短期调试 Profile 都不能替代获批的发布 Profile。

签名包含内部 HAP 和 APP 外层，两层都使用官方工具验签。APP 打包使用
`--replace-pack-info false`，并检查内部 HAP 字节未变化；仅内部 HAP 验签通过不能证明 APP 可上传。
软件包上传为“仅测试”，合法性检查成功后才绑定草稿并提交。审核提交成功不代表测试已获批或可安装。

原始 APP 和校验和保存在 `harmonyos-<version>-<number>`，dev 为
`preview-harmonyos-<version>-<number>`，保存 90 天；原包过期后停止恢复，不能重建已分发身份。
上传意图和非秘密回执保存在 `harmony-upload-<attempt>`。Recover 选择 `harmony-apptest`，
从原构建 run 恢复 APP，从最后成功保存回执的 run 恢复回执，并核对版本、包名、源码和 RC SHA-256。
创建草稿、上传或提交的响应丢失时保留意图并停止，先在华为控制台核对后恢复，不能重复创建或上传。

`Mobile Release Catalog` 每小时从默认分支请求受保护的 `main` 控制面刷新；也可手动运行。
它核对原 version/package ID，只在华为状态为“正在测试”时将待审回执推进为成功。
华为对账失败时仍刷新 dev 状态及基于已有成功回执的发布目录，随后将工作流标为失败告警；
不会把未知或失败的华为状态提升为可用。历史 build 36 已不在华为列表时跳过首次导入。
对账对华为只调用版本列表查询（虽使用 HTTP POST，语义是读取），不上传包、不改群组、
不提交审核；写操作限于 GitHub 回执及发布目录。它仍持有受保护环境的服务账号凭据，
须保持固定 `main` 控制面和环境保护，不能将此边界推广为 PR 分支可访问凭据。
正式历史来自已合入的结构化说明和成功回执；提交成功、待生效、待审核不能冒充可用版本。
目录将三端分区输出：旧 Android/iOS 继续读取 `releases.json`，鸿蒙读取
`releases-harmony.json`，防止旧客户端因未知渠道拒绝整个目录。
status 提供同名固定代理路径，客户端使用原有历史时间线和错误重试界面。

最早的鸿蒙 `1.0.18 (36)` 在统一流水线前分发，归档位于
`releases/history/mobile-1.0.18-36`，不属于自动发布请求，不重建或送审。
首次刷新仍须由华为 API 确认原邀请测试、版本名、构建号和包 ID 正在测试，才导入历史回执；
旧包未知或已过期时停止导入，不补写无法证明的版本。历史覆盖从 36 开始，不能声称更早记录完整。
历史回填不推进统一发布基线，避免较晚导入的旧记录覆盖新版本，或旧功能分支经 squash 合入后
无法作祖先比较。首次统一 RC 完整审阅候选变化；原生构建号仍必须高于华为已有软件包。

接口依据为华为的[服务端鉴权](https://developer.huawei.com/consumer/cn/doc/App/agc-help-connect-api-obtain-server-auth-0000002271134661/)、
[Testing API](https://developer.huawei.com/consumer/cn/doc/App/agc-help-test-api-guide-0000002236015562)
和[包解析状态](https://developer.huawei.com/consumer/cn/doc/app/agc-help-publish-api-data-packagestates-0000002271160601)。
当前完整发布验收仍依赖获批 ACL、有效发布 Profile、已配置测试用户和华为审核结果；
真实设备安装、推送与签名升级另行验收。

## iOS build requirements

`Current`: the Runner, ScheduleWidgets extension and the local home_widget bridge require iOS 15
or later. CocoaPods builds dependencies with at least that floor, preserving higher dependency
minimums. iOS 13/14 devices cannot install new builds from this source.

`Current`: native iOS CI, new iOS preview and formal builds use the `xcode-27` runner image with Xcode 27.2
reviewed release build `27B52` or RC build `27B48` explicitly selected by `setup-ios-toolchain`.
The action checks the device SDK before signing;
the IPA validator independently checks that Runner and ScheduleWidgets were built with an
iOS 27.2 device SDK, reviewed Xcode build `27B52` or `27B48`, and an iOS 15 or later deployment floor.
Existing-artifact
recovery and existing-build promotion do not rebuild or replace their reviewed binaries.

`Partial`: full-screen iPhone Duo acceptance requires actual candidate evidence. A candidate
built with an older SDK is not Duo acceptance evidence. Simulator and physical-device
coverage is recorded with the candidate; see the [Duo compatibility decision](../decisions/0109-ios-15-floor-for-duo.md).
The runner's [documented Xcode inventory](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md)
lists available toolchains, which may lag Apple's [release availability](https://developer.apple.com/news/releases/).
The `Xcode_27.2.app` alias can refer to an RC on an older image: both the action and exported-bundle
validator accept only the two reviewed builds; other RC and beta builds remain rejected.
An unavailable toolchain fails instead of
silently falling back; runner availability is not proof that a signed build has run.

## Version and activation

Dev-connected packages follow [continuous dev delivery](release-cycles.md), with isolated storage,
internal developer distribution and no stable update/catalog publication. Android dev installs beside
production; iOS replaces the installed app under its existing ID.

Use [Release / RC then Confirm](releases.md). Source must already be in main. Select mobile, Android,
iOS or Web; the RC entry defaults to mobile/App Store, with TestFlight-only selectable explicitly.
The RC builds final production configuration once. Confirm binds final notes and promotes the original
APKs or exact Apple build without compiling. Legacy requests retain their original authorization.

Stable tags remain `mobile-vX.Y.Z`. [Build identities](releases.md#build-identities) define the UTC+8
daily date ID, iOS native number and separate increasing internal Android/catalog counter. Android and
iOS may publish independently. Android What's New, App Store What's New and TestFlight instructions
remain separate, evidence-bound files; opposite-platform names are rejected before publication.
Static store description/screenshots remain under `apps/mobile/store/`; static What's New is no fallback.

The user-facing app renders structured formal release notes with its own typography and sections;
it does not display the App Store text file. iOS About history shows only App Store releases, without
a TestFlight tab. Store-page What's New is a separate plain-text rendering. TestFlight's separate
plain-text testing instructions are displayed by Apple; see [Apple's test-information guide](https://developer.apple.com/help/app-store-connect/test-a-beta-version/provide-test-information/).
The app does not show a second automatic beta-notes prompt. Manual update checks from a TestFlight
build open the existing TestFlight App Store product-page fallback; they do not open a YourTJ beta
deep link. Missing App Store history is never filled from TestFlight.

New release requests use reviewed structured changelog facts and evidence references to render each
channel's notes. The status site's `/mobile/releases.json` catalog appears only after a successful
channel receipt is bound to the merged candidate's source SHA and content digest. App Store submission
or review is not public availability; TestFlight requires `APPROVED`. Catalog coverage is tracked
per channel, so old unstructured releases do not claim complete note history. See the
[catalog contract](../../apps/status/api/openapi.yaml) and [release pipeline decision](../decisions/0059-receipt-backed-mobile-release-catalog.md).
`completeFromBuild` is an inclusive minimum installed-build threshold for claiming a complete
upgrade range, not a claim that every build from that number has a structured entry. When no older
unstructured public build is known, it equals the first structured build; installations below that
floor have unknown prior history and the client must not claim completeness.
Release requests allow at most 100 entries per changelog group, the client's per-release limit; a
build whose merged channel entries exceed it is left out of the catalog. The catalog keeps the newest
structured builds that fit both the client's 300-release limit and the 1 MiB limit shared by the
status proxy and the client, measured on the exact published UTF-8 bytes; publishing rechecks the
size before upload. Coverage lists only retained builds, so the newest dropped public build becomes
the floor. A required disclosure keeps its
TestFlight channel as a required entry beside the verbatim testing note; the client shows the required
copy once, ahead of ordinary notes.

Recovery is channel-specific and uses original signed artifacts or an exact already uploaded Apple
build. Uncertain uploads are queried before retransmission. A pending other App Store version is
reported as a blocker, never withdrawn automatically. See the [recovery rules](releases.md#recovery-and-completion).
Apple agreements, reviews and physical-device/system-installer checks remain independent gates.

## Signing environment and secrets

GitHub Settings → Environments → **mobile-release** allows branch `main` and tag `mobile-v*`.
The `mobile-release-tags` ruleset restricts creation, updates and deletion of those tags to repository
administrators. Keep those policies together: environment tag matching alone does not prove a tag
contains a reviewed workflow. The repository `RELEASE_TOKEN` is used only for annotated tag/ref creation. Grant Contents write;
its identity must be allowed to create protected mobile tags by the tag ruleset. It needs neither
Actions write nor Pull requests write. Pull-request CI uses no distribution secrets.

Release request PRs use a scoped GitHub App installation token so normal CI is triggered. The model
child receives no GitHub token. The protected main controller uses `RELEASE_TOKEN` only for immutable
tag creation; signing keys are passed only to selected platform steps. Pull-request CI has no
signing/Apple keys. Keep main-only environment restrictions and tag rules together.

| Environment secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Base64 of the original JKS release keystore |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_PASSWORD` | Private-key password |
| `ANDROID_KEY_ALIAS` | `yourtj-release` |
| `HUAWEI_AGCONNECT_JSON` | Huawei AGConnect Android client configuration for the optional Huawei adapter; package must be `tj.yourtj.forum_app` |
| `FCM_GOOGLE_SERVICES_JSON` | Firebase Android client configuration for the optional FCM adapter; package must be `tj.yourtj.forum_app` |
| `IOS_DISTRIBUTION_P12_BASE64` | Base64 of the Apple Distribution certificate **and private key**, exported as a macOS-compatible PKCS#12 file |
| `IOS_P12_PASSWORD` | PKCS#12 export password |
| `IOS_PROFILE_BASE64` | Base64 of the App Store provisioning profile for `tj.yourtj.forumApp`, with production Push Notifications and App Group `group.tj.yourtj.forumApp.widgets` |
| `IOS_WIDGET_PROFILE_BASE64` | Base64 of the App Store provisioning profile for `tj.yourtj.forumApp.ScheduleWidgets`, with App Group `group.tj.yourtj.forumApp.widgets` |
| `ASC_PRIVATE_KEY_BASE64` | Base64 of the App Store Connect `.p8` API key |
| `ASC_KEY_ID` | API key ID |
| `ASC_ISSUER_ID` | API issuer ID |
| `IOS_REVIEW_JSON` | JSON with `firstName`, `lastName`, `email`, `phone`, `username`, `password` for Apple review only |

Use `gh secret set NAME --repo YourTongji/YourTJ-Hub --env mobile-release` with values piped
through stdin. Do not pass secret values on the command line, commit private files or print
base64 into workflow logs. Base64 is encoding, not encryption. `gh secret list --env mobile-release`
can verify names and update times, not retrieve stored values.

Keep an independent encrypted backup of signing assets and passwords. Android updates require the
original signing key; generating a replacement is not a rotation strategy for installed APKs.
The public expected certificate SHA-256 is in `apps/mobile/release-config.json`. iOS distribution
certificates and profiles expire: renew the profile with the matching certificate and update both
secrets as needed. The build validates expiry, bundle/team and the matching private-key identity.
Review credentials belong only in the environment secret and Apple's review fields, never public
release notes, metadata or screenshots. Changing the demo account requires testing its login and
updating the secret; a visual captcha may still be required by the production login policy.

## Launcher artwork

Native icon assets are generated from the Web vector mark using the checked-in
[launcher configuration and wrapper](../../apps/mobile/packages/forum_app/assets/launcher/README.md).
The focused Flutter checks cover all declared iOS sizes/opacity, Android densities, adaptive safe
area and monochrome alpha masks. A source digest detects changes to Web artwork that require
regeneration. A store icon update requires a new IPA/build; already submitted binaries are immutable.

## Android APK and in-app update

Flutter 3.44.9 produces three signed APKs. Their **actual** Android version codes are base build `N`
plus `1000` (armeabi-v7a), `2000` (arm64-v8a) or `4000` (x86_64). Asset names contain that actual
code: `YourTJ-X.Y.Z+CODE-ABI.apk`. iOS uses the unmodified base `N`.
The Android app exposes that base `N` from its build configuration for catalog matching. The
download candidate subtracts its selected APK ABI's fixed offset; base builds above 999 retain
their full identity. APK update/install comparisons still use actual Android version codes.
The publisher verifies package, version, ABI and signing certificate before writing `SHA256SUMS.txt`
or uploading. Changing Flutter's
split-code algorithm requires updating the validator; a mismatch fails the release. Certificate
validation accepts both numbered signer output and Build Tools 37 scheme labels. Repeated identical
certificates across schemes represent one identity; conflicting certificates, public-key digests and
source-stamp-only output do not satisfy the release certificate check.

APK assets are first uploaded to a draft GitHub release. GitHub-computed SHA-256 digests must match
local files before it becomes public. The publisher resolves drafts through `gh release view` and
queries their database ID, since the REST tag lookup may return 404 for a draft. Existing asset names with different bytes are never overwritten.
The release is published with `latest=false`, so server downloads keep their separate latest marker.

`Current`: after publishing the original APKs, the Android job refreshes an independent
[`mobile-latest` download channel](https://github.com/YourTongji/YourTJ-Hub/releases/tag/mobile-latest):

| Device architecture | Fixed APK download |
|---|---|
| ARM64, most current Android phones | [YourTJ-arm64-v8a.apk](https://github.com/YourTongji/YourTJ-Hub/releases/download/mobile-latest/YourTJ-arm64-v8a.apk) |
| ARM 32-bit | [YourTJ-armeabi-v7a.apk](https://github.com/YourTongji/YourTJ-Hub/releases/download/mobile-latest/YourTJ-armeabi-v7a.apk) |
| x86 64-bit | [YourTJ-x86_64.apk](https://github.com/YourTongji/YourTJ-Hub/releases/download/mobile-latest/YourTJ-x86_64.apk) |
| Website download probe | [YourTJ-download-probe.png](https://github.com/YourTongji/YourTJ-Hub/releases/download/mobile-latest/YourTJ-download-probe.png) |

The publisher selects the highest stable mobile version among the most recent 100 releases, downloads
all three source APKs and verifies their GitHub digests, sizes and matching ABI build numbers before
changing the aliases. It uploads the APKs unchanged under fixed names, stages the checked-in probe and
verifies GitHub's resulting digests. `SHA256SUMS.txt` records the APK aliases and probe. The channel
is marked pre-release only to keep it
out of the repository-wide Latest and the in-app updater; its APKs are stable release copies.
The source marker prevents older recovery from replacing a newer channel, and matching files are
skipped on retry. Canonical `mobile-vX.Y.Z` assets are never overwritten.

The channel also publishes a fixed 128–256 KiB PNG probe at
`https://github.com/YourTongji/YourTJ-Hub/releases/download/mobile-latest/YourTJ-download-probe.png`.
The website may load this same asset from GitHub and from a static allowlist of public mirrors using
`new Image()` requests in parallel, with a 3.5–4.5 second timeout per route. Keep the download link
pointing to GitHub until probing finishes; if every route fails, or results are close, use GitHub.
Do not resolve a mobile version through the GitHub API or download an APK for this measurement. The
probe measures only a short network transfer; it is not version metadata or an APK integrity signal.
The Android app's separate release-update mirror probing continues to use its existing APK flow.

Alias updates replace files individually. A URL can briefly return 404, and checksums may lag while
publication is running; use the original version linked in the channel notes for a consistent set.
The alias tag is not moved, so use the versioned source tag from those notes rather than the channel's
automatically generated source archives. These trade-offs are recorded in
[the fixed-download decision](../decisions/0050-android-stable-download-links.md).

To verify or repair only this download channel, with authenticated `gh` and no mobile release running:

```bash
python3 scripts/mobile-release/publish_android_latest.py --verify-only
python3 scripts/mobile-release/publish_android_latest.py
```

This needs no signing inputs and never rebuilds or publishes a new application version. An immutable
or unrecognized release at `mobile-latest` fails safely instead of changing its protections.

On Android, startup/resume checks at most once every six hours; About exposes a manual check. The
user can defer, ignore a version or cancel a download. Only stable `mobile-vX.Y.Z` releases with a
newer compatible APK and a GitHub digest are considered (the most recent 100 repository releases).
Offline/rate-limit failures stay silent for automatic checks and produce retry feedback manually.

The **authoritative metadata request goes directly to api.github.com over HTTPS**. The download
client probes GitHub, ghfast.top, ghproxy.net and gh-proxy.com concurrently using a bounded Range
request, then tries the fastest responsive source first. Public proxies are best-effort third-party
services; there is no availability guarantee or claimed mainland latency measurement. When GitHub
metadata cannot be reached, the client does not accept unsigned metadata from a proxy. Mirror URLs
are maintained in `lib/src/updates/android_release.dart` and changing them requires an app release.

Mirrors receive only public APK URLs, without forum tokens, cookies or user IDs. Downloads have size,
time and SHA-256 checks; failure/cancellation deletes partial files and corrupt mirrors fall back.
Before opening the installer, Android also checks package name, increasing installed version code,
and equality with the installed app's signing certificate. Files are served only from the app-owned
updates cache through a non-exported FileProvider. The system prompts for installation permission
and installation confirmation. This updates the complete APK; it is not silent installation or a
Dart hot-code update. Debug-signed installations cannot update to the distribution key in place.

## iOS upload and review

`Current`: preview and formal iOS publishers execute the trusted workflow, toolchain selector and
exported-artifact checks from `main`; the application checkout is the selected immutable source.
The [shared selector](../../.github/actions/setup-ios-toolchain/action.yml) requires the iOS 27.2 SDK.
Dev previews, production RCs and formal new builds accept only Xcode 27.2 release 27B52 or
the [hosted-image RC 27B48](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md).
Apple's [App Store Connect release notes](https://developer.apple.com/help/app-store-connect/release-notes/)
explicitly opened Xcode 27.2 RC App Store and TestFlight submissions on October 20, 2026;
its [release inventory](https://developer.apple.com/news/releases/) identifies that RC as 27B48.
This is an exact reviewed-build allowlist, not permission to use arbitrary beta/RC builds.
Apple processing/submission outcomes remain separate from toolchain compatibility; a supported
toolchain does not establish device acceptance or App Review approval. The exported Runner and Widget metadata must also
match the permitted build, device SDK and iOS 15-or-later deployment floor. Release-candidate native
checks load this selector from the trusted controller, independently of the application checkout.
Updating candidate-source workflows alone does not update these publishers.
An unavailable selected toolchain blocks a new build; existing-build promotion and artifact recovery
reuse their original binary.

The workflow pins and checksum-verifies ASC CLI 5.0.0, then signs using an ephemeral keychain.
Provisioning overrides apply only to the Runner release target, not Pods/SwiftPM dependencies.
Private inputs, temporary profiles and keychain changes are cleaned up even after build failure.
The exported IPA and dSYMs are retained as workflow artifacts for 30 days; private keys are excluded.
The archive installs and validates separate App Store profiles for Runner and the ScheduleWidgets
extension, then verifies the extension bundle and shared App Group entitlement inside the exported IPA.

App Store Connect app ID is `6809457637`, team `4HJTS3G3T2`, bundle `tj.yourtj.forumApp`. The job
finds the exact version/build before uploading, waits for processing, submits to the existing
**YourTJ TestFlight** external group, updates store localization/screenshots and review credentials,
attaches the same build, validates and submits for App Store review with release after approval.
The publisher recognizes ASC's absent-beta-review exit status on a first submission and normalizes
single-resource lookup collections; ambiguous collections still fail instead of selecting arbitrarily.
It does not add testers or publish a TestFlight public link. Store metadata says “选课社区” and
accurately discloses posts, comments and messaging. Privacy labels, age rating, availability,
agreements and pricing are managed in App Store Connect; source changes affecting disclosures
require updating those forms before release.

`ITSAppUsesNonExemptEncryption=false` reflects the current authentication/TLS/system-storage use.
Reassess the declaration when adding non-exempt encryption. An Apple account capability checkbox
alone does not implement Sign in with Apple or configure notification delivery credentials.

## Failure and recovery

- **Signing failure:** check certificate/profile expiry, team/bundle and JKS alias/password. Never
  fall back to debug signing. Local validation: `publish_android.py --verify-only` with the same
  version/tag environment, or `build_ios.py` with file paths/password supplied via private environment.
- **Partial Android publication:** download the signed APK artifact from the failed run into
  `apps/mobile/packages/forum_app/build/app/outputs/flutter-apk/` and rerun `publish_android.py`
  through the reviewed Recover workflow; it supplies the frozen identity, approved Android notes and authenticated `gh`.
  Do not rebuild and overwrite existing assets; signed ZIP bytes may differ even for identical source.
  Verify the artifact belongs to the same tag/commit first.
- **Uncertain Apple upload:** rerun to query the exact build. Existing uploads are not duplicated.
  An incomplete reservation without `uploadedDate` requires inspection with `asc builds uploads list`;
  resolve that failed upload in ASC before resuming. Inspect its state with
  `asc builds uploads view --id UPLOAD_ID` and files with
  `asc builds uploads files list --upload UPLOAD_ID`. Only an abandoned `AWAITING_UPLOAD` reservation
  with no uploaded files may be removed using `asc builds uploads delete --id UPLOAD_ID --confirm`;
  first confirm no uploader is active. Never delete a processing upload or existing build. Invalid
  processing fails immediately.
- **Publisher repair after a tag exists:** use Release / Recover with the original candidate and
  approved channel. Source/tag/notes and signed artifacts remain immutable. The trusted reviewed
  controller is recorded in each receipt. Apple is queried before selecting an existing build or
  restoring the original IPA. Android-only recovery cannot change Apple state. Missing original
  artifacts are an explicit recovery failure, not permission to rebuild the same identity.
- **Apple validation/rejection:** correct the reported store fields or app behavior. A binary change
  needs a new version/build release; metadata-only corrections can resume against the existing build.
  Already waiting/in-review/approved submissions using the same build are preserved.
- **Bad public Android release:** mark that release as a prerelease or remove it from public
  distribution, then publish a higher version/build with the fix. Never replace an existing APK
  in place or lower an installed version code.

See [the release decision](../decisions/0014-mobile-release-distribution.md) and
[GitHub environment documentation](https://docs.github.com/en/actions/deployment/targeting-different-environments/managing-environments-for-deployment).

## Native push activation and verification

`Partial`: native authorization/registration, provider routing and release validation are implemented.
APNs/JPush credentials, vendor console configuration and signed-device delivery must be verified for
the deployed environment. [Native CI](../development/testing.md#ci-mapping) compiles the changed
platform on native/dependency changes, or both platforms on manual dispatch, using build-only
identifiers for the iOS bridge and all seven Android push adapters. These APKs are never distributed.
A passing SDK build is not a delivery test. The provider decision is
[0019](../decisions/0019-native-push-providers.md).

Use isolated provider credentials and test device registrations for delivery checks. An instance without
provider configuration remains fail-closed even when its database snapshot contains production tokens.
Debug-level `push delivery` records carry channel, source kind/ID, recipient ID and reason enums such as
`server_channel_disabled`, `no_device`, `user_disabled`, `committed`, `outbox_staged`, `attempted`,
`provider_accepted`,
`provider_rejected` and `token_expired`; no message body, device token or provider secret belongs in logs.
An `outbox_staged` marker can precede transaction commit; confirm the committed task row before
counting it as queued. Provider acceptance is separate from an OS display claim. Terminal task
cleanup bounds retention; low-value throttle history survives process restart.

Keep signed-device results `Partial` until independently checking iOS sandbox/production, JPush live
connection and each configured OEM with foreground/current-chat, other-chat, background, process-ended,
lock screen, Focus/Do Not Disturb, denied permission and account-switch scenarios. Verify a push opt-out
preserves REST/SSE history, a replay/rolled-back forward has no extra notification, and tray clicks open
only the current owner's object. Android v2 channels retain the legacy channel rather than overwrite
its immutable OS settings. A provider HTTP success or simulator build alone cannot fill a device cell.

iOS uses APNs directly; no Firebase project or Firebase Dart defines are required. Enable **Push
Notifications** on Apple Developer's `tj.yourtj.forumApp` App ID. Create an APNs authentication key
under **Certificates, Identifiers & Profiles → Keys**, grant production access for distribution,
and retain its Key ID and downloaded `.p8` securely. App Store Connect upload keys are a different
service and cannot substitute for an APNs key. Regenerate the App Store provisioning profile and
replace `mobile-release/IOS_PROFILE_BASE64`; the signer rejects profiles without
`aps-environment=production`, and checks the exported IPA entitlement before upload. Xcode's export uses the distribution profile to select the production
entitlement; debug development signatures use the sandbox service.

Provision the APNs `.p8` under the production instance's persistent storage directory, readable only
by the application UID. Set the production environment secrets `APNS_KEY_PATH` (the **container**
path), `APNS_KEY_ID`, `APNS_TEAM_ID`, `APNS_BUNDLE_ID`, `APNS_ENVIRONMENT=production`. The deployment
workflow and **Apply / instance config** (when targeting `main`) pass these to the configuration
renderer; config-only applies preserve the same provider settings. Both entry points keep dev
delivery disabled. A path setting does not upload the file;
provision it before deployment. Keep old key files during credential rotation so deployment rollback
can restore the previous configuration. Never copy the private key to dev or into an IPA.

Android uses JPush 6.2.1 / JCore 5.5.2. Create a JPush Android app for `tj.yourtj.forum_app` and
obtain its AppKey and Master Secret. The AppKey is required in the client build; the Master Secret is
server-only. OEM offline adapters are optional. Without them, the JPush channel depends on the app's
long connection and cannot guarantee delivery after Android stops the process. To add an adapter,
configure that manufacturer's service in JPush **Push settings → Integration settings** using its
application credentials, registered package, signing certificate fingerprints, notification category
and quotas. Available adapters are Huawei, Xiaomi, OPPO, vivo, Honor, Meizu and FCM. FCM also needs a
Firebase Android app for `tj.yourtj.forum_app`, its `google-services.json` client configuration, and
the FCM service-account JSON uploaded directly in JPush Console. Keep the service-account private key
out of GitHub and the APK; `FCM_GOOGLE_SERVICES_JSON` is the separate Firebase client configuration.
Huawei Android/HMS support does not imply native HarmonyOS NEXT support. OEM channels may require
developer verification or application review; do not claim they are active merely because their
adapter is in the APK.

Set `mobile-release/ANDROID_PUSH_JSON` to client identifiers only. A JPush-only release without OEM
adapters needs no vendor credentials:

```json
{
  "JPUSH_APPKEY": "<24-character JPush AppKey>",
  "VENDORS": []
}
```

Other client keys are `OPPO_APPID/OPPO_APPKEY/OPPO_APPSECRET`, `VIVO_APPID/VIVO_APPKEY`, and
`MEIZU_APPID/MEIZU_APPKEY`. With `huawei` selected, also set
`mobile-release/HUAWEI_AGCONNECT_JSON` to that app's `agconnect-services.json`. With `fcm` selected,
set the `mobile-release/FCM_GOOGLE_SERVICES_JSON` secret to the matching Firebase Android app's
`google-services.json`. The preparation script writes ignored `android/push.properties` and selected
provider configuration files after checking their package names. It rejects missing parameters for
selected adapters, unknown fields and provider server secrets. Signed releases require a valid JPush
AppKey but do not require an offline adapter. Android dev previews skip this step because their
package has no provider registration and dev push is disabled. They, and ordinary debug builds
without a `push.properties` AppKey, show push as unavailable. Local dev APKs can use the same
`prepare_push.py` inputs before running `apps/mobile/scripts/build_dev_apk.sh`; generated JSON
files are ignored by Git.

FCM is an optional transport inside JPush; it does not bypass a disabled server JPush channel.
Keep Firebase Messaging auto initialization and Analytics collection disabled in the Android manifest:
JPush requests the FCM token only after OS notification permission is granted and the existing
consent-aware registration flow initializes the SDK.
The settings screen continues to report a disabled server channel accurately on both Android and iOS.
See [Firebase startup controls](https://firebase.google.com/docs/cloud-messaging/android/get-started#prevent-auto-initialization).

Set **production** secrets `JPUSH_APP_KEY` and `JPUSH_MASTER_SECRET` for the server. Do not place the
JPush Master Secret or manufacturer server credentials in `ANDROID_PUSH_JSON`. The production
workflow renders `[push.jpush]`. Dev intentionally receives no native push secrets because its
snapshot contains production device registrations. Stopping a deployment channel does not change
existing user consent; enabling it again requires the client to register on resume or retry.

Before distribution, update the published privacy policy and store disclosures for JPush and enabled
OEM SDKs: device push identifiers, device/system/network information and notification title/body are
processed to deliver notifications. The native settings screen explains this before opt-in and links
to the processor policy. Do not include account passwords or forum session tokens in push payloads.

Validate on a physical iPhone using the exact TestFlight build and on each enabled manufacturer's
Android phone without Google services:

1. On Android, install fresh or upgrade from a build without the one-shot permission marker. For an
   upgraded install, verify a previously explicit push opt-out stays off and does not trigger a
   prompt; with no saved preference, sign in and verify the OS prompt appears only after the main
   screen is stable, never on the login route or
   during OAuth return. Allowing reaches the existing registration path; declining shows
   `permissionDenied`, does not register a device, and does not prompt again on restart/resume. Settings
   retains system-settings recovery and explicit retry. If the app process exits while the OS prompt
   is open, verify that the next launch repeats the permission check/request. On iOS, verify the
   existing one-time request and that an interrupted request leaves the shared marker unset until
   the native permission call returns.
2. Confirm authenticated `GET /api/forum/push/config` enables the matching provider, and
   `POST /api/forum/push/device/register` succeeds with `provider=apns` or `jpush`. An empty token or
   failed API call must not display enabled. Never paste tokens into public logs.
3. Generate an ordinary notification from a separate test account. Check foreground presentation,
   background/locked delivery, and tap navigation to the corresponding topic/profile/notification page.
4. For Android, test the OEM offline channel after process removal, and inspect the provider delivery
   receipt. Do not equate swipe-away/process removal with the OS's explicit Force stop action.
5. Disable push, then log out/switch accounts. Verify device unbinding and no previous-account routing.
   Re-enable, deny permissions in system settings, return to the app, and verify state recovery.
6. Check production startup channel status and provider error logs. Configuration absence, registration
   failure and provider rejection are separate diagnoses. GitHub/Apple release success alone proves
   none of these delivery conditions.

Public provider setup references: [Apple APNs keys](https://developer.apple.com/help/account/keys/create-a-private-key),
[JPush integration settings](https://docs.jiguang.cn/jpush/console/push_setting/integration_set),
[OEM parameter applications](https://docs.jiguang.cn/jpush/client/Android/android_3rd_param),
[JPush Android vendor-channel integration](https://docs.jiguang.cn/jpush/client/Android/android_3rd_guide).


## Release verification and privacy disclosures

`Current`: normal source CI owns analysis, tests and native compilation checks. RC packaging does not
repeat those matrices, and final Confirm promotes original signed artifacts without compiling or
uploading again. Packaging still validates signatures, identities, entitlements and actual exported
privacy manifests. A successful build does not establish CI or physical-device acceptance.

Runner, ScheduleWidgets and the bundled home_widget SDK contain privacy manifests. SwiftPM and
CocoaPods both include the SDK resource. The exported IPA validator checks those actual bundles
for the App Group UserDefaults reason; a source-only declaration does not satisfy this gate.
Runner also declares the first-party account, user content, message, device and campus data
categories. The local-only Widget/SDK do not collect data off device.
Account-linked recommendation measurement and ranking use User ID for App Functionality,
Analytics and Product Personalization; Product Interaction has those same purposes. These are
distinct from anonymous Umami coarse-location Analytics. Keep their purposes synchronized with
App Store Connect when verifying the deployed recommendation configuration; none of these
first-party uses imply cross-company advertising tracking.

`Current`: the [App privacy supplement](../../apps/gooseforum/app/models/defaultconfig/pageconfig/app_privacy.md)
is embedded in the forum binary and appended to enabled `/privacy` pages, including persisted
custom policies. Rendering replaces an existing App supplement section with the embedded current
version, preserving surrounding custom policy sections and avoiding duplicates. The App also bundles
a four-language visit-statistics disclosure under About, independent of the server policy toggle or
network availability.
It covers campus processing, device snapshots/Widget display, selected-message reporting,
Android push processors and automatic first-party visit analytics. Publish this server before distributing the corresponding App.

`Partial`: App Store Connect privacy declarations still require verification against the actual
production SDK selection, retention and analytics configuration. Source privacy manifests and the
public policy are not substitutes for the App Store Connect form.

App Store privacy labels must account for account identifiers/contact information, private
messages, uploaded images, other user content, interaction state, device push identifiers and
school-authorized data. They support App Functionality and are linked to the account where
applicable. The reviewed source implements no cross-company advertising tracking. WebView/public
website analytics must be assessed from the actual Umami configuration before declaring labels;
do not infer “no data collected” from the Widget manifest.

`Current`: iOS retains password, Tongji, Google and GitHub and adds native Apple login.
Users connect Apple to their existing account in settings first; no email/name scopes or automatic
email-based account merging are used. Native Apple authorization must be tested with the actual
candidate. The [Apple login decision](../decisions/0041-native-apple-login-and-revocation.md)
describes credential retention and revocation.

Enable Sign in with Apple for `tj.yourtj.forumApp`, and create a dedicated P-256 Sign in with Apple
key associated only with that primary App ID. Native authorization does not require a web Services ID
or email-relay source. Set `APPLE_CLIENT_ID` (the bundle ID), `APPLE_TEAM_ID`, `APPLE_KEY_ID` and
`APPLE_PRIVATE_KEY_BASE64` (base64 of the `.p8` key) in the GitHub **production** environment used by
main deployment. Feed values via stdin; never paste private key contents into chat, logs or commits.
The renderer writes `[apple]` server configuration. All four values must be valid before public
`appleReady`/`appleOAuthReady` become true. Dev credentials remain empty because its database is a
production snapshot; production grants must not be redeemed or revoked there. A copied Apple binding
cannot be disconnected or closed on dev without a separate isolated Apple test configuration.

Distribution profiles and exported IPA entitlements must contain
`com.apple.developer.applesignin = ["Default"]`; the signing validator rejects missing capabilities.
Unlink/account closure calls Apple's revocation endpoint before committing local deletion. A provider
outage preserves the encrypted grant and active account for retry. Preserve the forum signing key
used to encrypt existing grants; rotating it without re-encryption prevents revocation.

A new server containing block enforcement, private-message reporting and optional
`clientMessageId` support must be deployed before releasing the matching mobile binary.
`Current`: automatic chat image loading trusts the configured API origin. Deployments returning
image URLs on a separate CDN must also supply `--dart-define=YOURTJ_CHAT_IMAGE_ORIGINS=https://cdn.example.com`
(comma-separated exact origins, including scheme and port; no paths or wildcards). Redirects must
remain within these origins. Unlisted image URLs display as links instead of loading automatically.
Signed APK upgrade, external-browser OAuth return, APNs/JPush/OEM delivery and Widget behavior
require recorded physical-device evidence for the actual candidate version/build.

## Native visitor statistics

`Current`: release builds already supply `YOURTJ_API_BASE_URL=https://f.yourtj.de`; only that exact
production origin on native Android/iOS enables the transport. No additional secret or analytics SDK
is needed. The public website ID and collection URL are fixed in `analytics/visitor_analytics.dart`;
never put Umami account credentials into Dart defines or the App. Public-page statistics start
without user action for guests and signed-in users. There is no settings switch; new installations
and upgrades ignore the legacy `visitor_analytics_opt_in` value, including a saved `false`. Release
notes must disclose the automatic collection policy when distributing this change.

Umami accepts page views at `https://umi.yourtj.de/api/send` with explicit `browser: yourtj-app`,
`os: iOS|Android OS`, `device: mobile|tablet` and `tag: yourtj-app`. The custom User-Agent includes
OS and device family so the current Umami bot filter accepts native requests; its fixed protocol
version is not the App release version. Queries/IDs/content are stripped locally. A named custom
event would not contribute to the device page-view report, so `payload.name` must remain absent.

Verify the candidate on a fresh installation and an upgrade with a previously disabled preference:
open a public page without configuring statistics and inspect the joint Umami report for `yourtj-app`.
Verify private pages send nothing and backgrounding stops sends. Local automated tests use a fake
transport and never inject test visitors into the production site. Historical WebView
rows cannot be relabelled as App. The status collector refreshes device reports every five minutes
when its server-only report credentials are configured.

`Partial`: before each App update, verify the App Store Connect privacy form against the actual
Umami configuration and retention policy. The source manifest includes analytics use of product
interaction/other data and IP-derived coarse location, with no advertising tracking. The embedded
privacy supplement discloses automatic collection without a switch, receive-side IP and regional
derivation. Deploy the updated server privacy supplement alongside the App so persisted site policies
also show the current disclosure. Leaving the App does not delete retained server aggregates.
