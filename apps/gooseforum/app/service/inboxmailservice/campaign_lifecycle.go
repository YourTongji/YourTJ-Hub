package inboxmailservice

import (
	"encoding/json"
	"errors"
	"fmt"
	"strconv"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
)

const (
	DispatchTaskType = taskQueue.InboxDispatchPrefix + "once"
	ActionPublish    = "publish"
	ActionPause      = "pause"
	ActionResume     = "resume"
	ActionCancel     = "cancel"
	ActionRetract    = "retract"
)

type CampaignAction struct {
	ID          uint64 `json:"id"`
	Revision    uint64 `json:"revision"`
	ConfirmHash string `json:"confirmHash"`
}

type dispatchPayload struct {
	CampaignID uint64 `json:"campaignId"`
	RunID      uint64 `json:"runId"`
}

// Campaign -> run -> queue is also the worker lock order. Revoking a lease
// while holding the campaign lock fences any batch that has not committed.
func applyCampaignTransition(db *gorm.DB, actor uint64, action string, input CampaignAction, now time.Time) (CampaignReceipt, error) {
	if actor == 0 || input.ID == 0 || input.Revision == 0 || now.IsZero() {
		return CampaignReceipt{}, ErrInvalidCampaign
	}
	now = now.UTC().Truncate(time.Microsecond)
	var out CampaignReceipt
	err := db.Transaction(func(tx *gorm.DB) error {
		c, err := lockCampaign(tx, input.ID)
		if err != nil {
			return err
		}
		if c.ConfigHash == "" || c.ConfigHash != input.ConfirmHash {
			return ErrCampaignConflict
		}
		if action == ActionPublish && c.PublishedAt != nil {
			// A retry after timeout is a read, even if the run already finished.
			out = receipt(c)
			return nil
		}
		if c.Revision != input.Revision {
			return ErrCampaignConflict
		}
		before := c
		if action == ActionPublish {
			if err := publishCampaign(tx, &c, actor, now); err != nil {
				return err
			}
		} else if err := moveCampaign(tx, &c, action, now); err != nil {
			return err
		}
		if err := storeCampaign(tx, &c, actor); err != nil {
			return err
		}
		out = receipt(c)
		return auditCampaign(tx, actor, action, before, c, now)
	})
	if err != nil {
		return CampaignReceipt{}, err
	}
	return out, nil
}

func publishCampaign(tx *gorm.DB, c *inboxmail.CampaignEntity, actor uint64, now time.Time) error {
	if c.Status != inboxmail.CampaignStatusDraft {
		return ErrCampaignConflict
	}
	spec, err := campaignSpecTx(tx, *c)
	if err != nil {
		return err
	}
	// This is the stored revision, not a new request body. A schedule or
	// deadline that elapsed after saving needs a new draft confirmation.
	if err = spec.validate(now); err != nil {
		return ErrCampaignConflict
	}
	hash, err := spec.hash()
	if err != nil {
		return err
	}
	if hash != c.ConfigHash {
		return ErrCampaignConflict
	}
	plan, err := CompileAudience(spec.Audience, now)
	if err != nil {
		return err
	}
	count, err := plan.Count(tx)
	if err != nil {
		return err
	}
	if err := freezeRewards(tx, c.Id, spec); err != nil {
		return err
	}
	c.EstimatedRecipients = uint64(count)
	if _, err := inboxmail.PublishVersionTx(tx, c.MessageVersionId, actor, now); err != nil {
		return err
	}
	c.PublishedAt = &now
	if c.ScheduleType == inboxmail.ScheduleTypeEvent {
		if c.Trigger == nil || c.Trigger.Event != c.TriggerEvent {
			return ErrCampaignConflict
		}
		c.Status = inboxmail.CampaignStatusRunning
		return tx.Create(&inboxmail.CampaignRunEntity{CampaignId: c.Id, RunNo: 1, Status: inboxmail.RunStatusRunning, StartedAt: &now, EstimatedCount: count}).Error
	}
	// taskQueue compares against time.Now(). SQLite orders date text, so
	// encode the deadline in the same zone used by queue claim and polling.
	due := spec.due(now).Local()
	c.Status = campaignActiveStatus(due, now)
	run := inboxmail.CampaignRunEntity{CampaignId: c.Id, RunNo: 1, Status: inboxmail.RunStatusPending}
	if err := tx.Create(&run).Error; err != nil {
		return err
	}
	key := fmt.Sprintf("inboxmail.dispatch.once:%d", run.Id)
	payload, err := json.Marshal(dispatchPayload{CampaignID: c.Id, RunID: run.Id})
	if err != nil {
		return err
	}
	task := taskQueue.Entity{DedupKey: &key, NextRunAt: &due, Type: DispatchTaskType, TaskJson: string(payload)}
	if err := taskQueue.CreateTx(tx, &task); err != nil {
		return err
	}
	return tx.Model(&run).Update("task_id", task.Id).Error
}

func campaignActiveStatus(due, now time.Time) string {
	if due.After(now) {
		return inboxmail.CampaignStatusScheduled
	}
	return inboxmail.CampaignStatusRunning
}

func lockCampaignRun(tx *gorm.DB, campaignID uint64) (inboxmail.CampaignRunEntity, error) {
	var run inboxmail.CampaignRunEntity
	err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("campaign_id=? AND run_no=1", campaignID).Take(&run).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return run, ErrCampaignConflict
	}
	return run, err
}

// Both prepare and confirmation must check eligibility under the same lock
// order as dispatch. Cleanup can remove an exhausted task or its cursor in
// between. Never restart from zero after committing any recipients.
func lockResumableRun(tx *gorm.DB, c inboxmail.CampaignEntity, now time.Time) (inboxmail.CampaignRunEntity, error) {
	run, err := lockCampaignRun(tx, c.Id)
	if err != nil {
		return run, err
	}
	due := CampaignSpec{StartsAt: c.StartsAt, ScheduledAt: c.ScheduledAt}.due(now)
	if c.PublishedAt == nil || c.RetractedAt != nil || (c.EndsAt != nil && !c.EndsAt.After(due)) || (c.ExpiresAt != nil && !c.ExpiresAt.After(due)) {
		return run, ErrCampaignConflict
	}
	paused := c.Status == inboxmail.CampaignStatusPaused && run.Status == inboxmail.RunStatusPaused
	if c.ScheduleType == inboxmail.ScheduleTypeEvent {
		if !paused {
			return run, ErrCampaignConflict
		}
		return run, nil
	}
	var task taskQueue.Entity
	err = tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("id=? AND type=?", run.TaskId, DispatchTaskType).Take(&task).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return run, ErrCampaignConflict
	}
	if err != nil {
		return run, err
	}
	work := dispatchWork{campaign: c, run: run, task: task}
	if !work.validDispatch() || !checkpointIntact(run) {
		return run, ErrCampaignConflict
	}
	if paused && task.Status == taskQueue.StatusSuccess {
		return run, nil
	}
	if c.Status != inboxmail.CampaignStatusFailed || run.Status != inboxmail.RunStatusFailed || task.Status != taskQueue.StatusFailed ||
		run.LastError != dispatchBatchFailure || task.LastError != dispatchBatchFailure || task.RetryCount < maxDispatchAttempts ||
		run.FinishedAt == nil || !now.Before(run.FinishedAt.Add(min(cursorRetention, failureRetention))) {
		return run, ErrCampaignConflict
	}
	return run, nil
}

func checkpointIntact(run inboxmail.CampaignRunEntity) bool {
	if run.ProcessedCount != run.DeliveredCount+run.SkippedCount {
		return false
	}
	if run.ProcessedCount == 0 {
		return run.Cursor == ""
	}
	id, err := strconv.ParseUint(run.Cursor, 10, 64)
	return err == nil && id > 0 && run.EvaluationAt != nil && run.ProcessedCount > 0
}

func resumeCampaign(tx *gorm.DB, c *inboxmail.CampaignEntity, now time.Time) error {
	run, err := lockResumableRun(tx, *c, now)
	if err != nil {
		return err
	}
	if c.ScheduleType == inboxmail.ScheduleTypeEvent {
		return moveEventCampaign(tx, c, &run, ActionResume, now)
	}
	due := CampaignSpec{StartsAt: c.StartsAt, ScheduledAt: c.ScheduledAt}.due(now)
	if err := taskQueue.ResetTerminalTx(tx, run.TaskId, due.Local()); err != nil {
		return err
	}
	c.Status = campaignActiveStatus(due, now)
	// FailedCount describes the last uncommitted attempt, not recipients.
	return tx.Model(&run).Updates(map[string]any{
		"status": inboxmail.RunStatusPending, "finished_at": nil, "failed_count": 0, "last_error": "",
		"lease_token": "", "lease_expires_at": nil,
	}).Error
}

func moveCampaign(tx *gorm.DB, c *inboxmail.CampaignEntity, action string, now time.Time) error {
	if action == ActionCancel && c.Status == inboxmail.CampaignStatusDraft {
		c.Status = inboxmail.CampaignStatusCancelled
		return nil
	}
	if c.PublishedAt == nil || c.RetractedAt != nil {
		return ErrCampaignConflict
	}
	active := c.Status == inboxmail.CampaignStatusScheduled || c.Status == inboxmail.CampaignStatusRunning
	switch action {
	case ActionPause:
		if !active {
			return ErrCampaignConflict
		}
	case ActionResume:
		return resumeCampaign(tx, c, now)
	case ActionCancel:
		if !active && c.Status != inboxmail.CampaignStatusPaused && c.Status != inboxmail.CampaignStatusFailed {
			return ErrCampaignConflict
		}
	case ActionRetract:
		c.RetractedAt = &now
		// Retraction is a visibility barrier, not a rewrite of receipt or claim
		// history. A completed/cancelled run keeps its historical outcome.
		if !active && c.Status != inboxmail.CampaignStatusPaused {
			return nil
		}
	default:
		return ErrInvalidCampaign
	}
	run, err := lockCampaignRun(tx, c.Id)
	if err != nil {
		return err
	}
	if c.ScheduleType == inboxmail.ScheduleTypeEvent {
		return moveEventCampaign(tx, c, &run, action, now)
	}
	if action == ActionPause {
		c.Status = inboxmail.CampaignStatusPaused
		run.Status = inboxmail.RunStatusPaused
	} else {
		c.Status = inboxmail.CampaignStatusCancelled
		run.Status = inboxmail.RunStatusCancelled
		run.FinishedAt = &now
	}
	r := tx.Model(&taskQueue.Entity{}).Where("id=? AND type=? AND status IN ?", run.TaskId, DispatchTaskType,
		[]int{taskQueue.StatusPending, taskQueue.StatusRunning, taskQueue.StatusRetrying}).
		Updates(map[string]any{"status": taskQueue.StatusSuccess, "lease_token": "", "next_run_at": nil, "last_error": action, "processed_at": now})
	if r.Error != nil {
		return r.Error
	}
	if action == ActionPause && r.RowsAffected != 1 {
		return ErrCampaignConflict
	}
	return tx.Model(&run).Updates(map[string]any{"status": run.Status, "finished_at": run.FinishedAt, "lease_token": "", "lease_expires_at": nil}).Error
}

// VisibleDeliveries is the recipient-side scope for list, detail and claims.
// Cancelling stops future work. Only retraction or expiry hides prior mail.
func VisibleDeliveries(db *gorm.DB, userID uint64, now time.Time) *gorm.DB {
	return inboxmail.VisibleDeliveries(db, userID, now)
}
