package posts

import (
	"context"
	"errors"
	identity "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/anonymousIdentity"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/feed"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/pageutil"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/queryopt"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

func SaveOrCreateById(entity *Entity) int64 {
	if entity.Id == 0 {
		return builder().Create(entity).RowsAffected
	}

	return builder().Save(entity).RowsAffected
}

// SaveNoUpdate persists only the rendered HTML cache columns. It used to save
// the whole row, which let read-time cache rebuilds overwrite a solution mark
// written concurrently by the owner.
func SaveNoUpdate(entity *Entity) error {
	return builder().Where("id = ?", entity.Id).UpdateColumns(map[string]any{
		"rendered_html":    entity.RenderedHTML,
		"rendered_version": entity.RenderedVersion,
	}).Error
}

func Create(entity *Entity) error {
	return builder().Create(entity).Error
}

// CreateTx creates a post inside the caller's content transaction.
// Persona callers must hold the topic lock before taking the private owner lock.
func CreateTx(tx *gorm.DB, entity *Entity) error {
	if err := identity.ValidateWriterTx(tx, entity.UserId, entity.PersonaUID); err != nil {
		return err
	}
	return tx.Table(tableName).Create(entity).Error
}

func Save(entity *Entity) error {
	return builder().Save(entity).Error
}

// SaveTx saves a post inside the caller's content transaction.
// Persona callers must already hold existing post/topic locks.
// is_solution is owned by SetSolutionTx; the Entity field's <-:create tag is
// the primary guard against stale struct saves and this Omit is defense in depth.
func SaveTx(tx *gorm.DB, entity *Entity) error {
	if err := identity.ValidateWriterTx(tx, entity.UserId, entity.PersonaUID); err != nil {
		return err
	}
	return tx.Table(tableName).Omit("is_solution").Save(entity).Error
}

func Get(id uint64) (entity Entity) {
	builder().First(&entity, id)
	return
}

// GetWithContext is the cancellable worker/request variant of Get.
func GetWithContext(ctx context.Context, id uint64) (entity Entity, err error) {
	err = db.ConnectContext(ctx).Table(tableName).First(&entity, id).Error
	return
}

// GetContentsByIDsContext reads only the content needed by maintenance commands.
func GetContentsByIDsContext(ctx context.Context, ids []uint64) (map[uint64]string, error) {
	contents := make(map[uint64]string, len(ids))
	if len(ids) == 0 {
		return contents, nil
	}
	var posts []Entity
	err := db.ConnectContext(ctx).Table(tableName).Select("id", "content").Where("id IN ?", ids).Find(&posts).Error
	if err != nil {
		return nil, err
	}
	for _, post := range posts {
		contents[post.Id] = post.Content
	}
	return contents, nil
}

func GetMaxId() uint64 {
	var entity Entity
	builder().Order(queryopt.Desc("id")).Limit(1).First(&entity)
	return entity.Id
}

func GetByIds(ids []uint64) (entities []*Entity) {
	if len(ids) == 0 {
		return
	}
	builder().Where("id in ?", ids).Find(&entities)
	return
}

func GetMapByIds(ids []uint64) map[uint64]*Entity {
	return GetMapByIdsContext(context.Background(), ids)
}

func GetMapByIdsContext(ctx context.Context, ids []uint64) map[uint64]*Entity {
	result, _ := GetMapByIdsWithError(ctx, ids)
	return result
}

func GetMapByIdsWithError(ctx context.Context, ids []uint64) (map[uint64]*Entity, error) {
	var list []*Entity
	if len(ids) > 0 {
		if err := builder().WithContext(ctx).Where("id in ?", ids).Find(&list).Error; err != nil {
			return nil, err
		}
	}
	result := make(map[uint64]*Entity, len(list))
	for _, item := range list {
		if item != nil {
			result[item.Id] = item
		}
	}
	return result, nil
}

// GetMapByIdsUnscoped 返回含已删除（软删）在内的回复 map。
// 举报审核需要基于快照继续处理已被作者删除的目标，不能因软删过滤而丢失。
func GetMapByIdsUnscoped(ids []uint64) map[uint64]*Entity {
	var list []*Entity
	if len(ids) == 0 {
		return map[uint64]*Entity{}
	}
	builder().Unscoped().Where("id in ?", ids).Find(&list)
	result := make(map[uint64]*Entity, len(list))
	for _, item := range list {
		if item != nil {
			result[item.Id] = item
		}
	}
	return result
}

func UpdateProcessStatus(id uint64, processStatus int8) error {
	return db.Connect().Transaction(func(tx *gorm.DB) error { return UpdateProcessStatusTx(tx, id, processStatus) })
}

// UpdateProcessStatusTx updates moderation state inside a caller-owned
// transaction.
func UpdateProcessStatusTx(tx *gorm.DB, id uint64, processStatus int8) error {
	result := tx.Table(tableName).Where(queryopt.Eq("id", id)).Update("process_status", processStatus)
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	if err := markPostProjectionTx(tx, id); err != nil {
		return err
	}
	return syncTopicSolvedAfterPostChangeTx(tx, id)

}

// ResetPendingReview 作废待审状态：将 process_status 复位为正常。
// 内容被删除后不应继续停留在管理审核队列（PRD R1），避免"已删除+待审"
// 语义叠加导致审核队列出现幽灵项。
func ResetPendingReview(id uint64) error {
	return builder().Unscoped().Where(queryopt.Eq("id", id)).Update("process_status", ProcessStatusNormal).Error
}

// ResetPendingReviewTx resets moderation state as part of the delete transaction.
func ResetPendingReviewTx(tx *gorm.DB, id uint64) error {
	return tx.Table(tableName).Unscoped().Where(queryopt.Eq("id", id)).Where("latest_revision_id = 0").
		Update("process_status", ProcessStatusNormal).Error
}

// UpdateWikiSyncedContentTx 事务内只更新由 wiki 修订派生的首楼字段
// （正文/渲染/版本/待审状态/水印/更新时间）。不得整行保存事务外读取的
// 帖子——整行 Save 会把并发回复写入的统计字段回写成旧值（review High）。
func UpdateWikiSyncedContentTx(tx *gorm.DB, entity *Entity) error {
	return tx.Table(tableName).Where(queryopt.Eq("id", entity.Id)).
		Updates(map[string]any{
			"content":                 entity.Content,
			"rendered_html":           entity.RenderedHTML,
			"rendered_version":        entity.RenderedVersion,
			"process_status":          entity.ProcessStatus,
			"wiki_synced_revision_no": entity.WikiSyncedRevisionNo,
			"updated_at":              time.Now(),
		}).Error
}

// UnscopedGet 返回含已删除（软删）在内的回复，供恢复/清理/审计使用。
func UnscopedGet(id uint64) (entity Entity) {
	builder().Unscoped().First(&entity, id)
	return
}

// GetUnscopedTx returns a post with a row lock held by the caller's transaction.
// Delete and reward transitions must inspect the same post state before either
// side of the transition is committed.
func GetUnscopedTx(tx *gorm.DB, id uint64) (entity Entity, err error) {
	err = tx.Table(tableName).Unscoped().
		Clauses(clause.Locking{Strength: "UPDATE"}).
		Where(queryopt.Eq("id", id)).Take(&entity).Error
	return
}

// HasChildren 判断回复是否存在未被删除的子回复（reply_to_post_id 指向它）。
func HasChildren(postId uint64) bool {
	var count int64
	builder().
		Where(queryopt.Eq("reply_to_post_id", postId)).
		Where("deleted_at IS NULL").
		Count(&count)
	return count > 0
}

// HasChildrenTx checks for active children inside the caller's transaction.
func HasChildrenTx(tx *gorm.DB, postID uint64) (bool, error) {
	var count int64
	if err := tx.Table(tableName).
		Where(queryopt.Eq("reply_to_post_id", postID)).
		Where("deleted_at IS NULL").Count(&count).Error; err != nil {
		return false, err
	}
	return count > 0, nil
}

// GetUserDeletedPage 分页返回用户已删除的回复（含软删行与墓碑态行）。
// 使用纯 id 倒序 + id 游标，与 topics 版本保持一致：deleted_at/updated_at 排序
// 在跨数据库时对 NULL 方向不一致（Postgres 默认 NULLS FIRST），且时间并列或
// 墓碑行时间变化会导致按 id 游标翻页漏项。
func GetUserDeletedPage(userId uint64, cursorID uint64, limit int) (entities []Entity) {
	b := builder().Unscoped().
		Where(queryopt.Eq("user_id", userId)).
		Where(queryopt.In("visibility_status", []string{VisibilityUserDeleted, VisibilityModeratorRemoved})).
		Where(queryopt.Ne("retention_status", RetentionPurged))
	if cursorID != 0 {
		b = b.Where(queryopt.Lt("id", cursorID))
	}
	b.Order(queryopt.Desc("id")).
		Limit(pageutil.BoundPageSize(limit) + 1).
		Find(&entities)
	return
}

// ExpireRecoverable 返回超过恢复窗口仍为 RECOVERABLE 的回复（含软删行与墓碑态行）。
// 墓碑态行无 deleted_at，使用 updated_at 作为删除时刻的近似。
func ExpireRecoverable(before time.Time, limit int) (entities []Entity) {
	builder().Unscoped().
		Where(queryopt.Eq("retention_status", RetentionRecoverable)).
		Where(queryopt.In("visibility_status", []string{VisibilityUserDeleted, VisibilityModeratorRemoved})).
		Where("COALESCE(deleted_at, updated_at) < ?", before).
		Limit(limit).
		Find(&entities)
	return
}

// MarkUserDeleted 将回复标记为用户删除，进入 30 天恢复窗口。
// PURGED 是终态（MADR-0021）：终态行不得被改写回 RECOVERABLE（review nit，
// 与 topics 侧守卫对齐）；未命中返回未找到错误，防御未来新调用方漏判——
// DeletePostByUser 的幂等分支仍在其上层先行处理。
func MarkUserDeleted(id uint64, deletedBy uint64, reason string) error {
	return db.Connect().Transaction(func(tx *gorm.DB) error { return MarkUserDeletedTx(tx, id, deletedBy, reason) })
}

// MarkUserDeletedTx marks a post as user-deleted in the caller's transaction.
func MarkUserDeletedTx(tx *gorm.DB, id uint64, deletedBy uint64, reason string) error {
	return markDeletedTx(tx, id, VisibilityUserDeleted, deletedBy, reason, true)
}

// MarkUserDeletedKeepVisible 标记回复为用户删除但保留行可见（墓碑态）：
// 用于"存在子回复"的场景，讨论树需要保留该行以维持结构，正文由前端渲染为占位。
// 墓碑态行不置 deleted_at（保持讨论树可见），以 updated_at 作为删除时刻的近似：
// 必须显式写入 updated_at=now（builder() 走 Table()，GORM 的 Updates(map) 不会自动
// 填充 autoUpdateTime），否则 30 天恢复窗口会按最后一次编辑时间判定而立即失效。
// PURGED 是终态（MADR-0021）：守卫拒绝改写终态行（与 topics 侧对齐）。
func MarkUserDeletedKeepVisible(id uint64, deletedBy uint64, reason string) error {
	return db.Connect().Transaction(func(tx *gorm.DB) error { return MarkUserDeletedKeepVisibleTx(tx, id, deletedBy, reason) })
}

// MarkUserDeletedKeepVisibleTx marks a post as a user-deleted tombstone in the
// caller's transaction.
func MarkUserDeletedKeepVisibleTx(tx *gorm.DB, id uint64, deletedBy uint64, reason string) error {
	return markDeletedTx(tx, id, VisibilityUserDeleted, deletedBy, reason, false)
}

// MarkDeletedKeepVisible 标记回复为删除但保留行可见（墓碑态），visibility 区分用户/管理员来源。
// PURGED 是终态（MADR-0021）：守卫拒绝改写终态行；调用方（DeleteTopicAs 话题级联）
// 只处理 RECOVERABLE 阶段的首楼，守卫仅防御未来新调用方漏判。
func MarkDeletedKeepVisible(id uint64, visibility string, deletedBy uint64, reason string) error {
	if visibility == "" {
		visibility = VisibilityUserDeleted
	}
	return db.Connect().Transaction(func(tx *gorm.DB) error { return markDeletedTx(tx, id, visibility, deletedBy, reason, false) })
}

// MarkModeratorRemoved 将回复标记为管理员删除，作者不可自行恢复。
// PURGED 是终态（MADR-0021）：终态行不得被改写回 RECOVERABLE（review nit）；
// 未命中返回未找到错误，DeletePostAsModerator 的幂等分支在其上层先行处理。
func MarkModeratorRemoved(id uint64, deletedBy uint64, reason string) error {
	return db.Connect().Transaction(func(tx *gorm.DB) error { return MarkModeratorRemovedTx(tx, id, deletedBy, reason) })
}

// MarkModeratorRemovedTx marks a post as moderator-deleted in the caller's
// transaction.
func MarkModeratorRemovedTx(tx *gorm.DB, id uint64, deletedBy uint64, reason string) error {
	return markDeletedTx(tx, id, VisibilityModeratorRemoved, deletedBy, reason, true)
}

func markDeletedTx(tx *gorm.DB, id uint64, visibility string, deletedBy uint64, reason string, setDeletedAt bool) error {
	values := map[string]any{
		"visibility_status": visibility,
		"retention_status":  RetentionRecoverable,
		"deleted_by":        deletedBy,
		"delete_reason":     reason,
	}
	if setDeletedAt {
		values["deleted_at"] = time.Now()
	} else {
		values["updated_at"] = time.Now()
	}
	// PURGED 是终态（MADR-0021）：守卫拒绝把终态行改写回 RECOVERABLE；
	// 调用方（DeletePostByUser/DeletePostAsModerator）的幂等分支先行处理，
	// 本守卫仅防御未来新调用方漏判（与 topics 侧 markDeletedTransition 对齐）。
	result := tx.Table(tableName).Unscoped().
		Where(queryopt.Eq("id", id)).
		Where(queryopt.Ne("retention_status", RetentionPurged)).
		Updates(values)
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	if err := markPostProjectionTx(tx, id); err != nil {
		return err
	}
	return syncTopicSolvedAfterPostChangeTx(tx, id)
}

// SoftDeleteByIDs 按回复 ID 列表软删（级联删除），返回受影响行数。
// 只处理删除瞬间已经收集到的活跃回复，避免删除动作与并发新回复之间的
// TOCTOU 竞态把"读取之后才写入"的回复一并软删并递减其统计。
func SoftDeleteByIDs(ids []uint64, deletedBy uint64, reason string, visibility string) int64 {
	if len(ids) == 0 {
		return 0
	}
	if visibility == "" {
		visibility = VisibilityUserDeleted
	}
	return builder().Unscoped().
		Where(queryopt.In("id", ids)).
		Where("deleted_at IS NULL").
		Updates(map[string]any{
			"deleted_at":        time.Now(),
			"visibility_status": visibility,
			"retention_status":  RetentionRecoverable,
			"deleted_by":        deletedBy,
			"delete_reason":     reason,
		}).RowsAffected
}

// Restore 恢复回复：清除软删标记并回到正常生命周期。
func Restore(id uint64) error {
	return db.Connect().Transaction(func(tx *gorm.DB) error {
		return RestoreTx(tx, id)
	})
}

// RestoreTx restores a post and its projection inside the caller's transaction.
func RestoreTx(tx *gorm.DB, id uint64) error {
	result := tx.Table(tableName).Unscoped().Where(queryopt.Eq("id", id)).
		Where(queryopt.In("visibility_status", []string{VisibilityUserDeleted, VisibilityModeratorRemoved})).
		Where(queryopt.Eq("retention_status", RetentionRecoverable)).
		Updates(map[string]any{
			"deleted_at":        gorm.Expr("NULL"),
			"visibility_status": VisibilityActive,
			"retention_status":  RetentionNormal,
			"deleted_by":        0,
			"delete_reason":     "",
		})
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	if err := markPostProjectionTx(tx, id); err != nil {
		return err
	}
	return syncTopicSolvedAfterPostChangeTx(tx, id)
}

// MarkPurged 标记回复为已永久删除（不再可恢复，仅审计可查）。
// 删除终态为数据保留（MADR-0021，issue #555）：只做状态翻转，正文与版本快照
// 保留在库中供管理员取证（view-deleted-content，理由+双审计）。用户侧读路径
// 全部按 visibility_status 过滤，PURGED 行不可见，体验仍是"删除即删除"。
func MarkPurged(id uint64) error {
	result := builder().Unscoped().Where(queryopt.Eq("id", id)).
		Where(queryopt.Eq("retention_status", RetentionRecoverable)).
		Where(queryopt.In("visibility_status", []string{VisibilityUserDeleted, VisibilityModeratorRemoved})).
		Updates(map[string]any{
			"deleted_at":       time.Now(),
			"retention_status": RetentionPurged,
		})
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	return nil
}

// MarkPurgedOwned permits the topic owner purge path to purge an ACTIVE reply
// while still requiring ownership and a lifecycle state that has not already
// been purged. Body fields are kept (data-retention final state, MADR-0021).
// ACTIVE replies additionally flip to USER_DELETED so the purged row leaves
// every ACTIVE-visibility read path（我的内容列表/楼层窗口/#492 可见性级联），
// while the audited forensic view still returns it（review P2）；已处于
// USER_DELETED/MODERATOR_REMOVED 的行保持原删除来源语义不变。
func MarkPurgedOwned(id uint64, ownerID uint64) error {
	return db.Connect().Transaction(func(tx *gorm.DB) error {
		result := tx.Table(tableName).Unscoped().Where(queryopt.Eq("id", id)).
			Where(queryopt.Eq("user_id", ownerID)).
			Where(queryopt.In("visibility_status", []string{VisibilityActive, VisibilityUserDeleted, VisibilityModeratorRemoved})).
			Where(queryopt.Ne("retention_status", RetentionPurged)).
			Updates(map[string]any{
				"deleted_at":       time.Now(),
				"retention_status": RetentionPurged,
				"visibility_status": gorm.Expr(
					"CASE WHEN visibility_status = ? THEN ? ELSE visibility_status END",
					VisibilityActive, VisibilityUserDeleted,
				),
			})
		if result.Error != nil {
			return result.Error
		}
		if result.RowsAffected == 0 {
			return gorm.ErrRecordNotFound
		}
		if err := markPostProjectionTx(tx, id); err != nil {
			return err
		}
		return syncTopicSolvedAfterPostChangeTx(tx, id)
	})
}

// MarkPrivacyErased immediately hides a user's reply and makes it unrecoverable.
// This is the backend fallback of the postless-topic cascade takedown
// (issue #492); the visibility state stays distinct from moderator removal so
// governance records can distinguish the origin. Body fields are kept for
// forensic access (MADR-0021).
func MarkPrivacyErased(id uint64, erasedBy uint64, reason string) error {
	return db.Connect().Transaction(func(tx *gorm.DB) error {
		if err := tx.Table(tableName).Unscoped().Where(queryopt.Eq("id", id)).Updates(map[string]any{
			"deleted_at":        time.Now(),
			"visibility_status": VisibilityAccountAnonymized,
			"retention_status":  RetentionPurged,
			"deleted_by":        erasedBy,
			"delete_reason":     reason,
		}).Error; err != nil {
			return err
		}
		if err := markPostProjectionTx(tx, id); err != nil {
			return err
		}
		return syncTopicSolvedAfterPostChangeTx(tx, id)
	})
}

// ListUnscopedByTopicID 返回某话题下全部回复（含已软删行），用于级联恢复/统计。
func ListUnscopedByTopicID(topicID uint64, list *[]*Entity) error {
	return builder().Unscoped().
		Where(queryopt.Eq("topic_id", topicID)).
		Order(queryopt.Asc("post_no")).
		Order(queryopt.Asc("id")).
		Find(list).Error
}

// ListByTopicID 返回某话题下未删除的回复。
func ListByTopicID(topicID uint64, list *[]*Entity) error {
	return builder().
		Where(queryopt.Eq("topic_id", topicID)).
		Order(queryopt.Asc("post_no")).
		Order(queryopt.Asc("id")).
		Find(list).Error
}

// HasVisibleByTopicID 判断话题下是否仍存在未被软删的楼层（与详情页楼层查询同口径：
// deleted_at IS NULL）。删除/擦除唯一可见楼层后，话题应联动下架（issue #492）。
func HasVisibleByTopicID(topicID uint64) (bool, error) {
	var count int64
	err := builder().
		Where(queryopt.Eq("topic_id", topicID)).
		Where("deleted_at IS NULL").
		Count(&count).Error
	return count > 0, err
}

// GetActiveByUserPage 分页返回本人仍公开（ACTIVE、post_no>1）的回复（PRD R9）。
func GetActiveByUserPage(userId uint64, cursorID uint64, limit int) (entities []Entity) {
	b := builder().
		Where(queryopt.Eq("user_id", userId)).
		Where(queryopt.Gt("post_no", 1)).
		Where(queryopt.Eq("visibility_status", VisibilityActive))
	if cursorID != 0 {
		b = b.Where(queryopt.Lt("id", cursorID))
	}
	b.Order(queryopt.Desc("id")).
		Limit(pageutil.BoundPageSize(limit) + 1).
		Find(&entities)
	return
}

// GetPublicRepliesByUserBeforeID returns cursor-paginated public, non-anonymous
// replies authored by userId in public active topics (newest id first).
// Callers typically request pageSize+1 rows to compute hasNext.
func GetPublicRepliesByUserBeforeID(userId uint64, cursorID uint64, limit int) (entities []*Entity, err error) {
	if limit <= 0 {
		return []*Entity{}, nil
	}
	b := builder().
		Where(queryopt.Eq("user_id", userId)).
		Where(queryopt.Gt("post_no", 1)).
		Where(queryopt.Eq("process_status", ProcessStatusNormal)).
		Where(queryopt.Eq("visibility_status", VisibilityActive)).
		Where("deleted_at IS NULL").
		Where("persona_uid = ''").
		Where("is_anonymous = ?", false).
		Where("topic_id IN (SELECT id FROM topics WHERE status = 1 AND process_status = 0 AND visibility_status = ? AND deleted_at IS NULL)", VisibilityActive)
	if cursorID != 0 {
		b = b.Where(queryopt.Lt("id", cursorID))
	}
	err = b.Order(queryopt.Desc("id")).
		Limit(limit).
		Find(&entities).Error
	return
}

// RestoreCascadeDeletedByTopicID restores only user-deleted rows changed by
// the current topic deletion operation. Moderator removals and independently
// deleted replies remain untouched.
func RestoreCascadeDeletedByTopicID(topicID uint64, deletedBy uint64, deleteReason string) int64 {
	return RestoreCascadeDeletedByTopicIDWithVisibility(topicID, deletedBy, deleteReason, VisibilityUserDeleted)
}

// RestoreCascadeDeletedByTopicIDWithVisibility 按指定删除来源恢复话题级联删除的回复。
// 只恢复"本次删除操作"标记的行（deleted_by + delete_reason 精确匹配），
// 独立删除的回复与管理端删除不随作者恢复；管理端恢复话题时传 MODERATOR_REMOVED。
func RestoreCascadeDeletedByTopicIDWithVisibility(topicID uint64, deletedBy uint64, deleteReason string, visibility string) int64 {
	var affected int64
	err := db.Connect().Transaction(func(tx *gorm.DB) error {
		result := tx.Table(tableName).Unscoped().
			Where(queryopt.Eq("topic_id", topicID)).
			Where("deleted_at IS NOT NULL").
			Where(queryopt.Eq("visibility_status", visibility)).
			Where(queryopt.Eq("retention_status", RetentionRecoverable)).
			Where(queryopt.Eq("deleted_by", deletedBy)).
			Where(queryopt.Eq("delete_reason", deleteReason)).
			Updates(map[string]any{
				"deleted_at":        gorm.Expr("NULL"),
				"visibility_status": VisibilityActive,
				"retention_status":  RetentionNormal,
				"deleted_by":        0,
				"delete_reason":     "",
			})
		if result.Error != nil {
			return result.Error
		}
		affected = result.RowsAffected
		if affected == 0 {
			return nil
		}
		if err := feed.MarkProjectionTx(tx, topicID); err != nil {
			return err
		}
		return SyncTopicSolvedTx(tx, topicID)
	})
	if err != nil {
		return 0
	}
	return affected
}

// WindowViewer limits pending replies before pagination without changing deletion placeholders.
type WindowViewer struct {
	UserID      uint64
	CanModerate bool
}

func windowBuilder(viewer []WindowViewer) *gorm.DB {
	query := builder()
	if len(viewer) == 0 || viewer[0].CanModerate {
		return query
	}
	if viewer[0].UserID == 0 {
		return query.Where("process_status <> ?", ProcessStatusPending)
	}
	return query.Where("(process_status <> ? OR user_id = ?)", ProcessStatusPending, viewer[0].UserID)
}

func GetFirstPageByTopicId(topicId uint64) (entities []*Entity) {
	builder().
		Where(queryopt.Eq("topic_id", topicId)).
		Limit(20).
		Order(queryopt.Asc("post_no")).
		Order(queryopt.Asc("id")).
		Find(&entities)
	return
}

func GetNormalByTopicPostNoAfter(topicID uint64, afterPostNo uint64, limit int) (entities []*Entity, err error) {
	if limit <= 0 {
		return []*Entity{}, nil
	}
	err = builder().
		Where(queryopt.Eq("topic_id", topicID)).
		Where(queryopt.Eq("process_status", ProcessStatusNormal)).
		Where(queryopt.Eq("visibility_status", VisibilityActive)).
		Where(queryopt.Gt("post_no", afterPostNo)).
		Order(queryopt.Asc("post_no")).
		Order(queryopt.Asc("id")).
		Limit(limit).
		Find(&entities).Error
	return
}

func GetByTopicPostNoAfter(topicId uint64, postNo uint64, limit int, viewer ...WindowViewer) (entities []*Entity) {
	windowBuilder(viewer).
		Where(queryopt.Eq("topic_id", topicId)).
		Where(queryopt.Gt("post_no", postNo)).
		Limit(limit).
		Order(queryopt.Asc("post_no")).
		Order(queryopt.Asc("id")).
		Find(&entities)
	return
}

func GetByTopicPostNoBefore(topicId uint64, postNo uint64, limit int, viewer ...WindowViewer) (entities []*Entity) {
	windowBuilder(viewer).
		Where(queryopt.Eq("topic_id", topicId)).
		Where(queryopt.Lt("post_no", postNo)).
		Limit(limit).
		Order(queryopt.Desc("post_no")).
		Order(queryopt.Desc("id")).
		Find(&entities)
	reversePosts(entities)
	return
}

func GetByTopicPostNoAtOrAfter(topicId uint64, postNo uint64, viewer ...WindowViewer) (entity Entity, ok bool) {
	err := windowBuilder(viewer).
		Where(queryopt.Eq("topic_id", topicId)).
		Where(queryopt.Ge("post_no", postNo)).
		Order(queryopt.Asc("post_no")).
		Order(queryopt.Asc("id")).
		First(&entity).Error
	return entity, err == nil
}

// GetByTopicPostNoAtOrAfterContext is the cancellable variant used by search
// projection workers when a topic has no valid first-post pointer.
func GetByTopicPostNoAtOrAfterContext(ctx context.Context, topicID uint64, postNo uint64) (entity Entity, ok bool) {
	err := db.ConnectContext(ctx).Table(tableName).
		Where(queryopt.Eq("topic_id", topicID)).
		Where(queryopt.Ge("post_no", postNo)).
		Order(queryopt.Asc("post_no")).
		Order(queryopt.Asc("id")).
		First(&entity).Error
	return entity, err == nil
}

func GetByTopicPostNoAtOrBefore(topicId uint64, postNo uint64, viewer ...WindowViewer) (entity Entity, ok bool) {
	err := windowBuilder(viewer).
		Where(queryopt.Eq("topic_id", topicId)).
		Where(queryopt.Le("post_no", postNo)).
		Order(queryopt.Desc("post_no")).
		Order(queryopt.Desc("id")).
		First(&entity).Error
	return entity, err == nil
}

func GetLastByTopicID(topicID uint64) (entity Entity, ok bool) {
	err := builder().
		Where(queryopt.Eq("topic_id", topicID)).
		Order(queryopt.Desc("post_no")).
		Order(queryopt.Desc("id")).
		First(&entity).Error
	return entity, err == nil
}

func GetMaxPostNoByTopicId(topicId uint64) uint64 {
	var entity Entity
	err := builder().
		Where(queryopt.Eq("topic_id", topicId)).
		Order(queryopt.Desc("post_no")).
		Order(queryopt.Desc("id")).
		Limit(1).
		First(&entity).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return 0
	}
	return entity.PostNo
}

func GetByTopicIdAfter(topicId uint64, id uint64, limit int, viewer ...WindowViewer) (entities []*Entity) {
	windowBuilder(viewer).
		Where(queryopt.Eq("topic_id", topicId)).
		Where(queryopt.Gt("id", id)).
		Limit(limit).
		Order(queryopt.Asc("id")).
		Find(&entities)
	return
}

func GetByTopicIdBefore(topicId uint64, id uint64, limit int, viewer ...WindowViewer) (entities []*Entity) {
	windowBuilder(viewer).
		Where(queryopt.Eq("topic_id", topicId)).
		Where(queryopt.Lt("id", id)).
		Limit(limit).
		Order(queryopt.Desc("id")).
		Find(&entities)
	reversePosts(entities)
	return
}

func reversePosts(entities []*Entity) {
	for i, j := 0, len(entities)-1; i < j; i, j = i+1, j-1 {
		entities[i], entities[j] = entities[j], entities[i]
	}
}

// PagePendingReview 列出待审（ProcessStatus=2）的回复。
func PagePendingReview(page, pageSize int) struct {
	Page     int
	PageSize int
	Total    int64
	Data     []Entity
} {
	return PagePendingReviewInCategories(page, pageSize, nil)
}

// PagePendingReviewInCategories 同 PagePendingReview，categoryIDs 非空时只列出
// 所属话题在这些分类内的待审回复（前台版主按管辖分类审核，issue #975）。
func PagePendingReviewInCategories(page, pageSize int, categoryIDs []uint64) struct {
	Page     int
	PageSize int
	Total    int64
	Data     []Entity
} {
	var list []Entity
	page = max(page-1, 0)
	pageSize = pageutil.BoundPageSize(pageSize)
	b := builder().
		Where("(process_status = ? OR latest_revision_id IN (SELECT id FROM post_revisions WHERE process_status = ?))", ProcessStatusPending, ProcessStatusPending).
		Where("post_no > 1 AND visibility_status = ?", VisibilityActive).
		Where("topic_id IN (SELECT id FROM topics WHERE status = 1 AND visibility_status = ? AND deleted_at IS NULL)", VisibilityActive).
		// wiki 首楼由 wiki 修订审核队列管理，不进入论坛审核（review N1，
		// 避免绕过 wiki 修订流程直接审核/拒绝）；wiki 分站评论（post_no>1）仍走论坛审核队列。
		// 字面量 0 == topics.TopicTypeForum（论坛话题）。不能 import topics：
		// topics 的测试包已 import posts，反向导入会构成测试编译环。
		Where("(topic_id IN (SELECT id FROM topics WHERE topic_type = ?) OR post_no > ?)", 0, 1)
	if len(categoryIDs) > 0 {
		b = b.Where("topic_id IN (SELECT topic_id FROM topic_category_index WHERE category_id IN ? AND effective = ?)", categoryIDs, 1)
	}
	b = b.Order(queryopt.Desc("id"))
	var total int64
	b.Session(&gorm.Session{}).Count(&total)
	b.Limit(pageSize).Offset(pageSize * page).Find(&list)
	return struct {
		Page     int
		PageSize int
		Total    int64
		Data     []Entity
	}{Page: page + 1, PageSize: pageSize, Total: total, Data: list}
}

// GetCurrentTx reads current source metadata without taking a second post lock.
// Callers holding the topic lock serialize against first-post moderation commits.
func GetCurrentTx(tx *gorm.DB, id uint64) (Entity, error) {
	var e Entity
	err := tx.Unscoped().Where("id = ?", id).Take(&e).Error
	return e, err
}

func TopicPostIDsTx(tx *gorm.DB, topicID uint64) ([]uint64, error) {
	var ids []uint64
	err := tx.Unscoped().Model(&Entity{}).Where("topic_id = ?", topicID).Order("id ASC").Pluck("id", &ids).Error
	return ids, err
}

// TailAuthorIDsTx returns the author ids of the newest visible posts in a
// topic, newest first. Agent broadcast loop detection reads only this tail.
func TailAuthorIDsTx(tx *gorm.DB, topicID, throughPostNo uint64, limit int) ([]uint64, error) {
	var ids []uint64
	err := tx.Model(&Entity{}).Where("topic_id = ? AND post_no <= ? AND process_status = ? AND visibility_status = ? AND retention_status <> ? AND is_anonymous = ?", topicID, throughPostNo, ProcessStatusNormal, VisibilityActive, RetentionPurged, false).Order("post_no DESC").Limit(limit).Pluck("user_id", &ids).Error
	return ids, err
}

// SetAgentEventDepthTx stamps causal depth when a new Agent write is accepted,
// before capturing publication. Later edits and event result updates leave it intact.
func SetAgentEventDepthTx(tx *gorm.DB, postID uint64, depth int) error {
	return tx.Model(&Entity{}).Where("id = ?", postID).Update("agent_event_depth", depth).Error
}

// GetPushSource rechecks visibility and anonymity without loading the post body.
func GetPushSource(id, topicID uint64) (Entity, error) {
	var source Entity
	err := builder().Select("id", "user_id", "persona_uid", "is_anonymous").
		Where("id = ? AND topic_id = ? AND process_status = ? AND visibility_status = ? AND retention_status <> ? AND deleted_at IS NULL", id, topicID, ProcessStatusNormal, VisibilityActive, RetentionPurged).
		First(&source).Error
	return source, err
}
