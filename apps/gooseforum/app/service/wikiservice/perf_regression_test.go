package wikiservice

import (
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/wikiPages"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/searchservice"
	"gorm.io/gorm"
)

func recordWikiQueries(t *testing.T) *[]string {
	t.Helper()
	var sqls []string
	conn := dbconnect.Connect()
	cbName := "test:record_wiki_queries_" + t.Name()
	err := conn.Callback().Query().After("gorm:query").Register(cbName, func(tx *gorm.DB) {
		if tx.Statement != nil {
			sqls = append(sqls, tx.Statement.SQL.String())
		}
	})
	if err != nil {
		t.Fatalf("register query callback: %v", err)
	}
	t.Cleanup(func() {
		_ = conn.Callback().Query().Remove(cbName)
	})
	return &sqls
}

func assertNoLargeWikiColumns(t *testing.T, label string, sqls []string) {
	t.Helper()
	for _, q := range sqls {
		lower := strings.ToLower(q)
		if !strings.Contains(lower, "wiki_pages") {
			continue
		}
		if strings.Contains(lower, "select *") ||
			strings.Contains(lower, "rendered_html") ||
			strings.Contains(lower, "para_anchors") {
			t.Fatalf("%s selected large wiki_pages body columns in SQL: %s", label, q)
		}
	}
}

func TestSearchPagesBatchesAndAvoidsLargeWikiColumns(t *testing.T) {
	setupWikiTestDB(t)
	now := time.Now().UTC().Truncate(time.Second)

	pub := seedProjectedWikiPage(t, "老乌龙茶", "老乌龙茶/必修课", "必修课", now)
	pub.Content = strings.Repeat("高数评价正文", 1000)
	pub.RenderedHTML = "<p>" + strings.Repeat("高数评价正文", 1000) + "</p>"
	pub.Toc = `[{"id":"s1","text":"s1","level":2}]`
	pub.ParaAnchors = `[{"anchor":"p1","heading":"s1","text":"高数"}]`
	if err := wikiPages.Save(&pub); err != nil {
		t.Fatalf("save public wiki page: %v", err)
	}

	hidden := seedProjectedWikiPage(t, "老乌龙茶", "老乌龙茶/草稿", "草稿", now)
	if err := dbconnect.Connect().Model(&topics.Entity{}).
		Where("id = ?", hidden.TopicId).
		Update("status", 0).Error; err != nil {
		t.Fatalf("hide topic: %v", err)
	}

	prevHits := searchWikiPageHits
	prevCount := countWikiPages
	t.Cleanup(func() {
		searchWikiPageHits = prevHits
		countWikiPages = prevCount
	})
	searchWikiPageHits = func(query string, limit int) (*searchservice.WikiPageSearchResponse, error) {
		hits := make([]searchservice.WikiPageHit, 0, 12)
		for i := range 10 {
			hits = append(hits, searchservice.WikiPageHit{
				PageId:  pub.Id,
				Title:   pub.Title,
				Heading: "高数",
				Anchor:  "p" + string(rune('a'+i)),
				Snippet: "高数",
				Score:   float64(10 - i),
			})
		}
		hits = append(hits, searchservice.WikiPageHit{
			PageId:  hidden.Id,
			Title:   hidden.Title,
			Anchor:  "p1",
			Snippet: "草稿",
			Score:   99,
		})
		return &searchservice.WikiPageSearchResponse{Hits: hits, Total: int64(len(hits))}, nil
	}
	countWikiPages = func(query string) (int64, error) { return 1, nil }

	sqls := recordWikiQueries(t)
	resp, err := SearchPages("高数", 12)
	if err != nil {
		t.Fatalf("SearchPages failed: %v", err)
	}
	if len(resp.Items) != 1 || resp.Items[0].Path != pub.Path || len(resp.Items[0].Anchors) != 10 {
		t.Fatalf("unexpected search aggregation: %+v", resp.Items)
	}
	if resp.Items[0].Score != 10 {
		t.Fatalf("expected max score 10, got %v", resp.Items[0].Score)
	}
	assertNoLargeWikiColumns(t, "SearchPages", *sqls)
	if len(*sqls) > 2 {
		t.Fatalf("expected batched queries (<=2 SQL) for 11 hits across 2 pages, got %d SQLs: %v", len(*sqls), *sqls)
	}
}

func TestWikiQueryMetadataAvoidsLargeBodyColumns(t *testing.T) {
	setupWikiTestDB(t)
	now := time.Now().UTC().Truncate(time.Second)

	page := seedProjectedWikiPage(t, "老乌龙茶", "老乌龙茶/必修课", "必修课", now)
	page.Content = strings.Repeat("正文", 1000)
	page.RenderedHTML = "<p>" + strings.Repeat("正文", 1000) + "</p>"
	page.Toc = `[{"id":"a","text":"a","level":2}]`
	page.ParaAnchors = `[{"anchor":"p1","heading":"a","text":"正文"}]`
	page.LastCommitAt = &now
	page.ContributorsJSON = `[{"name":"Alice","username":"alice","count":3}]`
	if err := wikiPages.Save(&page); err != nil {
		t.Fatalf("save wiki page: %v", err)
	}

	t.Run("BuildHome", func(t *testing.T) {
		sqls := recordWikiQueries(t)
		home, err := BuildHome()
		if err != nil {
			t.Fatalf("BuildHome: %v", err)
		}
		if len(home.Namespaces) != 1 || len(home.Recent) != 1 {
			t.Fatalf("unexpected home data: %+v", home)
		}
		assertNoLargeWikiColumns(t, "BuildHome", *sqls)
		wikiPageQueries := 0
		for _, q := range *sqls {
			if strings.Contains(strings.ToLower(q), "wiki_pages") {
				wikiPageQueries++
			}
		}
		if wikiPageQueries != 1 {
			t.Fatalf("expected BuildHome to query wiki_pages once, got %d queries", wikiPageQueries)
		}
	})

	t.Run("BuildTree", func(t *testing.T) {
		InvalidateTreeCache()
		sqls := recordWikiQueries(t)
		tree, err := BuildTree(page.Path)
		if err != nil {
			t.Fatalf("BuildTree: %v", err)
		}
		if len(tree) != 1 || len(tree[0].Nodes) != 1 {
			t.Fatalf("unexpected tree: %+v", tree)
		}
		assertNoLargeWikiColumns(t, "BuildTree", *sqls)
	})

	t.Run("BuildContributors", func(t *testing.T) {
		sqls := recordWikiQueries(t)
		contributors := BuildContributors(page.Id)
		if len(contributors) != 1 || contributors[0].Username != "Alice" || contributors[0].Count != 3 {
			t.Fatalf("unexpected contributors: %+v", contributors)
		}
		assertNoLargeWikiColumns(t, "BuildContributors", *sqls)
	})
}
