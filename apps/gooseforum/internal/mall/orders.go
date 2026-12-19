// Package mall is the sole owner of products, payment and fulfilment state.
// It does not maintain a second set of the account's equipped decorations.
package mall

import (
	"context"
	"crypto/rand"
	"strings"
	"time"

	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

type product struct {
	SKU       string `gorm:"primaryKey;size:64"`
	Price     int64  `gorm:"not null"`
	GrantOnly bool   `gorm:"not null"`
	Position  int    `gorm:"not null"`
}

type order struct {
	ID        uint64 `gorm:"primaryKey"`
	Key       string `gorm:"size:64;not null;uniqueIndex"`
	UserID    uint64 `gorm:"index;not null"`
	SKU       string `gorm:"size:64;not null"`
	Price     int64  `gorm:"not null"`
	Version   string `gorm:"size:32;not null"`
	Status    string `gorm:"size:24;not null;index"`
	ActorID   uint64
	Reason    string `gorm:"size:512"`
	CreatedAt time.Time
	UpdatedAt time.Time
}

// One slot per permanent product serializes concurrent orders. Every client
// request key also receives a receipt, including taps coalesced into one order.
type slot struct {
	UserID  uint64 `gorm:"primaryKey;autoIncrement:false"`
	SKU     string `gorm:"primaryKey;size:64"`
	OrderID uint64
}

type audit struct {
	ID         uint64  `gorm:"primaryKey"`
	RequestKey *string `gorm:"size:180;uniqueIndex"`
	OrderID    uint64  `gorm:"index;not null"`
	UserID     uint64  `gorm:"not null"`
	SKU        string  `gorm:"size:64"`
	Action     string  `gorm:"size:32"`
	ActorID    uint64
	Reason     string `gorm:"size:512"`
	Status     string `gorm:"size:24"`
	CreatedAt  time.Time
}

func (product) TableName() string { return "mall_products" }
func (order) TableName() string   { return "mall_orders" }
func (slot) TableName() string    { return "mall_slots" }
func (audit) TableName() string   { return "mall_audits" }

func Migrate(db *gorm.DB) error {
	return db.Transaction(func(tx *gorm.DB) error {
		if err := tx.AutoMigrate(&product{}, &order{}, &slot{}, &audit{}); err != nil {
			return err
		}
		catalog := []product{
			{SKU: s.Basic, Price: 100, Position: 1},
			{SKU: s.Advanced, Price: 500, Position: 2},
			{SKU: s.Supporter, GrantOnly: true, Position: 3},
		}
		return tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&catalog).Error
	})
}

type Store struct{ db *gorm.DB }

func New(db *gorm.DB) *Store { return &Store{db} }
func (o order) public() s.Order {
	return s.Order{ID: o.ID, Key: o.Key, UserID: o.UserID, SKU: o.SKU, Price: o.Price, Status: o.Status, ActorID: o.ActorID, Reason: o.Reason}
}

func (m *Store) Do(ctx context.Context, r s.MallRequest) (result s.MallResult, err error) {
	db := m.db.WithContext(ctx)
	switch r.Action {
	case s.Audit:
		if r.ActorID == 0 {
			return result, s.ErrInvalid
		}
		q := db.Table("mall_audits a").Joins("JOIN mall_orders o ON o.id=a.order_id").Select("a.id,a.user_id,a.actor_id,o.key,a.action,a.reason,a.status,o.version,a.created_at AS at")
		if r.Before > 0 {
			q = q.Where("a.id < ?", r.Before)
		}
		if r.UserID > 0 {
			q = q.Where("a.user_id = ?", r.UserID)
		}
		err = q.Order("a.id DESC").Limit(100).Scan(&result.Records).Error
		return result, err
	case s.ListPending, s.Catalog:
		var rows []order
		q := db.Model(&order{})
		if r.Action == s.Catalog {
			if r.UserID == 0 {
				return result, s.ErrInvalid
			}
			if err := db.Model(&product{}).Order("position").Find(&result.Products).Error; err != nil {
				return result, err
			}
			q = q.Where("user_id = ? AND status NOT IN ?", r.UserID, []string{s.Declined, s.Refunded})
		} else {
			q = q.Where("status IN ?", []string{s.Awaiting, s.Paid, s.Revoking, s.Refunding})
		}
		if r.Before != 0 {
			q = q.Where("id < ?", r.Before)
		}
		if err := q.Order("id DESC").Limit(100).Find(&rows).Error; err != nil {
			return result, err
		}
		for _, o := range rows {
			result.Orders = append(result.Orders, o.public())
		}
		return result, nil
	}
	if r.UserID == 0 || strings.TrimSpace(r.Key) == "" || len(r.Key) > 180 || len(r.Reason) > 512 {
		return result, s.ErrInvalid
	}
	var o order
	err = db.Transaction(func(tx *gorm.DB) error {
		if r.Action == s.Begin || r.Action == s.Grant {
			return start(tx, r, &o)
		}
		return advance(tx, r, &o)
	})
	if err != nil {
		return result, err
	}
	v := o.public()
	result.Order = &v
	return result, nil
}

func admin(r s.MallRequest) bool { return r.ActorID != 0 && strings.TrimSpace(r.Reason) != "" }
func start(tx *gorm.DB, r s.MallRequest, o *order) error {
	var p product
	if err := tx.Where("sku = ?", r.SKU).Limit(1).Find(&p).Error; err != nil {
		return err
	}
	if p.SKU == "" || r.Action == s.Grant && !admin(r) || r.Action == s.Begin && (p.GrantOnly || p.Price <= 0 || r.ActorID != 0) {
		return s.ErrInvalid
	}
	active := slot{UserID: r.UserID, SKU: r.SKU}
	if err := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&active).Error; err != nil {
		return err
	}
	if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("user_id = ? AND sku = ?", r.UserID, r.SKU).Take(&active).Error; err != nil {
		return err
	}
	var old audit
	if err := tx.Where("request_key = ?", r.Key).Limit(1).Find(&old).Error; err != nil {
		return err
	}
	if old.ID != 0 {
		if old.UserID != r.UserID || old.SKU != r.SKU || old.Action != r.Action || old.ActorID != r.ActorID || old.Reason != r.Reason {
			return s.ErrConflict
		}
		return tx.Take(o, old.OrderID).Error
	}
	if active.OrderID == 0 {
		*o = order{UserID: r.UserID, SKU: r.SKU, Key: rand.Text(), Version: s.PolicyVersion, Price: p.Price, Status: s.Awaiting, ActorID: r.ActorID, Reason: r.Reason}
		if r.Action == s.Grant {
			o.Price = 0
			o.Status = s.Paid
		}
		if err := tx.Create(o).Error; err != nil {
			return err
		}
		if err := tx.Model(&active).Update("order_id", o.ID).Error; err != nil {
			return err
		}
	} else {
		if err := tx.Take(o, active.OrderID).Error; err != nil {
			return err
		}
	}
	return logTransition(tx, r, o, &r.Key)
}

func logTransition(tx *gorm.DB, r s.MallRequest, o *order, requestKey *string) error {
	return tx.Create(&audit{RequestKey: requestKey, OrderID: o.ID, UserID: o.UserID, SKU: o.SKU, Action: r.Action, Status: o.Status, ActorID: r.ActorID, Reason: r.Reason}).Error
}

// No transition performs network IO. Hub acknowledges each external effect
// only after its own idempotent payment, grant, revoke or refund commits.
func advance(tx *gorm.DB, r s.MallRequest, o *order) error {
	if err := tx.Where("key = ? AND user_id = ?", r.Key, r.UserID).Limit(1).Find(o).Error; err != nil {
		return err
	}
	if o.ID == 0 {
		return s.ErrInvalid
	}
	var active slot
	if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("user_id = ? AND sku = ?", o.UserID, o.SKU).Take(&active).Error; err != nil {
		return err
	}
	if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Take(o, o.ID).Error; err != nil {
		return err
	}
	var next string
	switch r.Action {
	case s.Capture:
		next = s.Paid
	case s.Decline:
		next = s.Declined
	case s.Deliver:
		next = s.Delivered
	case s.RequestRefund:
		if !admin(r) {
			return s.ErrInvalid
		}
		next = s.Revoking
	case s.Revoke:
		next = s.Refunding
	case s.FinishRefund:
		next = s.Refunded
	default:
		return s.ErrInvalid
	}
	if r.Action == s.RequestRefund && (o.Status == s.Revoking || o.Status == s.Refunding || o.Status == s.Refunded) {
		if r.ActorID != o.ActorID || r.Reason != o.Reason {
			return s.ErrConflict
		}
		return nil
	}
	if next == o.Status {
		return nil
	}
	if active.OrderID != o.ID {
		return s.ErrConflict
	}
	ok := o.Status == s.Awaiting && (next == s.Paid || next == s.Declined) ||
		o.Status == s.Paid && next == s.Delivered ||
		(o.Status == s.Paid || o.Status == s.Delivered) && next == s.Revoking ||
		o.Status == s.Revoking && next == s.Refunding ||
		o.Status == s.Refunding && next == s.Refunded
	if !ok {
		return s.ErrConflict
	}
	o.Status = next
	if next == s.Revoking {
		o.ActorID = r.ActorID
		o.Reason = r.Reason
	}
	if err := tx.Save(o).Error; err != nil {
		return err
	}
	if next == s.Declined || next == s.Refunded {
		if err := tx.Model(&active).Update("order_id", 0).Error; err != nil {
			return err
		}
	}
	return logTransition(tx, r, o, nil)
}
