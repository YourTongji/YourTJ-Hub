package economyservice

import (
	"context"
	"errors"
	"fmt"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
)

func settlementFixture(t *testing.T, pg bool) (*Service, time.Time) {
	t.Helper()
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	svc := stores(t, pg)
	if err := svc.DB.AutoMigrate(append(xp.Models(), &rewardevent.Fact{}, &rewardevent.Activity{})...); err != nil {
		t.Fatal(err)
	}
	if err := xpservice.EnsureInitialRules(t.Context(), svc.DB); err != nil {
		t.Fatal(err)
	}
	at := time.Date(2026, 12, 14, 15, 55, 0, 0, time.UTC)
	if _, err := svc.publishPolicy(t.Context(), 7, at.Add(-24*time.Hour)); err != nil {
		t.Fatal(err)
	}
	return svc, at
}

func TestEventSettlement(t *testing.T)           { assertEvents(t, false) }
func TestPostgreSQLEventSettlement(t *testing.T) { assertEvents(t, true) }

func assertEvents(t *testing.T, pg bool) {
	svc, at := settlementFixture(t, pg)
	ctx := t.Context()
	put := func(kind, id string, when time.Time, void bool) {
		t.Helper()
		err := svc.DB.Transaction(func(tx *gorm.DB) error {
			return rewardevent.RecordTx(tx, rewardevent.Fact{Kind: kind, Source: id, UserID: 7, OccurredAt: when}, void)
		})
		if err != nil {
			t.Fatal(err)
		}
	}
	// Duplicate and out-of-order events, first reply/like/bookmark share one XP slot.
	for _, e := range []struct{ kind, key string }{{s.Like, "like7"}, {s.Bookmark, "fav7"}, {s.Reply, "r7"}, {s.Topic, "t7"}, {s.Topic, "t8"}, {s.Topic, "t9"}, {s.Course, "c7"}, {s.Wiki, "wiki7"}, {s.Report, "report7"}, {s.CheckIn, "check7"}} {
		put(e.kind, e.key, at, false)
		put(e.kind, e.key, at, false)
	}
	put(s.Topic, "deleted", at, true)
	put(s.Topic, "deleted", at, false)
	if _, err := xpservice.NewWithPolicy(svc.DB, svc.Security).ApplyReward(ctx, xpservice.AwardRequest{UserID: 7, OccurredAt: at, RuleKey: xpservice.DailyBaseRuleKey, SourceKey: "base"}); err != nil {
		t.Fatal(err)
	}
	check := func(experience, credit int64) {
		t.Helper()
		if _, err := svc.Drain(ctx, 100); err != nil {
			t.Fatal(err)
		}
		cur, err := xpservice.NewWithPolicy(svc.DB, svc.Security).CurrentBalance(ctx, 7)
		if err != nil || cur != experience {
			t.Fatalf("XP=%d want %d err %v", cur, experience, err)
		}
		out, err := svc.Credit(ctx, s.CreditRequest{UserID: 7, Action: s.Statement})
		if err != nil || out.Balance != credit {
			t.Fatalf("credit=%d want %d err %v", out.Balance, credit, err)
		}
	}
	check(65, 44)
	put(s.Topic, "t7", at, true)
	put(s.Topic, "t7", at, false)
	put(s.Topic, "another", at, false)
	check(55, 34)
	put(s.Topic, "new-day", at.Add(5*time.Minute), false)
	check(65, 44)
	check(65, 44)
	if err := svc.DB.Model(&users.EntityComplete{}).Where("id = ?", 7).Update("actor_type", users.ActorTypeBot).Error; err != nil {
		t.Fatal(err)
	}
	put(s.Course, "bot", at.Add(24*time.Hour), false)
	check(65, 44)
	// Even a subsequent eligibility change must not stop a legitimate reversal.
	put(s.Course, "c7", at, true)
	check(50, 39)
}

func TestWorkerRetryAndActiveTime(t *testing.T) {
	svc, at := settlementFixture(t, false)
	ctx := t.Context()
	for _, seconds := range []int{0, 0, 1, 15, 30, 45, 60, 75} {
		if done, err := svc.Heartbeat(ctx, 7, at.Add(time.Duration(seconds)*time.Second)); err != nil || done != (seconds >= 60) {
			t.Fatal(done, seconds, err)
		}
	}
	var n int64
	svc.DB.Model(&rewardevent.Fact{}).Count(&n)
	if n != 1 {
		t.Fatal("duplicate checkin", n)
	}
	original := svc.Credit
	svc.Credit = func(ctx context.Context, r s.CreditRequest) (s.CreditResult, error) {
		if _, err := original(ctx, r); err != nil {
			t.Fatal(err)
		}
		return s.CreditResult{}, errors.New("receipt unavailable")
	}
	if _, err := svc.Drain(ctx, 10); err == nil {
		t.Fatal("failed payment not signalled")
	}
	svc.Credit = original
	if err := svc.Replay(ctx, "check_in:"+fmt.Sprintf("7:%s", s.ShanghaiDay(at))); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.Drain(ctx, 10); err != nil {
		t.Fatal(err)
	}
	balance, err := xpservice.NewWithPolicy(svc.DB, svc.Security).CurrentBalance(ctx, 7)
	if err != nil || balance != 10 {
		t.Fatal(balance, err)
	}
	got, err := svc.Credit(ctx, s.CreditRequest{UserID: 7, Action: s.Statement})
	if err != nil || got.Balance != 2 {
		t.Fatal(got, err)
	}
}

func TestRegistrationWaitsForActivation(t *testing.T)           { assertActivation(t, false) }
func TestPostgreSQLRegistrationWaitsForActivation(t *testing.T) { assertActivation(t, true) }
func assertActivation(t *testing.T, pg bool) {
	svc, at := settlementFixture(t, pg)
	ctx := t.Context()
	svc.Security.EnableEmailVerification = true
	db := svc.DB
	activate := func(n int) {
		t.Helper()
		if err := db.Model(&users.EntityComplete{}).Where("id=?", 7).Update("is_activated", n).Error; err != nil {
			t.Fatal(err)
		}
	}
	activate(0)
	issue := func() {
		t.Helper()
		if err := rewardevent.RecordTx(db, rewardevent.Fact{Kind: s.Registration, UserID: 7, Source: "7", OccurredAt: at}, false); err != nil {
			t.Fatal(err)
		}
	}
	check := func(want int64) {
		t.Helper()
		if _, err := svc.Drain(ctx, 5); err != nil {
			t.Fatal(err)
		}
		r, err := svc.Credit(ctx, s.CreditRequest{UserID: 7, Action: s.Statement})
		if err != nil || r.Balance != want {
			t.Fatalf("balance=%d, want %d: %v", r.Balance, want, err)
		}
	}
	issue()
	check(0)
	check(0)
	activate(1)
	check(100)
	issue()
	check(100)
}
