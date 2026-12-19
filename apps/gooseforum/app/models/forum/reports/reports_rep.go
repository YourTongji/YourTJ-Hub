package reports

import (
	"errors"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/queryopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
)

func CreateOpen(entity Entity) (Entity, bool, error) {
	return CreateOpenTx(builder(), entity)
}

func CreateOpenTx(tx *gorm.DB, entity Entity) (Entity, bool, error) {
	var existing Entity
	err := tx.Session(&gorm.Session{NewDB: true}).
		Where(queryopt.Eq(fieldReporterId, entity.ReporterId)).
		Where(queryopt.Eq(fieldTargetType, entity.TargetType)).
		Where(queryopt.Eq(fieldTargetId, entity.TargetId)).
		Where(queryopt.Eq(fieldStatus, StatusOpen)).
		First(&existing).Error
	if err == nil && existing.Id > 0 {
		return existing, false, nil
	}
	if err != nil && !errors.Is(err, gorm.ErrRecordNotFound) {
		return Entity{}, false, err
	}
	entity.Status = StatusOpen
	if err := tx.Session(&gorm.Session{NewDB: true}).Create(&entity).Error; err != nil {
		return Entity{}, false, err
	}
	return entity, true, nil
}

func Get(id uint64) (entity Entity) {
	if id == 0 {
		return entity
	}
	builder().First(&entity, id)
	return
}

// HasOpenForTopic reports whether retention must preserve an active moderation case.
func HasOpenForTopic(topicID uint64) bool {
	if topicID == 0 {
		return false
	}
	var count int64
	builder().Where(queryopt.Eq("topic_id", topicID)).Where(queryopt.Eq(fieldStatus, StatusOpen)).Count(&count)
	return count > 0
}

type CursorPageQuery struct {
	TargetType             string
	ExcludePrivateMessages bool
	Status                 string
	Statuses               []string
	ScopeCategoryIDs       []uint64
	Cursor, PageSize       uint64
}

// HasOpenPrivateMessages exposes only the presence of pending private reports.
// The moderation service must restrict this signal to administrators.
func HasOpenPrivateMessages() (bool, error) {
	var id uint64
	err := builder().Where("target_type = ? AND status = ?", TargetChatMessage, StatusOpen).Limit(1).Pluck("id", &id).Error
	return id != 0, err
}

func CursorPage(q CursorPageQuery) []Entity {
	var list []Entity
	if q.PageSize < 1 {
		q.PageSize = 20
	}
	b := builder()
	if q.ExcludePrivateMessages {
		b = b.Where("target_type <> ?", TargetChatMessage)
	}
	if q.Status != "" {
		b = b.Where(queryopt.Eq(fieldStatus, q.Status))
	} else if len(q.Statuses) > 0 {
		b = b.Where(queryopt.In(fieldStatus, q.Statuses))
	}
	if q.TargetType != "" {
		b = b.Where(queryopt.Eq(fieldTargetType, q.TargetType))
	}
	if len(q.ScopeCategoryIDs) > 0 {
		b = b.Where(`EXISTS (
			SELECT 1 FROM topic_category_index idx
			WHERE idx.topic_id = reports.topic_id
				AND idx.category_id IN ?
				AND idx.effective = ?
		)`, q.ScopeCategoryIDs, 1)
	}
	if q.Cursor > 0 {
		b = b.Where(queryopt.Lt("id", q.Cursor))
	}
	b.Limit(int(q.PageSize)).Order(queryopt.Desc("id")).Find(&list)
	return list
}

func UpdateStatus(id uint64, status string, resolution string, handlerId uint64) error {
	now := time.Now()
	return builder().Where(queryopt.Eq("id", id)).Updates(map[string]any{
		"status":     status,
		"resolution": resolution,
		"handler_id": handlerId,
		"handled_at": &now,
	}).Error
}

// UpdateStatusIfOpen closes a report only while it is still open (compare-and-set).
// It reports false when another moderator already handled it, so a repeated or
// concurrent quick action never overwrites the first handler (issue #1049).
func UpdateStatusIfOpen(id uint64, status string, resolution string, handlerId uint64) (bool, error) {
	var updated bool
	err := builder().Transaction(func(tx *gorm.DB) error {
		var err error
		updated, err = UpdateStatusIfOpenTx(tx.Session(&gorm.Session{NewDB: true}), id, status, resolution, handlerId)
		return err
	})
	return updated && err == nil, err
}

// UpdateStatusIfOpenTx performs the same compare-and-set inside a caller-owned transaction.
func UpdateStatusIfOpenTx(tx *gorm.DB, id uint64, status string, resolution string, handlerId uint64) (bool, error) {
	changed, err := updateStatusIfOpen(tx.Model(&Entity{}), id, status, resolution, handlerId)
	if err != nil || !changed || !economyconfig.Enabled() || status != StatusResolved || resolution != ResolutionBanned || handlerId == 0 {
		return changed, err
	}
	var report Entity
	if err := tx.Where("id = ?", id).Take(&report).Error; err != nil {
		return false, err
	}
	if report.ReporterId == 0 || report.ReporterId == handlerId {
		return true, nil
	}
	if err := rewardevent.ContentTx(tx, s.Report, id, report.ReporterId, 0, false); err != nil {
		return false, err
	}
	return true, nil
}

func updateStatusIfOpen(db *gorm.DB, id uint64, status string, resolution string, handlerId uint64) (bool, error) {
	now := time.Now()
	result := db.Where(queryopt.Eq("id", id)).Where(queryopt.Eq(fieldStatus, StatusOpen)).Updates(map[string]any{
		"status":     status,
		"resolution": resolution,
		"handler_id": handlerId,
		"handled_at": &now,
	})
	return result.RowsAffected == 1, result.Error
}

// ClearExpiredEvidenceSnapshots clears evidence_snapshot on closed reports older than before.
// Skips rows whose topic has LEGAL_HOLD or EVIDENCE_HOLD retention (hold overrides TTL).
// Open reports are never cleared. Returns number of rows updated.
//
// 跨库注意：evidence_snapshot 是 json 列。不要在 SQL 里直接与字符串比较
// （PostgreSQL 对 json 列的 `!= ”` 会报 `42883 json <> unknown`），
// 因此"空快照"过滤放在 Go 层用 evidenceSnapshotIsEmpty 完成（NULL/`{}` 反序列化后
// 均为零值快照，会被跳过）。
func ClearExpiredEvidenceSnapshots(before time.Time, limit int) (int, error) {
	return clearExpiredEvidenceSnapshots(builder(), before, limit)
}

// clearExpiredEvidenceSnapshots 接受显式 *gorm.DB，便于跨库测试（PostgreSQL）。
// 注意：UPDATE 用 NewDB 会话重建语句，避免复用同一 *gorm.DB 时上次 SELECT 的
// clauses（含 NOT EXISTS 子查询）被带入 UPDATE，导致 `ambiguous column name:
// status`（SQLite 实测）。
func clearExpiredEvidenceSnapshots(db *gorm.DB, before time.Time, limit int) (int, error) {
	if limit <= 0 {
		limit = 200
	}

	var candidates []Entity
	err := db.
		Where("status IN ?", []string{StatusResolved, StatusRejected}).
		Where("handled_at IS NOT NULL").
		Where("handled_at < ?", before).
		Where(`NOT EXISTS (
			SELECT 1 FROM topics
			WHERE topics.id = reports.topic_id
			  AND topics.retention_status IN (?, ?)
		)`, "LEGAL_HOLD", "EVIDENCE_HOLD").
		Order("handled_at ASC").
		Limit(limit).
		Find(&candidates).Error
	if err != nil {
		return 0, err
	}
	if len(candidates) == 0 {
		return 0, nil
	}

	ids := make([]uint64, 0, len(candidates))
	for _, candidate := range candidates {
		if evidenceSnapshotIsEmpty(candidate.EvidenceSnapshot) {
			continue
		}
		ids = append(ids, candidate.Id)
	}
	if len(ids) == 0 {
		return 0, nil
	}

	// Clear to empty JSON object. Raw "{}" matches the zero-value snapshot shape
	// without relying on GORM's struct serializer in map-style updates.
	result := db.Session(&gorm.Session{NewDB: true}).Table(tableName).
		Where("id IN ?", ids).
		Update("evidence_snapshot", "{}")
	return int(result.RowsAffected), result.Error
}

func evidenceSnapshotIsEmpty(snapshot EvidenceSnapshotData) bool {
	return snapshot.TargetType == "" &&
		snapshot.TargetID == 0 &&
		snapshot.TopicID == 0 &&
		snapshot.Title == "" &&
		snapshot.Excerpt == "" &&
		snapshot.AuthorID == 0 &&
		snapshot.AuthorName == "" &&
		len(snapshot.CategoryIDs) == 0 &&
		snapshot.TargetURL == ""
}

// CountByTargetIds 统计每个 target_id 的举报总数（跨全部状态），
// 供审核队列展示"该对象累计被举报次数"（不限于当前分页/状态）。
func CountByTargetIds(targetType string, targetIds []uint64) map[uint64]int {
	result := make(map[uint64]int, len(targetIds))
	if len(targetIds) == 0 {
		return result
	}
	type row struct {
		TargetId uint64
		Cnt      int
	}
	var rows []row
	builder().
		Select("target_id, COUNT(*) AS cnt").
		Where(queryopt.Eq(fieldTargetType, targetType)).
		Where(queryopt.In(fieldTargetId, targetIds)).
		Group("target_id").
		Scan(&rows)
	for _, r := range rows {
		result[r.TargetId] = r.Cnt
	}
	return result
}
