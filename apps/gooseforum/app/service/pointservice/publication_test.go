package pointservice

import (
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pointsRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
)

func TestPublicationRewardEligibility(t *testing.T) {
	for _, name := range []string{"bot", "wiki-page", "wiki-reply", "anonymous-reply", "removed-reply", "rejected-topic"} {
		t.Run(name, func(t *testing.T) {
			conn := newPointsTestDB(t)
			createPointsUser(t, conn, 1, 0)
			topic := topics.Entity{Id: 10, UserId: 1, Status: 1}
			post := posts.Entity{Id: 11, TopicId: 10, UserId: 1, PostNo: 2}
			want := int64(0)
			switch name {
			case "bot":
				if err := conn.Model(&users.EntityComplete{}).Where("id = ?", 1).Update("actor_type", users.ActorTypeBot).Error; err != nil {
					t.Fatal(err)
				}
			case "wiki-page":
				topic.TopicType, post.PostNo = topics.TopicTypeWiki, 1
			case "wiki-reply":
				topic.TopicType, want = topics.TopicTypeWiki, PostCreatedReward
			case "anonymous-reply":
				post.IsAnonymous, want = true, PostCreatedReward
			case "removed-reply":
				post.VisibilityStatus = posts.VisibilityUserDeleted
			case "rejected-topic":
				topic.ProcessStatus, post.PostNo = topics.ProcessStatusBlocked, 1
			}
			if err := conn.Create(&topic).Error; err != nil {
				t.Fatal(err)
			}
			if err := conn.Create(&post).Error; err != nil {
				t.Fatal(err)
			}
			if err := conn.Transaction(func(tx *gorm.DB) error { return RewardPublicationTx(tx, topic.Id, post.Id) }); err != nil {
				t.Fatal(err)
			}
			var sum int64
			if err := conn.Model(&pointsRecord.Entity{}).Where("user_id = ?", 1).Select("COALESCE(SUM(points_change), 0)").Scan(&sum).Error; err != nil {
				t.Fatal(err)
			}
			if sum != want {
				t.Fatalf("reward = %d, want %d", sum, want)
			}
		})
	}
}

func TestCutoverWritesFactInsteadOfLegacyPoints(t *testing.T) {
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	db := newPointsTestDB(t)
	if err := db.AutoMigrate(&rewardevent.Fact{}, &rewardevent.Batch{}); err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&rewardevent.Batch{ID: 1, Cutoff: time.Now().Add(-time.Hour), Ready: true, Policy: s.PolicyVersion}).Error; err != nil {
		t.Fatal(err)
	}
	createPointsUser(t, db, 1, 0)
	topic := topics.Entity{Id: 42, FirstPostId: 43, UserId: 1, Status: 1}
	post := posts.Entity{Id: 43, TopicId: 42, UserId: 1, PostNo: 1, IsAnonymous: true}
	if err := db.Create(&topic).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&post).Error; err != nil {
		t.Fatal(err)
	}
	write := func(tx *gorm.DB) error { return RewardPublicationTx(tx, 42, 43) }
	tx := db.Begin()
	if err := write(tx); err != nil {
		t.Fatal(err)
	}
	tx.Rollback()
	var n int64
	if err := db.Model(&rewardevent.Fact{}).Count(&n).Error; err != nil || n != 0 {
		t.Fatal(err, n)
	}
	for range 2 {
		if err := db.Transaction(write); err != nil {
			t.Fatal(err)
		}
	}
	var fact rewardevent.Fact
	if err := db.Where("source = ?", "topic:42").Take(&fact).Error; err != nil || fact.UserID != 1 {
		t.Fatal(err, fact)
	}
	if err := db.Model(&pointsRecord.Entity{}).Where("source_key = ?", "topic:42").Count(&n).Error; err != nil || n != 0 {
		t.Fatal(err, n)
	}
	if err := db.Transaction(func(tx *gorm.DB) error { return rewardevent.WithdrawTopicTx(tx, 42, 1) }); err != nil {
		t.Fatal(err)
	}
	if err := db.Transaction(write); err != nil {
		t.Fatal(err)
	}
	if err := db.Take(&fact).Error; err != nil || fact.RevokedAt == nil || fact.Revision != 2 {
		t.Fatal(err, fact)
	}
}

func TestCutoverRespectsActualFirstPublicDay(t *testing.T) {
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	db := newPointsTestDB(t)
	if err := db.AutoMigrate(&rewardevent.Batch{}, &rewardevent.Fact{}); err != nil {
		t.Fatal(err)
	}
	createPointsUser(t, db, 1, 0)
	cutoff := time.Date(2026, 10, 19, 16, 0, 0, 0, time.UTC)
	if err := db.Create(&rewardevent.Batch{ID: 1, Cutoff: cutoff, Ready: true, Policy: s.PolicyVersion}).Error; err != nil {
		t.Fatal(err)
	}
	before, after := cutoff.Add(-time.Minute), cutoff.Add(time.Minute)
	if err := db.Create(&topics.Entity{Id: 31, UserId: 1, FirstPostId: 32, FirstPublicAt: &before, Status: 1}).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&[]posts.Entity{
		{Id: 32, TopicId: 31, PostNo: 1, UserId: 1, FirstPublicAt: &before},
		{Id: 33, TopicId: 31, PostNo: 2, UserId: 1, FirstPublicAt: &before},
		{Id: 34, TopicId: 31, PostNo: 3, UserId: 1, FirstPublicAt: &after, FirstPublicEstimated: true},
		{Id: 35, TopicId: 31, PostNo: 4, UserId: 1, FirstPublicAt: &after, IsAnonymous: true},
	}).Error; err != nil {
		t.Fatal(err)
	}
	for id := uint64(32); id <= 35; id++ {
		if err := db.Transaction(func(tx *gorm.DB) error { return RewardPublicationTx(tx, 31, id) }); err != nil {
			t.Fatal(err)
		}
	}
	var facts []rewardevent.Fact
	if err := db.Find(&facts).Error; err != nil || len(facts) != 1 {
		t.Fatalf("legacy/estimated content reissued: %d facts, %v", len(facts), err)
	}
	if f := facts[0]; f.UserID != 1 || f.Source != "reply:35" || !f.OccurredAt.Equal(after) {
		t.Fatal(f)
	}
}
