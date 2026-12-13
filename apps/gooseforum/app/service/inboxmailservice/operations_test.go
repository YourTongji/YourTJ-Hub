package inboxmailservice

import (
	"bytes"
	"context"
	"log/slog"
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"gorm.io/gorm"
)

func TestInboxOperations(t *testing.T)           { testOperations(t, openDB(t)) }
func TestPostgreSQLInboxOperations(t *testing.T) { testOperations(t, openInboxPostgres(t)) }

func testOperations(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	now := time.Now().UTC().Truncate(time.Second)
	later := now.Add(time.Hour)
	older := now.Add(-time.Hour)
	due := now.Add(-5 * time.Minute)
	for i, status := range []uint8{taskQueue.StatusPending, taskQueue.StatusRetrying, taskQueue.StatusFailed, taskQueue.StatusRunning, taskQueue.StatusPending, taskQueue.StatusFailed} {
		typ := DispatchTaskType
		next := &due
		if i == 0 {
			next = &later
		}
		if i == 4 {
			next = nil
		}
		if i == 5 {
			typ = "another"
		}
		task := taskQueue.Entity{Id: uint64(i + 1), Status: status, Type: typ, CreatedAt: older, NextRunAt: next, ProcessedAt: due, TaskJson: "private-body", LastError: "private-error"}
		if i == 4 {
			task.ProcessedAt = older
		}
		if err := db.Create(&task).Error; err != nil {
			t.Fatal(err)
		}
		run := inboxmail.CampaignRunEntity{Id: uint64(70 + i), TaskId: task.Id, CampaignId: uint64(90 + i), Cursor: "private-viewer"}
		if err := db.Create(&run).Error; err != nil {
			t.Fatal(err)
		}
	}
	stats, err := queueSnapshot(db, now)
	if err != nil || stats.Pending != 2 || stats.Running != 1 || stats.Retrying != 1 || stats.Failed != 1 || stats.Oldest.CampaignID != 94 || stats.Oldest.RunID != 74 || stats.LagSeconds != 3600 || stats.LastFailure.RunID != 72 || stats.LastFailure.CampaignID != 92 {
		t.Fatalf("bad queue sample %+v %v", stats, err)
	}
	if err := db.Model(&taskQueue.Entity{}).Where("id=5").Update("processed_at", now.Add(-time.Minute)).Error; err != nil {
		t.Fatal(err)
	}
	yielded, err := queueSnapshot(db, now)
	if err != nil || yielded.Oldest.TaskID != 2 || yielded.LagSeconds != 300 {
		t.Fatalf("previous batch inflated wait %+v %v", yielded, err)
	}
	if err := db.Model(&taskQueue.Entity{}).Where("id=5").Update("processed_at", older).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Model(&taskQueue.Entity{}).Where("id IN ?", []uint64{2, 5}).Update("next_run_at", later).Error; err != nil {
		t.Fatal(err)
	}
	waiting, err := queueSnapshot(db, now)
	if err != nil || waiting.Oldest.RunID != 0 || waiting.LagSeconds != 0 {
		t.Fatalf("future due times counted %+v %v", waiting, err)
	}
	if err := db.Model(&taskQueue.Entity{}).Where("id=5").Update("next_run_at", nil).Error; err != nil {
		t.Fatal(err)
	}
	var buf bytes.Buffer
	logger := slog.New(slog.NewJSONHandler(&buf, nil))
	takeWindow()
	ObserveMailbox("popup-candidate", 503, 2*time.Millisecond)
	ObserveMailbox("read", 200, 3*time.Millisecond)
	ObserveMailbox("secret-user-value", 503, time.Second)
	monitorInbox(context.Background(), db, now, logger)
	logBatch(logger, 94, 74, 8, 1, 0, time.Millisecond, "committed")
	s := buf.String()
	for _, key := range []string{`"worker_lag_seconds":3600`, `"oldest_run":74`, `"failed_campaign":92`, `"popup_errors":1`, `"read_us":3000`, `"deduped":1`, `"batch_us":1000`} {
		if !strings.Contains(s, key) {
			t.Fatalf("missing %s in %s", key, s)
		}
	}
	for _, hidden := range []string{"private", "secret-user-value", "user_id", "audience", "lease_token", "task_json", "cursor"} {
		if strings.Contains(s, hidden) {
			t.Fatalf("log exposed %s", hidden)
		}
	}
	buf.Reset()
	ctx, cancel := context.WithCancel(context.Background())
	cancel()
	monitorInbox(ctx, db, now, logger)
	cleanupInbox(ctx, db, now, logger)
	if s := buf.String(); !strings.Contains(s, "inbox.cleanup.failed") || !strings.Contains(s, "inbox.queue.unavailable") || strings.Contains(s, "private") {
		t.Fatal(s)
	}
	if _, err := queueSnapshot(db, now); err != nil {
		t.Fatalf("maintenance failure poisoned connection: %v", err)
	}
}

func TestInboxOperationsCountCommittedClaimsOnce(t *testing.T) {
	db := openDB(t)
	now := time.Now().UTC()
	d, items := rewardDelivery(t, db, now, "gift", "existing", "expired", "broken")
	if err := db.Create(&userBadges.Entity{UserId: d.UserId, BadgeCode: "existing", Source: "manual", GrantedAt: now}).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Model(&items[2]).Update("expires_at", now.Add(-time.Hour)).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Model(&badges.Entity{}).Where("code=?", "broken").Update("is_enabled", false).Error; err != nil {
		t.Fatal(err)
	}
	takeWindow()
	if _, err := ClaimAll(db, d.UserId, d.Id); err != nil {
		t.Fatal(err)
	}
	counts := takeWindow()
	if counts.Granted != 1 || counts.AlreadyOwned != 1 || counts.Expired != 1 || counts.Failed != 1 {
		t.Fatalf("first %+v", counts)
	}
	if err := db.Model(&badges.Entity{}).Where("code=?", "broken").Update("is_enabled", true).Error; err != nil {
		t.Fatal(err)
	}
	for range 2 {
		if _, err := ClaimAll(db, d.UserId, d.Id); err != nil {
			t.Fatal(err)
		}
	}
	if got := takeWindow(); got.Granted != 1 || got.AlreadyOwned != 0 || got.Expired != 0 || got.Failed != 0 {
		t.Fatalf("replay %+v", got)
	}
}
