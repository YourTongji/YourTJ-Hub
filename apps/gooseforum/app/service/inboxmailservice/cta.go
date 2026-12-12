package inboxmailservice

import (
	"errors"
	"math"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

// RecordCTA records at most one click per letter. The client supplies no URL,
// destination, account, campaign or timestamp. Only the published action card
// on a visible, owned, non-test delivery can contribute to the denominator.
func RecordCTA(db *gorm.DB, userID, id uint64, now time.Time) (MailChange, error) {
	var out MailChange
	if userID == 0 || id == 0 || id > math.MaxInt64 {
		return out, ErrMailParams
	}
	scope := func() *gorm.DB {
		return inboxmail.VisibleDeliveries(db, userID, now).Where("id=? AND source_type<>?", id, inboxmail.DeliverySourceTest)
	}
	var v inboxmail.MessageVersionEntity
	err := db.Select("blocks").Where("status=? AND id IN (?)", inboxmail.StatusPublished, scope().Select("message_version_id")).Take(&v).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return out, ErrMailNotFound
	}
	if err != nil {
		return out, err
	}
	if !hasAction(v) {
		return out, ErrMailParams
	}
	r := scope().Where("first_cta_at IS NULL").Update("first_cta_at", now.UTC())
	return MailChange{Changed: r.RowsAffected}, r.Error
}
