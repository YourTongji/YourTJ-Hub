package inboxmailservice

import (
	"encoding/json"
	"errors"
	"fmt"
	"sync"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/optRecord"
	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

func migrateCampaigns(t testing.TB, db *gorm.DB) {
	t.Helper()
	migrateAudience(t, db)
	if err := db.AutoMigrate(append(inboxmail.AllModels(), &taskQueue.Entity{}, &badges.Entity{}, &optRecord.Entity{})...); err != nil {
		t.Fatal(err)
	}
}

func basicCampaign() CampaignSpec {
	return CampaignSpec{
		Name: "Welcome", Message: MessageInput{Title: "Welcome", BodyMarkdown: "**Welcome**"},
		Audience: inboxmail.AudienceSpec{Kind: "all"}, ScheduleType: inboxmail.ScheduleTypeImmediate,
	}
}

func campaignCommand(c CampaignReceipt) CampaignAction {
	return CampaignAction{ID: c.ID, Revision: c.Revision, ConfirmHash: c.ConfigHash}
}

func createCampaign(t testing.TB, db *gorm.DB, request string, s CampaignSpec, now time.Time) CampaignReceipt {
	t.Helper()
	c, err := createDraftCampaign(db, 7, request, s, now)
	if err != nil {
		t.Fatal(err)
	}
	return c
}

func act(t testing.TB, db *gorm.DB, action string, c CampaignReceipt, at time.Time) CampaignReceipt {
	t.Helper()
	next, err := applyCampaignTransition(db, 7, action, campaignCommand(c), at)
	if err != nil {
		t.Fatalf("action %s: %v", action, err)
	}
	return next
}

func readRunTask(t testing.TB, db *gorm.DB, id uint64) (inboxmail.CampaignRunEntity, taskQueue.Entity) {
	t.Helper()
	var run inboxmail.CampaignRunEntity
	if err := db.Where("campaign_id=? AND run_no=1", id).Take(&run).Error; err != nil {
		t.Fatal(err)
	}
	var task taskQueue.Entity
	if err := db.Where("id=?", run.TaskId).Take(&task).Error; err != nil {
		t.Fatal(err)
	}
	return run, task
}

func TestCampaignLifecycle(t *testing.T)           { testCampaignLifecycle(t, openDB(t)) }
func TestPostgreSQLCampaignLifecycle(t *testing.T) { testCampaignLifecycle(t, openInboxPostgres(t)) }

func testCampaignLifecycle(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	now := time.Now().UTC().Truncate(time.Microsecond)
	if err := db.Create(&users.EntityComplete{Id: 42, Username: "reader", CreatedAt: now.Add(-time.Hour)}).Error; err != nil {
		t.Fatal(err)
	}
	due := now.Add(2 * time.Hour)
	expiry := now.Add(48 * time.Hour)
	s := basicCampaign()
	s.ScheduleType = inboxmail.ScheduleTypeScheduled
	s.ScheduledAt = &due
	s.ExpiresAt = &expiry
	s.Audience = filter(`{"field":"user_id","op":"eq","value":42}`)
	s.Category = "onboarding"
	s.Presentation = inboxmail.PresentationSpec{PopupEnabled: true, PopupDelaySeconds: 60}
	s.Message.Blocks = []inboxmail.Block{block("reward_bundle", `{"attachmentKeys":["reward"]}`)}
	s.Attachments = []AttachmentInput{{Key: "reward", Name: "Gift", Handler: "badge", Payload: json.RawMessage(`{"badgeCode":"welcome"}`), ExpiresAt: &expiry}}
	seedBadge(t, db, "welcome")
	draft := createCampaign(t, db, "initial", s, now)
	if draft != createCampaign(t, db, "initial", s, now) || draft.Status != "draft" || draft.Revision != 1 {
		t.Fatal("unstable create", draft)
	}
	s.Message.Title = "Revised"
	s.Presentation = inboxmail.PresentationSpec{}
	if _, err := createDraftCampaign(db, 7, "initial", s, now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("reused request key", err)
	}
	revised, err := updateDraftCampaign(db, 8, draft.ID, draft.Revision, s, now)
	if err != nil || revised.ConfigHash == draft.ConfigHash || revised.Revision != 2 {
		t.Fatal(revised, err)
	}
	if _, err := applyCampaignTransition(db, 8, ActionPublish, campaignCommand(draft), now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("stale publish", err)
	}
	scheduled := act(t, db, ActionPublish, revised, now)
	if scheduled != act(t, db, ActionPublish, revised, now) || scheduled.Status != "scheduled" || scheduled.EstimatedRecipients != 1 {
		t.Fatal("unstable publish", scheduled)
	}
	if _, err := updateDraftCampaign(db, 7, scheduled.ID, scheduled.Revision, basicCampaign(), now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("mutable published campaign", err)
	}
	view, err := ReadVersion(db, scheduled.MessageVersionID)
	if err != nil || view.Title != "Revised" {
		t.Fatal(view, err)
	}
	for _, model := range []any{&taskQueue.Entity{}, &inboxmail.CampaignRunEntity{}, &inboxmail.CampaignAttachmentEntity{}} {
		var count int64
		if err := db.Model(model).Count(&count).Error; err != nil || count != 1 {
			t.Fatalf("%T %d %v", model, count, err)
		}
	}
	run, task := readRunTask(t, db, scheduled.ID)
	if task.Type != DispatchTaskType || task.NextRunAt == nil || !task.NextRunAt.Equal(due) || task.DedupKey == nil || run.Status != "pending" {
		t.Fatal(run, task)
	}
	if _, claimed, err := taskQueue.ClaimTaskWithDB(db, task.Id); claimed || err != nil {
		t.Fatal("early dispatch", err)
	}
	paused := act(t, db, ActionPause, scheduled, now)
	run, task = readRunTask(t, db, scheduled.ID)
	if run.Status != "paused" || task.Status != taskQueue.StatusSuccess {
		t.Fatal(run, task)
	}
	resumed := act(t, db, ActionResume, paused, now)
	run, task = readRunTask(t, db, scheduled.ID)
	if run.Status != "pending" || task.Status != taskQueue.StatusPending || task.NextRunAt == nil || !task.NextRunAt.Equal(due) {
		t.Fatal("schedule lost on resume", run, task)
	}
	// A previous batch was committed before the operator stopped the run.
	d := inboxmail.DeliveryEntity{CampaignId: resumed.ID, CampaignRunId: run.Id, MessageVersionId: resumed.MessageVersionID, UserId: 42, DedupeKey: "historical", Status: inboxmail.DeliveryStatusDelivered, ClaimState: inboxmail.ClaimStateClaimed}
	if err := db.Create(&d).Error; err != nil {
		t.Fatal(err)
	}
	visible := func(at time.Time, want int64) {
		t.Helper()
		var n int64
		if err := VisibleDeliveries(db, 42, at).Count(&n).Error; err != nil || n != want {
			t.Fatalf("visible %d want %d err %v", n, want, err)
		}
	}
	cancelled := act(t, db, ActionCancel, resumed, due)
	visible(due, 1)
	visible(expiry, 0)
	if cancelled.Retracted || cancelled.Status != "cancelled" {
		t.Fatal(cancelled)
	}
	retracted := act(t, db, ActionRetract, cancelled, due)
	visible(due, 0)
	if !retracted.Retracted {
		t.Fatal(retracted)
	}
	var history inboxmail.DeliveryEntity
	if err := db.First(&history, d.Id).Error; err != nil || history.ClaimState != inboxmail.ClaimStateClaimed {
		t.Fatal("retract rewrote claim", err)
	}
}

func TestCampaignPublishAtomicOnOutboxError(t *testing.T) {
	db := openDB(t)
	migrateCampaigns(t, db)
	now := time.Now().UTC()
	draft := createCampaign(t, db, "rollback", basicCampaign(), now)
	// Simulate a collision in the outbox, after the version and run writes.
	key := "inboxmail.dispatch.once:1"
	if err := db.Create(&taskQueue.Entity{DedupKey: &key, Type: "occupied"}).Error; err != nil {
		t.Fatal(err)
	}
	if _, err := applyCampaignTransition(db, 7, ActionPublish, campaignCommand(draft), now); err == nil {
		t.Fatal("expected outbox error")
	}
	v, err := inboxmail.GetVersionByIDTx(db, draft.MessageVersionID)
	if err != nil || v.Status != "draft" {
		t.Fatal("published without task", err)
	}
	var n int64
	if err = db.Model(&inboxmail.CampaignRunEntity{}).Count(&n).Error; err != nil || n != 0 {
		t.Fatal("orphaned run", err)
	}
}

func TestPostgreSQLCampaignConcurrentPublish(t *testing.T) {
	db := openInboxPostgres(t)
	migrateCampaigns(t, db)
	now := time.Now().UTC()
	draft := createCampaign(t, db, "fanout", basicCampaign(), now)
	var wg sync.WaitGroup
	for range 8 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			published, err := applyCampaignTransition(db, 7, ActionPublish, campaignCommand(draft), now)
			if err != nil || published.Revision != 2 || published.Status != "running" {
				t.Errorf("%v %v", published, err)
			}
		}()
	}
	wg.Wait()
	for _, model := range []any{&inboxmail.CampaignRunEntity{}, &taskQueue.Entity{}, &inboxmail.DeliveryEntity{}} {
		var n, want int64
		if _, ok := model.(*inboxmail.DeliveryEntity); !ok {
			want = 1
		}
		if err := db.Model(model).Count(&n).Error; err != nil || n != want {
			t.Fatalf("%T count %d want %d: %v", model, n, want, err)
		}
	}
}

func TestCampaignInvalidSpecs(t *testing.T) {
	now := time.Now().UTC()
	for i, mutate := range []func(*CampaignSpec){
		func(s *CampaignSpec) { s.ScheduleType = "cron" },
		func(s *CampaignSpec) { s.ScheduledAt = &now },
		func(s *CampaignSpec) { s.ScheduleType = "scheduled" },
		func(s *CampaignSpec) { s.ScheduleType = "scheduled"; s.ScheduledAt = &now },
		func(s *CampaignSpec) { s.EndsAt = &now },
		func(s *CampaignSpec) { s.ExpiresAt = &now },
		func(s *CampaignSpec) { s.Priority = 101 },
		func(s *CampaignSpec) { s.DedupePolicy = "random" },
		func(s *CampaignSpec) {
			s.Message.Blocks = []inboxmail.Block{block("reward_bundle", `{"attachmentKeys":["missing"]}`)}
		},
		func(s *CampaignSpec) { s.Presentation.Payload = json.RawMessage(`{"html":"hidden"}`) },
	} {
		s := basicCampaign()
		mutate(&s)
		if _, err := createDraftCampaign(nil, 7, fmt.Sprint(i), s, now); !errors.Is(err, ErrInvalidCampaign) {
			t.Errorf("case %d: %v", i, err)
		}
	}
}

func TestCampaignPauseRevokesRunningLease(t *testing.T) {
	db := openDB(t)
	migrateCampaigns(t, db)
	now := time.Now().UTC().Add(-time.Second)
	c := act(t, db, ActionPublish, createCampaign(t, db, "running", basicCampaign(), now), now)
	_, task := readRunTask(t, db, c.ID)
	owned, ok, err := taskQueue.ClaimTaskWithDB(db, task.Id)
	if err != nil || !ok {
		t.Fatalf("claim %v: %v", ok, err)
	}
	paused := act(t, db, ActionPause, c, now)
	if ok, err = taskQueue.OwnedTx(db, task.Id, owned.LeaseToken); err != nil || ok {
		t.Fatalf("old worker retained lease: %v", err)
	}
	resumed := act(t, db, ActionResume, paused, now)
	if resumed.Status != "running" {
		t.Fatal(resumed)
	}
	again, ok, err := taskQueue.ClaimTaskWithDB(db, task.Id)
	if err != nil || !ok || again.LeaseToken == owned.LeaseToken {
		t.Fatalf("wrong resume %v: %v", ok, err)
	}
	if _, err := applyCampaignTransition(db, 7, ActionCancel, campaignCommand(c), now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("stale command", err)
	}
}

func TestCampaignUpgrade(t *testing.T)           { testCampaignUpgrade(t, openDB(t)) }
func TestPostgreSQLCampaignUpgrade(t *testing.T) { testCampaignUpgrade(t, openInboxPostgres(t)) }

func testCampaignUpgrade(t *testing.T, db *gorm.DB) {
	t.Helper()
	type previousCampaign struct {
		Id     uint64 `gorm:"primaryKey;column:id;autoIncrement;not null"`
		Name   string `gorm:"column:name;type:varchar(128);not null;default:''"`
		Status string `gorm:"column:status;type:varchar(16);not null;default:'draft'"`
	}
	old := previousCampaign{Name: "legacy", Status: "draft"}
	if err := db.Table("inbox_campaign").AutoMigrate(&previousCampaign{}); err != nil {
		t.Fatal(err)
	}
	if err := db.Table("inbox_campaign").Create(&old).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.AutoMigrate(&inboxmail.CampaignEntity{}); err != nil {
		t.Fatal(err)
	}
	var row inboxmail.CampaignEntity
	if err := db.First(&row, old.Id).Error; err != nil {
		t.Fatal(err)
	}
	if row.Name != "legacy" || row.Status != "draft" || row.Revision != 1 || row.Category != "general" || row.DedupePolicy != DedupeOnce || row.RetractedAt != nil {
		t.Fatalf("bad upgrade: %+v", row)
	}
}

func TestCampaignStoredDraftExpiryIsConflict(t *testing.T) {
	db := openDB(t)
	migrateCampaigns(t, db)
	now := time.Now().UTC().Truncate(time.Microsecond)
	spec := basicCampaign()
	then := now.Add(time.Minute)
	spec.ScheduleType = inboxmail.ScheduleTypeScheduled
	spec.ScheduledAt = &then
	c := createCampaign(t, db, "just-in-time", spec, now)
	if _, err := applyCampaignTransition(db, 7, ActionPublish, campaignCommand(c), then); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("stale stored schedule", err)
	}
	got, err := CampaignInfo(db, c.ID)
	if err != nil || got.Receipt != c {
		t.Fatal("expiry changed draft", err)
	}
}
