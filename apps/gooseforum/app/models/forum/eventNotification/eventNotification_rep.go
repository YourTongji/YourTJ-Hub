package eventNotification

import (
	"encoding/json"
	"gorm.io/gorm"
	"strconv"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/queryopt"
)

// Create 创建通知
func Create(entity *Entity) error {
	return builder().Create(entity).Error
}

func CreateBatch(entities []*Entity, batchSize int) error {
	return CreateBatchTx(builder(), entities, batchSize)
}

// CreateBatchTx participates in the caller's transaction.
func CreateBatchTx(tx *gorm.DB, entities []*Entity, batchSize int) error {
	if len(entities) == 0 {
		return nil
	}
	if batchSize <= 0 {
		batchSize = 100
	}
	return tx.CreateInBatches(entities, batchSize).Error
}

// GetLatestByTopicAndType 返回某话题某类型的最新一条通知（wiki 通知节流用：
// 窗口内已有通知则跳过本次编辑的 fan-out）。
func GetLatestByTopicAndType(topicId uint64, eventType string) (entity Entity) {
	builder().
		Where(queryopt.Eq("topic_id", topicId)).
		Where(queryopt.Eq("event_type", eventType)).
		Order(queryopt.Desc("id")).
		First(&entity)
	return
}

// QueryByUserId 获取用户的通知列表
func QueryByUserId(userId uint64, limit int, startId uint64, unreadOnly bool, category ...string) ([]*Entity, error) {
	return queryByUserId(builder(), userId, limit, startId, unreadOnly, category...)
}

func queryByUserId(conn *gorm.DB, userId uint64, limit int, startId uint64, unreadOnly bool, category ...string) (notifications []*Entity, err error) {
	db := conn.Table(tableName).Where(queryopt.Eq("user_id", userId))
	if startId != 0 {
		db = db.Where(queryopt.Lt("id", startId))
	}
	if unreadOnly {
		db = db.Where(queryopt.Eq("is_read", false))
	}
	if len(category) > 0 && category[0] != "" && category[0] != "all" {
		db = db.Where(badgeCategoryScope(conn, []string{category[0]}))
	}

	err = db.Order(queryopt.Desc(`id`)).
		Limit(limit).
		Find(&notifications).Error
	return
}

// GetByID 返回指定通知行（不存在时返回零值实体，调用方用 Id==0 判断）。
// 推送 worker 用：读取通知行作为推送事件源（类型/标题/已读状态）。
func GetByID(id uint64) (entity Entity) {
	builder().
		Where(queryopt.Eq("id", id)).
		First(&entity)
	return
}

// GetLastUnread 获取用户未读通知数量
func GetLastUnread(userId uint64) (entity Entity) {
	builder().
		Where(queryopt.Eq("user_id", userId)).
		Where(queryopt.Eq("is_read", false)).
		Order("id DESC").
		First(&entity)
	return
}

// GetUnreadCount 获取用户未读通知数量
func GetUnreadCount(userId uint64) (count int64, err error) {
	err = builder().
		Where(queryopt.Eq("user_id", userId)).
		Where(queryopt.Eq("is_read", false)).
		Count(&count).Error
	return
}

// MarkAsRead 标记通知为已读
func MarkAsRead(notificationId uint64, userId uint64) error {
	now := time.Now()
	return builder().
		Where(queryopt.Eq("id", notificationId)).
		Where(queryopt.Eq("user_id", userId)). // 确保只能标记自己的通知
		Updates(map[string]any{
			"is_read": true,
			"read_at": now,
		}).Error
}

// MarkAllAsRead 标记用户所有通知为已读
func MarkAllAsRead(userId uint64) error {
	now := time.Now()
	return builder().
		Where(queryopt.Eq("user_id", userId)).
		Where(queryopt.Eq("is_read", false)).
		Updates(map[string]any{
			"is_read": true,
			"read_at": now,
		}).Error
}

// ClearPreviewsByTopic 将某话题/回复相关通知的正文预览置空（内容删除后联动）。
// 通过冗余 topic_id 列（SQL 过滤）定位目标话题的通知，避免对全表做 JSON 解析；
// 命中后再按 postId（0=话题级）过滤，并逐行写回（payload 各行不同，无法合并为
// 单条 UPDATE）。游标分批处理，确保高通知量话题不会被固定上限截断。
func ClearPreviewsByTopic(topicId uint64, postId uint64) error {
	_, err := ClearPreviewsByTopicWithRecipients(topicId, postId)
	return err
}

// ClearPreviewsByTopicWithRecipients also reports owners of rows actually
// changed, including a partial-success prefix if a later batch fails.
func ClearPreviewsByTopicWithRecipients(topicId uint64, postId uint64) ([]uint64, error) {
	recipients := make([]uint64, 0)
	seen := make(map[uint64]struct{})
	if topicId == 0 {
		return recipients, nil
	}
	const batchSize = 500
	var cursorID uint64
	for {
		query := builder().Where(queryopt.Eq("topic_id", topicId)).Order(queryopt.Asc("id")).Limit(batchSize)
		if cursorID != 0 {
			query = query.Where(queryopt.Gt("id", cursorID))
		}
		var notifications []Entity
		if err := query.Find(&notifications).Error; err != nil {
			return recipients, err
		}
		if len(notifications) == 0 {
			return recipients, nil
		}
		for _, item := range notifications {
			cursorID = item.Id
			if postId != 0 && item.Payload.PostId != postId {
				continue
			}
			item.Payload.TemplateParams.Preview = ""
			item.Payload.Content = ""
			// 标题/话题标题同样置空：通知列表不应再展示被删内容的原文标题
			// （PRD R11「该内容已被删除」），仅保留可用于定位的 topicId/postId。
			item.Payload.Title = ""
			item.Payload.TopicTitle = ""
			// 显式序列化为 JSON 字节再写入：GORM 的 Updates(map[...]) 不会对值应用
			// serializer:json，直接传结构体在两库驱动下都会报错。先 marshal 保证
			// SQLite/PostgreSQL 的 JSON 列都能正常写入。
			payloadBytes, err := json.Marshal(item.Payload)
			if err != nil {
				return recipients, err
			}
			if err := builder().Model(&Entity{}).Where(queryopt.Eq("id", item.Id)).Updates(map[string]any{
				"payload": payloadBytes,
			}).Error; err != nil {
				return recipients, err
			}
			if _, ok := seen[item.UserId]; !ok {
				seen[item.UserId] = struct{}{}
				recipients = append(recipients, item.UserId)
			}
		}
	}
}

// MentionRecipientsForPost reads prior delivery facts for republication without
// introducing a relation table or depending on database-specific JSON syntax.
func MentionRecipientsForPost(topicID, postID uint64, userIDs []uint64) (map[uint64]bool, error) {
	seen := make(map[uint64]bool)
	if len(userIDs) == 0 {
		return seen, nil
	}
	var rows []Entity
	err := builder().Where("topic_id = ? AND event_type = ?", topicID, EventTypeMention).
		Where("user_id IN ?", userIDs).FindInBatches(&rows, 500, func(_ *gorm.DB, _ int) error {
		for _, row := range rows {
			if row.Payload.PostId == postID {
				seen[row.UserId] = true
			}
		}
		return nil
	}).Error
	return seen, err
}

// HasByUserTopicAndType reports whether a notification row already exists for
// the given recipient, topic, and event type (used to deduplicate quote notices
// across republish cycles).
func HasByUserTopicAndType(userID, topicID uint64, eventType string) (bool, error) {
	if userID == 0 || topicID == 0 || eventType == "" {
		return false, nil
	}
	var count int64
	err := builder().
		Where(queryopt.Eq("user_id", userID)).
		Where(queryopt.Eq("topic_id", topicID)).
		Where(queryopt.Eq("event_type", eventType)).
		Limit(1).
		Count(&count).Error
	return count > 0, err
}

// HasRepostByActorTx deduplicates repeat toggles by the same actor. Call with
// the interaction user locks held so concurrent deliveries see the same row.
func HasRepostByActorTx(tx *gorm.DB, userID, topicID, actorID uint64) (bool, error) {
	var ids []uint64
	err := tx.Model(&Entity{}).
		Where("user_id = ? AND topic_id = ? AND event_type = ?", userID, topicID, EventTypeRepost).
		Where("(private_actor_id = ? OR CAST(payload ->> 'actorId' AS TEXT) = ?)", actorID, strconv.FormatUint(actorID, 10)).
		Limit(1).Pluck("id", &ids).Error
	return len(ids) > 0, err
}

func ValidCategory(category string) bool {
	switch category {
	case "", "all", "mentions", "replies", "likes", "following", "system":
		return true
	}
	return false
}

// badgeCategoryScope reuses the center's predicates; OR counts overlapping categories only once.
func badgeCategoryScope(conn *gorm.DB, categories []string) *gorm.DB {
	scope := conn.Session(&gorm.Session{NewDB: true}).Where("1 = 0")
	for _, category := range categories {
		switch category {
		case "mentions":
			// A reply may also mention its recipient. Its event type already reflects
			// recipient priority, including for historical rows carrying both reasons.
			scope = scope.Or("event_type = ?", EventTypeMention)
		case "replies":
			scope = scope.Or("event_type IN ?", []string{EventTypeComment, EventTypePostReply, EventTypeQuote})
		case "likes":
			scope = scope.Or("event_type IN ?", []string{EventTypeLike, EventTypeRepost})
		case "following":
			scope = scope.Or("event_type IN ?", []string{EventTypeFollow, EventTypeTopicPost, EventTypeWikiUpdated})
		case "system":
			scope = scope.Or("event_type NOT IN ?", []string{EventTypeMention, EventTypeComment, EventTypePostReply, EventTypeQuote, EventTypeLike, EventTypeRepost, EventTypeFollow, EventTypeTopicPost, EventTypeWikiUpdated})
		}
	}
	return scope
}

func GetUnreadBadgeCount(userID uint64, categories []string) (count int64, err error) {
	conn := builder()
	err = conn.Where("user_id = ? AND is_read = ?", userID, false).
		Where(badgeCategoryScope(conn, categories)).Count(&count).Error
	return
}
