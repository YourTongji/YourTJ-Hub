package console

import (
	"context"
	"crypto/rand"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	jitter "math/rand/v2"
	"os"
	"os/signal"
	"sync"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/jwtopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/console/job"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/oauthservice"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/captchaOpt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/logincrypto"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/closer"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/preferences"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/ratelimit"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/signalwatch"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/cacheconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/academyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agentwebhookservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/courseservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pkservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/realtimeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/wikiservice"
	"github.com/jackc/pgx/v5"
	"github.com/spf13/cobra"
)

var cmdWorker = &cobra.Command{Use: "worker", Short: "Run durable tasks and scheduled jobs without an HTTP listener", Args: cobra.NoArgs, RunE: runWorker}

func dedicated(ctx context.Context) (*pgx.Conn, error) {
	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	url := preferences.GetString("db.default.url", "")
	if url == "" {
		return nil, errors.New("missing database configuration")
	}
	conn, err := pgx.Connect(ctx, url)
	if err != nil {
		return nil, errors.New("cannot establish dedicated PostgreSQL session")
	}
	return conn, nil
}

// Only the process that holds this session may start periodic producers.
// Queue consumers still claim individual rows via their existing fenced leases.
func workerLease(ctx context.Context) (*pgx.Conn, error) {
	c, err := dedicated(ctx)
	if err != nil {
		return nil, err
	}
	timeout, done := context.WithTimeout(ctx, 3*time.Second)
	defer done()
	var acquired bool
	if err = c.QueryRow(timeout, "SELECT pg_try_advisory_lock(17980444)").Scan(&acquired); err != nil || !acquired {
		closeSession(c)
		return nil, errors.New("unable to acquire exclusive worker lease")
	}
	closer.RegisterPriorityContext(closer.PriorityDatabase, c.Close)
	return c, nil
}

func runWorker(cmd *cobra.Command, _ []string) error {
	if reason := jwtopt.SigningKeyProblem(); reason != "" {
		return fmt.Errorf("worker signing key: %s", reason)
	}
	if !preferences.GetBool("runtime.sharedState", true) {
		return errors.New("worker requires runtime.sharedState")
	}
	quit := make(chan os.Signal, 1)
	signalwatch.ListenSignal(quit)
	defer signal.Stop(quit)
	lease, err := workerLease(cmd.Context())
	if err != nil {
		return err
	}
	if err = startCoordination(true); err != nil {
		return err
	}
	agentwebhookservice.Register()
	startWorkers()
	slog.Info("background worker ready")
	return supervise(lease, quit)
}

func supervise(lease *pgx.Conn, quit <-chan os.Signal) error {
	poll := time.NewTicker(2 * time.Second)
	defer poll.Stop()
	for {
		select {
		case <-quit:
			return nil
		case <-poll.C:
			ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
			err := lease.Ping(ctx)
			cancel()
			if err != nil {
				return errors.New("worker lost its PostgreSQL session")
			}
		}
	}
}

type relayHint struct {
	Source string
	User   uint64
	Event  realtimeservice.Event
}

func startCoordination(worker bool) error {
	role := preferences.GetString("runtime.role", "all")
	if role != "web" && role != "all" {
		return fmt.Errorf("unknown runtime.role %q", role)
	}
	db := dbconnect.Connect()
	shared := preferences.GetBool("runtime.sharedState", worker || role == "web")
	if (worker || role == "web") && !shared {
		return errors.New("web replicas require runtime.sharedState")
	}
	cacheconfig.SetSharedState(shared)
	if shared {
		pool, err := db.DB()
		if err != nil {
			return err
		}
		ratelimit.UsePostgres(pool)
		if !worker {
			if err := logincrypto.LoadKey(preferences.GetString("runtime.loginKeyFile", "")); err != nil {
				return err
			}
			captchaOpt.UsePostgres(pool)
		}
	}
	ctx, cancel := context.WithCancel(context.Background())
	ready := !worker && preferences.GetBool("academy.enabled", true)
	if ready {
		if err := academyservice.Default.Rebuild(ctx, db); err != nil {
			cancel()
			return fmt.Errorf("warm course search: %w", err)
		}
		if err := academyservice.Default.CatchUp(ctx, db); err != nil {
			cancel()
			return err
		}
	}
	source := rand.Text()
	var wg sync.WaitGroup
	if shared {
		hints := make(chan string, 1024)
		wg.Go(func() { relayChanges(ctx, hints) })
		realtimeservice.DefaultHub.SetRelay(func(uid uint64, e realtimeservice.Event) {
			payload, err := json.Marshal(relayHint{source, uid, e})
			if err != nil {
				return
			}
			select {
			case <-ctx.Done():
			case hints <- string(payload):
			}
		})
	}
	done := make(chan struct{})
	closer.RegisterPriorityContext(closer.PriorityCache, func(shutdown context.Context) error {
		cancel()
		realtimeservice.DefaultHub.SetRelay(nil)
		select {
		case <-done:
			return nil
		case <-shutdown.Done():
			return shutdown.Err()
		}
	})
	go func() {
		defer close(done)
		watchChanges(ctx, source, shared, ready, worker)
		wg.Wait()
	}()
	return nil
}

func clearSharedCache(cache string, worker bool) {
	switch cache {
	case "topics":
		hotdataserve.ClearTopicListCache()
	case "category":
		hotdataserve.ClearCategoryCache()
	case "wiki":
		wikiservice.InvalidateTreeCache()
	default:
		hotdataserve.ClearSettings()
		hotdataserve.ClearAiModerationConfigCache()
		job.RefreshPkSyncCron()
		if !worker {
			oauthservice.RefreshOAuthProviders()
		}
	}
}

func watchChanges(ctx context.Context, source string, shared, ready, worker bool) {
	wake := make(chan struct{}, 1)
	if ready {
		done := make(chan struct{})
		defer func() { <-done }()
		go func() {
			defer close(done)
			previous := academyservice.Default.Version()
			poll := time.NewTicker(5 * time.Second)
			defer poll.Stop()
			for {
				select {
				case <-ctx.Done():
					return
				case <-poll.C:
				case <-wake:
				}
				if err := academyservice.Default.CatchUp(ctx, dbconnect.Connect()); err != nil && ctx.Err() == nil {
					slog.Warn("course index refresh failed")
				}
				if now := academyservice.Default.Version(); now != previous {
					pkservice.InvalidateCatalogCache()
					courseservice.InvalidateCatalogFacetsCache()
					courseservice.InvalidateAllCourseDetailCache()
					previous = now
				}
			}
		}()
	}
	for ctx.Err() == nil {
		c, err := dedicated(ctx)
		if err == nil {
			_, err = c.Exec(ctx, "LISTEN academy_changed; LISTEN forum_settings_changed; LISTEN forum_hint")
			if err == nil {
				clearSharedCache("settings", worker)
				if shared {
					clearSharedCache("topics", worker)
					clearSharedCache("category", worker)
					clearSharedCache("wiki", worker)
					realtimeservice.DefaultHub.Disconnect()
				}
			}
			for err == nil && ctx.Err() == nil {
				wait, stop := context.WithTimeout(ctx, 20*time.Second)
				hint, e := c.WaitForNotification(wait)
				timedOut := errors.Is(wait.Err(), context.DeadlineExceeded)
				stop()
				if e != nil && timedOut {
					ping, finish := context.WithTimeout(ctx, 3*time.Second)
					e = c.Ping(ping)
					finish()
					if e == nil {
						continue
					}
				}
				if e != nil {
					break
				}
				switch hint.Channel {
				case "academy_changed":
					select {
					case wake <- struct{}{}:
					default:
					}
				case "forum_settings_changed":
					if shared || hint.Payload == "" || hint.Payload == "settings" {
						clearSharedCache(hint.Payload, worker)
					}
				case "forum_hint":
					var payload relayHint
					if shared && json.Unmarshal([]byte(hint.Payload), &payload) == nil && payload.Source != source {
						realtimeservice.DefaultHub.Deliver(payload.User, payload.Event)
					}
				}
			}
			closeSession(c)
		}
		if shared {
			realtimeservice.DefaultHub.Disconnect()
		}
		select {
		case <-ctx.Done():
			return
		case <-time.After(time.Second + time.Duration(jitter.IntN(1000))*time.Millisecond):
		}
	}
}

func closeSession(c *pgx.Conn) {
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	_ = c.Close(ctx)
}

func relayChanges(ctx context.Context, hints <-chan string) {
	for {
		select {
		case <-ctx.Done():
			return
		case first := <-hints:
			batch := []string{first}
			for len(batch) < 128 && len(hints) > 0 {
				batch = append(batch, <-hints)
			}
			work, stop := context.WithTimeout(ctx, time.Second)
			raw, err := json.Marshal(batch)
			if err == nil {
				err = dbconnect.ConnectContext(work).Exec("SELECT pg_notify('forum_hint',value) FROM jsonb_array_elements_text(?::jsonb)", string(raw)).Error
			}
			stop()
			if err != nil && ctx.Err() == nil {
				slog.Warn("realtime invalidation unavailable")
			}
		}
	}
}

// Only the lease owner reaps expired state. Each transaction commits a
// bounded batch, allowing the next tick to resume even after a timeout.
func startSharedCleanup() {
	ctx, stop := context.WithCancel(context.Background())
	done := make(chan struct{})
	closer.RegisterPriority(closer.PriorityProducer, func() error { stop(); <-done; return nil })
	go func() {
		defer close(done)
		tick := time.NewTicker(time.Minute)
		defer tick.Stop()
		for {
			select {
			case <-ctx.Done():
				return
			case <-tick.C:
				for _, name := range []string{"shared_flow", "shared_kv", "shared_request_window", "shared_captcha", "shared_feed_session"} {
					for range 20 {
						work, cancel := context.WithTimeout(ctx, 2*time.Second)
						res := dbconnect.ConnectContext(work).Exec("DELETE FROM " + name + " WHERE ctid IN (SELECT ctid FROM " + name + " WHERE expires_at<=now() ORDER BY expires_at LIMIT 500 FOR UPDATE SKIP LOCKED)")
						cancel()
						if res.Error != nil && ctx.Err() == nil {
							slog.Warn("shared expiry cleanup failed", "table", name, "error", res.Error)
						}
						if res.Error != nil || res.RowsAffected < 500 {
							break
						}
					}
				}
			}
		}
	}()
}
