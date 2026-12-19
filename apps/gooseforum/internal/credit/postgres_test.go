package credit

import (
	"fmt"
	"sync"
	"testing"

	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlementtest"
)

func TestPostgreSQLConcurrentPayments(t *testing.T) {
	db := settlementtest.Postgres(t)
	for range 2 {
		if err := Migrate(db); err != nil {
			t.Fatal(err)
		}
	}
	l := New(db)
	run(t, l, issue(42, "register:42", s.Registration))
	var wg sync.WaitGroup
	for i := range 64 {
		wg.Go(func() {
			_, err := l.Do(t.Context(), s.CreditRequest{Action: s.Purchase, Key: fmt.Sprintf("item:%d", i%32), UserID: 42, Amount: 10})
			if err != nil {
				t.Error(err)
			}
		})
	}
	wg.Wait()
	var n int64
	if err := db.Model(&journal{}).Where("action = ? AND status = ?", s.Purchase, s.Booked).Count(&n).Error; err != nil || n != 10 || wallet(t, l, 42) != 0 {
		t.Fatal(err, n)
	}
	if r := run(t, l, s.CreditRequest{Action: s.Reconcile}); r.Total != 0 || r.Drift != 0 {
		t.Fatal(r)
	}
	if err := db.Exec("INSERT INTO credit_postings (journal_id,user_id,delta) VALUES (1,650,1)").Error; err == nil {
		t.Fatal("unbalanced entry accepted")
	}
	if err := db.Exec("UPDATE credit_journals SET status='void'").Error; err == nil {
		t.Fatal("ledger mutable")
	}
}
