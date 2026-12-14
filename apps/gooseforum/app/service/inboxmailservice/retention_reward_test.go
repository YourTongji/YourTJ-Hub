package inboxmailservice

import (
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
)

func TestInboxRewardUnlink(t *testing.T) { testRewardUnlink(t, openDB) }
func TestPostgreSQLInboxRewardUnlink(t *testing.T) {
	testRewardUnlink(t, func(t *testing.T) *gorm.DB { return openInboxPostgres(t) })
}
func testRewardUnlink(t *testing.T, open func(*testing.T) *gorm.DB) {
	for _, mode := range []string{"expiry", "anonymize", "delete"} {
		t.Run(mode, func(t *testing.T) {
			db := open(t)
			now := time.Now().UTC().Truncate(time.Microsecond)
			d, a := rewardDelivery(t, db, now, "first", "revoked")
			if res, err := ClaimAll(db, d.UserId, d.Id); err != nil || res.ClaimState != inboxmail.ClaimStateClaimed {
				t.Fatal(res, err)
			}
			key := inboxmail.ClaimSourceKey(d.Id, a[0].Id)
			if err := db.Model(&userBadges.Entity{}).Where("user_id=? AND badge_code=?", d.UserId, "first").
				Update("metadata", gorm.Expr("?", `{"sourceKey":"`+key+`","note":"keep"}`)).Error; err != nil {
				t.Fatal(err)
			}
			if err := db.Model(&userBadges.Entity{}).Where("user_id=? AND badge_code=?", d.UserId, "revoked").Update("revoked_at", now).Error; err != nil {
				t.Fatal(err)
			}
			for _, b := range []userBadges.Entity{
				{UserId: d.UserId, BadgeCode: "other", Metadata: userBadges.Metadata{"sourceKey": "other-source"}},
				{UserId: d.UserId + 1, BadgeCode: "first", Metadata: userBadges.Metadata{"sourceKey": key}},
			} {
				if err := db.Create(&b).Error; err != nil {
					t.Fatal(err)
				}
			}
			if mode == "expiry" {
				if err := db.Model(&inboxmail.CampaignEntity{}).Where("id=?", d.CampaignId).Update("status", inboxmail.CampaignStatusCompleted).Error; err != nil {
					t.Fatal(err)
				}
				if err := db.Model(&d).Update("expires_at", now.Add(-181*day)).Error; err != nil {
					t.Fatal(err)
				}
				if res, err := sweepInbox(t.Context(), db, now, 500); err != nil || res.Deliveries != 1 {
					t.Fatal(res, err)
				}
			} else {
				scrub := inboxmail.AnonymizeUserDataTx
				if mode == "delete" {
					scrub = inboxmail.DeleteUserDataTx
				}
				if err := db.Transaction(func(tx *gorm.DB) error { return scrub(tx, d.UserId) }); err != nil {
					t.Fatal(err)
				}
			}
			var rows []userBadges.Entity
			if err := db.Order("user_id,badge_code").Find(&rows).Error; err != nil || len(rows) != 4 {
				t.Fatal(rows, err)
			}
			for _, idx := range []int{0, 2} {
				if _, ok := rows[idx].Metadata["sourceKey"]; ok {
					t.Errorf("badge %s still links to anonymized mail", rows[idx].BadgeCode)
				}
			}
			if rows[0].RevokedAt != nil || rows[0].Metadata["note"] != "keep" || rows[1].Metadata["sourceKey"] != "other-source" || rows[2].RevokedAt == nil || rows[3].Metadata["sourceKey"] != key {
				t.Fatal("unrelated grant, badge state or metadata changed")
			}
		})
	}
}
