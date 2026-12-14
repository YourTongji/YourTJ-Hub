package inboxmail

import (
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// AnonymizeExpiredBatchTx preserves the totals needed for administration.
// The campaign and the grant window must both be terminal. No
// deadline means the recipient still has a permanent letter, even after a run
// has finished. Never clear an active user's pending or retryable claim.
func AnonymizeExpiredBatchTx(tx *gorm.DB, before time.Time, limit int) (int64, error) {
	if limit <= 0 {
		return 0, nil
	}
	terminal := tx.Model(&CampaignEntity{}).Select("id").Where("status IN ?", []string{CampaignStatusCompleted, CampaignStatusCancelled, CampaignStatusFailed})
	unfinished := tx.Model(&ClaimEntity{}).Select("1").Where("delivery_id=inbox_delivery.id AND status NOT IN ?", []string{ClaimStatusGranted, ClaimStatusAlreadyOwned, ClaimStatusExpired})
	var ids []uint64
	err := tx.Model(&DeliveryEntity{}).Clauses(clause.Locking{Strength: "UPDATE", Options: "SKIP LOCKED"}).
		Where("expires_at < ? AND user_id > 0 AND campaign_id IN (?)", before.UTC(), terminal).
		// An unopened or partly claimed letter does not update its projection
		// at expiry. Retain unknown states and every outstanding claim fact.
		Where("claim_state IN ? AND NOT EXISTS (?)",
			[]string{ClaimStateNone, ClaimStateClaimed, ClaimStateExpired, ClaimStateUnclaimed, ClaimStatePartial}, unfinished).
		Order("expires_at,id").Limit(min(limit, 500)).Pluck("id", &ids).Error
	if err != nil || len(ids) == 0 {
		return 0, err
	}
	if err := tx.Where("delivery_id IN ?", ids).Delete(&PopupImpressionEntity{}).Error; err != nil {
		return 0, err
	}
	if err := unlinkRewards(tx, tx.Model(&ClaimEntity{}).Where("delivery_id IN ?", ids)); err != nil {
		return 0, err
	}
	if err := tx.Model(&ClaimEntity{}).Where("delivery_id IN ?", ids).Updates(map[string]any{
		"user_id": AnonymizedUserID, "source_key": gorm.Expr("? || CAST(id AS TEXT)", anonymizedClaimKeyPrefix), "last_error": "",
	}).Error; err != nil {
		return 0, err
	}
	r := tx.Model(&DeliveryEntity{}).Where("id IN ?", ids).Updates(map[string]any{
		"user_id": AnonymizedUserID, "dedupe_key": gorm.Expr("? || CAST(id AS TEXT)", anonymizedDeliveryKeyPrefix), "trigger_event_id": "", "suppression_reason": "",
	})
	return r.RowsAffected, r.Error
}
