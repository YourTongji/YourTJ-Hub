package inboxmailservice

import (
	"errors"
	"fmt"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"gorm.io/gorm"
)

func TestInboxMailbox(t *testing.T)           { testMailbox(t, openDB(t)) }
func TestPostgreSQLInboxMailbox(t *testing.T) { testMailbox(t, openInboxPostgres(t)) }

func testMailbox(t *testing.T, db *gorm.DB) {
	c := dispatchCampaign(t, db, 2, basicCampaign())
	now := time.Now().UTC().Truncate(time.Microsecond)
	expiry := now.Add(time.Hour)
	attachment := inboxmail.CampaignAttachmentEntity{CampaignId: c.ID, AttachmentKey: "gift", Handler: "badge", Name: "Gift", ExpiresAt: &expiry}
	if err := db.Create(&attachment).Error; err != nil {
		t.Fatal(err)
	}
	deliver := func(id, owner uint64, status string) {
		t.Helper()
		row := inboxmail.DeliveryEntity{Id: id, UserId: owner, CampaignId: c.ID, MessageVersionId: c.MessageVersionID, DedupeKey: fmt.Sprintf("d-%d", id), Status: status, ClaimState: inboxmail.ClaimStateUnclaimed}
		if err := db.Create(&row).Error; err != nil {
			t.Fatal(err)
		}
	}
	for i := uint64(1); i <= 55; i++ {
		deliver(i, 1, "delivered")
	}
	deliver(56, 2, "delivered")
	deliver(57, 1, "suppressed")
	deliver(58, 1, "cancelled")
	deliver(59, 1, "failed")
	list := func(filter string, cursor uint64, limit int, at time.Time) MailPage {
		t.Helper()
		page, err := ListMail(db, 1, MailQuery{Filter: filter, Cursor: MailID(cursor), Limit: limit}, at)
		if err != nil {
			t.Fatal(err)
		}
		return page
	}
	page := list("all", 0, 500, now)
	if len(page.Items) != 50 || page.NextCursor != 6 || page.Items[0].DeliveryID != 55 || page.Items[0].Title != "Welcome" || !page.Items[0].Claimable {
		t.Fatalf("first page %d %#v", len(page.Items), page.NextCursor)
	}
	deliver(60, 1, "delivered")
	next := list("unread", uint64(page.NextCursor), 50, now)
	if len(next.Items) != 5 || next.NextCursor != 0 || next.Items[0].DeliveryID != 5 {
		t.Fatalf("next %+v", next)
	}
	for _, q := range []MailQuery{{Filter: "invalid"}, {Limit: -1}, {Cursor: ^MailID(0)}} {
		if _, err := ListMail(db, 1, q, now); !errors.Is(err, ErrMailParams) {
			t.Fatalf("invalid query: %v", err)
		}
	}
	for _, id := range []uint64{56, 57, 58, 59, 999} {
		if _, err := MailDetail(db, 1, id, now); !errors.Is(err, ErrMailNotFound) {
			t.Fatalf("detail %d: %v", id, err)
		}
		for _, action := range []string{"read", "archive", "unarchive"} {
			if _, err := ChangeMail(db, 1, id, action, now); !errors.Is(err, ErrMailNotFound) {
				t.Fatalf("action %s %d: %v", action, id, err)
			}
		}
	}
	detail, err := MailDetail(db, 1, 55, now)
	if err != nil || detail.Message.BodyMarkdown != "**Welcome**" || detail.Item.IsRead {
		t.Fatalf("detail %+v %v", detail, err)
	}
	signals := func(n int64, claimable bool, at time.Time) {
		t.Helper()
		s, err := inboxmail.Signals(db, 1, at)
		if err != nil || s.UnreadCount != n || s.InboxMail != (n > 0) || s.Claimable != claimable {
			t.Fatalf("signals %+v: %v", s, err)
		}
	}
	change := func(id uint64, action string, at time.Time, want int64) {
		t.Helper()
		result, err := ChangeMail(db, 1, id, action, at)
		if err != nil || result.Changed != want {
			t.Fatalf("%s %+v: %v", action, result, err)
		}
	}
	signals(56, true, now)
	change(55, "archive", now, 1)
	change(55, "archive", now.Add(time.Minute), 0)
	if archived := list("archived", 0, 10, now); len(archived.Items) != 1 || archived.Items[0].IsRead || !archived.Items[0].Claimable {
		t.Fatal(archived)
	}
	signals(55, true, now)
	change(54, "read", now, 1)
	change(54, "read", now.Add(time.Minute), 0)
	change(0, "read-all", now, 54)
	change(0, "read-all", now, 0)
	signals(0, true, now)
	change(55, "unarchive", now, 1)
	change(55, "unarchive", now, 0)
	signals(1, true, now)
	if len(list("claimable", 0, 10, expiry).Items) != 0 || list("all", 0, 10, expiry).Items[0].ClaimState != "expired" {
		t.Fatal("expired attachment offered")
	}
	signals(1, false, expiry)
	for _, id := range []uint64{54, 55, 56, 57, 58, 59} {
		var row inboxmail.DeliveryEntity
		if err := db.First(&row, id).Error; err != nil || row.IsArchived || row.ClaimState != "unclaimed" || row.IsRead != (id == 54) || (id == 54 && (row.ReadAt == nil || !row.ReadAt.Equal(now))) {
			t.Fatalf("row %+v: %v", row, err)
		}
	}
	if err := db.Model(&inboxmail.CampaignEntity{}).Where("id=?", c.ID).Update("expires_at", now).Error; err != nil {
		t.Fatal(err)
	}
	signals(0, false, now)
	if len(list("all", 0, 10, now).Items) != 0 {
		t.Fatal("expired campaign visible")
	}
	if _, err := ChangeMail(db, 1, 55, "read", now); !errors.Is(err, ErrMailNotFound) {
		t.Fatalf("expired mutation: %v", err)
	}
}
