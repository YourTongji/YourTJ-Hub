package sqlconnect

import (
	"context"
	"database/sql"
	"errors"
	"testing"
	"testing/synctest"
	"time"

	"gorm.io/gorm/logger"
)

func TestInMemoryTestDatabaseSurvivesLongRunningSuite(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		conn := GetConnect(TestConfig())
		if conn.Error != nil {
			t.Fatal(conn.Error)
		}
		// SQL errors must not start a process-wide log worker inside this bubble.
		conn.Connect.Logger = conn.Connect.Logger.LogMode(logger.Silent)
		defer conn.Close()
		if err := conn.Connect.Exec("CREATE TABLE lifetime_fixture (value INTEGER)").Error; err != nil {
			t.Fatal(err)
		}
		if err := conn.Connect.Exec("INSERT INTO lifetime_fixture VALUES (7)").Error; err != nil {
			t.Fatal(err)
		}
		// Virtual time reproduces a suite lasting over one minute without a
		// minute-long test delay. The fixture remains readable after the original lifetime.
		time.Sleep(61 * time.Second)
		var value int
		if err := conn.Connect.Raw("SELECT value FROM lifetime_fixture").Scan(&value).Error; err != nil {
			t.Fatalf("long-running suite lost its in-memory database: %v", err)
		}
		if value != 7 {
			t.Fatalf("fixture data = %d, want 7", value)
		}
	})
}

func TestTestConfigUsesSingleConnectionInMemorySQLite(t *testing.T) {
	cfg := TestConfig()

	if cfg.Connection != "sqlite" {
		t.Fatalf("Connection = %q, want sqlite", cfg.Connection)
	}
	if cfg.DbPath != ":memory:" {
		t.Fatalf("DbPath = %q, want :memory:", cfg.DbPath)
	}
	if cfg.MaxOpenConnections != 1 {
		t.Fatalf("MaxOpenConnections = %d, want 1", cfg.MaxOpenConnections)
	}
	if cfg.MaxIdleConnections != 1 {
		t.Fatalf("MaxIdleConnections = %d, want 1", cfg.MaxIdleConnections)
	}
}

func TestInMemoryTestDatabaseSurvivesCancelledTransaction(t *testing.T) {
	synctest.Test(t, func(t *testing.T) {
		conn := GetConnect(TestConfig())
		if conn.Error != nil {
			t.Fatal(conn.Error)
		}
		conn.Connect.Logger = conn.Connect.Logger.LogMode(logger.Silent)
		defer conn.Close()
		pool, err := conn.Connect.DB()
		if err != nil {
			t.Fatal(err)
		}
		if _, err := pool.Exec("CREATE TABLE cancel_fixture (value INTEGER)"); err != nil {
			t.Fatal(err)
		}
		if _, err := pool.Exec("INSERT INTO cancel_fixture VALUES (7)"); err != nil {
			t.Fatal(err)
		}
		ctx, cancel := context.WithCancel(context.Background())
		tx, err := pool.BeginTx(ctx, nil)
		if err != nil {
			cancel()
			t.Fatal(err)
		}
		if _, err := tx.ExecContext(ctx, "UPDATE cancel_fixture SET value=9"); err != nil {
			cancel()
			t.Fatal(err)
		}
		cancel()
		// Wait for database/sql's own rollback, not an explicit user rollback.
		synctest.Wait()
		if err := tx.Rollback(); !errors.Is(err, sql.ErrTxDone) {
			t.Fatalf("automatic rollback did not complete: %v", err)
		}
		if got := pool.Stats().OpenConnections; got != 0 {
			t.Fatalf("cancelled transaction did not exercise connection replacement: open=%d", got)
		}
		var value int
		if err := pool.QueryRow("SELECT value FROM cancel_fixture").Scan(&value); err != nil {
			t.Fatalf("cancelled transaction destroyed test database: %v", err)
		}
		if value != 7 {
			t.Fatalf("committed value=%d, want 7", value)
		}
	})
}

func TestTestMemoryDatabasesAreIsolatedAndCloseAnchor(t *testing.T) {
	first := GetConnect(TestConfig())
	if first.Error != nil {
		t.Fatal(first.Error)
	}
	t.Cleanup(first.Close)
	second := GetConnect(TestConfig())
	if second.Error != nil {
		t.Fatal(second.Error)
	}
	t.Cleanup(second.Close)
	if err := first.Connect.Exec("CREATE TABLE isolation_fixture (value INTEGER)").Error; err != nil {
		t.Fatal(err)
	}
	if second.Connect.Migrator().HasTable("isolation_fixture") {
		t.Fatal("independent fixtures shared a schema")
	}
	pool, err := first.Connect.DB()
	if err != nil {
		t.Fatal(err)
	}
	if pool.Stats().MaxOpenConnections != 1 {
		t.Fatal("anchor changed application connection limit")
	}
	anchor := first.testAnchor
	if anchor == nil {
		t.Fatal("missing test-memory anchor")
	}
	first.Close()
	if err := anchor.Ping(); err == nil {
		t.Fatal("anchor stayed open after close")
	}
}

// Production-style :memory: configurations do not opt into the test anchor.
func TestExplicitSQLiteConfigKeepsExistingConnectionMode(t *testing.T) {
	conn := GetConnect(Config{Connection: "sqlite", DbPath: ":memory:", MaxOpenConnections: 1, MaxIdleConnections: 1})
	if conn.Error != nil {
		t.Fatal(conn.Error)
	}
	t.Cleanup(conn.Close)
	if conn.testAnchor != nil {
		t.Fatal("production-style configuration acquired test anchor")
	}
}
