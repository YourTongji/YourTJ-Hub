package economyservice

import (
	"context"
	"crypto/sha256"
	"database/sql"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/decorationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
)

// MigrationReport is safe to print. Subscriber IDs, sponsor lists, balances
// and post-to-account associations remain in restricted Hub storage.
type MigrationReport struct {
	Digest                                                                       string
	Accounts, Bots, Sponsors, Negative, MissingPoints, SkippedDates, AfterCutoff int
	Initial, Compensation, XP                                                    int64
	Levels                                                                       [7]int
}

type historicalSource struct {
	Kind    string
	Key     string
	TopicID uint64
	At      time.Time
	Delta   int64
}

type accountHistory struct {
	first  []historicalSource
	latest time.Time
}

type legacy struct {
	UserID        uint64
	ActorType     int8
	IsFrozen      int8
	IsActivated   int8
	CreatedAt     time.Time
	Points        *int64
	Prestige      int64
	Activity      *time.Time
	Sponsor       bool
	AlreadyEarned int64
}

func consistent(db *gorm.DB, write bool, fn func(*gorm.DB) error) error {
	if db.Name() == "postgres" {
		return db.Transaction(fn, &sql.TxOptions{Isolation: sql.LevelRepeatableRead, ReadOnly: !write})
	}
	return db.Transaction(fn)
}

func (svc *Service) Preview(ctx context.Context, cutoff time.Time) (report MigrationReport, err error) {
	err = consistent(svc.DB.WithContext(ctx), false, func(tx *gorm.DB) error {
		return svc.scan(tx, cutoff, &report, nil)
	})
	return
}

// Stage recomputes the approved plan in the same transaction that records
// the immutable evidence. The CLI must run while legacy writers are quiesced.
func (svc *Service) Stage(ctx context.Context, cutoff time.Time, digest string, actor uint64) error {
	if actor == 0 || len(digest) != 64 || cutoff.After(time.Now()) || cutoff.IsZero() {
		return s.ErrInvalid
	}
	return consistent(svc.DB.WithContext(ctx), true, func(tx *gorm.DB) error {
		var batch rewardevent.Batch
		if err := tx.Limit(1).Find(&batch).Error; err != nil {
			return err
		}
		if batch.ID != 0 {
			if batch.Digest != digest || !batch.Cutoff.Equal(cutoff) {
				return s.ErrConflict
			}
			return nil
		}
		scoped := *svc
		scoped.DB = tx
		version, err := scoped.publishPolicy(ctx, actor, cutoff)
		if err != nil {
			return err
		}
		batch = rewardevent.Batch{ID: 1, Digest: digest, ActorID: actor, Cutoff: cutoff.UTC(), Version: version, Policy: s.PolicyVersion}
		if err := tx.Create(&batch).Error; err != nil {
			return err
		}
		if err := decorationservice.InstallMallStylesTx(tx); err != nil {
			return err
		}
		var current MigrationReport
		if err := svc.scan(tx, cutoff, &current, &batch); err != nil {
			return err
		}
		if current.AfterCutoff != 0 || current.Digest != digest {
			return s.ErrConflict
		}
		return nil
	})
}

func (svc *Service) scan(tx *gorm.DB, cutoff time.Time, report *MigrationReport, batch *rewardevent.Batch) error {
	if cutoff.IsZero() {
		return s.ErrInvalid
	}
	cutoff = cutoff.UTC()
	hash := sha256.New()
	enc := json.NewEncoder(hash)
	if err := enc.Encode([]any{cutoff, s.PolicyVersion, svc.Security.EnableEmailVerification}); err != nil {
		return err
	}
	var after uint64
	for {
		var accounts []legacy
		err := tx.Table("users AS u").Select(`u.id AS user_id,u.actor_type,u.created_at,u.is_frozen,u.is_activated,u.prestige,
   p.current_points AS points, us.last_active_time AS activity, COALESCE(x.current_xp,0) AS already_earned,
   EXISTS(SELECT 1 FROM user_badges b WHERE b.user_id = u.id AND b.badge_code = 'sponsor' AND b.revoked_at IS NULL) AS sponsor`).
			Joins("LEFT JOIN user_points p ON p.user_id = u.id").
			Joins("LEFT JOIN user_statistics us ON us.user_id = u.id").
			Joins("LEFT JOIN xp_balances x ON x.user_id = u.id").
			Where("u.id > ? AND u.deleted_at IS NULL", after).Order("u.id").Limit(256).Scan(&accounts).Error
		if err != nil {
			return err
		}
		if len(accounts) == 0 {
			break
		}
		ids := make([]uint64, 0, len(accounts))
		for _, a := range accounts {
			if a.ActorType == users.ActorTypeHuman {
				ids = append(ids, a.UserID)
			}
		}
		history, err := contentEvidence(tx, ids, cutoff, report)
		if err != nil {
			return err
		}
		for _, a := range accounts {
			after = a.UserID
			if a.ActorType != users.ActorTypeHuman {
				report.Bots++
				continue
			}
			if a.CreatedAt.After(cutoff) {
				report.AfterCutoff++
			}
			account := users.EntityComplete{Id: a.UserID, ActorType: a.ActorType, IsFrozen: a.IsFrozen, IsActivated: a.IsActivated}
			eligible := xpservice.EligibleForXP(account, svc.Security)
			var amount int64
			if a.Points == nil {
				report.MissingPoints++
			} else {
				amount = *a.Points
			}
			if amount < 0 {
				report.Negative++
			}
			if a.Sponsor {
				report.Sponsors++
			}
			report.Accounts++
			initial := max(amount, a.Prestige)
			report.Initial += initial
			report.Compensation += initial - amount
			evidence := history[a.UserID]
			rows := evidence.first
			activity := a.Activity
			if activity != nil && activity.After(cutoff) {
				activity = nil
				report.AfterCutoff++
			}
			if !evidence.latest.IsZero() && (activity == nil || evidence.latest.After(*activity)) {
				activity = &evidence.latest
			}
			if activity != nil && !activity.Before(cutoff.AddDate(0, 0, -90)) {
				rows = append(rows, historicalSource{Kind: "baseline", Key: fmt.Sprintf("baseline:%d", a.UserID), At: activity.UTC(), Delta: 250})
			}
			if !eligible {
				rows = nil
			}
			var total int64
			for _, row := range rows {
				total += row.Delta
			}
			report.XP += total
			report.Levels[xpservice.LevelForXP(a.AlreadyEarned+total, eligible)]++
			if err := enc.Encode([]any{a, rows}); err != nil {
				return err
			}
			if batch != nil {
				snapshot := rewardevent.Snapshot{UserID: a.UserID, Digest: batch.Digest, Points: amount, Prestige: a.Prestige, Sponsor: a.Sponsor, Activity: activity, Backfill: total}
				if err := tx.Create(&snapshot).Error; err != nil {
					return err
				}
				for _, source := range rows {
					if err := recordHistory(tx, *batch, a.UserID, source); err != nil {
						return err
					}
				}
			}
		}
	}
	if err := enc.Encode(report); err != nil {
		return err
	}
	report.Digest = hex.EncodeToString(hash.Sum(nil))
	return nil
}

// Only actual first-public timestamps establish a day. Never infer one from
// account age, last modification, an estimate or a sync projection.
func contentEvidence(tx *gorm.DB, ids []uint64, cutoff time.Time, report *MigrationReport) (map[uint64]accountHistory, error) {
	out := make(map[uint64]accountHistory)
	if len(ids) == 0 {
		return out, nil
	}
	cursor, err := tx.Table("posts AS p").Select("p.user_id,p.id,p.topic_id,p.post_no,p.first_public_at,p.first_public_estimated").
		Joins("JOIN topics t ON t.id = p.topic_id JOIN posts first_post ON first_post.id=t.first_post_id AND first_post.topic_id=t.id").
		Where("p.user_id IN ? AND p.post_no >= 1 AND (p.post_no > 1 OR (t.first_post_id = p.id AND t.user_id = p.user_id))", ids).
		Where("t.status = 1 AND t.topic_type = ? AND t.process_status = ? AND t.visibility_status = ? AND t.deleted_at IS NULL AND t.retention_status <> ?", topics.TopicTypeForum, topics.ProcessStatusNormal, topics.VisibilityActive, topics.RetentionPurged).
		Where("first_post.post_no = 1 AND first_post.process_status = ? AND first_post.visibility_status = ? AND first_post.deleted_at IS NULL AND first_post.retention_status <> ?", posts.ProcessStatusNormal, posts.VisibilityActive, posts.RetentionPurged).
		Where("p.process_status = ? AND p.visibility_status = ? AND p.deleted_at IS NULL AND p.retention_status <> ?", posts.ProcessStatusNormal, posts.VisibilityActive, posts.RetentionPurged).
		Order("p.user_id,p.id").Rows()
	if err != nil {
		return nil, err
	}
	defer func() { _ = cursor.Close() }()
	// SQLite may store different offsets. Compare instants in Go and use
	// ascending post ID as the stable tie-breaker for simultaneous posts.
	firstIndex := make(map[string]int)
	for cursor.Next() {
		var uid, id, topic, floor uint64
		var at *time.Time
		var estimated bool
		if err := cursor.Scan(&uid, &id, &topic, &floor, &at, &estimated); err != nil {
			return nil, err
		}
		if at == nil || at.IsZero() || estimated {
			report.SkippedDates++
			continue
		}
		if !at.Before(cutoff) {
			report.AfterCutoff++
			continue
		}
		kind, delta := s.Reply, int64(5)
		if floor == 1 {
			kind, id, delta = s.Topic, topic, 10
		}
		// Later publications can establish recent activity even when the
		// first publication that day fell outside the 90-day window.
		h := out[uid]
		if at.After(h.latest) {
			h.latest = at.UTC()
		}
		day := fmt.Sprintf("%d:%s:%s", uid, kind, s.ShanghaiDay(*at))
		i, ok := firstIndex[day]
		if !ok || at.Before(h.first[i].At) {
			source := historicalSource{Kind: kind, Key: fmt.Sprintf("%s:%d", kind, id), TopicID: topic, At: at.UTC(), Delta: delta}
			if !ok {
				firstIndex[day] = len(h.first)
				h.first = append(h.first, source)
			} else {
				h.first[i] = source
			}
		}
		out[uid] = h
	}
	return out, cursor.Err()
}

func recordHistory(tx *gorm.DB, batch rewardevent.Batch, uid uint64, row historicalSource) error {
	entry := xp.Entry{UserID: uid, ActorUserID: batch.ActorID, SourceKey: "fact:" + row.Key, RuleKey: "history_" + row.Kind, RuleSetVersion: batch.Version, Delta: row.Delta, Reason: "snapshot:" + batch.Digest, OccurredAt: row.At}
	if err := xpservice.ImportHistoryTx(tx, entry); err != nil {
		return err
	}
	return tx.Create(&rewardevent.Fact{UserID: uid, TopicID: row.TopicID, Source: row.Key, Kind: row.Kind, OccurredAt: row.At, Status: rewardevent.Done, XPStatus: "historical", CreditStatus: s.Opening, Revision: 1, NextTry: row.At}).Error
}

// Resume is safe across a crash between the remote payment or sponsorship
// receipt and the local acknowledgement. Do not serve until it reconciles.
func (svc *Service) Resume(ctx context.Context, digest string) error {
	db := svc.DB.WithContext(ctx)
	var batch rewardevent.Batch
	if err := db.Where("id=1 AND digest = ? AND policy = ?", digest, s.PolicyVersion).Take(&batch).Error; err != nil {
		return err
	}
	if batch.Ready {
		return nil
	}
	var after uint64
	for {
		var rows []rewardevent.Snapshot
		if err := db.Where("digest = ? AND user_id > ?", digest, after).Order("user_id").Limit(256).Find(&rows).Error; err != nil {
			return err
		}
		if len(rows) == 0 {
			break
		}
		for _, row := range rows {
			after = row.UserID
			if !row.Settled {
				key := fmt.Sprintf("opening:%d", row.UserID)
				opening, err := svc.Credit(ctx, s.CreditRequest{Action: s.Opening, UserID: row.UserID, ActorID: batch.ActorID, Key: key, Amount: row.Points, Prestige: row.Prestige, Reason: digest, OccurredAt: batch.Cutoff.UTC()})
				if err != nil {
					return err
				}
				if opening.Status != s.Booked {
					return s.ErrConflict
				}
				if row.Sponsor {
					o, err := svc.Grant(ctx, row.UserID, s.Supporter, key, batch.ActorID, "sponsor badge snapshot "+digest)
					if err != nil {
						return err
					}
					if o.Status != s.Delivered {
						return s.ErrConflict
					}
				}
			}
			check, err := svc.Credit(ctx, s.CreditRequest{Action: s.Statement, UserID: row.UserID})
			if err != nil {
				return err
			}
			if check.Balance != max(row.Points, row.Prestige) {
				return errors.New("opening balance mismatch")
			}
			if !row.Settled {
				if err := db.Model(&row).Update("settled", true).Error; err != nil {
					return err
				}
			}
		}
	}
	report, err := svc.Credit(ctx, s.CreditRequest{Action: s.Reconcile})
	if err != nil {
		return err
	}
	if report.Total != 0 || report.Drift != 0 {
		return errors.New("opening ledger reconciliation failed")
	}
	return db.Model(&batch).Update("ready", true).Error
}
