package inboxmailservice

import (
	"errors"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
)

func TestInboxComposer(t *testing.T)           { testInboxComposer(t, openDB(t)) }
func TestPostgreSQLInboxComposer(t *testing.T) { testInboxComposer(t, openInboxPostgres(t)) }
func testInboxComposer(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	now := time.Now().UTC().Truncate(time.Microsecond)
	seedBadge(t, db, "campus")
	spec := basicCampaign()
	spec.MaxRecipients = 14
	spec.Presentation = inboxmail.PresentationSpec{PopupEnabled: true, PopupDelaySeconds: 30, DailyLimit: 1, MaxImpressions: 2, SnoozeDays: 7}
	spec.Attachments = []AttachmentInput{badgeInput(t, "gift", "campus")}
	spec.Message.Blocks = []inboxmail.Block{block("reward_bundle", `{"attachmentKeys":["gift"]}`)}
	c := createCampaign(t, db, "composer", spec, now)
	other := createCampaign(t, db, "second", basicCampaign(), now)
	page, err := (Operator{id: 7, level: InboxMailRewardPublisher}).List(db, 0, 1)
	if err != nil || page.NextCursor != other.ID || len(page.Items) != 1 || page.Items[0].ID != other.ID {
		t.Fatal(page, err)
	}
	draft, err := CampaignInfo(db, c.ID)
	if err != nil || draft.Receipt != c || draft.Spec.Presentation.SnoozeDays != 7 || draft.Spec.Attachments[0].Key != "gift" || draft.Spec.Message.Blocks[0].Type != "reward_bundle" {
		t.Fatal(draft, err)
	}
	if hash, err := draft.Spec.hash(); err != nil || hash != c.ConfigHash {
		t.Fatal("lost draft fields", hash, err)
	}
	first, err := deliverTestMail(db, 7, campaignCommand(c), now)
	if err != nil || first.DeliveryID == 0 || !first.DryRun {
		t.Fatal(first, err)
	}
	retry, err := deliverTestMail(db, 7, campaignCommand(c), now)
	if err != nil || retry.DeliveryID != first.DeliveryID {
		t.Fatal(retry, err)
	}
	detail, err := MailDetail(db, 7, first.DeliveryID, now)
	if err != nil || !detail.Item.IsTest || detail.Message.Title != "Welcome" || len(detail.Attachments) != 1 || detail.Attachments[0].Status != "dry_run" || detail.Item.Claimable {
		t.Fatalf("%+v: %v", detail, err)
	}
	if _, err := ClaimAll(db, 7, first.DeliveryID); !errors.Is(err, ErrMailForbidden) {
		t.Fatal("test mail can grant", err)
	}
	if _, err := MailDetail(db, 8, first.DeliveryID, now); !errors.Is(err, ErrMailNotFound) {
		t.Fatal("test leaked", err)
	}
	if _, err := MailDetail(db, 7, first.DeliveryID, now.Add(24*time.Hour)); !errors.Is(err, ErrMailNotFound) {
		t.Fatal("test persisted past expiry", err)
	}
	for _, v := range []any{&taskQueue.Entity{}, &inboxmail.CampaignRunEntity{}, &inboxmail.ClaimEntity{}, &userBadges.Entity{}} {
		var n int64
		if err := db.Model(v).Count(&n).Error; err != nil || n != 0 {
			t.Fatalf("test polluted %T: %d %v", v, n, err)
		}
	}
	var row inboxmail.DeliveryEntity
	if err := db.First(&row, first.DeliveryID).Error; err != nil || row.CampaignId == c.ID || row.PopupState != "muted" {
		t.Fatal(row, err)
	}
	if _, err := CampaignInfo(db, row.CampaignId); !errors.Is(err, ErrCampaignNotFound) {
		t.Fatal("test is a real campaign", err)
	}
	page, err = (Operator{id: 7, level: InboxMailRewardPublisher}).List(db, page.NextCursor, 5)
	if err != nil || len(page.Items) != 1 || page.Items[0].ID != c.ID {
		t.Fatal(page, err)
	}
	page, err = (Operator{id: 7, level: InboxMailRewardPublisher}).List(db, 0, 50)
	if err != nil || len(page.Items) != 2 {
		t.Fatal(page, err)
	}
	published := act(t, db, ActionPublish, c, now)
	if _, err := deliverTestMail(db, 7, campaignCommand(published), now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("test after freeze", err)
	}
	if _, err := updateDraftCampaign(db, 7, c.ID, published.Revision, spec, now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("updated frozen draft", err)
	}
	for _, p := range []inboxmail.PresentationSpec{
		{PopupEnabled: true, DailyLimit: 3}, {PopupEnabled: true, MaxImpressions: 4}, {PopupEnabled: true, SnoozeDays: 2}, {DailyLimit: 1},
	} {
		spec.Presentation = p
		if _, err := createDraftCampaign(db, 7, "unsafe", spec, now); !errors.Is(err, ErrInvalidCampaign) {
			t.Fatal("invalid policy", p, err)
		}
	}
}
