package forum

import (
	"encoding/json"
	"errors"
	"net/http/httptest"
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
	"github.com/gin-gonic/gin"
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
	source := posts.Entity{TopicId: topic.Id, PostNo: 1, UserId: author.Id}
	if err := db.Create(&source).Error; err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Unscoped().Delete(&source) })
	if err := db.Model(&topic).Updates(map[string]any{"first_post_id": source.Id, "title": "Batch topic"}).Error; err != nil {
		t.Fatal(err)
	}
	rows := make([]*eventNotification.Entity, notificationservice.DefaultNotificationPageSize)
	for i := range rows {
		p := eventNotification.NotificationPayload{TopicId: topic.Id, PostId: source.Id, ActorId: author.Id, ActorName: "旧名字"}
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
	for _, table := range []string{persona.TableName(), author.TableName(), topic.TableName(), source.TableName()} {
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
	reply := posts.Entity{TopicId: topic.Id, PostNo: 2, Content: "回复内容"}
	if err := db.Create(&reply).Error; err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Unscoped().Delete(&reply) })
	var notices []*eventNotification.Entity
	for _, event := range []string{eventNotification.EventTypeLike, eventNotification.EventTypePostReply, eventNotification.EventTypeMention, eventNotification.EventTypeReviewPending} {
		notices = append(notices, &eventNotification.Entity{
			EventType: event,
			Payload:   eventNotification.NotificationPayload{TopicId: topic.Id, PostId: reply.Id, PostNo: 2, Content: "回复内容"},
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

func TestNotificationActorAndReplyPrivacy(t *testing.T) {
	db := dbconnect.Connect()
	if err := db.AutoMigrate(&users.EntityComplete{}, &identity.Persona{}, &topics.Entity{}, &posts.Entity{}); err != nil {
		t.Fatal(err)
	}
	create := func(v any) {
		t.Helper()
		if err := db.Create(v).Error; err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { db.Unscoped().Delete(v) })
	}
	owner := users.EntityComplete{Username: "private-handle", Nickname: "private-nick", AvatarUrl: "/private-avatar"}
	create(&owner)
	topic := topics.Entity{Title: "Public title", Status: 1}
	create(&topic)
	first := posts.Entity{TopicId: topic.Id, PostNo: 1}
	create(&first)
	if err := db.Model(&topic).Update("first_post_id", first.Id).Error; err != nil {
		t.Fatal(err)
	}
	alias := identity.Persona{UID: "b7777777777777777777777777777777", Name: "Alias"}
	create(&alias)
	reply := posts.Entity{TopicId: topic.Id, UserId: owner.Id, PostNo: 2, Content: "secret reply"}
	create(&reply)
	anon := posts.Entity{TopicId: topic.Id, UserId: owner.Id, PostNo: 3, IsAnonymous: true, PersonaUID: alias.UID}
	create(&anon)
	notice := func(k string, id, private uint64) *eventNotification.Entity {
		return &eventNotification.Entity{EventType: k, PrivateActorID: private, Payload: eventNotification.NotificationPayload{
			TopicId: topic.Id, PostId: id, ActorId: owner.Id, ActorName: owner.Username,
			Extra: eventNotification.Extra{FollowerName: "private-follower", ProfileURL: "/private-url"},
		}}
	}
	for _, tc := range []struct {
		label string
		row   *eventNotification.Entity
		want  string
	}{
		{"legacy persona", notice("post_reply", anon.Id, 0), alias.Name},
		{"private only", notice("post_reply", 0, owner.Id), ""},
		{"like on anonymous source", notice("like", anon.Id, 0), ""},
	} {
		item := notificationItemsForTest(t, []*eventNotification.Entity{tc.row})[0]
		data, err := json.Marshal(item)
		if err != nil {
			t.Fatal(err)
		}
		if item.Actor.ID != 0 || item.Payload.ActorId != 0 || strings.Contains(string(data), "private-") || item.Actor.Username != tc.want {
			t.Errorf("%s: %s", tc.label, data)
		}
	}
	check := func(label string, visible bool) {
		var rows []*eventNotification.Entity
		for _, k := range []string{"post_reply", "mention", "comment", "topic_post", "quote", "like", "repost"} {
			n := notice(k, reply.Id, 0)
			n.Payload.Title, n.Payload.Content, n.Payload.TemplateParams.Preview = "stale", "stale", "stale"
			rows = append(rows, n)
		}
		for _, item := range notificationItemsForTest(t, rows) {
			data, err := json.Marshal(item)
			if err != nil {
				t.Fatal(err)
			}
			if item.Topic == nil || item.Topic.Title != topic.Title || item.ContentUnavailable == visible || strings.Contains(string(data), "stale") || strings.Contains(string(data), "secret reply") != visible || strings.Contains(string(data), "**") {
				t.Errorf("%s %s: wrong preview visibility", label, item.EventType)
			}
		}
	}
	orphan := notice("post_reply", 0, 0)
	orphan.Payload.PostNo, orphan.Payload.Content = 3, reply.Content
	missing := notificationItemsForTest(t, []*eventNotification.Entity{orphan})[0]
	if missing.Content != "" || missing.Actor.ID != 0 || missing.Topic == nil || missing.Topic.Title != topic.Title {
		t.Errorf("unverifiable legacy reply: %+v", missing)
	}
	if err := db.Model(&reply).Update("content", "**secret reply**").Error; err != nil {
		t.Fatal(err)
	}
	check("public", true)
	if err := db.Model(&reply).Update("process_status", posts.ProcessStatusBlocked).Error; err != nil {
		t.Fatal(err)
	}
	check("blocked", false)
	if err := db.Model(&reply).Updates(map[string]any{"process_status": posts.ProcessStatusNormal, "visibility_status": posts.VisibilityUserDeleted}).Error; err != nil {
		t.Fatal(err)
	}
	check("tombstone", false)
	if err := db.Delete(&owner).Error; err != nil {
		t.Fatal(err)
	}
	follow := notice("follow", 0, 0)
	follow.Payload.TopicId = 0
	follow.Payload.Title = "private-handle followed you"
	item := notificationItemsForTest(t, []*eventNotification.Entity{follow})[0]
	data, err := json.Marshal(item)
	if err != nil {
		t.Fatal(err)
	}
	if item.Actor.ID != 0 || item.Payload.ActorId != 0 || strings.Contains(string(data), "private-") || item.Actor.Username != "已注销用户" {
		t.Errorf("closed actor: %s", data)
	}
}

func TestNotificationsPageReportsLookupFailure(t *testing.T) {
	db := dbconnect.Connect()
	if err := db.AutoMigrate(&eventNotification.Entity{}, &topics.Entity{}, &posts.Entity{}); err != nil {
		t.Fatal(err)
	}
	row := eventNotification.Entity{UserId: uint64(time.Now().UnixNano()), EventType: "like", Payload: eventNotification.NotificationPayload{TopicId: 42}}
	if err := db.Create(&row).Error; err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Delete(&row) })
	c, _ := gin.CreateTestContext(httptest.NewRecorder())
	c.Request = httptest.NewRequest("GET", "/notifications?filter=unread&category=likes", nil)
	c.Set("userId", row.UserId)
	fail := false
	cb := db.Callback().Query()
	if err := cb.Before("gorm:query").Register(t.Name(), func(tx *gorm.DB) {
		if fail && tx.Statement.Table == (&topics.Entity{}).TableName() {
			tx.AddError(errors.New("topic lookup failed"))
		}
	}); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		if err := cb.Remove(t.Name()); err != nil {
			t.Error(err)
		}
	})
	for _, broken := range []bool{true, false} {
		fail = broken
		props := buildNotificationsPageProps(c)
		if props.LoadFailed != broken || props.UnreadCount != 1 || (!broken && len(props.Notifications) != 1) {
			t.Errorf("failure=%v: %+v", broken, props)
		}
	}
}
