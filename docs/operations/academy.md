# 课程与附件的离线迁移和回退

> Doc type: operations tutorial
>
> Status: Active
>
> Owner: Platform maintainers

`Current` 适用于主库已使用 PostgreSQL 的实例。历史文件库和 JCourse 存档只用于离线读取。Web、后台任务和常规备份统一使用 PostgreSQL。用户行为见[课程与课评](../product/courses-and-scheduling.md)，表与版本见[检索契约](../architecture/contracts-and-data.md#course-catalog-keyword-retrieval)。

## 隔离数据库

1. 保存只读的主库一致性转储、文件库的一致性快照、原始课程存档及各自的摘要和时间。复制前停止旧附件写入或用数据库在线备份接口。禁止直接复制写入中的文件。不同来源的快照时间可能有差异，核对快照间的新增上传和引用。
2. 在无外网的 PostgreSQL 16+ 实例恢复转储，保留一个未修改的模板。从模板创建独立副本，只给迁移角色访问该副本的权限。数据库含真实账号、消息、凭据、回调和待执行任务。禁止启动 HTTP 服务、定时任务或队列。使用新密钥和单独工作目录，关闭外部集成。应用配置 `[db.default].url` 和 libpq 的 `PGHOST`、`PGPORT`、`PGUSER`、`PGDATABASE` 必须指向同一副本。核对数据库名、实例、当前用户和 `public` schema。
3. 测试使用另一个可销毁的实例。在线端点测试只导入允许公开的课程事实，替换用户、课评文本、令牌和所有任务。不要把备份、日志、凭据或请求数据放进 Git、工单和 CI。

## 导入与核对

在隔离工作目录设置绝对路径变量 `HUB`、`REPO`、`FILES`、`ARCHIVE`，用 `REFERENCE` 指定原导入的 `course_source_ref.source`。安装 Python 3 和 psycopg2。设置 `db.migration = "on"`。先建表，再导入证据，最后生成历史目标。空实例可以跳过没有历史来源的步骤。

```sh
set -eu
umask 077
"$HUB" migrate
python3 "$REPO/deploy/offline/import_legacy_files.py" "$FILES" --target "$PGDATABASE"
python3 "$REPO/deploy/offline/import_legacy_files.py" "$FILES" --target "$PGDATABASE" --verify-only
python3 "$REPO/deploy/offline/import_academy_evidence.py" "$ARCHIVE" --target "$PGDATABASE" --reference "$REFERENCE"
"$HUB" academy-rebuild
```

- [附件转换器](../../deploy/offline/import_legacy_files.py) 校验快照完整性、ID、元数据、时间、内容摘要和序列。拒绝未合并的日志及内容冲突。对象存储可能只有元数据，必须在独立授权的只读环境核验对象可读性。保留原件直至校验完成。复制数据库不会复制桶中对象。
- [证据转换器](../../deploy/offline/import_academy_evidence.py) 校验来源 ID、时间、评分及可见正文摘要，保存身份依据。原始评分 0 按未评分核对。原始隐藏但当前可见的评价会中止导入。保留当前审核和删除状态。无课名的任课行跳过，缺失评价所属课名则中止。`academy-rebuild` 在已有历史导入而缺少原始证据时停止。逐类检查冲突和待核数据，不要用课名相似度补齐。
- 核对以下查询。第一项应为零。第二项按原因核对自动归属、历史参考和待核。最后核对每个活动批次的教学班数与源记录数，比较重放前后的评价目标、统计、旧入口和权限。

```sql
SELECT count(*) FROM course_review r
LEFT JOIN academy_review_target t ON t.review_id=r.id WHERE t.review_id IS NULL;
SELECT scope,reason,count(*) FROM academy_review_target GROUP BY 1,2 ORDER BY 1,2;
SELECT b.audience,b.calendar_id,b.id,b.row_count,count(v.section_id)
FROM academy_batch b LEFT JOIN academy_section_version v ON v.batch_id=b.id
WHERE b.active GROUP BY b.id ORDER BY b.audience,b.calendar_id;
```

## 主库尚未完成转换时

保留旧版本及配套备份脚本。主站仍配置独立的 `[db.file]` 时，新脚本拒绝只备份主库，默认 dev 同步在停止容器之前中止。先在**独立部署目录和独立数据库集群**用上述流程准备完整副本，用新配置验证附件可读性、原始证据、归属统计与回退。不能仅删除配置项来跳过转换。未经正式切换和最终增量核对，禁止将本分支合入自动部署流程或替换主机上的常规备份脚本。逻辑转储排除临时验证码和限流窗口，物理备份仍包含完整数据库。

## 发布一个学期和回退

管理端按受众与学期同步。离线本科回放要求按页号递增的 JSON 文件，每页含 `pageNum_`、`pageSize_`（200）、业务码及 `data.total_`、`data.list`。使用补零文件名，保留课程与任课字段，剔除 Cookie、请求头和用户信息。先核对校历、总数、页边界、教师名单及异常增删。抓取中断保留原批次。重复数据应复用同一个批次。

```sh
"$HUB" academy-replay "$CALENDAR" "$PAGES"/*.json
"$HUB" academy-rollback "$EXPECTED_ACTIVE_BATCH" "$PRIOR_BATCH"
```

回退要求预期活动批次仍有效，目标有同范围的完整排课归档。未完成的抓取仍隔离在暂存区。最近一次抓取失败时，只有完整性与活动批次指纹都通过校验的快照可以物化。运行中的其他同步仍阻止物化。事务恢复该学期的公开排课数据、物化兼容卡片并递增版本。归档中的余量只表示快照时点，重新同步才能更新。评价、审核、收藏、个人方案和其他学期独立保留。禁止在有新写入的实例直接覆盖整库。演练回退后按同一命令交换两个批次，复查评价目标与权限。正式切换前必须用停写后的最终增量复核并单独批准。

## 进程与容量验证

单机 `serve` 使用 `runtime.role = "all"`。拆分时先完成迁移，保持同一程序版本和主库。Web 用 `serve`，后台单独用 `worker`。专用 PostgreSQL 连接持有后台锁。检查第二个 worker 拒绝启动、失去锁连接后退出及重启恢复。配置示例适用于 Web 副本。

```toml
[runtime]
role = "web"
sharedState = true
loginKeyFile = "/run/secrets/login.pem"

[academy]
enabled = true
scopedWrites = true
related = true
```

各节点使用一致配置并重启生效。`related = false` 只关闭关联导航。`scopedWrites = false` 拒绝指定目标的写评（409），保留旧版按班写评。`enabled = false` 同时关闭比较、分组读评（503）、指定目标写评和本地索引。回退前先恢复旧检索索引并切回兼容客户端。已打开的新版写评表单遇到错误时保留草稿，不能悄悄改成旧版提交。

专用 worker 要求共享状态和有效签名密钥。后台持锁进程失去连接时会以非零状态退出。各 Web 节点负责写出本机推荐事件和浏览队列，根据后台心跳与排序参数恢复推荐。后台负责排序、汇总和分批清除过期状态。通知断线时重新建立监听并清除主题和配置缓存。

共享模式下，邮件重发配额、TOTP 失败窗口和主题未读进度使用 `shared_kv`。切换前安排存量本地限额的过渡期，本地 Badger 的未读标记不会自动迁移。校园授权临时态按[校园操作说明](campus.md)处理。`shared_flow`、`shared_kv`、`shared_feed_session`、验证码和请求限流数据均从逻辑备份及开发环境快照排除。物理备份仍按原策略保护。

启用共享状态时，各节点在鉴权时从主库读取账号状态、令牌版本、角色与权限。公开名片缓存不能用于授权。跨节点授予或撤销权限、撤销会话后，使用同一登录态在两端复测。单进程模式仍有本地缓存，在另一个进程运行管理命令后需等待缓存过期或重启。

Web 共享只读 PKCS#8 登录私钥、会话签名密钥与相同站点配置。配置专用连接预算及共享导入、导出暂存空间。私有桶沿用[内网端点和授权代理](object-storage.md)。多机分流前验证跨节点登录、验证码单次消费、限流、消息补读、通知断线、写评后跨节点可见、隐藏后立即不可读。预热失败的节点不接流量。单机故障演练和多机网络实测分开记录。

在隔离实例回放目录、班级、课评、排课、简报、搜索、登录与发帖。每档持续覆盖同步、重建和突发流量。分别记录状态码、业务失败、拒绝、延迟分位数、数据库锁等待和内存峰值。明确压测身份数及测试限额。发现误归属、越权、历史样本漂移或不可接受的写入延迟时停止放量，摘除异常节点，先排查数据库版本与索引。
