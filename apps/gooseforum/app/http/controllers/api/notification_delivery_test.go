package api

import (
	"encoding/json"
	"errors"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/wikiPages"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pushpolicy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/webpushservice"
	"gorm.io/gorm"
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
	must(db.Model(&topic).Update("title", "").Error)
	for _, filter := range []string{"all", "delivery"} {
		res := NotificationList(component.BetterRequest[NotificationListReq]{UserId: user.Id, Params: NotificationListReq{Filter: filter, Limit: 1, Cursor: quote + 1}})
		data, ok := res.Data.Result.(NotificationListResp)
		if !ok || len(data.Items) != 1 || data.Items[0].Topic == nil || data.Items[0].Topic.URL == "" {
			t.Fatalf("%s: missing notification or link", filter)
		}
		raw, err := json.Marshal(data.Items[0])
		must(err)
		if strings.Contains(string(raw), first.Content) != (filter == "all") {
			t.Errorf("%s: untitled preview must stay in the inbox", filter)
		}
	}
	// A later edit must not supply an unverified title to an already resolved alert.
	resolved, _, err := pushpolicy.Resolve(pushpolicy.Task{UserId: user.Id, NotificationId: quote})
	must(err)
	if resolved.Id != quote || resolved.Payload.TopicTitle != "" {
		t.Fatal("expected an approved untitled source")
	}
	must(db.Model(&topic).Updates(map[string]any{"title": "private draft title", "status": 0}).Error)
	if copy := webpushservice.BuildPushCopy(resolved, "zh"); copy == nil || strings.Contains(copy.Title, "private draft title") {
		t.Errorf("unexpected push copy after visibility change: %+v", copy)
	}
	must(db.Model(&topic).Updates(map[string]any{"title": "Public topic", "status": 1}).Error)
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
	_, err = pushpolicy.Update(user.Id, pushpolicy.Changes{Activity: &on, System: &on, MentionsAndReplies: &off, Following: &on})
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

func TestWikiUpdateDeliveryAndInboxVisibility(t *testing.T) {
	db := dbconnect.Connect()
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	must(db.AutoMigrate(&users.EntityComplete{}, &users.BlockEntity{}, &eventNotification.Entity{}, &topics.Entity{}, &posts.Entity{}, &wikiPages.Entity{}))
	create := func(v any) {
		t.Helper()
		must(db.Create(v).Error)
		t.Cleanup(func() { db.Unscoped().Delete(v) })
	}
	user := users.EntityComplete{Username: "wiki-notification-recipient"}
	create(&user)
	topic := topics.Entity{TopicType: topics.TopicTypeWiki, Title: "Current", Status: 1}
	create(&topic)
	first := posts.Entity{TopicId: topic.Id, PostNo: 1, Content: "wiki body"}
	create(&first)
	must(db.Model(&topic).Update("first_post_id", first.Id).Error)
	page := wikiPages.Entity{TopicId: topic.Id, Title: topic.Title, Path: "docs/current", Content: first.Content}
	create(&page)
	n := eventNotification.Entity{UserId: user.Id, TopicID: topic.Id, EventType: eventNotification.EventTypeWikiUpdated, Payload: eventNotification.NotificationPayload{
		TopicId: topic.Id, Title: "stale", Content: "stale", TopicTitle: "stale", TemplateKey: eventNotification.TemplateWikiUpdated,
		TemplateParams: eventNotification.NotificationTemplateParams{Preview: "stale"}, Extra: eventNotification.Extra{ProfileURL: "/wiki/docs/stale"},
	}}
	create(&n)
	check := func(label string, visible, deliver bool) {
		t.Helper()
		resolved, _, err := pushpolicy.Resolve(pushpolicy.Task{UserId: user.Id, NotificationId: n.Id})
		must(err)
		if (resolved.Id != 0) != deliver {
			t.Errorf("%s: queued delivery=%d", label, resolved.Id)
		}
		if deliver && resolved.Id != 0 {
			copy := webpushservice.BuildPushCopy(resolved, "zh")
			if copy == nil || copy.Title != "Current" || copy.URL != "/wiki/docs/current" {
				t.Errorf("%s: wrong push copy %+v", label, copy)
			}
		}
		for _, filter := range []string{"unread", "delivery"} {
			res := NotificationList(component.BetterRequest[NotificationListReq]{UserId: user.Id, Params: NotificationListReq{Filter: filter, Cursor: n.Id + 1, Limit: 1}})
			data, ok := res.Data.Result.(NotificationListResp)
			if !ok || data.UnreadCount != 1 {
				t.Fatalf("%s %s: %+v", label, filter, res)
			}
			if filter == "delivery" && !deliver {
				if len(data.Items) != 0 {
					t.Errorf("%s: unexpected browser alert", label)
				}
				continue
			}
			if len(data.Items) != 1 {
				t.Errorf("%s %s: missing notification", label, filter)
				continue
			}
			item := data.Items[0]
			raw, err := json.Marshal(item)
			must(err)
			if item.ContentUnavailable == visible || item.IsRead || strings.Contains(string(raw), "stale") || strings.Contains(string(raw), "wiki body") {
				t.Errorf("%s %s: unexpected snapshot: %s", label, filter, raw)
			}
			if visible {
				if item.Topic == nil || item.Topic.URL != "/wiki/docs/current" || item.Topic.Title != "Current" || item.Payload.Extra.ProfileURL != item.Topic.URL {
					t.Errorf("%s %s: invalid target", label, filter)
				}
			} else if item.Topic != nil || item.Payload.Extra.ProfileURL != "" || strings.Contains(string(raw), "Current") {
				t.Errorf("%s: hidden wiki still linked", label)
			}
		}
	}
	check("default preference", true, false)
	on := true
	_, err := pushpolicy.Update(user.Id, pushpolicy.Changes{Following: &on})
	must(err)
	check("subscribed", true, true)
	must(db.Model(&first).Update("process_status", posts.ProcessStatusBlocked).Error)
	check("blocked first post", false, false)
	must(db.Model(&first).Update("process_status", posts.ProcessStatusNormal).Error)
	must(db.Model(&topic).Update("topic_type", topics.TopicTypeForum).Error)
	check("wrong topic type", false, false)
	must(db.Model(&topic).Update("topic_type", topics.TopicTypeWiki).Error)
	must(db.Model(&topic).Update("process_status", topics.ProcessStatusBlocked).Error)
	check("hidden topic", false, false)
	must(db.Model(&topic).Update("process_status", topics.ProcessStatusNormal).Error)
	check("restored", true, true)
	must(db.Delete(&topic).Error)
	check("deleted topic", false, false)
	must(db.Unscoped().Model(&topic).Update("deleted_at", nil).Error)
	check("restored topic", true, true)
	must(db.Delete(&page).Error)
	check("missing wiki page", false, false)
}

func TestDeliverySourceQueryFailureIsRetryable(t *testing.T) {
	fail := errors.New("notification source unavailable")
	cb := dbconnect.Connect().Callback().Query()
	if err := cb.Before("gorm:query").Register(t.Name(), func(tx *gorm.DB) {
		if tx.Statement.Table == (&eventNotification.Entity{}).TableName() {
			tx.AddError(fail)
		}
	}); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = cb.Remove(t.Name()) })
	if _, _, err := pushpolicy.Resolve(pushpolicy.Task{UserId: 1, NotificationId: 1}); !errors.Is(err, fail) {
		t.Errorf("worker lost notification query error: %v", err)
	}
	res := NotificationList(component.BetterRequest[NotificationListReq]{UserId: 1, Params: NotificationListReq{Filter: "delivery", Limit: 1, Cursor: 2}})
	if res.Data.MessageCode != component.MessageOperationFailed {
		t.Errorf("browser cannot distinguish query failure from denied delivery: %+v", res)
	}
}
