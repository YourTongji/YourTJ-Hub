# forum_app

`Current`：YourTJ App 已正式发布，[官网](https://yourtj.de/#download)提供 App Store 与 Android APK
下载入口。分发状态和更新机制见[移动端体验](../../../../docs/product/mobile-experience.md#distribution-and-updates)，
签名、提交审核和逐版本验收见[移动发布指南](../../../../docs/operations/mobile-releases.md)。

`Current`: 校园页原生展示官方身份连接、教学周与问候、今日课程、周课表、学业记录、校历及通知正文；底栏“校园”的首页顶部直接提供课程评价、排课器、Wiki 入口，未登录或未绑定也可使用；组件与“探索校园”和搜索共享，返回后仍处于校园分支。设置按内嵌卡片分组，资料统计适配大字体。
空通知、草稿和会话提供后续操作；共享按钮、表单、标签栏及空状态由 `ui_kit` 统一适配触控和系统字号。

YourTJ 移动端论坛客户端(Flutter)。`apps/mobile` melos 工作区的入口应用包,依赖 `core`(契约/API 客户端/markdown 转换)、`auth`(登录与 token 存储)、`ui_kit`(设计 token 与 Gf* 组件)。

## 当前交互架构

- **入口与主题**:`lib/main.dart` → `GfApp`(`lib/src/app.dart`)。主题严格来自 ui_kit 设计 token(web `tokens.css` 的 1:1 镜像),light/dark 双主题默认跟随系统,设置页可手动切换;l10n 为 zh/en/ja/de,支持跟随系统或手动选择。
- **导航**(`lib/src/router.dart`, go_router):首页、校园、通知、私信四个持久分支,各自保留 navigator 与滚动状态;搜索、发布、个人资料、会话、课程、排课器和 Wiki 以推入页呈现。底部为有可访问名称的图标,根页面导航随向下阅读收起、向上阅读恢复;首页复用方形 YourTJ 小猫标识;头像打开平铺账号菜单,展示真实关注数和关注者数。发布 FAB 先展开瞬间、文章、问题三个入口;新会话 FAB 直接打开会话页,帖内回复与楼层跳转使用底部操作栏。
- **内容与编辑**:按图片方向展示的信息流;瞬间/提问使用图片轮播加正文,文章使用折叠工具栏的富文本编辑器;三类编辑器共享类型图标、步骤提示、18 px 正文与预览后的分类区域,支持服务端草稿和离开确认。长文编辑时页面跟随光标行滚动(键盘弹起压缩视口后同样回到可见区),正文图片按可用宽度等比缩放并把高度限制在 0.6 倍视口高,课评 sheet 编辑器保留自身内部滚动。个人页的各个 Tab 请求真实活动流,内容管理和回收站按服务端权限提供操作。
- **课程目录**:`lib/src/pages/courses/catalog_page.dart` 按请求代际固定搜索与筛选条件；院系、学期、校区的多选面板支持搜索。可见列表自动补页，分页失败可原页重试，刷新失败保留结果；会话或站点变化隔离旧请求。验证覆盖 `test/course_catalog_discovery_test.dart`。详情按当前会话读取收藏状态并串行写入，教学班切换/刷新释放旧分页占用；延迟请求回归位于 `test/course_detail_state_test.dart`。
- **账号与管理**:资料编辑保留网站、语言和社交链接;账号、安全与隐私控制位于独立设置页。完整 Web 管理与审核工作台通过受限的原生 WebView 访问,会话仅通过请求头交接。公共站点信息从校园或设置页的“关于社区”进入。
- **交互规格**:具体行为、权限和验证边界见[移动端体验](../../../../docs/product/mobile-experience.md);路由以 `lib/src/router.dart` 为准。
- **本机写作**:`lib/src/local/writing_store.dart` 按 API origin 与数字账号 ID 隔离未完成草稿和最近搜索；每次新建使用独立 ID，云端草稿编辑、已发布话题编辑和按话题保存的回复分别命名。旧 v1 槽位可从草稿列表继续恢复。回复保留正文、对象和图片，收起/离页不清空；发送成功只清理未被继续编辑的提交内容。草稿页使用同一滚动面，支持当前列表搜索及本机/云端/回复筛选，显示内容类型与继续编辑入口；本机删除可在当前页撤销最近一次，已有新版时不覆盖，账号切换清理撤销与搜索状态。刷新失败保留原内容；写入失败可重试，缓存清理不删除草稿。私信发送状态由 `lib/src/messages/chat_outbox.dart` 在当前会话中保留。
- **离线**:`lib/src/offline/drift_cache.dart` 基于 drift 缓存已浏览话题与 IM 会话；校园页另以单行原子快照保存 profile/calendar/timetable/today，并从该快照生成不含姓名、学号、邮箱、成绩、消息或凭据的桌面课表 Projection。Projection schema 2 保留服务端当日权威结果，并在规则可靠时写入八天滚动窗口；Android Glance 与 iOS WidgetKit 只读此投影，不联网，也不读取排课器 store。
- **发帖图片**:`lib/src/images/composer_upload_queue.dart` 管理前台多选上传队列，失败原项重试或移除，成功 URL 立即进入独立草稿。未上传照片不写临时路径到持久存储；存在待处理项时阻止离开或提交，后台暂停后续上传，会话失效隔离旧结果。
- **表情输入**:回复、私信和发帖将表情面板放在输入区下方，键盘按钮可切回文字输入；草稿表情提供实时图片预览，连续插入保留光标与原始 token。回复面板在窄屏和大字体下约束高度并允许滚动。私信在面板、预览和键盘改变高度时保持当前浏览位置，正在看的消息随输入区上移，浏览历史时不跳回最新消息。
- **运行配置**(`lib/src/app_config.dart`):经 `--dart-define` 注入 `YOURTJ_OIDC_ISSUER` / `YOURTJ_OIDC_CLIENT_ID` / `YOURTJ_API_BASE_URL`;默认内建 OIDC issuer 为 `http://localhost:5234/api/oauth`,API baseUrl 为空时 Android 模拟器走 `10.0.2.2`。

## App 访问统计

`Current`：正式 Android/iOS 构建连接 `https://f.yourtj.de` 时自动启用访问统计，访客和
已登录用户均适用，设置页无开关，旧版统计偏好不再参与判断。`lib/src/analytics/` 以独立
无凭据 Dio 向 Umami 上报公开页面的固定类别和 `yourtj-app` 客户端标记。调试、其他站点和
其他平台不发送；自动启用、前后台、去重、队列上限和网络失败由 `test/visitor_analytics_test.dart` 覆盖。
“关于社区 → App 访问统计说明”内置四语说明，离线或站点隐私政策关闭时仍可查看。
数据边界见[移动端体验](../../../../docs/product/mobile-experience.md#profile-and-privacy)，
上线核验见[移动发布](../../../../docs/operations/mobile-releases.md#native-visitor-statistics)。

## 运行与验证

前置:Flutter SDK + melos;工作区脚本定义在 `apps/mobile/pubspec.yaml` 的 `melos:` 键。

```bash
cd apps/mobile
melos bootstrap          # 首次或依赖变更后
melos run analyze        # 全包静态检查
melos run test           # 全包测试
```

调试运行(在 `apps/mobile/packages/forum_app` 下):

```bash
flutter run --dart-define=YOURTJ_OIDC_ISSUER=http://localhost:5234/api/oauth \
            --dart-define=YOURTJ_OIDC_CLIENT_ID=yourtj-mobile
```

构建 Android Debug 安装包时使用 ABI 分离，避免把 arm32、arm64 和 x86_64 的 native
库同时打进一个 APK。完整的 OIDC 模拟器流程已由 `apps/mobile/scripts/oidc_e2e.sh run`
自动按设备 ABI 选择对应产物；手动构建时可使用：

```bash
flutter build apk --debug --split-per-abi
# 输出：build/app/outputs/flutter-apk/app-{armeabi-v7a,arm64-v8a,x86_64}-debug.apk
```

连接 dev 真实后端时必须同时注入 API 与 OIDC 地址，物理手机不要使用默认的
`10.0.2.2` 模拟器地址：

```bash
flutter build apk --debug --split-per-abi \
  --dart-define=YOURTJ_ENVIRONMENT=dev \
  --dart-define=YOURTJ_PREVIEW=true \
  --dart-define=YOURTJ_API_BASE_URL=https://dev.yourtj.de \
  --dart-define=YOURTJ_OIDC_ISSUER=https://dev.yourtj.de/api/oauth \
  --dart-define=YOURTJ_OIDC_CLIENT_ID=yourtj-mobile
```

`YOURTJ_ENVIRONMENT=dev` selects the separate Android package
`tj.yourtj.forum_app.dev`; the preview flag is required by the dev configuration check.
The script removes previous split debug APKs before building and fails if the current build produces none.

也可以直接运行仓库脚本，避免误装未注入地址的旧 `app-debug.apk`：

```bash
# 在仓库根目录执行
bash apps/mobile/scripts/build_dev_apk.sh
```

CI(`ci-mobile`)对 `apps/mobile/**` 运行同一组 bootstrap / analyze / test。

## 本地设备集成测试

`integration_test/local_journey_test.dart` 使用真实 API、系统安全存储和 WebView。只有显式提供测试账号密码才运行,并拒绝非本地服务地址。准备隔离的本地数据库、一个有管理权限的演示账号和至少一个分区;演示站点关闭登录与新用户发帖验证码要求,并设定足够的每日发帖额度。测试会保存草稿、裁切上传封面并恢复原封面,以及新增后删除一个友情链接以验证后台表单;不会清空数据库。还会验证 28 个后台页面与两个课程工作台的登录衔接和移动视口。

在 `forum_app` 目录运行,设备 ID 从 `flutter devices` 获取:

```bash
flutter test integration_test/local_journey_test.dart -d "$YOURTJ_TEST_DEVICE" \
  --dart-define=YOURTJ_API_BASE_URL=http://127.0.0.1:15234 \
  --dart-define="YOURTJ_TEST_USERNAME=$YOURTJ_TEST_USERNAME" \
  --dart-define="YOURTJ_TEST_PASSWORD=$YOURTJ_TEST_PASSWORD"
```

Android 模拟器先运行 `adb -s "$YOURTJ_TEST_DEVICE" reverse tcp:15234 tcp:15234`,
然后同样使用 `http://127.0.0.1:15234`。该地址需与隔离服务的站点 URL 一致;localhost
也使浏览器安全上下文 API 可用于本地开发。生产环境使用 HTTPS。此测试独立于无后端的
widget/契约测试;通过它不代表所有原生文件选择、分享或发布平台均已验证。

保存设备截图时,使用同目录的 driver;截图写入本地输出目录:

```bash
YOURTJ_TEST_ARTIFACTS=/absolute/path/to/screenshots flutter drive \
  --driver=test_driver/integration_driver.dart \
  --target=integration_test/local_journey_test.dart -d "$YOURTJ_TEST_DEVICE" \
  --dart-define=YOURTJ_API_BASE_URL=http://127.0.0.1:15234 \
  --dart-define="YOURTJ_TEST_USERNAME=$YOURTJ_TEST_USERNAME" \
  --dart-define="YOURTJ_TEST_PASSWORD=$YOURTJ_TEST_PASSWORD" \
  --dart-define=YOURTJ_TEST_SCREENSHOTS=true
```

可选的原生文件往返检查需人为操作系统 UI。在上述命令增加
`--dart-define=YOURTJ_TEST_FILES=true`,测试会创建导出,在日志出现 `NATIVE_EXPORT_OPEN`
后检查并关闭系统分享面板;出现 `NATIVE_PICKER_OPEN` 后选择预先放入设备“下载”或
“我的 iPhone”目录的 `mobile-picker-check.json`。内容可为 `{"fixture":"file selector"}`。
测试验证 Web 表单收到该文件,不会提交导入。`YOURTJ_TEST_FILES_ONLY=true` 可跳过已覆盖的
后台模块遍历,缩短这项单独检查;文件选择等待上限为五分钟。

## 多窗口导航与阅读验收

`Current`：多窗口脚本使用本地样例数据和内存数据库，沿应用路由检查首页、长按菜单、话题、
通知、账户抽屉、私信、校园和常用二级页面。脚本保留开发构建提示条以检查顶部避让。
截图仅作人工验收，存放在 Git 之外。模拟窗口和原生运行的结果分开保存。

在 `forum_app` 目录执行以下命令，检查七种尺寸的深浅主题。结果写入
`build/adaptive-gallery/`。完整中文字体参数是同目录两个字体文件的共同前缀，
文件名以 `-Regular.otf` 和 `-Bold.otf` 结尾。省略该参数时仅使用测试字体子集。

```bash
flutter test test/adaptive_gallery.dart \
  --dart-define=YOURTJ_ENVIRONMENT=dev \
  --dart-define=YOURTJ_CJK=/path/to/NotoSansCJKsc
```

在 Android 模拟器或 Xcode 的 iOS 模拟器上，每种窗口形态分别运行一次。先用
`flutter devices` 确定 `YOURTJ_TEST_DEVICE`。每次新建输出目录以区分不同设备和方向。

```bash
output="$(mktemp -d)"
echo "$output"
YOURTJ_TEST_ARTIFACTS="$output" flutter drive --debug \
  --driver=test_driver/integration_driver.dart \
  --target=integration_test/adaptive_gallery_test.dart -d "$YOURTJ_TEST_DEVICE" \
  --dart-define=YOURTJ_ENVIRONMENT=dev \
  --dart-define=YOURTJ_PREVIEW=true \
  --dart-define=YOURTJ_API_BASE_URL=https://dev.yourtj.de \
  --dart-define=YOURTJ_OIDC_ISSUER=https://dev.yourtj.de/api/oauth
```

核对 `menu` 长按原位放大、`menu-unread` 滑过未读角标和 `shortcuts` 松手后的快捷入口。
手指沿侧栏单向滑动时高亮应依次移动，边缘松手不能跳到未高亮的页面。
检查列表与详情的选择对应关系、滚动后的输入区和侧栏位置。
系统状态区、真实键盘、折叠连续性和辅助功能需要在目标平台另外检查。

## 登录键盘验收

`Current`：`integration_test/login_keyboard_test.dart` 使用本地登录选项，不提交凭据。
在模拟器中启用屏幕键盘并关闭硬件键盘连接，分别在折叠、展开和普通手机窗口运行。
测试等待键盘动画结束，核对账号内容、密码到验证码的焦点转移、注册确认密码和重置邮箱。
默认字号且键盘上方空间足够时，最后一个输入框和主按钮都应能点到。

```bash
flutter test integration_test/login_keyboard_test.dart -d "$YOURTJ_TEST_DEVICE"
```

用上面的 `flutter drive` 命令更换目标，并追加 `--dart-define=YOURTJ_TEST_SCREENSHOTS=true`
可以保存应用画面。系统键盘和状态区需另用模拟器截图核对。

## 收藏分页原生验收

`integration_test/profile_bookmarks_native_test.dart` 在真实 iOS 模拟器窗口和安全区中渲染
`ProfilePage`，使用 `ui_kit` 深浅主题。数据全部来自内存 fixture，页面明确标识“合成数据”，
不登录、不连接后端，也不读取真实收藏。滚动到分页边界后，验证 `topic:7` / `post:7` 两种
先后顺序均保留两条不同收藏，并合并跨页和页内的同类型重复项；等待分页时再次滚动不会重复请求。

在 `forum_app` 目录运行，设备 ID 从 `flutter devices` 获取：

```bash
YOURTJ_TEST_ARTIFACTS=/absolute/path/to/screenshots flutter drive --no-pub --debug \
  --driver=test_driver/integration_driver.dart \
  --target=integration_test/profile_bookmarks_native_test.dart -d "$YOURTJ_TEST_DEVICE" \
  --dart-define=YOURTJ_ENVIRONMENT=dev \
  --dart-define=YOURTJ_PREVIEW=true \
  --dart-define=YOURTJ_API_BASE_URL=https://dev.yourtj.de \
  --dart-define=YOURTJ_OIDC_ISSUER=https://dev.yourtj.de/api/oauth \
  --dart-define=YOURTJ_TEST_SCREENSHOTS=true
```

运行会输出四组案例的分页等待态和合并结果，共八张 PNG。实际执行 iOS native job 的普通 CI
（不含传入 `source` 的 release candidate）也运行此目标，并将截图、日志和实际 checkout SHA、
PR head、工具链、模拟器信息上传为 `profile-bookmarks-ios-<workflow SHA>-<attempt>` artifact，
保留 14 天。只有 Dart 改动时现有选择器不会自动运行 native job，可使用 `CI / Verify` 的手动完整运行。
截图留在 Git 外供人工查看，不作为 golden 基线；自动断言通过不等于截图已经审阅，也不代表
真实后端、Android 或物理真机验收完成。

## 服务端错误文案

`lib/src/server_message_catalog.dart` 从 Web 的 `server` / `serverMessages` 目录生成,保留
错误码和参数插值。更新 Web 文案后,在仓库根目录运行
`node apps/mobile/tools/generate_server_messages.mjs`;`pnpm check:i18n` 同时检查移动端文案是否同步。

## 边界

- 后端访问只经 `core` 的 API 客户端/repository;业务状态归本包(Riverpod,`lib/src/providers.dart`)。
- 组件统一走 `ui_kit` 的 Gf* API；原生 `TextFormField` 继承共享填充输入主题，页面不引入第三方组件库默认皮肤。
- 展示文本使用 `GfText` / `GfSelectableText` 共享 Twemoji 渲染；输入控件保留原生 `TextField` / `TextFormField`，以维持 IME 与光标行为。
- 契约镜像位于 `core/lib/src/gen/*.dart`(见 docs/architecture/contracts-and-data.md)。

## 原生校园验证

`Current`: `test/campus_native_test.dart` 覆盖按需加载、失效响应隔离、确认失败、消息重授权恢复、离页/后台清理，以及深浅主题和窄屏大字体。课表共用 `widgets/schedule_time_grid.dart` 与纯网格算法，官方记录不进入排课器 store。

`integration_test/campus_native_test.dart` 使用明确标识的模拟数据，运行实际原生页面的首页、课表、学业与消息流程，无需学校账号：

```bash
flutter test integration_test/campus_native_test.dart -d "$YOURTJ_TEST_DEVICE"
```

`Partial`: 此流程不验证真实学校登录；真机官方认证仍需用户在学校页面完成，不将密码写入测试脚本。

## 可变窗口导航验证

`integration_test/adaptive_navigation_test.dart` 用演示内容运行真实导航外壳，在深浅主题下
切换紧凑、展开和分屏大小的窗口及左右不对称安全区，验证页面、输入、滚动位置和侧栏导航。
这些是合成压力尺寸，不是某款设备的屏幕参数，也不代替 iPhone Duo 的真实折叠验收。
在尺寸足够的 iPad 模拟器上可采集完整窗口截图：

```bash
YOURTJ_TEST_ARTIFACTS=/absolute/path/to/screenshots flutter drive \
  --driver=test_driver/integration_driver.dart \
  --target=integration_test/adaptive_navigation_test.dart -d "$YOURTJ_TEST_DEVICE" \
  --dart-define=YOURTJ_TEST_SCREENSHOTS=true
```

在 iPhone Duo 模拟器上加 `--dart-define=YOURTJ_TEST_NATIVE_WINDOW=true`，测试使用系统真实
窗口、安全区和原生遮挡区域，并在日志提示后等待 Device Hub 中的三次变化：展开、旋转、折叠；
深色主题下重复一轮。每一步检查输入和滚动位置、导航形态与校园快捷菜单，保存
`duo-native-*` 截图。有侧边空间时还验证末行可滚到安全区内、导航不挡列表或系统区域、
键盘显隐时列表宽度不变。每次等待上限两分钟。模拟器从折叠竖屏开始，右侧系统状态区
下方需有可用空间。该流程仍不替代真机手感、键盘与 VoiceOver 验收。

`Current`: `SceneDelegate` 的只读 `yourtj/window_reserved_regions` EventChannel 发布当前
Flutter 视图的尺寸、安全区、UIKit active occlusion regions 和场景状态栏边界。iOS 27.1
使用被动 `UIUpdateLink` 跟随布局更新，只在几何变化时发送；取消订阅或场景断开时停止。
Dart 仅在快照与当前窗口及安全区一致时将图标导航放到侧边区域。单栏从可用宽度中扣除
侧边安全区，分栏由布局预留导航列。标题与固定操作也避开系统区域。玻璃导航保持半透明、
模糊背景和无障碍实色降级。
预览状态提示占据顶部空间时，将原生坐标换算到提示下方、贴底的路由视口，保留提示与侧栏。
旧 SDK／系统、过期快照或空间不足均回退到安全区内导航，不依赖机型名。

Duo 的 SDK 与设备验证边界见[导航与阅读](../../../../docs/product/mobile-experience.md#navigation-and-reading)。

## 表情输入原生验证

`integration_test/sticker_composer_test.dart` 使用本地演示图片和模拟数据验证回复、瞬间、文章和私信页面，
包括连续插入贴纸时不抢回富文本焦点，以及私信面板开合、预览及键盘切换时的历史阅读位置，
不需要账号，也不向真实服务发送内容。可在模拟器运行并保存各入口的预览截图：

```bash
YOURTJ_TEST_ARTIFACTS=/absolute/path/to/screenshots flutter drive \
  --driver=test_driver/integration_driver.dart \
  --target=integration_test/sticker_composer_test.dart -d "$YOURTJ_TEST_DEVICE" \
  --dart-define=YOURTJ_TEST_SCREENSHOTS=true
```
