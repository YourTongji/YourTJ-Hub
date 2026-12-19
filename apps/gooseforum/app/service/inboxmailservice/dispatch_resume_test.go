package inboxmailservice

import (
	"context"
	"errors"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
)

func TestDispatchResumeExhausted(t *testing.T) { testDispatchResumeExhausted(t, openDB(t)) }
func TestPostgreSQLDispatchResumeExhausted(t *testing.T) {
	testDispatchResumeExhausted(t, openInboxPostgres(t))
}

func testDispatchResumeExhausted(t *testing.T, db *gorm.DB) {
	// Four batches commit, then the next transaction fails on every attempt.
	spec := basicCampaign()
	spec.MaxRecipients = 11
	c := dispatchCampaign(t, db, 13, spec)
	op := seedOperator(t, db, 15, permission.SiteManager)
	_, task := readRunTask(t, db, c.ID)
	dispatchClaim(t, db, task.Id, 2)
	checkpoint, task := readRunTask(t, db, c.ID)
	if checkpoint.Cursor != "8" || checkpoint.EvaluationAt == nil || checkpoint.DeliveredCount != 8 {
		t.Fatal("expected a committed prefix")
	}
	if err := db.Callback().Create().Before("gorm:create").Register("test:reject_dispatch", func(tx *gorm.DB) {
		if tx.Statement.Table == "inbox_delivery" {
			_ = tx.AddError(errors.New("temporary failure"))
		}
	}); err != nil {
		t.Fatal(err)
	}
	var stale taskQueue.Entity
	for range maxDispatchAttempts {
		if err := db.Model(&task).Update("next_run_at", nil).Error; err != nil {
			t.Fatal(err)
		}
		stale = claimTask(t, db, task.Id)
		if err := Dispatch(context.Background(), db, &stale, 2); err != nil {
			t.Fatal(err)
		}
	}
	if err := db.Callback().Create().Remove("test:reject_dispatch"); err != nil {
		t.Fatal(err)
	}
	failed, q := readRunTask(t, db, c.ID)
	if q.Status != taskQueue.StatusFailed || failed.FinishedAt == nil || failed.FailedCount != 2 || failed.Cursor != checkpoint.Cursor {
		t.Fatal("failed batch advanced the checkpoint")
	}
	cmd := campaignCommand(c)
	now := time.Now().UTC()
	if _, err := op.Prepare(db, ActionResume, cmd, failed.FinishedAt.Add(cursorRetention)); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("out of retention", err)
	}
	check, err := op.Prepare(db, ActionResume, cmd, now)
	if err != nil {
		t.Fatalf("prepare from committed progress: %v", err)
	}
	if _, err := op.Act(db, ActionResume, cmd, "", now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("missing confirmation", err)
	}
	resumed, err := op.Act(db, ActionResume, cmd, check.Token, now)
	if err != nil || resumed.Status != inboxmail.CampaignStatusRunning || resumed.ID != c.ID {
		t.Fatal("resume", err)
	}
	if _, err := op.Act(db, ActionResume, cmd, check.Token, now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("replayed resume", err)
	}
	if err := Dispatch(context.Background(), db, &stale, 2); err != nil {
		t.Fatal(err)
	}
	pending, next := readRunTask(t, db, c.ID)
	if pending.Id != failed.Id || pending.FinishedAt != nil || pending.LastError != "" || pending.FailedCount != 0 || pending.Cursor != checkpoint.Cursor || pending.ProcessedCount != 8 || next.Id != task.Id || next.RetryCount != 0 || next.Status != taskQueue.StatusPending {
		t.Fatal("resume did not preserve the same run or reset transient failure state")
	}
	dispatchClaim(t, db, task.Id, 2)
	done, last := readRunTask(t, db, c.ID)
	if done.EvaluationAt == nil || !done.EvaluationAt.Equal(*checkpoint.EvaluationAt) || done.Cursor != "11" || done.DeliveredCount != 11 || done.SkippedCount != 0 || done.ProcessedCount != 11 || last.Status != taskQueue.StatusSuccess {
		t.Fatal("resumed from the wrong batch or missed cap")
	}
	var count int64
	if err := db.Model(&inboxmail.DeliveryEntity{}).Where("campaign_id=?", c.ID).Count(&count).Error; err != nil || count != 11 {
		t.Fatal(count, err)
	}
}

func TestDispatchCannotResumeDamagedOrPurgedRun(t *testing.T) {
	for _, scenario := range []string{"bad payload", "missing cursor", "stale token", "missing task", "expired window"} {
		t.Run(scenario, func(t *testing.T) {
			db := openDB(t)
			c := dispatchCampaign(t, db, 13, basicCampaign())
			op := seedOperator(t, db, 15, permission.Admin)
			_, task := readRunTask(t, db, c.ID)
			dispatchClaim(t, db, task.Id, 2)
			run, task := readRunTask(t, db, c.ID)
			if err := db.Model(&task).Update("retry_count", maxDispatchAttempts-1).Error; err != nil {
				t.Fatal(err)
			}
			owned := claimTask(t, db, task.Id)
			cause := errors.New("temporary")
			if scenario == "bad payload" {
				cause = errDispatchInvalid
			}
			if err := failDispatch(db, run, &owned, 2, cause); err != nil {
				t.Fatal(err)
			}
			now := time.Now().UTC()
			cmd := campaignCommand(c)
			var err error
			switch scenario {
			case "missing cursor":
				err = db.Model(&run).Update("cursor", "").Error
			case "missing task":
				err = db.Delete(&task).Error
			case "expired window":
				err = db.Model(&inboxmail.CampaignEntity{}).Where("id=?", c.ID).Update("ends_at", now.Add(-time.Second)).Error
			case "stale token":
				check, e := op.Prepare(db, ActionResume, cmd, now)
				if e != nil {
					t.Fatal("first prepare", e)
				}
				if e = db.Model(&run).Update("cursor", "").Error; e != nil {
					t.Fatal(e)
				}
				if _, e = op.Act(db, ActionResume, cmd, check.Token, now); !errors.Is(e, ErrCampaignConflict) {
					t.Fatal("unchecked transition", e)
				}
				return
			}
			if err != nil {
				t.Fatal(err)
			}
			if _, err = op.Prepare(db, ActionResume, cmd, now); !errors.Is(err, ErrCampaignConflict) {
				t.Fatal("unsafe prepare", err)
			}
			if _, err = applyCampaignTransition(db, 7, ActionResume, cmd, now); !errors.Is(err, ErrCampaignConflict) {
				t.Fatal("unsafe transition", err)
			}
		})
	}
}
