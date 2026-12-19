package xpservice

import (
	"context"
	"errors"
	"math"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pageConfig"
	xpmodel "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	"gorm.io/gorm"
)

// NewWithPolicy keeps a single security snapshot across the XP and Credit
// decisions for a worker batch. The caller supplies the Hub account policy.
func NewWithPolicy(db *gorm.DB, security pageConfig.SecurityAndRegistration) *Service {
	return newWithPolicy(db, security)
}

// ReverseSource only reverses the uncorrected remainder. A tombstone with no
// matching positive award is final and cannot produce a negative XP grant.
func (s *Service) ReverseSource(ctx context.Context, uid uint64, key string, at time.Time) error {
	var award xpmodel.Entry
	err := s.db.WithContext(ctx).Where("source_key = ?", key).Take(&award).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return nil
	}
	if err != nil {
		return err
	}
	if award.UserID != uid || award.Delta <= 0 {
		return ErrSourceKeyConflict
	}
	var corrected int64
	if err := s.db.WithContext(ctx).Model(&xpmodel.Entry{}).Where("reversal_of_entry_id = ?", award.ID).Select("COALESCE(SUM(delta),0)").Scan(&corrected).Error; err != nil {
		return err
	}
	if award.Delta+corrected == 0 {
		return nil
	}
	_, err = s.PostSystemAdjustment(ctx, AdjustmentRequest{UserID: uid, SourceKey: "withdraw:" + key, Delta: -(award.Delta + corrected), Reason: "source withdrawn", OccurredAt: at, ReversalOfEntryID: award.ID})
	return err
}

// ImportHistoryTx is only used inside the one-time reviewed snapshot. These
// amounts have no effect on a live day's caps, and never reuse prestige.
func ImportHistoryTx(tx *gorm.DB, entry xpmodel.Entry) error {
	amount, ok := map[string]int64{"history_baseline": 250, "history_topic": 10, "history_reply": 5}[entry.RuleKey]
	if !ok || entry.Delta != amount || entry.OccurredAt.IsZero() || entry.ActorUserID == 0 || entry.RuleSetVersion == 0 || entry.UserID == 0 || entry.SourceKey == "" || entry.Reason == "" {
		return ErrInvalidAdjustment
	}
	balance, err := lockBalance(tx, entry.UserID)
	if err != nil {
		return err
	}
	if balance.CurrentXP > math.MaxInt64-entry.Delta {
		return ErrInvalidAdjustment
	}
	if err := tx.Create(&entry).Error; err != nil {
		return err
	}
	return tx.Model(&balance).UpdateColumn("current_xp", balance.CurrentXP+entry.Delta).Error
}
