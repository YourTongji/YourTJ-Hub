package migration

import (
	"fmt"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/glebarez/sqlite"
	"gorm.io/gorm"
)

type legacyTopicUserActionSchema struct {
	Id      uint64     `gorm:"primaryKey;column:id;autoIncrement;not null"`
	UserId  uint64     `gorm:"column:user_id;not null;default:0"`
	TopicId uint64     `gorm:"column:topic_id;not null;default:0"`
	LikedAt *time.Time `gorm:"column:liked_at"`
}

func (legacyTopicUserActionSchema) TableName() string { return "topic_user_action" }

func TestTopicRepostQuoteUpgradePreservesLegacyRows(t *testing.T) {
	dsn := fmt.Sprintf("file:%s?mode=memory&cache=shared", t.Name())
	db, err := gorm.Open(sqlite.Open(dsn), &gorm.Config{})
	if err != nil {
		t.Fatalf("open sqlite: %v", err)
	}
	if err := db.AutoMigrate(&legacyTopicSchema{}, &legacyTopicUserActionSchema{}); err != nil {
		t.Fatalf("create legacy tables: %v", err)
	}
	now := time.Now().UTC().Truncate(time.Second)
	if err := db.Create(&legacyTopicSchema{Id: 901, Title: "legacy repost topic", UserId: 902, Status: 1}).Error; err != nil {
		t.Fatalf("insert legacy topic: %v", err)
	}
	if err := db.Create(&legacyTopicUserActionSchema{Id: 1, UserId: 902, TopicId: 901, LikedAt: &now}).Error; err != nil {
		t.Fatalf("insert legacy topic_user_action: %v", err)
	}

	if err := upgradeTopicRepostQuoteSchema(db); err != nil {
		t.Fatalf("upgrade repost/quote schema: %v", err)
	}
	if err := upgradeTopicRepostQuoteSchema(db); err != nil {
		t.Fatalf("repeat upgrade must stay idempotent: %v", err)
	}
	if !db.Migrator().HasColumn(&topics.Entity{}, "repost_count") || !db.Migrator().HasColumn(&topics.Entity{}, "quote_topic_id") {
		t.Fatal("repost_count or quote_topic_id missing after upgrade")
	}
	if !db.Migrator().HasColumn(&topicUserAction.Entity{}, "reposted_at") {
		t.Fatal("topic_user_action.reposted_at missing after upgrade")
	}

	var topicRow struct {
		Title        string
		RepostCount  uint64
		QuoteTopicId uint64
	}
	if err := db.Raw("SELECT title, repost_count, quote_topic_id FROM topics WHERE id = ?", 901).Scan(&topicRow).Error; err != nil {
		t.Fatalf("read upgraded topic: %v", err)
	}
	if topicRow.Title != "legacy repost topic" || topicRow.RepostCount != 0 || topicRow.QuoteTopicId != 0 {
		t.Fatalf("unexpected upgraded topic row: %+v", topicRow)
	}

	var actionRow struct {
		LikedAt    *time.Time
		RepostedAt *time.Time
	}
	if err := db.Raw("SELECT liked_at, reposted_at FROM topic_user_action WHERE id = ?", 1).Scan(&actionRow).Error; err != nil {
		t.Fatalf("read upgraded topic_user_action: %v", err)
	}
	if actionRow.LikedAt == nil || actionRow.RepostedAt != nil {
		t.Fatalf("unexpected upgraded topic_user_action row: %+v", actionRow)
	}
}
