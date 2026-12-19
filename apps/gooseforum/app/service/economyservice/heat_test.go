package economyservice

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
)

func TestHeatUsesPriceAndPublicState(t *testing.T)           { assertHeat(t, false) }
func TestPostgreSQLHeatUsesPriceAndPublicState(t *testing.T) { assertHeat(t, true) }

func assertHeat(t *testing.T, pg bool) {
	svc := stores(t, pg)
	ctx := t.Context()
	db := svc.DB
	if err := db.AutoMigrate(&rewardevent.Boost{}, &topics.Entity{}, &posts.Entity{}); err != nil {
		t.Fatal(err)
	}
	for _, v := range []any{
		&users.EntityComplete{Id: 3, Username: "owner", Email: "owner@example.test"},
		&topics.Entity{Id: 101, Title: "Test", UserId: 3, FirstPostId: 102, Status: 1, PersonaUID: "anonymous"},
		&posts.Entity{Id: 102, UserId: 3, TopicId: 101, PostNo: 1},
	} {
		if err := db.Create(v).Error; err != nil {
			t.Fatal(err)
		}
	}
	if _, err := svc.Credit(ctx, s.CreditRequest{Action: s.Opening, Key: "credit7", Reason: "snapshot", UserID: 7, Amount: 100}); err != nil {
		t.Fatal(err)
	}
	for range 2 {
		if status, err := svc.Heat(ctx, 7, 101, 50, "heat-a"); err != nil || status != s.Booked {
			t.Fatal(status, err)
		}
	}
	items, err := Spotlight(db, time.Now())
	if err != nil || len(items) != 1 || items[0].ID != 101 {
		t.Fatal(items, err)
	}
	var placement rewardevent.Boost
	if err := db.Take(&placement).Error; err != nil {
		t.Fatal(err)
	}
	before := placement.ExpiresAt.Add(-time.Second).In(time.FixedZone("CST", 8*3600))
	if items, err = Spotlight(db, before); err != nil || len(items) != 1 {
		t.Fatal("promotion ended before expiry", items, err)
	}
	atExpiry := placement.ExpiresAt.In(time.FixedZone("EST", -5*3600))
	if items, err = Spotlight(db, atExpiry); err != nil || len(items) != 0 {
		t.Fatal("promotion still visible at expiry", items, err)
	}
	if items, err = Spotlight(db, time.Now().Add(25*time.Hour)); err != nil || len(items) > 0 {
		t.Fatal("expired", items, err)
	}
	// A withdrawal after the charge but before publication of the boost must
	// refund the payer and undo the split even after a lost acknowledgement.
	credit := svc.Credit
	svc.Credit = func(c context.Context, r s.CreditRequest) (s.CreditResult, error) {
		result, err := credit(c, r)
		if err == nil && r.Action == s.Heat {
			if err := db.Model(&topics.Entity{}).Where("id = ?", 101).UpdateColumn("process_status", topics.ProcessStatusBlocked).Error; err != nil {
				t.Fatal(err)
			}
			return result, errors.New("response lost")
		}
		return result, err
	}
	if _, err := svc.Heat(ctx, 7, 101, 50, "heat-b"); err == nil {
		t.Fatal("timeout ignored")
	}
	svc.Credit = credit
	if err := svc.RecoverHeat(ctx); err != nil {
		t.Fatal(err)
	}
	if items, err = Spotlight(db, time.Now()); err != nil || len(items) != 0 {
		t.Fatal("blocked topic promoted")
	}
	for uid, want := range map[uint64]int64{7: 50, 3: 5} {
		result, err := credit(ctx, s.CreditRequest{Action: s.Statement, UserID: uid})
		if err != nil || result.Balance != want {
			t.Fatal(result, err)
		}
	}
}
