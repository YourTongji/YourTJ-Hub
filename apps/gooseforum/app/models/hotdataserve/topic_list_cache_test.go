package hotdataserve

import (
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/localcache"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/category"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/dailyStats"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pageConfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicCategoryIndex"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

func TestTopicListCacheReadsTopics(t *testing.T) {
	conn := dbconnect.Connect()
	if err := conn.AutoMigrate(&topics.Entity{}, &category.Entity{}, &topicCategoryIndex.Entity{}, &users.EntityComplete{}, &posts.Entity{}); err != nil {
		t.Fatalf("migrate topic list cache tables: %v", err)
	}
	conn.Where("1 = 1").Delete(&topics.Entity{})
	conn.Where("1 = 1").Delete(&category.Entity{})
	conn.Where("1 = 1").Delete(&topicCategoryIndex.Entity{})
	conn.Where("1 = 1").Delete(&users.EntityComplete{})
	conn.Unscoped().Where("id = ?", 1010).Delete(&posts.Entity{})
	ClearTopicCategoryCache()
	ClearTopicListCache()

	now := time.Date(2026, 7, 7, 12, 0, 0, 0, time.UTC)
	conn.Create(&users.EntityComplete{Id: 1, Username: "author"})
	conn.Create(&category.Entity{Id: 3, Name: "General", Slug: "general"})
	conn.Create(&posts.Entity{Id: 1010, TopicId: 10, PostNo: 1, UserId: 1, Content: "first", ProcessStatus: posts.ProcessStatusNormal, CreatedAt: now, UpdatedAt: now})
	conn.Create(&topics.Entity{
		Id:            10,
		Title:         "topic title",
		Excerpt:       "topic excerpt",
		FirstImageURL: "/a.png",
		CategoryIds:   []uint64{3},
		UserId:        1,
		Status:        1,
		ProcessStatus: 0,
		FirstPostId:   1010,
		ReplyCount:    2,
		ViewCount:     9,
		PinWeight:     7,
		Posters:       []topics.Poster{{UserID: 1}},
		CreatedAt:     now,
		UpdatedAt:     now,
	})
	conn.Create(&topicCategoryIndex.Entity{TopicId: 10, CategoryId: 3, Effective: 1})

	page := GetLatestTopicsSimpleVoPaginated(0, 1, "latest")
	if len(page.Topics) != 1 {
		t.Fatalf("latest topics len=%d, want 1", len(page.Topics))
	}
	item := page.Topics[0]
	if item.Id != 10 || item.Title != "topic title" || item.Description != "topic excerpt" || item.Categories[0] != "General" {
		t.Fatalf("topic list item mismatch: %#v", item)
	}

	categoryPage := GetTopicsByCategorySimpleVo(0, 3, "latest", 1)
	if len(categoryPage.Topics) != 1 || categoryPage.Topics[0].Id != 10 {
		t.Fatalf("category topic page=%#v, want topic 10", categoryPage.Topics)
	}
}

func TestInvalidateTopicListCacheForCategories(t *testing.T) {
	// Hold every sort/page for the home feed and both test categories at
	// once. Capacity eviction is independent of targeted invalidation.
	previous := topicSimpleVoCache
	topicSimpleVoCache = &localcache.Cache[TopicSimpleVoPage]{MaxEntries: uint64(3 * maxCachedTopicPage * len(topicListSorts))}
	t.Cleanup(func() { topicSimpleVoCache = previous })

	for page := 1; page <= maxCachedTopicPage; page++ {
		for _, sort := range topicListSorts {
			topicSimpleVoCache.Set(latestTopicsCacheKey(sort, page), TopicSimpleVoPage{}, time.Minute)
			topicSimpleVoCache.Set(topicsByCategoryCacheKey(3, sort, page), TopicSimpleVoPage{}, time.Minute)
			topicSimpleVoCache.Set(topicsByCategoryCacheKey(4, sort, page), TopicSimpleVoPage{}, time.Minute)
		}
	}

	InvalidateTopicListCacheForCategories(3, 3, 0)

	for page := 1; page <= maxCachedTopicPage; page++ {
		for _, sort := range topicListSorts {
			for _, key := range []string{latestTopicsCacheKey(sort, page), topicsByCategoryCacheKey(3, sort, page)} {
				loaded := false
				if _, err := topicSimpleVoCache.GetOrLoadE(key, func() (TopicSimpleVoPage, error) {
					loaded = true
					return TopicSimpleVoPage{}, nil
				}, time.Minute); err != nil {
					t.Fatalf("reload invalidated key %q: %v", key, err)
				} else if !loaded {
					t.Fatalf("key %q remained cached after topic invalidation", key)
				}
			}
		}
	}

	for page := 1; page <= maxCachedTopicPage; page++ {
		for _, sort := range topicListSorts {
			key := topicsByCategoryCacheKey(4, sort, page)
			loaded := false
			if _, err := topicSimpleVoCache.GetOrLoadE(key, func() (TopicSimpleVoPage, error) {
				loaded = true
				return TopicSimpleVoPage{}, nil
			}, time.Minute); err != nil {
				t.Fatalf("read unaffected category key: %v", err)
			} else if loaded {
				t.Fatalf("unaffected category page was invalidated: %q", key)
			}
		}
	}
}

func TestCategoryCacheReadsCleanCategories(t *testing.T) {
	conn := dbconnect.Connect()
	if err := conn.AutoMigrate(&category.Entity{}); err != nil {
		t.Fatalf("migrate category cache tables: %v", err)
	}
	conn.Unscoped().Delete(&category.Entity{}, 980003)
	ClearCategoryCache()

	conn.Create(&category.Entity{Id: 980003, Name: "Clean", Slug: "clean", Sort: 9})
	categories := GetCategory()
	if len(categories) == 0 {
		t.Fatal("categories empty, want clean category")
	}
	if got := CategoryMap()[980003]; got == nil || got.Name != "Clean" {
		t.Fatalf("category map item=%#v, want Clean", got)
	}
}

func TestSiteStatsReadsTopicPostMaxIds(t *testing.T) {
	conn := dbconnect.Connect()
	if err := conn.AutoMigrate(&topics.Entity{}, &posts.Entity{}, &users.EntityComplete{}, &dailyStats.Entity{}, &pageConfig.Entity{}); err != nil {
		t.Fatalf("migrate site stats tables: %v", err)
	}
	conn.Unscoped().Delete(&topics.Entity{}, 990010)
	conn.Unscoped().Delete(&posts.Entity{}, 990020)
	conn.Unscoped().Delete(&users.EntityComplete{}, 990001)
	siteStatisticsDataCache.Clear()

	now := time.Date(2026, 7, 7, 12, 0, 0, 0, time.UTC)
	conn.Create(&users.EntityComplete{Id: 990001, Username: "stat-user"})
	conn.Create(&topics.Entity{Id: 990010, Title: "stats topic", UserId: 990001, Status: 1, CreatedAt: now, UpdatedAt: now})
	conn.Create(&posts.Entity{Id: 990020, TopicId: 990010, PostNo: 1, UserId: 990001, CreatedAt: now, UpdatedAt: now})

	stats := GetSiteStatisticsData()
	if stats.TopicMaxID != 990010 || stats.PostMaxID != 990020 {
		t.Fatalf("stats topicMaxId=%d postMaxId=%d, want topic/post max ids", stats.TopicMaxID, stats.PostMaxID)
	}
}
