package economyservice

import (
	"context"
	"errors"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/decoration"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/credit"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/mall"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlementtest"
	"github.com/glebarez/sqlite"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

func storeForTest(t *testing.T, pg bool) *gorm.DB {
	t.Helper()
	if pg {
		return settlementtest.Postgres(t)
	}
	db, err := gorm.Open(sqlite.Open(":memory:"), &gorm.Config{Logger: logger.Default.LogMode(logger.Silent), TranslateError: true})
	if err != nil {
		t.Fatal(err)
	}
	raw, _ := db.DB()
	raw.SetMaxOpenConns(1)
	t.Cleanup(func() {
		if err := raw.Close(); err != nil {
			t.Error(err)
		}
	})
	return db
}

func stores(t *testing.T, pg bool) *Service {
	t.Helper()
	hub, c, m := storeForTest(t, pg), storeForTest(t, pg), storeForTest(t, pg)
	if err := hub.AutoMigrate(&users.EntityComplete{}, &decoration.Definition{}, &decoration.Equipment{}, &decoration.Entitlement{}, &decoration.Audit{}, &rewardevent.Delivery{}); err != nil {
		t.Fatal(err)
	}
	if err := hub.Create(&users.EntityComplete{Id: 7, Username: "customer", Email: "customer@example.test", IsActivated: 1}).Error; err != nil {
		t.Fatal(err)
	}
	if err := credit.Migrate(c); err != nil {
		t.Fatal(err)
	}
	if err := mall.Migrate(m); err != nil {
		t.Fatal(err)
	}
	ck, mk := strings.Repeat("c", 32), strings.Repeat("m", 32)
	creditServer := httptest.NewServer(s.Handler("credit", ck, credit.New(c).Do))
	mallServer := httptest.NewServer(s.Handler("mall", mk, mall.New(m).Do))
	t.Cleanup(creditServer.Close)
	t.Cleanup(mallServer.Close)
	return &Service{DB: hub, Credit: s.Client[s.CreditRequest, s.CreditResult](creditServer.URL, "credit", ck), Mall: s.Client[s.MallRequest, s.MallResult](mallServer.URL, "mall", mk)}
}

func TestSeparateStores(t *testing.T)           { assertDelivery(t, false) }
func TestPostgreSQLSeparateStores(t *testing.T) { assertDelivery(t, true) }

func assertDelivery(t *testing.T, pg bool) {
	ctx := t.Context()
	svc := stores(t, pg)
	balance := func() int64 {
		out, err := svc.Credit(ctx, s.CreditRequest{Action: s.Statement, UserID: 7})
		if err != nil {
			t.Fatal(err)
		}
		return out.Balance
	}
	if _, err := svc.Credit(ctx, s.CreditRequest{Action: s.Opening, UserID: 7, Amount: 600, Key: "snapshot7", Reason: "batch"}); err != nil {
		t.Fatal(err)
	}
	// Lose the payment response after commit. No style has been provisioned yet.
	original := svc.Credit
	svc.Credit = func(c context.Context, r s.CreditRequest) (s.CreditResult, error) {
		if _, err := original(c, r); err != nil {
			t.Fatal(err)
		}
		return s.CreditResult{}, errors.New("lost response")
	}
	if _, err := svc.Buy(ctx, 7, s.Basic, "request-1"); err == nil {
		t.Fatal("lost response reported delivered")
	}
	svc.Credit = original
	if err := svc.RecoverOrders(ctx); err == nil {
		t.Fatal("missing definition should leave a paid retry")
	}
	if balance() != 500 {
		t.Fatal("charged twice")
	}
	if err := PrepareStyles(svc.DB); err != nil {
		t.Fatal(err)
	}
	if err := svc.RecoverOrders(ctx); err != nil {
		t.Fatal(err)
	}
	if err := svc.RecoverOrders(ctx); err != nil {
		t.Fatal(err)
	}
	order, err := svc.Buy(ctx, 7, s.Basic, "request-2")
	if err != nil || order.Status != s.Delivered || balance() != 500 {
		t.Fatal(order, err)
	}
	if _, err := svc.Buy(ctx, 7, s.Supporter, "request-3"); err == nil {
		t.Fatal("donation by points")
	}
	if err := svc.DB.Create(&decoration.Equipment{UserID: 7, AvatarFrame: s.Basic}).Error; err != nil {
		t.Fatal(err)
	}
	if err := svc.Refund(ctx, 7, order.Key, 8, "verified case"); err != nil {
		t.Fatal(err)
	}
	if err := svc.Refund(ctx, 7, order.Key, 8, "verified case"); err != nil {
		t.Fatal(err)
	}
	if balance() != 600 {
		t.Fatal("refund missing")
	}
	stale := order
	stale.Status = s.Paid
	if err := svc.deliver(ctx, stale, false); err == nil {
		t.Fatal("late grant revived refunded item")
	}
	var equipment decoration.Equipment
	if err := svc.DB.Take(&equipment).Error; err != nil || equipment.AvatarFrame != "" {
		t.Fatal(err, equipment)
	}
	if _, err := svc.Grant(ctx, 7, s.Supporter, "sponsor-7", 8, "verified receipt"); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.Grant(ctx, 7, s.Supporter, "sponsor-7", 8, "verified receipt"); err != nil {
		t.Fatal(err)
	}
	var count int64
	if err := svc.DB.Model(&decoration.Entitlement{}).Where("revoked_at IS NULL").Count(&count).Error; err != nil || count != 1 || balance() != 600 {
		t.Fatal(count, err)
	}
}
