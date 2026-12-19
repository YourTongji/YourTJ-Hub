package topicUserAction

import (
	"context"
	"fmt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/feed"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"gorm.io/gorm"
	"strconv"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/queryopt"
	"gorm.io/gorm/clause"
)

func SaveOrCreateById(entity *Entity) int64 {
	if entity.Id == 0 {
		return builder().Create(entity).RowsAffected
	}

	return builder().Save(entity).RowsAffected
}

func Get(id uint64) (entity Entity) {
	builder().First(&entity, id)
	return
}

func GetByTopicId(userId, topicId any) (entity Entity) {
	builder().Where(queryopt.Eq("user_id", userId)).Where(queryopt.Eq("topic_id", topicId)).First(&entity)
	return
}

// GetByTopicIDs loads one viewer's interaction state in a single bounded page query.
func GetByTopicIDs(userID uint64, topicIDs []uint64) (map[uint64]Entity, error) {
	return GetByTopicIDsContext(context.Background(), userID, topicIDs)
}

func GetByTopicIDsContext(ctx context.Context, userID uint64, topicIDs []uint64) (map[uint64]Entity, error) {
	result := make(map[uint64]Entity)
	if userID == 0 || len(topicIDs) == 0 {
		return result, nil
	}
	var rows []Entity
	err := builder().WithContext(ctx).Select("topic_id", "liked_at", "bookmarked_at", "reposted_at").Where("user_id = ? AND topic_id IN ?", userID, topicIDs).Find(&rows).Error
	for _, row := range rows {
		result[row.TopicId] = row
	}
	return result, err
}

// SetLiked 设置主题点赞状态，返回是否发生了状态迁移（false = 状态未变化或写入失败）。
func SetLiked(userId, topicId uint64, liked bool) bool {
	return setAt(userId, topicId, "liked_at", timeForState(liked))
}

// SetBookmarked 设置主题收藏状态，返回是否发生了状态迁移。
func SetBookmarked(userId, topicId uint64, bookmarked bool) bool {
	return setAt(userId, topicId, "bookmarked_at", timeForState(bookmarked))
}

// SetWatched 设置主题关注状态，返回是否发生了状态迁移。
func SetWatched(userId, topicId uint64, watched bool) bool {
	return setAt(userId, topicId, "watched_at", timeForState(watched))
}

// SetReposted 设置主题转发状态，返回是否发生了状态迁移。
func SetReposted(userId, topicId uint64, reposted bool) bool {
	return setAt(userId, topicId, "reposted_at", timeForState(reposted))
}

// SetLikedAt 强制设定主题点赞时间（幂等 upsert，仅覆盖点赞字段，不改变迁移语义）。
func SetLikedAt(userId, topicId uint64, likedAt *time.Time) bool {
	return upsertAt(userId, topicId, "liked_at", likedAt)
}

// SetBookmarkedAt 强制设定主题收藏时间（幂等 upsert）。
func SetBookmarkedAt(userId, topicId uint64, bookmarkedAt *time.Time) bool {
	return upsertAt(userId, topicId, "bookmarked_at", bookmarkedAt)
}

// SetWatchedAt 强制设定主题关注时间（幂等 upsert）。
func SetWatchedAt(userId, topicId uint64, watchedAt *time.Time) bool {
	return upsertAt(userId, topicId, "watched_at", watchedAt)
}

// SetRepostedAt 强制设定主题转发时间（幂等 upsert）。
func SetRepostedAt(userId, topicId uint64, repostedAt *time.Time) bool {
	return upsertAt(userId, topicId, "reposted_at", repostedAt)
}

// upsertAt 按 user+topic 唯一键幂等写入指定状态时间（行不存在则创建）。
func upsertAt(userId, topicId uint64, field string, value *time.Time) bool {
	if userId == 0 || topicId == 0 || value == nil {
		return false
	}
	result := builder().Clauses(clause.OnConflict{
		Columns:   []clause.Column{{Name: "user_id"}, {Name: "topic_id"}},
		DoUpdates: clause.Assignments(map[string]any{field: value}),
	}).Create(&Entity{
		UserId:       userId,
		TopicId:      topicId,
		LikedAt:      valueForField(field, "liked_at", value),
		BookmarkedAt: valueForField(field, "bookmarked_at", value),
		WatchedAt:    valueForField(field, "watched_at", value),
		RepostedAt:   valueForField(field, "reposted_at", value),
	})
	return result.Error == nil
}

// setAt 原子地设置状态并返回是否发生了迁移：
//   - 取消状态：UPDATE 命中已设置的行才算迁移；
//   - 设置状态：先 UPDATE 未设置的行（命中即迁移），未命中再 INSERT（冲突时静默），
//     只有真正插入新行才算迁移。
//
// 并发下只有一个请求能命中迁移，统计/通知副作用必须只在迁移时执行。
func setAt(userId, topicId uint64, field string, value *time.Time) bool {
	changed, _ := SetState(context.Background(), userId, topicId, field, value != nil)
	return changed
}

// SetState propagates transaction errors. Native ranking credit and analytics
// events commit with the real transition; duplicate requests add neither.
func SetState(ctx context.Context, userId, topicId uint64, field string, active bool) (bool, error) {
	if userId == 0 || topicId == 0 {
		return false, nil
	}
	if field != "liked_at" && field != "bookmarked_at" && field != "watched_at" && field != "reposted_at" {
		return false, fmt.Errorf("unsupported topic action")
	}
	changed := false
	err := dbconnect.ConnectContext(ctx).Transaction(func(tx *gorm.DB) error {
		value := timeForState(active)
		condition := field + " IS NOT NULL"
		if active {
			condition = field + " IS NULL"
		}
		result := tx.Model(&Entity{}).Where("user_id = ? AND topic_id = ?", userId, topicId).Where(condition).Updates(map[string]any{field: value, "updated_at": time.Now()})
		if result.Error != nil {
			return result.Error
		}
		changed = result.RowsAffected > 0
		if !changed && active {
			insert := tx.Clauses(clause.OnConflict{Columns: []clause.Column{{Name: "user_id"}, {Name: "topic_id"}}, DoNothing: true}).Create(&Entity{UserId: userId, TopicId: topicId, LikedAt: valueForField(field, "liked_at", value), BookmarkedAt: valueForField(field, "bookmarked_at", value), WatchedAt: valueForField(field, "watched_at", value), RepostedAt: valueForField(field, "reposted_at", value)})
			if insert.Error != nil {
				return insert.Error
			}
			changed = insert.RowsAffected > 0
		}
		if !changed || field == "watched_at" {
			return nil
		}
		kind := "like"
		switch field {
		case "bookmarked_at":
			kind = "bookmark"
		case "reposted_at":
			kind = "repost"
			if active {
				if err := topics.IncrementRepostTx(tx, topicId); err != nil {
					return err
				}
			} else if err := topics.DecrementRepostTx(tx, topicId); err != nil {
				return err
			}
		}
		if err := topics.RewardInteractionTx(tx, userId, topicId, 0, kind, active); err != nil {
			return err
		}
		if err := feed.CreditTx(tx, userId, topicId, kind, active, time.Now()); err != nil {
			return err
		}
		if err := feed.MarkTx(tx, topicId); err != nil {
			return err
		}
		return feed.EventTx(tx, userId, topicId, topicId, kind, active)
	})
	return changed && err == nil, err
}

func timeForState(active bool) *time.Time {
	if !active {
		return nil
	}
	now := time.Now()
	return &now
}

func valueForField(field, target string, value *time.Time) *time.Time {
	if field != target {
		return nil
	}
	return value
}

func ListActiveWatchUserIDsAfter(topicId, afterUserId uint64, excludeUserIds []uint64, limit int) []uint64 {
	if topicId == 0 || limit <= 0 {
		return nil
	}

	userIds := make([]uint64, 0, limit)
	query := builder().
		Select("user_id").
		Where(queryopt.Eq("topic_id", topicId)).
		Where("watched_at IS NOT NULL").
		Where("user_id > ?", afterUserId)
	if len(excludeUserIds) > 0 {
		query = query.Where("user_id NOT IN ?", excludeUserIds)
	}
	query.Order("user_id ASC").Limit(limit).Pluck("user_id", &userIds)
	return userIds
}

type LikedTopicRef struct {
	ID      uint64    `gorm:"column:id"`
	TopicID uint64    `gorm:"column:topic_id"`
	LikedAt time.Time `gorm:"column:liked_at"`
}

func ListLikedTopicRefsBefore(userId uint64, cursor string, limit int) ([]LikedTopicRef, string) {
	if userId == 0 || limit <= 0 {
		return nil, ""
	}

	rows := make([]LikedTopicRef, 0, limit+1)
	cursorID := parseLikedCursor(cursor)
	query := builder().
		Select("id", "topic_id", "liked_at").
		Where(queryopt.Eq("user_id", userId)).
		Where("liked_at IS NOT NULL")
	if cursorID > 0 {
		query = query.Where("id < ?", cursorID)
	}
	query.Order("id DESC").Limit(limit + 1).Find(&rows)

	hasNext := len(rows) > limit
	if hasNext {
		rows = rows[:limit]
	}
	if hasNext && len(rows) > 0 {
		return rows, formatLikedCursor(rows[len(rows)-1].ID)
	}
	return rows, ""
}

type BookmarkedTopicRef struct {
	ID           uint64    `gorm:"column:id"`
	TopicID      uint64    `gorm:"column:topic_id"`
	BookmarkedAt time.Time `gorm:"column:bookmarked_at"`
}

// ListBookmarkedTopicRefsBeforeTime 无损时间游标分页：用户收藏过的主题（按收藏时间倒序）。
// 与楼层收藏共用同一续页谓词（时间 + kindRank + 主键），保证跨表合并不重不漏。
// topic 表 kindRank 恒为 1（post 为 2，rank 小者先排序）。
func ListBookmarkedTopicRefsBeforeTime(userId uint64, before time.Time, beforeKindRank int, beforeID uint64, limit int) []BookmarkedTopicRef {
	if userId == 0 || limit <= 0 {
		return nil
	}
	rows := make([]BookmarkedTopicRef, 0, limit)
	query := builder().
		Select("id", "topic_id", "bookmarked_at").
		Where(queryopt.Eq("user_id", userId)).
		Where("bookmarked_at IS NOT NULL")
	if !before.IsZero() {
		query = query.Where(
			`bookmarked_at < ? OR (bookmarked_at = ? AND ? > ?) OR (bookmarked_at = ? AND ? = ? AND id < ?)`,
			before, before, 1, beforeKindRank, before, 1, beforeKindRank, beforeID,
		)
	}
	query.Order("bookmarked_at DESC, id DESC").Limit(limit).Find(&rows)
	return rows
}

// ListBookmarkedTopicRefsBefore 游标分页：用户收藏过的主题引用（按收藏时间倒序）
func ListBookmarkedTopicRefsBefore(userId uint64, cursor string, limit int) ([]BookmarkedTopicRef, string) {
	if userId == 0 || limit <= 0 {
		return nil, ""
	}

	rows := make([]BookmarkedTopicRef, 0, limit+1)
	cursorID := parseBookmarkCursor(cursor)
	query := builder().
		Select("id", "topic_id", "bookmarked_at").
		Where(queryopt.Eq("user_id", userId)).
		Where("bookmarked_at IS NOT NULL")
	if cursorID > 0 {
		query = query.Where("id < ?", cursorID)
	}
	query.Order("id DESC").Limit(limit + 1).Find(&rows)

	hasNext := len(rows) > limit
	if hasNext {
		rows = rows[:limit]
	}
	if hasNext && len(rows) > 0 {
		return rows, formatBookmarkCursor(rows[len(rows)-1].ID)
	}
	return rows, ""
}

func parseBookmarkCursor(cursor string) uint64 {
	id, err := strconv.ParseUint(cursor, 10, 64)
	if err != nil || id == 0 {
		return 0
	}
	return id
}

func formatBookmarkCursor(id uint64) string {
	if id == 0 {
		return ""
	}
	return strconv.FormatUint(id, 10)
}

func parseLikedCursor(cursor string) uint64 {
	id, err := strconv.ParseUint(cursor, 10, 64)
	if err != nil || id == 0 {
		return 0
	}
	return id
}

func formatLikedCursor(id uint64) string {
	if id == 0 {
		return ""
	}
	return strconv.FormatUint(id, 10)
}

type RepostedTopicRef struct {
	ID         uint64    `gorm:"column:id"`
	TopicID    uint64    `gorm:"column:topic_id"`
	RepostedAt time.Time `gorm:"column:reposted_at"`
}

// ListRepostedTopicRefsBefore returns a user's reposted topics ordered by
// reposted_at DESC, id DESC with a composite <unixNano>_<id> cursor so
// re-reposting an older topic floats it to the top.
func ListRepostedTopicRefsBefore(userId uint64, cursor string, limit int) ([]RepostedTopicRef, string) {
	if userId == 0 || limit <= 0 {
		return nil, ""
	}
	rows := make([]RepostedTopicRef, 0, limit+1)
	beforeTime, beforeID := parseRepostCursor(cursor)
	query := builder().
		Select("id", "topic_id", "reposted_at").
		Where(queryopt.Eq("user_id", userId)).
		Where("reposted_at IS NOT NULL")
	if !beforeTime.IsZero() && beforeID > 0 {
		query = query.Where("reposted_at < ? OR (reposted_at = ? AND id < ?)", beforeTime, beforeTime, beforeID)
	}
	query.Order("reposted_at DESC, id DESC").Limit(limit + 1).Find(&rows)

	hasNext := len(rows) > limit
	if hasNext {
		rows = rows[:limit]
	}
	if hasNext && len(rows) > 0 {
		last := rows[len(rows)-1]
		return rows, formatRepostCursor(last.RepostedAt, last.ID)
	}
	return rows, ""
}

// GetRepostedTopicIDsByUser returns the topic IDs and next cursor for a user's reposts.
func GetRepostedTopicIDsByUser(userId uint64, cursor string, limit int) ([]uint64, string) {
	refs, nextCursor := ListRepostedTopicRefsBefore(userId, cursor, limit)
	ids := make([]uint64, 0, len(refs))
	for _, ref := range refs {
		if ref.TopicID > 0 {
			ids = append(ids, ref.TopicID)
		}
	}
	return ids, nextCursor
}

func parseRepostCursor(raw string) (time.Time, uint64) {
	if raw == "" {
		return time.Time{}, 0
	}
	parts := strings.Split(raw, "_")
	if len(parts) != 2 {
		return time.Time{}, 0
	}
	nanos, err := strconv.ParseInt(parts[0], 10, 64)
	id, idErr := strconv.ParseUint(parts[1], 10, 64)
	if err != nil || idErr != nil || nanos <= 0 || id == 0 {
		return time.Time{}, 0
	}
	return time.Unix(0, nanos), id
}

func formatRepostCursor(t time.Time, id uint64) string {
	if t.IsZero() || id == 0 {
		return ""
	}
	return fmt.Sprintf("%d_%d", t.UnixNano(), id)
}
