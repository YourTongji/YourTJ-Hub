package inboxmailservice

import (
	"context"
	"errors"
	"fmt"
	"sync"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

func dispatchCampaign(t testing.TB, db *gorm.DB, n int, s CampaignSpec) CampaignReceipt {
	t.Helper()
	migrateCampaigns(t, db)
	now := time.Now().UTC().Add(-time.Second)
	people := make([]users.EntityComplete, n)
	for i := range people {
		people[i] = users.EntityComplete{Id: uint64(i + 1), Username: fmt.Sprintf("reader%d", i+1), CreatedAt: now.Add(-time.Hour)}
	}
	if n != 0 {
		if err := db.CreateInBatches(&people, 50).Error; err != nil {
			t.Fatal(err)
		}
	}
	return act(t, db, ActionPublish, createCampaign(t, db, "dispatch", s, now), now)
}

func claimTask(t testing.TB, db *gorm.DB, id uint64) taskQueue.Entity {
	t.Helper()
	row, ok, err := taskQueue.ClaimTaskWithDB(db, id)
	if err != nil || !ok {
		t.Fatalf("task %d: claim %v %v", id, ok, err)
	}
	return row
}

func dispatchClaim(t testing.TB, db *gorm.DB, id uint64, size int) {
	t.Helper()
	owned := claimTask(t, db, id)
	if err := Dispatch(context.Background(), db, &owned, size); err != nil {
		t.Fatal(err)
	}
}

func TestDispatchRecovery(t *testing.T)           { testDispatchRecovery(t, openDB(t)) }
func TestPostgreSQLDispatchRecovery(t *testing.T) { testDispatchRecovery(t, openInboxPostgres(t)) }

func testDispatchRecovery(t *testing.T, db *gorm.DB) {
	s := basicCampaign()
	s.Presentation.PopupEnabled = true
	c := dispatchCampaign(t, db, 13, s)
	run, task := readRunTask(t, db, c.ID)
	// A previous attempt of this exact logical delivery must not get a new ID
	// or lose its read flag, even if the cursor is replayed.
	duplicate := inboxmail.DeliveryEntity{UserId: 2, MessageVersionId: c.MessageVersionID, CampaignId: c.ID, CampaignRunId: run.Id, IsRead: true, DedupeKey: inboxmail.CampaignDedupeKey(c.ID, 1, 2)}
	if err := db.Create(&duplicate).Error; err != nil {
		t.Fatal(err)
	}
	dispatchClaim(t, db, task.Id, 2)
	run, task = readRunTask(t, db, c.ID)
	if task.Status != taskQueue.StatusPending || run.Cursor != "8" || run.EvaluationAt == nil || run.ProcessedCount != 8 || run.DeliveredCount != 7 || run.SkippedCount != 1 || run.EstimatedCount != 13 {
		t.Fatal(run, task.Status)
	}
	pinned := *run.EvaluationAt
	old := claimTask(t, db, task.Id)
	ctx, cancel := context.WithCancel(context.Background())
	cancel()
	if err := Dispatch(ctx, db, &old, 2); !errors.Is(err, context.Canceled) {
		t.Fatal("cancelled dispatch", err)
	}
	// A crash leaves a running task; model recovery puts the same task back in
	// pending. The replacement receives a different token, never a new cursor.
	if err := db.Model(&old).Update("status", taskQueue.StatusPending).Error; err != nil {
		t.Fatal(err)
	}
	replacement := claimTask(t, db, old.Id)
	if err := Dispatch(context.Background(), db, &old, 2); err != nil {
		t.Fatal(err)
	}
	run, task = readRunTask(t, db, c.ID)
	if run.Cursor != "8" || task.LeaseToken != replacement.LeaseToken || task.Status != taskQueue.StatusRunning {
		t.Fatal("lost lease was able to write")
	}
	// Registered after the first batch, therefore excluded from the same run.
	if err := db.Create(&users.EntityComplete{Id: 14, Username: "late", CreatedAt: pinned.Add(time.Minute)}).Error; err != nil {
		t.Fatal(err)
	}
	if err := Dispatch(context.Background(), db, &replacement, 2); err != nil {
		t.Fatal(err)
	}
	run, task = readRunTask(t, db, c.ID)
	if run.Status != "completed" || task.Status != taskQueue.StatusSuccess || run.ProcessedCount != 13 || run.DeliveredCount != 12 || run.SkippedCount != 1 || run.Cursor != "13" || !run.EvaluationAt.Equal(pinned) || run.FinishedAt == nil {
		t.Fatal(run, task.Status)
	}
	var rows []inboxmail.DeliveryEntity
	if err := db.Order("user_id").Find(&rows).Error; err != nil || len(rows) != 13 || rows[1].Id != duplicate.Id || !rows[1].IsRead {
		t.Fatal("deduplication lost receipt", err)
	}
	for i, row := range rows {
		if row.UserId != uint64(i+1) || row.MessageVersionId != c.MessageVersionID || row.PopupState != "pending" || row.ClaimState != "none" {
			t.Fatal(row)
		}
	}
	var stored inboxmail.CampaignEntity
	if err := db.First(&stored, c.ID).Error; err != nil || stored.Status != "completed" {
		t.Fatal(stored, err)
	}
}

func TestDispatchControlBoundaries(t *testing.T) {
	for _, action := range []string{ActionPause, ActionCancel, ActionRetract} {
		t.Run(action, func(t *testing.T) {
			db := openDB(t)
			c := dispatchCampaign(t, db, 10, basicCampaign())
			_, task := readRunTask(t, db, c.ID)
			dispatchClaim(t, db, task.Id, 1)
			old := claimTask(t, db, task.Id)
			control := act(t, db, action, c, time.Now())
			if err := Dispatch(t.Context(), db, &old, 1); err != nil {
				t.Fatal(err)
			}
			run, task := readRunTask(t, db, c.ID)
			if run.DeliveredCount != 4 || task.Status != taskQueue.StatusSuccess {
				t.Fatal(run, task.Status)
			}
			if action == ActionPause {
				act(t, db, ActionResume, control, time.Now())
				dispatchClaim(t, db, task.Id, 5)
				run, _ = readRunTask(t, db, c.ID)
				if run.DeliveredCount != 10 || run.Status != "completed" {
					t.Fatal(run)
				}
			}
		})
	}
}

func TestDispatchCapAndExpiry(t *testing.T) {
	for _, expired := range []bool{false, true} {
		db := openDB(t)
		s := basicCampaign()
		s.MaxRecipients = 3
		end := time.Now().UTC().Add(-time.Millisecond)
		if expired {
			s.EndsAt = &end
		}
		c := dispatchCampaign(t, db, 10, s)
		_, task := readRunTask(t, db, c.ID)
		dispatchClaim(t, db, task.Id, 10)
		run, task := readRunTask(t, db, c.ID)
		want := int64(3)
		if expired {
			want = 0
		}
		if run.Status != "completed" || run.DeliveredCount != want || task.Status != taskQueue.StatusSuccess {
			t.Fatal(run)
		}
	}
}

func TestDispatchRetryRollsBackWholeBatch(t *testing.T) {
	db := openDB(t)
	c := dispatchCampaign(t, db, 130, basicCampaign())
	_, task := readRunTask(t, db, c.ID)
	// Fail the second SQL insert of a single logical batch.
	if err := db.Exec(`CREATE OR REPLACE FUNCTION reject_delivery_fn() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'internal value'; END $$; CREATE TRIGGER reject_delivery BEFORE INSERT ON inbox_delivery FOR EACH ROW WHEN (NEW.user_id=120) EXECUTE FUNCTION reject_delivery_fn();`).Error; err != nil {
		t.Fatal(err)
	}
	dispatchClaim(t, db, task.Id, 130)
	run, task := readRunTask(t, db, c.ID)
	if run.Cursor != "" || run.DeliveredCount != 0 || task.RetryCount != 1 || task.Status != taskQueue.StatusRetrying || task.NextRunAt == nil || task.LastError != "inbox: batch transaction failed" {
		t.Fatal(run, task.Status)
	}
	var n int64
	if err := db.Model(&inboxmail.DeliveryEntity{}).Count(&n).Error; err != nil || n != 0 {
		t.Fatalf("partial write: %d %v", n, err)
	}
	if err := db.Exec("DROP TRIGGER reject_delivery ON inbox_delivery").Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Model(&task).Update("next_run_at", nil).Error; err != nil {
		t.Fatal(err)
	}
	dispatchClaim(t, db, task.Id, 130)
	run, task = readRunTask(t, db, c.ID)
	if run.Status != "completed" || task.Status != taskQueue.StatusSuccess || run.DeliveredCount != 130 || run.LastError != "" {
		t.Fatal(run)
	}
}

func TestDispatchCorruptPayloadIsTerminal(t *testing.T) {
	db := openDB(t)
	c := dispatchCampaign(t, db, 1, basicCampaign())
	_, task := readRunTask(t, db, c.ID)
	if err := db.Model(&task).Update("task_json", `{"runId":1234}`).Error; err != nil {
		t.Fatal(err)
	}
	dispatchClaim(t, db, task.Id, 10)
	run, task := readRunTask(t, db, c.ID)
	var campaign inboxmail.CampaignEntity
	if err := db.First(&campaign, c.ID).Error; err != nil {
		t.Fatal(err)
	}
	if task.Status != taskQueue.StatusFailed || run.Status != "failed" || campaign.Status != "failed" || run.LastError == "" || run.LastError != task.LastError || run.FinishedAt == nil || run.DeliveredCount != 0 {
		t.Fatal(run, task.Status)
	}
}

func TestPostgreSQLDispatchSingleOwner(t *testing.T) {
	db := openInboxPostgres(t)
	c := dispatchCampaign(t, db, 64, basicCampaign())
	_, task := readRunTask(t, db, c.ID)
	var wg sync.WaitGroup
	owned := make(chan taskQueue.Entity, 2)
	for range 2 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			claimed, ok, err := taskQueue.ClaimTaskWithDB(db, task.Id)
			if err != nil {
				t.Error(err)
			} else if ok {
				owned <- claimed
			}
		}()
	}
	wg.Wait()
	if len(owned) != 1 {
		t.Fatalf("%d owners", len(owned))
	}
	live := <-owned
	if err := Dispatch(t.Context(), db, &live, 32); err != nil {
		t.Fatal(err)
	}
	run, _ := readRunTask(t, db, c.ID)
	if run.DeliveredCount != 64 || run.Status != "completed" {
		t.Fatal(run)
	}
}
