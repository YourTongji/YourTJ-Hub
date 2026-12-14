package inboxmailservice

import (
	"crypto/sha256"
	"errors"
	"fmt"
	"math"
	"regexp"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

type PopupQuery struct {
	Session string `json:"session"`
}

type PopupCandidate struct {
	Available  bool   `json:"available"`
	DeliveryID MailID `json:"deliveryId,omitempty"`
	SnoozeDays int    `json:"snoozeDays,omitempty"`
}

type PopupAction struct {
	Session    string `json:"session"`
	DeliveryID MailID `json:"deliveryId"`
	Action     string `json:"action"`
}

type PopupDecision struct {
	Changed     bool       `json:"changed"`
	State       string     `json:"state"`
	SnoozeUntil *time.Time `json:"snoozeUntil,omitempty"`
}

var sessionPattern = regexp.MustCompile(`^[A-Za-z0-9_-]{16,96}$`)

func sessionHash(userID uint64, session string) string {
	return fmt.Sprintf("%x", sha256.Sum256([]byte(fmt.Sprintf("%d:%s", userID, session))))
}

// Fetching candidates does not reserve a session or increment impressions.
// The same selection is checked again while serializing impressions per account.
func FindPopup(db *gorm.DB, userID uint64, q PopupQuery, now time.Time) (PopupCandidate, error) {
	var out PopupCandidate
	if userID == 0 || userID > math.MaxInt64 || !sessionPattern.MatchString(q.Session) {
		return out, ErrMailParams
	}
	now = now.UTC()
	history := func() *gorm.DB { return db.Model(&inboxmail.PopupImpressionEntity{}).Where("user_id=?", userID) }
	var consumed, daily int64
	if err := history().Where("session_hash=?", sessionHash(userID, q.Session)).Count(&consumed).Error; err != nil || consumed != 0 {
		return out, err
	}
	if err := history().Where("shown_at > ?", now.Add(-24*time.Hour)).Count(&daily).Error; err != nil || daily >= 2 {
		return out, err
	}

	type choice struct {
		ID           uint64
		Priority     int
		CreatedAt    time.Time
		PopupCount   int
		Presentation inboxmail.PresentationSpec `gorm:"serializer:json"`
	}
	// Page narrow projections by keyset. An ineligible high-priority item
	// must not starve lower-priority letters. Do not load content or recipients.
	const page = 32
	var last *choice
	for {
		query := VisibleDeliveries(db, userID, now).
			Joins("JOIN inbox_campaign c ON c.id=inbox_delivery.campaign_id AND c.status<>?", inboxmail.CampaignStatusTest).
			Joins("JOIN inbox_message_version v ON v.id=inbox_delivery.message_version_id AND v.status=?", inboxmail.StatusPublished).
			Where("inbox_delivery.is_archived=? AND inbox_delivery.is_read=? AND inbox_delivery.source_type<>?", false, false, inboxmail.DeliverySourceTest).
			Where("inbox_delivery.popup_state IN ? AND inbox_delivery.popup_count<3 AND (inbox_delivery.popup_snooze_until IS NULL OR inbox_delivery.popup_snooze_until<=?)",
				[]string{inboxmail.PopupStatePending, inboxmail.PopupStateShown, inboxmail.PopupStateDismissed, inboxmail.PopupStateCollapsed, inboxmail.PopupStateSnoozed}, now)
		if last != nil {
			query = query.Where("(c.priority,inbox_delivery.created_at,inbox_delivery.id)<(?,?,?)", last.Priority, last.CreatedAt, last.ID)
		}
		var rows []choice
		err := query.Select("inbox_delivery.id,inbox_delivery.created_at,inbox_delivery.popup_count,c.priority,c.presentation").
			Order("c.priority DESC,inbox_delivery.created_at DESC,inbox_delivery.id DESC").Limit(page).Scan(&rows).Error
		if err != nil {
			return out, err
		}
		for _, r := range rows {
			p := r.Presentation
			if !p.PopupEnabled || p.DailyLimit > 0 && daily >= int64(p.DailyLimit) || p.MaxImpressions > 0 && r.PopupCount >= p.MaxImpressions ||
				now.Before(r.CreatedAt.Add(time.Duration(p.PopupDelaySeconds)*time.Second)) {
				continue
			}
			return PopupCandidate{Available: true, DeliveryID: MailID(r.ID), SnoozeDays: p.SnoozeDays}, nil
		}
		if len(rows) < page {
			return out, nil
		}
		last = &rows[len(rows)-1]
	}
}

func ChangePopup(db *gorm.DB, userID uint64, q PopupAction) (PopupDecision, error) {
	return changePopup(db, userID, q, time.Now)
}

func changePopup(db *gorm.DB, userID uint64, q PopupAction, clock func() time.Time) (PopupDecision, error) {
	var out PopupDecision
	if userID == 0 || userID > math.MaxInt64 || q.DeliveryID == 0 || q.DeliveryID > math.MaxInt64 || !sessionPattern.MatchString(q.Session) {
		return out, ErrMailParams
	}
	switch q.Action {
	case "impression", "collapse", "dismiss", "snooze_1d", "snooze_7d", "never_show":
	default:
		return out, ErrMailParams
	}
	id := uint64(q.DeliveryID)
	err := db.Transaction(func(tx *gorm.DB) error {
		scope := claimScope{userID: userID, id: id, clock: clock}
		var c inboxmail.CampaignEntity
		err := tx.Clauses(clause.Locking{Strength: "SHARE"}).Select("id", "presentation", "expires_at").
			Where("id IN (?) AND retracted_at IS NULL AND status<>?", scope.owned(tx).Select("campaign_id"), inboxmail.CampaignStatusTest).Take(&c).Error
		if err != nil {
			return err
		}
		if !c.Presentation.PopupEnabled {
			return ErrMailNotFound
		}
		// Different sessions and letters share a rolling 24h budget. Lock
		// the account before rechecking the authoritative candidate, including
		// across multiple servers. Only impressions can consume this budget.
		if q.Action == "impression" {
			var owner users.EntityComplete
			if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Select("id").Where("id=?", userID).Take(&owner).Error; err != nil {
				return err
			}
		}
		var d inboxmail.DeliveryEntity
		if err := scope.owned(tx).Clauses(clause.Locking{Strength: "UPDATE"}).Where("campaign_id=?", c.Id).Take(&d).Error; err != nil {
			return err
		}
		now := clock().UTC()
		if deadline := earlierDeadline(d.ExpiresAt, c.ExpiresAt); deadline != nil && !now.Before(*deadline) {
			return ErrMailNotFound
		}
		out = PopupDecision{State: d.PopupState, SnoozeUntil: d.PopupSnoozeUntil}
		if d.PopupState == inboxmail.PopupStateMuted {
			return nil
		}
		changes := map[string]any{}
		hash := sessionHash(userID, q.Session)
		if q.Action == "impression" {
			best, err := FindPopup(tx, userID, PopupQuery{Session: q.Session}, now)
			if err != nil || best.DeliveryID != q.DeliveryID {
				return err
			}
			fact := inboxmail.PopupImpressionEntity{UserId: userID, SessionHash: hash, DeliveryId: id, ShownAt: now}
			if err := tx.Create(&fact).Error; err != nil {
				return err
			}
			changes["popup_count"] = d.PopupCount + 1
			if d.FirstImpressionAt == nil {
				changes["first_impression_at"] = now
			}
			out.State = inboxmail.PopupStateShown
			out.SnoozeUntil = nil
		} else {
			// A delayed response from another screen cannot replace a newer
			// decision or extend a snooze on retry.
			var latest inboxmail.PopupImpressionEntity
			res := tx.Where("user_id=? AND delivery_id=?", userID, id).Order("shown_at DESC,id DESC").Limit(1).Find(&latest)
			if res.Error != nil || latest.SessionHash != hash {
				return res.Error
			}
			if q.Action != "never_show" && d.PopupState != inboxmail.PopupStateShown && d.PopupState != inboxmail.PopupStateCollapsed {
				return nil
			}
			switch q.Action {
			case "collapse":
				out.State = inboxmail.PopupStateCollapsed
			case "dismiss":
				out.State = inboxmail.PopupStateDismissed
				if d.FirstDismissedAt == nil {
					changes["first_dismissed_at"] = now
				}
			case "snooze_1d", "snooze_7d":
				out.State = inboxmail.PopupStateSnoozed
				days := 1
				if q.Action == "snooze_7d" {
					days = 7
				}
				until := now.Add(time.Duration(days) * 24 * time.Hour)
				out.SnoozeUntil = &until
				if d.FirstSnoozedAt == nil {
					changes["first_snoozed_at"] = now
				}
			case "never_show":
				out.State = inboxmail.PopupStateMuted
				out.SnoozeUntil = nil
			}
			if out.State == d.PopupState {
				return nil
			}
		}
		changes["popup_state"] = out.State
		changes["popup_snooze_until"] = out.SnoozeUntil
		changes["popup_decided_at"] = now
		out.Changed = true
		return tx.Model(&d).Updates(changes).Error
	})
	if errors.Is(err, gorm.ErrRecordNotFound) {
		err = ErrMailNotFound
	}
	if err != nil {
		return PopupDecision{}, err
	}
	return out, nil
}
