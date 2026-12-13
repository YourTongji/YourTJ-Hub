package inboxmailservice

import (
	"errors"
	"fmt"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"gorm.io/gorm"
)

const popupWeb = "web_3WKT9SxYutaT7inB"
const popupApp = "app_Kcdnxeer979ax81a"

func TestInboxPopup(t *testing.T)           { testPopup(t, openDB(t)) }
func TestPostgreSQLInboxPopup(t *testing.T) { testPopup(t, openInboxPostgres(t)) }

func testPopup(t *testing.T, db *gorm.DB) {
	s := basicCampaign()
	s.Priority = 90
	s.Presentation = inboxmail.PresentationSpec{PopupEnabled: true, PopupDelaySeconds: 10, SnoozeDays: 7}
	c := dispatchCampaign(t, db, 2, s)
	now := time.Now().UTC().Truncate(time.Second)
	second := s
	second.Priority = 10
	second.Presentation = inboxmail.PresentationSpec{PopupEnabled: true, MaxImpressions: 1}
	c2 := act(t, db, ActionPublish, createCampaign(t, db, "second", second, now), now)
	deliver := func(id uint64, c CampaignReceipt, t0 time.Time) {
		t.Helper()
		if err := db.Create(&inboxmail.DeliveryEntity{Id: id, CampaignId: c.ID, MessageVersionId: c.MessageVersionID, UserId: 1, CreatedAt: t0, DedupeKey: fmt.Sprintf("d-%d", id)}).Error; err != nil {
			t.Fatal(err)
		}
	}
	deliver(1, c, now)
	deliver(2, c2, now.Add(time.Second))
	candidate := func(session string, at time.Time, want uint64) {
		t.Helper()
		got, err := FindPopup(db, 1, PopupQuery{Session: session}, at)
		if err != nil || uint64(got.DeliveryID) != want || got.Available != (want != 0) || (want == 1 && got.SnoozeDays != 7) {
			t.Fatalf("candidate %s at %v: %+v want %d err %v", session, at, got, want, err)
		}
	}
	action := func(session string, id MailID, op string, at time.Time, changed bool, state string) PopupDecision {
		t.Helper()
		d, err := changePopup(db, 1, PopupAction{Session: session, DeliveryID: id, Action: op}, func() time.Time { return at })
		if err != nil || d.Changed != changed || d.State != state {
			t.Fatalf("%s %s got %+v err %v", session, op, d, err)
		}
		return d
	}
	for _, bad := range []PopupAction{{}, {DeliveryID: 1, Session: "short", Action: "impression"}, {DeliveryID: 1, Session: popupWeb, Action: "raw"}} {
		if _, err := ChangePopup(db, 1, bad); !errors.Is(err, ErrMailParams) {
			t.Fatalf("invalid %+v: %v", bad, err)
		}
	}
	if _, err := ChangePopup(db, 2, PopupAction{DeliveryID: 1, Session: popupWeb, Action: "impression"}); !errors.Is(err, ErrMailNotFound) {
		t.Fatalf("outsider: %v", err)
	}
	candidate(popupWeb, now.Add(9*time.Second), 2)
	at := now.Add(10 * time.Second)
	candidate(popupWeb, at, 1)
	candidate(popupWeb, at, 1)
	action(popupWeb, 2, "impression", at, false, "pending")
	action(popupWeb, 1, "impression", at, true, "shown")
	action(popupWeb, 1, "impression", at, false, "shown")
	candidate(popupWeb, at, 0)
	action(popupWeb, 1, "collapse", at, true, "collapsed")
	action(popupWeb, 1, "collapse", at, false, "collapsed")
	d := action(popupWeb, 1, "snooze_1d", at, true, "snoozed")
	if d.SnoozeUntil == nil || !d.SnoozeUntil.Equal(at.Add(24*time.Hour)) {
		t.Fatal(d)
	}
	action(popupWeb, 1, "snooze_1d", at.Add(time.Second), false, "snoozed")
	action(popupWeb, 1, "dismiss", at, false, "snoozed")
	candidate(popupApp, at, 2)
	action(popupApp, 2, "impression", at.Add(time.Second), true, "shown")
	action(popupApp, 2, "dismiss", at.Add(time.Second), true, "dismissed")
	third := "third_session_dch782"
	candidate(third, at.Add(24*time.Hour-time.Microsecond), 0)
	at = at.Add(24 * time.Hour)
	candidate(third, at, 1)
	action(third, 1, "impression", at, true, "shown")
	action(popupWeb, 1, "dismiss", at, false, "shown")
	action(third, 1, "snooze_7d", at, true, "snoozed")
	candidate("fourth_78913_bee882", at.Add(7*24*time.Hour-time.Second), 0)
	at = at.Add(7 * 24 * time.Hour)
	candidate("fourth_78913_bee882", at, 1)
	action("fourth_78913_bee882", 1, "impression", at, true, "shown")
	candidate("fifth_78913_bee882", at.Add(24*time.Hour), 0)
	action("fourth_78913_bee882", 1, "never_show", at, true, "muted")
	action(third, 1, "impression", at, false, "muted")
	var letter inboxmail.DeliveryEntity
	if err := db.First(&letter, 1).Error; err != nil || letter.IsRead || letter.IsArchived || letter.ClaimState != "none" || letter.PopupCount != 3 || !letter.FirstImpressionAt.Equal(now.Add(10*time.Second)) || letter.FirstDismissedAt != nil || letter.FirstSnoozedAt == nil || letter.PopupSnoozeUntil != nil {
		t.Fatalf("letter %+v %v", letter, err)
	}
}

func TestPostgreSQLInboxPopupRace(t *testing.T) {
	db := openInboxPostgres(t)
	s := basicCampaign()
	s.Presentation.PopupEnabled = true
	c := dispatchCampaign(t, db, 1, s)
	if err := db.Create(&inboxmail.DeliveryEntity{Id: 21, CampaignId: c.ID, MessageVersionId: c.MessageVersionID, UserId: 1, DedupeKey: "race"}).Error; err != nil {
		t.Fatal(err)
	}
	var changed atomic.Int32
	var wg sync.WaitGroup
	for i := range 12 {
		wg.Add(1)
		go func() {
			defer wg.Done()
			d, err := ChangePopup(db, 1, PopupAction{Session: fmt.Sprintf("popup_session_%06d", i%4), DeliveryID: 21, Action: "impression"})
			if err != nil {
				t.Error(err)
			}
			if d.Changed {
				changed.Add(1)
			}
		}()
	}
	wg.Wait()
	if changed.Load() != 2 {
		t.Fatalf("24h cap: %d", changed.Load())
	}
}

func TestInboxPopupVisibility(t *testing.T)           { testPopupVisibility(t, openDB(t)) }
func TestPostgreSQLInboxPopupVisibility(t *testing.T) { testPopupVisibility(t, openInboxPostgres(t)) }

func testPopupVisibility(t *testing.T, db *gorm.DB) {
	s := basicCampaign()
	s.Presentation = inboxmail.PresentationSpec{PopupEnabled: true, DailyLimit: 1, MaxImpressions: 1}
	c := dispatchCampaign(t, db, 1, s)
	now := time.Now().UTC().Truncate(time.Second)
	expired := now.Add(-time.Hour)
	for id := 1; id <= 40; id++ {
		d := inboxmail.DeliveryEntity{Id: uint64(id), CreatedAt: now, UserId: 1, CampaignId: c.ID, MessageVersionId: c.MessageVersionID, DedupeKey: fmt.Sprintf("key-%d", id)}
		switch id {
		case 1, 2:
		case 3:
			d.IsRead = true
		case 4:
			d.IsArchived = true
		case 5:
			d.ExpiresAt = &expired
		case 6:
			d.SourceType = inboxmail.DeliverySourceTest
		case 7:
			d.PopupState = inboxmail.PopupStateMuted
		case 8:
			d.Status = inboxmail.DeliveryStatusFailed
		default:
			d.PopupCount = 1
		}
		if err := db.Create(&d).Error; err != nil {
			t.Fatal(err)
		}
	}
	candidate := func(at time.Time, want MailID) {
		t.Helper()
		got, err := FindPopup(db, 1, PopupQuery{Session: popupApp}, at)
		if err != nil || got.DeliveryID != want {
			t.Fatalf("candidate %+v want %d: %v", got, want, err)
		}
	}
	candidate(now, 2)
	if _, err := ChangeMail(db, 1, 2, "archive", now); err != nil {
		t.Fatal(err)
	}
	late := PopupAction{Session: popupWeb, DeliveryID: 2, Action: "impression"}
	if d, err := changePopup(db, 1, late, func() time.Time { return now }); err != nil || d.Changed {
		t.Fatalf("stale %+v %v", d, err)
	}
	candidate(now, 1)
	late.DeliveryID = 1
	if d, err := changePopup(db, 1, late, func() time.Time { return now }); err != nil || !d.Changed {
		t.Fatalf("valid %+v %v", d, err)
	}
	if _, err := ChangeMail(db, 1, 2, "unarchive", now); err != nil {
		t.Fatal(err)
	}
	candidate(now.Add(23*time.Hour), 0)
	candidate(now.Add(24*time.Hour), 2)
	if err := db.Model(&inboxmail.CampaignEntity{}).Where("id=?", c.ID).Update("retracted_at", now).Error; err != nil {
		t.Fatal(err)
	}
	candidate(now.Add(24*time.Hour), 0)
	if _, err := ChangePopup(db, 1, late); !errors.Is(err, ErrMailNotFound) {
		t.Fatalf("retracted %v", err)
	}
	var rows []inboxmail.PopupImpressionEntity
	if err := db.Find(&rows).Error; err != nil || len(rows) != 1 || rows[0].SessionHash == popupWeb || rows[0].DeliveryId != 1 {
		t.Fatalf("invalid history: %v", err)
	}
	if err := db.Transaction(func(tx *gorm.DB) error { return inboxmail.AnonymizeUserDataTx(tx, 1) }); err != nil {
		t.Fatal(err)
	}
	var n int64
	if err := db.Model(&inboxmail.PopupImpressionEntity{}).Count(&n).Error; err != nil || n != 0 {
		t.Fatalf("residual history: %d %v", n, err)
	}
}
