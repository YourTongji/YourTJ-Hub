package economyservice

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/decorationservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

func PrepareStyles(db *gorm.DB) error { return db.Transaction(decorationservice.InstallMallStylesTx) }

func (svc *Service) Buy(ctx context.Context, uid uint64, sku, key string) (s.Order, error) {
	if err := svc.eligible(ctx, uid); err != nil {
		return s.Order{}, err
	}
	if strings.TrimSpace(key) == "" || len(key) > 100 {
		return s.Order{}, s.ErrInvalid
	}
	return svc.process(ctx, s.MallRequest{Action: s.Begin, Key: fmt.Sprintf("buy:%d:%s", uid, key), UserID: uid, SKU: sku})
}

// Grant and Refund require a staff actor resolved by the operator entrypoint.
// No customer-facing route accepts an actor, grant source or price.
func (svc *Service) Grant(ctx context.Context, uid uint64, sku, key string, actor uint64, reason string) (s.Order, error) {
	if uid == 0 || actor == 0 || strings.TrimSpace(key) == "" {
		return s.Order{}, s.ErrInvalid
	}
	return svc.process(ctx, s.MallRequest{Action: s.Grant, Key: "grant:" + key, UserID: uid, SKU: sku, ActorID: actor, Reason: reason})
}

func (svc *Service) Refund(ctx context.Context, uid uint64, key string, actor uint64, reason string) error {
	_, err := svc.process(ctx, s.MallRequest{Action: s.RequestRefund, Key: key, UserID: uid, ActorID: actor, Reason: reason})
	return err
}

func (svc *Service) process(ctx context.Context, r s.MallRequest) (s.Order, error) {
	result, err := svc.Mall(ctx, r)
	if err != nil {
		return s.Order{}, err
	}
	if result.Order == nil || result.Order.UserID != r.UserID {
		return s.Order{}, s.ErrConflict
	}
	return svc.fulfil(ctx, *result.Order)
}

func (svc *Service) fulfil(ctx context.Context, o s.Order) (s.Order, error) {
	for range 4 {
		r := s.MallRequest{Key: o.Key, UserID: o.UserID}
		switch o.Status {
		case s.Awaiting:
			if err := svc.eligible(ctx, o.UserID); err != nil {
				return o, err
			}
			result, err := svc.Credit(ctx, s.CreditRequest{Action: s.Purchase, Key: o.Key, UserID: o.UserID, Amount: o.Price})
			if err != nil {
				return o, err
			}
			switch result.Status {
			case s.Booked:
				r.Action = s.Capture
			case s.Declined:
				r.Action = s.Decline
			default:
				return o, s.ErrConflict
			}
		case s.Paid, s.Revoking:
			if err := svc.deliver(ctx, o, o.Status == s.Revoking); err != nil {
				return o, err
			}
			if o.Status == s.Paid {
				r.Action = s.Deliver
			} else {
				r.Action = s.Revoke
			}
		case s.Refunding:
			if o.Price > 0 {
				result, err := svc.Credit(ctx, s.CreditRequest{Action: s.Refund, Key: o.Key, UserID: o.UserID, ActorID: o.ActorID, Reason: o.Reason})
				if err != nil {
					return o, err
				}
				if result.Status != s.Booked {
					return o, s.ErrConflict
				}
			}
			r.Action = s.FinishRefund
		case s.Declined, s.Delivered, s.Refunded:
			return o, nil
		default:
			return o, s.ErrInvalid
		}
		result, err := svc.Mall(ctx, r)
		if err != nil {
			return o, err
		}
		if result.Order == nil || result.Order.Key != o.Key || result.Order.UserID != o.UserID {
			return o, s.ErrConflict
		}
		o = *result.Order
	}
	return o, s.ErrConflict
}

func (svc *Service) deliver(ctx context.Context, o s.Order, revoke bool) error {
	return svc.DB.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		receipt := rewardevent.Delivery{Key: o.Key, UserID: o.UserID, SKU: o.SKU}
		if err := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&receipt).Error; err != nil {
			return err
		}
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("key = ?", o.Key).Take(&receipt).Error; err != nil {
			return err
		}
		if receipt.UserID != o.UserID || receipt.SKU != o.SKU {
			return s.ErrConflict
		}
		if receipt.RevokedAt != nil {
			if revoke {
				return nil
			}
			return s.ErrConflict
		}
		if !revoke && receipt.GrantedAt != nil {
			return nil
		}
		column, key := "granted_at", "mall:grant:"
		if revoke {
			column, key = "revoked_at", "mall:revoke:"
		}
		if !revoke || receipt.GrantedAt != nil {
			reason := o.Reason
			if reason == "" {
				reason = "mall order " + o.Key
			}
			input := decorationservice.Adjustment{UserID: o.UserID, Code: o.SKU, RequestKey: key + o.Key, Reason: reason}
			if err := decorationservice.AdjustTx(tx, o.ActorID, "credit", input, revoke); err != nil {
				return err
			}
		}
		return tx.Model(&receipt).Update(column, time.Now().UTC()).Error
	})
}

// A disabled style or a timeout never blocks recovery of unrelated orders.
func (svc *Service) RecoverOrders(ctx context.Context) error {
	var before uint64
	var failures []error
	for {
		result, err := svc.Mall(ctx, s.MallRequest{Action: s.ListPending, Before: before})
		if err != nil {
			return errors.Join(append(failures, err)...)
		}
		for _, o := range result.Orders {
			if _, err := svc.fulfil(ctx, o); err != nil {
				failures = append(failures, fmt.Errorf("recover order %d: %w", o.ID, err))
			}
			before = o.ID
		}
		if len(result.Orders) < 100 {
			return errors.Join(failures...)
		}
	}
}
