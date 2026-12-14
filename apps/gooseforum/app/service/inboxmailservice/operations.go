package inboxmailservice

import (
	"context"
	"log/slog"
	"sync"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"gorm.io/gorm"
)

type apiSample struct {
	Calls, Errors, Micros, MaxMicros int64
}
type inboxWindow struct {
	Read, Popup                            apiSample
	Granted, AlreadyOwned, Failed, Expired int64
}

var window struct {
	sync.Mutex
	values inboxWindow
}

// Only fixed series are accepted. Do not retain a request, error text, session,
// identity, URL or arbitrary label. The cron sampler swaps windows under lock.
func ObserveMailbox(operation string, status int, duration time.Duration) {
	window.Lock()
	defer window.Unlock()
	var dest *apiSample
	switch operation {
	case "popup-candidate":
		dest = &window.values.Popup
	case "read", "read-all", "detail":
		dest = &window.values.Read
	default:
		return
	}
	dest.Calls++
	if status >= 400 {
		dest.Errors++
	}
	us := duration.Microseconds()
	dest.Micros += us
	dest.MaxMicros = max(dest.MaxMicros, us)
}

func observeClaim(status string) {
	window.Lock()
	defer window.Unlock()
	switch status {
	case inboxmail.ClaimStatusGranted:
		window.values.Granted++
	case inboxmail.ClaimStatusAlreadyOwned:
		window.values.AlreadyOwned++
	case inboxmail.ClaimStatusFailed:
		window.values.Failed++
	case inboxmail.ClaimStatusExpired:
		window.values.Expired++
	}
}

func takeWindow() inboxWindow {
	window.Lock()
	defer window.Unlock()
	current := window.values
	window.values = inboxWindow{}
	return current
}

type queueRef struct {
	CampaignID, RunID, TaskID uint64
	ProcessedAt               time.Time
	CreatedAt                 time.Time
	NextRunAt                 *time.Time
}
type queueSample struct {
	Pending, Retrying, Running, Failed, LagSeconds int64
	Oldest, LastFailure                            queueRef `gorm:"-"`
}

func queueSnapshot(db *gorm.DB, now time.Time) (queueSample, error) {
	var q queueSample
	tasks := func() *gorm.DB { return db.Model(&taskQueue.Entity{}).Where("task_queue.type=?", DispatchTaskType) }
	err := tasks().Select("COUNT(CASE WHEN status=? THEN 1 END) AS pending, COUNT(CASE WHEN status=? THEN 1 END) AS retrying, COUNT(CASE WHEN status=? THEN 1 END) AS running, COUNT(CASE WHEN status=? THEN 1 END) AS failed",
		taskQueue.StatusPending, taskQueue.StatusRetrying, taskQueue.StatusRunning, taskQueue.StatusFailed).Scan(&q).Error
	if err != nil {
		return q, err
	}
	refs := func() *gorm.DB {
		return tasks().Joins("LEFT JOIN inbox_campaign_run r ON r.task_id=task_queue.id").
			Select("task_queue.id AS task_id,task_queue.created_at,task_queue.next_run_at,task_queue.processed_at,r.campaign_id,r.id AS run_id").Limit(1)
	}
	if q.Pending+q.Retrying > 0 {
		// Scheduled letters and retry backoff do not count towards worker lag.
		// A yielded batch goes back to pending without a next_run_at. Its
		// current wait starts at the last checkpoint, not at campaign creation.
		order := "COALESCE(task_queue.next_run_at, CASE WHEN task_queue.processed_at > task_queue.created_at THEN task_queue.processed_at ELSE task_queue.created_at END)"
		if db.Dialector.Name() == "sqlite" {
			order = "COALESCE(julianday(task_queue.next_run_at),max(coalesce(julianday(task_queue.processed_at),0),julianday(task_queue.created_at)))"
		}
		if err := refs().Where("task_queue.status IN ?", []int{taskQueue.StatusPending, taskQueue.StatusRetrying}).
			Order(order + " ASC,task_queue.id ASC").Scan(&q.Oldest).Error; err != nil {
			return q, err
		}
		due := q.Oldest.CreatedAt
		if q.Oldest.NextRunAt != nil {
			due = *q.Oldest.NextRunAt
		} else if q.Oldest.ProcessedAt.After(due) {
			due = q.Oldest.ProcessedAt
		}
		if due.IsZero() || due.After(now) {
			q.Oldest = queueRef{}
		} else {
			q.LagSeconds = int64(now.Sub(due).Seconds())
		}
	}
	if q.Failed > 0 {
		if err := refs().Where("task_queue.status=?", taskQueue.StatusFailed).Order("task_queue.processed_at DESC,task_queue.id DESC").Scan(&q.LastFailure).Error; err != nil {
			return q, err
		}
	}
	return q, nil
}

func logBatch(logger *slog.Logger, campaign, run uint64, created, deduped, failed int64, latency time.Duration, result string) {
	logger.Info("inbox.dispatch.batch", "campaign_id", campaign, "run_id", run, "result", result, "batch_us", latency.Microseconds(), "created", created, "deduped", deduped, "failed", failed)
}

// Monitor and Cleanup run on separate cron entries outside all request paths.
func Monitor() {
	ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
	defer cancel()
	monitorInbox(ctx, dbconnect.Connect(), time.Now().UTC(), slog.Default())
}
func monitorInbox(ctx context.Context, db *gorm.DB, now time.Time, logger *slog.Logger) {
	v := takeWindow()
	logger.Info("inbox.activity", "claim_granted", v.Granted, "claim_already_owned", v.AlreadyOwned, "claim_failed", v.Failed, "claim_expired", v.Expired,
		"popup_calls", v.Popup.Calls, "popup_errors", v.Popup.Errors, "popup_us", v.Popup.Micros, "popup_max_us", v.Popup.MaxMicros,
		"read_calls", v.Read.Calls, "read_errors", v.Read.Errors, "read_us", v.Read.Micros, "read_max_us", v.Read.MaxMicros)
	q, err := queueSnapshot(db.WithContext(ctx), now)
	if err != nil {
		logger.Warn("inbox.queue.unavailable")
		return
	}
	logger.Info("inbox.queue", "pending", q.Pending, "retrying", q.Retrying, "running", q.Running, "failed", q.Failed, "worker_lag_seconds", q.LagSeconds,
		"oldest_task", q.Oldest.TaskID, "oldest_campaign", q.Oldest.CampaignID, "oldest_run", q.Oldest.RunID, "failed_task", q.LastFailure.TaskID, "failed_campaign", q.LastFailure.CampaignID, "failed_run", q.LastFailure.RunID)
}

func Cleanup() {
	ctx, cancel := context.WithTimeout(context.Background(), 4*time.Second)
	defer cancel()
	cleanupInbox(ctx, dbconnect.Connect(), time.Now().UTC(), slog.Default())
}
func cleanupInbox(ctx context.Context, db *gorm.DB, now time.Time, logger *slog.Logger) {
	start := time.Now()
	n, err := sweepInbox(ctx, db, now, 500)
	if err != nil {
		logger.Warn("inbox.cleanup.failed", "stages", err.Error(), "tasks_removed", n.Tasks, "popup_rows_removed", n.Popups, "run_cursors_cleared", n.Runs, "deliveries_anonymized", n.Deliveries, "elapsed_ms", time.Since(start).Milliseconds())
		return
	}
	logger.Info("inbox.cleanup", "tasks_removed", n.Tasks, "popup_rows_removed", n.Popups, "run_cursors_cleared", n.Runs, "deliveries_anonymized", n.Deliveries, "elapsed_ms", time.Since(start).Milliseconds())
}
