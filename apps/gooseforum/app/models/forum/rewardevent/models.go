// Package rewardevent owns transactional Hub event and fulfilment receipts.
// No Credit balance, Mall inventory or equipped style is projected here.
package rewardevent

import "time"

// Delivery fences a delayed paid response against a concurrent refund.
type Delivery struct {
	Key       string `gorm:"primaryKey;size:64"`
	UserID    uint64 `gorm:"not null;index"`
	SKU       string `gorm:"size:64;not null"`
	GrantedAt *time.Time
	RevokedAt *time.Time
}

func (Delivery) TableName() string { return "reward_deliveries" }

// Batch ID 1 permanently binds a deployment to one reviewed opening snapshot.
type Batch struct {
	ID        uint64    `gorm:"primaryKey;autoIncrement:false"`
	Digest    string    `gorm:"size:64;not null"`
	ActorID   uint64    `gorm:"not null"`
	Cutoff    time.Time `gorm:"not null"`
	Version   uint64    `gorm:"not null"`
	Policy    string    `gorm:"size:32;not null"`
	Ready     bool      `gorm:"not null"`
	CreatedAt time.Time
}

func (Batch) TableName() string { return "reward_batches" }

type Snapshot struct {
	UserID   uint64 `gorm:"primaryKey;autoIncrement:false"`
	Digest   string `gorm:"size:64;not null"`
	Points   int64
	Prestige int64
	Sponsor  bool
	Activity *time.Time
	Backfill int64
	Settled  bool `gorm:"index;not null"`
}

func (Snapshot) TableName() string { return "reward_snapshots" }

type Boost struct {
	ID        uint64    `gorm:"primaryKey"`
	Key       string    `gorm:"uniqueIndex;size:160;not null"`
	UserID    uint64    `gorm:"not null"`
	AuthorID  uint64    `gorm:"not null"`
	TopicID   uint64    `gorm:"not null;index"`
	Amount    int64     `gorm:"not null"`
	Status    string    `gorm:"size:24;not null;index:reward_boost_pending,priority:1"`
	ExpiresAt time.Time `gorm:"index:reward_boost_pending,priority:2"`
	CreatedAt time.Time
}

func (Boost) TableName() string { return "reward_boosts" }

// Decision records staff evidence for Hub operations. Credit journal entries
// and Mall transitions carry their own actor and reason in their owner stores.
type Decision struct {
	Key         string `gorm:"primaryKey;size:128"`
	Fingerprint string `gorm:"size:64;not null"`
	ActorID     uint64 `gorm:"not null"`
	Action      string `gorm:"size:32;not null"`
	FactID      uint64 `gorm:"not null;index"`
	Reason      string `gorm:"size:512;not null"`
	CreatedAt   time.Time
}

func (Decision) TableName() string { return "reward_decisions" }
