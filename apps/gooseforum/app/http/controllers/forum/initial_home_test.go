package forum

import (
	"bytes"
	"fmt"
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/resource"
)

func renderInitialHome(t *testing.T, props HomeProps) string {
	t.Helper()
	return renderInitialHomeWithLayout(t, props, LayoutPayload{Site: SitePayload{Name: "Forum"}})
}

func renderInitialHomeWithLayout(t *testing.T, props HomeProps, layout LayoutPayload) string {
	t.Helper()
	reg, err := newRegistry(resource.GetTemplateFS())
	if err != nil {
		t.Fatal(err)
	}
	var b bytes.Buffer
	payload := PagePayload{Component: PageComponentHome, Layout: layout, Props: props}
	if err := reg.render(&b, "home.gohtml", templateData{Payload: payload, Lang: "en"}); err != nil {
		t.Fatal(err)
	}
	_, rest, ok := strings.Cut(b.String(), `<div id="goose-app" aria-live="polite">`)
	if !ok {
		t.Fatal("no app root")
	}
	visible, crawler, ok := strings.Cut(rest, "<noscript>")
	if !ok {
		t.Fatal("missing non-script fallback")
	}
	fallback, _, closed := strings.Cut(crawler, "</noscript>")
	if !closed || strings.Count(fallback, `<li class="gf-crawler-topic-row">`) != len(props.Topics) {
		t.Fatal("non-script fallback must render every topic")
	}
	if len(props.Topics) > 0 && !strings.Contains(fallback, `<ol class="gf-crawler-topic-items">`) {
		t.Fatal("missing non-script topic list")
	}
	return visible
}

func TestInitialHomeUsesOnlyProjectedText(t *testing.T) {
	topics := []TopicPayload{
		{ID: 1, URL: "/p/post/1", Title: "A <script>bad()</script>", Description: "A <b>summary</b> [:sticker:u_hidden:]", FeedTrace: "secret-tracking-value", Author: TopicAuthorPayload{Username: "private-author"}},
		{ID: 2, URL: "/p/post/2", Description: "Untitled & short", LastUpdateTime: "2020-10-30T09:11:42+08:00", ActivityText: "2020-10-30T09:11:42+08:00"},
		{ID: 3, URL: "javascript:bad()", Description: "[:sticker:unresolved:]"},
	}
	initial := renderInitialHome(t, HomeProps{Topics: topics, Sort: "latest"})
	for _, str := range []string{`data-initial-home`, `href="/p/post/1"`, "A &lt;script&gt;bad()&lt;/script&gt;", "A &lt;b&gt;summary&lt;/b&gt;", "Untitled &amp; short", "(｀・ω・´)", ">2020-10-30<"} {
		if !strings.Contains(initial, str) {
			t.Errorf("missing %q", str)
		}
	}
	for _, str := range []string{"javascript:", "<script", "private-author", "secret-tracking-value", "[:sticker:", "u_hidden", "data-feed-id", "2020-10-30T09:11:42"} {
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

func TestInitialHomeActivity(t *testing.T) {
	now := time.Date(2026, 12, 19, 12, 0, 0, 0, time.UTC)
	for _, tc := range []struct {
		lang string
		age  time.Duration
		want string
	}{
		{"en", -time.Second, "just now"},
		{"zh", 59 * time.Second, "刚刚"},
		{"en", time.Minute, "1 minute ago"},
		{"en", 2 * time.Minute, "2 minutes ago"},
		{"zh", time.Minute, "1 分钟前"},
		{"ja", time.Minute, "1 分前"},
		{"de", time.Minute, "vor 1 Minute"},
		{"de", 2 * time.Minute, "vor 2 Minuten"},
		{"de", time.Hour, "vor 1 Stunde"},
		{"en", time.Hour, "1 hour ago"},
		{"en", 2 * time.Hour, "2 hours ago"},
		{"en", 24 * time.Hour, "1 day ago"},
		{"de", 24 * time.Hour, "vor 1 Tag"},
		{"en", 2 * 24 * time.Hour, "2 days ago"},
		{"de", 2 * 24 * time.Hour, "vor 2 Tagen"},
		{"en", 6 * 24 * time.Hour, "6 days ago"},
		{"zh", 7 * 24 * time.Hour, "2026-12-12"},
	} {
		value := now.Add(-tc.age).Format(time.RFC3339)
		if got := initialHomeActivity(tc.lang, value, now); got != tc.want {
			t.Errorf("%s age %s: got %q, want %q", tc.lang, tc.age, got, tc.want)
		}
	}
	if initialHomeActivity("en", "malformed", now) != "" {
		t.Fatal("invalid time should be omitted")
	}
}

func TestInitialHomeSidebarRequiresLogin(t *testing.T) {
	sidebar := SidebarPayload{Main: []NavItemPayload{
		{Key: "guide", Label: "Guide", URL: "/guide"},
		{Key: "nolabel", Label: "", URL: "/nolabel"},
		{Key: "nourl", Label: "No URL", URL: ""},
	}}
	props := HomeProps{Sort: "latest", Topics: []TopicPayload{{ID: 1, URL: "/p/post/1", Title: "entry"}}}
	guest := renderInitialHomeWithLayout(t, props, LayoutPayload{Site: SitePayload{Name: "Forum"}, Sidebar: sidebar})
	if strings.Contains(guest, "/guide") || strings.Contains(guest, "Guide") {
		t.Fatal("guest preview must not render the personal sidebar menu")
	}
	signedIn := renderInitialHomeWithLayout(t, props, LayoutPayload{
		Site: SitePayload{Name: "Forum"}, Sidebar: sidebar, Viewer: ViewerPayload{IsAuthenticated: true},
	})
	for _, want := range []string{`href="/guide"`, ">Guide<"} {
		if !strings.Contains(signedIn, want) {
			t.Errorf("signed-in preview missing %q", want)
		}
	}
	for _, unwanted := range []string{"/nolabel", "No URL"} {
		if strings.Contains(signedIn, unwanted) {
			t.Errorf("signed-in preview rendered incomplete item %q", unwanted)
		}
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
