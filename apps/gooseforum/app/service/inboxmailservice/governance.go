package inboxmailservice

import (
	"crypto/rand"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"strconv"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/optRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/optlogger"
)

const confirmationTTL = 5 * time.Minute

type Confirmation struct {
	Token               string    `json:"token"`
	ExpiresAt           time.Time `json:"expiresAt"`
	EstimatedRecipients uint64    `json:"estimatedRecipients"`
	MaxRecipients       uint64    `json:"maxRecipients"`
	Attachments         uint64    `json:"attachments"`
	EstimatedGrants     uint64    `json:"estimatedGrants"`
}

func estimateGrants(estimate, cap, attachments uint64) uint64 {
	if cap > 0 {
		estimate = min(estimate, cap)
	}
	return estimate * attachments
}

// Every operational action is confirmed, including filtered broadcasts. A
// catch-all predicate must not bypass a check reserved for kind=all.
func (o Operator) authorizeAction(tx *gorm.DB, c inboxmail.CampaignEntity, action string) (uint64, error) {
	switch action {
	case ActionPublish, ActionPause, ActionResume, ActionCancel:
		if !o.Allows(InboxMailPublisher) {
			return 0, ErrInboxPermission
		}
	case ActionRetract:
		if !o.Allows(InboxMailRewardPublisher) {
			return 0, ErrInboxPermission
		}
	default:
		// No manual rerun, quota override or public event injection in P0.
		return 0, ErrInvalidCampaign
	}
	var n int64
	if err := tx.Model(&inboxmail.CampaignAttachmentEntity{}).Where("campaign_id=?", c.Id).Count(&n).Error; err != nil {
		return 0, err
	}
	if n > 0 && !o.Allows(InboxMailRewardPublisher) {
		return 0, ErrInboxPermission
	}
	return uint64(n), nil
}

func reviewDigest(actor uint64, action string, cmd CampaignAction, token string) string {
	sum := sha256.Sum256([]byte(fmt.Sprintf("inbox-v1:%d:%s:%d:%d:%s:%s", actor, action, cmd.ID, cmd.Revision, cmd.ConfirmHash, token)))
	return hex.EncodeToString(sum[:])
}

func (o Operator) Prepare(db *gorm.DB, action string, cmd CampaignAction, now time.Time) (Confirmation, error) {
	var out Confirmation
	if !o.Allows(InboxMailPublisher) {
		return out, ErrInboxPermission
	}
	if now.IsZero() {
		return out, ErrInvalidCampaign
	}
	now = now.UTC().Truncate(time.Microsecond)
	err := o.withCampaign(db, cmd.ID, func(tx *gorm.DB, c inboxmail.CampaignEntity) error {
		n, err := o.authorizeAction(tx, c, action)
		if err != nil {
			return err
		}
		if c.ConfigHash == "" || cmd.ConfirmHash != c.ConfigHash || cmd.Revision != c.Revision || c.RetractedAt != nil {
			return ErrCampaignConflict
		}
		count := c.EstimatedRecipients
		if action == ActionPublish || action == ActionResume {
			if action == ActionPublish && c.Status != inboxmail.CampaignStatusDraft {
				return ErrCampaignConflict
			}
			if action == ActionResume {
				if _, err := lockResumableRun(tx, c, now); err != nil {
					return err
				}
			}
			plan, err := o.audience(c.Audience, now)
			if err != nil {
				return err
			}
			total, err := plan.Count(tx)
			if err != nil {
				return err
			}
			count = uint64(total)
		}
		var nonce [32]byte
		if _, err := rand.Read(nonce[:]); err != nil {
			return err
		}
		out = Confirmation{Token: hex.EncodeToString(nonce[:]), ExpiresAt: now.Add(confirmationTTL),
			EstimatedRecipients: count, MaxRecipients: c.MaxRecipients, Attachments: n, EstimatedGrants: estimateGrants(count, c.MaxRecipients, n)}
		// UpdateColumns leaves authorship and the campaign revision untouched.
		return tx.Model(&c).UpdateColumns(map[string]any{
			"review_digest": reviewDigest(o.id, action, cmd, out.Token), "review_until": out.ExpiresAt,
		}).Error
	})
	if err != nil {
		return Confirmation{}, err
	}
	return out, nil
}

func (o Operator) Act(db *gorm.DB, action string, cmd CampaignAction, token string, now time.Time) (CampaignReceipt, error) {
	var out CampaignReceipt
	if !o.Allows(InboxMailPublisher) {
		return out, ErrInboxPermission
	}
	if now.IsZero() {
		return out, ErrInvalidCampaign
	}
	err := o.withCampaign(db, cmd.ID, func(tx *gorm.DB, c inboxmail.CampaignEntity) error {
		if _, err := o.authorizeAction(tx, c, action); err != nil {
			return err
		}
		if action == ActionPublish && c.PublishedAt != nil && c.ConfigHash != "" && c.ConfigHash == cmd.ConfirmHash {
			// A lost response can be read again. Never dispatch twice.
			out = receipt(c)
			return nil
		}
		if len(token) != 64 || c.ReviewUntil == nil || !now.Before(*c.ReviewUntil) ||
			subtle.ConstantTimeCompare([]byte(c.ReviewDigest), []byte(reviewDigest(o.id, action, cmd, token))) != 1 {
			return ErrCampaignConflict
		}
		var err error
		out, err = applyCampaignTransition(tx, o.id, action, cmd, now)
		return err
	})
	if err != nil {
		return CampaignReceipt{}, err
	}
	return out, nil
}

// A failed audit aborts the entire operation, including any version freeze,
// run or outbox insert. Never store the body, predicate, sample IDs or nonce.
func auditCampaign(tx *gorm.DB, actor uint64, action string, before, after inboxmail.CampaignEntity, now time.Time) error {
	var attachments int64
	if err := tx.Model(&inboxmail.CampaignAttachmentEntity{}).Where("campaign_id=?", after.Id).Count(&attachments).Error; err != nil {
		return err
	}
	payload, err := json.Marshal(optlogger.MessagePayload{
		MessageCode: "admin.opt.inbox.campaign",
		Params: optlogger.MessageParams{
			"action": action, "campaignId": after.Id, "versionId": after.MessageVersionId,
			"beforeHash": before.ConfigHash, "afterHash": after.ConfigHash,
			"beforeStatus": before.Status, "afterStatus": after.Status, "revision": after.Revision,
			"estimatedRecipients": after.EstimatedRecipients, "maxRecipients": after.MaxRecipients,
			"attachments": attachments, "estimatedGrants": estimateGrants(after.EstimatedRecipients, after.MaxRecipients, uint64(attachments)),
			"retracted": after.RetractedAt != nil,
		},
	})
	if err != nil {
		return err
	}
	return tx.Create(&optRecord.Entity{OptUserId: actor, OptType: int(optlogger.ManageInboxCampaign), TargetType: int(optlogger.System),
		TargetId: strconv.FormatUint(after.Id, 10), OptInfo: string(payload), CreatedAt: now.UTC()}).Error
}
