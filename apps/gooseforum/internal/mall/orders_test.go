package mall

import (
	"errors"
	"fmt"
	"sync"
	"testing"

	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlementtest"
	"github.com/glebarez/sqlite"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

func TestOrderLifecycle(t *testing.T) {
	db, err := gorm.Open(sqlite.Open(":memory:"), &gorm.Config{Logger: logger.Default.LogMode(logger.Silent)})
	if err != nil {
		t.Fatal(err)
	}
	raw, _ := db.DB()
	raw.SetMaxOpenConns(1)
	t.Cleanup(func() {
		if err := raw.Close(); err != nil {
			t.Error(err)
		}
	})
	if err := Migrate(db); err != nil {
		t.Fatal(err)
	}
	m := New(db)
	call := func(r s.MallRequest, want string) *s.Order {
		t.Helper()
		out, err := m.Do(t.Context(), r)
		if err != nil || out.Order == nil || out.Order.Status != want {
			t.Fatal(r.Action, out, err)
		}
		return out.Order
	}
	catalog, err := m.Do(t.Context(), s.MallRequest{Action: s.Catalog, UserID: 42})
	if err != nil || len(catalog.Products) != 3 || catalog.Products[0].Price != 100 || catalog.Products[1].Price != 500 || !catalog.Products[2].GrantOnly {
		t.Fatal(catalog, err)
	}
	buy := s.MallRequest{UserID: 42, Key: "buy-one", Action: s.Begin, SKU: s.Basic}
	first := call(buy, s.Awaiting)
	duplicate := buy
	duplicate.Key = "buy-again"
	if call(duplicate, s.Awaiting).ID != first.ID {
		t.Fatal("two outstanding orders")
	}
	moved := s.MallRequest{UserID: 42, Key: first.Key, Action: s.Deliver}
	if _, err := m.Do(t.Context(), moved); !errors.Is(err, s.ErrConflict) {
		t.Fatal("unpaid grant", err)
	}
	moved.Action = s.Capture
	call(moved, s.Paid)
	call(moved, s.Paid)
	moved.Action = s.Deliver
	call(moved, s.Delivered)
	if call(buy, s.Delivered).ID != first.ID {
		t.Fatal("duplicate charge")
	}
	moved.Action = s.RequestRefund
	if _, err := m.Do(t.Context(), moved); !errors.Is(err, s.ErrInvalid) {
		t.Fatal("anonymous refund", err)
	}
	moved.ActorID = 7
	moved.Reason = "case 37"
	call(moved, s.Revoking)
	moved.Action = s.Revoke
	call(moved, s.Refunding)
	moved.Action = s.FinishRefund
	call(moved, s.Refunded)
	call(duplicate, s.Refunded)
	newOrder := buy
	newOrder.Key = "new-request"
	if call(newOrder, s.Awaiting).ID == first.ID {
		t.Fatal("new order reused refund")
	}
	buy.SKU = s.Advanced
	if _, err := m.Do(t.Context(), buy); !errors.Is(err, s.ErrConflict) {
		t.Fatal("receipt mismatch accepted", err)
	}
	sponsor := s.MallRequest{UserID: 42, Key: "audit:3", Action: s.Begin, SKU: s.Supporter}
	if _, err := m.Do(t.Context(), sponsor); !errors.Is(err, s.ErrInvalid) {
		t.Fatal("sold donation-only style")
	}
	sponsor.Action = s.Grant
	sponsor.ActorID = 8
	sponsor.Reason = "confirmed receipt reference 5"
	if o := call(sponsor, s.Paid); o.Price != 0 {
		t.Fatal("grant charged")
	}
}

func TestPostgreSQLConcurrentOrders(t *testing.T) {
	db := settlementtest.Postgres(t)
	if err := Migrate(db); err != nil {
		t.Fatal(err)
	}
	m := New(db)
	var wg sync.WaitGroup
	for i := range 40 {
		wg.Go(func() {
			_, err := m.Do(t.Context(), s.MallRequest{Action: s.Begin, SKU: s.Advanced, UserID: 5, Key: fmt.Sprintf("retry-%d", i)})
			if err != nil {
				t.Error(err)
			}
		})
	}
	wg.Wait()
	result, err := m.Do(t.Context(), s.MallRequest{Action: s.ListPending})
	if err != nil || len(result.Orders) != 1 || result.Orders[0].Price != 500 {
		t.Fatal(err, result)
	}
}
