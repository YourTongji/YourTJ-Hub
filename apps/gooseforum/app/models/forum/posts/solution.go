package posts

import (
	"errors"

	"gorm.io/gorm"
)

// SetSolutionTx marks or clears one reply floor as a solution. The caller holds
// the topic write lock so concurrent toggles and moderation changes serialize.
func SetSolutionTx(tx *gorm.DB, id uint64, solution bool) error {
	result := tx.Table(tableName).Where("id = ? AND deleted_at IS NULL", id).UpdateColumn("is_solution", solution)
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	return nil
}

// TopicHasVisibleSolutionTx reports whether any currently visible reply floor
// of the topic carries a solution mark. Hidden, removed, purged and non-normal
// floors do not keep a question solved.
func TopicHasVisibleSolutionTx(tx *gorm.DB, topicID uint64) (bool, error) {
	if topicID == 0 {
		return false, nil
	}
	var count int64
	err := tx.Session(&gorm.Session{NewDB: true}).Table(tableName).
		Where("topic_id = ? AND is_solution = ? AND post_no > 1", topicID, true).
		Where("deleted_at IS NULL AND process_status = ? AND visibility_status = ? AND retention_status <> ?",
			ProcessStatusNormal, VisibilityActive, RetentionPurged).
		Count(&count).Error
	return count > 0, err
}

// SyncTopicSolvedTx recomputes the topic-level solved mirror from the visible
// solution floors. Callers already hold the topic lock or run inside the post
// change transaction.
func SyncTopicSolvedTx(tx *gorm.DB, topicID uint64) error {
	solved, err := TopicHasVisibleSolutionTx(tx, topicID)
	if err != nil {
		return err
	}
	return tx.Session(&gorm.Session{NewDB: true}).Table("topics").Where("id = ?", topicID).
		UpdateColumn("solved", solved).Error
}

// syncTopicSolvedAfterPostChangeTx recomputes only when the changed post itself
// carries a solution mark; ordinary replies, edits and deletions stay cheap.
func syncTopicSolvedAfterPostChangeTx(tx *gorm.DB, postID uint64) error {
	var row struct {
		TopicId    uint64
		IsSolution bool
	}
	err := tx.Session(&gorm.Session{NewDB: true}).Table(tableName).
		Select("topic_id, is_solution").Where("id = ?", postID).Take(&row).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil
	}
	if err != nil {
		return err
	}
	if !row.IsSolution || row.TopicId == 0 {
		return nil
	}
	return SyncTopicSolvedTx(tx, row.TopicId)
}
