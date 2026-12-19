package rewardevent

import (
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

const (
	Pending = "pending"
	Done    = "done"
	Failed  = "failed"
)

// Source is the immutable business key. Revocations advance the revision and
// invalidate the lease, even when the positive message has not been delivered.
type Fact struct {
	PostID       uint64    `gorm:"index"`
	ID           uint64    `gorm:"primaryKey"`
	Source       string    `gorm:"uniqueIndex;size:180;not null"`
	UserID       uint64    `gorm:"index;not null"`
	TopicID      uint64    `gorm:"index"`
	Kind         string    `gorm:"size:32;not null"`
	OccurredAt   time.Time `gorm:"not null"`
	RevokedAt    *time.Time
	Revision     uint64    `gorm:"not null"`
	Status       string    `gorm:"size:16;index:reward_due,priority:1"`
	NextTry      time.Time `gorm:"index:reward_due,priority:2"`
	Attempts     int
	Lease        string `gorm:"size:64"`
	LastError    string `gorm:"size:80"`
	XPStatus     string `gorm:"size:32"`
	CreditStatus string `gorm:"size:32"`
}

func (Fact) TableName() string { return "reward_facts" }

type Activity struct {
	UserID  uint64    `gorm:"primaryKey;autoIncrement:false"`
	Day     string    `gorm:"size:10;not null"`
	LastAt  time.Time `gorm:"not null"`
	Seconds int       `gorm:"not null"`
}

func (Activity) TableName() string { return "reward_activity" }

func ContentTx(tx *gorm.DB, kind string, id, userID, topicID uint64, withdraw bool) error {
	return RecordTx(tx, Fact{Kind: kind, Source: fmt.Sprint(id), UserID: userID, TopicID: topicID, OccurredAt: time.Now()}, withdraw)
}

func RecordTx(tx *gorm.DB, f Fact, withdraw bool) error {
	if !economyconfig.Enabled() {
		return nil
	}
	if f.UserID == 0 || f.OccurredAt.IsZero() || strings.TrimSpace(f.Source) == "" || len(f.Source)+len(f.Kind) >= 180 {
		return s.ErrInvalid
	}
	switch f.Kind {
	case s.Registration, s.Reply, s.Topic, s.Like, s.Bookmark, s.Course, s.Wiki, s.Report, s.CheckIn:
	default:
		return s.ErrInvalid
	}
	f.Source = f.Kind + ":" + f.Source
	f.OccurredAt = f.OccurredAt.UTC()
	f.Revision = 1
	f.Status = Pending
	f.NextTry = time.Now().UTC()
	if withdraw {
		f.RevokedAt = &f.OccurredAt
	}
	inserted := tx.Clauses(clause.OnConflict{Columns: []clause.Column{{Name: "source"}}, DoNothing: true}).Create(&f)
	if inserted.Error != nil || inserted.RowsAffected > 0 {
		return inserted.Error
	}
	var current Fact
	if err := tx.Where("source = ?", f.Source).Take(&current).Error; err != nil {
		return err
	}
	if current.UserID != f.UserID || current.Kind != f.Kind {
		return s.ErrConflict
	}
	if !withdraw || current.RevokedAt != nil {
		return nil
	}
	return withdrawWhere(tx.Where("id = ?", current.ID), f.OccurredAt)
}

func withdrawWhere(tx *gorm.DB, at time.Time) error {
	return tx.Model(&Fact{}).Where("revoked_at IS NULL").Updates(map[string]any{
		"revoked_at": at, "revision": gorm.Expr("revision+1"), "status": Pending, "next_try": time.Now().UTC(),
		"lease": "", "attempts": 0, "last_error": "",
	}).Error
}

func WithdrawTopicTx(tx *gorm.DB, topicID, ownerID uint64) error {
	if !economyconfig.Enabled() {
		return nil
	}
	if topicID == 0 {
		return errors.New("missing reward topic")
	}
	if ownerID != 0 {
		if err := ContentTx(tx, s.Topic, topicID, ownerID, topicID, true); err != nil {
			return err
		}
	}
	return withdrawWhere(tx.Where("topic_id = ?", topicID), time.Now().UTC())
}

func WithdrawReplyTx(tx *gorm.DB, postID, uid uint64) error {
	if !economyconfig.Enabled() {
		return nil
	}
	if postID == 0 {
		return s.ErrInvalid
	}
	if uid != 0 {
		if err := ContentTx(tx, s.Reply, postID, uid, 0, true); err != nil {
			return err
		}
	}
	return withdrawWhere(tx.Where("post_id = ?", postID), time.Now().UTC())
}

func ReviewTx(tx *gorm.DB, uid, offering uint64, withdraw bool) error {
	if uid == 0 || offering == 0 {
		return nil
	}
	return RecordTx(tx, Fact{UserID: uid, Kind: s.Course, Source: fmt.Sprintf("%d:%d", uid, offering), OccurredAt: time.Now()}, withdraw)
}

// Only retract a prior grant on a moderation block. A post that has never
// been visible may still earn its first award after a later approval.
func BlockTx(tx *gorm.DB, topicID, postID uint64) error {
	if !economyconfig.Enabled() {
		return nil
	}
	if postID != 0 {
		var post struct {
			TopicID uint64
			PostNo  uint64
		}
		if err := tx.Table("posts").Select("topic_id,post_no").Where("id=?", postID).Take(&post).Error; err != nil {
			return err
		}
		if post.PostNo == 1 {
			return BlockTx(tx, post.TopicID, 0)
		}
		return withdrawWhere(tx.Where("source = ? OR post_id = ?", fmt.Sprintf("%s:%d", s.Reply, postID), postID), time.Now().UTC())
	}
	if topicID == 0 {
		return s.ErrInvalid
	}
	return withdrawWhere(tx.Where("topic_id = ?", topicID), time.Now().UTC())
}

// WithdrawFactTx is used by the audited operator correction workflow.
func WithdrawFactTx(tx *gorm.DB, id uint64) error {
	if id == 0 {
		return s.ErrInvalid
	}
	return withdrawWhere(tx.Where("id=?", id), time.Now().UTC())
}
