package inboxmailservice

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"strconv"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	dbconnect "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
)

const (
	DefaultDispatchBatch = 500
	batchesPerClaim      = 4
	maxDispatchAttempts  = 4
	// Persisted categories. Only an exhausted batch transaction is recoverable.
	dispatchBatchFailure  = "inbox: batch transaction failed"
	dispatchInvalidConfig = "inbox: invalid dispatch configuration"
)

var (
	errDispatchInvalid = errors.New("inboxmail: invalid dispatch configuration")
	errDispatchFence   = errors.New("inboxmail: task no longer owned")
)

func HandleDispatch(ctx context.Context, task *taskQueue.Entity) error {
	if err := Dispatch(ctx, dbconnect.Connect(), task, DefaultDispatchBatch); err != nil {
		// The managed worker logs handler errors. Never propagate SQL or payload.
		return errors.New("inbox: dispatch persistence failed")
	}
	return nil
}

type dispatchWork struct {
	campaign inboxmail.CampaignEntity
	run      inboxmail.CampaignRunEntity
	task     taskQueue.Entity
}

// Lock in the same order as pause and cancel. The queue token is authoritative;
// a worker that wakes up after its lease was recovered cannot commit any rows.
func (w *dispatchWork) lock(tx *gorm.DB, ref inboxmail.CampaignRunEntity, claimed *taskQueue.Entity) error {
	c, err := lockCampaign(tx, ref.CampaignId)
	if err != nil {
		return err
	}
	w.campaign = c
	lock := clause.Locking{Strength: "UPDATE"}
	if err = tx.Clauses(lock).Where("id=? AND campaign_id=? AND task_id=?", ref.Id, c.Id, claimed.Id).Take(&w.run).Error; err != nil {
		return err
	}
	err = tx.Clauses(lock).Where("id=? AND status=? AND lease_token=?", claimed.Id, taskQueue.StatusRunning, claimed.LeaseToken).Take(&w.task).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return errDispatchFence
	}
	return err
}

// Dispatch only handles an already claimed queue task. No connection is held
// between batches. Yield after a bounded burst so other due work gets a turn.
func Dispatch(ctx context.Context, db *gorm.DB, claimed *taskQueue.Entity, batchSize int) error {
	if batchSize < 1 || batchSize > MaxAudienceBatch || claimed == nil || claimed.Id == 0 || claimed.LeaseToken == "" {
		return errDispatchInvalid
	}
	conn := db.WithContext(ctx)
	var ref inboxmail.CampaignRunEntity
	err := conn.Select("id", "campaign_id").Where("task_id=?", claimed.Id).Take(&ref).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		_, err = taskQueue.TransitionOwnedTx(conn, claimed.Id, claimed.LeaseToken, taskQueue.StatusFailed, nil, "inbox: missing run")
		return err
	}
	if err != nil {
		return err
	}
	for i := 0; i < batchesPerClaim; i++ {
		if ctx.Err() != nil {
			return ctx.Err()
		}
		var stop bool
		var attempted int
		var created, deduped int64
		start := time.Now()
		err = conn.Transaction(func(tx *gorm.DB) error {
			var work dispatchWork
			if err := work.lock(tx, ref, claimed); err != nil {
				return err
			}
			beforeCreated, beforeSkipped := work.run.DeliveredCount, work.run.SkippedCount
			var err error
			stop, attempted, err = work.batch(tx, batchSize, i+1 == batchesPerClaim, time.Now().UTC().Truncate(time.Microsecond))
			created = work.run.DeliveredCount - beforeCreated
			deduped = work.run.SkippedCount - beforeSkipped
			return err
		})
		if errors.Is(err, errDispatchFence) {
			return nil
		}
		if err != nil {
			if ctx.Err() != nil {
				return ctx.Err()
			} // lease recovery resumes at the committed cursor
			logBatch(slog.Default(), ref.CampaignId, ref.Id, 0, 0, int64(attempted), time.Since(start), "rolled_back")
			return failDispatch(conn, ref, claimed, attempted, err)
		}
		logBatch(slog.Default(), ref.CampaignId, ref.Id, created, deduped, 0, time.Since(start), "committed")
		if stop {
			return nil
		}
	}
	return nil
}

func (w *dispatchWork) validDispatch() bool {
	c, r := &w.campaign, &w.run
	var payload dispatchPayload
	return w.task.Type == DispatchTaskType && json.Unmarshal([]byte(w.task.TaskJson), &payload) == nil &&
		payload.CampaignID == c.Id && payload.RunID == r.Id && c.DedupePolicy == DedupeOnce && c.PublishedAt != nil && r.RunNo == 1
}

func (w *dispatchWork) batch(tx *gorm.DB, size int, yield bool, now time.Time) (bool, int, error) {
	c, r := &w.campaign, &w.run
	if !w.validDispatch() {
		return true, 0, errDispatchInvalid
	}
	if c.RetractedAt != nil || c.Status == inboxmail.CampaignStatusCancelled || c.Status == inboxmail.CampaignStatusPaused || r.Status == inboxmail.RunStatusCompleted {
		return true, 0, w.finishTask(tx, taskQueue.StatusSuccess, nil, "")
	}
	if (c.Status != inboxmail.CampaignStatusScheduled && c.Status != inboxmail.CampaignStatusRunning) || (r.Status != inboxmail.RunStatusPending && r.Status != inboxmail.RunStatusRunning) {
		return true, 0, errDispatchInvalid
	}
	due := CampaignSpec{StartsAt: c.StartsAt, ScheduledAt: c.ScheduledAt}.due(now).Local()
	if due.After(now) {
		return true, 0, w.finishTask(tx, taskQueue.StatusPending, &due, "")
	}
	if r.EvaluationAt == nil {
		r.EvaluationAt = &now
		r.StartedAt = &now
		r.EstimatedCount = int64(c.EstimatedRecipients)
	}
	if (c.EndsAt != nil && !now.Before(*c.EndsAt)) || (c.ExpiresAt != nil && !now.Before(*c.ExpiresAt)) {
		return true, 0, w.checkpoint(tx, true, false, now)
	}
	if c.MaxRecipients != 0 {
		if uint64(r.ProcessedCount) >= c.MaxRecipients {
			return true, 0, w.checkpoint(tx, true, false, now)
		}
		size = min(size, int(c.MaxRecipients-uint64(r.ProcessedCount)))
	}
	var after uint64
	if r.Cursor != "" {
		id, err := strconv.ParseUint(r.Cursor, 10, 64)
		if err != nil {
			return true, 0, errDispatchInvalid
		}
		after = id
	}
	plan, err := CompileAudience(c.Audience, *r.EvaluationAt)
	if err != nil {
		return true, 0, errDispatchInvalid
	}
	ids, err := plan.Batch(lockRecipients(tx), after, size)
	if err != nil {
		return true, 0, err
	}
	if len(ids) != 0 {
		inserted, err := w.deliver(tx, ids)
		if err != nil {
			return true, len(ids), err
		}
		r.ProcessedCount += int64(len(ids))
		r.DeliveredCount += inserted
		r.SkippedCount += int64(len(ids)) - inserted
		r.Cursor = strconv.FormatUint(ids[len(ids)-1], 10)
	}
	complete := len(ids) < size || (c.MaxRecipients != 0 && uint64(r.ProcessedCount) >= c.MaxRecipients)
	return complete || yield, len(ids), w.checkpoint(tx, complete, yield, now)
}

func (w *dispatchWork) deliver(tx *gorm.DB, ids []uint64) (int64, error) {
	c := &w.campaign
	var v inboxmail.MessageVersionEntity
	if err := tx.Select("id", "version_no").Where("id=? AND message_id=? AND status=?", c.MessageVersionId, c.MessageId, inboxmail.StatusPublished).Take(&v).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return 0, errDispatchInvalid
		}
		return 0, err
	}
	var attachments int64
	if err := tx.Model(&inboxmail.CampaignAttachmentEntity{}).Where("campaign_id=?", c.Id).Count(&attachments).Error; err != nil {
		return 0, err
	}
	rows := make([]inboxmail.DeliveryEntity, len(ids))
	for i, id := range ids {
		rows[i] = deliveryRow(*c, w.run.Id, id, attachments > 0)
		rows[i].DedupeKey = inboxmail.CampaignDedupeKey(c.Id, v.VersionNo, id)
	}
	result := tx.Clauses(clause.OnConflict{Columns: []clause.Column{{Name: "dedupe_key"}}, DoNothing: true}).CreateInBatches(&rows, 100)
	return result.RowsAffected, result.Error
}

func deliveryRow(c inboxmail.CampaignEntity, runID, userID uint64, rewards bool) inboxmail.DeliveryEntity {
	row := inboxmail.DeliveryEntity{CampaignId: c.Id, CampaignRunId: runID, MessageId: c.MessageId, MessageVersionId: c.MessageVersionId,
		SourceType: inboxmail.DeliverySourceCampaign, UserId: userID, Status: inboxmail.DeliveryStatusDelivered, ExpiresAt: c.ExpiresAt,
		ClaimState: inboxmail.ClaimStateNone, PopupState: inboxmail.PopupStateMuted}
	if c.Presentation.PopupEnabled {
		row.PopupState = inboxmail.PopupStatePending
	}
	if rewards {
		row.ClaimState = inboxmail.ClaimStateUnclaimed
	}
	return row
}

func (w *dispatchWork) checkpoint(tx *gorm.DB, complete, yield bool, now time.Time) error {
	r := &w.run
	status := inboxmail.CampaignStatusRunning
	r.Status = inboxmail.RunStatusRunning
	r.LastError = ""
	if complete || yield {
		r.LeaseToken = ""
		r.LeaseExpiresAt = nil
		taskStatus := uint8(taskQueue.StatusPending)
		if complete {
			status = inboxmail.CampaignStatusCompleted
			r.Status = inboxmail.RunStatusCompleted
			r.FinishedAt = &now
			taskStatus = taskQueue.StatusSuccess
		}
		if err := w.finishTask(tx, taskStatus, nil, ""); err != nil {
			return err
		}
	} else {
		r.LeaseToken = w.task.LeaseToken
		until := now.Add(taskQueue.LeaseDuration)
		r.LeaseExpiresAt = &until
	}
	if err := tx.Select("*").Omit("id", "created_at").Updates(r).Error; err != nil {
		return err
	}
	if status == w.campaign.Status {
		return nil
	}
	return tx.Model(&w.campaign).Update("status", status).Error
}

func (w *dispatchWork) finishTask(tx *gorm.DB, status uint8, due *time.Time, reason string) error {
	ok, err := taskQueue.TransitionOwnedTx(tx, w.task.Id, w.task.LeaseToken, status, due, reason)
	if err != nil {
		return err
	}
	if !ok {
		return errDispatchFence
	}
	return nil
}

// Retry only after the failed batch has rolled back. Never store SQL, account
// data or the rejected payload in the diagnostics shown to administrators.
func failDispatch(db *gorm.DB, ref inboxmail.CampaignRunEntity, claimed *taskQueue.Entity, attempted int, cause error) error {
	err := db.Transaction(func(tx *gorm.DB) error {
		var w dispatchWork
		if err := w.lock(tx, ref, claimed); err != nil {
			return err
		}
		now := time.Now()
		reason := dispatchBatchFailure
		terminal := w.task.RetryCount >= maxDispatchAttempts-1
		if errors.Is(cause, errDispatchInvalid) {
			terminal = true
			reason = dispatchInvalidConfig
		}
		status := uint8(taskQueue.StatusRetrying)
		next := now.Add(time.Duration(1<<min(w.task.RetryCount, 5)) * 5 * time.Second)
		due := &next
		updates := map[string]any{"lease_token": "", "lease_expires_at": nil, "last_error": reason}
		if terminal {
			due = nil
			status = taskQueue.StatusFailed
			updates["status"] = inboxmail.RunStatusFailed
			updates["failed_count"] = gorm.Expr("failed_count+?", attempted)
			// Match the precision of the recovery eligibility check and PostgreSQL.
			updates["finished_at"] = now.UTC().Truncate(time.Microsecond)
			if err := tx.Model(&w.campaign).Update("status", inboxmail.CampaignStatusFailed).Error; err != nil {
				return err
			}
		}
		ok, err := taskQueue.FailOwnedTx(tx, w.task.Id, w.task.LeaseToken, status, due, reason)
		if err != nil {
			return err
		}
		if !ok {
			return errDispatchFence
		}
		return tx.Model(&w.run).Updates(updates).Error
	})
	if errors.Is(err, errDispatchFence) {
		return nil
	}
	if err != nil {
		return fmt.Errorf("inbox: persist task failure: %w", err)
	}
	return nil
}
