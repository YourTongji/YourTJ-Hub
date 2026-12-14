package inboxmailservice

import (
	"encoding/json"
	"errors"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
)

func badgeInput(t testing.TB, key, code string) AttachmentInput {
	t.Helper()
	payload, err := json.Marshal(map[string]string{"badgeCode": code})
	if err != nil {
		t.Fatal(err)
	}
	return AttachmentInput{Key: key, Name: "draft", Handler: "badge", Payload: payload}
}

func seedBadge(t testing.TB, db *gorm.DB, code string) badges.Entity {
	t.Helper()
	row := badges.Entity{Code: code, Type: badges.TypeCustom, GrantMode: badges.GrantModeManual, Name: "Welcome", Description: "Original", IconURL: "/file/badge.png", IconType: badges.IconTypeAsset, IsEnabled: true}
	if err := db.Create(&row).Error; err != nil {
		t.Fatal(err)
	}
	return row
}

func TestInboxRewards(t *testing.T)           { testRewards(t, openDB(t)) }
func TestPostgreSQLInboxRewards(t *testing.T) { testRewards(t, openInboxPostgres(t)) }

func testRewards(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	now := time.Now().UTC()
	s := basicCampaign()
	s.Attachments = []AttachmentInput{badgeInput(t, "gift", "welcome")}
	draft := createCampaign(t, db, "gift", s, now)
	reject := func() {
		t.Helper()
		if _, err := applyCampaignTransition(db, 7, ActionPublish, campaignCommand(draft), now); !errors.Is(err, ErrInvalidReward) {
			t.Fatalf("published invalid badge: %v", err)
		}
		var c inboxmail.CampaignEntity
		if err := db.First(&c, draft.ID).Error; err != nil || c.Status != "draft" || c.PublishedAt != nil {
			t.Fatalf("partial publication: %v %v", c, err)
		}
	}
	reject()
	badge := seedBadge(t, db, "welcome")
	if err := db.Model(&badge).Update("is_enabled", false).Error; err != nil {
		t.Fatal(err)
	}
	reject()
	if err := db.Model(&badge).Updates(map[string]any{"is_enabled": true, "grant_mode": "auto"}).Error; err != nil {
		t.Fatal(err)
	}
	reject()
	if err := db.Model(&badge).Update("grant_mode", "manual").Error; err != nil {
		t.Fatal(err)
	}
	for _, kind := range []string{"points", "inventory", "future"} {
		other := basicCampaign()
		other.Attachments = []AttachmentInput{{Key: "unsupported", Name: "No", Handler: kind, Payload: json.RawMessage(`{}`)}}
		if _, err := createDraftCampaign(db, 7, "reserved", other, now); !errors.Is(err, ErrUnsupportedReward) {
			t.Fatalf("kind %s: %v", kind, err)
		}
	}
	c := act(t, db, ActionPublish, draft, now)
	if err := db.Model(&badge).Updates(map[string]any{"name": "Changed", "icon_url": "/file/new.png"}).Error; err != nil {
		t.Fatal(err)
	}
	d := inboxmail.DeliveryEntity{CampaignId: c.ID, MessageVersionId: c.MessageVersionID, UserId: 101, DedupeKey: "test-reward", ClaimState: "unclaimed"}
	if err := db.Create(&d).Error; err != nil {
		t.Fatal(err)
	}
	detail, err := MailDetail(db, d.UserId, d.Id, now)
	if err != nil || len(detail.Attachments) != 1 {
		t.Fatalf("details %v %v", detail, err)
	}
	a := detail.Attachments[0]
	if a.Name != "Welcome" || a.Description != "Original" || a.Quantity != 1 || a.IconURL != "/file/badge.png" || a.Status != "unclaimed" || a.Key != "gift" || a.Kind != "badge" {
		t.Fatalf("not frozen %+v", a)
	}
	var row inboxmail.CampaignAttachmentEntity
	if err := db.Where("campaign_id=?", c.ID).First(&row).Error; err != nil {
		t.Fatal(err)
	}
	handler, err := rewardHandler(row.Handler)
	if err != nil {
		t.Fatal(err)
	}
	if n, err := handler.Estimate(row.Payload, 123); err != nil || n != 123 {
		t.Fatalf("estimate %d: %v", n, err)
	}
	grant := RewardGrant{UserID: d.UserId, DeliveryID: d.Id, AttachmentID: row.Id, Payload: row.Payload, Name: row.Name, ActorID: 7}
	for _, want := range []string{"granted", "granted", "already_owned"} {
		if want == "already_owned" {
			grant.DeliveryID++
		}
		if err := db.Transaction(func(tx *gorm.DB) error {
			got, err := handler.Grant(tx, grant)
			if err != nil || got != want {
				t.Fatalf("grant %s want %s: %v", got, want, err)
			}
			inspected, err := handler.Inspect(tx, grant)
			if err != nil || inspected != want {
				t.Fatalf("inspect %s want %s: %v", inspected, want, err)
			}
			return nil
		}); err != nil {
			t.Fatal(err)
		}
	}
	var records []userBadges.Entity
	if err := db.Where("user_id=?", d.UserId).Find(&records).Error; err != nil || len(records) != 1 || records[0].Metadata["sourceKey"] != inboxmail.ClaimSourceKey(d.Id, row.Id) {
		t.Fatalf("grant rows %+v: %v", records, err)
	}
	if err := db.Model(&records[0]).Update("revoked_at", now).Error; err != nil {
		t.Fatal(err)
	}
	grant.DeliveryID = d.Id
	if _, err := handler.Grant(db, grant); err != nil {
		t.Fatal(err)
	}
	var active int64
	if err := db.Model(&userBadges.Entity{}).Where("revoked_at IS NULL").Count(&active).Error; err != nil || active != 0 {
		t.Fatal("retry silently undid an admin revocation", err)
	}
	grant.DeliveryID += 10
	if err := db.Transaction(func(tx *gorm.DB) error {
		got, err := handler.Grant(tx, grant)
		if err != nil || got != "granted" {
			t.Fatalf("fresh manual re-grant %s: %v", got, err)
		}
		return nil
	}); err != nil {
		t.Fatal(err)
	}
	if got, err := handler.Inspect(db, grant); err != nil || got != "granted" {
		t.Fatalf("fresh source not persisted %s: %v", got, err)
	}
}

func TestInboxBadgeDefinitionAndRollback(t *testing.T) {
	db := openDB(t)
	migrateCampaigns(t, db)
	handler, err := rewardHandler("badge")
	if err != nil {
		t.Fatal(err)
	}
	input := badgeInput(t, "system", "contributor")
	view, err := handler.Snapshot(db, input.Payload)
	if err != nil || view.Name == "" || view.IconURL == "" {
		t.Fatal(view, err)
	}
	g := RewardGrant{UserID: 7, DeliveryID: 2, AttachmentID: 3, ActorID: 1, Name: view.Name, Payload: input.Payload}
	rollback := errors.New("abort outer transaction")
	if err := db.Transaction(func(tx *gorm.DB) error {
		if _, err := handler.Grant(tx, g); err != nil {
			return err
		}
		return rollback
	}); !errors.Is(err, rollback) {
		t.Fatal(err)
	}
	if s, err := handler.Inspect(db, g); err != nil || s != "" {
		t.Fatal("grant escaped rolled back transaction", s, err)
	}
	override := badges.Entity{Code: "contributor", Type: badges.TypeSystem, Name: "Override", IsEnabled: true}
	if err := db.Create(&override).Error; err != nil {
		t.Fatal(err)
	}
	if v, err := handler.Snapshot(db, input.Payload); err != nil || v.Name != "Override" {
		t.Fatal(v, err)
	}
	if err := db.Model(&override).Update("is_enabled", false).Error; err != nil {
		t.Fatal(err)
	}
	if _, err := handler.Snapshot(db, input.Payload); !errors.Is(err, ErrInvalidReward) {
		t.Fatalf("ignored disabled override %v", err)
	}
}
