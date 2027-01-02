# Object storage

> Doc type: operations
>
> Status: Active
>
> Owner: Platform maintainers
>
> Last verified: 2026-11-26

## 概述

头像框资源由站点管理员在 `/admin/decorations` 上传，沿用当前 local BLOB 或 S3 provider，
保存定义后通过论坛同源 `/static/decorations/<uuid>.png|webp` 提供。即使配置了
`publicUrlPrefix`，头像框仍由论坛应用下行，以保持已发布客户端接受的 URL 形状；
需计入应用服务器带宽。未保存的预览资源 24 小时后清理；更换定义引用时旧资源进入清理队列。
随机文件名不可覆盖，同名更新会被长缓存保留旧字节。

附件元数据统一存于主库 `file_data`，本地字节使用 PostgreSQL `bytea`。旧附件须先按[离线迁移流程](academy.md)导入。在管理端（设置 → 存储设置）配置
S3 兼容对象存储（MinIO / Tencent COS / Alibaba OSS / Cloudflare R2）后，**帖子图片**改为
浏览器直传对象存储：浏览器向服务端请求一份短时效的 POST 策略，直接把文件上传到 bucket，
再由服务端校验并发布。本地存储提供方（`provider = "local"`）保持服务端代理的 multipart
上传（`POST /file/img-upload`），行为不变。

配置形状（`pageConfig.StorageSettings`，管理端存储设置页维护，securestore 加密落库）：

| 字段 | 说明 |
|---|---|
| `provider` | `local` / `s3` |
| `endpoint` | 对象存储端点，可带 `https://`；服务端剥离 scheme 并据此推导 TLS（或由 secure 开关决定） |
| `bucket` | bucket 名称 |
| `region` | 区域（Alibaba OSS / Tencent COS 必须显式设置） |
| `bucketLookup` | `auto` / `dns` / `path`；OSS/COS（2024-01-01 后创建的 bucket）仅支持 `dns`（virtual-hosted），MinIO/R2 可用 `auto`/`path` |
| `secure` | 是否使用 TLS |
| `publicUrlPrefix` | 可选公开 URL 前缀（CDN 直读）；未配置时论坛通过 `/file/img/*` 代理读取 |
| `internalEndpoint` | 可选内网端点，仅 `s3` 模式使用；配置后服务端数据面操作经内网端点访问，浏览器直传仍走公开 `endpoint`。为空或与 `endpoint` 同主机时行为不变，详见「内网 Endpoint（可选）」 |
| `forceProxyUpload` | 运维开关，默认 `false`；仅 `s3` 模式有效。开启后 `init` 恒回 `mode: proxy`，帖子图片改走服务端代理上传（服务端仍写入同一 bucket），详见「强制服务端代理上传（运维开关）」 |

### Image read authorization and cache policy

`Current` The proxy supports single byte ranges and public ETags. It ignores multipart ranges, streams S3 bodies with the request context and admits at most 32 concurrent bodies per process. Saturation returns 503 with `Retry-After`. A missing remote key can fall back to verified legacy content in PostgreSQL. Transport failures do not trigger this fallback.

`/file/img/*` resolves variants to their original file and checks content references.
An active content reference permits public reads. An upload ownership record alone does not:
unreferenced tracked uploads are readable only by their uploader with a valid session. Both multipart
uploads and direct-upload completion register ownership before returning success. Pending
content keeps the existing author/reviewer preview rules; recovering or purged content stays
inaccessible even to its uploader. Files without any usage record retain legacy public access.
Read-reference query failures deny access rather than falling back to legacy behavior.

Public inline image responses carry a deterministic `ETag` derived from stored file metadata
and honor `If-None-Match` with `304 Not Modified` before reading storage bytes. Active avatars,
active stickers and sticker market assets under `stickers/market/` ([0115](../decisions/0115-sticker-market-subscriptions.md))
use `public, max-age=86400` because new uploads allocate new filenames; a withdrawn avatar or
sticker may remain in a fresh browser or shared cache for up to that lifetime. Other public images
(published post/topic/chat/cover and legacy untracked files) use `public, max-age=300` so
withdrawals bound cached reuse to five minutes while avoiding repeat transfers within a reading
session. In both tiers, if every active public reference has an expiry, `200` and `304` responses cap
`max-age` at the seconds remaining until the latest expiry, rounded down, and require revalidation
once stale. Pending, withdrawn and ownership records cannot extend this window. An expired final
reference cannot validate an old `ETag`. Restricted previews, denials, errors and non-image attachment downloads keep
`private, no-store` / `no-store` without `ETag`. Changing these headers cannot revoke copies
already cached under an earlier longer policy; the reverse proxy must preserve these headers.
The static and page gzip middleware excludes already-compressed image and font extensions, so those
responses carry no `Vary: Accept-Encoding`.
This policy governs the application read route. A public bucket or `publicUrlPrefix` that bypasses
it needs its own access controls. Referer filtering is not an authorization mechanism and is not
implemented by this route.

`Current`: ready uploads that never enter a content reference stay uploader-only and are removed by a
daily job after `OrphanUploadTTL` (7 days) together with their image variants. The job locks the
ownership row and re-checks references, then marks it `RECLAIMING` before deleting bytes. Content and
references commit in one transaction under the same lock: publication either preserves the upload or
fails before saving content. A successful delete leaves a `PURGED` ownership tombstone to reject late
references; failed storage deletion stays `RECLAIMING` for retry, and lookup errors preserve bytes. Chat image/
voice messages and profile covers register their own `ACTIVE` references, so they are publicly readable
and never reclaimed (chat media has no recall path; re-saving an unchanged cover keeps its reference),
and historical ones get those references once from app data migration v37 before the job can see them.
The migration also repairs missing references for tracked uploads in topic galleries, post bodies and
retained revisions; private/deleted content does not gain public access. Inline image writers recognize
the configured `publicUrlPrefix` as well as `/file/img/`, so published CDN images remain protected;
files without any usage row keep legacy public reads. Only uploads that never
completed are subject to the 2-hour rule below.

### 内网 Endpoint（可选）

`internalEndpoint` 为可选设置，仅 S3 提供方（`provider = "s3"`）使用；本地提供方与
`publicUrlPrefix` 相同，存储但忽略该字段。配置后服务端会建立两个 minio 客户端（公开
端点 + 内网端点），按流量路径分流：

| 流量路径 | 使用端点 |
|---|---|
| 服务端数据面：Save/Get/GetRange/Delete/Exists/VerifyUpload、测试连接的 bucket 检查（即 `/file/img/*` 代理读取、直传 complete 的 `StatObject` 校验与声明大小约束的快照 Range 读取、abort/超时清理删除、文件迁移任务） | `internalEndpoint` |
| 浏览器直传：`init` 返回的预签名 POST URL（PresignUpload） | 始终为公开 `endpoint`（浏览器必须能直达） |
| `internalEndpoint` 为空，或其规范化主机与 `endpoint` 相同 | 仅公开端点单客户端，行为与现状一致 |

**Alibaba OSS 示例**：bucket `yourtj-media` 位于 ap-northeast-2（首尔），公开端点为
`https://oss-ap-northeast-2.aliyuncs.com`，内网端点为
`https://oss-ap-northeast-2-internal.aliyuncs.com`；`region` 必须与 bucket 所在地一致
（ap-northeast-2）。

**前提条件**：内网端点仅在同一阿里云账号、同一地域的 VPC 内可达——内网 DNS 只在该
VPC 内解析（解析结果形如 `100.100.2.136` / `100.100.2.138` 等 100.100.x/100.99.x
私网地址）。论坛容器必须与 bucket 同账号同地域部署且能连通内网端点；公网开发机等
无法解析的环境必须保持该字段为空。

**注意**：
- 浏览器直传的预签名 POST URL 仍指向公开 `endpoint`，bucket 的 CORS 配置依旧必需
  （见「Bucket CORS」）。
- 值可带 scheme（如 `https://`），scheme 优先于共享的 `secure` 开关（与 `endpoint`
  的处理方式一致）。
- 该用法仅适用于 Alibaba OSS 等提供同地域内网端点形态的厂商；MinIO / Tencent COS /
  Cloudflare R2 / 自建 S3 兼容存储没有对应用法，保持为空即可。

### 强制服务端代理上传（运维开关）

`forceProxyUpload`（管理端：设置 → 存储设置 →「强制服务端代理上传」）用于浏览器直传出现故障时的
临时兜底，**不切换存储提供方**：

- 开启后 `POST /file/img-upload/init` 在 `s3` 模式下也返回 `mode: proxy`，Web 端随即改走
  `POST /file/img-upload`；服务端经 `Provider.Save` 把文件写入同一 bucket（配置了
  `internalEndpoint` 时经内网端点），随后生成变体。已有图片、读取路径与 `publicUrlPrefix` 均不变。
- **不要用把 `provider` 切回 `local` 的方式代替**：本地提供方只从数据库 BLOB 读取，存量 S3
  对象会全部 404。
- 生效方式：保存后清除存储设置缓存，`storageservice.Current()` 按新配置判断，无需重启。
- 移动端（Flutter）本来就只使用 `POST /file/img-upload`，不受该开关影响。

**取舍与上线检查**：

- 上传字节全部经过应用服务器：上行带宽与 CPU 增加；处理时整份文件被 `io.ReadAll`
  读入内存（上限为发布设置的图片大小上限），并发上传会放大内存占用，小规格实例需留意。
- 反向代理（openresty/nginx）的 `client_max_body_size` 必须 **不小于** 图片上传上限（加上
  multipart 开销），否则大图会在到达论坛前被 413 拒绝。
- 限流与每日额度沿用 `RateLimitUpload` 与发布设置，校验口径与直传 complete 一致。
- 直传故障排除后应关闭开关，恢复浏览器直传以节省服务器带宽。

## 帖子图片直传流程

1. 浏览器 `POST /file/img-upload/init`（JWT + 可写账号校验 + 上传限流），携带
   `{ filename, contentType, size }`；此时只有声明信息，服务端先按发布设置做扩展名白名单、
   声明 MIME 与扩展名的一致性以及大小上限校验，真实类型留到 complete 阶段以文件头为准。
2. 响应 `mode`：
   - `proxy`（本地提供方）——浏览器继续走既有 multipart `POST /file/img-upload`；
   - `direct`（S3 提供方）——响应携带短时效的预签名 POST 策略（`upload.url` +
     `upload.fields`）与待发布对象名 `name`。
3. `direct` 模式下浏览器把 `upload.fields` 与文件组装成 FormData，`POST` 到 `upload.url`
   （bucket 端点），随后 `POST /file/img-upload/complete`（`{ name }`）请求发布。
4. 服务端确认归属与声明大小后，读取最多声明大小加一字节的对象快照，并核对实际字节数。
   类型校验只读取该快照的有界头部。所有成功路径都将同一份已校验字节写入新的 UUID key，
   不再发布客户端可写的临时 key；扩展名跟随真实类型，同类型的 `.jpeg` 等别名保留。
   写副本前预留 `copying` 行，再以现有事务将原 `pending` 行改为 `cleanup`、副本改为 `ready`。
   原 key 的预签名凭证重放不能改变已发布内容。一个原上传只发布一个副本；
   发布事务在副本记录原临时名，上传者使用原临时名或返回的最终名重复 complete 均可恢复
   同一结果，包括首次响应丢失或原临时行已清理的情况。此映射仅用于 complete，不作为图片
   读取别名；最终副本删除后不能再恢复。存量 ready 行不补建原临时名映射。
   原 key 保留清理记录至两小时清理窗口；失败副本同样有清理记录。图片校验的稳定错误码保持
   `upload.image.empty`、`upload.image.unsupported`、`upload.image.invalidContent` 和
   `upload.extension.unsupported`。
   快照长度不符与其他无效对象一致，立即尝试先删除对象、再删除待发布行；对象删除失败时
   保留元数据供清理任务重试。暂时的读取错误不判定对象无效，保留待发布对象供 complete 重试。
5. 发布成功后返回最终公开 `url`、存储对象名 `filename`（始终与 init 的临时 `name` 不同，不是调用方原始文件名）与字节 `size`；失败或取消时浏览器
   `POST /file/img-upload/abort`（`{ name }`）删除待发布对象。

### Feed 图像元数据与变体

`Current`：图片保存后，服务端记录显示方向的 `width` / `height`。JPEG 的 EXIF Orientation
1–8（包括镜像）在缩放前应用到像素读取；方向 5–8 对调元数据宽高。缺失、损坏或非法的方向
标签按原始像素方向处理。静态 JPEG、PNG、BMP 在显示宽度
超过 320、640、1280 像素时按比例生成对应宽度的 JPEG 或 PNG 变体；超过 2500 万像素的图像
只记录尺寸（JPEG 仍按 EXIF 对调宽高），不做完整解码。GIF、WebP 保留原文件和 intrinsic 尺寸，不生成变体，以避免改写动图
或不支持的编码。

原图保存上传时的完整字节，包括原有 EXIF（可能含拍摄位置等隐私信息）；上传服务不承诺剥离
原图 EXIF。JPEG 变体的旋转／镜像已写入像素，重编码后不携带原图 EXIF，不依赖方向标签显示。
原图直链的正确方向依赖查看器读取 EXIF；只支持原始像素的查看器可能显示不同方向。此处理仅作用
于新上传，旧文件的已存尺寸和变体不会自动重建。

本地代理上传直接处理已接收的请求字节。对象存储直传在 complete 发布不可由原上传凭证覆盖的副本后读取副本一次以生成
变体；这次读取只发生在上传发布时，不进入 feed GET。原图记录保存变体文件名与尺寸，变体作为
独立 `file_data` 对象存储，并在原图物理删除时一并删除。代理下载变体时按原图引用状态授权；
配置 `publicUrlPrefix` 时原图和变体都使用同一 CDN 前缀。

`TopicPayload.imageMetadata` 仅在服务端有 intrinsic 尺寸时出现。旧文件、外部 CDN 图片和旧的
离线缓存仍可沿用原 URL；缺少 metadata 或 variants 时，客户端用原图与默认比例回退，不会要求
先下载图片来探测比例。

**未完成上传的清理**：超过 2 小时仍未 complete 的待发布对象由服务端清理任务移除
（abort 失败可忽略，清理任务兜底）。`upload_owner` 归属记录同时用于回收仲裁；内容删除后的
可见性与物理清理仍以内容引用为准；但它另外决定孤儿上传的两个行为：
上传后从未进入任何内容引用的文件只对上传者本人可读（`Cache-Control: private, no-store`），
并在上传 7 天后由每日清理任务回收文件及变体（`OrphanUploadTTL`）。回收与引用登记锁定同一归属行，
内容和引用在同一事务提交；回收先取得锁时，迟到的发布会回滚，需要重新上传附件。
回收完成后保留 `PURGED` 归属墓碑，存储删除失败则保留 `RECLAIMING` 供重试；没有
`upload_owner` 行的历史数据保持公开可读，避免老帖图片 404（[决策 0108](../decisions/0108-unreferenced-upload-read-and-reclamation.md)）。

## Bucket CORS

浏览器直传要求 bucket 允许来自论坛源站的 `POST` 请求。`AllowedOrigins` 必须填写**论坛的
精确公开源**（含 scheme 与端口），不要使用通配符：

```json
[
  {
    "AllowedOrigins": ["https://forum.example.com"],
    "AllowedMethods": ["POST"],
    "AllowedHeaders": ["*"],
    "ExposeHeaders": ["ETag"],
    "MaxAgeSeconds": 3600
  }
]
```

## 最小权限

- bucket 保持**私有**；未配置 `publicUrlPrefix` 时读取也走论坛代理（`/file/img/*`）。
- 应用凭据（accessKey/secretKey）只授予配置 bucket 所需的对象操作（如 `s3:PutObject`、
  `s3:GetObject`、`s3:DeleteObject`、`s3:ListBucket`），不授予跨 bucket 或管理权限。
- **任何密钥都不会下发到浏览器**：浏览器只拿到短时效、限定对象与大小的预签名 POST 策略，
  服务端凭据仅存于服务端（securestore 加密落库，管理端不回显）。

## 残余风险与语义

- **完成时带宽与内存**：complete 处理待发布对象时完整读取一次受上传大小上限约束的快照，并将它写入
  新对象。这会增加服务端带宽和并发内存成本；校验与发布共用这份快照，避免两次读取之间
  对象变化。已成功 complete 的恢复请求不重读原对象。后续已发布图片的读取方式保持不变。
- **每日上传额度包含 pending 行**：`init` 即创建 pending 行，`CountDailyUploads`
  按 `user_id × created_at` 计数，排除内部 `copying` 和 `cleanup` 行。待发布行在回滚、abort
  或超时清理删除前计入当日额度；成功副本沿用原创建时间，不重复计入额度。
- **改名对象有持久清理记录**：写副本前预留 `copying` 行，发布后保留原名的 `cleanup`
  行直到两小时清理窗口，避免仍有效的预签名 POST 迟到写回旧 key 后失去清理记录。元数据发布失败的副本与旧对象删除失败都由现有两小时清理任务重试；
  清理只扫描 pending/copying/cleanup，ready 成功对象不在候选中。内部 copying/cleanup
  行不重复计入用户上传额度，成功副本沿用原上传的创建时间。见
  [决策 0113](../decisions/0113-upload-header-authority.md)。
  回滚到不识别 copying/cleanup 状态的旧二进制时，这两类记录暂停自动清理；恢复支持版本后继续回收，
  不应手动把它们改为 ready。已发布图片的读取不受影响。
- **发布与归属记录非事务**：`complete` 的 `PublishRenamedFileMetadata` 与控制器里的 `AddUploadOwner`
  是两次独立写，崩溃窗口可能产生「已 ready 但无 owner 记录」的行（对象可读但归属审计
  缺失）；概率极低，归属记录失败时服务端会同时删除对象与元数据行作为回滚。

### Managed badge artwork

SiteManager badge uploads use `/api/admin/badge-asset` and immutable
`/static/badges/normalized/<uuid>.<ext>` URLs. They share the decoration asset storage and reference
cleanup flow, with `badge_asset` usage rows and 24-hour unsaved-preview expiry. Existing
embedded badge URLs and external links keep their previous behavior. SVG uploads are converted
to PNG in-process by the embedded WebAssembly renderer; no external SVG renderer is required.
Regular user uploads continue to reject SVG. Badge PNG/WebP/SVG inputs are optically
normalized to transparent PNG; GIF is re-encoded with one animation-wide viewport, preserving
frame timing and loop count. Avatar-frame GIFs retain their original bytes. Legacy badge URLs
remain valid and retain their existing framing; their cached bytes are never overwritten.
