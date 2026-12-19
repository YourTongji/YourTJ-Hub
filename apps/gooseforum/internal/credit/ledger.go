// Package credit owns the Credit ledger. The Hub and Mall databases are never
// attached to this connection. A zero account is the sole system counterparty.
package credit

import (
	"context"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"slices"
	"strings"
	"time"

	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

type account struct {
	UserID  uint64 `gorm:"primaryKey;autoIncrement:false"`
	Balance int64  `gorm:"not null"`
}

type journal struct {
	ID          uint64    `gorm:"primaryKey"`
	OpKey       string    `gorm:"uniqueIndex;size:220;not null"`
	RequestHash string    `gorm:"size:64;not null"`
	UserID      uint64    `gorm:"not null;index:credit_day,priority:1"`
	ActorID     uint64    `gorm:"not null"`
	Action      string    `gorm:"size:32;not null"`
	Kind        string    `gorm:"size:32;not null;index:credit_day,priority:3"`
	Day         string    `gorm:"size:10;index:credit_day,priority:2"`
	Version     string    `gorm:"size:32;not null"`
	Status      string    `gorm:"size:16;not null"`
	Reason      string    `gorm:"size:512"`
	OriginalID  *uint64   `gorm:"uniqueIndex"`
	OccurredAt  time.Time `gorm:"not null"`
	CreatedAt   time.Time `gorm:"not null"`
}

type posting struct {
	JournalID uint64 `gorm:"primaryKey;autoIncrement:false"`
	UserID    uint64 `gorm:"primaryKey;autoIncrement:false;index:credit_wallet_history,priority:1"`
	Delta     int64  `gorm:"not null;check:nonzero_movement,delta <> 0"`
}

func (account) TableName() string { return "credit_accounts" }
func (journal) TableName() string { return "credit_journals" }
func (posting) TableName() string { return "credit_postings" }

func Migrate(db *gorm.DB) error {
	return db.Transaction(func(tx *gorm.DB) error {
		if err := tx.AutoMigrate(&account{}, &journal{}, &posting{}); err != nil {
			return err
		}
		return installGuards(tx)
	})
}

type Ledger struct{ db *gorm.DB }

func New(db *gorm.DB) *Ledger { return &Ledger{db: db} }

// Only a service deployment explicitly configured with this policy can open.
// Amounts and caps are never read from a user's request or current balance.
type rewardRule struct{ value, limit int64 }

var rules = map[string]rewardRule{
	s.Registration: {100, 1}, s.CheckIn: {2, 1}, s.Topic: {10, 2}, s.Reply: {2, 5},
	s.Course: {5, 0}, s.Wiki: {10, 0}, s.Report: {5, 1},
}

const maxValue int64 = 1_000_000_000_000

func validReason(r s.CreditRequest) bool {
	return r.ActorID != 0 && strings.TrimSpace(r.Reason) != "" && len(r.Reason) <= 512
}

func (l *Ledger) Do(ctx context.Context, r s.CreditRequest) (res s.CreditResult, err error) {
	db := l.db.WithContext(ctx)
	switch r.Action {
	case s.Reconcile:
		return reconcile(db)
	case s.Audit:
		return audit(db, r)
	case s.Statement:
		return statement(db, r)
	}
	if r.UserID == 0 || len(r.Key) > 180 || strings.TrimSpace(r.Key) == "" || r.Amount < -maxValue || r.Amount > maxValue || r.Prestige < -maxValue || r.Prestige > maxValue || len(r.Reason) > 512 || len(r.Kind) > 32 {
		return res, s.ErrInvalid
	}
	err = db.Transaction(func(tx *gorm.DB) error {
		ids := []uint64{r.UserID}
		if r.Action == s.Heat {
			if r.AuthorID == 0 || !s.ValidHeat(r.Amount) {
				return s.ErrInvalid
			}
			if r.AuthorID != r.UserID {
				ids = append(ids, r.AuthorID)
			}
		}
		if r.Action == s.Refund && r.Kind == s.Heat {
			// Pre-read the immutable original to lock both sides before reversing.
			var author uint64
			if err := tx.Table("credit_postings AS p").Joins("JOIN credit_journals AS j ON p.journal_id=j.id").
				Select("p.user_id").Where("j.op_key=? AND j.user_id=? AND p.user_id NOT IN ?", s.Heat+":"+r.Key, r.UserID, []uint64{0, r.UserID}).Limit(1).Scan(&author).Error; err != nil {
				return err
			}
			if author != 0 {
				ids = append(ids, author)
			}
		}
		// All paths lock the human participants in the same order. The system
		// counterparty is updated last and never acquires a new participant lock.
		slices.Sort(ids)
		var balance int64
		for _, id := range ids {
			a := account{UserID: id}
			if err := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&a).Error; err != nil {
				return err
			}
			if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("user_id = ?", id).Take(&a).Error; err != nil {
				return err
			}
			if id == r.UserID {
				balance = a.Balance
			}
		}
		if err := tx.Clauses(clause.OnConflict{DoNothing: true}).Create(&account{}).Error; err != nil {
			return err
		}
		key := r.Action + ":" + r.Key
		if r.Action == s.Opening {
			key = fmt.Sprintf("opening:%d", r.UserID)
		}
		encoded, err := json.Marshal(r)
		if err != nil {
			return s.ErrInvalid
		}
		hash := fmt.Sprintf("%x", sha256.Sum256(encoded))
		existing, err := lookup(tx, key, r.UserID)
		if err != nil {
			return err
		}
		if existing.ID != 0 {
			if existing.RequestHash != hash {
				return s.ErrConflict
			}
			res.Status = existing.Status
			return nil
		}
		j := journal{OpKey: key, RequestHash: hash, UserID: r.UserID, ActorID: r.ActorID, Action: r.Action, Kind: r.Action, Status: s.Booked, Version: s.PolicyVersion, OccurredAt: r.OccurredAt.UTC(), Reason: r.Reason}
		if j.OccurredAt.IsZero() {
			j.OccurredAt = time.Now().UTC()
		}
		j.Day = s.ShanghaiDay(j.OccurredAt)
		if err := settle(tx, r, &j, balance); err != nil {
			return err
		}
		res.Status = j.Status
		return nil
	})
	return
}

func lookup(tx *gorm.DB, key string, uid uint64) (j journal, err error) {
	err = tx.Where("op_key = ?", key).Limit(1).Find(&j).Error
	if err == nil && j.ID != 0 && j.UserID != uid {
		return j, s.ErrConflict
	}
	return
}

func settle(tx *gorm.DB, r s.CreditRequest, j *journal, balance int64) error {
	switch r.Action {
	case s.Opening:
		if strings.TrimSpace(r.Reason) == "" {
			return s.ErrInvalid
		}
		var n int64
		if err := tx.Model(&journal{}).Where("user_id = ? AND status = ?", r.UserID, s.Booked).Count(&n).Error; err != nil {
			return err
		}
		if n != 0 {
			return s.ErrConflict
		}
		if err := transfer(tx, j, r.Amount); err != nil {
			return err
		}
		if extra := max(r.Amount, r.Prestige) - r.Amount; extra > 0 {
			compensation := *j
			compensation.ID = 0
			compensation.OpKey = fmt.Sprintf("compensation:%d", r.UserID)
			compensation.Kind = "compensation"
			return transfer(tx, &compensation, extra)
		}
		return nil
	case s.Reward:
		return award(tx, j, r)
	case s.Withdraw, s.Refund:
		return reverse(tx, j, r)
	case s.Purchase, s.Heat:
		if r.Amount <= 0 {
			return s.ErrInvalid
		}
		if balance < r.Amount {
			j.Status = s.Declined
			return record(tx, j, nil)
		}
		if r.Action == s.Purchase {
			return transfer(tx, j, -r.Amount)
		}
		// v1 credits the author 10% from this purchase, even for self-heating.
		share := r.Amount / 10
		changes := map[uint64]int64{0: r.Amount - share, r.UserID: -r.Amount}
		changes[r.AuthorID] += share
		return record(tx, j, changes)
	case s.Adjustment:
		if !validReason(r) || r.Amount == 0 {
			return s.ErrInvalid
		}
		return transfer(tx, j, r.Amount)
	case s.Ticket, s.Resolve:
		if !validReason(r) {
			return s.ErrInvalid
		}
		if r.Action == s.Resolve {
			opened, err := lookup(tx, s.Ticket+":"+r.Key, r.UserID)
			if err != nil {
				return err
			}
			if opened.ID == 0 {
				return s.ErrInvalid
			}
		}
		return record(tx, j, nil)
	default:
		return s.ErrInvalid
	}
}

func award(tx *gorm.DB, j *journal, r s.CreditRequest) error {
	rule, ok := rules[r.Kind]
	if !ok || r.OccurredAt.IsZero() {
		return s.ErrInvalid
	}
	j.Kind = r.Kind
	void, err := lookup(tx, s.Withdraw+":"+r.Key, r.UserID)
	if err != nil {
		return err
	}
	if void.ID != 0 {
		if void.Kind != r.Kind {
			return s.ErrConflict
		}
		j.Status = s.Cancelled
		return record(tx, j, nil)
	}
	if rule.limit > 0 {
		var n int64
		q := tx.Model(&journal{}).Where("user_id = ? AND status = ?", r.UserID, s.Booked)
		if r.Kind == s.Registration {
			q = q.Where("(kind = ? OR kind = ?)", s.Registration, s.Opening)
		} else {
			q = q.Where("day = ? AND action = ? AND kind = ?", j.Day, s.Reward, r.Kind)
		}
		if err := q.Count(&n).Error; err != nil {
			return err
		}
		if n >= rule.limit {
			j.Status = s.Limited
			return record(tx, j, nil)
		}
	}
	return transfer(tx, j, rule.value)
}

func reverse(tx *gorm.DB, j *journal, r s.CreditRequest) error {
	action := s.Reward
	if r.Action == s.Refund && r.Kind == s.Heat && r.Reason == "boost unavailable" && r.ActorID == 0 {
		action = s.Heat
	} else if r.Action == s.Refund {
		if !validReason(r) {
			return s.ErrInvalid
		}
		action = s.Purchase
	} else {
		if _, ok := rules[r.Kind]; !ok {
			return s.ErrInvalid
		}
		j.Kind = r.Kind
	}
	original, err := lookup(tx, action+":"+r.Key, r.UserID)
	if err != nil {
		return err
	}
	if original.ID == 0 || original.Status != s.Booked {
		if r.Action == s.Refund {
			return s.ErrConflict
		}
		j.Status = s.Cancelled
		return record(tx, j, nil)
	}
	if r.Action == s.Withdraw && original.Kind != r.Kind {
		return s.ErrConflict
	}
	j.OriginalID = &original.ID
	var entries []posting
	if err := tx.Where("journal_id = ?", original.ID).Find(&entries).Error; err != nil {
		return err
	}
	if len(entries) != 2 && (action != s.Heat || len(entries) != 3) {
		return s.ErrConflict
	}
	changes := make(map[uint64]int64)
	for _, p := range entries {
		changes[p.UserID] = -p.Delta
	}
	return record(tx, j, changes)
}

func transfer(tx *gorm.DB, j *journal, delta int64) error {
	if delta == 0 {
		return record(tx, j, nil)
	}
	return record(tx, j, map[uint64]int64{j.UserID: delta, 0: -delta})
}

func record(tx *gorm.DB, j *journal, changes map[uint64]int64) error {
	var sum int64
	ids := make([]uint64, 0, len(changes))
	for id, delta := range changes {
		if delta == 0 {
			return s.ErrInvalid
		}
		sum += delta
		if id != 0 {
			ids = append(ids, id)
		}
	}
	if sum != 0 {
		return s.ErrConflict
	}
	if err := tx.Create(j).Error; err != nil {
		if errors.Is(err, gorm.ErrDuplicatedKey) {
			return s.ErrConflict
		}
		return err
	}
	if len(changes) == 0 {
		return nil
	}
	slices.Sort(ids)
	if _, ok := changes[0]; ok {
		ids = append(ids, 0)
	}
	for _, id := range ids {
		delta := changes[id]
		if err := tx.Create(&posting{JournalID: j.ID, UserID: id, Delta: delta}).Error; err != nil {
			return err
		}
		q := tx.Model(&account{}).Where("user_id = ?", id)
		if delta > 0 {
			q = q.Where("balance <= ?", math.MaxInt64-delta)
		} else {
			q = q.Where("balance >= ?", math.MinInt64-delta)
		}
		result := q.UpdateColumn("balance", gorm.Expr("balance + ?", delta))
		if result.Error != nil {
			return result.Error
		}
		if result.RowsAffected != 1 {
			return s.ErrConflict
		}
	}
	return nil
}
