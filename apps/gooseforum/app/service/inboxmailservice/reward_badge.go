package inboxmailservice

import (
	"encoding/json"
	"errors"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/badgeservice"
)

type badgeReward struct{}

func badgeCode(payload json.RawMessage) (string, error) {
	f := payloadFields(payload)
	var code string
	if len(f) != 1 || json.Unmarshal(f["badgeCode"], &code) != nil || !referenceKey.MatchString(code) {
		return "", ErrInvalidReward
	}
	return code, nil
}

func (badgeReward) Validate(payload json.RawMessage) error {
	_, err := badgeCode(payload)
	return err
}

func (badgeReward) Snapshot(tx *gorm.DB, payload json.RawMessage) (RewardDisplay, error) {
	code, err := badgeCode(payload)
	if err != nil {
		return RewardDisplay{}, err
	}
	badge, err := badgeservice.ManualDefinitionTx(tx, code)
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return RewardDisplay{}, ErrInvalidReward
	}
	if err != nil {
		return RewardDisplay{}, err
	}
	return RewardDisplay{Name: badge.Name, Description: badge.Description, IconURL: badge.IconURL}, nil
}

func (h badgeReward) Estimate(payload json.RawMessage, recipients uint64) (uint64, error) {
	if err := h.Validate(payload); err != nil {
		return 0, err
	}
	return recipients, nil // upper bound, including recipients who may already own it
}

func (h badgeReward) Grant(tx *gorm.DB, g RewardGrant) (string, error) {
	status, err := h.Inspect(tx, g)
	if err != nil || status != "" {
		return status, err
	}
	if _, err := h.Snapshot(tx, g.Payload); err != nil {
		return "", err
	}
	code, err := badgeCode(g.Payload)
	if err != nil {
		return "", err
	}
	granted, err := userBadges.GrantRewardTx(tx, g.UserID, code, g.Name, g.sourceKey(), g.ActorID)
	if err != nil {
		return "", err
	}
	if !granted {
		return inboxmail.ClaimStatusAlreadyOwned, nil
	}
	return inboxmail.ClaimStatusGranted, nil
}

func (badgeReward) Inspect(tx *gorm.DB, g RewardGrant) (string, error) {
	if g.UserID == 0 || g.DeliveryID == 0 || g.AttachmentID == 0 {
		return "", ErrInvalidReward
	}
	code, err := badgeCode(g.Payload)
	if err != nil {
		return "", err
	}
	same, owned, err := userBadges.InspectRewardTx(tx, g.UserID, code, g.sourceKey())
	if err != nil {
		return "", err
	}
	if same {
		return inboxmail.ClaimStatusGranted, nil
	}
	if owned {
		return inboxmail.ClaimStatusAlreadyOwned, nil
	}
	return "", nil
}
