package inboxmailservice

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"gorm.io/gorm"
)

const (
	day                  = 24 * time.Hour
	successRetention     = 7 * day
	failureRetention     = 30 * day
	popupRetention       = 30 * day
	cursorRetention      = 30 * day
	expiredMailRetention = 180 * day
)

type sweepResult struct{ Tasks, Popups, Runs, Deliveries int64 }

// Limit both work and time per class. A long queue sweep must not roll back
// unrelated cleanup, or prevent expired deliveries from ever being processed.
func sweepInbox(ctx context.Context, db *gorm.DB, now time.Time, limit int) (sweepResult, error) {
	var result sweepResult
	if limit < 1 {
		return result, nil
	}
	limit = min(limit, 500)
	now = now.UTC()
	terminal := []string{inboxmail.RunStatusCompleted, inboxmail.RunStatusCancelled, inboxmail.RunStatusFailed}
	var failures []error
	sweep := func(name string, count *int64, work func(*gorm.DB) (int64, error)) {
		if ctx.Err() != nil {
			return
		}
		step, cancel := context.WithTimeout(ctx, time.Second)
		defer cancel()
		var committed int64
		err := db.WithContext(step).Transaction(func(tx *gorm.DB) error {
			n, err := work(tx)
			committed = n
			return err
		})
		if err != nil {
			// Keep logs restricted to the fixed stage name and error category.
			reason := "database"
			if errors.Is(err, context.Canceled) || errors.Is(err, context.DeadlineExceeded) || step.Err() != nil {
				reason = "interrupted"
			}
			failures = append(failures, fmt.Errorf("%s: %s", name, reason))
			return
		}
		*count = committed
	}
	sweep("tasks", &result.Tasks, func(tx *gorm.DB) (int64, error) {
		// A paused run keeps a success queue row for resume. Protect every
		// nonterminal run, even when the queue disagrees with its status.
		tasks := func() *gorm.DB {
			ongoing := tx.Model(&inboxmail.CampaignRunEntity{}).Select("1").Where("task_id=task_queue.id AND status NOT IN ?", terminal)
			at := "processed_at < ?"
			if tx.Dialector.Name() == "sqlite" {
				at = "julianday(processed_at) < julianday(?)"
			}
			return tx.Model(&taskQueue.Entity{}).Where("type=? AND NOT EXISTS (?)", DispatchTaskType, ongoing).
				Where("((status=? AND "+at+") OR (status=? AND "+at+"))", taskQueue.StatusSuccess, now.Add(-successRetention), taskQueue.StatusFailed, now.Add(-failureRetention))
		}
		ids := tasks().Select("id").Order("processed_at,id").Limit(limit)
		r := tasks().Where("id IN (?)", ids).Delete(&taskQueue.Entity{})
		return r.RowsAffected, r.Error
	})
	sweep("popups", &result.Popups, func(tx *gorm.DB) (int64, error) {
		window := func() *gorm.DB {
			return tx.Model(&inboxmail.PopupImpressionEntity{}).Where("shown_at < ?", now.Add(-popupRetention))
		}
		ids := window().Select("id").Order("shown_at,id").Limit(limit)
		r := window().Where("id IN (?)", ids).Delete(&inboxmail.PopupImpressionEntity{})
		return r.RowsAffected, r.Error
	})
	sweep("runs", &result.Runs, func(tx *gorm.DB) (int64, error) {
		// A dispatch checkpoint may include the last recipient's ID.
		runs := func() *gorm.DB {
			return tx.Model(&inboxmail.CampaignRunEntity{}).Where("status IN ? AND finished_at < ? AND cursor <> ''", terminal, now.Add(-cursorRetention))
		}
		ids := runs().Select("id").Order("finished_at,id").Limit(limit)
		r := runs().Where("id IN (?)", ids).Update("cursor", "")
		return r.RowsAffected, r.Error
	})
	sweep("deliveries", &result.Deliveries, func(tx *gorm.DB) (int64, error) {
		return inboxmail.AnonymizeExpiredBatchTx(tx, now.Add(-expiredMailRetention), limit)
	})
	if err := ctx.Err(); err != nil {
		failures = append(failures, err)
	}
	return result, errors.Join(failures...)
}
