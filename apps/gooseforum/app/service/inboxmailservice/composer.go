package inboxmailservice

import (
	"errors"
	"fmt"
	"math"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/badgeservice"
)

type CampaignSummary struct {
	ID           uint64    `json:"id"`
	Name         string    `json:"name"`
	Status       string    `json:"status"`
	Revision     uint64    `json:"revision"`
	ScheduleType string    `json:"scheduleType"`
	UpdatedAt    time.Time `json:"updatedAt"`
}

type CampaignPage struct {
	Items      []CampaignSummary `json:"items"`
	NextCursor uint64            `json:"nextCursor"`
}

type CampaignRecord struct {
	Receipt     CampaignReceipt `json:"receipt"`
	Spec        CampaignSpec    `json:"spec"`
	VersionNo   int             `json:"versionNo"`
	CreatedBy   uint64          `json:"createdBy"`
	UpdatedBy   uint64          `json:"updatedBy"`
	CreatedAt   time.Time       `json:"createdAt"`
	UpdatedAt   time.Time       `json:"updatedAt"`
	PublishedAt *time.Time      `json:"publishedAt,omitempty"`
}

type BadgeChoice struct {
	Code    string `json:"code"`
	Name    string `json:"name"`
	IconURL string `json:"iconUrl"`
}

type ComposerOptions struct {
	Fields []AudienceField `json:"fields"`
	Badges []BadgeChoice   `json:"badges"`
	Sender string          `json:"sender"`
}

// The sender is fixed by the server. No sender, icon or arbitrary link field
// can be supplied to the strict campaign endpoints.
func EditorOptions() ComposerOptions {
	options := ComposerOptions{Fields: AudienceFields(), Badges: []BadgeChoice{}, Sender: "official"}
	for _, b := range badgeservice.ManualGrantBadgesForAdmin() {
		options.Badges = append(options.Badges, BadgeChoice{Code: b.Code, Name: b.Name, IconURL: b.IconURL})
	}
	return options
}

func listVisibleCampaigns(db *gorm.DB, cursor uint64, limit int, op Operator) (CampaignPage, error) {
	result := CampaignPage{Items: []CampaignSummary{}}
	if cursor > math.MaxInt64 || limit < 0 {
		return result, ErrInvalidCampaign
	}
	if limit == 0 {
		limit = 20
	}
	limit = min(limit, 50)
	query := db.Model(&inboxmail.CampaignEntity{}).Where("status<>?", inboxmail.CampaignStatusTest)
	if cursor != 0 {
		query = query.Where("id<?", cursor)
	}
	if !op.Allows(InboxMailPublisher) {
		query = query.Where("created_by=? AND status=?", op.id, inboxmail.CampaignStatusDraft)
	}
	var rows []inboxmail.CampaignEntity
	err := query.Select("id,name,status,revision,schedule_type,updated_at,created_by,audience").Order("id DESC").Limit(limit + 1).Find(&rows).Error
	if err != nil {
		return result, err
	}
	if len(rows) > limit {
		rows = rows[:limit]
		result.NextCursor = rows[limit-1].Id
	}
	// Bound work even when an entire window is private. The next cursor
	// advances over those rows without disclosing their names.
	for _, c := range rows {
		if err := op.canRead(c); err != nil {
			continue
		}
		result.Items = append(result.Items, CampaignSummary{ID: c.Id, Name: c.Name, Status: c.Status, Revision: c.Revision, ScheduleType: c.ScheduleType, UpdatedAt: c.UpdatedAt})
	}
	return result, nil
}

func CampaignInfo(db *gorm.DB, id uint64) (CampaignRecord, error) {
	var out CampaignRecord
	if id == 0 || id > math.MaxInt64 {
		return out, ErrInvalidCampaign
	}
	err := db.Transaction(func(tx *gorm.DB) error {
		var c inboxmail.CampaignEntity
		err := tx.Clauses(clause.Locking{Strength: "SHARE"}).Where("id=? AND status<>?", id, inboxmail.CampaignStatusTest).Take(&c).Error
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return ErrCampaignNotFound
		}
		if err != nil {
			return err
		}
		spec, err := campaignSpecTx(tx, c)
		if err != nil {
			return err
		}
		var v inboxmail.MessageVersionEntity
		if err := tx.Select("version_no").Where("id=?", c.MessageVersionId).Take(&v).Error; err != nil {
			return err
		}
		out = CampaignRecord{Receipt: receipt(c), Spec: spec, VersionNo: v.VersionNo, CreatedBy: c.CreatedBy, UpdatedBy: c.UpdatedBy, CreatedAt: c.CreatedAt, UpdatedAt: c.UpdatedAt, PublishedAt: c.PublishedAt}
		return nil
	})
	return out, err
}

type TestReceipt struct {
	DeliveryID uint64    `json:"deliveryId"`
	DryRun     bool      `json:"dryRun"`
	ExpiresAt  time.Time `json:"expiresAt"`
}

// deliverTestMail snapshots a draft to a private 24h letter. One copy per editor,
// draft revision and UTC day. No production audience, run, task or claim exists.
func deliverTestMail(db *gorm.DB, actor uint64, cmd CampaignAction, now time.Time) (TestReceipt, error) {
	var out TestReceipt
	if actor == 0 || cmd.ID == 0 || cmd.ID > math.MaxInt64 || cmd.Revision == 0 || now.IsZero() {
		return out, ErrInvalidCampaign
	}
	now = now.UTC().Truncate(time.Microsecond)
	err := db.Transaction(func(tx *gorm.DB) error {
		c, err := lockCampaign(tx, cmd.ID)
		if err != nil {
			return err
		}
		if c.Status != inboxmail.CampaignStatusDraft || c.Revision != cmd.Revision || c.ConfigHash != cmd.ConfirmHash {
			return ErrCampaignConflict
		}
		key := fmt.Sprintf("test.%d.%d.%d.%s", actor, c.Id, c.Revision, now.Format("20060102"))
		var existing inboxmail.DeliveryEntity
		if err := tx.Where("dedupe_key=? AND user_id=? AND source_type=?", key, actor, inboxmail.DeliverySourceTest).Take(&existing).Error; err == nil {
			if existing.ExpiresAt == nil {
				return ErrCampaignConflict
			}
			out = TestReceipt{DeliveryID: existing.Id, DryRun: true, ExpiresAt: *existing.ExpiresAt}
			return nil
		} else if !errors.Is(err, gorm.ErrRecordNotFound) {
			return err
		}
		spec, err := campaignSpecTx(tx, c)
		if err != nil {
			return err
		}
		hash, err := spec.hash()
		if err != nil || hash != cmd.ConfirmHash {
			return ErrCampaignConflict
		}
		if err := spec.validate(now); err != nil {
			return err
		}
		m, err := inboxmail.CreateMessageTx(tx, key, spec.Name, actor)
		if err != nil {
			return err
		}
		v, err := publishNewVersionTx(tx, m.Id, spec.Message.Content(), actor)
		if err != nil {
			return err
		}
		end := now.Add(24 * time.Hour)
		shadow := inboxmail.CampaignEntity{MessageId: m.Id, MessageVersionId: v.Id, Name: c.Name, Status: inboxmail.CampaignStatusTest,
			CreatedBy: actor, UpdatedBy: actor, ExpiresAt: &end}
		if err := tx.Create(&shadow).Error; err != nil {
			return err
		}
		// Keep display only. No executable handler payload is copied to the test.
		for i, a := range spec.Attachments {
			h, err := rewardHandler(a.Handler)
			if err != nil {
				return err
			}
			display, err := h.Snapshot(tx, a.Payload)
			if err != nil {
				return err
			}
			snap := inboxmail.CampaignAttachmentEntity{CampaignId: shadow.Id, AttachmentKey: a.Key, Handler: a.Handler, Name: display.Name, Description: display.Description, IconUrl: display.IconURL, SortOrder: i, ExpiresAt: a.ExpiresAt}
			if err := tx.Create(&snap).Error; err != nil {
				return err
			}
		}
		d := deliveryRow(shadow, 0, actor, false)
		d.SourceType = inboxmail.DeliverySourceTest
		d.DedupeKey = key
		if err := tx.Create(&d).Error; err != nil {
			return err
		}
		out = TestReceipt{DeliveryID: d.Id, DryRun: true, ExpiresAt: end}
		return nil
	})
	return out, err
}
