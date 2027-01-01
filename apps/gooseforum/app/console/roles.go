package console

import (
	"context"
	"crypto/rand"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"os"
	"os/signal"
	"time"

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
		_ = c.Close(ctx)
		return nil, errors.New("unable to acquire exclusive worker lease")
	}
	closer.RegisterPriorityContext(closer.PriorityDatabase, c.Close)
	return c, nil
}

func runWorker(cmd *cobra.Command, _ []string) error {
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
	if role == "web" && !shared {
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
	if shared {
		realtimeservice.DefaultHub.SetRelay(func(uid uint64, e realtimeservice.Event) {
			payload, err := json.Marshal(relayHint{source, uid, e})
			if err != nil {
				return
			}
			publish, stop := context.WithTimeout(ctx, time.Second)
			defer stop()
			if err := db.WithContext(publish).Exec("SELECT pg_notify('forum_hint', ?)", string(payload)).Error; err != nil {
				slog.Warn("realtime invalidation unavailable")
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
		watchChanges(ctx, source, shared, ready)
	}()
	return nil
}

func clearSharedCache(cache string) {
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
	}
}

func watchChanges(ctx context.Context, source string, shared, ready bool) {
	wake := make(chan struct{}, 1)
	if ready {
		go func() {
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
				clearSharedCache("settings")
				if shared {
					clearSharedCache("category")
					clearSharedCache("wiki")
					realtimeservice.DefaultHub.Disconnect()
				}
			}
			for err == nil && ctx.Err() == nil {
				hint, e := c.WaitForNotification(ctx)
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
						clearSharedCache(hint.Payload)
					}
				case "forum_hint":
					var payload relayHint
					if shared && json.Unmarshal([]byte(hint.Payload), &payload) == nil && payload.Source != source {
						realtimeservice.DefaultHub.Deliver(payload.User, payload.Event)
					}
				}
			}
			_ = c.Close(context.Background())
		}
		if shared {
			realtimeservice.DefaultHub.Disconnect()
		}
		select {
		case <-ctx.Done():
			return
		case <-time.After(time.Second):
		}
	}
}
