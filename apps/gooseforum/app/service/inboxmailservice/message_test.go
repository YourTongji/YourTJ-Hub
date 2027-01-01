package inboxmailservice

import (
	"database/sql"
	"encoding/json"
	"errors"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/pgtest"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

func closeFixtureDB(t testing.TB, db *sql.DB) {
	t.Helper()
	t.Cleanup(func() {
		if err := db.Close(); err != nil {
			t.Error(err)
		}
	})
}

func openDB(t *testing.T) *gorm.DB {
	t.Helper()
	db, err := gorm.Open(pgtest.Dialector(t), &gorm.Config{TranslateError: true})
	if err != nil {
		t.Fatal(err)
	}
	sqlDB, err := db.DB()
	if err != nil {
		t.Fatal(err)
	}
	sqlDB.SetMaxOpenConns(1)
	closeFixtureDB(t, sqlDB)
	if err := db.AutoMigrate(&inboxmail.MessageEntity{}, &inboxmail.MessageVersionEntity{}); err != nil {
		t.Fatal(err)
	}
	return db
}

func block(kind, payload string) inboxmail.Block {
	return inboxmail.Block{Type: kind, Payload: json.RawMessage(payload)}
}

func TestInvalidContentCannotPublish(t *testing.T) {
	db := openDB(t)
	for _, b := range []inboxmail.Block{
		block("future", "{}"),
		block("badge_card", `{"badgeCode":""}`),
		block("badge_card", `{"badgeCode":"welcome","html":"fragment"}`),
		block("badge_card", `{"badgeCode":"a","badgeCode":"b"}`),
		block("badge_card", `{"BadgeCode":"welcome"}`),
		block("badge_card", `{"badgeCode":"a"}{}`),
		block("reward_bundle", `{"attachmentKeys":[]}`),
		block("reward_bundle", `{"attachmentKeys":["a","a"]}`),
		block("reward_bundle", `{"attachmentKeys":[123]}`),
		block("action_card", `{"label":"go","url":"//example.org"}`),
		block("action_card", `{"label":"go","url":"javascript:void(0)"}`),
		block("action_card", `{"label":"<b>go</b>","url":"/topics"}`),
		block("action_card", `{"label":"go","url":"/&#47;example.org"}`),
		block("action_card", "null"),
	} {
		_, err := PublishMessage(db, "welcome", "Welcome", inboxmail.VersionContent{Title: "Title", Blocks: []inboxmail.Block{b}}, 7)
		if !errors.Is(err, ErrInvalidContent) {
			t.Errorf("%s %s: got %v", b.Type, b.Payload, err)
		}
	}
	for _, model := range []any{&inboxmail.MessageEntity{}, &inboxmail.MessageVersionEntity{}} {
		var count int64
		if err := db.Model(model).Count(&count).Error; err != nil || count != 0 {
			t.Fatalf("%T count=%d err=%v", model, count, err)
		}
	}
}

func TestFailedPublicationRollsBackAndCanRetry(t *testing.T) {
	db := openDB(t)
	// Fail after both inserts, at the point the draft would be frozen.
	if err := db.Exec(`CREATE OR REPLACE FUNCTION fail_publish_fn() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'publish interrupted'; END $$; CREATE TRIGGER fail_publish BEFORE UPDATE OF status ON inbox_message_version FOR EACH ROW WHEN (NEW.status = 'published') EXECUTE FUNCTION fail_publish_fn()`).Error; err != nil {
		t.Fatal(err)
	}
	content := inboxmail.VersionContent{Title: "Welcome", BodyMarkdown: "Hello"}
	if _, err := PublishMessage(db, "welcome", "Welcome", content, 7); err == nil || !strings.Contains(err.Error(), "publish interrupted") {
		t.Fatalf("expected injected failure, got %v", err)
	}
	var count int64
	if err := db.Model(&inboxmail.MessageVersionEntity{}).Count(&count).Error; err != nil || count != 0 {
		t.Fatalf("drafts after failure = %d, err = %v", count, err)
	}
	if err := db.Exec("DROP TRIGGER fail_publish ON inbox_message_version").Error; err != nil {
		t.Fatal(err)
	}
	v, err := PublishMessage(db, "welcome", "Welcome", content, 7)
	if err != nil || v.Status != inboxmail.StatusPublished || v.VersionNo != 1 {
		t.Fatalf("retry version = %+v, err = %v", v, err)
	}
}

func TestPublishedRevisionPreservesHistory(t *testing.T) {
	db := openDB(t)
	content := inboxmail.VersionContent{Title: "Welcome", BodyMarkdown: "**hello**\n\n![map](/file/img/map)", Blocks: []inboxmail.Block{
		block("badge_card", `{"badgeCode":"welcome_2026"}`),
		block("reward_bundle", `{"attachmentKeys":["welcome","map"]}`),
		block("action_card", `{"label":"查看","url":"/topics/12"}`),
	}}
	first, err := PublishMessage(db, "welcome", "Welcome", content, 7)
	if err != nil {
		t.Fatal(err)
	}
	hash, err := inboxmail.HashVersionContent(content)
	if err != nil {
		t.Fatal(err)
	}
	if first.Status != inboxmail.StatusPublished || first.PublishedBy != 7 || first.VersionNo != 1 || first.SchemaVersion != 1 || first.ContentHash != hash {
		t.Fatalf("first=%+v", first)
	}
	for _, bad := range []inboxmail.VersionContent{
		{Title: "  "},
		{Title: strings.Repeat("字", 256)},
		{Title: "test", Summary: strings.Repeat("字", 501)},
		{Title: "test", SchemaVersion: 2},
		{Title: "test", Blocks: []inboxmail.Block{block("future", "{}")}},
	} {
		if _, err := PublishRevision(db, first.MessageId, bad, 8); !errors.Is(err, ErrInvalidContent) {
			t.Fatalf("invalid revision: %v", err)
		}
	}
	next, err := PublishRevision(db, first.MessageId, inboxmail.VersionContent{Title: "新", BodyMarkdown: "edited"}, 8)
	if err != nil {
		t.Fatal(err)
	}
	if next.VersionNo != 2 || next.Id == first.Id || next.MessageId != first.MessageId || next.PublishedBy != 8 || next.ContentHash == first.ContentHash {
		t.Fatalf("next=%+v", next)
	}
	old, err := inboxmail.GetVersionByIDTx(db, first.Id)
	if err != nil || old.ContentHash != hash || old.BodyMarkdown != content.BodyMarkdown || len(old.Blocks) != 3 {
		t.Fatalf("old=%+v err=%v", old, err)
	}
	if _, err := PublishRevision(db, 999, content, 8); !errors.Is(err, gorm.ErrRecordNotFound) {
		t.Fatalf("missing parent: %v", err)
	}
}
