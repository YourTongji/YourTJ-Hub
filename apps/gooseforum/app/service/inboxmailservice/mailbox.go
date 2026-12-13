package inboxmailservice

import (
	"errors"
	"math"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"gorm.io/gorm"
)

var (
	ErrMailParams   = errors.New("invalid mailbox request")
	ErrMailNotFound = errors.New("mail not found")
)

type MailQuery struct {
	Filter string `json:"filter"`
	Cursor MailID `json:"cursor"`
	Limit  int    `json:"limit"`
}

type MailItem struct {
	DeliveryID MailID     `json:"deliveryId"`
	Title      string     `json:"title"`
	Summary    string     `json:"summary"`
	CreatedAt  time.Time  `json:"createdAt"`
	ExpiresAt  *time.Time `json:"expiresAt,omitempty"`
	IsRead     bool       `json:"isRead"`
	IsArchived bool       `json:"isArchived"`
	IsTest     bool       `json:"isTest,omitempty"`
	ClaimState string     `json:"claimState"`
	Claimable  bool       `json:"claimable"`
}

type MailPage struct {
	Items      []MailItem `json:"items"`
	NextCursor MailID     `json:"nextCursor"`
}

type MailContent struct {
	Attachments []AttachmentView `json:"attachments"`
	Item        MailItem         `json:"item"`
	Message     MessageView      `json:"message"`
}

type MailChange struct {
	Changed int64 `json:"changed"`
}

type mailRow struct {
	MailItem          `gorm:"embedded"`
	MessageVersionID  uint64
	CampaignID        uint64
	DeliveryExpiresAt *time.Time
}

func (r mailRow) item() MailItem {
	item := r.MailItem
	item.ExpiresAt = earlierDeadline(item.ExpiresAt, r.DeliveryExpiresAt)
	if item.ClaimState == inboxmail.ClaimStateUnclaimed && !item.Claimable {
		item.ClaimState = inboxmail.ClaimStateExpired
	}
	return item
}

// One bounded query for the page. No body, handler configuration, other
// recipients, or internal audit fields are part of the mailbox projection.
func mailRows(db *gorm.DB, userID uint64, now time.Time) *gorm.DB {
	return VisibleDeliveries(db, userID, now).
		Joins("JOIN inbox_campaign AS c ON c.id=inbox_delivery.campaign_id").
		Joins("JOIN inbox_message_version AS v ON v.id=inbox_delivery.message_version_id AND v.status=?", inboxmail.StatusPublished).
		Select(`inbox_delivery.id AS delivery_id, inbox_delivery.message_version_id, inbox_delivery.campaign_id, inbox_delivery.source_type = 'test' AS is_test,
   v.title, v.summary, inbox_delivery.created_at, c.expires_at, inbox_delivery.expires_at AS delivery_expires_at,
   inbox_delivery.is_read, inbox_delivery.is_archived, inbox_delivery.claim_state, `+inboxmail.ClaimableSQL+" AS claimable", now.UTC())
}

func ListMail(db *gorm.DB, userID uint64, q MailQuery, now time.Time) (MailPage, error) {
	page := MailPage{Items: []MailItem{}}
	if userID == 0 || userID > math.MaxInt64 || q.Cursor > math.MaxInt64 || q.Limit < 0 {
		return page, ErrMailParams
	}
	if q.Limit == 0 {
		q.Limit = 20
	}
	q.Limit = min(q.Limit, 50)
	query := mailRows(db, userID, now).Where("inbox_delivery.is_archived=?", q.Filter == "archived")
	switch q.Filter {
	case "", "all", "archived":
	case "unread":
		query = query.Where("inbox_delivery.is_read=?", false)
	case "claimable":
		query = query.Where(inboxmail.ClaimableSQL, now.UTC())
	default:
		return page, ErrMailParams
	}
	if q.Cursor != 0 {
		query = query.Where("inbox_delivery.id < ?", q.Cursor)
	}
	var rows []mailRow
	if err := query.Order("inbox_delivery.id DESC").Limit(q.Limit + 1).Scan(&rows).Error; err != nil {
		return page, err
	}
	if len(rows) > q.Limit {
		rows = rows[:q.Limit]
		page.NextCursor = rows[len(rows)-1].DeliveryID
	}
	for _, row := range rows {
		page.Items = append(page.Items, row.item())
	}
	return page, nil
}

// Rendering is side-effect free. Clients acknowledge via read only when the
// full body is visible. Prefetch and list requests cannot mark mail as read.
func MailDetail(db *gorm.DB, userID, id uint64, now time.Time) (MailContent, error) {
	var out MailContent
	if userID == 0 || id == 0 || id > math.MaxInt64 {
		return out, ErrMailParams
	}
	var r mailRow
	result := mailRows(db, userID, now).Where("inbox_delivery.id=?", id).Limit(1).Scan(&r)
	if result.Error != nil {
		return out, result.Error
	}
	if result.RowsAffected == 0 {
		return out, ErrMailNotFound
	}
	message, err := ReadVersion(db, r.MessageVersionID)
	if err != nil {
		return out, err
	}
	item := r.item()
	attachments, err := attachmentViews(db, userID, id, r.CampaignID, item.ExpiresAt, now)
	if err != nil {
		return out, err
	}
	if item.IsTest {
		for i := range attachments {
			attachments[i].Status = "dry_run"
		}
	}
	return MailContent{Item: item, Message: message, Attachments: attachments}, nil
}

func ChangeMail(db *gorm.DB, userID, id uint64, action string, now time.Time) (MailChange, error) {
	var out MailChange
	if userID == 0 || id > math.MaxInt64 || (id == 0) != (action == "read-all") {
		return out, ErrMailParams
	}
	now = now.UTC()
	scope := func() *gorm.DB {
		q := VisibleDeliveries(db, userID, now)
		if action == "read-all" {
			return q.Where("is_archived=?", false)
		}
		return q.Where("id=?", id)
	}
	// Conditional writes preserve the original read/archive timestamp on replay.
	var r *gorm.DB
	switch action {
	case "read", "read-all":
		r = scope().Where("is_read=?", false).Updates(map[string]any{"is_read": true, "read_at": now})
	case "archive":
		r = scope().Where("is_archived=?", false).Updates(map[string]any{"is_archived": true, "archived_at": now})
	case "unarchive":
		r = scope().Where("is_archived=?", true).Updates(map[string]any{"is_archived": false, "archived_at": nil})
	default:
		return out, ErrMailParams
	}
	if r.Error != nil {
		return out, r.Error
	}
	if r.RowsAffected == 0 && id != 0 {
		var count int64
		if err := scope().Count(&count).Error; err != nil {
			return out, err
		}
		if count == 0 {
			return out, ErrMailNotFound
		}
	}
	return MailChange{Changed: r.RowsAffected}, nil
}
