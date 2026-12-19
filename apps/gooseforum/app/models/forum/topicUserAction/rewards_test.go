package topicUserAction

import (
	"testing"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/feed"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
)

func TestRewardInteractionFollowsFirstPost(t *testing.T) {
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	ctx := t.Context()
	conn := db.Connect()
	if err := conn.AutoMigrate(append(feed.Models(), &Entity{}, &postUserAction.Entity{}, &topics.Entity{}, &posts.Entity{}, &rewardevent.Fact{})...); err != nil {
		t.Fatal(err)
	}
	const owner, uid, topic, first, reply uint64 = 6238471, 6238472, 6238473, 6238474, 6238475
	t.Cleanup(func() {
		conn.Where("topic_id=?", topic).Delete(&Entity{})
		conn.Where("post_id=?", reply).Delete(&postUserAction.Entity{})
		conn.Where("topic_id=?", topic).Delete(&rewardevent.Fact{})
		conn.Unscoped().Where("topic_id=?", topic).Delete(&posts.Entity{})
		conn.Unscoped().Where("id=?", topic).Delete(&topics.Entity{})
	})
	if err := conn.Create(&topics.Entity{Id: topic, FirstPostId: first, UserId: owner, Status: 1}).Error; err != nil {
		t.Fatal(err)
	}
	if err := conn.Create(&[]posts.Entity{
		{Id: first, UserId: owner, TopicId: topic, PostNo: 1},
		{Id: reply, UserId: owner, TopicId: topic, PostNo: 2},
	}).Error; err != nil {
		t.Fatal(err)
	}
	check := func(total, live int64) {
		t.Helper()
		var n int64
		q := conn.Model(&rewardevent.Fact{}).Where("topic_id=?", topic)
		if err := q.Count(&n).Error; err != nil || n != total {
			t.Fatalf("all events=%d want %d: %v", n, total, err)
		}
		if err := q.Where("revoked_at IS NULL").Count(&n).Error; err != nil || n != live {
			t.Fatalf("active events=%d want %d: %v", n, live, err)
		}
	}
	if _, err := SetState(ctx, owner, topic, "liked_at", true); err != nil {
		t.Fatal(err)
	}
	check(0, 0)
	if _, err := SetState(ctx, uid, topic, "liked_at", true); err != nil {
		t.Fatal(err)
	}
	for _, active := range []bool{true, true, false, true} {
		if _, err := postUserAction.SetState(ctx, uid, reply, topic, "bookmarked_at", active); err != nil {
			t.Fatal(err)
		}
	}
	check(2, 1)
	if err := posts.UpdateProcessStatus(first, posts.ProcessStatusBlocked); err != nil {
		t.Fatal(err)
	}
	check(2, 0)
	if _, err := SetState(ctx, uid, topic, "bookmarked_at", true); err != nil {
		t.Fatal(err)
	}
	if _, err := postUserAction.SetState(ctx, uid, reply, topic, "liked_at", true); err != nil {
		t.Fatal(err)
	}
	check(2, 0)
}
