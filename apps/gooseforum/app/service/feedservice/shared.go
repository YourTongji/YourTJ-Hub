package feedservice

import (
	"context"
	"encoding/json"
	"log/slog"
	"sync/atomic"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/closer"
	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/feedconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/preferences"
	"gorm.io/gorm"
)

const SessionSchema = `CREATE UNLOGGED TABLE IF NOT EXISTS shared_feed_session(
 id text PRIMARY KEY, viewer bigint NOT NULL, payload bytea NOT NULL, created_at timestamptz NOT NULL, expires_at timestamptz NOT NULL);
 CREATE INDEX IF NOT EXISTS shared_feed_viewer ON shared_feed_session(viewer,created_at);
 CREATE INDEX IF NOT EXISTS shared_feed_expiry ON shared_feed_session(expires_at)`

// Preserve two concurrent sessions per viewer. Publication, replacement and
// eviction commit together. The 64 KiB entry cap bounds the 512 live entries.
func publishShared(ctx context.Context, s *snapshot, data []byte, replace string) error {
	return db.ConnectContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := tx.Exec("SELECT pg_advisory_xact_lock(17980445)").Error; err != nil {
			return err
		}
		if err := tx.Exec("DELETE FROM shared_feed_session WHERE expires_at<=now()").Error; err != nil {
			return err
		}
		if replace != "" {
			var owner uint64
			if err := tx.Raw("SELECT viewer FROM shared_feed_session WHERE id=?", replace).Scan(&owner).Error; err != nil {
				return err
			}
			if owner != 0 && owner != s.User {
				return ErrInvalidCursor
			}
			if owner == 0 {
				var n int64
				if err := tx.Table("shared_feed_session").Where("viewer=?", s.User).Count(&n).Error; err != nil {
					return err
				}
				if n >= 2 {
					return ErrSnapshotExpired
				}
			}
			if err := tx.Exec("DELETE FROM shared_feed_session WHERE id=?", replace).Error; err != nil {
				return err
			}
		}
		if err := tx.Exec("DELETE FROM shared_feed_session WHERE id IN (SELECT id FROM shared_feed_session WHERE viewer=? ORDER BY created_at DESC OFFSET 1)", s.User).Error; err != nil {
			return err
		}
		if err := tx.Exec("DELETE FROM shared_feed_session WHERE id IN (SELECT id FROM shared_feed_session ORDER BY created_at DESC OFFSET 511)").Error; err != nil {
			return err
		}
		return tx.Exec("INSERT INTO shared_feed_session(id,viewer,payload,created_at,expires_at) VALUES(?,?,?,?,?)", s.ID, s.User, data, s.Created, s.Expires).Error
	})
}

func loadShared(ctx context.Context, user uint64, id string) (*snapshot, error) {
	var row struct{ Payload []byte }
	res := db.ConnectContext(ctx).Raw("SELECT payload FROM shared_feed_session WHERE viewer=? AND id=? AND expires_at>now()", user, id).Scan(&row)
	if res.Error != nil {
		return nil, res.Error
	}
	if res.RowsAffected == 0 {
		return nil, ErrSnapshotExpired
	}
	var s snapshot
	if err := json.Unmarshal(row.Payload, &s); err != nil {
		return nil, err
	}
	return &s, nil
}

type webEpoch struct {
	ID                  string
	cursor, trace, seen []byte
}

var remoteEpoch atomic.Pointer[webEpoch]

func currentEpoch() string {
	if e := remoteEpoch.Load(); e != nil {
		return e.ID
	}
	return processEpoch
}
func cursorSigner() []byte {
	if e := remoteEpoch.Load(); e != nil {
		return e.cursor
	}
	return cursorKey
}
func traceSigner() []byte {
	if e := remoteEpoch.Load(); e != nil {
		return e.trace
	}
	return traceKey
}
func seenSigner() []byte {
	if e := remoteEpoch.Load(); e != nil {
		return e.seen
	}
	return seenKey
}

func syncWebEpoch(ctx context.Context) {
	var state struct{ Epoch, Rank, Watermark string }
	err := db.ConnectContext(ctx).Raw(`SELECT max(value) FILTER(WHERE key='epoch') epoch,
 max(value) FILTER(WHERE key='rank_ready') rank,max(value) FILTER(WHERE key='epoch_watermark') watermark
 FROM feed_state WHERE key IN ('epoch','rank_ready','epoch_watermark')`).Scan(&state).Error
	at, _ := time.Parse(time.RFC3339Nano, state.Watermark)
	if err != nil || state.Epoch == "" || time.Since(at) > 6*time.Second {
		feedconfig.SetRankReady(false)
		return
	}
	if state.Epoch != currentEpoch() {
		key := preferences.GetString("app.signingKey")
		remoteEpoch.Store(&webEpoch{state.Epoch, []byte(key + ":feed-cursor-v1:" + state.Epoch), []byte(key + ":feed-trace-v1:" + state.Epoch), []byte(key + ":feed-seen-v1:" + state.Epoch)})
	}
	feedconfig.SetRankReady(state.Rank == feedconfig.Current().RankHash)
}

// Web owns its ingress buffers only. Ranking, rollups and cleanup remain
// exclusive to the leased producer.
func StartWeb() {
	startOnce.Do(func() {
		ctx, cancel := context.WithCancel(context.Background())
		workerCancel = cancel
		closer.RegisterPriority(closer.PriorityProducer, func() error { Stop(); return nil })
		syncWebEpoch(ctx)
		go func() {
			defer close(workerDone)
			tick := time.NewTicker(100 * time.Millisecond)
			defer tick.Stop()
			last := time.Now()
			for {
				select {
				case <-ctx.Done():
					flush, stop := context.WithTimeout(context.Background(), 1500*time.Millisecond)
					defer stop()
					for flush.Err() == nil {
						if err := drainTelemetry(flush, feedconfig.Current(), false); err != nil {
							return
						}
						queueMu.Lock()
						n := len(queue) + len(sampleQueue)
						queueMu.Unlock()
						viewsMu.Lock()
						n += len(pendingViews)
						viewsMu.Unlock()
						if n == 0 {
							return
						}
					}
					return
				case now := <-tick.C:
					work, stop := context.WithTimeout(ctx, time.Second)
					if now.Sub(last) >= time.Second {
						syncWebEpoch(work)
						last = now
					}
					if err := drainTelemetry(work, feedconfig.Current(), false); err != nil && ctx.Err() == nil {
						backgroundFailures.Add(1)
						slog.Debug("web feed flush failed")
					}
					stop()
				}
			}
		}()
	})
}
