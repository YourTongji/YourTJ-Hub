package inboxmail

import "time"

// PopupImpressionEntity is the short-lived frequency ledger. One accepted
// display per account and opaque UI session, never a login or device token.
// Lifetime count and first occurrences remain on Delivery after cleanup.
type PopupImpressionEntity struct {
	Id          uint64    `gorm:"primaryKey;autoIncrement"`
	UserId      uint64    `gorm:"not null;uniqueIndex:uniq_inbox_popup_session,priority:1;index:idx_inbox_popup_window,priority:1"`
	SessionHash string    `gorm:"type:char(64);not null;uniqueIndex:uniq_inbox_popup_session,priority:2" json:"-"`
	DeliveryId  uint64    `gorm:"not null;index:idx_inbox_popup_delivery,priority:1"`
	ShownAt     time.Time `gorm:"not null;index:idx_inbox_popup_window,priority:2;index:idx_inbox_popup_expiry;index:idx_inbox_popup_delivery,priority:2"`
}

func (*PopupImpressionEntity) TableName() string { return "inbox_popup_impression" }
