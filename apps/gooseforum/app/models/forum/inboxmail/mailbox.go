package inboxmail

import (
	"time"

	"gorm.io/gorm"
)

// VisibleDeliveries is the common ownership boundary for reads, counters and
// mutations. Cancelling stops future work. Retraction/expiry hides existing mail.
func VisibleDeliveries(db *gorm.DB, userID uint64, now time.Time) *gorm.DB {
	campaigns := db.Model(&CampaignEntity{}).Select("id").Where("retracted_at IS NULL AND (expires_at IS NULL OR expires_at > ?)", now.UTC())
	return db.Model(&DeliveryEntity{}).Where("inbox_delivery.user_id = ? AND inbox_delivery.user_id > 0 AND inbox_delivery.status = ? AND (inbox_delivery.expires_at IS NULL OR inbox_delivery.expires_at > ?) AND inbox_delivery.campaign_id IN (?)", userID, DeliveryStatusDelivered, now.UTC(), campaigns)
}

// ClaimableSQL is shared by the list filter, row flags and badge. The single
// parameter is the UTC evaluation time. An expired attachment cannot revive
// a partial delivery that has already received its other rewards.
const ClaimableSQL = `(inbox_delivery.claim_state IN ('unclaimed','partial') AND EXISTS (
 SELECT 1 FROM inbox_campaign_attachment AS a
 WHERE a.campaign_id=inbox_delivery.campaign_id
 AND (a.expires_at IS NULL OR a.expires_at > ?)
 AND NOT EXISTS (
  SELECT 1 FROM inbox_claim AS cl
  WHERE cl.delivery_id=inbox_delivery.id AND cl.user_id=inbox_delivery.user_id
  AND cl.attachment_id=a.id AND cl.status IN ('granted','already_owned','expired')
 )
))`

type MailboxSignals struct {
	InboxMail   bool  `json:"inboxMail"`
	UnreadCount int64 `json:"unreadCount"`
	Claimable   bool  `json:"claimable"`
}

// Signals reads committed owner facts on every poll, including the passage of
// time. No TTL or process-local invalidation window applies to inbox mail.
func Signals(db *gorm.DB, userID uint64, now time.Time) (MailboxSignals, error) {
	var s MailboxSignals
	err := VisibleDeliveries(db, userID, now).Where("is_archived = ? AND (is_read = ? OR claim_state IN ?)", false, false, []string{ClaimStateUnclaimed, ClaimStatePartial}).
		Select("COUNT(CASE WHEN NOT is_read THEN 1 END) AS unread_count, COUNT(CASE WHEN "+ClaimableSQL+" THEN 1 END) > 0 AS claimable", now.UTC()).Scan(&s).Error
	s.InboxMail = s.UnreadCount > 0
	return s, err
}
