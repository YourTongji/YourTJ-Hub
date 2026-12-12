package inboxmailservice

import (
	"encoding/json"
	"errors"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/markdown2html"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

func TestPreviewUsesForumMarkdownAndOnlyRegisteredBlocks(t *testing.T) {
	body := "**欢迎**\n\n![位置](/file/img/map.png)\n\n<script>inline()</script>\n\n[跳转](javascript:void(0))"
	view, err := Preview(inboxmail.VersionContent{Title: "Welcome", BodyMarkdown: body})
	if err != nil {
		t.Fatal(err)
	}
	if view.BodyMarkdown != body || view.RenderedHTML != markdown2html.PostMarkdownToHTML(body) ||
		!strings.Contains(view.RenderedHTML, `src="/file/img/map.png"`) || strings.Contains(view.RenderedHTML, "<script") ||
		strings.Contains(view.RenderedHTML, "javascript:") || view.Blocks == nil || view.SchemaVersion != 1 {
		t.Fatalf("unexpected presentation: %+v", view)
	}
	if _, err = Preview(inboxmail.VersionContent{Title: "invalid", Blocks: []inboxmail.Block{block("future", "{}")}}); !errors.Is(err, ErrInvalidContent) {
		t.Fatalf("unknown block: %v", err)
	}
}

func TestReadUsesExactPublishedVersion(t *testing.T) {
	db := openDB(t)
	v, err := PublishMessage(db, "notice", "Notice", inboxmail.VersionContent{Title: "Original", BodyMarkdown: "first", Blocks: []inboxmail.Block{block("badge_card", `{"badgeCode":"welcome"}`)}}, 7)
	if err != nil {
		t.Fatal(err)
	}
	if _, err = PublishRevision(db, v.MessageId, inboxmail.VersionContent{Title: "Revision", BodyMarkdown: "second"}, 7); err != nil {
		t.Fatal(err)
	}
	view, err := ReadVersion(db, v.Id)
	if err != nil || view.Title != "Original" || view.BodyMarkdown != "first" || len(view.Blocks) != 1 {
		t.Fatalf("pinned view=%+v err=%v", view, err)
	}
	draft, err := inboxmail.CreateDraftVersionTx(db, v.MessageId, inboxmail.VersionContent{Title: "Draft"}, 7)
	if err != nil {
		t.Fatal(err)
	}
	if _, err = ReadVersion(db, draft.Id); !errors.Is(err, inboxmail.ErrVersionNotFound) {
		t.Fatalf("draft read: %v", err)
	}
}

func TestUnsupportedStoredBlockNeverEchoesRawPayload(t *testing.T) {
	db := openDB(t)
	m, err := inboxmail.CreateMessageTx(db, "future", "Future", 1)
	if err != nil {
		t.Fatal(err)
	}
	v, err := inboxmail.CreateDraftVersionTx(db, m.Id, inboxmail.VersionContent{
		Title: "Future", BodyMarkdown: "still readable",
		Blocks: []inboxmail.Block{block("future", `{"secret":"never-echo"}`), block("action_card", `{"url":"//never-echo","label":"invalid"}`)},
	}, 1)
	if err != nil {
		t.Fatal(err)
	}
	if _, err = inboxmail.PublishVersionTx(db, v.Id, 1, v.CreatedAt); err != nil {
		t.Fatal(err)
	}
	view, err := ReadVersion(db, v.Id)
	if err != nil {
		t.Fatal(err)
	}
	encoded, err := json.Marshal(view)
	if err != nil || strings.Contains(string(encoded), "never-echo") || view.BodyMarkdown != "still readable" || len(view.Blocks) != 2 || view.Blocks[0].Type != "unsupported" || view.Blocks[1].Type != "unsupported" {
		t.Fatalf("unsafe fallback: %s, err=%v", encoded, err)
	}
}
