package api

import (
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pushpolicy"
)

func TestBrowserDeliveryChecksExactSourceAndLeavesInboxIntact(t *testing.T) {
	db := dbconnect.Connect()
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	must(db.AutoMigrate(&users.EntityComplete{}, &users.BlockEntity{}, &eventNotification.Entity{}, &topics.Entity{}, &posts.Entity{}))
	create := func(v any) {
		t.Helper()
		must(db.Create(v).Error)
		t.Cleanup(func() { db.Unscoped().Delete(v) })
	}
	user := users.EntityComplete{Username: "browser-delivery-recipient"}
	create(&user)
	actor := users.EntityComplete{Username: "browser-delivery-actor"}
	create(&actor)
	topic := topics.Entity{Status: 1, Title: "Public topic"}
	create(&topic)
	first := posts.Entity{TopicId: topic.Id, PostNo: 1, UserId: actor.Id, Content: "Visible"}
	create(&first)
	must(db.Model(&topic).Update("first_post_id", first.Id).Error)
	add := func(kind string) uint64 {
		n := eventNotification.Entity{UserId: user.Id, EventType: kind, Payload: eventNotification.NotificationPayload{TopicId: topic.Id, PostId: first.Id, ActorId: actor.Id}}
		create(&n)
		return n.Id
	}
	quote, repost, unknown, follow := add("quote"), add("repost"), add("unknown"), add("follow")
	check := func(id uint64, allow bool) {
		t.Helper()
		res := NotificationList(component.BetterRequest[NotificationListReq]{UserId: user.Id, Params: NotificationListReq{Filter: "delivery", Category: "all", Limit: 1, Cursor: id + 1}})
		data, ok := res.Data.Result.(NotificationListResp)
		if !ok || data.UnreadCount != 4 || data.HasNext || data.NextCursor != 0 || (allow && (len(data.Items) != 1 || data.Items[0].ID != id)) || (!allow && len(data.Items) != 0) {
			t.Fatalf("delivery id=%d allow=%t: %+v", id, allow, res)
		}
	}
	check(quote, true)
	for _, block := range []*users.BlockEntity{{OwnerID: user.Id, TargetUserID: actor.Id}, {OwnerID: actor.Id, TargetUserID: user.Id}} {
		must(db.Create(block).Error)
		check(quote, false)
		must(db.Delete(block).Error)
	}
	check(quote, true)
	check(repost, false)
	for _, params := range []NotificationListReq{
		{Filter: "delivery", Cursor: 1, Limit: 1},
		{Filter: "delivery", Cursor: quote + 1, Limit: 2},
		{Filter: "delivery", Cursor: quote + 1, Limit: 1, Category: "mentions"},
	} {
		res := NotificationList(component.BetterRequest[NotificationListReq]{UserId: user.Id, Params: params})
		if res.Data.MessageCode != component.MessageRequestInvalidParams {
			t.Fatalf("unexpected delivery query accepted: %+v", params)
		}
	}
	on, off := true, false
	_, err := pushpolicy.Update(user.Id, pushpolicy.Changes{Activity: &on, System: &on, MentionsAndReplies: &off, Following: &on})
	must(err)
	check(quote, false)
	check(repost, true)
	check(unknown, false)
	check(follow, true)
	must(db.Model(&first).Update("process_status", posts.ProcessStatusBlocked).Error)
	check(repost, false)
	must(db.Model(&first).Update("process_status", posts.ProcessStatusNormal).Error)
	expectEmpty := func(uid, id uint64) {
		t.Helper()
		res := NotificationList(component.BetterRequest[NotificationListReq]{UserId: uid, Params: NotificationListReq{Filter: "delivery", Limit: 1, Cursor: id + 1}})
		data, ok := res.Data.Result.(NotificationListResp)
		if !ok || len(data.Items) != 0 {
			t.Fatalf("read or foreign notification delivered: %+v", res)
		}
	}
	// Check ownership while the source is unread and both accounts are active.
	expectEmpty(actor.Id, quote)
	check(repost, true)
	must(db.Model(&eventNotification.Entity{}).Where("id = ?", repost).Update("is_read", true).Error)
	expectEmpty(user.Id, repost)
	must(db.Delete(&actor).Error)
	expectEmpty(user.Id, follow)
}
