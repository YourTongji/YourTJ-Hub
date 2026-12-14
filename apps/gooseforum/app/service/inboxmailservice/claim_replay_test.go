package inboxmailservice

import (
	"errors"
	"reflect"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
)

func TestInboxClaimReplay(t *testing.T) { testInboxClaimReplay(t, openDB) }
func TestPostgreSQLInboxClaimReplay(t *testing.T) {
	testInboxClaimReplay(t, func(tt *testing.T) *gorm.DB { return openInboxPostgres(tt) })
}

func testInboxClaimReplay(t *testing.T, open func(*testing.T) *gorm.DB) {
	t.Run("deadline between commits", func(t *testing.T) {
		db := open(t)
		now := time.Now().UTC().Truncate(time.Microsecond)
		d, _ := rewardDelivery(t, db, now, "one", "two")
		cutoff := now.Add(time.Minute)
		if err := db.Model(&d).Update("expires_at", cutoff).Error; err != nil {
			t.Fatal(err)
		}
		reads := 0
		got, err := claimAll(db, d.UserId, d.Id, func() time.Time {
			reads++
			// Preflight, first lock and grant finish before the deadline.
			if reads > 3 {
				return cutoff
			}
			return now
		})
		if err != nil || got.ClaimState != "partial" || got.Claimable || len(got.Attachments) != 2 || got.Attachments[0].Status != "granted" || got.Attachments[1].Status != "expired" {
			t.Fatalf("committed grant lost: %+v %v", got, err)
		}
		retry, err := claimAll(db, d.UserId, d.Id, func() time.Time { return cutoff })
		if err != nil || !reflect.DeepEqual(got, retry) {
			t.Fatal("inconsistent receipt", err, retry)
		}
		assertGrantCount(t, db, d, 1)
		if err := db.Model(&inboxmail.CampaignEntity{}).Where("id=?", d.CampaignId).Update("retracted_at", cutoff).Error; err != nil {
			t.Fatal(err)
		}
		hidden, err := claimAll(db, d.UserId, d.Id, func() time.Time { return cutoff })
		if !errors.Is(err, ErrMailForbidden) || len(hidden.Attachments) != 0 {
			t.Fatal("retracted receipt disclosed", err)
		}
	})
	t.Run("lost response after settlement", func(t *testing.T) {
		db := open(t)
		now := time.Now().UTC().Truncate(time.Microsecond)
		d, _ := rewardDelivery(t, db, now, "one")
		cutoff := now.Add(time.Minute)
		if err := db.Model(&inboxmail.CampaignEntity{}).Where("id=?", d.CampaignId).Update("expires_at", cutoff).Error; err != nil {
			t.Fatal(err)
		}
		first, err := claimAll(db, d.UserId, d.Id, func() time.Time { return now })
		if err != nil || first.ClaimState != "claimed" {
			t.Fatal(first, err)
		}
		retry, err := claimAll(db, d.UserId, d.Id, func() time.Time { return cutoff })
		if err != nil || !reflect.DeepEqual(first, retry) {
			t.Fatal("missing receipt", err)
		}
		other, err := claimAll(db, d.UserId+1, d.Id, func() time.Time { return cutoff })
		if !errors.Is(err, ErrMailForbidden) || len(other.Attachments) != 0 {
			t.Fatal("foreign receipt disclosed", err)
		}
		assertGrantCount(t, db, d, 1)
	})
	for _, failOn := range []int{1, 2} {
		t.Run([]string{"", "rollback first", "rollback second"}[failOn], func(t *testing.T) {
			db := open(t)
			now := time.Now().UTC()
			d, _ := rewardDelivery(t, db, now, "one", "two")
			updates := 0
			injected := errors.New("transaction failed after grant")
			if err := db.Callback().Update().After("gorm:update").Register("test:fail_projection", func(tx *gorm.DB) {
				if tx.Statement.Table == "inbox_delivery" {
					updates++
					if updates == failOn {
						_ = tx.AddError(injected)
					}
				}
			}); err != nil {
				t.Fatal(err)
			}
			got, err := ClaimAll(db, d.UserId, d.Id)
			if failed := db.Callback().Update().Remove("test:fail_projection"); failed != nil {
				t.Fatal(failed)
			}
			if failOn == 1 {
				if !errors.Is(err, injected) || got.DeliveryID != 0 || len(got.Attachments) != 0 {
					t.Fatal("fabricated receipt", got, err)
				}
			} else if err != nil || got.ClaimState != "partial" || !got.Claimable || len(got.Attachments) != 2 || got.Attachments[0].Status != "granted" || got.Attachments[1].Status != "unclaimed" {
				t.Fatalf("expected committed facts only: %+v %v", got, err)
			}
			assertGrantCount(t, db, d, int64(failOn-1))
			retry, err := ClaimAll(db, d.UserId, d.Id)
			if err != nil || retry.Claimable || retry.ClaimState != "claimed" {
				t.Fatal(retry, err)
			}
			assertGrantCount(t, db, d, 2)
		})
	}
}

func assertGrantCount(t *testing.T, db *gorm.DB, d inboxmail.DeliveryEntity, want int64) {
	t.Helper()
	var n int64
	if err := db.Model(&userBadges.Entity{}).Where("user_id=?", d.UserId).Count(&n).Error; err != nil || n != want {
		t.Fatalf("badges %d want %d: %v", n, want, err)
	}
	if err := db.Model(&inboxmail.ClaimEntity{}).Where("delivery_id=?", d.Id).Count(&n).Error; err != nil || n != want {
		t.Fatalf("claims %d want %d: %v", n, want, err)
	}
}
