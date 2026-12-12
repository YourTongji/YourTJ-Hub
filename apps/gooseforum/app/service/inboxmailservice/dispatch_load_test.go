package inboxmailservice

import (
	"context"
	"os"
	"slices"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
)

// Run explicitly against an isolated PostgreSQL test DSN. A two-connection
// pool leaves room for a foreground read only if the worker stays bounded.
func TestPostgreSQLDispatchPoolHeadroom(t *testing.T) {
	if os.Getenv("YOURTJ_INBOX_STRESS") != "1" {
		t.Skip("set YOURTJ_INBOX_STRESS=1 for 100k fan-out")
	}
	db := openInboxPostgres(t)
	migrateCampaigns(t, db)
	pool, err := db.DB()
	if err != nil {
		t.Fatal(err)
	}
	pool.SetMaxOpenConns(2)
	pool.SetMaxIdleConns(2)
	if err := db.Exec(`INSERT INTO users(id,username,created_at)
 SELECT n,'recipient'||n,CURRENT_TIMESTAMP - interval '1 hour' FROM generate_series(1,100000) AS n`).Error; err != nil {
		t.Fatal(err)
	}
	now := time.Now().UTC().Add(-time.Second)
	c := act(t, db, ActionPublish, createCampaign(t, db, "load", basicCampaign(), now), now)
	run, task := readRunTask(t, db, c.ID)
	if c.EstimatedRecipients != 100000 {
		t.Fatal(c)
	}
	var samples []time.Duration
	start := time.Now()
	stopped := make(chan struct{})
	done := make(chan struct{})
	go func() {
		defer close(done)
		ticker := time.NewTicker(5 * time.Millisecond)
		defer ticker.Stop()
		for {
			select {
			case <-stopped:
				return
			case <-ticker.C:
				before := time.Now()
				ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
				var id uint64
				err := db.WithContext(ctx).Raw("SELECT id FROM users WHERE id=?", 42).Scan(&id).Error
				cancel()
				if err != nil || id != 42 {
					t.Errorf("foreground lookup returned %d, %v", id, err)
					return
				}
				samples = append(samples, time.Since(before))
			}
		}
	}()
	func() {
		defer func() { close(stopped); <-done }()
		for i := 0; i < 60 && task.Status != taskQueue.StatusSuccess; i++ {
			dispatchClaim(t, db, task.Id, DefaultDispatchBatch)
			run, task = readRunTask(t, db, c.ID)
		}
	}()
	elapsed := time.Since(start)
	if task.Status != taskQueue.StatusSuccess || run.DeliveredCount != 100000 || run.ProcessedCount != 100000 || run.SkippedCount != 0 || len(samples) == 0 {
		t.Fatalf("run=%+v status=%d samples=%d", run, task.Status, len(samples))
	}
	var unique int64
	if err := db.Model(&inboxmail.DeliveryEntity{}).Where("campaign_id=?", c.ID).Distinct("user_id").Count(&unique).Error; err != nil || unique != 100000 {
		t.Fatalf("recipients %d: %v", unique, err)
	}
	slices.Sort(samples)
	t.Logf("100k, batch %d, pool 2, elapsed %v, foreground samples %d p95 %v max %v, pool waits %d", DefaultDispatchBatch, elapsed, len(samples), samples[len(samples)*95/100], samples[len(samples)-1], pool.Stats().WaitCount)
}
