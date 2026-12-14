package taskQueue

import (
	"time"
)

const tableName = "task_queue"

const InboxDispatchPrefix = "inboxmail.dispatch."

// 任务状态常量
const (
	StatusPending  = 0 // 待处理
	StatusRunning  = 1 // 处理中
	StatusSuccess  = 2 // 处理成功
	StatusFailed   = 3 // 处理失败
	StatusRetrying = 4 // 重试中
)

// LeaseDuration 是任务租约时长（issue #138）。任务被领取时以 processed_at 记录
// 租约起点，worker 执行期间通过 RenewLease 心跳持续续约；超过 LeaseDuration
// 未续约的 Running 任务视为崩溃残留，由 RecoverStaleRunning 回收为 Pending
// 重新领取，避免任务永久卡在 Running。
const LeaseDuration = 10 * time.Minute

type Entity struct {
	DedupKey      *string    `gorm:"column:dedup_key;type:varchar(128);uniqueIndex:idx_task_dedup" json:"-"`
	NextRunAt     *time.Time `gorm:"column:next_run_at;index" json:"nextRunAt,omitempty"`
	ScheduleGroup string     `gorm:"column:schedule_group;type:varchar(64);not null;default:'';index" json:"-"`

	Id          uint64    `gorm:"primaryKey;column:id;autoIncrement;not null;index:idx_search_maintenance_history,where:type = 'search-maintenance';" json:"id"`
	Type        string    `gorm:"column:type;type:varchar(50);not null;uniqueIndex:idx_search_maintenance_active,where:type = 'search-maintenance' AND (status = 0 OR status = 1 OR status = 4);" json:"type"` // 任务类型
	Status      uint8     `gorm:"column:status;not null;default:0;index" json:"status"`                                                                                                                        // 任务状态
	TaskJson    string    `gorm:"column:task_json;type:text;" json:"taskJson"`                                                                                                                                 // 任务数据
	RetryCount  uint8     `gorm:"column:retry_count;not null;default:0;" json:"retryCount"`                                                                                                                    // 重试次数
	LastError   string    `gorm:"column:last_error;type:text;" json:"lastError"`                                                                                                                               // 最后一次错误信息
	CreatedAt   time.Time `gorm:"column:created_at;index;autoCreateTime;<-:create;" json:"createdAt"`
	ProcessedAt time.Time `gorm:"column:processed_at;index:idx_inbox_dispatch_cleanup,where:type = 'inboxmail.dispatch.once'" json:"processedAt"` // 处理时间（时间租约起点）
	// LeaseToken 是本次领取生成的 fencing token（每次领取唯一，不可复用）：
	// RenewLease/UpdateStatusOwned/DeleteOwned 等 CAS 以其为持有者判定依据，
	// 不依赖 processed_at —— 时间戳在 DB 规范化（如 PostgreSQL timestamp(6)）
	// 后可能落在同一精度槽位，旧 worker 的租约值会误匹配新持有者（review P1）。
	// json:"-" 防止 fencing token 泄漏到管理端 API 响应（review S1）。
	LeaseToken string `gorm:"column:lease_token;type:varchar(36);" json:"-"`
}

func (itself *Entity) TableName() string {
	return tableName
}
