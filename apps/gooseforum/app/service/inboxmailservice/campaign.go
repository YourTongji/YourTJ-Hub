package inboxmailservice

import (
	"errors"
	"fmt"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

type CampaignReceipt struct {
	ID                  uint64 `json:"id"`
	MessageVersionID    uint64 `json:"messageVersionId"`
	Revision            uint64 `json:"revision"`
	Status              string `json:"status"`
	ConfigHash          string `json:"configHash"`
	EstimatedRecipients uint64 `json:"estimatedRecipients"`
	Retracted           bool   `json:"retracted"`
}

func receipt(c inboxmail.CampaignEntity) CampaignReceipt {
	return CampaignReceipt{ID: c.Id, MessageVersionID: c.MessageVersionId, Revision: c.Revision, Status: c.Status, ConfigHash: c.ConfigHash, EstimatedRecipients: c.EstimatedRecipients, Retracted: c.RetractedAt != nil}
}

func lockCampaign(tx *gorm.DB, id uint64) (inboxmail.CampaignEntity, error) {
	return campaignByID(tx, id, "UPDATE")
}

// Older campaigns predate config_hash. Derive it from the stored version
// and attachments on read, verify it again under the write lock, and let
// storeCampaign persist it with the next audited change. An empty client
// digest must never authorize a legacy record.
func campaignByID(db *gorm.DB, id uint64, lock string) (inboxmail.CampaignEntity, error) {
	var c inboxmail.CampaignEntity
	q := db.Where("id = ? AND status <> ?", id, inboxmail.CampaignStatusTest)
	if lock != "" {
		q = q.Clauses(clause.Locking{Strength: lock})
	}
	err := q.Take(&c).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return c, ErrCampaignNotFound
	}
	if err == nil && c.ConfigHash == "" {
		spec, e := campaignSpecTx(db, c)
		if e != nil {
			return c, e
		}
		c.ConfigHash, err = spec.hash()
	}
	return c, err
}

func storeCampaign(tx *gorm.DB, c *inboxmail.CampaignEntity, actor uint64) error {
	old := c.Revision
	c.ReviewDigest, c.ReviewUntil = "", nil
	c.UpdatedBy = actor
	c.Revision++
	// Struct updates retain GORM JSON serializers. Select all to retain explicit
	// zero/false values when clearing caps, dates or popup settings.
	r := tx.Model(&inboxmail.CampaignEntity{}).Where("id=? AND revision=?", c.Id, old).
		Select("*").Omit("id", "created_at", "created_by").Updates(c)
	if r.Error != nil {
		return r.Error
	}
	if r.RowsAffected != 1 {
		return ErrCampaignConflict
	}
	return nil
}

func (s CampaignSpec) apply(c *inboxmail.CampaignEntity, hash string) {
	c.Name = s.Name
	c.Category = s.Category
	c.Priority = s.Priority
	c.ConfigHash = hash
	c.ScheduleType = s.ScheduleType
	c.Trigger = s.Trigger
	c.TriggerEvent = ""
	if s.Trigger != nil {
		c.TriggerEvent = s.Trigger.Event
	}
	c.ScheduledAt = s.ScheduledAt
	c.StartsAt = s.StartsAt
	c.EndsAt = s.EndsAt
	c.ExpiresAt = s.ExpiresAt
	c.Audience = s.Audience
	c.Presentation = s.Presentation
	c.MaxRecipients = s.MaxRecipients
	c.DedupePolicy = s.DedupePolicy
}

func (s CampaignSpec) insertAttachments(tx *gorm.DB, id uint64) error {
	if len(s.Attachments) == 0 {
		return nil
	}
	rows := make([]inboxmail.CampaignAttachmentEntity, 0, len(s.Attachments))
	for i, a := range s.Attachments {
		rows = append(rows, inboxmail.CampaignAttachmentEntity{CampaignId: id, AttachmentKey: a.Key, Handler: a.Handler,
			Name: a.Name, Description: a.Description, Payload: a.Payload, SortOrder: i, ExpiresAt: a.ExpiresAt})
	}
	return tx.Create(&rows).Error
}

func campaignSpecTx(tx *gorm.DB, c inboxmail.CampaignEntity) (CampaignSpec, error) {
	v, err := inboxmail.GetVersionByIDTx(tx, c.MessageVersionId)
	if err != nil {
		return CampaignSpec{}, err
	}
	if v.MessageId != c.MessageId {
		return CampaignSpec{}, ErrCampaignConflict
	}
	var rows []inboxmail.CampaignAttachmentEntity
	if err := tx.Where("campaign_id=?", c.Id).Order("sort_order ASC, id ASC").Find(&rows).Error; err != nil {
		return CampaignSpec{}, err
	}
	spec := CampaignSpec{
		Name: c.Name, Message: MessageInput(v.Content()), Audience: c.Audience, Presentation: c.Presentation,
		Trigger: c.Trigger, Category: c.Category, Priority: c.Priority, ScheduleType: c.ScheduleType, ScheduledAt: c.ScheduledAt,
		StartsAt: c.StartsAt, EndsAt: c.EndsAt, ExpiresAt: c.ExpiresAt, MaxRecipients: c.MaxRecipients, DedupePolicy: c.DedupePolicy,
	}
	for _, a := range rows {
		spec.Attachments = append(spec.Attachments, AttachmentInput{Key: a.AttachmentKey, Handler: a.Handler, Name: a.Name,
			Description: a.Description, Payload: a.Payload, ExpiresAt: a.ExpiresAt})
	}
	spec.normalize()
	return spec, nil
}

// createDraftCampaign binds retries to an actor-scoped client request ID. The
// unique message code serializes concurrent creates without an extra table.
func createDraftCampaign(db *gorm.DB, actor uint64, requestID string, s CampaignSpec, now time.Time) (CampaignReceipt, error) {
	if actor == 0 || !referenceKey.MatchString(requestID) {
		return CampaignReceipt{}, ErrInvalidCampaign
	}
	s.normalize()
	if err := s.validate(now); err != nil {
		return CampaignReceipt{}, err
	}
	hash, err := s.hash()
	if err != nil {
		return CampaignReceipt{}, err
	}
	code := fmt.Sprintf("campaign.%d.%s", actor, requestID)
	var c inboxmail.CampaignEntity
	err = db.Transaction(func(tx *gorm.DB) error {
		insert := tx.Clauses(clause.OnConflict{Columns: []clause.Column{{Name: "code"}}, DoNothing: true})
		msg, err := inboxmail.CreateMessageTx(insert, code, s.Name, actor)
		if err != nil {
			return err
		}
		if msg.Id == 0 {
			if err := tx.Where("code=?", code).Take(&msg).Error; err != nil {
				return err
			}
			if err := tx.Where("message_id=?", msg.Id).Take(&c).Error; err != nil {
				return err
			}
			if c.ConfigHash != hash || c.CreatedBy != actor {
				return ErrCampaignConflict
			}
			return nil
		}
		v, err := inboxmail.CreateDraftVersionTx(tx, msg.Id, s.Message.Content(), actor)
		if err != nil {
			return err
		}
		c = inboxmail.CampaignEntity{MessageId: msg.Id, MessageVersionId: v.Id, Status: inboxmail.CampaignStatusDraft, Revision: 1, CreatedBy: actor, UpdatedBy: actor}
		s.apply(&c, hash)
		if err := tx.Create(&c).Error; err != nil {
			return err
		}
		if err := s.insertAttachments(tx, c.Id); err != nil {
			return err
		}
		return auditCampaign(tx, actor, "create", inboxmail.CampaignEntity{}, c, now)
	})
	if err != nil {
		return CampaignReceipt{}, err
	}
	return receipt(c), nil
}

func updateDraftCampaign(db *gorm.DB, actor, id, revision uint64, s CampaignSpec, now time.Time) (CampaignReceipt, error) {
	if actor == 0 || id == 0 || revision == 0 {
		return CampaignReceipt{}, ErrInvalidCampaign
	}
	s.normalize()
	if err := s.validate(now); err != nil {
		return CampaignReceipt{}, err
	}
	hash, err := s.hash()
	if err != nil {
		return CampaignReceipt{}, err
	}
	var out CampaignReceipt
	err = db.Transaction(func(tx *gorm.DB) error {
		c, err := lockCampaign(tx, id)
		if err != nil {
			return err
		}
		if c.Status != inboxmail.CampaignStatusDraft || c.Revision != revision {
			return ErrCampaignConflict
		}
		before := c
		s.apply(&c, hash)
		if err := storeCampaign(tx, &c, actor); err != nil {
			return err
		}
		if err := inboxmail.UpdateDraftContentTx(tx, c.MessageVersionId, s.Message.Content()); err != nil {
			return err
		}
		if err := tx.Where("campaign_id=?", id).Delete(&inboxmail.CampaignAttachmentEntity{}).Error; err != nil {
			return err
		}
		if err := s.insertAttachments(tx, id); err != nil {
			return err
		}
		out = receipt(c)
		return auditCampaign(tx, actor, "update", before, c, now)
	})
	if err != nil {
		return CampaignReceipt{}, err
	}
	return out, nil
}
