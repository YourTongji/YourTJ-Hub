// Package economyservice coordinates durable Hub facts and private settlement
// APIs. No transaction spans a network call or another service's tables.
package economyservice

import (
	"context"
	"errors"
	"os"
	"strings"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pageConfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
)

var ErrInactive = errors.New("rewards disabled or service configuration incomplete")

type Service struct {
	DB       *gorm.DB
	Credit   s.Credit
	Mall     s.Mall
	Security pageConfig.SecurityAndRegistration
}

func New(db *gorm.DB) (*Service, error) {
	svc, err := clients(db)
	if err != nil {
		return nil, err
	}
	svc.Security = hotdataserve.GetSecuritySettingsConfigCache()
	return svc, nil
}

func clients(db *gorm.DB) (*Service, error) {
	c, m := os.Getenv("YOURTJ_CREDIT_URL"), os.Getenv("YOURTJ_MALL_URL")
	ck, mk := os.Getenv("YOURTJ_CREDIT_KEY"), os.Getenv("YOURTJ_MALL_KEY")
	if !economyconfig.Enabled() || db == nil || !s.ValidEndpoint(c) || !s.ValidEndpoint(m) || len(strings.TrimSpace(ck)) < 32 || len(strings.TrimSpace(mk)) < 32 || ck == mk {
		return nil, ErrInactive
	}
	return &Service{DB: db, Credit: s.Client[s.CreditRequest, s.CreditResult](c, "credit", ck), Mall: s.Client[s.MallRequest, s.MallResult](m, "mall", mk)}, nil
}

func (svc *Service) eligible(ctx context.Context, userID uint64) error {
	if userID == 0 {
		return s.ErrInvalid
	}
	var user users.EntityComplete
	if err := svc.DB.WithContext(ctx).Where("id = ?", userID).Take(&user).Error; err != nil {
		return err
	}
	if !xpservice.EligibleForXP(user, svc.Security) {
		return xpservice.ErrIneligible
	}
	return nil
}
