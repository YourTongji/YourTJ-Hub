package inboxmailservice

import (
	"context"
	"reflect"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
)

// The HTTP session barrier alone cannot prove SQL lock contention. Hold the
// actual delivery row until PostgreSQL sees both clients waiting on it.
func TestPostgreSQLInboxCrossSession(t *testing.T) {
	db := openInboxPostgres(t)
	now := time.Now().UTC()
	d, items := rewardDelivery(t, db, now, "current", "old")
	if err := db.Model(&items[1]).Update("expires_at", now.Add(-time.Minute)).Error; err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithTimeout(t.Context(), 15*time.Second)
	defer cancel()
	lock := db.WithContext(ctx).Begin()
	if lock.Error != nil {
		t.Fatal(lock.Error)
	}
	defer func() { _ = lock.Rollback().Error }()
	if err := lock.Exec("SELECT id FROM inbox_delivery WHERE id=? FOR UPDATE", d.Id).Error; err != nil {
		t.Fatal(err)
	}

	type result struct {
		claim ClaimResult
		err   error
	}
	clients := make(chan int, 2)
	results := make(chan result, 2)
	for range 2 {
		go func() {
			var r result
			r.err = db.WithContext(ctx).Connection(func(conn *gorm.DB) error {
				conn = conn.Session(&gorm.Session{NewDB: true}) // Reuse the pinned connection, not a GORM statement.
				var pid int
				if err := conn.Raw("SELECT pg_backend_pid()").Scan(&pid).Error; err != nil {
					return err
				}
				clients <- pid
				var err error
				r.claim, err = ClaimAll(conn, d.UserId, d.Id)
				return err
			})
			results <- r
		}()
	}
	var pids []int
	for len(pids) < 2 {
		select {
		case pid := <-clients:
			pids = append(pids, pid)
		case r := <-results:
			t.Fatalf("session returned without waiting for the delivery: %v", r.err)
		case <-ctx.Done():
			t.Fatal(ctx.Err())
		}
	}
	if pids[0] == pids[1] {
		t.Fatal("one connection cannot prove concurrent claims")
	}
	for {
		var waiting int
		// Query from an independent connection to avoid a cached stats
		// snapshot. Neither the shared campaign lock nor a grant should block.
		if err := db.WithContext(ctx).Raw(`SELECT count(*) FROM pg_stat_activity
            WHERE pid IN ? AND wait_event_type='Lock' AND query ILIKE '%inbox_delivery%FOR UPDATE%'`, pids).Scan(&waiting).Error; err != nil {
			t.Fatal(err)
		}
		if waiting == 2 {
			break
		}
		select {
		case <-ctx.Done():
			t.Fatal("two delivery lock waiters were not observed")
		case r := <-results:
			t.Fatalf("claim bypassed the delivery lock: %v", r.err)
		case <-time.After(10 * time.Millisecond):
		}
	}
	if err := lock.Commit().Error; err != nil {
		t.Fatal(err)
	}
	a, b := <-results, <-results
	r := a.claim
	if a.err != nil || b.err != nil || !reflect.DeepEqual(r, b.claim) || r.ClaimState != "partial" || r.Claimable || len(r.Attachments) != 2 || r.Attachments[0].Status != "granted" || r.Attachments[1].Status != "expired" {
		t.Fatal("mixed receipt mismatch", a.err, b.err, r, b.claim)
	}
	var claims []inboxmail.ClaimEntity
	if err := db.Where("delivery_id=?", d.Id).Order("attachment_id").Find(&claims).Error; err != nil || len(claims) != 2 || claims[0].Status != "granted" || claims[1].Status != "expired" {
		t.Fatal("claim cardinality", err)
	}
	var grants int64
	if err := db.Model(&userBadges.Entity{}).Where("user_id=?", d.UserId).Count(&grants).Error; err != nil || grants != 1 {
		t.Fatal("badge cardinality", grants, err)
	}
}
