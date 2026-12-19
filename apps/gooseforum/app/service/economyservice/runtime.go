package economyservice

import (
	"context"
	"errors"
	"os"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
)

var ErrCutover = errors.New("reward policy and reviewed opening snapshot disagree: check rewards stage/resume and server configuration")

// Never let a missing environment variable resurrect the legacy points writer.
func CheckMode(db *gorm.DB) error {
	var batch rewardevent.Batch
	if err := db.Where("id=1").Limit(1).Find(&batch).Error; err != nil {
		return err
	}
	if os.Getenv("YOURTJ_REWARDS_POLICY") == "" && batch.ID == 0 {
		return nil
	}
	if _, err := clients(db); err != nil {
		return err
	}
	if batch.ID != 1 || batch.Policy != s.PolicyVersion || !batch.Ready || batch.Version == 0 || len(batch.Digest) != 64 || batch.Cutoff.IsZero() {
		return ErrCutover
	}
	return nil
}

func (svc *Service) ready(ctx context.Context) (rewardevent.Batch, error) {
	var batch rewardevent.Batch
	err := svc.DB.WithContext(ctx).Where("id=1 AND policy=? AND ready=?", s.PolicyVersion, true).Take(&batch).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return batch, ErrCutover
	}
	return batch, err
}

func (svc *Service) Reconcile(ctx context.Context) (s.CreditResult, error) {
	report, err := svc.Credit(ctx, s.CreditRequest{Action: s.Reconcile})
	if err == nil && (report.Drift != 0 || report.Total != 0) {
		err = errors.New("credit ledger drift detected")
	}
	return report, err
}

func (svc *Service) Run(ctx context.Context, task string) error {
	if economyconfig.Paused() && task != "reconcile" {
		return ErrInactive
	}
	batch, err := svc.ready(ctx)
	if err != nil {
		return err
	}
	switch task {
	case "drain":
		_, err = svc.Drain(ctx, 500)
	case "orders":
		err = svc.RecoverOrders(ctx)
	case "heat":
		err = svc.RecoverHeat(ctx)
	case "daily":
		_, err = xpservice.NewWithPolicy(svc.DB, svc.Security).SettleDailyBase(ctx, s.ShanghaiDay(time.Now()), s.ShanghaiDay(batch.Cutoff), false, 200)
	case "reconcile":
		_, err = svc.Reconcile(ctx)
	default:
		return s.ErrInvalid
	}
	return err
}
