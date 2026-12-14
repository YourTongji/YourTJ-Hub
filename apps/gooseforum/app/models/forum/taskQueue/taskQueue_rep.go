package taskQueue

import (
	"errors"
	"strings"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/queryopt"
	"github.com/google/uuid"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

func Create(entity *Entity) error {
	return builder().Create(entity).Error
}

// DeleteOwned 在仍持有租约（status=Running 且 lease_token=token）时删除任务行。
// 仅用于 noop 等时化 dummy 任务（账号枚举防护 #124）消费后清理，避免 task_queue
// 无界增长；真实邮件任务仍保留为 Success 以留存审计痕迹。租约已被回收时静默跳过，
// 防止删除被其他 worker 重新领取的任务。
func DeleteOwned(id uint64, token string) error {
	return builder().
		Where("id = ? AND status = ? AND lease_token = ?", id, StatusRunning, token).
		Delete(&Entity{}).Error
}

// CreateTx 在业务事务内入队（transaction-bound outbox）：
// 任务行与业务写入同事务提交，崩溃前不提交 ⇒ 不产生任务；提交后 ⇒ worker 可消费。
func CreateTx(tx *gorm.DB, entity *Entity) error {
	return tx.Table(tableName).Create(entity).Error
}

// GetPendingTasks 获取待处理的任务
func GetPendingTasks(limit int) (tasks []*Entity) {
	builder().Where(queryopt.In("status", []int{StatusPending, StatusRetrying})).
		Where("next_run_at IS NULL OR next_run_at <= ?", time.Now()).
		Order("id asc").
		Limit(limit).
		Find(&tasks)
	return
}

// typeFamilyQuery 返回 type 列的族匹配谓词（"type LIKE ?", prefix+"%"）。族标识
// 既可能是任务族常量（"webpush."），也可能是历史行上的「族 + id」
// （"webpush.123"）；族常量自带尾点，补上 "%" 后两者都命中，且不会溢出到
// "webpush2." 之类的兄弟族（因此不能去掉尾点）。
func typeFamilyQuery(typePrefix string) (string, string) {
	return "type LIKE ?", typePrefix + "%"
}

// OrderInboxByWait shares the same clock between the dispatch poll and its
// lag monitor. Scheduled and retry tasks wait from their due date. A yielded
// task waits from its last checkpoint, behind work already due, without making
// a lone worker sleep. Keep equal timestamps stable across polling batches.
func OrderInboxByWait(query *gorm.DB) *gorm.DB {
	order := "COALESCE(task_queue.next_run_at, CASE WHEN task_queue.processed_at > task_queue.created_at THEN task_queue.processed_at ELSE task_queue.created_at END)"
	if query.Name() == "sqlite" {
		order = "COALESCE(julianday(task_queue.next_run_at),max(coalesce(julianday(task_queue.processed_at),0),julianday(task_queue.created_at)))"
	}
	return query.Order(order + " ASC,task_queue.id ASC")
}

// GetPendingTasksByType 获取指定类型前缀的待处理任务（按 type 前缀隔离 worker）。
func GetPendingTasksByType(typePrefix string, limit int) (tasks []*Entity) {
	query := builder()
	if typePrefix != "" {
		query = query.Where(typeFamilyQuery(typePrefix))
	}
	if typePrefix == InboxDispatchPrefix {
		query = OrderInboxByWait(query)
	} else {
		query = query.Order("id asc")
	}
	query.Where(queryopt.In("status", []int{StatusPending, StatusRetrying})).
		Where("next_run_at IS NULL OR next_run_at <= ?", time.Now()).
		Limit(limit).
		Find(&tasks)
	return
}

// PendingManagedGroups selects one due job per Agent per polling batch so an
// unhealthy receiver cannot monopolize the queue behind a long same-Agent run.
func PendingManagedGroups(typePrefix string, limit int) (tasks []*Entity) {
	if typePrefix != "agent-webhook." {
		return GetPendingTasksByType(typePrefix, limit)
	}
	clause, like := typeFamilyQuery(typePrefix)
	sub := builder().Select("MIN(id)").Where(clause+" AND status IN (?, ?)", like, StatusPending, StatusRetrying).Where("next_run_at IS NULL OR next_run_at <= ?", time.Now()).Group("schedule_group")
	builder().Where("id IN (?)", sub).Order("id asc").Limit(limit).Find(&tasks)
	return tasks
}

// emailTypeQuery 返回邮件 worker 的类型匹配条件（email.* 前缀 + 存量
// activation/reset_password 白名单）。GetPendingEmailTasks 与
// RecoverStaleEmailTasks 共用，保证"领取"与"回收"两侧谓词一致：存量历史
// 邮件行崩溃后同样能被回收，不会因类型不匹配而永久卡在 Running。
func emailTypeQuery() (clause string, args []any) {
	return "(type LIKE ? OR type IN (?, ?))", []any{"email.%", "activation", "reset_password"}
}

// GetPendingEmailTasks 获取邮件 worker 专属的待处理任务。
// 新任务 type 带 "email." 前缀；存量任务仅 activation/reset_password 两种
// （历史邮件任务），显式白名单避免 export/file-migrate 等无前缀任务被误消费。
func GetPendingEmailTasks(limit int) (tasks []*Entity) {
	clause, args := emailTypeQuery()
	builder().
		Where(clause, args...).
		Where(queryopt.In("status", []int{StatusPending, StatusRetrying})).
		Where("next_run_at IS NULL OR next_run_at <= ?", time.Now()).
		Order("id asc").
		Limit(limit).
		Find(&tasks)
	return
}

// ClaimTask 原子领取任务（issue #138）：仅当任务仍处于 Pending/Retrying 时
// 将其置为 Running，生成新的 fencing token（lease_token，每次领取唯一、不可
// 复用）并以 processed_at 记录租约起点。返回领取后的行，其 LeaseToken 与
// ProcessedAt 为 DB 规范化后的值，供 RenewLease 的 CAS 续租使用。
// 并发 worker 同时领取同一任务时只有一个成功（RowsAffected=1），其余返回
// claimed=false —— 取代原先"查询 pending + 无守卫更新 running"的两步分离，
// 消除多 worker 重复领取与重复外部副作用。
func ClaimTask(id uint64) (Entity, bool, error) { return ClaimTaskWithDB(db.Connect(), id) }

// ClaimTaskWithDB keeps owner semantics usable on isolated migration/PG fixtures.
func ClaimTaskWithDB(conn *gorm.DB, id uint64) (entity Entity, claimed bool, err error) {
	err = conn.Transaction(func(tx *gorm.DB) error {
		res := tx.Table(tableName).
			Where("id = ? AND status IN (?, ?)", id, StatusPending, StatusRetrying).
			Where("next_run_at IS NULL OR next_run_at <= ?", time.Now()).
			Updates(map[string]any{
				"status":       StatusRunning,
				"processed_at": time.Now(),
				"lease_token":  uuid.NewString(),
			})
		if res.Error != nil {
			return res.Error
		}
		if res.RowsAffected != 1 {
			return nil // 已被其他 worker 领取，或状态不可领取
		}
		claimed = true
		return tx.Table(tableName).Where("id = ?", id).First(&entity).Error
	})
	return
}

// RenewLease 续租：仅当任务仍由同一 worker 持有（status=Running 且 lease_token
// 仍为 expectToken，即上次成功写入的 fencing token）时推进租约时间，并返回
// 续租后的租约值（DB 规范化读回，供下一次续租与终态写入的 CAS 使用）。任务
// 若已被回收并被其他 worker 重新领取，lease_token 已更换，续租失败
// （ok=false）—— 调用方应取消处理并放弃后续状态写入，避免与新持有者重复
// 执行外部副作用（租约 fencing）。
func RenewLease(id uint64, expectToken string) (ok bool, lease time.Time, token string, err error) {
	err = db.Connect().Transaction(func(tx *gorm.DB) error {
		res := tx.Table(tableName).
			Where("id = ? AND status = ? AND lease_token = ?", id, StatusRunning, expectToken).
			Updates(map[string]any{"processed_at": time.Now()})
		if res.Error != nil {
			return res.Error
		}
		if res.RowsAffected != 1 {
			return nil // 租约已被回收或状态已变化，不再持有
		}
		ok = true
		var row struct {
			ProcessedAt time.Time
			LeaseToken  string
		}
		if err := tx.Table(tableName).Select("processed_at, lease_token").Where("id = ?", id).Scan(&row).Error; err != nil {
			return err
		}
		lease = row.ProcessedAt
		token = row.LeaseToken
		return nil
	})
	return
}

// UpdateStatusOwned 在仍持有租约（status=Running 且 lease_token=token）时更新
// 任务状态，用于成功/失败/重试终态写入；租约已被回收时静默跳过，避免覆盖新持有者。
func UpdateStatusOwned(id uint64, status uint8, token string, err error) error {
	updates := map[string]any{
		"status":       status,
		"processed_at": time.Now(),
	}
	if err != nil {
		updates["last_error"] = err.Error()
	}
	return builder().
		Where("id = ? AND status = ? AND lease_token = ?", id, StatusRunning, token).
		Updates(updates).Error
}

// IncrementRetryCountOwned 在仍持有租约时递增重试次数。
func IncrementRetryCountOwned(id uint64, token string) error {
	return builder().Exec(
		"UPDATE task_queue SET retry_count = retry_count + 1 WHERE id = ? AND status = ? AND lease_token = ?",
		id, StatusRunning, token,
	).Error
}

// QueryByTypeDesc returns tasks of the given type prefix, newest first.
func QueryByTypeDesc(typePrefix string, limit int) *gorm.DB {
	return builder().
		Where(typeFamilyQuery(typePrefix)).
		Order("id desc").
		Limit(limit)
}

// UpdateTaskJsonOwned 在仍持有租约（status=Running 且 lease_token=token）时
// 更新任务 payload（进度游标等），供长任务 handler 每批写回进度使用；租约
// 已被回收重领时 CAS 不命中（0 行受影响），防止过期 worker 用陈旧游标覆盖
// 新持有者的 task_json（fencing，review P1）。错误仅记录不返回，进度写回
// 不应中断任务本体。
func UpdateTaskJsonOwned(id uint64, token string, taskJSON string) error {
	return builder().
		Where("id = ? AND status = ? AND lease_token = ?", id, StatusRunning, token).
		Update("task_json", taskJSON).Error
}

// GetByID returns a single task by id.
func GetByID(id any) (entity Entity, err error) {
	err = builder().Where("id = ?", id).First(&entity).Error
	return
}

// RecoverStaleRunning 将指定类型前缀下租约过期的 Running 任务恢复为 Pending
// （processed_at 超过 staleAfter 视为进程崩溃残留；正常运行的 worker 会通过
// RenewLease 持续刷新 processed_at，因此不会被误回收）。worker 的每个轮询周期
// 都会调用一次，崩溃遗留任务在租约过期后即可被重新领取，
// 避免任务在 Running 与终态之间永久不可见导致投影更新丢失。
func RecoverStaleRunning(typePrefix string, staleAfter time.Duration) error {
	return RecoverStaleRunningWithDB(db.Connect(), typePrefix, staleAfter)
}

// RecoverStaleRunningWithDB exercises the same stale-lease transition on an
// isolated connection, matching ClaimTaskWithDB.
func RecoverStaleRunningWithDB(conn *gorm.DB, typePrefix string, staleAfter time.Duration) error {
	cutoff := time.Now().Add(-staleAfter)
	return conn.Table(tableName).
		Where(typeFamilyQuery(typePrefix)).
		Where("status = ?", StatusRunning).
		Where("processed_at < ?", cutoff).
		Updates(map[string]any{
			"status":       StatusPending,
			"last_error":   "recovered stale running task (lease expired)",
			"processed_at": time.Now(),
		}).Error
}

// RecoverStaleEmailTasks 将邮件 worker 名下租约过期的 Running 任务恢复为
// Pending。与 GetPendingEmailTasks 使用同一类型谓词（email.* 前缀 +
// activation/reset_password 白名单），因此存量历史邮件行崩溃后同样能被
// 回收重领，不会像仅按前缀回收那样永久卡在 Running。
func RecoverStaleEmailTasks(staleAfter time.Duration) error {
	clause, args := emailTypeQuery()
	cutoff := time.Now().Add(-staleAfter)
	return builder().
		Where(clause, args...).
		Where("status = ?", StatusRunning).
		Where("processed_at < ?", cutoff).
		Updates(map[string]any{
			"status":       StatusPending,
			"last_error":   "recovered stale running task (lease expired)",
			"processed_at": time.Now(),
		}).Error
}

// DeleteTerminalByTypePrefix 删除指定类型前缀下、指定终态集合且 processed_at
// 早于 before 的任务行（有界保留清理，review P2：通知类终态任务只置 Success
// 不清理会让 task_queue 随流量无界增长，放大轮询/备份/迁移成本）。采用
// pluck-then-delete 分批循环（与 networkAccessLog.ExpireBefore 同款），
// 兼容 SQLite/PG；只清理终态行，绝不动 Pending/Retrying/Running。
// 返回累计删除行数。
func DeleteTerminalByTypePrefix(typePrefix string, statuses []int, before time.Time, batch int) (int64, error) {
	if batch <= 0 {
		batch = 500
	}
	var total int64
	for {
		var ids []uint64
		if err := builder().
			Where(typeFamilyQuery(typePrefix)).
			Where("status IN ?", statuses).
			Where("processed_at < ?", before).
			Order("id asc").
			Limit(batch).
			Pluck("id", &ids).Error; err != nil {
			return total, err
		}
		if len(ids) == 0 {
			return total, nil
		}
		res := builder().Where(queryopt.In("id", ids)).Delete(&Entity{})
		if res.Error != nil {
			return total, res.Error
		}
		total += res.RowsAffected
		if int64(len(ids)) < int64(batch) {
			return total, nil
		}
	}
}

// TransitionOwnedTx couples a domain result with its task's fenced transition.
// Returning false requires the caller to roll back all domain writes.
func TransitionOwnedTx(tx *gorm.DB, id uint64, token string, status uint8, due *time.Time, lastError string) (bool, error) {
	r := tx.Model(&Entity{}).Where("id = ? AND status = ? AND lease_token = ?", id, StatusRunning, token).Updates(map[string]any{"status": status, "next_run_at": due, "last_error": lastError, "processed_at": time.Now()})
	return r.RowsAffected == 1, r.Error
}

// FailOwnedTx counts an infrastructure failure together with its fenced task
// transition. Domain owners update their recovery diagnostics in the same tx.
func FailOwnedTx(tx *gorm.DB, id uint64, token string, status uint8, due *time.Time, lastError string) (bool, error) {
	r := tx.Model(&Entity{}).Where("id = ? AND status = ? AND lease_token = ?", id, StatusRunning, token).Updates(map[string]any{
		"status": status, "next_run_at": due, "last_error": lastError,
		"processed_at": time.Now(), "retry_count": gorm.Expr("retry_count + 1"),
	})
	return r.RowsAffected == 1, r.Error
}
func OwnedTx(tx *gorm.DB, id uint64, token string) (bool, error) {
	var n int64
	err := tx.Model(&Entity{}).Where("id = ? AND status = ? AND lease_token = ?", id, StatusRunning, token).Count(&n).Error
	return n == 1, err
}

// RetryOwned persists delay for managed Agent workers; no sleeping worker.
func RetryOwned(id uint64, token string, due time.Time, lastError string, maxAttempts uint8) error {
	return db.Connect().Transaction(func(tx *gorm.DB) error {
		var row Entity
		if err := tx.Where("id = ? AND status = ? AND lease_token = ?", id, StatusRunning, token).First(&row).Error; err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return nil
			}
			return err
		}
		status := uint8(StatusRetrying)
		if row.RetryCount+1 >= maxAttempts {
			status = StatusFailed
		}
		r := tx.Model(&Entity{}).Where("id = ? AND status = ? AND lease_token = ?", id, StatusRunning, token).Updates(map[string]any{"status": status, "next_run_at": due, "retry_count": row.RetryCount + 1, "last_error": lastError, "processed_at": time.Now()})
		return r.Error
	})
}
func ResetTerminalTx(tx *gorm.DB, id uint64, due time.Time) error {
	return tx.Model(&Entity{}).Where("id = ? AND status IN (?, ?)", id, StatusFailed, StatusSuccess).Updates(map[string]any{"status": StatusPending, "retry_count": 0, "next_run_at": due, "last_error": "", "lease_token": ""}).Error
}

// CancelPendingIDsTx leaves already permitted/running attempts in flight.
func CancelPendingIDsTx(tx *gorm.DB, ids []uint64, reason string) error {
	if len(ids) == 0 {
		return nil
	}
	return tx.Model(&Entity{}).Where("id IN ? AND status IN (?, ?)", ids, StatusPending, StatusRetrying).Updates(map[string]any{"status": StatusSuccess, "last_error": reason, "processed_at": time.Now()}).Error
}

// ActivePayloads is a bounded lookup for owner-domain queue indicators.
func ActivePayloads(taskType string, payloads []string) (result []string) {
	if len(payloads) == 0 {
		return
	}
	builder().Where("type = ? AND task_json IN ? AND status IN ?", taskType, payloads, []uint8{StatusPending, StatusRunning, StatusRetrying}).Pluck("task_json", &result)
	return
}

// CreateDeduplicatedTx keeps source/recipient/channel identity unique. It
// reports whether a row was actually inserted: a repeated dedup_key is
// suppressed by ON CONFLICT DO NOTHING and still returns no error, so callers
// that log or trace the enqueue must not treat "no error" as "staged".
func CreateDeduplicatedTx(tx *gorm.DB, entity *Entity) (bool, error) {
	result := tx.Clauses(clause.OnConflict{Columns: []clause.Column{{Name: "dedup_key"}}, DoNothing: true}).Create(entity)
	return result.RowsAffected > 0, result.Error
}

// ThrottlePush reserves a recent low-value group before sending; PostgreSQL
// advisory locks serialize the same group across server workers. The count is
// restricted to typePrefix (the throttled row's own task family) so that a
// future task family reusing the same schedule_group string cannot silently
// suppress this one; an empty prefix counts every family, which preserves the
// behaviour for types that carry no family separator.
func ThrottlePush(id uint64, typePrefix, group string, before time.Time) (bool, error) {
	blocked := false
	err := db.Connect().Transaction(func(tx *gorm.DB) error {
		if tx.Name() == "postgres" {
			if err := tx.Exec("SELECT pg_advisory_xact_lock(hashtext(?))", group).Error; err != nil {
				return err
			}
		}
		query := tx.Model(&Entity{}).
			Where("schedule_group = ? AND id <> ? AND status IN (?, ?) AND processed_at > ?", group, id, StatusRunning, StatusSuccess, before)
		if typePrefix != "" {
			query = query.Where(typeFamilyQuery(typePrefix))
		}
		var count int64
		if err := query.Count(&count).Error; err != nil {
			return err
		}
		if count > 0 {
			blocked = true
			return nil
		}
		return tx.Model(&Entity{}).Where("id = ?", id).Update("schedule_group", group).Error
	})
	return blocked, err
}

// TypePrefix 返回任务类型所属的任务族前缀（"webpush.123" → "webpush."）；
// 类型不含分隔符时返回空串，表示无法归属到某个族。任务族的常量类型
// （"webpush."）本身即该族标识，尾点保留。
func TypePrefix(taskType string) string {
	if index := strings.LastIndex(taskType, "."); index >= 0 {
		return taskType[:index+1]
	}
	return ""
}
