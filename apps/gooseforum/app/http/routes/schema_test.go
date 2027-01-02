package routes

import (
	"database/sql"
	"os"
	"reflect"
	"sync"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"gorm.io/gorm"
)

func TestMain(m *testing.M) {
	result := m.Run()
	dbconnect.Close()
	os.Exit(result)
}

// Contract tests share a database and deliberately drop tables to test
// failure paths. Migrate each model once per pool and re-create dropped tables.
// Re-introspecting every column on every request setup dominates fixture time.
var contractSchema = struct {
	sync.Mutex
	seen map[*sql.DB]map[reflect.Type]bool
}{seen: make(map[*sql.DB]map[reflect.Type]bool)}

func ensureContractTables(db *gorm.DB, models ...any) error {
	pool, err := db.DB()
	if err != nil {
		return err
	}
	contractSchema.Lock()
	defer contractSchema.Unlock()
	seen := contractSchema.seen[pool]
	if seen == nil {
		seen = make(map[reflect.Type]bool)
		contractSchema.seen[pool] = seen
	}
	var needed []any
	for _, model := range models {
		if !seen[reflect.TypeOf(model)] || !db.Migrator().HasTable(model) {
			needed = append(needed, model)
		}
	}
	if len(needed) == 0 {
		return nil
	}
	if err := db.AutoMigrate(needed...); err != nil {
		return err
	}
	for _, model := range needed {
		seen[reflect.TypeOf(model)] = true
	}
	return nil
}
