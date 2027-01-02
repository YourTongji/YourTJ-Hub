package migration

import (
	"os"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/pgtest"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"
)

func TestTopicSolutionUpgradePostgresFixture(t *testing.T) {
	db, err := gorm.Open(pgtest.Dialector(t), &gorm.Config{})
	if err != nil {
		t.Fatal(err)
	}
	assertTopicSolutionUpgrade(t, db)
}

func TestTopicSolutionUpgradePostgreSQL(t *testing.T) {
	dsn := os.Getenv("YOURTJ_TEST_PG_URL")
	if dsn == "" {
		t.Skip("YOURTJ_TEST_PG_URL not set")
	}
	db, err := gorm.Open(postgres.Open(dsn), &gorm.Config{})
	if err != nil {
		t.Fatal(err)
	}
	assertTopicSolutionUpgrade(t, db)
}

func assertTopicSolutionUpgrade(t *testing.T, db *gorm.DB) {
	t.Helper()
	raw, err := db.DB()
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		if err := raw.Close(); err != nil {
			t.Error(err)
		}
	})
	tx := db.Begin()
	if tx.Error != nil {
		t.Fatal(tx.Error)
	}
	defer tx.Rollback()
	if err := tx.Exec("CREATE SCHEMA question_upgrade_test").Error; err != nil {
		t.Fatal(err)
	}
	if err := tx.Exec("SET LOCAL search_path TO question_upgrade_test").Error; err != nil {
		t.Fatal(err)
	}
	if err := upgradeTopicSolution(tx); err != nil {
		t.Fatal(err)
	}
	if err := tx.AutoMigrate(&topics.Entity{}, &posts.Entity{}); err != nil {
		t.Fatal(err)
	}
	if err := tx.Migrator().DropIndex(&posts.Entity{}, "idx_posts_questions"); err != nil {
		t.Fatal(err)
	}
	if err := tx.Migrator().DropIndex(&posts.Entity{}, "idx_posts_solution"); err != nil {
		t.Fatal(err)
	}
	if err := tx.Migrator().DropIndex(&topics.Entity{}, "idx_topics_solution"); err != nil {
		t.Fatal(err)
	}
	if err := tx.Migrator().DropColumn(&topics.Entity{}, "solved"); err != nil {
		t.Fatal(err)
	}
	if err := tx.Migrator().DropColumn(&posts.Entity{}, "is_solution"); err != nil {
		t.Fatal(err)
	}
	if err := tx.Exec("INSERT INTO topics(id,title) VALUES (1707,'legacy')").Error; err != nil {
		t.Fatal(err)
	}
	for i := 0; i < 2; i++ {
		if err := upgradeTopicSolution(tx); err != nil {
			t.Fatal(err)
		}
		if err := upgradePostSolution(tx); err != nil {
			t.Fatal(err)
		}
		if err := tx.AutoMigrate(&topics.Entity{}, &posts.Entity{}); err != nil {
			t.Fatal(err)
		}
		if !tx.Migrator().HasIndex(&posts.Entity{}, "idx_posts_questions") {
			t.Fatal("missing question first-post index")
		}
		if !tx.Migrator().HasIndex(&posts.Entity{}, "idx_posts_solution") {
			t.Fatal("missing post solution index")
		}
		if !tx.Migrator().HasColumn(&posts.Entity{}, "is_solution") {
			t.Fatal("missing post solution column")
		}
		if !tx.Migrator().HasIndex(&topics.Entity{}, "idx_topics_solution") {
			t.Fatal("missing solution index")
		}
		var topic topics.Entity
		if err := tx.First(&topic, 1707).Error; err != nil {
			t.Fatal(err)
		}
		if topic.Solved != (i == 1) || topic.Title != "legacy" {
			t.Fatalf("upgrade %d title=%q solved=%v", i, topic.Title, topic.Solved)
		}
		if err := topics.SetSolvedTx(tx, topic.Id, true); err != nil {
			t.Fatal(err)
		}
		// Saving an older content snapshot must not revert the independent flag.
		if err := tx.Save(&topic).Error; err != nil {
			t.Fatal(err)
		}
	}
	// The earlier topic-level flag has no floor to point at: adding the
	// per-floor column resets any legacy solved topics to unsolved.
	if err := tx.Migrator().DropIndex(&posts.Entity{}, "idx_posts_solution"); err != nil {
		t.Fatal(err)
	}
	if err := tx.Migrator().DropColumn(&posts.Entity{}, "is_solution"); err != nil {
		t.Fatal(err)
	}
	if err := upgradePostSolution(tx); err != nil {
		t.Fatal(err)
	}
	if err := tx.AutoMigrate(&topics.Entity{}, &posts.Entity{}); err != nil {
		t.Fatal(err)
	}
	var legacy topics.Entity
	if err := tx.First(&legacy, 1707).Error; err != nil {
		t.Fatal(err)
	}
	if legacy.Solved {
		t.Fatal("legacy topic-level solved must reset when adding per-floor solutions")
	}
	if !tx.Migrator().HasIndex(&posts.Entity{}, "idx_posts_solution") {
		t.Fatal("missing post solution index after legacy reset")
	}
}
