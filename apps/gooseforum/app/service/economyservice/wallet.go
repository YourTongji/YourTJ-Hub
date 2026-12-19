package economyservice

import (
	"context"
	"slices"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/decorationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
)

type Item struct {
	s.Product
	Available bool `json:"available"`
	Owned     bool `json:"owned"`
	Pending   bool `json:"pending"`
}

type Change struct {
	Day   string `json:"day"`
	Kind  string `json:"kind"`
	Delta int64  `json:"delta"`
}

type Wallet struct {
	xpservice.Progress
	Paused    bool     `json:"paused"`
	Balance   int64    `json:"balance"`
	Products  []Item   `json:"products"`
	Movements []Change `json:"movements"`
}

func available(state decorationservice.State, sku string) bool {
	return slices.ContainsFunc(state.Catalog, func(style decorationservice.Style) bool {
		return style.Code == sku && style.Kind == decorationservice.AvatarFrame && style.IsEnabled
	})
}

// Wallet is private to the authenticated account. Do not forward internal
// order keys, staff notes, source IDs or counterparty identities to clients.
func (svc *Service) Wallet(ctx context.Context, uid uint64, now time.Time) (Wallet, error) {
	if uid == 0 {
		return Wallet{}, s.ErrInvalid
	}
	progress, err := xpservice.NewWithPolicy(svc.DB, svc.Security).Progress(ctx, uid, now)
	if err != nil {
		return Wallet{}, err
	}
	w := Wallet{Progress: progress, Paused: economyconfig.Paused(), Products: []Item{}, Movements: []Change{}}
	if !progress.Eligible {
		return w, nil
	}
	state, err := decorationservice.MallState(svc.DB.WithContext(ctx), uid)
	if err != nil {
		return Wallet{}, err
	}
	catalog, err := svc.Mall(ctx, s.MallRequest{Action: s.Catalog, UserID: uid})
	if err != nil {
		return Wallet{}, err
	}
	for _, product := range catalog.Products {
		i := Item{Product: product, Available: available(state, product.SKU), Owned: slices.Contains(state.OwnedCodes, product.SKU)}
		for _, o := range catalog.Orders {
			if o.SKU == product.SKU && (o.Status != s.Delivered || !i.Owned) {
				i.Pending = true
			}
		}
		w.Products = append(w.Products, i)
	}
	statement, err := svc.Credit(ctx, s.CreditRequest{Action: s.Statement, UserID: uid})
	if err != nil {
		return Wallet{}, err
	}
	w.Balance = statement.Balance
	for _, m := range statement.Movements {
		w.Movements = append(w.Movements, Change{Day: s.ShanghaiDay(m.At), Kind: m.Kind, Delta: m.Delta})
	}
	return w, nil
}

func (svc *Service) Purchase(ctx context.Context, uid uint64, sku, key string) (string, error) {
	if economyconfig.Paused() {
		return "", ErrInactive
	}
	if sku != s.Basic && sku != s.Advanced {
		return "", s.ErrInvalid
	}
	if err := svc.eligible(ctx, uid); err != nil {
		return "", err
	}
	state, err := decorationservice.MallState(svc.DB.WithContext(ctx), uid)
	if err != nil {
		return "", err
	}
	if !available(state, sku) {
		return "", decorationservice.ErrUnavailable
	}
	if slices.Contains(state.OwnedCodes, sku) {
		return s.Delivered, nil
	}
	o, err := svc.Buy(ctx, uid, sku, key)
	return o.Status, err
}
