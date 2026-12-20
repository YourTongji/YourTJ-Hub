package economyservice

import (
	"encoding/json"
	"errors"
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
)

func TestModeIsBoundToReadySnapshot(t *testing.T) {
	db := storeForTest(t, false)
	if err := db.AutoMigrate(&rewardevent.Batch{}); err != nil {
		t.Fatal(err)
	}
	t.Setenv("YOURTJ_REWARDS_POLICY", "")
	if err := CheckMode(db); err != nil {
		t.Fatal(err)
	}
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	for _, name := range []string{"CREDIT", "MALL"} {
		t.Setenv("YOURTJ_"+name+"_URL", "http://127.0.0.1:7000")
		t.Setenv("YOURTJ_"+name+"_KEY", strings.Repeat(name, 10))
	}
	if err := CheckMode(db); err == nil {
		t.Fatal("missing cutover")
	}
	batch := rewardevent.Batch{ID: 1, Policy: s.PolicyVersion, Digest: strings.Repeat("a", 64), Version: 1, ActorID: 7, Cutoff: time.Now().UTC()}
	if err := db.Create(&batch).Error; err != nil {
		t.Fatal(err)
	}
	if err := CheckMode(db); err == nil {
		t.Fatal("unreconciled cutover")
	}
	if err := db.Model(&batch).Update("ready", true).Error; err != nil {
		t.Fatal(err)
	}
	if err := CheckMode(db); err != nil {
		t.Fatal(err)
	}
	t.Setenv("YOURTJ_CREDIT_KEY", "bad")
	if err := CheckMode(db); err == nil {
		t.Fatal("unsafe key")
	}
	t.Setenv("YOURTJ_REWARDS_POLICY", "")
	if err := CheckMode(db); err == nil {
		t.Fatal("silent fallback to old ledger")
	}
}

func operatorFixture(t *testing.T) (*Service, time.Time) {
	t.Helper()
	svc, at := settlementFixture(t, false)
	db := svc.DB
	if err := db.AutoMigrate(&rolePermissionRs.Entity{}, &rewardevent.Decision{}, &rewardevent.Batch{}); err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&rewardevent.Batch{ID: 1, Cutoff: at.Add(-time.Hour), Policy: s.PolicyVersion, Ready: true}).Error; err != nil {
		t.Fatal(err)
	}
	return svc, at
}

func allowOperator(t *testing.T, svc *Service) {
	t.Helper()
	db := svc.DB
	if err := db.Model(&users.EntityComplete{}).Where("id = ?", 7).Update("role_id", 2).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&rolePermissionRs.Entity{RoleId: 2, PermissionId: permission.Admin.Id()}).Error; err != nil {
		t.Fatal(err)
	}
}

func TestOperatorCreditReceipts(t *testing.T) {
	svc, _ := operatorFixture(t)
	allowOperator(t, svc)
	ctx := t.Context()
	for _, action := range []string{s.Ticket, s.Adjustment, s.Resolve, s.Reconcile} {
		op := Operation{Actor: 7, User: 7, Action: action, Key: "case-1", Reason: "verified correction"}
		if action == s.Adjustment {
			op.Amount = 27
		}
		result, err := svc.Operate(ctx, op)
		if err != nil {
			t.Fatal(action, err)
		}
		data, err := json.Marshal(result)
		if err != nil {
			t.Fatal(err)
		}
		var fields map[string]any
		if err := json.Unmarshal(data, &fields); err != nil || len(fields) != 2 {
			t.Fatalf("unexpected %s receipt %s, %v", action, data, err)
		}
		if action == s.Reconcile {
			if fields["drift"] != float64(0) || fields["total"] != float64(0) {
				t.Fatal(fields)
			}
		} else if fields["status"] != s.Booked || fields["action"] != action {
			t.Fatal(fields)
		}
	}
	statement, err := svc.Credit(ctx, s.CreditRequest{Action: s.Statement, UserID: 7})
	if err != nil || statement.Balance != 27 {
		t.Fatal(statement, err)
	}
}

func TestVerifiedWikiAndRetraction(t *testing.T) {
	svc, at := operatorFixture(t)
	db, ctx := svc.DB, t.Context()
	spec := Operation{Action: "wiki-confirm", Actor: 7, User: 7, Key: "case-1", Reason: "matched verified contributor", PR: "https://github.com/YourTongji/YourTJ-Wiki/pull/123", At: at}
	if _, err := svc.Operate(ctx, spec); !errors.Is(err, ErrOperator) {
		t.Fatalf("untrusted staff %v", err)
	}
	allowOperator(t, svc)
	for _, bad := range []string{"https://github.com/yourtongji/yourtj-wiki/pull/0123", "https://github.com/YourTongji/YourTJ-Hub/pull/123", spec.PR + "?tab=123", "https://other/YourTongji/YourTJ-Wiki/pull/123"} {
		other := spec
		other.PR = bad
		if _, err := svc.Operate(ctx, other); !errors.Is(err, s.ErrInvalid) {
			t.Fatalf("unsafe PR link %s: %v", bad, err)
		}
	}
	for range 2 {
		if _, err := svc.Operate(ctx, spec); err != nil {
			t.Fatal(err)
		}
	}
	other := spec
	other.Reason = "unrelated request"
	if _, err := svc.Operate(ctx, other); !errors.Is(err, s.ErrConflict) {
		t.Fatal(err)
	}
	other = spec
	other.Key = "case-2"
	other.PR = strings.ToLower(other.PR)
	if _, err := svc.Operate(ctx, other); err != nil {
		t.Fatal(err)
	}
	check := func(want int64) {
		t.Helper()
		if _, err := svc.Drain(ctx, 10); err != nil {
			t.Fatal(err)
		}
		statement, err := svc.Credit(ctx, s.CreditRequest{Action: s.Statement, UserID: 7})
		if err != nil || statement.Balance != want {
			t.Fatal(statement, err)
		}
	}
	check(10)
	spec.Action, spec.Key, spec.Reason = "wiki-withdraw", "case-3", "confirmation withdrawn"
	if _, err := svc.Operate(ctx, spec); err != nil {
		t.Fatal(err)
	}
	check(0)
	var count int64
	if err := db.Model(&rewardevent.Decision{}).Count(&count).Error; err != nil || count != 3 {
		t.Fatal(count, err)
	}
	if err := db.Model(&rewardevent.Fact{}).Count(&count).Error; err != nil || count != 1 {
		t.Fatal(count, err)
	}
}
