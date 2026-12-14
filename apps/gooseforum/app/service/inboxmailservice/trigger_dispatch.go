package inboxmailservice

import (
	"encoding/json"
	"errors"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

// DispatchSignup uses the registration fact's timestamp instead of the
// consumer clock. Replaying an old event cannot activate a later campaign.
func DispatchSignup(db *gorm.DB, userID uint64) error {
	if userID == 0 {
		return ErrInvalidTrigger
	}
	var account users.EntityComplete
	err := db.Select("created_at").Where("id=?", userID).Take(&account).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil
	}
	if err != nil {
		return err
	}
	payload, err := json.Marshal(map[string]uint64{"userId": userID})
	if err != nil {
		return err
	}
	return DispatchTrigger(db, TriggerSignup, 1, payload, account.CreatedAt, time.Now())
}

// DispatchTrigger is for trusted domain consumers only. It can never trigger
// a broadcast: every match is constrained to exactly the event's subject.
func DispatchTrigger(db *gorm.DB, name string, version int, payload json.RawMessage, occurredAt, now time.Time) error {
	event, err := parseTrigger(name, version, payload)
	if err != nil {
		return err
	}
	if occurredAt.IsZero() || now.IsZero() || occurredAt.After(now) {
		return ErrInvalidTrigger
	}
	const pageSize = 50
	var after uint64
	for {
		var ids []uint64
		err = db.Model(&inboxmail.CampaignEntity{}).
			Where("trigger_event=? AND status=? AND id>?", name, inboxmail.CampaignStatusRunning, after).
			Order("id ASC").Limit(pageSize).Pluck("id", &ids).Error
		if err != nil {
			return err
		}
		for _, id := range ids {
			if err := event.dispatch(db, id, occurredAt.UTC(), now.UTC()); err != nil {
				return err
			}
			after = id
		}
		if len(ids) < pageSize {
			return nil
		}
	}
}

func (e triggerEvent) dispatch(db *gorm.DB, id uint64, occurred, now time.Time) error {
	return db.Transaction(func(tx *gorm.DB) error {
		c, err := lockCampaign(tx, id)
		if errors.Is(err, ErrCampaignNotFound) {
			return nil
		}
		if err != nil {
			return err
		}
		if c.Status != inboxmail.CampaignStatusRunning || c.RetractedAt != nil || c.ScheduleType != inboxmail.ScheduleTypeEvent || c.PublishedAt == nil {
			return nil
		}
		if c.DedupePolicy != DedupeOccurrence || !validTriggerSpec(c.Trigger) || c.Trigger.Event != c.TriggerEvent {
			return ErrInvalidTrigger
		}
		if occurred.Before(*c.PublishedAt) || (c.StartsAt != nil && occurred.Before(*c.StartsAt)) {
			return nil
		}
		var run inboxmail.CampaignRunEntity
		if err = tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("campaign_id=? AND run_no=1", id).Take(&run).Error; err != nil {
			return err
		}
		if run.Status != inboxmail.RunStatusRunning {
			return nil
		}
		atCap := func() bool { return c.MaxRecipients > 0 && uint64(run.DeliveredCount) >= c.MaxRecipients }
		if atCap() || (c.EndsAt != nil && !now.Before(*c.EndsAt)) || (c.ExpiresAt != nil && !now.Before(*c.ExpiresAt)) {
			return completeEventRun(tx, &c, &run, now)
		}
		if !e.matches(c.Trigger) {
			return nil
		}
		plan, err := CompileAudience(c.Audience, now)
		if err != nil {
			return err
		}
		var matched []uint64
		if err = plan.eligible(lockRecipients(tx)).Where("u.id=?", e.userID).Limit(1).Pluck("u.id", &matched).Error; err != nil {
			return err
		}
		if len(matched) == 0 {
			return nil
		}
		var attachments int64
		if err = tx.Model(&inboxmail.CampaignAttachmentEntity{}).Where("campaign_id=?", id).Count(&attachments).Error; err != nil {
			return err
		}
		row := deliveryRow(c, run.Id, e.userID, attachments > 0)
		row.SourceType = inboxmail.DeliverySourceTrigger
		row.TriggerEvent = e.name
		row.TriggerEventId = e.occurrence
		row.DedupeKey = inboxmail.TriggerDedupeKey(id, e.name, e.occurrence, e.userID)
		result := tx.Clauses(clause.OnConflict{Columns: []clause.Column{{Name: "dedupe_key"}}, DoNothing: true}).Create(&row)
		if result.Error != nil {
			return result.Error
		}
		run.ProcessedCount++
		run.DeliveredCount += result.RowsAffected
		run.SkippedCount += 1 - result.RowsAffected
		if err := tx.Model(&run).Updates(map[string]any{"processed_count": run.ProcessedCount, "delivered_count": run.DeliveredCount, "skipped_count": run.SkippedCount}).Error; err != nil {
			return err
		}
		if atCap() {
			return completeEventRun(tx, &c, &run, now)
		}
		return nil
	})
}

func completeEventRun(tx *gorm.DB, c *inboxmail.CampaignEntity, run *inboxmail.CampaignRunEntity, now time.Time) error {
	if err := tx.Model(c).Update("status", inboxmail.CampaignStatusCompleted).Error; err != nil {
		return err
	}
	return tx.Model(run).Updates(map[string]any{"status": inboxmail.RunStatusCompleted, "finished_at": now}).Error
}

func moveEventCampaign(tx *gorm.DB, c *inboxmail.CampaignEntity, run *inboxmail.CampaignRunEntity, action string, now time.Time) error {
	switch action {
	case ActionPause:
		c.Status = inboxmail.CampaignStatusPaused
		run.Status = inboxmail.RunStatusPaused
	case ActionResume:
		if (c.EndsAt != nil && !now.Before(*c.EndsAt)) || (c.ExpiresAt != nil && !now.Before(*c.ExpiresAt)) {
			return ErrCampaignConflict
		}
		c.Status = inboxmail.CampaignStatusRunning
		run.Status = inboxmail.RunStatusRunning
	case ActionCancel, ActionRetract:
		c.Status = inboxmail.CampaignStatusCancelled
		run.Status = inboxmail.RunStatusCancelled
		run.FinishedAt = &now
	default:
		return ErrInvalidCampaign
	}
	return tx.Model(run).Updates(map[string]any{"status": run.Status, "finished_at": run.FinishedAt}).Error
}
