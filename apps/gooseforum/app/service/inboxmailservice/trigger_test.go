package inboxmailservice

import (
	"encoding/json"
	"errors"
	"sync"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

func eventCampaign(name string) CampaignSpec {
	s := basicCampaign()
	s.ScheduleType = inboxmail.ScheduleTypeEvent
	s.Trigger = &inboxmail.TriggerSpec{Event: name, SchemaVersion: 1}
	return s
}

func TestTriggerRegistryHasClosedSchemas(t *testing.T) {
	for _, tc := range []struct {
		event   string
		version int
		body    string
	}{
		{"user.unknown", 1, `{"userId":1}`},
		{TriggerSignup, 2, `{"userId":1}`},
		{TriggerSignup, 1, `{"userId":0}`},
		{TriggerSignup, 1, `{"userId":"1"}`},
		{TriggerSignup, 1, `{"userId":1,"userId":2}`},
		{TriggerSignup, 1, `{"userId":1,"username":"private"}`},
		{TriggerLevelUp, 1, `{"userId":1,"fromLevel":2,"toLevel":2}`},
		{TriggerLevelUp, 1, `{"userId":1,"fromLevel":1,"toLevel":7}`},
	} {
		if _, err := parseTrigger(tc.event, tc.version, json.RawMessage(tc.body)); !errors.Is(err, ErrInvalidTrigger) {
			t.Errorf("%v: %v", tc, err)
		}
	}
	for _, change := range []func(*CampaignSpec){
		func(s *CampaignSpec) { s.Trigger = nil },
		func(s *CampaignSpec) { s.Trigger.Event = "user.unregistered" },
		func(s *CampaignSpec) { s.Trigger.SchemaVersion = 2 },
		func(s *CampaignSpec) { s.Trigger.Filter = map[string]int64{"username": 1} },
		func(s *CampaignSpec) { s.Trigger.Filter = map[string]int64{"userId": 0} },
		func(s *CampaignSpec) { s.DedupePolicy = DedupeOnce },
		func(s *CampaignSpec) { s.ScheduleType = inboxmail.ScheduleTypeImmediate },
		func(s *CampaignSpec) { ts := time.Now(); s.ScheduledAt = &ts },
	} {
		s := eventCampaign(TriggerSignup)
		change(&s)
		s.normalize()
		if err := s.validate(time.Now()); !errors.Is(err, ErrInvalidCampaign) {
			t.Fatalf("invalid event spec %+v: %v", s, err)
		}
	}
}

func TestTriggerReplayAndAudience(t *testing.T)           { testTriggerReplay(t, openDB(t)) }
func TestPostgreSQLTriggerReplayAndAudience(t *testing.T) { testTriggerReplay(t, openInboxPostgres(t)) }

func testTriggerReplay(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	now := time.Now().UTC().Truncate(time.Microsecond)
	before := now.Add(-time.Hour)
	people := []users.EntityComplete{{Id: 1, Username: "a", CreatedAt: now.Add(-time.Second)}, {Id: 2, Username: "b", CreatedAt: now.Add(-time.Second), Password: "local"}, {Id: 3, Username: "old", CreatedAt: before.Add(-time.Hour)}}
	if err := db.Create(&people).Error; err != nil {
		t.Fatal(err)
	}
	spec := eventCampaign(TriggerSignup)
	spec.Audience = filter(`{"field":"auth.has_password","op":"eq","value":false}`)
	c := act(t, db, ActionPublish, createCampaign(t, db, "signup", spec, before), before)
	for _, uid := range []uint64{2, 3, 1, 1, 1} {
		if err := DispatchSignup(db, uid); err != nil {
			t.Fatal(err)
		}
	}
	var deliveries []inboxmail.DeliveryEntity
	if err := db.Find(&deliveries).Error; err != nil || len(deliveries) != 1 {
		t.Fatalf("got %v: %v", deliveries, err)
	}
	d := deliveries[0]
	if d.UserId != 1 || d.CampaignId != c.ID || d.TriggerEvent != "user.signup" || d.DedupeKey != inboxmail.TriggerDedupeKey(c.ID, "user.signup", "first", 1) || d.SourceType != "trigger" || d.CampaignRunId == 0 || d.MessageVersionId != c.MessageVersionID {
		t.Fatal(d)
	}
	var tasks int64
	if err := db.Model(&taskQueue.Entity{}).Count(&tasks).Error; err != nil || tasks != 0 {
		t.Fatal("event campaign scheduled a broadcast", err)
	}
	var run inboxmail.CampaignRunEntity
	if err := db.Where("campaign_id=?", c.ID).Take(&run).Error; err != nil || run.DeliveredCount != 1 || run.SkippedCount != 2 {
		t.Fatal(run, err)
	}
	levelSpec := eventCampaign(TriggerLevelUp)
	levelSpec.Trigger.Filter = map[string]int64{"userId": 1}
	levelSpec.MaxRecipients = 2
	live := act(t, db, ActionPublish, createCampaign(t, db, "example", levelSpec, before), before)
	dispatch := func(body string) {
		t.Helper()
		if err := DispatchTrigger(db, TriggerLevelUp, 1, json.RawMessage(body), now, now); err != nil {
			t.Fatal(err)
		}
	}
	const level2 = `{"userId":1,"fromLevel":1,"toLevel":2}`
	const level3 = `{"userId":1,"fromLevel":2,"toLevel":3}`
	dispatch(`{"userId":2,"fromLevel":1,"toLevel":2}`)
	paused := act(t, db, ActionPause, live, now)
	dispatch(level2)
	var count int64
	if err := db.Model(&inboxmail.DeliveryEntity{}).Where("campaign_id=?", live.ID).Count(&count).Error; err != nil || count != 0 {
		t.Fatal("paused or filtered event was delivered", err)
	}
	resumed := act(t, db, ActionResume, paused, now)
	dispatch(level2)
	dispatch(level2)
	dispatch(level3)
	if err := db.Where("campaign_id=?", resumed.ID).Order("id").Find(&deliveries).Error; err != nil || len(deliveries) != 2 || deliveries[0].TriggerEventId != "level-2" || deliveries[1].TriggerEventId != "level-3" {
		t.Fatalf("occurrences %v: %v", deliveries, err)
	}
	var stored inboxmail.CampaignEntity
	if err := db.First(&stored, live.ID).Error; err != nil || stored.Status != inboxmail.CampaignStatusCompleted {
		t.Fatal(stored, err)
	}
	cancelled := act(t, db, ActionCancel, c, now)
	act(t, db, ActionRetract, cancelled, now)
	if err := VisibleDeliveries(db, 1, now).Where("campaign_id=?", c.ID).Count(&count).Error; err != nil || count != 0 {
		t.Fatal("retracted signup", err)
	}
}

func TestPostgreSQLTriggerConcurrentReplay(t *testing.T) {
	db := openInboxPostgres(t)
	migrateCampaigns(t, db)
	now := time.Now().UTC().Add(-time.Minute)
	spec := eventCampaign(TriggerSignup)
	c := act(t, db, ActionPublish, createCampaign(t, db, "one", spec, now), now)
	if err := db.Create(&users.EntityComplete{Username: "new", Id: 23, CreatedAt: now.Add(time.Second)}).Error; err != nil {
		t.Fatal(err)
	}
	var wg sync.WaitGroup
	for range 8 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			if err := DispatchSignup(db, 23); err != nil {
				t.Error(err)
			}
		}()
	}
	wg.Wait()
	var run inboxmail.CampaignRunEntity
	if err := db.Where("campaign_id=?", c.ID).Take(&run).Error; err != nil || run.DeliveredCount != 1 || run.SkippedCount != 7 {
		t.Fatal(run, err)
	}
}
