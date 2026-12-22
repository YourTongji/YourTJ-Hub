package pushpolicy

import (
	"encoding/json"
	"testing"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/chat/imUserChatConfigs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/chat/messages"
	identity "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/anonymousIdentity"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/eventNotification"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"gorm.io/gorm"
)

func setup(t *testing.T) {
	t.Helper()
	conn := db.Connect()
	if err := conn.AutoMigrate(&users.EntityComplete{}, &users.BlockEntity{}, &taskQueue.Entity{}, &eventNotification.Entity{}, &messages.Entity{}, &imUserChatConfigs.Entity{}); err != nil {
		t.Fatal(err)
	}
	for _, id := range []uint64{98001, 98002} {
		conn.Unscoped().Where("id = ?", id).Delete(&users.EntityComplete{})
		if err := conn.Create(&users.EntityComplete{Id: id, Username: "policy-user-" + string(rune(id)), Email: ""}).Error; err != nil {
			t.Fatal(err)
		}
	}
}
func TestPartialPreferencesPreserveSelectiveSystemDefault(t *testing.T) {
	setup(t)
	off := false
	if _, err := Update(98001, Changes{Chat: &off}); err != nil {
		t.Fatal(err)
	}
	for typ, want := range map[string]bool{"chat_message": false, "mention": true, "like": false, "follow": false, "review_pending": false, "review_approved": true, "review_rejected": true, "badge": false, "system": false} {
		got, err := Allowed(98001, typ)
		if err != nil || got != want {
			t.Errorf("%s = %v,%v want %v", typ, got, err, want)
		}
	}
	on := true
	if _, err := Update(98001, Changes{System: &on}); err != nil {
		t.Fatal(err)
	}
	if got, _ := Allowed(98001, "unregistered_future"); got {
		t.Fatal("unknown event must remain silent even with system opt-in")
	}
	if got, _ := Allowed(98001, "badge"); !got {
		t.Fatal("explicit system opt-in lost")
	}
}
func TestChatSourceChecksAndRollback(t *testing.T) {
	setup(t)
	conn := db.Connect()
	conn.Where("id = ?", 98003).Delete(&messages.Entity{})
	conn.Where("conv_id = ?", 98004).Delete(&imUserChatConfigs.Entity{})
	if err := conn.Create(&messages.Entity{Id: 98003, ConvId: 98004, SenderId: 98002, Content: "private must not be loaded"}).Error; err != nil {
		t.Fatal(err)
	}
	if err := conn.Create(&imUserChatConfigs.Entity{UserId: 98001, PeerId: 98002, ConvId: 98004}).Error; err != nil {
		t.Fatal(err)
	}
	task := Task{UserId: 98001, SourceKind: ChatMessage, SourceId: 98003}
	_, chat, err := Resolve(task)
	if err != nil || chat == nil || chat.Content != "" {
		t.Fatalf("safe source load: %+v %v", chat, err)
	}
	for _, id := range []uint64{task.UserId, chat.SenderId} {
		account := conn.Model(&users.EntityComplete{}).Where("id = ?", id)
		if err := account.Update("is_frozen", users.StatusFrozen).Error; err != nil {
			t.Fatal(err)
		}
		if _, got, err := Resolve(task); err != nil || got != nil {
			t.Fatalf("chat sent with frozen user %d: %v", id, err)
		}
		if err := account.Update("is_frozen", 0).Error; err != nil {
			t.Fatal(err)
		}
	}
	for _, column := range []string{"is_muted", "is_deleted"} {
		conn.Model(&imUserChatConfigs.Entity{}).Where("user_id = ? AND conv_id = ?", 98001, 98004).Update(column, 1)
		_, chat, err = Resolve(task)
		if err != nil || chat != nil {
			t.Fatalf("%s did not suppress", column)
		}
		conn.Model(&imUserChatConfigs.Entity{}).Where("user_id = ? AND conv_id = ?", 98001, 98004).Update(column, 0)
	}
	conn.Model(&messages.Entity{}).Where("id = ?", 98003).Update("is_read", 1)
	_, chat, err = Resolve(task)
	if err != nil || chat != nil {
		t.Fatal("read source sent")
	}
	task.UserId = 98002
	_, chat, err = Resolve(task)
	if err != nil || chat != nil {
		t.Fatal("wrong owner sent")
	}
	conn.Where("dedup_key = ?", "testpush.:chat_message:98003:98001").Delete(&taskQueue.Entity{})
	rollback := conn.Transaction(func(tx *gorm.DB) error {
		if err := Enqueue(tx, "testpush.", 98001, 98003, ChatMessage); err != nil {
			return err
		}
		return gorm.ErrInvalidTransaction
	})
	if rollback == nil {
		t.Fatal("expected rollback")
	}
	var count int64
	conn.Model(&taskQueue.Entity{}).Where("dedup_key = ?", "testpush.:chat_message:98003:98001").Count(&count)
	if count != 0 {
		t.Fatal("rolled back chat queued")
	}
	for i := 0; i < 2; i++ {
		if err := Enqueue(conn, "testpush.", 98001, 98003, ChatMessage); err != nil {
			t.Fatal(err)
		}
	}
	conn.Model(&taskQueue.Entity{}).Where("dedup_key = ?", "testpush.:chat_message:98003:98001").Count(&count)
	if count != 1 {
		t.Fatal("duplicate outbox task")
	}
	var stored taskQueue.Entity
	conn.Where("dedup_key = ?", "testpush.:chat_message:98003:98001").First(&stored)
	if stored.Type != "testpush." {
		t.Fatalf("task type = %q, want the channel family constant", stored.Type)
	}
	var payload map[string]any
	if json.Unmarshal([]byte(stored.TaskJson), &payload) != nil || payload["sourceKind"] != ChatMessage {
		t.Fatal("wrong source envelope")
	}
}

func TestLowValueThrottlePreservesHighValue(t *testing.T) {
	setup(t)
	conn := db.Connect()
	conn.Where("type = ?", "throttle-test").Delete(&taskQueue.Entity{})
	now := time.Now()
	first := taskQueue.Entity{Type: "throttle-test", Status: taskQueue.StatusSuccess, ProcessedAt: now, ScheduleGroup: "web:98001:like:123"}
	if err := conn.Create(&first).Error; err != nil {
		t.Fatal(err)
	}
	second := taskQueue.Entity{Type: "throttle-test", Status: taskQueue.StatusRunning, ProcessedAt: now}
	if err := conn.Create(&second).Error; err != nil {
		t.Fatal(err)
	}
	payload := Task{UserId: 98001}
	n := eventNotification.Entity{EventType: "like", Payload: eventNotification.NotificationPayload{TopicId: 123}}
	blocked, err := Throttle(&second, payload, n, "web")
	if err != nil || !blocked {
		t.Fatalf("low value not throttled %v %v", blocked, err)
	}
	n.EventType = "mention"
	blocked, err = Throttle(&second, payload, n, "web")
	if err != nil || blocked {
		t.Fatal("mention throttled")
	}
	n.EventType = "like"
	n.Payload.TopicId = 124
	blocked, err = Throttle(&second, payload, n, "web")
	if err != nil || blocked {
		t.Fatal("unrelated target throttled")
	}
}

// 节流计数必须限定在被节流行自己的任务族内：未来的任务族若复用同一
// schedule_group 字符串，不得静默抑制推送。
func TestLowValueThrottleIgnoresOtherTaskFamilies(t *testing.T) {
	setup(t)
	conn := db.Connect()
	for _, typ := range []string{"agent-webhook.9", "webpush.98001"} {
		conn.Where("type = ?", typ).Delete(&taskQueue.Entity{})
	}
	now := time.Now()
	other := taskQueue.Entity{Type: "agent-webhook.9", Status: taskQueue.StatusSuccess, ProcessedAt: now, ScheduleGroup: "web:98001:like:123"}
	if err := conn.Create(&other).Error; err != nil {
		t.Fatal(err)
	}
	second := taskQueue.Entity{Type: "webpush.98001", Status: taskQueue.StatusRunning, ProcessedAt: now}
	if err := conn.Create(&second).Error; err != nil {
		t.Fatal(err)
	}
	payload := Task{UserId: 98001}
	n := eventNotification.Entity{EventType: "like", Payload: eventNotification.NotificationPayload{TopicId: 123}}
	blocked, err := Throttle(&second, payload, n, "web")
	if err != nil || blocked {
		t.Fatalf("another task family suppressed this push: blocked=%v err=%v", blocked, err)
	}
}

func TestCompleteEventPolicyGroups(t *testing.T) {
	for typ, want := range map[string]string{"mention": "mentionsAndReplies", "post_reply": "mentionsAndReplies", "comment": "mentionsAndReplies", "quote": "mentionsAndReplies", "repost": "activity", "like": "activity", "follow": "following", "topic_post": "following", "wiki_updated": "following", "badge": "system", "system": "system", "review_pending": "system", "review_approved": "system", "review_rejected": "system", "chat_message": "chat", "inboxmail.delivery": "inboxmail", "unregistered_future": "unknown"} {
		if got := Group(typ); got != want {
			t.Fatalf("%s group %s want %s", typ, got, want)
		}
	}
}

func TestNotificationSourceRejectsDraftAndPurgedContent(t *testing.T) {
	setup(t)
	conn := db.Connect()
	if err := conn.AutoMigrate(&topics.Entity{}, &posts.Entity{}); err != nil {
		t.Fatal(err)
	}
	const topicID, postID, notificationID = uint64(98901), uint64(98902), uint64(98903)
	conn.Unscoped().Where("id = ?", topicID).Delete(&topics.Entity{})
	conn.Unscoped().Where("id = ?", postID).Delete(&posts.Entity{})
	conn.Where("id = ?", notificationID).Delete(&eventNotification.Entity{})
	if err := conn.Create(&topics.Entity{Id: topicID, Title: "private draft", FirstPostId: postID, Status: 0}).Error; err != nil {
		t.Fatal(err)
	}
	if err := conn.Create(&posts.Entity{Id: postID, TopicId: topicID}).Error; err != nil {
		t.Fatal(err)
	}
	if err := conn.Create(&eventNotification.Entity{Id: notificationID, UserId: 98001, EventType: eventNotification.EventTypeMention, Payload: eventNotification.NotificationPayload{TopicId: topicID, PostId: postID, ActorId: 98002, ActorName: "private-member"}}).Error; err != nil {
		t.Fatal(err)
	}
	task := Task{UserId: 98001, NotificationId: notificationID}
	if n, _, err := Resolve(task); err != nil || n.Id != 0 {
		t.Fatalf("draft delivered: %+v %v", n, err)
	}
	conn.Model(&topics.Entity{}).Where("id = ?", topicID).Update("status", 1)
	if n, _, err := Resolve(task); err != nil || n.Id == 0 {
		t.Fatalf("public source suppressed: %+v %v", n, err)
	}
	if err := conn.Model(&posts.Entity{}).Where("id = ?", postID).Update("is_anonymous", true).Error; err != nil {
		t.Fatal(err)
	}
	if n, _, err := Resolve(task); err != nil || n.Id == 0 || n.Payload.ActorId != 0 || n.Payload.ActorName != "" {
		t.Errorf("legacy anonymous actor exposed: %+v %v", n.Payload, err)
	}
	conn.Model(&posts.Entity{}).Where("id = ?", postID).Update("retention_status", posts.RetentionPurged)
	if n, _, err := Resolve(task); err != nil || n.Id != 0 {
		t.Fatalf("purged post delivered: %+v %v", n, err)
	}
}

func TestResolveRechecksPublicIdentityAndAccounts(t *testing.T) {
	setup(t)
	conn := db.Connect()
	must := func(err error) {
		t.Helper()
		if err != nil {
			t.Fatal(err)
		}
	}
	must(conn.AutoMigrate(&topics.Entity{}, &posts.Entity{}, &identity.Persona{}))
	create := func(v any) {
		t.Helper()
		must(conn.Create(v).Error)
		t.Cleanup(func() { conn.Unscoped().Delete(v) })
	}
	persona := identity.Persona{UID: "cb128888888888888888888888888888", Name: "New alias"}
	create(&persona)
	topic := topics.Entity{Status: 1, Title: "Public"}
	create(&topic)
	post := posts.Entity{TopicId: topic.Id, UserId: 98002, PostNo: 1, IsAnonymous: true, PersonaUID: persona.UID}
	create(&post)
	must(conn.Model(&topic).Update("first_post_id", post.Id).Error)
	on := true
	_, err := Update(98001, Changes{Activity: &on, Following: &on})
	must(err)
	resolve := func(kind string, p eventNotification.NotificationPayload) eventNotification.Entity {
		t.Helper()
		n := eventNotification.Entity{UserId: 98001, EventType: kind, Payload: p}
		create(&n)
		got, _, err := Resolve(Task{UserId: n.UserId, NotificationId: n.Id})
		must(err)
		return got
	}
	p := eventNotification.NotificationPayload{TopicId: topic.Id, PostId: post.Id, ActorId: 98002, ActorName: "private", ActorPersonaUID: persona.UID}
	if n := resolve("post_reply", p); n.Id == 0 || n.Payload.ActorId != 0 || n.Payload.ActorName != persona.Name {
		t.Errorf("stale actor: %+v", n.Payload)
	}
	if n := resolve("like", p); n.Id == 0 || n.Payload.ActorPersonaUID != "" || n.Payload.ActorName != "" || n.Payload.ActorId != 0 {
		t.Errorf("like inherited target identity: %+v", n.Payload)
	}
	p.ActorId = 0
	for _, id := range []uint64{98001, 98002} {
		must(conn.Model(&users.EntityComplete{}).Where("id = ?", id).Update("is_frozen", users.StatusFrozen).Error)
		if n := resolve("post_reply", p); n.Id != 0 {
			t.Errorf("frozen %d delivered", id)
		}
		must(conn.Model(&users.EntityComplete{}).Where("id = ?", id).Update("is_frozen", 0).Error)
	}
	p.PostId, p.ActorId = 0, 98002
	if n := resolve("post_reply", p); n.Id != 0 {
		t.Error("unverifiable reply delivered")
	}
	must(conn.Delete(&users.EntityComplete{}, 98002).Error)
	if n := resolve("follow", eventNotification.NotificationPayload{ActorId: 98002}); n.Id != 0 {
		t.Error("closed follow delivered")
	}
}
