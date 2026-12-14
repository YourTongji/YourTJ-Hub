package inboxmailservice

import (
	"errors"
	"math"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

var ErrMailForbidden = errors.New("delivery unavailable")
var errDeliveryExpired = errors.New("inboxmail: claim window closed")

type ClaimResult struct {
	DeliveryID  MailID           `json:"deliveryId"`
	ClaimState  string           `json:"claimState"`
	Claimable   bool             `json:"claimable"`
	Attachments []AttachmentView `json:"attachments"`
}

// ClaimAll does not accept an actor, amount, reward key or client-provided
// timestamp. An independent commit per attachment preserves earlier successes.
func ClaimAll(db *gorm.DB, userID, id uint64) (ClaimResult, error) {
	return claimAll(db, userID, id, time.Now)
}

type claimScope struct {
	userID, id, campaignID uint64
	clock                  func() time.Time
}

type claimTarget struct {
	settled  string
	delivery inboxmail.DeliveryEntity
	expires  *time.Time
	actorID  uint64
	now      time.Time
}

func claimAll(db *gorm.DB, userID, id uint64, clock func() time.Time) (ClaimResult, error) {
	var out ClaimResult
	if userID == 0 || userID > math.MaxInt64 || id == 0 || id > math.MaxInt64 {
		return out, ErrMailParams
	}
	s := claimScope{userID: userID, id: id, clock: clock}
	// Establish ownership before reading any attachment, including on replay.
	var d inboxmail.DeliveryEntity
	err := s.owned(db).Select("campaign_id").Take(&d).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return out, ErrMailForbidden
	}
	if err != nil {
		return out, err
	}
	s.campaignID = d.CampaignId
	var pending []inboxmail.CampaignAttachmentEntity
	err = s.locked(db, func(tx *gorm.DB, target claimTarget) error {
		done := tx.Model(&inboxmail.ClaimEntity{}).Select("attachment_id").
			Where("delivery_id=? AND user_id=? AND status IN ?", id, userID, []string{inboxmail.ClaimStatusGranted, inboxmail.ClaimStatusAlreadyOwned, inboxmail.ClaimStatusExpired})
		if err := tx.Where("campaign_id=? AND id NOT IN (?)", s.campaignID, done).Order("sort_order,id").Find(&pending).Error; err != nil {
			return err
		}
		if len(pending) == 0 {
			return target.result(tx, &out)
		}
		return nil
	})
	if errors.Is(err, errDeliveryExpired) {
		return s.committedReceipt(db, ErrMailForbidden)
	}
	if err != nil {
		return ClaimResult{}, err
	}
	for _, a := range pending {
		// Count a new outcome only after its delivery projection also commits.
		var current ClaimResult
		var outcome string
		if err := s.locked(db, func(tx *gorm.DB, t claimTarget) error {
			if err := t.settle(tx, a, s.clock); err != nil {
				return err
			}
			outcome = t.settled
			return t.result(tx, &current)
		}); err != nil {
			if errors.Is(err, ErrMailForbidden) || errors.Is(err, ErrInvalidReward) {
				return ClaimResult{}, err
			}
			if errors.Is(err, errDeliveryExpired) {
				err = ErrMailForbidden
			}
			return s.committedReceipt(db, err)
		}
		out = current
		if outcome != "" {
			observeClaim(outcome)
		}
	}
	return out, nil
}

func (s claimScope) owned(db *gorm.DB) *gorm.DB {
	return db.Model(&inboxmail.DeliveryEntity{}).Where("id=? AND user_id=? AND status=? AND source_type<>?", s.id, s.userID, inboxmail.DeliveryStatusDelivered, inboxmail.DeliverySourceTest)
}

// A previous item can have committed before the next transaction fails or
// the delivery expires. Reacquire both locks and read a receipt from durable
// facts only. Retraction, anonymization and owner changes still deny access.
// If nothing settled, preserve the original failure instead of returning 200.
func (s claimScope) committedReceipt(db *gorm.DB, cause error) (ClaimResult, error) {
	var out ClaimResult
	err := s.withOwner(db, func(tx *gorm.DB, t claimTarget) error {
		var n int64
		if err := tx.Model(&inboxmail.ClaimEntity{}).Where("delivery_id=? AND user_id=? AND campaign_id=? AND status IN ?", s.id, s.userID, s.campaignID,
			[]string{inboxmail.ClaimStatusGranted, inboxmail.ClaimStatusAlreadyOwned, inboxmail.ClaimStatusExpired, inboxmail.ClaimStatusFailed}).Count(&n).Error; err != nil {
			return err
		}
		if n == 0 {
			return cause
		}
		var err error
		out, err = t.project(tx)
		return err
	})
	if err != nil {
		return ClaimResult{}, err
	}
	return out, nil
}

func (s claimScope) locked(db *gorm.DB, fn func(*gorm.DB, claimTarget) error) error {
	return s.withOwner(db, func(tx *gorm.DB, t claimTarget) error {
		if t.expires != nil && !t.now.Before(*t.expires) {
			return errDeliveryExpired
		}
		return fn(tx, t)
	})
}

// Campaign SHARE fences retraction. Serialize only the recipient's delivery.
// The access check and timestamp are repeated after waiting for both locks.
func (s claimScope) withOwner(db *gorm.DB, fn func(*gorm.DB, claimTarget) error) error {
	return db.Transaction(func(tx *gorm.DB) error {
		var c inboxmail.CampaignEntity
		err := tx.Clauses(clause.Locking{Strength: "SHARE"}).Select("id", "created_by", "expires_at").
			Where("id=? AND retracted_at IS NULL AND status<>?", s.campaignID, inboxmail.CampaignStatusTest).Take(&c).Error
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return ErrMailForbidden
		}
		if err != nil {
			return err
		}
		var d inboxmail.DeliveryEntity
		err = s.owned(tx).Clauses(clause.Locking{Strength: "UPDATE"}).Where("campaign_id=?", s.campaignID).Take(&d).Error
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return ErrMailForbidden
		}
		if err != nil {
			return err
		}
		now := s.clock().UTC()
		deadline := earlierDeadline(d.ExpiresAt, c.ExpiresAt)
		return fn(tx, claimTarget{delivery: d, expires: deadline, actorID: c.CreatedBy, now: now})
	})
}

func (t *claimTarget) settle(tx *gorm.DB, a inboxmail.CampaignAttachmentEntity, clock func() time.Time) error {
	d := t.delivery
	if a.CampaignId != d.CampaignId {
		return ErrMailForbidden
	}
	key := inboxmail.ClaimSourceKey(d.Id, a.Id)
	row := inboxmail.ClaimEntity{DeliveryId: d.Id, AttachmentId: a.Id, UserId: d.UserId, CampaignId: d.CampaignId,
		Handler: a.Handler, SourceKey: key, Status: inboxmail.ClaimStatusPending, ClaimedAt: t.now}
	inserted := tx.Clauses(clause.OnConflict{
		Columns: []clause.Column{{Name: "delivery_id"}, {Name: "attachment_id"}}, DoNothing: true,
	}).Create(&row)
	if inserted.Error != nil {
		return inserted.Error
	}
	if inserted.RowsAffected == 0 {
		// A concurrent claimant may already have settled this exact item.
		row = inboxmail.ClaimEntity{}
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("delivery_id=? AND attachment_id=? AND user_id=? AND campaign_id=?", d.Id, a.Id, d.UserId, d.CampaignId).Take(&row).Error; err != nil {
			return err
		}
		if inboxmail.IsSuccessfulClaimStatus(row.Status) || row.Status == inboxmail.ClaimStatusExpired {
			return nil
		}
		if !inboxmail.IsRetryableClaimStatus(row.Status) || row.SourceKey != key || row.Handler != a.Handler {
			return ErrInvalidReward
		}
		row.RetryCount++
	}
	deadline := earlierDeadline(t.expires, a.ExpiresAt)
	status, reason := inboxmail.ClaimStatusExpired, ""
	var grantedAt *time.Time
	if deadline == nil || t.now.Before(*deadline) {
		// A handler failure may leave PostgreSQL in an aborted transaction.
		// Undo its writes before persisting a retryable failure on the same claim.
		if err := tx.SavePoint("grant_reward").Error; err != nil {
			return err
		}
		h, grantErr := rewardHandler(a.Handler)
		if grantErr == nil {
			status, grantErr = h.Grant(tx, RewardGrant{UserID: d.UserId, DeliveryID: d.Id, AttachmentID: a.Id, ActorID: t.actorID, Name: a.Name, Payload: a.Payload})
		}
		finished := clock().UTC()
		t.now = finished
		expired := deadline != nil && !finished.Before(*deadline)
		if expired || grantErr != nil || !inboxmail.IsSuccessfulClaimStatus(status) {
			if err := tx.RollbackTo("grant_reward").Error; err != nil {
				return err
			}
			if expired {
				status = inboxmail.ClaimStatusExpired
			} else {
				status, reason = inboxmail.ClaimStatusFailed, "grant_failed"
			}
		} else {
			grantedAt = &finished
		}
	}
	r := tx.Model(&inboxmail.ClaimEntity{}).Where("id=? AND user_id=?", row.Id, d.UserId).
		Updates(map[string]any{"status": status, "last_error": reason, "granted_at": grantedAt, "retry_count": row.RetryCount})
	if r.Error != nil {
		return r.Error
	}
	if r.RowsAffected != 1 {
		return gorm.ErrRecordNotFound
	}
	t.settled = status
	return nil
}

// Rebuild from committed claim facts plus the current item's changes. A mixed
// granted/expired delivery is partial but cannot be retried without live items.
func (t claimTarget) project(tx *gorm.DB) (ClaimResult, error) {
	d := t.delivery
	items, err := attachmentViews(tx, d.UserId, d.Id, d.CampaignId, t.expires, t.now)
	if err != nil {
		return ClaimResult{}, err
	}
	state, available := claimSummary(items)
	return ClaimResult{DeliveryID: MailID(d.Id), Attachments: items, ClaimState: state, Claimable: available}, nil
}

func (t claimTarget) result(tx *gorm.DB, out *ClaimResult) error {
	d := t.delivery
	projection, err := t.project(tx)
	if err != nil {
		return err
	}
	if projection.ClaimState != d.ClaimState {
		r := tx.Model(&inboxmail.DeliveryEntity{}).Where("id=? AND user_id=?", d.Id, d.UserId).Update("claim_state", projection.ClaimState)
		if r.Error != nil {
			return r.Error
		}
		if r.RowsAffected != 1 {
			return ErrMailForbidden
		}
	}
	*out = projection
	return nil
}

func claimSummary(items []AttachmentView) (string, bool) {
	success, available := 0, false
	for _, a := range items {
		switch a.Status {
		case inboxmail.ClaimStatusGranted, inboxmail.ClaimStatusAlreadyOwned:
			success++
		case "unclaimed", inboxmail.ClaimStatusPending, inboxmail.ClaimStatusFailed:
			available = true
		}
	}
	switch {
	case len(items) == 0:
		return inboxmail.ClaimStateNone, false
	case success == len(items):
		return inboxmail.ClaimStateClaimed, false
	case success != 0:
		return inboxmail.ClaimStatePartial, available
	case !available:
		return inboxmail.ClaimStateExpired, false
	default:
		return inboxmail.ClaimStateUnclaimed, true
	}
}
