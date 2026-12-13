package inboxmailservice

import (
	"database/sql"
	"strings"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

type Exclusions struct {
	Deleted int64 `json:"deleted"`
	Bots    int64 `json:"bots"`
}

type AudiencePreview struct {
	EvaluationAt time.Time  `json:"evaluationAt"`
	Count        int64      `json:"count"`
	Sample       []uint64   `json:"sample"`
	Excluded     Exclusions `json:"excluded"`
}

var sqliteAudienceTimes = strings.NewReplacer(
	"u.created_at", "julianday(u.created_at)",
	"s.last_active_time", "julianday(s.last_active_time)",
	"b.granted_at", "julianday(b.granted_at)",
	"b.revoked_at", "julianday(b.revoked_at)",
)

func (p *AudiencePlan) candidates(db *gorm.DB) *gorm.DB {
	// SQLite compares timestamp strings lexically. Account rows can be written
	// in the server's local zone while scheduled campaigns always use UTC.
	// Normalize only the registry's fixed date expressions, never user input.
	predicate := "u.created_at <= ? AND (" + p.predicate + ")"
	args := append([]any{p.at}, p.args...)
	if db.Dialector.Name() == "sqlite" {
		predicate = sqliteAudienceTimes.Replace(predicate)
		for i, v := range args {
			if at, ok := v.(time.Time); ok {
				args[i] = gorm.Expr("julianday(?)", at)
			}
		}
	}
	q := db.Table("users AS u")
	if p.needStats {
		q = q.Joins("LEFT JOIN user_statistics s ON s.user_id=u.id")
	}
	if p.needPoints {
		q = q.Joins("LEFT JOIN user_points p ON p.user_id=u.id")
	}
	return q.Where(predicate, args...)
}

func (p *AudiencePlan) eligible(db *gorm.DB) *gorm.DB {
	q := p.candidates(db).Where("u.deleted_at IS NULL")
	if !p.includeBots {
		q = q.Where("u.actor_type = ?", users.ActorTypeHuman)
	}
	return q
}

// Account closure takes an exclusive user lock before erasing mailbox rows.
// Share only the user side of any outer joins, never the optional stats table.
// This is used for materialization only. Preview remains a non-locking read.
func lockRecipients(tx *gorm.DB) *gorm.DB {
	return tx.Clauses(clause.Locking{Strength: "SHARE", Table: clause.Table{Name: "u"}})
}

// Batch advances by primary key so retries can resume at the last committed ID.
// Both preview samples and the dispatch worker go through this entry point.
func (p *AudiencePlan) Batch(db *gorm.DB, after uint64, limit int) ([]uint64, error) {
	if limit < 1 || limit > MaxAudienceBatch || p.predicate == "" {
		return nil, ErrInvalidAudience
	}
	ids := make([]uint64, 0, limit)
	err := p.eligible(db).Where("u.id > ?", after).Order("u.id ASC").Limit(limit).Pluck("u.id", &ids).Error
	return ids, err
}

func (p *AudiencePlan) Count(db *gorm.DB) (int64, error) {
	if p.predicate == "" {
		return 0, ErrInvalidAudience
	}
	var count int64
	err := p.eligible(db).Count(&count).Error
	return count, err
}

// Preview reports exclusions among matching candidates. Deleted bots count
// only once. Never select usernames, emails, password material or badge data.
func (p *AudiencePlan) Preview(db *gorm.DB) (AudiencePreview, error) {
	if p.predicate == "" {
		return AudiencePreview{}, ErrInvalidAudience
	}
	result := AudiencePreview{EvaluationAt: p.at}
	err := db.Transaction(func(tx *gorm.DB) error {
		var totals struct{ Total, Deleted, Bots int64 }
		err := p.candidates(tx).Select(`COUNT(*) AS total,
   COUNT(CASE WHEN u.deleted_at IS NOT NULL THEN 1 END) AS deleted,
   COUNT(CASE WHEN u.deleted_at IS NULL AND u.actor_type <> ? THEN 1 END) AS bots`, users.ActorTypeHuman).Scan(&totals).Error
		if err != nil {
			return err
		}
		result.Excluded.Deleted = totals.Deleted
		if !p.includeBots {
			result.Excluded.Bots = totals.Bots
		}
		result.Count = totals.Total - result.Excluded.Deleted - result.Excluded.Bots
		result.Sample, err = p.Batch(tx, 0, AudienceSampleSize)
		return err
	}, &sql.TxOptions{Isolation: sql.LevelRepeatableRead, ReadOnly: true})
	return result, err
}
