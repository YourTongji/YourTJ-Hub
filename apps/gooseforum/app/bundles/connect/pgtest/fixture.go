// Package pgtest provisions independent PostgreSQL schemas for tests. The
// connection string must explicitly point to a disposable test instance.
package pgtest

import (
	"context"
	"crypto/rand"
	"database/sql"
	"errors"
	"fmt"
	"os"
	"strings"
	"sync"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/jackc/pgx/v5/stdlib"
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
)

// Pool installs the search path at startup on every connection, including
// replacements after cancellation. There is no fallback to public.
func Pool() (*sql.DB, func() error, error) {
	dsn := os.Getenv("YOURTJ_TEST_PG_URL")
	if dsn == "" {
		dsn = os.Getenv("TEST_PG_DSN")
	}
	if dsn == "" {
		return nil, nil, errors.New("set YOURTJ_TEST_PG_URL to a disposable PostgreSQL database")
	}
	cfg, err := pgx.ParseConfig(dsn)
	if err != nil {
		return nil, nil, errors.New("invalid test database configuration")
	}
	name := "tjtest_" + strings.ToLower(rand.Text())
	cfg.RuntimeParams["search_path"] = name
	cfg.RuntimeParams["jit"] = "off"
	// Fixtures deliberately drop columns and tables to test recovery. Never
	// reuse cached plans across DDL or depend on the workstation time zone.
	cfg.DefaultQueryExecMode = pgx.QueryExecModeDescribeExec
	pool := stdlib.OpenDB(*cfg, stdlib.OptionAfterConnect(func(_ context.Context, c *pgx.Conn) error {
		c.TypeMap().RegisterType(&pgtype.Type{Name: "timestamptz", OID: pgtype.TimestamptzOID, Codec: &pgtype.TimestamptzCodec{ScanLocation: time.UTC}})
		return nil
	}))
	pool.SetMaxOpenConns(5)
	pool.SetMaxIdleConns(2)
	ctx, cancel := context.WithTimeout(context.Background(), 15*time.Second)
	defer cancel()
	if _, err = pool.ExecContext(ctx, "CREATE SCHEMA "+name); err != nil {
		_ = pool.Close()
		return nil, nil, fmt.Errorf("create isolated test schema: %w", err)
	}
	closePool := sync.OnceValue(func() error {
		closeErr := pool.Close()
		ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		// Some tests explicitly close their pool before cleanup.
		admin := stdlib.OpenDB(*cfg)
		_, err := admin.ExecContext(ctx, "DROP SCHEMA IF EXISTS "+name+" CASCADE")
		return errors.Join(closeErr, err, admin.Close())
	})
	return pool, closePool, nil
}

type test interface {
	Helper()
	Cleanup(func())
	Fatalf(string, ...any)
	Errorf(string, ...any)
}

// Dialector scopes a standalone GORM fixture to a single test.
func Dialector(t test) gorm.Dialector {
	t.Helper()
	pool, closePool, err := Pool()
	if err != nil {
		t.Fatalf("test database: %v", err)
	}
	t.Cleanup(func() {
		if err := closePool(); err != nil {
			t.Errorf("cleanup PostgreSQL fixture: %v", err)
		}
	})
	return postgres.New(postgres.Config{Conn: pool})
}
