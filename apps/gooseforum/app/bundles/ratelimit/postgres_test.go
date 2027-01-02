package ratelimit

import (
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/pgtest"
)

func TestPostgresQuotaSharedAcrossReplicas(t *testing.T) {
	pool, closePool, err := pgtest.Pool()
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		if err := closePool(); err != nil {
			t.Error(err)
		}
	})
	if _, err = pool.Exec(Schema); err != nil {
		t.Fatal(err)
	}
	nodes := [2]*PostgresStore{{Pool: pool}, {Pool: pool}}
	var accepted atomic.Int32
	var blocked atomic.Int32
	var wg sync.WaitGroup
	for i := range 25 {
		wg.Go(func() {
			ok, retry, n := nodes[i%2].Allow("one", 10, time.Minute)
			if ok {
				accepted.Add(1)
			} else if retry > 0 && n > 10 && n <= 25 {
				blocked.Add(1)
			}
		})
	}
	wg.Wait()
	if accepted.Load() != 10 || blocked.Load() != 15 || nodes[1].Count("one") != 25 {
		t.Fatal("quota split across replicas")
	}
	if _, err = pool.Exec("UPDATE shared_request_window SET expires_at=now()"); err != nil {
		t.Fatal(err)
	}
	if nodes[0].Count("one") != 0 || nodes[1].Increment("one", time.Minute) != 1 {
		t.Fatal("expired window persisted")
	}
	nodes[0].Reset("one")
	if nodes[1].Count("one") != 0 {
		t.Fatal("reset not visible")
	}
	if err := pool.Close(); err != nil {
		t.Fatal(err)
	}
	if ok, _, _ := nodes[0].Allow("one", 10, time.Minute); ok {
		t.Fatal("allowed after database loss")
	}
}
