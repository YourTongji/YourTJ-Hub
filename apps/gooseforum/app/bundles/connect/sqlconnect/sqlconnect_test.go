package sqlconnect

import (
	"context"
	"testing"
	"time"
)

func TestPostgresTestSchemaSurvivesReconnectAndRollback(t *testing.T) {
	c := newTestConnect()
	if c.Error != nil {
		t.Fatal(c.Error)
	}
	defer c.Close()
	pool, err := c.Connect.DB()
	if err != nil {
		t.Fatal(err)
	}
	pool.SetMaxOpenConns(1)
	pool.SetMaxIdleConns(0)
	if _, err := pool.Exec("CREATE TABLE cancel_fixture(value INTEGER)"); err != nil {
		t.Fatal(err)
	}
	if _, err := pool.Exec("INSERT INTO cancel_fixture VALUES (7)"); err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	tx, err := pool.BeginTx(ctx, nil)
	if err != nil {
		t.Fatal(err)
	}
	if _, err = tx.Exec("UPDATE cancel_fixture SET value=9"); err != nil {
		t.Fatal(err)
	}
	cancel()
	timeout, stop := context.WithTimeout(context.Background(), 3*time.Second)
	defer stop()
	var value int
	if err := pool.QueryRowContext(timeout, "SELECT value FROM cancel_fixture").Scan(&value); err != nil || value != 7 {
		t.Fatalf("committed value = %d, want 7: %v", value, err)
	}
}

func TestPostgresTestSchemasAreIsolated(t *testing.T) {
	a, b := newTestConnect(), newTestConnect()
	if a.Error != nil || b.Error != nil {
		t.Fatalf("connect: %v, %v", a.Error, b.Error)
	}
	t.Cleanup(a.Close)
	t.Cleanup(b.Close)
	if err := a.Connect.Exec("CREATE TABLE isolation_fixture(value INTEGER)").Error; err != nil {
		t.Fatal(err)
	}
	if b.Connect.Migrator().HasTable("isolation_fixture") {
		t.Fatal("shared test schemas")
	}
	var schema string
	if err := a.Connect.Raw("SELECT current_schema()").Scan(&schema).Error; err != nil || schema == "" || schema == "public" {
		t.Fatalf("schema=%q: %v", schema, err)
	}
	a.Close()
	var exists bool
	if err := b.Connect.Raw("SELECT EXISTS(SELECT 1 FROM pg_namespace WHERE nspname=?)", schema).Scan(&exists).Error; err != nil || exists {
		t.Fatalf("leaked fixture: %t, %v", exists, err)
	}
}

func TestFailClosedWithoutPostgresConfig(t *testing.T) {
	for _, cfg := range []Config{{Connection: "postgres"}, {Connection: "unsupported"}} {
		if GetConnect(cfg).Error == nil {
			t.Fatal("invalid connection accepted")
		}
	}
	t.Setenv("YOURTJ_TEST_PG_URL", "")
	t.Setenv("TEST_PG_DSN", "")
	if newTestConnect().Error == nil {
		t.Fatal("missing fixture DSN accepted")
	}
}
