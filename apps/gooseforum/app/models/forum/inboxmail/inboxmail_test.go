package inboxmail

import (
	"sync/atomic"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/pgtest"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
)

var testDBCounter atomic.Uint64

// openTestDB 为每个测试打开独立的 PostgreSQL 测试 schema，并迁移全部 inboxmail 模型。
// 使用命名 shared-cache DSN：GORM 连接池可能建立多条连接，匿名 :memory: 会让
// 不同连接看到不同的库。
func openTestDB(t *testing.T) *gorm.DB {
	t.Helper()

	conn, err := gorm.Open(pgtest.Dialector(t), &gorm.Config{TranslateError: true})
	if err != nil {
		t.Fatalf("open PostgreSQL: %v", err)
	}
	if err := conn.AutoMigrate(append(AllModels(), &userBadges.Entity{})...); err != nil {
		t.Fatalf("migrate inboxmail models: %v", err)
	}
	t.Cleanup(func() {
		sqlDB, err := conn.DB()
		if err == nil {
			_ = sqlDB.Close()
		}
	})
	return conn
}

func indexColumns(t *testing.T, tx *gorm.DB, model any, name string) []string {
	t.Helper()
	// GetIndexes may order attributes by physical column number. Read the
	// index key positions themselves, scoped to the model and search path.
	stmt := &gorm.Statement{DB: tx}
	if err := stmt.Parse(model); err != nil {
		t.Fatal(err)
	}
	var result []string
	if err := tx.Raw(`SELECT a.attname FROM pg_index AS i
    CROSS JOIN LATERAL unnest(i.indkey) WITH ORDINALITY AS k(num,ord)
    JOIN pg_attribute AS a ON a.attrelid=i.indrelid AND a.attnum=k.num
    WHERE i.indrelid=to_regclass(?) AND i.indexrelid=to_regclass(?)
    ORDER BY k.ord`, stmt.Table, name).Scan(&result).Error; err != nil {
		t.Fatal(err)
	}
	return result
}

func assertIndexColumns(t *testing.T, tx *gorm.DB, model any, name string, want []string) {
	t.Helper()
	got := indexColumns(t, tx, model, name)
	if len(got) != len(want) {
		t.Fatalf("index %s columns = %v, want %v", name, got, want)
	}
	for i := range want {
		if got[i] != want[i] {
			t.Fatalf("index %s columns = %v, want %v", name, got, want)
		}
	}
}
