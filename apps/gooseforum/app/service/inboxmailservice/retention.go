package inboxmailservice

import (
	"context"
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

// Each tick performs at most one bounded pass. Repeat every eligibility
// predicate in the write, since a queue row can change state after selection.
func sweepInbox(ctx context.Context, db *gorm.DB, now time.Time, limit int) (sweepResult, error) {
	var result sweepResult
	if limit < 1 {
		return result, nil
	}
	limit = min(limit, 500)
	now = now.UTC()
	terminal := []string{inboxmail.RunStatusCompleted, inboxmail.RunStatusCancelled, inboxmail.RunStatusFailed}
	err := db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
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
		if r.Error != nil {
			return r.Error
		}
		result.Tasks = r.RowsAffected

		window := func() *gorm.DB {
			return tx.Model(&inboxmail.PopupImpressionEntity{}).Where("shown_at < ?", now.Add(-popupRetention))
		}
		ids = window().Select("id").Order("shown_at,id").Limit(limit)
		r = window().Where("id IN (?)", ids).Delete(&inboxmail.PopupImpressionEntity{})
		if r.Error != nil {
			return r.Error
		}
		result.Popups = r.RowsAffected

		// A dispatch checkpoint may include the last recipient's ID.
		runs := func() *gorm.DB {
			return tx.Model(&inboxmail.CampaignRunEntity{}).Where("status IN ? AND finished_at < ? AND cursor <> ''", terminal, now.Add(-cursorRetention))
		}
		ids = runs().Select("id").Order("finished_at,id").Limit(limit)
		r = runs().Where("id IN (?)", ids).Update("cursor", "")
		if r.Error != nil {
			return r.Error
		}
		result.Runs = r.RowsAffected

		var err error
		result.Deliveries, err = inboxmail.AnonymizeExpiredBatchTx(tx, now.Add(-expiredMailRetention), limit)
		return err
	})
	if err != nil {
		return sweepResult{}, err
	}
	return result, nil
}
