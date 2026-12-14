package inboxmailservice

import (
	"errors"
	"fmt"
	"reflect"
	"sync"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
)

func TestInboxClaimAll(t *testing.T)           { testClaimAll(t, openDB(t)) }
func TestPostgreSQLInboxClaimAll(t *testing.T) { testClaimAll(t, openInboxPostgres(t)) }

func rewardDelivery(t testing.TB, db *gorm.DB, now time.Time, keys ...string) (inboxmail.DeliveryEntity, []inboxmail.CampaignAttachmentEntity) {
	t.Helper()
	migrateCampaigns(t, db)
	spec := basicCampaign()
	for _, code := range keys {
		seedBadge(t, db, code)
		spec.Attachments = append(spec.Attachments, badgeInput(t, code, code))
	}
	c := act(t, db, ActionPublish, createCampaign(t, db, "rewards", spec, now), now)
	var campaign inboxmail.CampaignEntity
	if err := db.First(&campaign, c.ID).Error; err != nil {
		t.Fatal(err)
	}
	d := deliveryRow(campaign, 1, 101, len(keys) != 0)
	d.DedupeKey = "claim-test"
	if err := db.Create(&d).Error; err != nil {
		t.Fatal(err)
	}
	var rows []inboxmail.CampaignAttachmentEntity
	if err := db.Where("campaign_id=?", c.ID).Order("id").Find(&rows).Error; err != nil {
		t.Fatal(err)
	}
	return d, rows
}

func testClaimAll(t *testing.T, db *gorm.DB) {
	now := time.Now().UTC().Truncate(time.Microsecond)
	d, a := rewardDelivery(t, db, now, "first", "second", "third")
	for _, id := range []uint64{d.Id, d.Id + 1} {
		result, err := ClaimAll(db, 102, id)
		if !errors.Is(err, ErrMailForbidden) || len(result.Attachments) != 0 {
			t.Fatalf("foreign ownership leak %+v %v", result, err)
		}
	}
	if err := db.Create(&userBadges.Entity{UserId: d.UserId, BadgeCode: "third", Source: "manual", GrantedAt: now}).Error; err != nil {
		t.Fatal(err)
	}
	enabled := func(v bool) {
		if err := db.Model(&badges.Entity{}).Where("code=?", "second").Update("is_enabled", v).Error; err != nil {
			t.Fatal(err)
		}
	}
	enabled(false)
	first, err := ClaimAll(db, d.UserId, d.Id)
	if err != nil || first.ClaimState != "partial" || !first.Claimable || len(first.Attachments) != 3 || first.Attachments[0].Status != "granted" || first.Attachments[1].Status != "failed" || first.Attachments[2].Status != "already_owned" {
		t.Fatalf("partial %+v: %v", first, err)
	}
	enabled(true)
	const requests = 8
	var wg sync.WaitGroup
	start := make(chan struct{})
	results := make([]ClaimResult, requests)
	errs := make([]error, requests)
	for i := range requests {
		wg.Add(1)
		go func() {
			defer wg.Done()
			<-start
			results[i], errs[i] = ClaimAll(db, d.UserId, d.Id)
		}()
	}
	close(start)
	wg.Wait()
	for i, r := range results {
		if errs[i] != nil || r.ClaimState != "claimed" || r.Claimable || len(r.Attachments) != 3 || r.Attachments[1].Status != "granted" || !reflect.DeepEqual(r, results[0]) {
			t.Fatalf("claim %d: %+v %v", i, r, errs[i])
		}
	}
	var badgeCount int64
	if err := db.Model(&userBadges.Entity{}).Where("user_id=?", d.UserId).Count(&badgeCount).Error; err != nil || badgeCount != 3 {
		t.Fatalf("badges %d %v", badgeCount, err)
	}
	var claims []inboxmail.ClaimEntity
	if err := db.Where("delivery_id=?", d.Id).Order("attachment_id").Find(&claims).Error; err != nil || len(claims) != 3 {
		t.Fatal(claims, err)
	}
	for i, c := range claims {
		retries := 0
		if i == 1 {
			retries = 1
		}
		if c.UserId != d.UserId || c.SourceKey != fmt.Sprintf("inbox:%d:attachment:%d", d.Id, a[i].Id) || c.RetryCount != retries || c.LastError != "" || c.GrantedAt == nil || !inboxmail.IsSuccessfulClaimStatus(c.Status) {
			t.Fatalf("claim row %+v", c)
		}
	}
	var updated inboxmail.DeliveryEntity
	if err := db.First(&updated, d.Id).Error; err != nil || updated.ClaimState != "claimed" || updated.IsRead || updated.IsArchived {
		t.Fatal(updated, err)
	}
	if signals, err := inboxmail.Signals(db, d.UserId, now); err != nil || signals.Claimable || signals.UnreadCount != 1 {
		t.Fatal(signals, err)
	}
}

func TestInboxClaimDeadlines(t *testing.T) {
	for _, scope := range []string{"campaign", "delivery", "attachment", "retracted", "suppressed"} {
		t.Run(scope, func(t *testing.T) {
			db := openDB(t)
			now := time.Now().UTC().Truncate(time.Microsecond)
			d, a := rewardDelivery(t, db, now, "gift")
			var change *gorm.DB
			switch scope {
			case "campaign":
				change = db.Model(&inboxmail.CampaignEntity{}).Where("id=?", d.CampaignId).Update("expires_at", now)
			case "delivery":
				change = db.Model(&d).Update("expires_at", now)
			case "attachment":
				change = db.Model(&a[0]).Update("expires_at", now)
			case "retracted":
				change = db.Model(&inboxmail.CampaignEntity{}).Where("id=?", d.CampaignId).Update("retracted_at", now)
			case "suppressed":
				change = db.Model(&d).Update("status", "suppressed")
			}
			if change.Error != nil {
				t.Fatal(change.Error)
			}
			res, err := claimAll(db, d.UserId, d.Id, func() time.Time { return now })
			if scope == "attachment" {
				if err != nil || res.ClaimState != "expired" || res.Claimable || res.Attachments[0].Status != "expired" {
					t.Fatalf("%+v %v", res, err)
				}
			} else if err == nil || len(res.Attachments) > 0 {
				t.Fatalf("ineligible %+v %v", res, err)
			}
			signals, err := inboxmail.Signals(db, d.UserId, now)
			if err != nil || signals.Claimable || signals.InboxMail != (scope == "attachment") {
				t.Fatal(signals, err)
			}
			var n int64
			if err := db.Model(&userBadges.Entity{}).Count(&n).Error; err != nil || n != 0 {
				t.Fatal("expired grant", n, err)
			}
		})
	}
}

func TestInboxClaimMixedAndNone(t *testing.T) {
	now := time.Now().UTC().Truncate(time.Microsecond)
	db := openDB(t)
	d, a := rewardDelivery(t, db, now, "first", "second")
	if err := db.Model(&a[1]).Update("expires_at", now).Error; err != nil {
		t.Fatal(err)
	}
	res, err := ClaimAll(db, d.UserId, d.Id)
	if err != nil || res.ClaimState != "partial" || res.Claimable || res.Attachments[1].Status != "expired" {
		t.Fatalf("mixed %+v %v", res, err)
	}
	db = openDB(t)
	d, _ = rewardDelivery(t, db, now)
	res, err = ClaimAll(db, d.UserId, d.Id)
	if err != nil || res.ClaimState != "none" || res.Claimable || len(res.Attachments) != 0 {
		t.Fatalf("none %+v %v", res, err)
	}
}

func TestInboxClaimDeadlineDuringGrantRollsBack(t *testing.T) {
	db := openDB(t)
	now := time.Now().UTC().Truncate(time.Microsecond)
	d, rows := rewardDelivery(t, db, now, "gift")
	cutoff := now.Add(time.Minute)
	if err := db.Model(&rows[0]).Update("expires_at", cutoff).Error; err != nil {
		t.Fatal(err)
	}
	reads := 0
	result, err := claimAll(db, d.UserId, d.Id, func() time.Time {
		reads++
		// Preflight, locked item, then completion after the badge write.
		if reads >= 3 {
			return cutoff
		}
		return now
	})
	if err != nil || result.ClaimState != "expired" || result.Claimable {
		t.Fatal(result, err)
	}
	var n int64
	if err := db.Model(&userBadges.Entity{}).Count(&n).Error; err != nil || n != 0 {
		t.Fatalf("late grant committed: %d %v", n, err)
	}
	var claim inboxmail.ClaimEntity
	if err := db.First(&claim).Error; err != nil || claim.Status != "expired" || claim.GrantedAt != nil {
		t.Fatal(claim, err)
	}
}

func TestInboxClaimConcurrentFresh(t *testing.T) { testClaimConcurrentFresh(t, openDB(t)) }
func TestPostgreSQLInboxClaimConcurrentFresh(t *testing.T) {
	testClaimConcurrentFresh(t, openInboxPostgres(t))
}
func testClaimConcurrentFresh(t *testing.T, db *gorm.DB) {
	d, _ := rewardDelivery(t, db, time.Now().UTC(), "gift")
	const clients = 8
	start := make(chan struct{})
	var wg sync.WaitGroup
	for range clients {
		wg.Add(1)
		go func() {
			defer wg.Done()
			<-start
			res, err := ClaimAll(db, d.UserId, d.Id)
			if err != nil || res.ClaimState != "claimed" || len(res.Attachments) != 1 || res.Attachments[0].Status != "granted" {
				t.Errorf("claim %+v: %v", res, err)
			}
		}()
	}
	close(start)
	wg.Wait()
	for _, model := range []any{&inboxmail.ClaimEntity{}, &userBadges.Entity{}} {
		var n int64
		if err := db.Model(model).Count(&n).Error; err != nil || n != 1 {
			t.Fatalf("%T rows %d %v", model, n, err)
		}
	}
}

func TestInboxDeliveryDeadlineUpgrade(t *testing.T) { testDeliveryDeadlineUpgrade(t, openDB(t)) }
func TestPostgreSQLInboxDeliveryDeadlineUpgrade(t *testing.T) {
	testDeliveryDeadlineUpgrade(t, openInboxPostgres(t))
}
func testDeliveryDeadlineUpgrade(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	d := inboxmail.DeliveryEntity{UserId: 7, DedupeKey: "legacy", ClaimState: "unclaimed"}
	if err := db.Create(&d).Error; err != nil {
		t.Fatal(err)
	}
	// Reconstruct the previous table in this test's isolated schema.
	if err := db.Migrator().DropIndex(&inboxmail.DeliveryEntity{}, "idx_inbox_expired_delivery"); err != nil {
		t.Fatal(err)
	}
	if err := db.Exec("ALTER TABLE inbox_delivery DROP COLUMN expires_at").Error; err != nil {
		t.Fatal(err)
	}
	if err := db.AutoMigrate(&inboxmail.DeliveryEntity{}); err != nil {
		t.Fatal(err)
	}
	if !db.Migrator().HasIndex(&inboxmail.DeliveryEntity{}, "idx_inbox_expired_delivery") {
		t.Fatal("missing expiration index on upgrade")
	}
	var migrated inboxmail.DeliveryEntity
	if err := db.First(&migrated, d.Id).Error; err != nil || migrated.ExpiresAt != nil || migrated.ClaimState != "unclaimed" || migrated.UserId != d.UserId {
		t.Fatal(migrated, err)
	}
}
