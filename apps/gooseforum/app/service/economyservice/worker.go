package economyservice

import (
	"context"
	"crypto/rand"
	"errors"
	"fmt"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

const interaction = "interaction"

// No pending product amount is activated by a normal Hub migration. This
// explicit policy publication belongs to the reviewed cutover transaction.
func (svc *Service) publishPolicy(ctx context.Context, actor uint64, at time.Time) (uint64, error) {
	one, limit := int64(1), int64(65)
	spec := xpservice.RuleSetSpec{Enabled: true, EffectiveAt: at, DailyPositiveXPLimit: &limit}
	for _, rule := range []struct {
		kind   string
		amount int64
	}{
		{xpservice.DailyBaseRuleKey, 5}, {s.CheckIn, 10}, {interaction, 5}, {s.Topic, 10}, {s.Course, 15}, {s.Wiki, 20},
	} {
		spec.Rules = append(spec.Rules, xp.RewardRule{RuleKey: rule.kind, Enabled: true, RewardXP: rule.amount, DailyCountLimit: &one})
	}
	return xpservice.NewWithPolicy(svc.DB, svc.Security).PublishRuleSet(xpservice.WithAuthenticatedActor(ctx, actor), spec)
}

// Heartbeat accepts only server timestamps. Concurrent tabs and repeated
// frames share a single row. Long inactive gaps contribute no time.
func (svc *Service) Heartbeat(ctx context.Context, uid uint64, now time.Time) (bool, error) {
	if err := svc.eligible(ctx, uid); err != nil {
		return false, err
	}
	now = now.UTC().Truncate(time.Second)
	day := s.ShanghaiDay(now)
	complete := false
	err := svc.DB.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		row := rewardevent.Activity{UserID: uid, Day: day, LastAt: now}
		if err := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&row).Error; err != nil {
			return err
		}
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("user_id = ?", uid).Take(&row).Error; err != nil {
			return err
		}
		complete = row.Day == day && row.Seconds >= 60
		if !now.After(row.LastAt) {
			return nil
		}
		if row.Day != day {
			row.Day = day
			row.Seconds = 0
		} else if row.Seconds >= 60 {
			return nil
		} else if elapsed := int(now.Sub(row.LastAt) / time.Second); elapsed <= 25 {
			row.Seconds = min(60, row.Seconds+elapsed)
		}
		row.LastAt = now
		if err := tx.Save(&row).Error; err != nil {
			return err
		}
		if row.Seconds == 60 {
			complete = true
			return rewardevent.RecordTx(tx, rewardevent.Fact{Kind: s.CheckIn, UserID: uid, Source: fmt.Sprintf("%d:%s", uid, day), OccurredAt: now}, false)
		}
		return nil
	})
	return complete, err
}

// Drain only holds a lease during remote calls. A crash makes the event
// available again. A concurrent withdrawal supersedes the old lease.
func (svc *Service) Drain(ctx context.Context, limit int) (int, error) {
	if limit < 1 || limit > 2000 {
		return 0, s.ErrInvalid
	}
	var rows []rewardevent.Fact
	db := svc.DB.WithContext(ctx)
	due := db.Where("status = ? AND next_try <= ?", rewardevent.Pending, time.Now().UTC())
	// Signup and verification happen in separate transactions. Leave the signup
	// pending (without consuming a retry or a batch slot) until activation. All
	// other events, including withdrawals, remain deliverable.
	if svc.Security.EnableEmailVerification {
		pending := db.Model(&users.EntityComplete{}).Select("1").
			Where("users.id = reward_facts.user_id AND actor_type = ? AND is_activated <> ?", users.ActorTypeHuman, users.ActivationSuccess)
		due = due.Where("(kind <> ? OR revoked_at IS NOT NULL OR NOT EXISTS (?))", s.Registration, pending)
	}
	if err := due.Order("occurred_at,id").Limit(limit).Find(&rows).Error; err != nil {
		return 0, err
	}
	completed := 0
	var failures []error
	for _, row := range rows {
		if err := ctx.Err(); err != nil {
			return completed, err
		}
		row.Lease = rand.Text()
		claim := db.Model(&rewardevent.Fact{}).Where("id = ? AND revision = ? AND status = ? AND next_try <= ?", row.ID, row.Revision, rewardevent.Pending, time.Now().UTC()).
			Updates(map[string]any{"lease": row.Lease, "next_try": time.Now().UTC().Add(time.Minute), "attempts": gorm.Expr("attempts+1")})
		if claim.Error != nil {
			return completed, claim.Error
		}
		if claim.RowsAffected == 0 {
			continue
		}
		creditStatus, err := svc.deliverFact(ctx, &row)
		updates := map[string]any{"status": rewardevent.Done, "lease": "", "last_error": ""}
		if err == nil {
			updates["credit_status"] = creditStatus
		} else {
			failures = append(failures, fmt.Errorf("settlement event %d: %w", row.ID, err))
			updates["last_error"] = "delivery_failed"
			updates["status"] = rewardevent.Pending
			updates["next_try"] = time.Now().UTC().Add(time.Second << min(12, row.Attempts))
			if row.Attempts >= 12 || errors.Is(err, s.ErrConflict) || errors.Is(err, s.ErrInvalid) {
				updates["status"] = rewardevent.Failed
			}
		}
		finish := leased(db, &row).Updates(updates)
		if finish.Error != nil {
			return completed, finish.Error
		}
		if finish.RowsAffected == 1 && err == nil {
			completed++
		}
	}
	return completed, errors.Join(failures...)
}

func leased(tx *gorm.DB, row *rewardevent.Fact) *gorm.DB {
	return tx.Model(&rewardevent.Fact{}).Where("id = ? AND lease = ? AND revision = ?", row.ID, row.Lease, row.Revision)
}

func (svc *Service) Replay(ctx context.Context, source string) error {
	result := svc.DB.WithContext(ctx).Model(&rewardevent.Fact{}).
		Where("source = ? AND status IN ? AND (lease = '' OR next_try <= ?)", source, []string{rewardevent.Pending, rewardevent.Failed}, time.Now().UTC()).
		Updates(map[string]any{"attempts": 0, "status": rewardevent.Pending, "next_try": time.Now().UTC(), "lease": ""})
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected != 1 {
		return s.ErrConflict
	}
	return nil
}

func (svc *Service) deliverFact(ctx context.Context, row *rewardevent.Fact) (string, error) {
	err := svc.DB.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := leased(tx, row).Clauses(clause.Locking{Strength: "UPDATE"}).Take(row).Error; err != nil {
			return err
		}
		if row.RevokedAt == nil && row.XPStatus != "" {
			return nil
		}
		status, err := svc.applyXP(ctx, tx, *row)
		if err != nil {
			return err
		}
		row.XPStatus = status
		return leased(tx, row).Update("xp_status", status).Error
	})
	if err != nil {
		return "", err
	}
	// The reviewed opening already accounts for legacy money. Only XP is
	// reversible by these facts, even after a crash following the XP commit.
	if row.CreditStatus == s.Opening {
		return s.Opening, nil
	}
	if row.Kind == s.Like || row.Kind == s.Bookmark || row.XPStatus == "ineligible" {
		return "skipped", nil
	}
	r := s.CreditRequest{Action: s.Reward, UserID: row.UserID, Key: row.Source, Kind: row.Kind, OccurredAt: row.OccurredAt.UTC()}
	if row.RevokedAt != nil {
		r.Action = s.Withdraw
		r.OccurredAt = row.RevokedAt.UTC()
	}
	result, err := svc.Credit(ctx, r)
	return result.Status, err
}

func (svc *Service) applyXP(ctx context.Context, tx *gorm.DB, f rewardevent.Fact) (string, error) {
	engine := xpservice.NewWithPolicy(tx, svc.Security)
	key := "fact:" + f.Source
	if f.RevokedAt != nil {
		return "withdrawn", engine.ReverseSource(ctx, f.UserID, key, *f.RevokedAt)
	}
	reader := *svc
	reader.DB = tx
	if err := reader.eligible(ctx, f.UserID); err != nil {
		if errors.Is(err, xpservice.ErrIneligible) || errors.Is(err, gorm.ErrRecordNotFound) {
			return "ineligible", nil
		}
		return "", err
	}
	rule := f.Kind
	switch rule {
	case s.Registration, s.Report:
		return "skipped", nil
	case s.Like, s.Bookmark, s.Reply:
		rule = interaction
	}
	_, err := engine.ApplyReward(ctx, xpservice.AwardRequest{UserID: f.UserID, RuleKey: rule, SourceKey: key, OccurredAt: f.OccurredAt})
	if errors.Is(err, xpservice.ErrRewardLimit) {
		return s.Limited, nil
	}
	if errors.Is(err, xpservice.ErrIneligible) {
		return "ineligible", nil
	}
	return s.Booked, err
}
