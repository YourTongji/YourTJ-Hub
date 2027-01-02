package migration

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"sync"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/stdlib"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"gorm.io/gorm"
)

const (
	versionedMigrationAdvisoryKey int64 = 0x596f7572544a4d
)

var versionedMigrationProcessMu sync.Mutex

// acquireVersionedMigrationLock serializes the schema and data migration
// runner across both goroutines in one process and independent app instances.
// PostgreSQL holds a session-scoped advisory lock on a dedicated connection.
func acquireVersionedMigrationLock() (func(), error) {
	versionedMigrationProcessMu.Lock()

	db := dbconnect.Connect()
	if db == nil {
		versionedMigrationProcessMu.Unlock()
		return nil, errors.New("migration: database connection is nil")
	}

	unlock, err := acquirePostgresMigrationLock(db)
	if err != nil {
		versionedMigrationProcessMu.Unlock()
		return nil, err
	}

	return sync.OnceFunc(func() {
		unlock()
		versionedMigrationProcessMu.Unlock()
	}), nil
}

func acquirePostgresMigrationLock(db *gorm.DB) (func(), error) {
	sqlDB, err := db.DB()
	if err != nil {
		return nil, fmt.Errorf("migration: get postgres pool: %w", err)
	}
	// Copy the effective driver configuration, including the isolated
	// search path. Give the advisory lock its own session so even a
	// single-connection application pool can perform the migration.
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Minute)
	defer cancel()
	conn, err := sqlDB.Conn(ctx)
	if err != nil {
		return nil, fmt.Errorf("migration: read connection configuration: %w", err)
	}
	var cfg *pgx.ConnConfig
	err = conn.Raw(func(driver any) error {
		raw, ok := driver.(*stdlib.Conn)
		if !ok {
			return errors.New("migration: pgx connection required")
		}
		cfg = raw.Conn().Config()
		return nil
	})
	if err = errors.Join(err, conn.Close()); err != nil {
		return nil, err
	}
	lease, err := pgx.ConnectConfig(ctx, cfg)
	if err != nil {
		return nil, errors.New("migration: unable to open advisory lock session")
	}
	closeSession := sync.OnceFunc(func() {
		timeout, stop := context.WithTimeout(context.Background(), 3*time.Second)
		defer stop()
		if _, err := lease.Exec(timeout, "SELECT pg_advisory_unlock($1)", versionedMigrationAdvisoryKey); err != nil {
			slog.Warn("migration: unlocking failed", "err", err)
		}
		if err := lease.Close(timeout); err != nil {
			slog.Warn("migration: closing session failed", "err", err)
		}
	})
	if _, err = lease.Exec(ctx, "SELECT pg_advisory_lock($1)", versionedMigrationAdvisoryKey); err != nil {
		closeSession()
		return nil, fmt.Errorf("migration: acquire postgres advisory lock: %w", err)
	}
	return closeSession, nil
}
