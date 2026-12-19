package credit

import (
	"context"
	"errors"
	"fmt"
	"testing"
	"time"

	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"github.com/glebarez/sqlite"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

func localLedger(t *testing.T) *Ledger {
	t.Helper()
	db, err := gorm.Open(sqlite.Open(":memory:"), &gorm.Config{Logger: logger.Default.LogMode(logger.Silent)})
	if err != nil {
		t.Fatal(err)
	}
	raw, err := db.DB()
	if err != nil {
		t.Fatal(err)
	}
	raw.SetMaxOpenConns(1)
	t.Cleanup(func() {
		if err := raw.Close(); err != nil {
			t.Error(err)
		}
	})
	if err := Migrate(db); err != nil {
		t.Fatal(err)
	}
	return New(db)
}

func issue(uid uint64, key, kind string) s.CreditRequest {
	return s.CreditRequest{Action: s.Reward, Key: key, UserID: uid, Kind: kind, OccurredAt: time.Date(2026, 12, 14, 15, 59, 0, 0, time.UTC)}
}

func run(t *testing.T, l *Ledger, r s.CreditRequest) s.CreditResult {
	t.Helper()
	out, err := l.Do(context.Background(), r)
	if err != nil {
		t.Fatalf("%s %s: %v", r.Action, r.Key, err)
	}
	return out
}

func wallet(t *testing.T, l *Ledger, id uint64) int64 {
	return run(t, l, s.CreditRequest{Action: s.Statement, UserID: id}).Balance
}

func TestDoubleEntryIdempotencyAndReversal(t *testing.T) {
	l := localLedger(t)
	signup := issue(7, "join:7", s.Registration)
	run(t, l, signup)
	run(t, l, signup)
	wrong := signup
	wrong.UserID = 8
	if _, err := l.Do(t.Context(), wrong); !errors.Is(err, s.ErrConflict) {
		t.Fatal(err)
	}
	buy := s.CreditRequest{Action: s.Purchase, Key: "order:42", UserID: 7, Amount: 100}
	if run(t, l, buy).Status != s.Booked {
		t.Fatal("not paid")
	}
	run(t, l, buy)
	if wallet(t, l, 7) != 0 {
		t.Fatal("duplicate debit")
	}
	buy.Key = "order:43"
	if run(t, l, buy).Status != s.Declined {
		t.Fatal("overdraft")
	}
	cancel := s.CreditRequest{Action: s.Withdraw, UserID: 7, Key: signup.Key, Kind: signup.Kind}
	run(t, l, cancel)
	run(t, l, cancel)
	run(t, l, signup)
	if wallet(t, l, 7) != -100 {
		t.Fatal("reversal must allow debt and retain tombstone")
	}
	refund := s.CreditRequest{Action: s.Refund, UserID: 7, Key: "order:42", ActorID: 4, Reason: "return"}
	run(t, l, refund)
	run(t, l, refund)
	if wallet(t, l, 7) != 0 {
		t.Fatal("duplicate refund")
	}
	if run(t, l, buy).Status != s.Declined {
		t.Fatal("declined order changed")
	}
	if result := run(t, l, s.CreditRequest{Action: s.Reconcile}); result.Drift != 0 || result.Total != 0 {
		t.Fatal(result)
	}
}

func TestCreditQuotaUsesEventDayAndTombstones(t *testing.T) {
	l := localLedger(t)
	for i := 0; i < 7; i++ {
		r := issue(7, fmt.Sprintf("reply:%d", i), s.Reply)
		got := run(t, l, r)
		if (i < 5) != (got.Status == s.Booked) {
			t.Fatal(i, got)
		}
	}
	run(t, l, s.CreditRequest{Action: s.Withdraw, Key: "reply:0", Kind: s.Reply, UserID: 7})
	if run(t, l, issue(7, "reply:8", s.Reply)).Status != s.Limited {
		t.Fatal("quota reopened")
	}
	tomorrow := issue(7, "reply:9", s.Reply)
	tomorrow.OccurredAt = tomorrow.OccurredAt.Add(time.Minute)
	run(t, l, tomorrow)
	run(t, l, s.CreditRequest{Action: s.Withdraw, Key: "topic:4", Kind: s.Topic, UserID: 7})
	if run(t, l, issue(7, "topic:4", s.Topic)).Status != s.Cancelled {
		t.Fatal("late delivery credited withdrawn topic")
	}
	if wallet(t, l, 7) != 10 {
		t.Fatal(wallet(t, l, 7))
	}
}

func TestOpeningCompensationAndHeat(t *testing.T) {
	l := localLedger(t)
	for _, v := range []struct {
		id                  uint64
		old, prestige, want int64
	}{{1, 180, 150, 180}, {2, -70, 0, 0}, {3, 12, 43, 43}} {
		r := s.CreditRequest{Action: s.Opening, UserID: v.id, Key: fmt.Sprint(v.id), Amount: v.old, Prestige: v.prestige, Reason: "snapshot-1"}
		run(t, l, r)
		run(t, l, r)
		if wallet(t, l, v.id) != v.want {
			t.Fatal(v)
		}
		if run(t, l, issue(v.id, fmt.Sprintf("join:%d", v.id), s.Registration)).Status == s.Booked {
			t.Fatal("migration user got signup bonus")
		}
	}
	heat := s.CreditRequest{Action: s.Heat, Key: "heat:1", UserID: 1, AuthorID: 2, Amount: 50}
	run(t, l, heat)
	run(t, l, heat)
	if wallet(t, l, 1) != 130 || wallet(t, l, 2) != 5 {
		t.Fatal("share not funded by price")
	}
	for uid, delta := range map[uint64]int64{1: -50, 2: 5} {
		report := run(t, l, s.CreditRequest{Action: s.Audit, ActorID: 5, UserID: uid})
		if len(report.Records) == 0 || report.Records[0].Action != s.Heat || report.Records[0].UserID != uid || report.Records[0].Delta != delta || report.Records[0].Kind != s.Heat {
			t.Fatalf("heat missing in account %d audit: %+v", uid, report.Records)
		}
	}
	run(t, l, s.CreditRequest{Action: s.Refund, Kind: s.Heat, Key: heat.Key, UserID: 1, Reason: "boost unavailable"})
	reversed := run(t, l, s.CreditRequest{Action: s.Audit, UserID: 2, ActorID: 5})
	if len(reversed.Records) < 2 || reversed.Records[0].Action != s.Refund || reversed.Records[0].Delta != -5 || reversed.Records[1].Delta != 5 {
		t.Fatal(reversed)
	}
	prior := run(t, l, s.CreditRequest{Action: s.Audit, UserID: 2, ActorID: 5, Before: reversed.Records[0].ID})
	if len(prior.Records) == 0 || prior.Records[0].ID != reversed.Records[1].ID {
		t.Fatal(prior)
	}
	heat.Amount = 51
	heat.Key = "heat:2"
	if _, err := l.Do(t.Context(), heat); !errors.Is(err, s.ErrInvalid) {
		t.Fatal(err)
	}
	if r := run(t, l, s.CreditRequest{Action: s.Reconcile}); r.Drift != 0 || r.Total != 0 {
		t.Fatal(r)
	}
}

func TestLedgerRollbackAuditAndDrift(t *testing.T) {
	l := localLedger(t)
	if err := l.db.Exec("CREATE TRIGGER outage BEFORE INSERT ON credit_postings WHEN NEW.user_id = 0 BEGIN SELECT RAISE(ABORT, 'outage'); END").Error; err != nil {
		t.Fatal(err)
	}
	r := s.CreditRequest{Action: s.Adjustment, UserID: 3, Key: "fix", Amount: 32, ActorID: 5, Reason: "verified support case"}
	if _, err := l.Do(t.Context(), r); err == nil {
		t.Fatal("partial entry allowed")
	}
	if wallet(t, l, 3) != 0 {
		t.Fatal("unbalanced posting survived rollback")
	}
	if err := l.db.Exec("DROP TRIGGER outage").Error; err != nil {
		t.Fatal(err)
	}
	run(t, l, r)
	run(t, l, r)
	if err := l.db.Exec("DELETE FROM credit_postings").Error; err == nil {
		t.Fatal("history removed")
	}
	r.Action = s.Ticket
	r.Key = "case1"
	r.Amount = 0
	run(t, l, r)
	r.Action = s.Resolve
	run(t, l, r)
	report := run(t, l, s.CreditRequest{Action: s.Audit, ActorID: 5, UserID: 3})
	if len(report.Records) != 3 || report.Records[0].ActorID != 5 || report.Records[0].Reason != r.Reason {
		t.Fatal(report)
	}
	if err := l.db.Exec("UPDATE credit_accounts SET balance=balance+1 WHERE user_id = 3").Error; err != nil {
		t.Fatal(err)
	}
	if r := run(t, l, s.CreditRequest{Action: s.Reconcile}); r.Drift != 1 || r.Total != 1 {
		t.Fatal(r)
	}
}
