package eventNotification

import (
	"strings"
	"time"
)

const tableName = "event_notification"

// Event Types
const (
	EventTypeComment     = "comment"      // 主题收到新 post
	EventTypePostReply   = "post_reply"   // post 回复通知
	EventTypeTopicPost   = "topic_post"   // 关注主题的新 post 通知
	EventTypeSystem      = "system"       // 系统通知
	EventTypeFollow      = "follow"       // 关注通知
	EventTypeBadge       = "badge"        // 徽章通知
	EventTypeLike        = "like"         // 楼层点赞通知
	EventTypeRepost      = "repost"       // 主题转发通知
	EventTypeQuote       = "quote"        // 主题引用通知
	EventTypeWikiUpdated = "wiki_updated" // wiki 页面审核通过后的更新通知
	EventTypeMention     = "mention"      // @mention 通知（issue #563）
	// Manual review links to the candidate; rejection links to content management.
	EventTypeReviewPending  = "review_pending"
	EventTypeReviewApproved = "review_approved"
	EventTypeReviewRejected = "review_rejected"
)

const (
	TemplateComment     = "notifications.templates.comment"
	TemplatePostReply   = "notifications.templates.postReply"
	TemplateTopicPost   = "notifications.templates.topicPost"
	TemplateFollow      = "notifications.templates.follow"
	TemplateBadge       = "notifications.templates.badge"
	TemplateLike        = "notifications.templates.like"
	TemplateRepost      = "notifications.templates.repost"
	TemplateQuote       = "notifications.templates.quote"
	TemplateWikiUpdated = "notifications.templates.wikiUpdated"
	TemplateMention     = "notifications.templates.mention"
	// 人工审核结果模板（issue #975）。
	TemplateReviewPending  = "notifications.templates.reviewPending"
	TemplateReviewApproved = "notifications.templates.reviewApproved"
	TemplateReviewRejected = "notifications.templates.reviewRejected"
	// 审核申诉（#1114）复用三种审核事件类型，只用模板区分文案：
	// 受理回执走 review_pending，通过走 review_approved，驳回与失效走 review_rejected（同样脱敏）。
	TemplateAppealSubmitted = "notifications.templates.appealSubmitted"
	TemplateAppealApproved  = "notifications.templates.appealApproved"
	TemplateAppealRejected  = "notifications.templates.appealRejected"
	TemplateAppealStale     = "notifications.templates.appealStale"
)

// IsAppealTemplate reports whether a review notification concerns an appeal outcome.
func IsAppealTemplate(key string) bool {
	switch key {
	case TemplateAppealSubmitted, TemplateAppealApproved, TemplateAppealRejected, TemplateAppealStale:
		return true
	}
	return false
}

// Future unread-scope design:
//
// Notifications are event records, but unread indicators in the UI often belong
// to a business scope instead of a single notification row. For example,
// comment/post_reply/topic_post notifications can all point to the same topic,
// and closing one of them should be able to clear the topic unread dot.
//
// When this is implemented, add a stable scope pair to Entity:
//   ScopeType string // topic, post, user, badge, system, ...
//   ScopeKey  string // topic id, post id, badge code, system batch key, ...
//
// Mark-as-read should stay permission anchored by notification id:
//   1. Client sends only notificationId.
//   2. Server loads id + current user id.
//   3. If the notification has ScopeType/ScopeKey, mark unread rows with the
//      same user_id + scope_type + scope_key as read.
//   4. If no scope is present, mark only the current notification as read.
//
// This avoids trusting client-provided scope values, keeps non-topic
// notifications independent, and lets different event types share one unread
// state when they point to the same business object.

// NotificationPayload 通知内容的基础结构
type NotificationPayload struct {
	HasDirectMention bool                       `json:"hasDirectMention,omitempty"`
	Title            string                     `json:"title,omitempty"`
	Content          string                     `json:"content,omitempty"`
	TemplateKey      string                     `json:"templateKey,omitempty"`
	TemplateParams   NotificationTemplateParams `json:"templateParams"`
	// 通用字段
	ActorPersonaUID string `json:"actorPersonaUid,omitempty"`
	ActorId         uint64 `json:"actorId"`             // 触发者ID
	ActorName       string `json:"actorName,omitempty"` // 触发者名称
	// Topic / post references
	TopicId    uint64 `json:"topicId,omitempty"`
	TopicTitle string `json:"topicTitle,omitempty"`
	PostId     uint64 `json:"postId,omitempty"`
	PostNo     uint64 `json:"postNo,omitempty"` // 楼层号：通知链接优先用它稳定定位，缺失时回退 postId 锚点
	// 其他元数据
	Extra Extra `json:"metadata"`
}

// SetWikiSource refreshes every copy of the page title and its deep link.
// A missing source removes the target entirely, including the forum fallback.
func (p *NotificationPayload) SetWikiSource(topicID uint64, title, path string) {
	p.TopicId = topicID
	p.Title, p.Content, p.TopicTitle, p.TemplateParams.Preview = title, title, title, title
	p.Extra.ProfileURL = ""
	if topicID != 0 {
		p.Extra.ProfileURL = "/wiki/" + path
	}
}

// ClearTopicSnapshot keeps the link and actor but removes all cached text.
func (p *NotificationPayload) ClearTopicSnapshot() {
	p.Title, p.TopicTitle, p.Content, p.TemplateParams.Preview = "", "", "", ""
}

// NotificationTemplateParams 只承载正文预览；徽章/关注等结构化字段
// 统一走 Extra（metadata），不再双写（简化落地中候选1）。
type NotificationTemplateParams struct {
	Preview string `json:"preview,omitempty"`
}

type Extra struct {
	FollowerName string `json:"followerName"`
	BadgeCode    string `json:"badgeCode,omitempty"`
	BadgeName    string `json:"badgeName,omitempty"`
	BadgeIconURL string `json:"badgeIconUrl,omitempty"`
	ProfileURL   string `json:"profileUrl,omitempty"`
}

type Entity struct {
	HasDirectMention bool   `gorm:"not null;default:false;index:idx_user_mention_id,priority:2" json:"-"`
	PrivateActorID   uint64 `gorm:"not null;default:0" json:"-"`
	Id               uint64 `gorm:"primaryKey;column:id;autoIncrement;not null;index:idx_user_id_desc,priority:2;index:idx_user_read_id,priority:3;index:idx_user_mention_id,priority:3" json:"id"`
	UserId           uint64 `gorm:"column:user_id;type:bigint;index:idx_user_id_event_type_read;index:idx_user_read;index:idx_user_id_desc,priority:1;index:idx_user_read_id,priority:1;index:idx_user_mention_id,priority:1" json:"userId"` // 接收通知的用户ID
	// TopicID 冗余列：与 Payload.TopicId 同步维护，供删除联动按 SQL 过滤而非全表扫描。
	// 非话题类通知（badge/follow）该列为 0。跨库 JSON 查询语法不一致，SQL 过滤需要此列。
	TopicID   uint64              `gorm:"column:topic_id;not null;default:0;index:idx_event_notification_topic" json:"-"`
	Payload   NotificationPayload `gorm:"column:payload;type:json;serializer:json" json:"payload"`                                                                                         // 通知内容(JSON)
	EventType string              `gorm:"column:event_type;type:varchar(16);index:idx_user_id_event_type_read;" json:"eventType"`                                                          // 通知类型
	IsRead    bool                `gorm:"column:is_read;type:boolean;default:false;index:idx_user_id_event_type_read;index:idx_user_read;index:idx_user_read_id,priority:2" json:"isRead"` // 是否已读
	ReadAt    *time.Time          `gorm:"column:read_at;type:timestamp;null;" json:"readAt"`                                                                                               // 读取时间
	CreatedAt time.Time           `gorm:"column:created_at;index;autoCreateTime;<-:create;" json:"createdAt"`                                                                              // 创建时间
	UpdatedAt time.Time           `gorm:"column:updated_at;autoUpdateTime;" json:"updatedAt"`                                                                                              // 更新时间
}

func (itself *Entity) TableName() string {
	return tableName
}

// RedactReviewRejectedPayload also sanitizes historical snapshots at read/push
// boundaries. Fixed-length masking is idempotent and does not reveal text length.
func RedactReviewRejectedPayload(payload NotificationPayload) NotificationPayload {
	subject := []rune(strings.TrimSpace(payload.TopicTitle))
	payload.TopicTitle = ""
	if len(subject) > 0 {
		payload.TopicTitle = string(subject[0]) + "******" + string(subject[len(subject)-1])
	}
	payload.Title = ""
	payload.Content = ""
	payload.TemplateParams.Preview = ""
	return payload
}

func IsPostInteraction(event string) bool {
	switch event {
	case EventTypeLike, EventTypePostReply, EventTypeMention,
		EventTypeComment, EventTypeTopicPost, EventTypeRepost, EventTypeQuote:
		return true
	}
	return false
}

func (n *Entity) IsReaction() bool {
	return n.EventType == EventTypeLike || n.EventType == EventTypeRepost
}

// ClearActor removes cached member fields. Anonymous display names must be
// resolved from public persona records, never the stored actor name.
func (p *NotificationPayload) ClearActor() {
	p.Title = ""
	p.ActorId, p.ActorName, p.Extra.FollowerName, p.Extra.ProfileURL = 0, "", "", ""
}

// ProjectActor applies the same identity boundary to inbox reads and queued
// delivery. The persona of a liked/reposted post never identifies the reactor.
func (n *Entity) ProjectActor(anonymous bool, sourceUID string) {
	p := &n.Payload
	if anonymous || sourceUID != "" || n.PrivateActorID != 0 || p.ActorPersonaUID != "" {
		p.ClearActor()
		if n.IsReaction() {
			p.ActorPersonaUID = ""
		} else if anonymous || sourceUID != "" {
			p.ActorPersonaUID = sourceUID
		}
	}
}
