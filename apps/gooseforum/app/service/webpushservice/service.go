// Package webpushservice 实现服务端事件驱动的 Web Push 发送通道（issue #444
// 第二通道）：通知行（event_notification）创建成功后入 taskQueue outbox，
// 专用 worker 异步向该用户全部浏览器订阅发送系统推送。页面完全关闭也能收到；
// 推送是站内通知红点的 best-effort 外投，失败绝不影响通知落库与业务请求。
package webpushservice

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"strings"
	"time"

	webpush "github.com/SherClockHolmes/webpush-go"
	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/preferences"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pushSubscription"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pushpolicy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/urlconfig"
	"gorm.io/gorm"
)

// TaskTypePush 是 webpush outbox 任务族常量。任务行的行级身份由 task_json /
// dedup_key 承载，Type 只用于按族隔离领取与清理。
const TaskTypePush = "webpush."

// pushHTTPClient 是发送用 HTTP 客户端：推送服务为第三方外部 I/O，必须带
// 超时与连接复用。Dial 阶段执行解析后校验（dialPushService）：即使白名单
// host 的 DNS 被投毒解析到内网/链路本地地址，连接也在建立前被拒绝——
// 存储前静态校验 + 发送前解析后校验的双闸（review P1 SSRF/DNS rebinding）。
var pushHTTPClient = &http.Client{
	Timeout: 10 * time.Second,
	Transport: func() *http.Transport {
		transport := http.DefaultTransport.(*http.Transport).Clone()
		transport.DialContext = dialPushService
		return transport
	}(),
}

// ErrInvalidEndpoint 表示订阅 endpoint 未通过推送服务白名单校验。控制器
// 收到后按业务参数错误返回，不向客户端暴露白名单细节。
var ErrInvalidEndpoint = errors.New("webpush: invalid push endpoint")

// allowedPushServiceHosts 是订阅 endpoint 的合法推送服务白名单。浏览器的
// PushManager 只会签发其厂商推送服务的 endpoint（FCM / Mozilla autopush /
// Apple Web Push），因此把服务端出站目标锁死在这几个公网域名：未知 host
// （localhost、内网/链路本地、攻击者自建域名、IP 字面量）一律拒绝，从根上
// 消除存储型 SSRF（review P1）。
var allowedPushServiceHosts = []string{
	"fcm.googleapis.com",                // Chrome / Edge / Chromium (FCM)
	"android.googleapis.com",            // 旧版 GCM endpoint
	"updates.push.services.mozilla.com", // Firefox autopush
	"web.push.apple.com",                // Safari / WebKit
}

// ValidateEndpoint 校验订阅 endpoint：必须 https、无 userinfo、host 命中推送
// 服务白名单（IP 字面量一律拒绝——浏览器不会产生 IP endpoint，字面量是探测
// 信号）。存储前（SubscribePush）与发送前（RunPushTask）都调用。
func ValidateEndpoint(endpoint string) error {
	parsed, err := url.Parse(endpoint)
	if err != nil || parsed.Scheme != "https" || parsed.Host == "" || parsed.User != nil {
		return ErrInvalidEndpoint
	}
	host := strings.ToLower(strings.TrimSuffix(parsed.Hostname(), "."))
	if host == "" {
		return ErrInvalidEndpoint
	}
	if _, err := netip.ParseAddr(host); err == nil {
		return ErrInvalidEndpoint
	}
	for _, allowed := range allowedPushServiceHosts {
		if host == allowed || strings.HasSuffix(host, "."+allowed) {
			return nil
		}
	}
	return ErrInvalidEndpoint
}

// dialPushService 在 TCP 拨号前解析 host 并校验全部解析结果均为公网单播地址
// （非私网/回环/链路本地/未指定），防止白名单 host 被解析到内网地址时的
// DNS rebinding（review P1；与 agentservice webhook 发送侧同款校验）。
func dialPushService(ctx context.Context, network, addr string) (net.Conn, error) {
	host, _, err := net.SplitHostPort(addr)
	if err != nil {
		return nil, err
	}
	ips, err := net.DefaultResolver.LookupNetIP(ctx, "ip", host)
	if err != nil {
		return nil, fmt.Errorf("webpush: resolve %q failed: %w", host, err)
	}
	if len(ips) == 0 {
		return nil, fmt.Errorf("webpush: resolve %q returned no addresses", host)
	}
	for _, ip := range ips {
		if !ip.IsGlobalUnicast() || ip.IsPrivate() || ip.IsLoopback() ||
			ip.IsLinkLocalUnicast() || ip.IsUnspecified() {
			return nil, fmt.Errorf("webpush: refuse dial to non-public address %s (host %q)", ip, host)
		}
	}
	dialer := &net.Dialer{Timeout: 10 * time.Second}
	return dialer.DialContext(ctx, network, addr)
}

// VAPID 密钥解码后的字节长度：私钥 32B、公钥 65B（P-256 未压缩点）。
const (
	vapidPrivateKeyLen = 32
	vapidPublicKeyLen  = 65
)

// VapidConfig 是本实例的 VAPID 密钥配置（[webpush] 段，ADR-006 config 治理）。
// 密钥按实例配置：dev 不配密钥 ⇒ 通道关闭；dev 从 main 快照同步的
// task_queue/push_subscriptions 数据也绝不会外发（worker 无密钥即 no-op）。
type VapidConfig struct {
	PublicKey  string
	PrivateKey string
}

// LoadVapidConfig 读取 [webpush] 配置段。
func LoadVapidConfig() VapidConfig {
	return VapidConfig{
		PublicKey:  strings.TrimSpace(preferences.GetString("webpush.vapid_public_key", "")),
		PrivateKey: strings.TrimSpace(preferences.GetString("webpush.vapid_private_key", "")),
	}
}

// Enabled 返回实例是否启用推送：公钥可解码为 65B P-256 点且私钥可解码为
// 32B 时启用。格式不符视为未配置（fail-closed）。
func (c VapidConfig) Enabled() bool {
	if c.PublicKey == "" || c.PrivateKey == "" {
		return false
	}
	pub, err := base64.RawURLEncoding.DecodeString(c.PublicKey)
	if err != nil || len(pub) != vapidPublicKeyLen {
		return false
	}
	priv, err := base64.RawURLEncoding.DecodeString(c.PrivateKey)
	return err == nil && len(priv) == vapidPrivateKeyLen
}

// PublicKeyOrEmpty 返回公钥（供 GET push/config 返回 applicationServerKey）。
// 未配置/格式不符时返回空串。
func PublicKeyOrEmpty() string {
	cfg := LoadVapidConfig()
	if !cfg.Enabled() {
		return ""
	}
	return cfg.PublicKey
}

// LogConfigStatus 在 serve 启动时输出推送通道状态；密钥已配置但格式非法时
// 告警（便于运维发现渲染/粘贴错误），并明确通道被禁用。
func LogConfigStatus() {
	cfg := LoadVapidConfig()
	hasKeys := cfg.PublicKey != "" || cfg.PrivateKey != ""
	if !hasKeys {
		slog.Info("webpush: disabled (no [webpush] VAPID keys configured)")
		return
	}
	if !cfg.Enabled() {
		slog.Warn("webpush: VAPID keys configured but invalid (need 43-char base64url private / 87-char public); channel disabled")
		return
	}
	slog.Info("webpush: enabled")
}

// PushTask 是 outbox 任务负载：定位一条通知行。
type PushTask = pushpolicy.Task

func EnqueueNotification(userId uint64, notificationId uint64) {
	if !LoadVapidConfig().Enabled() {
		pushpolicy.Trace("webpushservice", "server_channel_disabled", PushTask{UserId: userId, NotificationId: notificationId})
		return
	}
	if err := pushpolicy.Enqueue(db.Connect(), TaskTypePush, userId, notificationId, pushpolicy.Notification); err != nil {
		slog.Warn("push enqueue failed", "channel", "webpushservice", "recipientId", userId, "sourceId", notificationId)
	}
}
func EnqueueChatTx(tx *gorm.DB, userId, messageID uint64) error {
	if !LoadVapidConfig().Enabled() {
		return nil
	}
	return pushpolicy.Enqueue(tx, TaskTypePush, userId, messageID, pushpolicy.ChatMessage)
}

// RecoverStaleTasks 启动时回收上次进程遗留的 Running 推送任务（崩溃恢复，
// 与搜索 worker 同款）。
func RecoverStaleTasks() error {
	return taskQueue.RecoverStaleRunning(TaskTypePush, taskQueue.LeaseDuration)
}

// CleanupTerminalTasks 删除指定时间前进入终态（Success/Failed）的推送任务行
// （review P2：通知每条一行 outbox，只置终态不清理会让 task_queue 随通知流量
// 无界增长，放大轮询/备份/迁移成本）。由每日 cron 做有界保留清理。
func CleanupTerminalTasks(before time.Time, limit int) (int64, error) {
	return taskQueue.DeleteTerminalByTypePrefix(TaskTypePush,
		[]int{int(taskQueue.StatusSuccess), int(taskQueue.StatusFailed)}, before, limit)
}

// RunPushTask 是推送 worker 的任务处理函数（backgroundservice.RunWorker 语义）：
// 任务整体按 Success 收尾（attempted 语义，不依赖 taskQueue 重试——部分订阅
// 成功后重试会造成重复投递）；单订阅发送失败仅日志，由站内红点兜底。
func RunPushTask(ctx context.Context, task *taskQueue.Entity) error {
	var payload PushTask
	if err := json.Unmarshal([]byte(task.TaskJson), &payload); err != nil {
		// 负载无法解析属于不可恢复数据错误：Success 收尾避免无限重试。
		slog.Warn("webpush: malformed push task", "taskId", task.Id, "err", err)
		return nil
	}
	_, sourceID := payload.Source()
	if payload.UserId == 0 || sourceID == 0 {
		return nil
	}

	// 实例未启用（dev 快照含 main 任务行时走此分支）：置 Success 防误发，
	// 同时避免任务积压。启动时已打过状态日志，此处静默。
	cfg := LoadVapidConfig()
	if !cfg.Enabled() {
		slog.Debug("webpush: task skipped, channel disabled", "taskId", task.Id)
		return nil
	}

	if ctx.Err() != nil {
		return ctx.Err()
	}
	subs := pushSubscription.ListByUser(payload.UserId)
	if len(subs) == 0 {
		pushpolicy.Trace("webpushservice", "no_device", payload)
		return nil
	}
	notification, chat, resolveErr := pushpolicy.Resolve(payload)
	if resolveErr != nil {
		return resolveErr
	}
	if notification.Id == 0 && chat == nil {
		pushpolicy.Trace("webpushservice", "user_disabled_or_source_unavailable", payload)
		return nil
	}

	throttled, err := pushpolicy.Throttle(task, payload, notification, "webpushservice")
	if err != nil {
		return err
	}
	if throttled {
		return nil
	}

	var sent, deleted int
	for _, sub := range subs {
		if sub == nil || sub.UserId != payload.UserId || sub.Endpoint == "" || sub.P256dh == "" || sub.Auth == "" {
			continue
		}
		owned, err := pushSubscription.IsOwned(sub.Endpoint, payload.UserId)
		if err != nil {
			return err
		}
		if !owned {
			continue
		}
		// 发送前复验 endpoint（review P1 SSRF）：存量或绕过存储校验的非法端点
		// （非 https / 白名单外 host / IP 字面量）按 owner 自愈删除，不发送。
		if err := ValidateEndpoint(sub.Endpoint); err != nil {
			deleted++
			if delErr := pushSubscription.DeleteByEndpoint(sub.Endpoint, payload.UserId); delErr != nil {
				slog.Warn("webpush: delete invalid subscription failed", "endpoint", redactEndpoint(sub.Endpoint), "err", delErr)
			}
			continue
		}
		// 语言是订阅级属性（同一用户的不同浏览器可能用不同界面语言）。
		lang := normalizeLang(sub.Lang)
		content := buildPushContent(notification, lang)
		if chat != nil {
			copy := BuildChatCopy(chat.SenderId, lang)
			content = &pushContent{Title: copy.Title, Body: copy.Body, URL: copy.URL, Icon: pushIconPath, GenericTitle: genericTitle(lang)}
		}
		if content != nil {
			kind, id := payload.Source()
			content.SourceKind = kind
			content.SourceId = id
			content.RecipientId = payload.UserId
			content.Id = id
		}
		if content == nil {
			continue
		}
		opts := &webpush.Options{
			Subscriber:      vapidSubscriber(),
			VAPIDPublicKey:  cfg.PublicKey,
			VAPIDPrivateKey: cfg.PrivateKey,
			TTL:             24 * 60 * 60, // 24h：离线覆盖优先（TTL 0=立即过期）
			AuthScheme:      authSchemeFor(sub.Endpoint),
			HTTPClient:      pushHTTPClient,
		}
		msg, err := json.Marshal(content)
		if err != nil {
			continue
		}
		pushpolicy.Trace("web", "attempted", payload)
		resp, err := webpush.SendNotificationWithContext(ctx, msg, &webpush.Subscription{
			Endpoint: sub.Endpoint,
			Keys:     webpush.Keys{Auth: sub.Auth, P256dh: sub.P256dh},
		}, opts)
		if err != nil {
			slog.Warn("webpush: send failed", "userId", payload.UserId, "endpoint", redactEndpoint(sub.Endpoint), "reason", "transport_failed")
			if ctx.Err() != nil {
				// worker 关闭/租约取消：剩余订阅未发送，把任务留给重试
				// （返回错误使 taskQueue 置 Retrying，下个进程续投，review P2）。
				return ctx.Err()
			}
			continue
		}
		// 读取并关闭响应体（连接复用需要排空）。
		_, _ = io.Copy(io.Discard, resp.Body)
		_ = resp.Body.Close()
		switch {
		case resp.StatusCode >= 200 && resp.StatusCode < 300:
			sent++
			pushpolicy.Trace("web", "provider_accepted", payload)
			if err := pushSubscription.TouchActive(sub.Endpoint, time.Now()); err != nil {
				slog.Warn("webpush: touch subscription failed", "endpoint", redactEndpoint(sub.Endpoint), "err", err)
			}
		case resp.StatusCode == http.StatusNotFound || resp.StatusCode == http.StatusGone:
			// 404/410：订阅在推送服务已失效（含 Chrome 270 天陈旧策略），
			// 从本地删除，停止向死 endpoint 发送。
			deleted++
			pushpolicy.Trace("web", "token_expired", payload)
			if err := pushSubscription.DeleteByEndpoint(sub.Endpoint, payload.UserId); err != nil {
				slog.Warn("webpush: delete stale subscription failed", "endpoint", redactEndpoint(sub.Endpoint), "err", err)
			}
			slog.Info("webpush: subscription removed (endpoint gone)", "userId", payload.UserId)
		default:
			// 401/403（VAPID 配置错误）、429/5xx（限流/服务端）等：记录并跳过。
			// 按设计不做自动重试（避免重复投递），站内红点兜底。
			pushpolicy.Trace("web", "provider_rejected", payload)
			slog.Warn("webpush: unexpected push response", "userId", payload.UserId, "endpoint", redactEndpoint(sub.Endpoint), "status", resp.StatusCode)
		}
	}
	slog.Debug("webpush: task done", "taskId", task.Id, "userId", payload.UserId, "sent", sent, "deleted", deleted)
	return nil
}

// vapidSubscriber 返回 VAPID JWT 的 sub：优先实例 server.url（https），
// 否则退回 mailto 形式（webpush-go 自动补 mailto: 前缀）。
func vapidSubscriber() string {
	serverURL := strings.TrimSpace(preferences.GetString("server.url", ""))
	if strings.HasPrefix(serverURL, "https://") {
		return serverURL
	}
	return "no-reply@localhost"
}

// authSchemeFor 按推送端点域名选择 VAPID 认证 scheme：Chrome 的 FCM 端点
// 使用 WebPush scheme（独立 Crypto-Key 头），Firefox/Apple 走 RFC 8292 的
// vapid scheme。webpush-go 需 ≥2026-04 提交才支持 WebPush。
func authSchemeFor(endpoint string) webpush.AuthScheme {
	if strings.Contains(endpoint, "fcm.googleapis.com") {
		return webpush.WebPush
	}
	return webpush.Vapid
}

// redactEndpoint 把 endpoint 脱敏成 host 前缀，避免完整推送 URL（含订阅
// 标识）进日志。
func redactEndpoint(endpoint string) string {
	trimmed := strings.TrimPrefix(endpoint, "https://")
	trimmed = strings.TrimPrefix(trimmed, "http://")
	if i := strings.IndexByte(trimmed, '/'); i >= 0 {
		trimmed = trimmed[:i]
	}
	if len(trimmed) > 24 {
		trimmed = trimmed[:24]
	}
	return trimmed
}

// pushContent 是下发给 Service Worker 的展示负载。
type pushContent struct {
	Title string `json:"title"`
	Body  string `json:"body"`
	URL   string `json:"url"`
	Icon  string `json:"icon"`
	// GenericTitle 是 SW 复核为 unknown（无法确认当前账号）时替换原始标题的通用
	// 文案：正文一并丢弃，身份不明的浏览器不会展示推送内容。文案仍按订阅语言由
	// 服务端维护，SW 不重复四语种文案（见 resource/static/sw.js）。
	GenericTitle string `json:"genericTitle"`
	// Id 通知行 id：SW 用它生成唯一 notification tag，使多条未读通知在系统
	// 托盘各自呈现而不互相覆盖（review P2）。
	Id          uint64 `json:"id,omitempty"`
	SourceKind  string `json:"sourceKind"`
	SourceId    uint64 `json:"sourceId"`
	RecipientId uint64 `json:"recipientId"`
}

const pushIconPath = "/static/pic/icon_300.webp"

// buildPushContent 按通知类型 × 语言渲染标题/正文/深链。服务端渲染短文案，
// 绝不携带正文预览（内容删除联动后仍可能残留于已入队消息，隐私上不可接受）。
// 返回 nil 表示该类型无可推送文案（未知类型）。
func buildPushContent(notification eventNotification.Entity, lang string) *pushContent {
	eventType := notification.EventType
	if notification.HasDirectMention || notification.Payload.HasDirectMention {
		eventType = eventNotification.EventTypeMention
	}
	if text, ok := appealCopy(lang, notification.Payload.TemplateKey); ok {
		// 申诉结论：通过直达已公开的内容，其余回到内容管理查看说明。
		url := "/settings?tab=content"
		if eventType == eventNotification.EventTypeReviewApproved {
			if topic := topicURL(notification.Payload); topic != "" {
				url = topic
			}
		}
		return &pushContent{Title: truncateTitle(text[0]), Body: text[1], URL: url, Icon: pushIconPath, Id: notification.Id, GenericTitle: genericTitle(lang)}
	}
	body := bodyText(lang, eventType)
	if body == "" {
		return nil
	}

	payload := notification.Payload
	title := ""
	var url string

	// 深链：wiki 页 → ProfileURL；话题类 → 帖子详情（楼层号稳定优先）；
	// 关注 → 用户主页；徽章/其余 → 通知中心。
	switch eventType {
	case eventNotification.EventTypeWikiUpdated:
		url = payload.Extra.ProfileURL
		title = truncateTitle(payload.Title)
	case eventNotification.EventTypeFollow:
		url = urlconfig.User(payload.ActorId)
		if payload.Extra.FollowerName != "" {
			title = truncateTitle(payload.Extra.FollowerName)
		} else {
			title = truncateTitle(actorName(payload))
		}
	case eventNotification.EventTypeComment, eventNotification.EventTypePostReply,
		eventNotification.EventTypeTopicPost, eventNotification.EventTypeMention,
		eventNotification.EventTypeLike, eventNotification.EventTypeRepost,
		eventNotification.EventTypeQuote, eventNotification.EventTypeReviewApproved:
		url = topicURL(payload)
		title = truncateTitle(topicTitle(payload))
	case eventNotification.EventTypeReviewPending:
		url = "/settings?tab=content"
		title = body
	case eventNotification.EventTypeReviewRejected:
		// Rejected candidates are editable in the owner content manager.
		url = "/settings?tab=content"
		title = bodyText(lang, eventNotification.EventTypeReviewRejected)
	case eventNotification.EventTypeSystem:
		title = truncateTitle(payload.Title)
		url = urlconfig.Notifications()
	default:
		url = urlconfig.Notifications()
	}

	if url == "" {
		url = urlconfig.Notifications()
	}
	if title == "" {
		title = genericTitle(lang)
	}

	// Public actors are resolved through persona-aware payload fields.
	switch eventType {
	case eventNotification.EventTypeComment, eventNotification.EventTypePostReply, eventNotification.EventTypeMention, eventNotification.EventTypeLike, eventNotification.EventTypeRepost, eventNotification.EventTypeQuote, eventNotification.EventTypeFollow, eventNotification.EventTypeTopicPost:
		name := actorName(payload)
		if name == "" {
			name = map[string]string{"zh": "一位用户", "en": "A user", "ja": "ユーザー", "de": "Ein Nutzer"}[lang]
		}
		body = truncateTitle(name) + " " + body
		if title == genericTitle(lang) {
			title = body
		}
	}
	// 徽章 body 含 {badge} 占位符，用徽章名替换。
	if eventType == eventNotification.EventTypeBadge {
		name := payload.Extra.BadgeName
		if name == "" {
			name = payload.Extra.BadgeCode
		}
		if name == "" {
			body = map[string]string{"zh": "你获得了一枚新徽章", "en": "You earned a new badge", "ja": "新しいバッジを獲得しました", "de": "Du hast ein neues Abzeichen erhalten"}[lang]
		} else {
			body = strings.ReplaceAll(body, "{badge}", name)
		}
		title = body
	}

	return &pushContent{Title: truncateTitle(title), Body: body, URL: url, Icon: pushIconPath, Id: notification.Id, GenericTitle: genericTitle(lang)}
}

// topicURL 构造帖子详情深链（与通知列表 BuildNotificationPayload 同规则）：
// /p/post/{topicId}[/{postNo}] 或回退 #post-{postId}。
func topicURL(payload eventNotification.NotificationPayload) string {
	if payload.TopicId == 0 {
		return ""
	}
	base := urlconfig.PostDetail(payload.TopicId)
	if payload.PostNo > 0 {
		return fmt.Sprintf("%s/%d", base, payload.PostNo)
	}
	if payload.PostId > 0 {
		return fmt.Sprintf("%s#post-%d", base, payload.PostId)
	}
	return base
}

// topicTitle 返回通知 payload 的话题标题（写入时多数类型不携带，需要时
// best-effort 查 topics 表补全；查不到返回空串，由调用方回落通用标题）。
func topicTitle(payload eventNotification.NotificationPayload) string {
	if payload.TopicTitle != "" {
		return payload.TopicTitle
	}
	if payload.TopicId == 0 {
		return ""
	}
	topicMap, err := topics.GetMapByIds([]uint64{payload.TopicId})
	if err != nil {
		return ""
	}
	if topic, ok := topicMap[payload.TopicId]; ok {
		if topic.ProcessStatus == topics.ProcessStatusNormal && !topic.DeletedAt.Valid && topic.VisibilityStatus == topics.VisibilityActive {
			return topic.Title
		}
		return ""
	}
	return ""
}

// actorName 返回通知触发者用户名（follow 通知标题用）；查不到返回空串。
func actorName(payload eventNotification.NotificationPayload) string {
	if payload.ActorPersonaUID != "" {
		return payload.ActorName
	}
	if payload.ActorId == 0 {
		return ""
	}
	if payload.ActorName != "" {
		return payload.ActorName
	}
	userMap := users.GetMapByIds([]uint64{payload.ActorId})
	if user, ok := userMap[payload.ActorId]; ok {
		return user.Username
	}
	return ""
}

// truncateTitle 把标题截断到 80 rune（推送标题过长会折行或被系统截断）。
func truncateTitle(title string) string {
	if title == "" {
		return ""
	}
	runes := []rune(title)
	if len(runes) > 80 {
		return string(runes[:80]) + "…"
	}
	return title
}

// normalizeLang 把订阅语言收敛到服务端文案支持的四语言（与前端
// normalizeLocale 同规则：取短码、大小写不敏感）；未知回落 zh。
func normalizeLang(lang string) string {
	lang = strings.ToLower(strings.TrimSpace(lang))
	if i := strings.IndexAny(lang, "-_"); i >= 0 {
		lang = lang[:i]
	}
	switch lang {
	case "zh", "en", "ja", "de":
		return lang
	default:
		return "zh"
	}
}
