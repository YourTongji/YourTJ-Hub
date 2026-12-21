package forum

import (
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	identity "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/anonymousIdentity"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/notificationservice"
	"gorm.io/gorm"
)

func TestNotificationBatchLoadsEachRelationOnce(t *testing.T) {
	db := dbconnect.Connect()
	if err := db.AutoMigrate(&eventNotification.Entity{}, &identity.Persona{}, &users.EntityComplete{}, &topics.Entity{}, &posts.Entity{}); err != nil {
		t.Fatal(err)
	}
	recipient := uint64(time.Now().UnixNano())
	persona := identity.Persona{UID: "123456789abcdef0123456789abcdef0", Name: "新花名", AvatarSeed: "seed"}
	author := users.EntityComplete{Username: "notification-batch-author", Nickname: "公开昵称"}
	topic := topics.Entity{Status: 1}
	for _, row := range []any{&persona, &author, &topic} {
		if err := db.Create(row).Error; err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { db.Unscoped().Delete(row) })
	}
	rows := make([]*eventNotification.Entity, notificationservice.DefaultNotificationPageSize)
	for i := range rows {
		p := eventNotification.NotificationPayload{TopicId: topic.Id, ActorId: author.Id, ActorName: "旧名字"}
		if i > 0 {
			p.ActorPersonaUID = persona.UID
		}
		rows[i] = &eventNotification.Entity{UserId: recipient, EventType: eventNotification.EventTypePostReply, Payload: p}
	}
	t.Cleanup(func() { db.Where("user_id = ?", recipient).Delete(&eventNotification.Entity{}) })
	if err := eventNotification.CreateBatch(rows, len(rows)); err != nil {
		t.Fatal(err)
	}

	counts := map[string]int{}
	callback := db.Callback().Query()
	if err := callback.Before("gorm:query").Register(t.Name(), func(tx *gorm.DB) { counts[tx.Statement.Table]++ }); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		if err := callback.Remove(t.Name()); err != nil {
			t.Errorf("remove query counter: %v", err)
		}
	})
	page, _, _, err := notificationservice.GetNotificationCursorList(recipient, len(rows), 0, false)
	if err != nil {
		t.Fatal(err)
	}
	items := BuildNotificationPayloads(page)
	if len(items) != len(rows) {
		t.Fatalf("page size = %d, want %d", len(items), len(rows))
	}
	if actor := items[len(items)-1].Actor; actor.ID != author.Id || actor.Username != author.Username || actor.Nickname != author.Nickname {
		t.Fatalf("unexpected public actor: %+v", actor)
	}
	for _, item := range items[:len(items)-1] {
		if item.Actor.ID != 0 || item.Actor.Username != persona.Name || item.Actor.Nickname != "" || item.Actor.AvatarURL == "" || item.Payload.ActorId != 0 {
			t.Fatalf("unexpected anonymous actor: %+v", item.Actor)
		}
	}
	for _, table := range []string{persona.TableName(), author.TableName(), topic.TableName()} {
		if counts[table] != 1 {
			t.Errorf("want one query for %s, got %d", table, counts[table])
		}
	}
}

func notificationItemsForTest(t *testing.T, rows []*eventNotification.Entity) []NotificationPayload {
	t.Helper()
	page, err := notificationservice.HydrateNotifications(rows)
	if err != nil {
		t.Fatal(err)
	}
	return BuildNotificationPayloads(page)
}

func TestNotificationTopicPreview(t *testing.T) {
	const twenty = "一二三四五六七八九十一二三四五六七八九十"
	for _, tc := range []struct{ body, image, want string }{
		{"**开头**\n\n下一段", "", "开头 下一段"},
		{twenty, "", twenty},
		{twenty + "字", "", twenty + "…"},
		{twenty + "更多内容", "", twenty + "…"},
		{"![照片](/example.jpg)", "", "[图片]"},
		{"", "/gallery.jpg", "[图片]"},
		{"", "", ""},
	} {
		got := notificationTopicPreview(&topics.Entity{FirstImageURL: tc.image}, &posts.Entity{Content: tc.body})
		if got != tc.want {
			t.Errorf("preview(%q, %q) = %q, want %q", tc.body, tc.image, got, tc.want)
		}
	}
}

func TestUntitledNotificationUsesOnlyPublicFirstPost(t *testing.T) {
	db := dbconnect.Connect()
	if err := db.AutoMigrate(&topics.Entity{}, &posts.Entity{}); err != nil {
		t.Fatal(err)
	}
	topic := topics.Entity{Status: 1, Title: " ", Excerpt: "stale"}
	if err := db.Create(&topic).Error; err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Unscoped().Delete(&topic) })
	first := posts.Entity{TopicId: topic.Id, PostNo: 1, Content: "**原帖**正文"}
	if err := db.Create(&first).Error; err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Unscoped().Delete(&first) })
	if err := db.Model(&topic).Update("first_post_id", first.Id).Error; err != nil {
		t.Fatal(err)
	}
	var notices []*eventNotification.Entity
	for _, event := range []string{eventNotification.EventTypeLike, eventNotification.EventTypePostReply, eventNotification.EventTypeMention, eventNotification.EventTypeReviewPending} {
		notices = append(notices, &eventNotification.Entity{
			EventType: event,
			Payload:   eventNotification.NotificationPayload{TopicId: topic.Id, PostNo: 2, Content: "回复内容"},
		})
	}
	for _, item := range notificationItemsForTest(t, notices) {
		want := "原帖正文"
		if item.EventType == eventNotification.EventTypeReviewPending {
			want = ""
		}
		if item.Topic == nil || item.Topic.Title != want || item.Content != "回复内容" || strings.TrimSpace(item.Payload.TopicTitle) != "" {
			t.Errorf("unexpected notification %s: %+v", item.EventType, item)
		}
	}
	if err := db.Model(&first).Update("process_status", posts.ProcessStatusBlocked).Error; err != nil {
		t.Fatal(err)
	}
	for _, item := range notificationItemsForTest(t, notices) {
		if item.Topic.Title != "" {
			t.Errorf("hidden first post exposed: %q", item.Topic.Title)
		}
	}
}

func TestBuildNotificationPayloadUsesPostNumberURL(t *testing.T) {
	notification := &eventNotification.Entity{
		Payload: eventNotification.NotificationPayload{TopicId: 42, PostId: 99, PostNo: 7},
	}

	item := buildNotificationPayload(notification, nil)
	if item.Topic == nil || item.Topic.URL != "/p/post/42/7" {
		t.Fatalf("notification topic = %#v, want post number URL", item.Topic)
	}
}

func TestBuildNotificationPayloadFallsBackToPostAnchor(t *testing.T) {
	notification := &eventNotification.Entity{
		Payload: eventNotification.NotificationPayload{TopicId: 42, PostId: 99},
	}
	item := buildNotificationPayload(notification, nil)
	if item.Topic == nil || item.Topic.URL != "/p/post/42#post-99" {
		t.Fatalf("notification topic = %#v, want legacy post anchor URL", item.Topic)
	}
}

func TestBuildNotificationPayloadWikiUpdatedKeepsProfileURL(t *testing.T) {
	notification := &eventNotification.Entity{
		EventType: eventNotification.EventTypeWikiUpdated,
		Payload: eventNotification.NotificationPayload{
			TopicId: 42,
			PostId:  99,
			Extra:   eventNotification.Extra{ProfileURL: "/docs/project/page"},
		},
	}
	item := buildNotificationPayload(notification, nil)
	if item.Topic == nil || item.Topic.URL != "/docs/project/page" {
		t.Fatalf("notification topic = %#v, want wiki profile URL", item.Topic)
	}
}

func TestRejectedNotificationRedactsHistoricalOriginalsAndLinksRecovery(t *testing.T) {
	item := buildNotificationPayload(&eventNotification.Entity{EventType: eventNotification.EventTypeReviewRejected, Payload: eventNotification.NotificationPayload{Title: "旧的敏感标题", TopicTitle: "旧的敏感标题", Content: "被拒原文", TemplateParams: eventNotification.NotificationTemplateParams{Preview: "被拒原文"}, TopicId: 42, PostNo: 1}}, nil)
	if item.Title != "" || item.Content != "" || item.Payload.Title != "" || item.Payload.Content != "" || item.Payload.TemplateParams.Preview != "" || item.Topic == nil || item.Topic.Title != "旧******题" || item.Topic.URL != "/settings?tab=content" {
		t.Fatalf("unsafe rejected notification: %+v", item)
	}
}
