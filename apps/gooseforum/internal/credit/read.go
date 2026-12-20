package credit

import (
	"database/sql"

	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
)

func snapshot(db *gorm.DB, fn func(*gorm.DB) error) error {
	if db.Name() == "postgres" {
		return db.Transaction(fn, &sql.TxOptions{Isolation: sql.LevelRepeatableRead, ReadOnly: true})
	}
	return db.Transaction(fn)
}

func statement(db *gorm.DB, r s.CreditRequest) (result s.CreditResult, err error) {
	if r.UserID == 0 {
		return result, s.ErrInvalid
	}
	err = snapshot(db, func(tx *gorm.DB) error {
		if err := tx.Model(&account{}).Select("balance").Where("user_id = ?", r.UserID).Scan(&result.Balance).Error; err != nil {
			return err
		}
		q := tx.Table("credit_postings AS p").Joins("JOIN credit_journals AS j ON j.id = p.journal_id").
			Select("j.id, CASE WHEN j.action = 'withdraw' THEN 'withdraw' WHEN j.action = 'heat' AND p.delta > 0 THEN 'heat_share' ELSE j.kind END AS kind, p.delta, j.created_at AS at").
			Where("p.user_id = ?", r.UserID)
		if r.Before > 0 {
			q = q.Where("j.id < ?", r.Before)
		}
		return q.Order("j.id DESC").Limit(30).Scan(&result.Movements).Error
	})
	return
}

func audit(db *gorm.DB, r s.CreditRequest) (result s.CreditResult, err error) {
	if r.ActorID == 0 {
		return result, s.ErrInvalid
	}
	// Return one row per journal so the exclusive ID cursor cannot split an
	// entry. For a participant's audit show that participant's posting, including
	// heat revenue and its refund, without returning the counterparty.
	q := db.Table("credit_journals AS j").Select("j.id,COALESCE(p.user_id,j.user_id) AS user_id,COALESCE(p.delta,0) AS delta,j.kind,j.actor_id,j.op_key AS key,j.action,j.reason,j.status,j.version,j.created_at AS at")
	if r.UserID != 0 {
		q = q.Joins("LEFT JOIN credit_postings AS p ON p.journal_id=j.id AND p.user_id=?", r.UserID).
			Where("(j.user_id=? OR p.user_id IS NOT NULL)", r.UserID)
	} else {
		q = q.Joins("LEFT JOIN credit_postings AS p ON p.journal_id=j.id AND p.user_id=j.user_id")
	}
	if r.Before != 0 {
		q = q.Where("j.id < ?", r.Before)
	}
	err = q.Order("j.id DESC").Limit(100).Scan(&result.Records).Error
	return
}

// Compare both sides of every transaction and the materialized balances in
// the same snapshot. A balanced total alone would miss offsetting drift.
func reconcile(db *gorm.DB) (result s.CreditResult, err error) {
	err = snapshot(db, func(tx *gorm.DB) error {
		if err := tx.Raw("SELECT COALESCE(SUM(balance),0) FROM credit_accounts").Scan(&result.Total).Error; err != nil {
			return err
		}
		return tx.Raw(`SELECT COUNT(*) FROM (
    SELECT a.user_id FROM credit_accounts a LEFT JOIN credit_postings p ON p.user_id=a.user_id
      GROUP BY a.user_id,a.balance HAVING COALESCE(SUM(p.delta),0)<>a.balance
    UNION ALL SELECT p.journal_id FROM credit_postings p LEFT JOIN credit_journals j ON p.journal_id=j.id
      GROUP BY p.journal_id,j.id HAVING SUM(p.delta)<>0 OR j.id IS NULL
    UNION ALL SELECT p.user_id FROM credit_postings p LEFT JOIN credit_accounts a ON p.user_id=a.user_id
      WHERE a.user_id IS NULL
    UNION ALL SELECT j.id FROM credit_journals j LEFT JOIN credit_postings p ON p.journal_id=j.id
      WHERE j.status='booked' AND j.action NOT IN ('opening','ticket','resolve') AND p.journal_id IS NULL
   ) drift`).Scan(&result.Drift).Error
	})
	return
}
