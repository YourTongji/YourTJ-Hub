package economyservice

import (
	"encoding/json"
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/decoration"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
)

func TestPrivateWallet(t *testing.T)           { assertWallet(t, false) }
func TestPostgreSQLPrivateWallet(t *testing.T) { assertWallet(t, true) }
func assertWallet(t *testing.T, pg bool) {
	ctx := t.Context()
	svc, at := settlementFixture(t, pg)
	if err := PrepareStyles(svc.DB); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.Credit(ctx, s.CreditRequest{Action: s.Opening, Key: "private-source", UserID: 7, Amount: 600, Reason: "secret-evidence"}); err != nil {
		t.Fatal(err)
	}
	if err := rewardevent.RecordTx(svc.DB, rewardevent.Fact{Kind: s.Topic, UserID: 7, Source: "private-source", OccurredAt: at}, false); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.Drain(ctx, 10); err != nil {
		t.Fatal(err)
	}
	w, err := svc.Wallet(ctx, 7, at)
	if err != nil || w.Level != 1 || w.Experience != 10 || w.TodayXP != 10 || w.NextLevel != 250 || w.Balance != 610 || len(w.Products) != 3 || len(w.Movements) != 2 || w.PlanLimit != 10 {
		t.Fatal(w, err)
	}
	data, err := json.Marshal(w)
	if err != nil {
		t.Fatal(err)
	}
	for _, hidden := range []string{"private-source", "secret-evidence", "userId", "actorId", "requestId", "topicId", "orderKey", "15:55:"} {
		if strings.Contains(string(data), hidden) {
			t.Fatalf("private evidence exposed: %s", hidden)
		}
	}
	if _, err := svc.Purchase(ctx, 7, s.Supporter, "request-008"); err == nil {
		t.Fatal("bought sponsor product")
	}
	if err := svc.DB.Model(&decoration.Definition{}).Where("code=?", s.Advanced).Update("is_enabled", false).Error; err != nil {
		t.Fatal(err)
	}
	if _, err := svc.Purchase(ctx, 7, s.Advanced, "request-009"); err == nil {
		t.Fatal("bought disabled product")
	}
	for _, key := range []string{"request-010", "request-010", "request-011"} {
		if status, err := svc.Purchase(ctx, 7, s.Basic, key); err != nil || status != s.Delivered {
			t.Fatal(status, err)
		}
	}
	w, err = svc.Wallet(ctx, 7, at.Add(time.Hour))
	if err != nil || w.TodayXP != 0 || w.Balance != 510 || !w.Products[0].Owned || w.Products[1].Available || !w.Products[2].GrantOnly {
		t.Fatal(w, err)
	}
	t.Setenv("YOURTJ_REWARDS_PAUSED", "1")
	if _, err := svc.Purchase(ctx, 7, s.Basic, "request-012"); err == nil {
		t.Fatal("purchase during pause")
	}
	// A private level changes immediately, but the public card stays at the
	// previous Shanghai day's close regardless of a backdated occurrence.
	midnight := at.Add(5 * time.Minute)
	entries := []xp.Entry{
		{UserID: 7, Delta: 250, SourceKey: "before", OccurredAt: at.Add(-48 * time.Hour), CreatedAt: midnight.Add(-time.Microsecond).In(time.FixedZone("CST", 8*3600))},
		{UserID: 7, Delta: 1750, SourceKey: "after", OccurredAt: at.Add(-48 * time.Hour), CreatedAt: midnight.In(time.FixedZone("EST", -5*3600))},
	}
	if err := svc.DB.Create(&entries).Error; err != nil {
		t.Fatal(err)
	}
	for days, want := range []xpservice.Level{1, 2, 3} {
		level, err := xpservice.NewWithPolicy(svc.DB, svc.Security).PublicLevel(ctx, 7, at.AddDate(0, 0, days))
		if err != nil || level != want {
			t.Fatalf("day %d: public level %d, want %d, err %v", days, level, want, err)
		}
	}
}
