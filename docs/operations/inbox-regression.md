# 站内信跨端回归与投递压测

Reference · [数据边界、监控和保留](../architecture/contracts-and-data.md) · [#788](https://github.com/YourTongji/YourTJ-Hub/issues/788)

## 测试边界

`Current`  下表各场景用临时账户和本地徽章。入口目录是 `apps/gooseforum`。不要连接生产库。PostgreSQL 需要可创建和删除独立 schema 的专用测试库，通过 `YOURTJ_TEST_PG_URL` 传入连接 URL，未设置时相应用例跳过。通过 `-v` 检查用例实际执行。

| 用例 | 依赖与断言 |
| --- | --- |
| `TestInboxCrossSession` | 默认 Go 路由回归。两个独立登录态连到同一个回环 HTTP 服务，使用实际鉴权、路由和 SQLite。四个账户覆盖双向已读、稍后提醒和不再展示。额外检查其他账户详情、已读、归档、领奖和后台活动操作被拒绝 |
| `TestInboxBrowserAndDart` | 设置 `YOURTJ_INBOX_CLIENTS=1`。先安装 Web 依赖并构建共享 client，安装 Playwright Chromium，解析 Flutter workspace 依赖，确保 Node 和 Dart 在 PATH。可用 `YOURTJ_BROWSER_PATH` 指定浏览器、`YOURTJ_SCREENSHOT_DIR` 指定已有截图目录。使用相同服务和数据库断言 |
| `TestInboxDispatchRotation` | 任务队列首批 10 个任务让出后，第 11 个到期活动先于它们得到执行机会，未来任务继续等待 |
| `TestPostgreSQLInboxRewardUnlink` | 分别执行过期匿名化、账号匿名化及删除。核对已授予和已撤销徽章的来源键清理及其他账号隔离 |
| `TestPostgreSQLInboxCrossSession` | 预先锁定一封投递，固定两个独立 PostgreSQL 会话。第三方持锁期间从 pg_stat_activity 确认两条领取查询都在等待投递行锁，释放锁后核对两份回执、一个有效项、一项过期及唯一徽章 |
| `TestPostgreSQLInboxClaimReplay` | 截止时间落在两笔提交之间、响应丢失、首笔或后续事务回滚。只向原收件人返回已提交事实，已撤回的活动不返回回执 |
| `TestPostgreSQLDispatchResumeExhausted` | 真实批处理连续失败至耗尽，须重新确认，断言游标、评估时间、投递上限、过期租约和去重 |
| `TestPostgreSQLInboxCrashRecovery` | 真实子进程在第二批事务中退出。父进程检查已提交边界、模拟租约超时、调用队列回收入口、验证旧租约失效，再接管任务并重放 |
| `TestPostgreSQLInboxForumLoad` | 另设 `YOURTJ_INBOX_STRESS=1`。专用 schema 中按场景生成账户和可见帖子，投递与前台查询共用连接池，检查每个活动的总数、独立用户数和去重键数，并核对领取记录及实际徽章 |

运行命令（按上表启用需要的依赖）。

```sh
go test ./app/models/forum/taskQueue -count=1 -run TestInboxDispatchRotation
go test ./app/http/routes -count=1 -v -timeout=3m -run '^TestInbox(CrossSession|BrowserAndDart)$'
go test ./app/service/inboxmailservice -count=1 -v -timeout=5m -run '^TestPostgreSQL(Inbox(CrashRecovery|ForumLoad|CrossSession|ClaimReplay|RewardUnlink)|DispatchResumeExhausted)$'
```

## 2026-12-13 本地结果

Windows amd64，i9-13980HX，32 个逻辑处理器，16 GiB 内存。Go 1.26.12，PostgreSQL 16.16，Node 26.15.0，Chromium，Dart 3.12.2。每批最多 500 人，每次取得任务最多处理 4 批。计时从启动投递和前台读负载到两者结束，不含建表、造数和事后校验。

单个前台客户端每 5 ms 尝试一次串行回环 HTTP 读取，慢请求期间合并计时信号。每次读取查询 20 个主题的可见性及首帖、作者状态和站内信提示。耗时包括读取响应体，p95 按样本排序取第 ⌈0.95 × N⌉ 个。服务端查询超时 2 秒返回 504，客户端限时 3 秒。任何 HTTP 失败、无样本或前台 p95 达到 1 秒即测试失败。等待次数是整个数据库池的 WaitCount 增量，包含投递和领奖。

| 场景 | 轮次 | 总耗时（秒） | 前台次数 | 前台 p95 / 最大（毫秒） | 池等待 | 领奖 p95（毫秒） |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 2 × 10,000，8 连接 | 1 | 1.320 | 132 | 15.17 / 367.86 | 713 | 93.58 |
| 同上 | 2 | 1.327 | 141 | 12.27 / 373.78 | 709 | 83.30 |
| 同上 | 3 | 1.218 | 122 | 20.73 / 392.82 | 726 | 58.51 |
| 1 × 100,000，2 连接 | 1 | 11.356 | 2,194 | 2.35 / 385.06 | 0 | — |
| 同上 | 2 | 11.063 | 2,144 | 2.63 / 328.50 | 0 | — |
| 同上 | 3 | 9.794 | 1,866 | 2.55 / 432.61 | 0 | — |

- 六组的 HTTP 失败、504 和重复投递均为 0。双活动各轮由 12 个并发执行者对 64 封信各调用 4 次 ClaimAll。每轮 256 次服务调用最终恰好生成 64 条领取记录和 64 枚徽章，独立用户均为 64。
- 子进程写入第 300 行后中断，首批 200 行可见。未提交部分回滚，恢复后 451 人各一封，旧租约写入 0。
- 浏览器和 Dart 双向读写均通过。抑制弹窗后对端仍显示未读，标为已读后对端再查同步。两个 claim-all 到达处理器前互相等待，均返回部分领取，一份已发放、一份已过期，数据库只有一次实际发奖。跨用户读、改、领与越权后台操作成功 0 次。
- 390 × 844 深色 Chromium 中，未知块显示本地化占位，正文正常，无横向溢出。Dart 保留 Markdown、识别未知块和过期状态。两个客户端都检查原始未知块内容没有下发。

## 适用限制

`Partial`  浏览器使用正式正文组件和共享解码器，Dart VM 使用移动端正式数据模型，两侧均由测试代码发 HTTP 请求。完整信箱和弹窗交互、原生设备布局与系统通知仍需随 #780、#782 对应页面验收。并发 HTTP 用例通过请求屏障验证同一入口，SQLite 写入串行化，数据库并发另由 PostgreSQL 服务用例覆盖。

前台负载是使用正式查询的本地 HTTP 适配器，只测共享连接池中的查询竞争。未经过生产网关、完整页面渲染、跨机网络或实际奖励渠道。单机数据不能推算线上吞吐上限或服务承诺。
