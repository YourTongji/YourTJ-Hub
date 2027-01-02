package kvstore

import (
	"context"
	"errors"
	"time"

	"gorm.io/gorm"
)

const Schema = `CREATE TABLE IF NOT EXISTS shared_kv (
 key text PRIMARY KEY, value bytea NOT NULL, expires_at timestamptz);
 CREATE INDEX IF NOT EXISTS shared_kv_expiry ON shared_kv(expires_at);
 CREATE UNLOGGED TABLE IF NOT EXISTS shared_flow (LIKE shared_kv INCLUDING ALL)`

// The advisory lock also serializes absent keys. The read must be a separate
// statement after lock acquisition to see the previous writer's commit.
func updatePostgres(db *gorm.DB, key string, ttl time.Duration, scope string, update func([]byte, bool) (UpdateAction, []byte, error)) error {
	table := "shared_kv"
	if scope != "" {
		table = "shared_flow"
	}
	ctx, cancel := context.WithTimeout(db.Statement.Context, 3*time.Second)
	defer cancel()
	return db.WithContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := tx.Exec("SELECT pg_advisory_xact_lock(hashtextextended(?,129))", key).Error; err != nil {
			return err
		}
		var old struct{ Value []byte }
		res := tx.Raw("SELECT value FROM "+table+" WHERE key=? AND (expires_at IS NULL OR expires_at>now())", key).Scan(&old)
		if res.Error != nil {
			return res.Error
		}
		action, data, err := update(old.Value, res.RowsAffected != 0)
		if err != nil {
			return err
		}
		switch action {
		case UpdateKeep:
			return nil
		case UpdateDelete:
			return tx.Exec("DELETE FROM "+table+" WHERE key=?", key).Error
		case UpdateSet:
			if scope != "" && res.RowsAffected == 0 {
				// Preserve the per-purpose flow limit even for concurrent starts.
				if err := tx.Exec("SELECT pg_advisory_xact_lock(hashtextextended(?,130))", scope).Error; err != nil {
					return err
				}
				var count int64
				if err := tx.Table(table).Where("starts_with(key,?) AND expires_at>now()", scope+":").Count(&count).Error; err != nil {
					return err
				}
				if count >= 1000 {
					return errors.New("too many pending authorization flows")
				}
			}
			var expires *time.Time
			if ttl > 0 {
				v := time.Now().Add(ttl)
				expires = &v
			}
			return tx.Exec(`INSERT INTO `+table+`(key,value,expires_at) VALUES(?,?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value,expires_at=excluded.expires_at`, key, append([]byte{}, data...), expires).Error
		default:
			return errors.New("invalid update action")
		}
	})
}

func readPostgres(db *gorm.DB, keys []string) (map[string][]byte, error) {
	var rows []struct {
		Key   string
		Value []byte
	}
	err := db.Raw("SELECT key,value FROM shared_kv WHERE key IN ? AND (expires_at IS NULL OR expires_at>now())", keys).Scan(&rows).Error
	result := make(map[string][]byte, len(rows))
	for _, r := range rows {
		result[r.Key] = r.Value
	}
	return result, err
}

// UpdateFlow keeps encrypted authentication state out of the WAL. Readers
// enforce the original expiry stored in the sealed payload on every step.
func UpdateFlow(db *gorm.DB, scope, token string, update func([]byte, bool) (UpdateAction, []byte, error)) error {
	return updatePostgres(db, scope+":"+token, 10*time.Minute, scope, update)
}
