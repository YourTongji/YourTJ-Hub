package inboxmailservice

import (
	"context"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"regexp"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"gorm.io/gorm"
)

const crashSchema = "YOURTJ_INBOX_CHILD_SCHEMA"

// A separate process exits without defers after the first 100 inserts of
// batch two. PostgreSQL, not an injected handler error, rolls back that batch.
func TestPostgreSQLInboxCrashChild(t *testing.T) {
	schema := os.Getenv(crashSchema)
	if schema == "" {
		t.Skip("invoked by crash-recovery test only")
	}
	if !regexp.MustCompile(`^inbox_test_[0-9]+$`).MatchString(schema) {
		t.Fatal("expected isolated schema")
	}
	db := connectInboxSchema(t, os.Getenv("YOURTJ_TEST_PG_URL"), schema)
	var owned taskQueue.Entity
	if err := db.Where("type=? AND status=?", DispatchTaskType, taskQueue.StatusRunning).Take(&owned).Error; err != nil {
		t.Fatal(err)
	}
	inserted := 0
	if err := db.Callback().Create().After("gorm:create").Register("test:worker-exit", func(tx *gorm.DB) {
		if tx.Statement.Table == "inbox_delivery" && tx.Error == nil {
			inserted += int(tx.RowsAffected)
			if inserted == 300 {
				os.Exit(86)
			}
		}
	}); err != nil {
		t.Fatal(err)
	}
	if err := Dispatch(t.Context(), db, &owned, 200); err != nil {
		t.Fatal(err)
	}
	t.Fatal("worker did not stop mid-batch")
}

func TestPostgreSQLInboxCrashRecovery(t *testing.T) {
	if os.Getenv(crashSchema) != "" {
		t.Skip("parent only")
	}
	db := openInboxPostgres(t)
	const users = 451
	campaign := dispatchCampaign(t, db, users, basicCampaign())
	_, task := readRunTask(t, db, campaign.ID)
	old := claimTask(t, db, task.Id)
	var schema string
	if err := db.Raw("SELECT current_schema()").Scan(&schema).Error; err != nil {
		t.Fatal(err)
	}
	deadline, cancel := context.WithTimeout(t.Context(), 45*time.Second)
	defer cancel()
	cmd := exec.CommandContext(deadline, os.Args[0], "-test.run=^TestPostgreSQLInboxCrashChild$")
	cmd.Env = append(os.Environ(), crashSchema+"="+schema)
	output, err := cmd.CombinedOutput()
	var exit *exec.ExitError
	if !errors.As(err, &exit) || exit.ExitCode() != 86 {
		t.Fatalf("crash helper %v: %.500s", err, output)
	}
	count := func(want int64) {
		t.Helper()
		var totals struct{ Rows, Users, Keys int64 }
		err := db.Model(&inboxmail.DeliveryEntity{}).Where("campaign_id=?", campaign.ID).
			Select("COUNT(*) AS rows,COUNT(DISTINCT user_id) AS users,COUNT(DISTINCT dedupe_key) AS keys").Scan(&totals).Error
		if err != nil || totals.Rows != want || totals.Users != want || totals.Keys != want {
			t.Fatalf("wanted %d distinct deliveries, got %+v %v", want, totals, err)
		}
	}
	count(200)
	checkpoint, running := readRunTask(t, db, campaign.ID)
	if checkpoint.Cursor != "200" || checkpoint.ProcessedCount != 200 || running.Status != taskQueue.StatusRunning {
		t.Fatal("uncommitted checkpoint escaped")
	}
	recoverLease := func() {
		t.Helper()
		if err := taskQueue.RecoverStaleRunningWithDB(db, taskQueue.InboxDispatchPrefix, taskQueue.LeaseDuration); err != nil {
			t.Fatal(err)
		}
	}
	recoverLease()
	if _, claimed, err := taskQueue.ClaimTaskWithDB(db, task.Id); err != nil || claimed {
		t.Fatal("reclaimed fresh task", err)
	}
	if err := db.Model(&running).Update("processed_at", time.Now().Add(-2*taskQueue.LeaseDuration)).Error; err != nil {
		t.Fatal(err)
	}
	recoverLease()
	fresh := claimTask(t, db, task.Id)
	if fresh.LeaseToken == old.LeaseToken {
		t.Fatal("stale lease")
	}
	if err := Dispatch(t.Context(), db, &old, 200); err != nil {
		t.Fatal(err)
	}
	count(200)
	if err := Dispatch(t.Context(), db, &fresh, 200); err != nil {
		t.Fatal(err)
	}
	count(users)
	done, terminal := readRunTask(t, db, campaign.ID)
	if terminal.Status != taskQueue.StatusSuccess || done.Status != "completed" || done.DeliveredCount != users || done.SkippedCount != 0 || done.Cursor != fmt.Sprint(users) || !done.EvaluationAt.Equal(*checkpoint.EvaluationAt) {
		t.Fatal("recovery lost checkpoint or duplicated work")
	}
	t.Logf("exit after 300 inserts; 200 committed at restart; %d/%d unique deliveries; stale writes 0", done.DeliveredCount, users)
}
