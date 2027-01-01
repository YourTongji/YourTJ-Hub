package ratelimit

import (
	"context"
	"crypto/sha256"
	"database/sql"
	"math"
	"sync/atomic"
	"time"
)

const Schema = `CREATE TABLE IF NOT EXISTS shared_request_window (
 fingerprint bytea PRIMARY KEY, hits bigint NOT NULL, expires_at timestamptz NOT NULL
);
CREATE INDEX IF NOT EXISTS shared_window_expiry ON shared_request_window(expires_at)`

var shared atomic.Pointer[PostgresStore]

type PostgresStore struct{ Pool *sql.DB }

func UsePostgres(pool *sql.DB) { shared.Store(&PostgresStore{pool}) }

func (s *PostgresStore) hit(key string, window time.Duration) (int, time.Duration, error) {
	ctx, cancel := context.WithTimeout(context.Background(), time.Second)
	defer cancel()
	h := sha256.Sum256([]byte(key))
	var hits, us int
	err := s.Pool.QueryRowContext(ctx, `INSERT INTO shared_request_window AS w(fingerprint,hits,expires_at)
 VALUES($1,1,statement_timestamp()+$2::bigint*interval '1 microsecond')
 ON CONFLICT(fingerprint) DO UPDATE SET
 hits=CASE WHEN w.expires_at<=statement_timestamp() THEN 1 ELSE w.hits+1 END,
 expires_at=CASE WHEN w.expires_at<=statement_timestamp() THEN excluded.expires_at ELSE w.expires_at END
 RETURNING hits,(extract(epoch FROM (expires_at-statement_timestamp()))*1000000)::bigint`, h[:], max(1, window.Microseconds())).Scan(&hits, &us)
	return hits, time.Duration(us) * time.Microsecond, err
}

func (s *PostgresStore) Allow(key string, limit int, window time.Duration) (bool, time.Duration, int) {
	if limit <= 0 || window <= 0 {
		return true, 0, 0
	}
	n, retry, err := s.hit(key, window)
	if err != nil {
		return false, time.Second, math.MaxInt32
	}
	if n > limit {
		return false, retry, n
	}
	return true, 0, n
}
func (s *PostgresStore) Increment(key string, window time.Duration) int {
	if window <= 0 {
		window = time.Minute
	}
	n, _, err := s.hit(key, window)
	if err != nil {
		return math.MaxInt32
	}
	return n
}
func (s *PostgresStore) Count(key string) int {
	ctx, cancel := context.WithTimeout(context.Background(), time.Second)
	defer cancel()
	h := sha256.Sum256([]byte(key))
	var count int
	if err := s.Pool.QueryRowContext(ctx, "SELECT coalesce(max(hits),0) FROM shared_request_window WHERE fingerprint=$1 AND expires_at>statement_timestamp()", h[:]).Scan(&count); err != nil {
		return math.MaxInt32
	}
	return count
}
func (s *PostgresStore) Reset(key string) {
	h := sha256.Sum256([]byte(key))
	s.remove("WHERE fingerprint=$1", h[:])
}
func (s *PostgresStore) ResetAll() { s.remove("") }
func (s *PostgresStore) remove(where string, args ...any) {
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	_, _ = s.Pool.ExecContext(ctx, "DELETE FROM shared_request_window "+where, args...)
}
