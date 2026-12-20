package job

import (
	"context"
	"log/slog"
	"sync"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/economyservice"
)

// Independent schedules prevent a stalled Mall from blocking XP and Credit.
// Duplicate attempts across replicas are protected by durable owner receipts.
func registerRewards() {
	if !economyconfig.Enabled() {
		return
	}
	for _, job := range []struct {
		name, spec string
		timeout    time.Duration
	}{
		{"drain", "* * * * *", 50 * time.Second},
		{"orders", "* * * * *", 50 * time.Second},
		{"heat", "* * * * *", 50 * time.Second},
		{"daily", "5 * * * *", 45 * time.Minute},
		{"reconcile", "37 * * * *", 10 * time.Minute},
	} {
		if economyconfig.Paused() && job.name != "reconcile" {
			continue
		}
		var running sync.Mutex
		_, err := scheduler.AddFunc(job.spec, upCmd(func() {
			if !running.TryLock() {
				return
			}
			defer running.Unlock()
			ctx, cancel := context.WithTimeout(context.Background(), job.timeout)
			defer cancel()
			svc, err := economyservice.New(dbconnect.ConnectContext(ctx))
			if err == nil {
				err = svc.Run(ctx, job.name)
			}
			if err != nil {
				slog.Error("rewards task failed", "task", job.name, "err", err)
			}
		}))
		if err != nil {
			slog.Error("rewards schedule failed", "task", job.name, "err", err)
		}
	}
}
