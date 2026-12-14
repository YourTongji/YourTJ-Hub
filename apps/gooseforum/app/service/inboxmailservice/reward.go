package inboxmailservice

import (
	"encoding/json"
	"errors"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

const (
	RewardBadge     = "badge"
	RewardPoints    = "points"
	RewardInventory = "inventory"
)

var (
	ErrInvalidReward     = errors.New("invalid or unavailable reward")
	ErrUnsupportedReward = errors.New("unsupported reward kind")
)

// RewardHandler works in the caller's transaction. Grant must be idempotent
// for the delivery/attachment source. No network or notification side effects
// are allowed before commit.
type RewardHandler interface {
	Validate(json.RawMessage) error
	Snapshot(*gorm.DB, json.RawMessage) (RewardDisplay, error)
	Estimate(json.RawMessage, uint64) (uint64, error)
	Grant(*gorm.DB, RewardGrant) (string, error)
	Inspect(*gorm.DB, RewardGrant) (string, error)
}

type RewardDisplay struct {
	Name        string
	Description string
	IconURL     string
}

type RewardGrant struct {
	UserID, DeliveryID, AttachmentID, ActorID uint64
	Payload                                   json.RawMessage
	Name                                      string
}

func (g RewardGrant) sourceKey() string {
	return inboxmail.ClaimSourceKey(g.DeliveryID, g.AttachmentID)
}

// Server-owned dispatch table. Points and inventory reserve names only.
// Payloads never select a class, function, or external execution target.
func rewardHandler(kind string) (RewardHandler, error) {
	switch kind {
	case RewardBadge:
		return badgeReward{}, nil
	default:
		return nil, ErrUnsupportedReward
	}
}

func freezeRewards(tx *gorm.DB, campaignID uint64, spec CampaignSpec) error {
	for _, a := range spec.Attachments {
		handler, err := rewardHandler(a.Handler)
		if err != nil {
			return err
		}
		snap, err := handler.Snapshot(tx, a.Payload)
		if err != nil {
			return err
		}
		r := tx.Model(&inboxmail.CampaignAttachmentEntity{}).Where("campaign_id=? AND attachment_key=?", campaignID, a.Key).
			Updates(map[string]any{"name": snap.Name, "description": snap.Description, "icon_url": snap.IconURL})
		if r.Error != nil {
			return r.Error
		}
		if r.RowsAffected != 1 {
			return ErrCampaignConflict
		}
	}
	return nil
}

type AttachmentView struct {
	ID          MailID     `json:"id"`
	Key         string     `json:"key"`
	Kind        string     `json:"kind"`
	IconURL     string     `json:"iconUrl"`
	Name        string     `json:"name"`
	Description string     `json:"description"`
	Quantity    uint64     `json:"quantity"`
	Status      string     `json:"status"`
	Deadline    *time.Time `json:"deadline,omitempty"`
}

func earlierDeadline(a, b *time.Time) *time.Time {
	if a == nil || (b != nil && b.Before(*a)) {
		return b
	}
	return a
}

// Only for the authenticated owner's visible mail or a verified prior claim receipt.
// Return the frozen display, never the grant payload, source key or errors.
func attachmentViews(db *gorm.DB, userID, deliveryID, campaignID uint64, expires *time.Time, now time.Time) ([]AttachmentView, error) {
	var rows []struct {
		ID                                                         uint64
		AttachmentKey, Handler, Name, Description, IconURL, Status string
		ExpiresAt                                                  *time.Time
	}
	err := db.Table("inbox_campaign_attachment AS a").
		Select("a.id, a.attachment_key, a.handler, a.name, a.description, a.icon_url, a.expires_at, cl.status").
		Joins("LEFT JOIN inbox_claim AS cl ON cl.attachment_id=a.id AND cl.delivery_id=? AND cl.user_id=?", deliveryID, userID).
		Where("a.campaign_id=?", campaignID).Order("a.sort_order,a.id").Scan(&rows).Error
	if err != nil {
		return nil, err
	}
	result := make([]AttachmentView, 0, len(rows))
	for _, a := range rows {
		status := a.Status
		if status == "" {
			status = "unclaimed"
		}
		deadline := earlierDeadline(a.ExpiresAt, expires)
		if !inboxmail.IsSuccessfulClaimStatus(status) && deadline != nil && !now.Before(*deadline) {
			status = inboxmail.ClaimStatusExpired
		}
		result = append(result, AttachmentView{ID: MailID(a.ID), Key: a.AttachmentKey, Kind: a.Handler, Name: a.Name, Description: a.Description, IconURL: a.IconURL, Quantity: 1, Status: status, Deadline: deadline})
	}
	return result, nil
}
