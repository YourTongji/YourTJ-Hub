package migration

import (
	"errors"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/pgtest"
	"gorm.io/gorm"
)

func TestPostgresMigrationLockSerializesRunnersAndReleases(t *testing.T) {
	db, err := gorm.Open(pgtest.Dialector(t), &gorm.Config{})
	if err != nil {
		t.Fatal(err)
	}
	pool, err := db.DB()
	if err != nil {
		t.Fatal(err)
	}
	pool.SetMaxOpenConns(1)
	unlock, err := acquirePostgresMigrationLock(db)
	if err != nil {
		t.Fatal(err)
	}
	defer unlock()
	var got bool
	if err = db.Raw("SELECT pg_try_advisory_lock(?)", versionedMigrationAdvisoryKey).Scan(&got).Error; err != nil || got {
		t.Fatalf("second runner acquired pinned lock: %t %v", got, err)
	}
	unlock()
	if err = db.Raw("SELECT pg_try_advisory_xact_lock(?)", versionedMigrationAdvisoryKey).Scan(&got).Error; err != nil || !got {
		t.Fatalf("lock not released: %t %v", got, err)
	}
}

func TestPostgresStartupSerializesSchemaDDL(t *testing.T) {
	db := dbconnect.Connect()
	stop := errors.New("stop after checking migration lock")
	const hook = "test:startup-lock"
	if err := db.Callback().Raw().Before("gorm:raw").Register(hook, func(tx *gorm.DB) {
		if !strings.Contains(tx.Statement.SQL.String(), "CREATE OR REPLACE FUNCTION broadcast_settings_update") {
			return
		}
		if versionedMigrationProcessMu.TryLock() {
			versionedMigrationProcessMu.Unlock()
			t.Error("schema DDL reached before taking migration lock")
		}
		_ = tx.AddError(stop)
	}); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		if err := db.Callback().Raw().Remove(hook); err != nil {
			t.Error(err)
		}
	})
	if err := M(); !errors.Is(err, stop) {
		t.Fatalf("schema guard not reached: %v", err)
	}
}
