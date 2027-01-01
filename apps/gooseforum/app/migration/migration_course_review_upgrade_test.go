package migration

import (
	"os"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/pgtest"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/course"
	"gorm.io/gorm"
)

// TestCourseReviewUpgradeFromLegacySchemaOnPostgreSQL 验证 PG 存量库升级路径
// （security 复审 F1 的 PG 侧）：旧 DDL（author_user_id BIGINT NOT NULL）建表
// + 插数据 → AutoMigrate → 断言数据保留、唯一索引保留、DROP NOT NULL 后
// NULL 可写。
// 由 YOURTJ_TEST_PG_URL 门控；未设置时跳过。
func TestCourseReviewUpgradeFromLegacySchemaOnPostgreSQL(t *testing.T) {
	dsn := os.Getenv("YOURTJ_TEST_PG_URL")
	if dsn == "" {
		t.Skip("YOURTJ_TEST_PG_URL not set; skipping PostgreSQL migration test")
	}
	db, err := gorm.Open(pgtest.Dialector(t), &gorm.Config{TranslateError: true})
	if err != nil {
		t.Fatalf("connect postgres: %v", err)
	}

	// 旧 DDL：author_user_id BIGINT NOT NULL + 唯一索引
	pgLegacy := `
CREATE TABLE course_review (
	id BIGSERIAL PRIMARY KEY,
	offering_id BIGINT NOT NULL DEFAULT 0,
	author_user_id BIGINT NOT NULL DEFAULT 0,
	rating INT,
	content TEXT NOT NULL DEFAULT '',
	is_anonymous BOOLEAN NOT NULL DEFAULT false,
	status SMALLINT NOT NULL DEFAULT 0,
	legacy_helpful_count INT NOT NULL DEFAULT 0,
	source TEXT NOT NULL DEFAULT '',
	created_at TIMESTAMPTZ,
	updated_at TIMESTAMPTZ,
	deleted_at TIMESTAMPTZ
);
CREATE UNIQUE INDEX uniq_course_review_offering_author ON course_review (offering_id, author_user_id);
`
	if err := db.Exec(pgLegacy).Error; err != nil {
		t.Fatalf("create legacy pg course_review: %v", err)
	}
	for id := 1; id <= 2; id++ {
		if err := db.Exec("INSERT INTO course_review (id, offering_id, author_user_id, status, content) VALUES (?, 100, ?, 0, 'pg row')", id, 1000+id).Error; err != nil {
			t.Fatalf("insert pg row %d: %v", id, err)
		}
	}

	if err := db.AutoMigrate(&course.ReviewEntity{}); err != nil {
		t.Fatalf("upgrade AutoMigrate on postgres failed: %v", err)
	}
	var count int64
	if err := db.Table("course_review").Count(&count).Error; err != nil {
		t.Fatalf("count pg rows: %v", err)
	}
	if count != 2 {
		t.Fatalf("pg row count after upgrade = %d, want 2", count)
	}
	// 唯一索引保留
	if err := db.Exec("INSERT INTO course_review (offering_id, author_user_id, content) VALUES (100, 1001, 'dup')").Error; err == nil {
		t.Fatal("pg unique index lost after upgrade: duplicate accepted")
	}
	// DROP NOT NULL 后 NULL 可写（清理置 NULL 语义）
	if err := db.Table("course_review").Where("id = ?", 1).Update("author_user_id", nil).Error; err != nil {
		t.Fatalf("pg write NULL author_user_id after upgrade failed: %v", err)
	}
}
