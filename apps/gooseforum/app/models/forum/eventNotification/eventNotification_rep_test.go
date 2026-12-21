package eventNotification

import (
	"testing"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
)

func TestClearPreviewsByTopicBlanksPayloadAndStaysPortable(t *testing.T) {
	if err := db.Connect().AutoMigrate(&Entity{}); err != nil {
		t.Fatalf("migrate event notification: %v", err)
	}

	// 目标通知：topicId + postId 匹配，预览与正文都应被清空。
	target := Entity{
		UserId:    1,
		EventType: EventTypeComment,
		TopicID:   1001,
		Payload: NotificationPayload{
			Title:   "someone replied",
			Content: "sensitive body",
			TopicId: 1001,
			PostId:  2001,
			TemplateParams: NotificationTemplateParams{
				Preview: "sensitive preview",
			},
		},
	}
	if err := Create(&target); err != nil {
		t.Fatalf("create target notification: %v", err)
	}
	// 同话题但 postId 不匹配：不应被改动。
	unrelated := Entity{
		UserId:    1,
		EventType: EventTypeComment,
		TopicID:   1001,
		Payload: NotificationPayload{
			Title:   "another reply",
			Content: "keep me",
			TopicId: 1001,
			PostId:  3001,
			TemplateParams: NotificationTemplateParams{
				Preview: "keep me preview",
			},
		},
	}
	if err := Create(&unrelated); err != nil {
		t.Fatalf("create unrelated notification: %v", err)
	}
	// 不同话题的通知：不应被改动。
	otherTopic := Entity{
		UserId:    1,
		EventType: EventTypeComment,
		TopicID:   1999,
		Payload: NotificationPayload{
			Title:   "other topic reply",
			Content: "keep other",
			TopicId: 1999,
			PostId:  2001,
			TemplateParams: NotificationTemplateParams{
				Preview: "keep other preview",
			},
		},
	}
	if err := Create(&otherTopic); err != nil {
		t.Fatalf("create other-topic notification: %v", err)
	}

	if err := ClearPreviewsByTopic(1001, 2001); err != nil {
		t.Fatalf("ClearPreviewsByTopic: %v", err)
	}

	reloadedTarget := findByID(t, target.Id)
	if reloadedTarget.Id == 0 {
		t.Fatal("target notification missing after clear")
	}
	if reloadedTarget.Payload.TemplateParams.Preview != "" {
		t.Fatalf("target preview not cleared: %q", reloadedTarget.Payload.TemplateParams.Preview)
	}
	if reloadedTarget.Payload.Content != "" {
		t.Fatalf("target content not cleared: %q", reloadedTarget.Payload.Content)
	}
	if reloadedTarget.Payload.TopicId != 1001 || reloadedTarget.Payload.PostId != 2001 {
		t.Fatalf("target identity fields lost: %#v", reloadedTarget.Payload)
	}

	reloadedUnrelated := findByID(t, unrelated.Id)
	if reloadedUnrelated.Id == 0 {
		t.Fatal("unrelated notification missing after clear")
	}
	if reloadedUnrelated.Payload.TemplateParams.Preview != "keep me preview" {
		t.Fatalf("unrelated preview was modified: %q", reloadedUnrelated.Payload.TemplateParams.Preview)
	}

	reloadedOther := findByID(t, otherTopic.Id)
	if reloadedOther.Id == 0 {
		t.Fatal("other-topic notification missing after clear")
	}
	if reloadedOther.Payload.TemplateParams.Preview != "keep other preview" {
		t.Fatalf("other-topic preview was modified: %q", reloadedOther.Payload.TemplateParams.Preview)
	}
}

func TestClearPreviewsByTopicByTopicOnly(t *testing.T) {
	if err := db.Connect().AutoMigrate(&Entity{}); err != nil {
		t.Fatalf("migrate event notification: %v", err)
	}

	first := Entity{
		UserId:    1,
		EventType: EventTypeTopicPost,
		TopicID:   2001,
		Payload: NotificationPayload{
			Title:   "post in followed topic",
			Content: "preview body",
			TopicId: 2001,
			PostId:  9001,
			TemplateParams: NotificationTemplateParams{
				Preview: "preview text",
			},
		},
	}
	if err := Create(&first); err != nil {
		t.Fatalf("create notification: %v", err)
	}

	// postId=0 表示清空整个话题的所有通知预览。
	if err := ClearPreviewsByTopic(2001, 0); err != nil {
		t.Fatalf("ClearPreviewsByTopic(topic only): %v", err)
	}

	reloaded := findByID(t, first.Id)
	if reloaded.Id == 0 {
		t.Fatal("notification missing after clear")
	}
	if reloaded.Payload.TemplateParams.Preview != "" || reloaded.Payload.Content != "" {
		t.Fatalf("topic-level preview not cleared: %#v", reloaded.Payload)
	}
}

// findByID 通过 QueryByUserId 分页读取定位通知，验证 payload 在重新序列化后仍可解析。
func findByID(t *testing.T, id uint64) Entity {
	t.Helper()
	notifications, err := QueryByUserId(1, 100, 0, false)
	if err != nil {
		t.Fatalf("QueryByUserId: %v", err)
	}
	for _, item := range notifications {
		if item.Id == id {
			return *item
		}
	}
	return Entity{}
}

func TestCategoriesFilterBeforeLimitAndPreserveMentionReason(t *testing.T) {
	conn := db.Connect()
	if err := conn.AutoMigrate(&Entity{}); err != nil {
		t.Fatal(err)
	}
	const owner = 98761
	t.Cleanup(func() { conn.Where("user_id IN ?", []uint64{owner, owner + 1}).Delete(&Entity{}) })
	rows := []*Entity{{UserId: owner, EventType: EventTypePostReply, HasDirectMention: true, Payload: NotificationPayload{HasDirectMention: true}}, {UserId: owner, EventType: EventTypeComment}, {UserId: owner, EventType: EventTypeLike}, {UserId: owner, EventType: EventTypeMention, IsRead: true}, {UserId: owner, EventType: "legacy"}}
	if err := CreateBatch(rows, 100); err != nil {
		t.Fatal(err)
	}
	if err := Create(&Entity{UserId: owner + 1, EventType: EventTypePostReply, HasDirectMention: true}); err != nil {
		t.Fatal(err)
	}
	tests := []struct {
		category string
		unread   bool
		want     uint64
	}{{"mentions", false, rows[3].Id}, {"replies", true, rows[1].Id}, {"likes", true, rows[2].Id}, {"system", true, rows[4].Id}}
	for _, tt := range tests {
		got, err := QueryByUserId(owner, 1, 0, tt.unread, tt.category)
		if err != nil || len(got) != 1 || got[0].Id != tt.want {
			t.Fatalf("%s unread=%v got=%+v err=%v", tt.category, tt.unread, got, err)
		}
	}
	for _, tc := range []struct {
		categories []string
		want       int64
	}{
		{[]string{}, 0}, {[]string{"replies"}, 2}, {[]string{"mentions"}, 0},
		{[]string{"likes"}, 1}, {[]string{"following"}, 0}, {[]string{"system"}, 1},
		{[]string{"replies", "mentions"}, 2},
		{[]string{"replies", "mentions", "likes", "following", "system"}, 4},
	} {
		count, err := GetUnreadBadgeCount(owner, tc.categories)
		if err != nil || count != tc.want {
			t.Fatalf("badge %v: got %d want %d err %v", tc.categories, count, tc.want, err)
		}
	}

	if mentions, err := QueryByUserId(owner, 10, 0, true, "mentions"); err != nil || len(mentions) != 0 {
		t.Fatalf("reply leaked into unread mentions: %+v %v", mentions, err)
	}
	got, err := QueryByUserId(owner, 1, rows[1].Id, true, "replies")
	if err != nil || len(got) != 1 || got[0].Id != rows[0].Id || !got[0].Payload.HasDirectMention {
		t.Fatalf("reply cursor reason: %+v %v", got, err)
	}
}
