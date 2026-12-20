package xpservice

import (
	"context"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	xpmodel "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
)

func CurrentLimits(db *gorm.DB, uid uint64) (Allowances, error) {
	if !economyconfig.Enabled() || uid == 0 {
		return LevelGreenTea.Limits(), nil
	}
	level, err := New(db).CurrentLevel(db.Statement.Context, uid)
	return level.Limits(), err
}

// PublicLevel intentionally uses settlement time and a completed Shanghai day.
// A later backfill or revocation cannot move this value within the same day.
func (svc *Service) PublicLevel(ctx context.Context, uid uint64, now time.Time) (Level, error) {
	var user users.EntityComplete
	db := svc.db.WithContext(ctx)
	if err := db.Where("id=?", uid).Take(&user).Error; err != nil {
		return LevelSeedling, err
	}
	levels, err := svc.PublicLevels(ctx, []users.EntityComplete{user}, now)
	return levels[uid], err
}

func (svc *Service) PublicLevels(ctx context.Context, accounts []users.EntityComplete, now time.Time) (map[uint64]Level, error) {
	out := make(map[uint64]Level, len(accounts))
	security := svc.policy()
	ids := make([]uint64, 0, len(accounts))
	for _, account := range accounts {
		if EligibleForXP(account, security) {
			ids = append(ids, account.Id)
			out[account.Id] = LevelGreenTea
		} else {
			out[account.Id] = LevelSeedling
		}
	}
	if len(ids) == 0 {
		return out, nil
	}
	boundary, err := ParseDailySettlementDate(s.ShanghaiDay(now))
	if err != nil {
		return nil, err
	}
	var totals []struct {
		UserID uint64
		Total  int64
	}
	err = createdBeforeMidnight(svc.db.WithContext(ctx), boundary).Model(&xpmodel.Entry{}).
		Select("user_id,SUM(delta) AS total").Where("user_id IN ?", ids).Group("user_id").Scan(&totals).Error
	if err != nil {
		return nil, err
	}
	for _, entry := range totals {
		out[entry.UserID] = LevelForXP(entry.Total, true)
	}
	return out, nil
}

type Progress struct {
	Eligible   bool  `json:"eligible"`
	Level      Level `json:"level"`
	Experience int64 `json:"experience"`
	TodayXP    int64 `json:"todayXp"`
	LevelFloor int64 `json:"levelFloor"`
	NextLevel  int64 `json:"nextLevel"`
	Allowances
}

func (svc *Service) Progress(ctx context.Context, uid uint64, now time.Time) (p Progress, err error) {
	db := svc.db.WithContext(ctx)
	var user users.EntityComplete
	if err = db.Where("id=?", uid).Take(&user).Error; err != nil {
		return
	}
	p.Eligible = EligibleForXP(user, svc.policy())
	p.Allowances = LevelSeedling.Limits()
	if !p.Eligible {
		return
	}
	if p.Experience, err = svc.CurrentBalance(ctx, uid); err != nil {
		return
	}
	p.Level = LevelForXP(p.Experience, true)
	p.LevelFloor, p.NextLevel = p.Level.Range()
	p.Allowances = p.Level.Limits()
	err = db.Model(&xpmodel.DailyUsage{}).Select("positive_xp").Where("user_id=? AND usage_date=?", uid, s.ShanghaiDay(now)).Scan(&p.TodayXP).Error
	return
}
