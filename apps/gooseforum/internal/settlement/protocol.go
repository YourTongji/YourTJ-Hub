// Package settlement contains the private, authenticated Hub-to-service protocol.
// Clients never supply actor IDs, grant reasons or a product's price to Hub.
package settlement

import (
	"context"
	"errors"
	"sync"
	"time"
	_ "time/tzdata"
)

var (
	ErrInvalid     = errors.New("invalid settlement request")
	ErrConflict    = errors.New("settlement request conflicts with a prior operation")
	ErrUnavailable = errors.New("settlement service unavailable")
)

const (
	PolicyVersion = "v1-20261013"
	Reward        = "reward"
	Withdraw      = "withdraw"
	Purchase      = "purchase"
	Heat          = "heat"
	Refund        = "refund"
	Opening       = "opening"
	Adjustment    = "adjustment"
	Statement     = "statement"
	Reconcile     = "reconcile"
	Ticket        = "ticket"
	Resolve       = "resolve"
	Audit         = "audit"
	Registration  = "registration"
	CheckIn       = "check_in"
	Topic         = "topic"
	Reply         = "reply"
	Course        = "course"
	Wiki          = "wiki"
	Report        = "report"
	Like          = "like"
	Bookmark      = "bookmark"

	Booked    = "booked"
	Declined  = "declined"
	Limited   = "limited"
	Cancelled = "cancelled"
)

type CreditRequest struct {
	Action     string    `json:"action"`
	Key        string    `json:"key,omitempty"`
	Kind       string    `json:"kind,omitempty"`
	UserID     uint64    `json:"userId,omitempty"`
	AuthorID   uint64    `json:"authorId,omitempty"`
	ActorID    uint64    `json:"actorId,omitempty"`
	Reason     string    `json:"reason,omitempty"`
	Amount     int64     `json:"amount,omitempty"`
	Prestige   int64     `json:"prestige,omitempty"`
	OccurredAt time.Time `json:"occurredAt,omitempty"`
	Before     uint64    `json:"before,omitempty"`
}

type Movement struct {
	ID    uint64    `json:"id"`
	Kind  string    `json:"kind"`
	Delta int64     `json:"delta"`
	At    time.Time `json:"at"`
}

type AuditRecord struct {
	Kind    string    `json:"kind,omitempty"`
	Delta   int64     `json:"delta"`
	ID      uint64    `json:"id"`
	UserID  uint64    `json:"userId"`
	ActorID uint64    `json:"actorId"`
	Key     string    `json:"key"`
	Action  string    `json:"action"`
	Reason  string    `json:"reason"`
	Status  string    `json:"status"`
	Version string    `json:"version"`
	At      time.Time `json:"at"`
}

type CreditResult struct {
	Status    string        `json:"status,omitempty"`
	Balance   int64         `json:"balance"`
	Movements []Movement    `json:"movements,omitempty"`
	Records   []AuditRecord `json:"records,omitempty"`
	Drift     int64         `json:"drift"`
	Total     int64         `json:"total"`
}

type Credit func(context.Context, CreditRequest) (CreditResult, error)

const (
	Catalog       = "catalog"
	Begin         = "begin"
	Grant         = "grant"
	ListPending   = "pending"
	Capture       = "capture"
	Decline       = "decline"
	Deliver       = "deliver"
	RequestRefund = "request_refund"
	Revoke        = "revoke"
	FinishRefund  = "finish_refund"

	Awaiting  = "awaiting"
	Paid      = "paid"
	Delivered = "delivered"
	Revoking  = "revoking"
	Refunding = "refunding"
	Refunded  = "refunded"
	Basic     = "frame_basic"
	Advanced  = "frame_advanced"
	Supporter = "frame_sponsor"
)

type MallRequest struct {
	Action  string `json:"action"`
	Key     string `json:"key,omitempty"`
	SKU     string `json:"sku,omitempty"`
	UserID  uint64 `json:"userId,omitempty"`
	ActorID uint64 `json:"actorId,omitempty"`
	Reason  string `json:"reason,omitempty"`
	Before  uint64 `json:"before,omitempty"`
}

type Product struct {
	SKU       string `json:"sku"`
	Price     int64  `json:"price"`
	GrantOnly bool   `json:"grantOnly"`
}

type Order struct {
	ID      uint64 `json:"id"`
	Key     string `json:"key"`
	UserID  uint64 `json:"userId"`
	SKU     string `json:"sku"`
	Price   int64  `json:"price"`
	Status  string `json:"status"`
	ActorID uint64 `json:"actorId"`
	Reason  string `json:"reason"`
}

type MallResult struct {
	Records  []AuditRecord `json:"records,omitempty"`
	Products []Product     `json:"products,omitempty"`
	Order    *Order        `json:"order,omitempty"`
	Orders   []Order       `json:"orders,omitempty"`
}

type Mall func(context.Context, MallRequest) (MallResult, error)

func ValidHeat(amount int64) bool { return amount == 10 || amount == 50 || amount == 100 }

// Reuse the immutable zone when scanning every public post in a snapshot.
var shanghai = sync.OnceValue(func() *time.Location {
	zone, err := time.LoadLocation("Asia/Shanghai")
	if err != nil {
		panic(err)
	} // zoneinfo is embedded in all three binaries.
	return zone
})

func ShanghaiDay(at time.Time) string {
	return at.In(shanghai()).Format(time.DateOnly)
}
