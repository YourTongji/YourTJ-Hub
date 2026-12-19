// Package settlementserver bootstraps the private PostgreSQL services.
// Each binary uses its own database identity, signing key and listen address.
package settlementserver

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"log"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/driver/postgres"
	"gorm.io/gorm"
	"gorm.io/gorm/logger"
)

func Run[I, O any](name, addr string, migrate func(*gorm.DB) error, build func(*gorm.DB) func(context.Context, I) (O, error)) error {
	prefix := "YOURTJ_" + strings.ToUpper(name) + "_"
	schema := "yourtj_" + name
	listen := flag.String("listen", addr, "private listen address")
	upgrade := flag.Bool("migrate", false, "initialize the private schema and exit")
	flag.Parse()
	dsn := os.Getenv(prefix + "DSN")
	if dsn == "" || os.Getenv(prefix+"POLICY") != s.PolicyVersion {
		return fmt.Errorf("configure %sDSN and explicitly approve %sPOLICY", prefix, prefix)
	}
	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{Logger: logger.Default.LogMode(logger.Silent), TranslateError: true})
	if err != nil {
		return errors.New("cannot connect to private PostgreSQL store")
	}
	raw, err := db.DB()
	if err != nil {
		return err
	}
	defer func() {
		if err := raw.Close(); err != nil {
			log.Print("closing private connection pool failed")
		}
	}()
	raw.SetMaxOpenConns(16)
	role := schema
	if *upgrade {
		role += "_owner"
	}
	var isolated bool
	if err := db.Raw(`SELECT current_schema()=? AND current_user=? AND NOT rolsuper AND NOT rolcreaterole
 AND NOT rolcreatedb AND NOT rolreplication AND NOT rolbypassrls
 AND has_schema_privilege(current_user, current_schema(), 'CREATE')=?
 AND NOT EXISTS (SELECT 1 FROM pg_namespace n WHERE n.nspname IN ('yourtj_mall','yourtj_credit')
 AND n.nspname<>current_schema() AND has_schema_privilege(current_user,n.oid,'USAGE'))
 FROM pg_roles WHERE rolname=current_user`, schema, role, *upgrade).Scan(&isolated).Error; err != nil {
		return err
	}
	if !isolated {
		return fmt.Errorf("use isolated role %s and schema %s", role, schema)
	}
	if *upgrade {
		return migrate(db)
	}
	tables := []string{"credit_journals", "credit_postings"}
	if name == "mall" {
		tables = []string{"mall_audits", "mall_products"}
	}
	for _, table := range tables {
		var mutable bool
		if err := db.Raw(`SELECT has_table_privilege(current_user, ?, 'UPDATE,DELETE,TRUNCATE')`, schema+"."+table).Scan(&mutable).Error; err != nil {
			return err
		}
		if mutable {
			return fmt.Errorf("runtime role must not change history or catalog on %s", table)
		}
	}
	key := os.Getenv(prefix + "KEY")
	if len(strings.TrimSpace(key)) < 32 {
		return fmt.Errorf("missing service key %sKEY", prefix)
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	server := &http.Server{Addr: *listen, Handler: s.Handler(name, key, build(db)), ReadHeaderTimeout: 3 * time.Second, ReadTimeout: 10 * time.Second, WriteTimeout: 15 * time.Second, IdleTimeout: 30 * time.Second, MaxHeaderBytes: 8192}
	done := make(chan error, 1)
	go func() { done <- server.ListenAndServe() }()
	log.Printf("%s private listener %s", name, *listen)
	select {
	case err := <-done:
		return err
	case <-ctx.Done():
		wait, cancel := context.WithTimeout(context.Background(), 15*time.Second)
		defer cancel()
		return server.Shutdown(wait)
	}
}
