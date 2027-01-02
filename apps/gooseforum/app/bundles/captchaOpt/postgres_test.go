package captchaOpt

import (
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/pgtest"
	"sync"
	"sync/atomic"
	"testing"
)

func TestPostgresChallengeConsumedOnce(t *testing.T) {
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
	previous := backend.Swap(pool)
	t.Cleanup(func() { backend.Store(previous) })
	if err = customCaptchaStore.Set("test-key", "123456"); err != nil {
		t.Fatal(err)
	}
	if !SubmittedTooFast("test-key", 60) {
		t.Fatal("issued time not shared")
	}
	var passed atomic.Int32
	var group sync.WaitGroup
	for range 10 {
		group.Go(func() {
			if VerifyCaptcha("test-key", "123456") {
				passed.Add(1)
			}
		})
	}
	group.Wait()
	if passed.Load() != 1 || VerifyCaptcha("test-key", "123456") {
		t.Fatal("captcha replay")
	}
	if err = customCaptchaStore.Set("old", "987654"); err != nil {
		t.Fatal(err)
	}
	if _, err = pool.Exec("UPDATE shared_captcha SET expires_at=now()"); err != nil {
		t.Fatal(err)
	}
	if VerifyCaptcha("old", "987654") {
		t.Fatal("accepted expired challenge")
	}
}
