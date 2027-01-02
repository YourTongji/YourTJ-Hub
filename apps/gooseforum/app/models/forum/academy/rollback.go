package academy

import (
	"errors"
	"fmt"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
	"gorm.io/gorm"
)

func LockScope(tx *gorm.DB, audience pk.Audience, calendar uint64, expected uint64) (Batch, error) {
	if err := tx.Exec("SELECT pg_advisory_xact_lock(hashtextextended(?,0))", fmt.Sprintf("academy/%s/%d", audience, calendar)).Error; err != nil {
		return Batch{}, err
	}
	active, err := Active(tx, string(audience), calendar)
	if err == nil && active.ID != expected {
		return active, ErrChanged
	}
	return active, err
}

// RollbackTx restores only a single published scope. The caller materializes
// compatibility offerings before committing. Review targets keep their own
// original batch references even when that batch becomes inactive.
func RollbackTx(tx *gorm.DB, expected, target uint64) (Batch, error) {
	var b Batch
	if expected == 0 || target == 0 || expected == target {
		return b, ErrChanged
	}
	if err := tx.Table("academy_batch").Where("id=? AND NOT active AND sealed_at IS NOT NULL", target).Take(&b).Error; err != nil {
		return b, err
	}
	audience := pk.Audience(b.Audience)
	if !audience.Valid() || b.RowCount <= 0 {
		return b, errors.New("invalid archive scope")
	}
	if _, err := LockScope(tx, audience, b.CalendarID, expected); err != nil {
		return b, err
	}
	if err := tx.Exec("SET LOCAL yourtj.academy_bulk='on'").Error; err != nil {
		return b, err
	}
	if err := pk.RestoreArchiveTx(tx, audience, b.CalendarID, target, b.RowCount); err != nil {
		return b, err
	}
	if err := tx.Exec("UPDATE academy_batch SET active=false WHERE id=?", expected).Error; err != nil {
		return b, err
	}
	if err := tx.Exec("UPDATE academy_batch SET active=true WHERE id=?", target).Error; err != nil {
		return b, err
	}
	return b, nil
}

func FinishRollbackTx(tx *gorm.DB, b Batch, expected uint64) error {
	return tx.Exec("INSERT INTO academy_publication(version,batch_id,previous_id,action) SELECT academy_refresh('{}'),?,?,'rollback'", b.ID, expected).Error
}
