package forum

import (
	"bytes"
	"fmt"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/resource"
)

func renderInitialHome(t *testing.T, props HomeProps) string {
	t.Helper()
	reg, err := newRegistry(resource.GetTemplateFS())
	if err != nil {
		t.Fatal(err)
	}
	var b bytes.Buffer
	payload := PagePayload{Component: PageComponentHome, Layout: LayoutPayload{Site: SitePayload{Name: "Forum"}}, Props: props}
	if err := reg.render(&b, "home.gohtml", templateData{Payload: payload, Lang: "en"}); err != nil {
		t.Fatal(err)
	}
	_, rest, ok := strings.Cut(b.String(), `<div id="goose-app" aria-live="polite">`)
	if !ok {
		t.Fatal("no app root")
	}
	visible, crawler, ok := strings.Cut(rest, "<noscript>")
	if !ok || !strings.Contains(crawler, "gf-crawler-topic-list") {
		t.Fatal("missing non-script fallback")
	}
	return visible
}

func TestInitialHomeUsesOnlyProjectedText(t *testing.T) {
	topics := []TopicPayload{
		{ID: 1, URL: "/p/post/1", Title: "A <script>bad()</script>", Description: "A <b>summary</b> [:sticker:u_hidden:]", FeedTrace: "secret-tracking-value", Author: TopicAuthorPayload{Username: "private-author"}},
		{ID: 2, URL: "/p/post/2", Description: "Untitled & short"},
		{ID: 3, URL: "javascript:bad()", Description: "[:sticker:unresolved:]"},
	}
	initial := renderInitialHome(t, HomeProps{Topics: topics, Sort: "latest"})
	for _, str := range []string{`data-initial-home`, `href="/p/post/1"`, "A &lt;script&gt;bad()&lt;/script&gt;", "A &lt;b&gt;summary&lt;/b&gt;", "Untitled &amp; short", "(｀・ω・´)"} {
		if !strings.Contains(initial, str) {
			t.Errorf("missing %q", str)
		}
	}
	for _, str := range []string{"javascript:", "<script", "private-author", "secret-tracking-value", "[:sticker:", "u_hidden", "data-feed-id"} {
		if strings.Contains(initial, str) {
			t.Fatalf("unexpected text %q", str)
		}
	}
	if strings.Count(initial, "Untitled &amp; short") != 1 {
		t.Fatal("untitled excerpt repeated")
	}
	if strings.Contains(renderInitialHome(t, HomeProps{}), "data-initial-home") {
		t.Fatal("empty feed invented a list")
	}
}

func TestInitialHomeBoundsRowsAndMirrorsPinnedSelection(t *testing.T) {
	var topics []TopicPayload
	for i := 1; i <= 20; i++ {
		topics = append(topics, TopicPayload{ID: uint64(i), URL: fmt.Sprintf("/p/post/%d", i), Title: fmt.Sprintf("entry-%02d", i)})
	}
	topics[0].PinWeight = 2
	topics[1].PinWeight = 1
	latest := renderInitialHome(t, HomeProps{Sort: "latest", Topics: topics})
	if !strings.Contains(latest, "entry-01") || strings.Contains(latest, "entry-02") || !strings.Contains(latest, "entry-03") || strings.Count(latest, "/p/post/") != 12 {
		t.Fatal("latest must compact pinned topics, keeping the first 12 visible links")
	}
	hot := renderInitialHome(t, HomeProps{Sort: "hot", Topics: topics})
	if !strings.Contains(hot, "entry-02") || strings.Contains(hot, "entry-13") || strings.Count(hot, "/p/post/") != 12 {
		t.Fatal("unexpected reorder or unbounded output")
	}
}
