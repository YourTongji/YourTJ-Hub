package topics

import (
	"strings"
	"time"

	"gorm.io/gorm"
)

const tableName = "topics"

type Entity struct {
	// Only the resolution command changes this after creation. A stale content
	// edit or moderation snapshot must not undo the owner's later decision.
	Solved               bool       `gorm:"column:solved;not null;default:false;<-:create;index:idx_topics_solution,priority:1" json:"solved"`
	AgentRepliesDisabled bool       `gorm:"column:agent_replies_disabled;not null;default:false" json:"agentRepliesDisabled"`
	PersonaUID           string     `gorm:"column:persona_uid;type:varchar(32);not null;default:'';index" json:"personaUid,omitempty"`
	LastPublicReplyAt    *time.Time `gorm:"index" json:"-"`
	RankDueAt            *time.Time `gorm:"index" json:"-"`
	RankScore            int64      `gorm:"not null;default:0;index:idx_topics_rank,priority:2,sort:desc" json:"-"`
	DailyScore           int64      `gorm:"not null;default:0;index:idx_topics_daily,priority:2,sort:desc" json:"-"`
	RankEngaged          uint32     `gorm:"not null;default:0" json:"-"`
	RankComponents       string     `gorm:"type:text" json:"-"`
	RankSource           string     `gorm:"size:32;not null;default:''"`
	RankReady            bool       `gorm:"not null;default:false" json:"-"`
	RankParamsHash       string     `gorm:"size:32;index:idx_topics_rank,priority:1;index:idx_topics_daily,priority:1" json:"-"`
	RankScoredAt         *time.Time `gorm:"index" json:"-"`
	FirstPublicAt        *time.Time `gorm:"index:idx_topics_first_public,priority:1,sort:desc" json:"-"`
	FirstPublicEstimated bool       `gorm:"not null;default:false" json:"-"`
	Id                   uint64     `gorm:"primaryKey;column:id;autoIncrement;not null;index:idx_topics_solution,priority:3,sort:desc;index:idx_topics_list_default,priority:5,sort:desc;index:idx_topics_list_hot,priority:4,sort:desc;index:idx_topics_list_popular,priority:4,sort:desc;index:idx_topics_list_new,priority:4,sort:desc;index:idx_topics_rank,priority:3,sort:desc;index:idx_topics_daily,priority:3,sort:desc;index:idx_topics_first_public,priority:2,sort:desc;index:idx_topics_actor,priority:2;index:idx_topics_admin_list,priority:3,sort:desc;index:idx_topics_admin_user_list,priority:4,sort:desc;" json:"id"`
	Title                string     `gorm:"column:title;type:varchar(512);not null;default:'';" json:"title"`
	CategoryIds          []uint64   `gorm:"column:category_id;type:varchar(255);not null;default:'[]';serializer:json" json:"categoryIds"`
	UserId               uint64     `gorm:"column:user_id;not null;default:0;index:idx_topics_actor,priority:1;index:idx_topics_user_status,priority:1;index:idx_topics_admin_user_list,priority:1;" json:"userId"`
	Status               int8       `gorm:"column:status;not null;default:0;index:idx_topics_user_status,priority:2;index:idx_topics_list_default,priority:1;index:idx_topics_list_hot,priority:1;index:idx_topics_list_popular,priority:1;index:idx_topics_list_new,priority:1;" json:"status"`
	ProcessStatus        int8       `gorm:"column:process_status;not null;default:0;index:idx_topics_user_status,priority:3;index:idx_topics_list_default,priority:2;index:idx_topics_list_hot,priority:2;index:idx_topics_list_popular,priority:2;index:idx_topics_list_new,priority:2;" json:"processStatus"`
	TopicType            int8       `gorm:"column:topic_type;not null;default:0;index:idx_topics_type_status,priority:1;" json:"topicType"`
	LikeCount            uint64     `gorm:"column:like_count;not null;default:0;" json:"likeCount"`
	RepostCount          uint64     `gorm:"column:repost_count;not null;default:0;" json:"repostCount"`
	QuoteTopicId         uint64     `gorm:"column:quote_topic_id;not null;default:0;index:idx_topics_quote_topic;" json:"quoteTopicId,omitempty"`
	ViewCount            uint64     `gorm:"column:view_count;not null;default:0;index:idx_topics_list_popular,priority:3,sort:desc;" json:"viewCount"`
	PostCount            uint64     `gorm:"column:post_count;not null;default:0;" json:"postCount"`
	ReplyCount           uint64     `gorm:"column:reply_count;not null;default:0;index:idx_topics_list_hot,priority:3,sort:desc;" json:"replyCount"`
	PostSeq              uint64     `gorm:"column:post_seq;not null;default:0;" json:"postSeq"`
	FirstPostId          uint64     `gorm:"column:first_post_id;not null;default:0;" json:"firstPostId"`
	LastPostId           uint64     `gorm:"column:last_post_id;not null;default:0;" json:"lastPostId"`
	LastPostedAt         *time.Time `gorm:"column:last_posted_at;index:idx_topics_last_posted,sort:desc;" json:"lastPostedAt"`
	PinWeight            int        `gorm:"column:pin_weight;type:int;not null;default:0;index:idx_topics_list_default,priority:3,sort:desc;index:idx_topics_admin_list,priority:1,sort:desc;index:idx_topics_admin_user_list,priority:2,sort:desc;" json:"pinWeight"`
	Excerpt              string     `gorm:"column:excerpt;type:varchar(255);not null;default:'';" json:"excerpt"`
	FirstImageURL        string     `gorm:"column:first_image_url;type:varchar(512);not null;default:'';" json:"firstImageUrl"`
	ImageUrls            []string   `gorm:"column:image_urls;type:text;serializer:json" json:"imageUrls"`
	Posters              []Poster   `gorm:"column:posters;type:text;serializer:json" json:"posters"`
	CreatedAt            time.Time  `gorm:"column:created_at;autoCreateTime;<-:create;index:idx_topics_list_new,priority:3,sort:desc;" json:"createdAt"`
	UpdatedAt            time.Time  `gorm:"column:updated_at;autoUpdateTime;index:idx_topics_solution,priority:2,sort:desc;index:idx_topics_list_default,priority:4,sort:desc;index:idx_topics_admin_list,priority:2,sort:desc;index:idx_topics_admin_user_list,priority:3,sort:desc;" json:"updatedAt"`
	// wiki 页面话题的物化水印：标题/摘要/首图对应 wiki 第几版（单一事件源架构）。
	// synced < wiki_pages.published_revision_no 时表示物化视图过期，读取前需重物化。
	WikiSyncedRevisionNo int            `gorm:"column:wiki_synced_revision_no;type:int;not null;default:0;" json:"wikiSyncedRevisionNo"`
	DeletedAt            gorm.DeletedAt `json:"-"`

	// 删除生命周期状态（visibility_status × retention_status）
	VisibilityStatus string `gorm:"column:visibility_status;type:varchar(32);not null;default:'ACTIVE';index:idx_topics_visibility_retention,priority:1;" json:"-"`
	RetentionStatus  string `gorm:"column:retention_status;type:varchar(32);not null;default:'NORMAL';index:idx_topics_visibility_retention,priority:2;" json:"-"`
	DeletedBy        uint64 `gorm:"column:deleted_by;not null;default:0;" json:"-"`
	DeleteReason     string `gorm:"column:delete_reason;type:varchar(512);not null;default:'';" json:"-"`

	// AgentCommentDisabled 该主题禁止 Agent（机器人）发表评论，由管理端
	// 「Agent 评论策略」面板维护；与全局开关共同决定 Agent 评论是否被拒。
	AgentCommentDisabled bool `gorm:"column:agent_comment_disabled;not null;default:false;" json:"agentCommentDisabled"`
}

// 管理处理状态
const (
	ProcessStatusNormal  int8 = 0 // 正常
	ProcessStatusBlocked int8 = 1 // 封禁
	ProcessStatusPending int8 = 2 // 待审（敏感词转人工审核）
)

// 话题类型（topic_type）：与论坛 feed 隔离正交。
const (
	TopicTypeForum int8 = 0 // 论坛普通话题（默认）
	TopicTypeWiki  int8 = 1 // wiki 分站页面
)

// 可见性状态（visibility_status）：与 process_status（封禁/待审）正交。
// 封禁=内容仍在库但不可见（可逆）；删除=内容进入删除生命周期。
const (
	VisibilityActive            = "ACTIVE"
	VisibilityUserDeleted       = "USER_DELETED"       // 作者本人删除，进入 30 天恢复窗口
	VisibilityModeratorRemoved  = "MODERATOR_REMOVED"  // 管理员/版主治理删除
	VisibilityAccountAnonymized = "ACCOUNT_ANONYMIZED" // 账号注销联动匿名化
)

// 保留状态（retention_status）：决定数据在删除后保留多久、由谁访问。
const (
	RetentionNormal       = "NORMAL"        // 正常生命周期
	RetentionRecoverable  = "RECOVERABLE"   // 恢复窗口期（默认 30 天），仅作者本人可恢复
	RetentionEvidenceHold = "EVIDENCE_HOLD" // 存在举报/审核证据，保留证据副本
	RetentionLegalHold    = "LEGAL_HOLD"    // 法律保存要求，覆盖普通 TTL
	RetentionPurged       = "PURGED"        // 已永久删除，仅审计可查
)

type Poster struct {
	UserID uint64 `json:"user_id"`
}

func (itself *Entity) TableName() string {
	return tableName
}

func (itself *Entity) GetPosters() []Poster {
	if len(itself.Posters) == 0 {
		if itself.PersonaUID != "" {
			return nil
		}
		return []Poster{{UserID: itself.UserId}}
	}
	return itself.Posters
}

// MaxPublicGalleryImages bounds the gallery returned by read projections
// (Agent topic list/post window and llms export, issue #1228). It mirrors
// fileusageservice.MaxGalleryImagesPerTopicWrite; stored lists that predate
// that write cap or come from imports may be longer.
const MaxPublicGalleryImages = 9

// PublicGallery returns the topic gallery for read projections: image_urls
// when present, otherwise the legacy first_image_url (the same fallback as the
// web topic list), capped at MaxPublicGalleryImages. Empty or whitespace-only
// entries are dropped; stored order and duplicates are kept. The result is a copy.
func (e Entity) PublicGallery() []string {
	out := nonBlankURLs(e.ImageUrls)
	if len(out) == 0 {
		out = nonBlankURLs([]string{e.FirstImageURL})
	}
	if len(out) > MaxPublicGalleryImages {
		out = out[:MaxPublicGalleryImages]
	}
	return out
}

func nonBlankURLs(src []string) []string {
	out := make([]string, 0, len(src))
	for _, v := range src {
		if strings.TrimSpace(v) != "" {
			out = append(out, v)
		}
	}
	return out
}
