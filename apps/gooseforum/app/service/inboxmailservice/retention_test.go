package inboxmailservice

import (
	"context"
	"fmt"
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"gorm.io/gorm"
)

func TestInboxRetention(t *testing.T)           { testRetention(t, openDB(t)) }
func TestPostgreSQLInboxRetention(t *testing.T) { testRetention(t, openInboxPostgres(t)) }

func testRetention(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	now := time.Now().UTC().Truncate(time.Second)
	ago := func(days int) time.Time { return now.Add(-time.Duration(days) * 24 * time.Hour) }
	pointer := func(days int) *time.Time { v := ago(days); return &v }
	for i, tc := range []struct {
		status     uint8
		age        int
		typ, state string
	}{
		{taskQueue.StatusSuccess, 8, DispatchTaskType, "completed"},
		{taskQueue.StatusFailed, 31, DispatchTaskType, "failed"},
		{taskQueue.StatusSuccess, 100, DispatchTaskType, "paused"},
		{taskQueue.StatusPending, 35, DispatchTaskType, "pending"},
		{taskQueue.StatusRetrying, 35, DispatchTaskType, "running"},
		{taskQueue.StatusRunning, 35, DispatchTaskType, "running"},
		{taskQueue.StatusSuccess, 7, DispatchTaskType, "completed"},
		{taskQueue.StatusFailed, 30, DispatchTaskType, "failed"},
		{taskQueue.StatusSuccess, 70, "external.job", "completed"},
		{taskQueue.StatusSuccess, 40, DispatchTaskType, "running"},
		{taskQueue.StatusSuccess, 40, DispatchTaskType, "cancelled"},
	} {
		k := uint64(i + 1)
		task := taskQueue.Entity{Id: k, Type: tc.typ, Status: tc.status, ProcessedAt: ago(tc.age), TaskJson: "private"}
		if err := db.Create(&task).Error; err != nil {
			t.Fatal(err)
		}
		r := inboxmail.CampaignRunEntity{Id: k, TaskId: k, CampaignId: k, Status: tc.state, Cursor: "990", FinishedAt: pointer(tc.age)}
		if err := db.Create(&r).Error; err != nil {
			t.Fatal(err)
		}
	}
	for i, status := range []string{"completed", "running", "paused"} {
		if err := db.Create(&inboxmail.CampaignEntity{Id: uint64(i + 1), Status: status}).Error; err != nil {
			t.Fatal(err)
		}
	}
	for i, tc := range []struct {
		cid   uint64
		state string
		end   *time.Time
	}{
		{1, "claimed", pointer(181)}, {1, "none", pointer(181)}, {1, "unclaimed", pointer(181)}, {1, "partial", pointer(181)},
		{1, "none", nil}, {1, "claimed", pointer(180)}, {2, "none", pointer(300)}, {3, "none", pointer(300)}, {1, "expired", pointer(182)},
		{1, "none", pointer(182)},      // 10 unresolved grant
		{1, "partial", pointer(182)},   // 11 pending
		{1, "unclaimed", pointer(180)}, // 12 exact retention boundary
		{1, "unclaimed", nil},          // 13 permanent
		{1, "partial", pointer(182)},   // 14 one grant, remaining attachments expired
		{2, "unclaimed", pointer(300)}, // 15 still running
		{1, "unknown", pointer(190)},   // 16 unreviewed projection
		{1, "partial", pointer(200)},   // 17 unreviewed fact

	} {
		id := uint64(i + 1)
		d := inboxmail.DeliveryEntity{Id: id, UserId: 42, CampaignId: tc.cid, ClaimState: tc.state, ExpiresAt: tc.end, DedupeKey: fmt.Sprintf("owner-42-%d", id), TriggerEventId: "account:42"}
		if err := db.Create(&d).Error; err != nil {
			t.Fatal(err)
		}
	}
	for i, status := range []string{"granted", "failed", "pending", "already_owned", "unknown"} {
		id := []uint64{1, 10, 11, 14, 17}[i]
		if err := db.Create(&inboxmail.ClaimEntity{Id: id, DeliveryId: id, UserId: 42, CampaignId: 1, AttachmentId: 1, Status: status, SourceKey: fmt.Sprintf("42-%d", id)}).Error; err != nil {
			t.Fatal(err)
		}
	}
	for i, age := range []int{31, 30, 1} {
		if err := db.Create(&inboxmail.PopupImpressionEntity{UserId: 42, DeliveryId: 5, SessionHash: fmt.Sprintf("s%d", i), ShownAt: ago(age)}).Error; err != nil {
			t.Fatal(err)
		}
	}
	gone := func(model any, query string) string {
		t.Helper()
		var ids []uint64
		if err := db.Model(model).Where(query).Order("id").Pluck("id", &ids).Error; err != nil {
			t.Fatal(err)
		}
		return fmt.Sprint(ids)
	}
	ctx, cancel := context.WithCancel(context.Background())
	cancel()
	if _, err := sweepInbox(ctx, db, now, 1); err == nil {
		t.Fatal("ignores cancellation")
	}
	first, err := sweepInbox(context.Background(), db, now, 1)
	if err != nil || first.Tasks != 1 || first.Deliveries != 1 || first.Popups != 1 || first.Runs > 1 {
		t.Fatalf("bounds %+v %v", first, err)
	}
	if _, err := sweepInbox(context.Background(), db, now, 500); err != nil {
		t.Fatal(err)
	}
	if last, err := sweepInbox(context.Background(), db, now, 500); err != nil || last != (sweepResult{}) {
		t.Fatalf("replay %+v %v", last, err)
	}
	if got := gone(&taskQueue.Entity{}, "1=1"); got != "[3 4 5 6 7 8 9 10]" {
		t.Fatalf("task survivors %s", got)
	}
	if got := gone(&inboxmail.DeliveryEntity{}, "user_id=0 AND trigger_event_id='' AND dedupe_key LIKE 'anonymized:delivery:%'"); got != "[1 2 3 4 9 14]" {
		t.Fatalf("anonymized %s", got)
	}
	if got := gone(&inboxmail.ClaimEntity{}, "user_id=0 AND source_key LIKE 'anonymized:claim:%' AND status='granted'"); got != "[1]" {
		t.Fatalf("claims %s", got)
	}
	if got := gone(&inboxmail.ClaimEntity{}, "user_id=0 AND source_key LIKE 'anonymized:claim:%'"); got != "[1 14]" {
		t.Fatalf("settled claims %s", got)
	}
	if got := gone(&inboxmail.DeliveryEntity{}, "user_id=42"); got != "[5 6 7 8 10 11 12 13 15 16 17]" {
		t.Fatalf("unresolved or live account removed: %s", got)
	}
	if got := gone(&inboxmail.PopupImpressionEntity{}, "1=1"); got != "[2 3]" {
		t.Fatalf("popup history %s", got)
	}
	if got := gone(&inboxmail.CampaignRunEntity{}, "cursor=''"); got != "[2 9 11]" {
		t.Fatalf("cleared cursors %s", got)
	}
}

func TestInboxPausedCanStillResumeAfterSweep(t *testing.T) {
	db := openDB(t)
	c := dispatchCampaign(t, db, 1, basicCampaign())
	now := time.Now().UTC()
	c = act(t, db, ActionPause, c, now)
	_, paused := readRunTask(t, db, c.ID)
	if err := db.Model(&paused).Update("processed_at", now.Add(-90*24*time.Hour)).Error; err != nil {
		t.Fatal(err)
	}
	if _, err := sweepInbox(context.Background(), db, now, 500); err != nil {
		t.Fatal(err)
	}
	c = act(t, db, ActionResume, c, now)
	_, task := readRunTask(t, db, c.ID)
	dispatchClaim(t, db, task.Id, 10)
	run, _ := readRunTask(t, db, c.ID)
	if run.DeliveredCount != 1 {
		t.Fatalf("resume lost: %+v", run)
	}
}

func TestPostgreSQLInboxClosureFencesRecipients(t *testing.T) {
	db := openInboxPostgres(t)
	_ = dispatchCampaign(t, db, 1, basicCampaign())
	now := time.Now().UTC()
	plan, err := CompileAudience(basicCampaign().Audience, now)
	if err != nil {
		t.Fatal(err)
	}
	// Hold an uncommitted soft delete. Preview can read the preceding snapshot.
	// The materializer must wait, then reconsider deleted_at before inserting.
	closed := db.Begin()
	if closed.Error != nil {
		t.Fatal(closed.Error)
	}
	defer closed.Rollback()
	if err := closed.Table("users").Where("id=1").Update("deleted_at", now).Error; err != nil {
		t.Fatal(err)
	}
	ids, err := plan.Batch(db, 0, 10)
	if err != nil || len(ids) != 1 {
		t.Fatalf("preview %+v %v", ids, err)
	}
	err = db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Exec("SET LOCAL lock_timeout = '200ms'").Error; err != nil {
			return err
		}
		_, err := plan.Batch(lockRecipients(tx), 0, 10)
		return err
	})
	if err == nil || !strings.Contains(err.Error(), "55P03") {
		t.Fatalf("missing user lock: %v", err)
	}
	if err := closed.Commit().Error; err != nil {
		t.Fatal(err)
	}
	ids, err = plan.Batch(lockRecipients(db), 0, 10)
	if err != nil || len(ids) != 0 {
		t.Fatalf("closed recipient selected: %+v %v", ids, err)
	}
}

func TestInboxRetentionKeepsIndependentProgressOnError(t *testing.T) {
	db := openDB(t)
	migrateCampaigns(t, db)
	now := time.Now().UTC()
	old := taskQueue.Entity{Type: DispatchTaskType, Status: taskQueue.StatusSuccess, ProcessedAt: now.Add(-8 * day)}
	if err := db.Create(&old).Error; err != nil {
		t.Fatal(err)
	}
	const callback = "test:reject-popup-cleanup"
	if err := db.Callback().Delete().Before("gorm:delete").Register(callback, func(tx *gorm.DB) {
		if tx.Statement.Table == "inbox_popup_impression" {
			_ = tx.AddError(context.Canceled)
		}
	}); err != nil {
		t.Fatal(err)
	}
	result, err := sweepInbox(context.Background(), db, now, 500)
	if err == nil || result != (sweepResult{Tasks: 1}) {
		t.Fatalf("failed cleanup reported success %+v %v", result, err)
	}
	if err := db.Callback().Delete().Remove(callback); err != nil {
		t.Fatal(err)
	}
	var remaining int64
	if err := db.Model(&taskQueue.Entity{}).Where("id=?", old.Id).Count(&remaining).Error; err != nil || remaining != 0 {
		t.Fatalf("independent task cleanup lost: %d %v", remaining, err)
	}
	if n, err := sweepInbox(context.Background(), db, now, 500); err != nil || n.Tasks != 0 {
		t.Fatalf("retry failed %+v %v", n, err)
	}
}

func TestInboxRetentionDeliveryRollback(t *testing.T) {
	db := openDB(t)
	now := time.Now().UTC().Truncate(time.Microsecond)
	d, _ := rewardDelivery(t, db, now, "first")
	if _, err := ClaimAll(db, d.UserId, d.Id); err != nil {
		t.Fatal(err)
	}
	if err := db.Model(&inboxmail.CampaignEntity{}).Where("id=?", d.CampaignId).Update("status", inboxmail.CampaignStatusCompleted).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Model(&d).Update("expires_at", now.Add(-181*day)).Error; err != nil {
		t.Fatal(err)
	}
	const stop = "test:fail_delivery_anonymization"
	if err := db.Callback().Update().Before("gorm:update").Register(stop, func(tx *gorm.DB) {
		if tx.Statement.Table == "inbox_delivery" {
			_ = tx.AddError(context.Canceled)
		}
	}); err != nil {
		t.Fatal(err)
	}
	result, err := sweepInbox(t.Context(), db, now, 500)
	if err == nil || result.Deliveries != 0 {
		t.Fatalf("failed delivery cleanup counted: %+v %v", result, err)
	}
	if err := db.Callback().Update().Remove(stop); err != nil {
		t.Fatal(err)
	}
	var fact inboxmail.ClaimEntity
	if err := db.Where("delivery_id=?", d.Id).Take(&fact).Error; err != nil || fact.UserId != d.UserId {
		t.Fatal("orphaned claim", err)
	}
	var grant userBadges.Entity
	if err := db.Where("user_id=? AND badge_code=?", d.UserId, "first").Take(&grant).Error; err != nil || grant.Metadata["sourceKey"] != fact.SourceKey {
		t.Fatal("source link was not rolled back with delivery", err)
	}
	if n, err := sweepInbox(t.Context(), db, now, 500); err != nil || n.Deliveries != 1 {
		t.Fatal(n, err)
	}
}
