package wikiservice

import (
	"slices"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/wikiPages"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/searchservice"
)

// PageSearchResult 页面级 wiki 站内搜索结果（聚合段落命中）。
// Anchors 携带页面内全部命中段落锚点，供前端跳转首个命中并页内连续定位。
type PageSearchResult struct {
	Namespace string   `json:"namespace"`
	Path      string   `json:"path"`
	Title     string   `json:"title"`
	TitleHit  bool     `json:"titleHit"`
	Heading   string   `json:"heading,omitempty"`
	Anchors   []string `json:"anchors"`
	Snippet   string   `json:"snippet"`
	Score     float64  `json:"score"`
	HitType   string   `json:"hitType"` // "title" | "body"
}

// PageSearchResponse wiki 站内搜索响应。
type PageSearchResponse struct {
	Items []PageSearchResult `json:"items"`
	Total int64              `json:"total"`
}

// isPagePublic 判断页面及对应 topic 是否对公开读可见（与 filterPublicPages 同一条件）：
// topic 已发布、未封禁/待审、未软删、可见性正常。
func isPagePublic(page *wikiPages.Entity, topic *topics.Entity) bool {
	if page == nil || page.Id == 0 || topic == nil || topic.Id == 0 {
		return false
	}
	return topic.Status == 1 &&
		topic.VisibilityStatus == topics.VisibilityActive &&
		topic.ProcessStatus == topics.ProcessStatusNormal
}

var (
	searchWikiPageHits = searchservice.SearchWikiPageHits
	countWikiPages     = searchservice.CountWikiPages
)

func loadPublicWikiPages(hits []searchservice.WikiPageHit) (map[uint64]*wikiPages.Entity, error) {
	seenPage := make(map[uint64]struct{}, len(hits))
	pageIDs := make([]uint64, 0, len(hits))
	for _, hit := range hits {
		if hit.PageId == 0 {
			continue
		}
		if _, ok := seenPage[hit.PageId]; ok {
			continue
		}
		seenPage[hit.PageId] = struct{}{}
		pageIDs = append(pageIDs, hit.PageId)
	}
	// 仅批量加载页面元数据列，避免按段落命中拉取百万字节级正文与渲染 HTML（issue #1869）。
	pages := wikiPages.ListMetaByIDs(pageIDs)
	if len(pages) == 0 {
		return nil, nil
	}

	seenTopic := make(map[uint64]struct{}, len(pages))
	topicIDs := make([]uint64, 0, len(pages))
	for _, page := range pages {
		if page == nil || page.TopicId == 0 {
			continue
		}
		if _, ok := seenTopic[page.TopicId]; ok {
			continue
		}
		seenTopic[page.TopicId] = struct{}{}
		topicIDs = append(topicIDs, page.TopicId)
	}
	topicMap := map[uint64]topics.Entity{}
	if len(topicIDs) > 0 {
		var err error
		topicMap, err = topics.GetMapByIds(topicIDs)
		if err != nil {
			return nil, err
		}
	}

	publicPages := make(map[uint64]*wikiPages.Entity, len(pages))
	for _, page := range pages {
		if page == nil {
			continue
		}
		topic, ok := topicMap[page.TopicId]
		if !ok || !isPagePublic(page, &topic) {
			continue
		}
		publicPages[page.Id] = page
	}
	return publicPages, nil
}

// SearchPages wiki 站内全文搜索：Meilisearch 段落级命中 → 过滤可见性 →
// 聚合为页面级结果（按 score 降序）。TitleHit=true 表示标题命中。
// total 是页面级结果数（distinct pageId，review P2）：段落索引按段建文档，
// 段落级 EstimatedTotalHits 会把同一页的多段命中重复计数，不能作为页面数。
func SearchPages(query string, limit int) (*PageSearchResponse, error) {
	if limit <= 0 || limit > 20 {
		limit = 12
	}
	resp, err := searchWikiPageHits(query, limit*3)
	if err != nil {
		return nil, err
	}
	pageTotal, err := countWikiPages(query)
	if err != nil {
		return nil, err
	}
	result := &PageSearchResponse{Items: []PageSearchResult{}, Total: pageTotal}
	if len(resp.Hits) == 0 {
		return result, nil
	}

	// 批量预加载命中页面元数据及其 topic，避免按段落命中逐条查库与拉取正文大字段。
	publicPages, err := loadPublicWikiPages(resp.Hits)
	if err != nil {
		return nil, err
	}
	if len(publicPages) == 0 {
		return result, nil
	}

	// 页面聚合：同 pageId 的段落命中合并为一条结果；先按 hit 顺序收集，最后
	// 按最高 score 降序。不可见页面（topic 已删/隐藏）直接剔除。
	byPage := make(map[uint64]*PageSearchResult)
	var order []uint64
	for _, hit := range resp.Hits {
		page, ok := publicPages[hit.PageId]
		if !ok {
			continue
		}
		aggregated, ok := byPage[hit.PageId]
		if !ok {
			aggregated = &PageSearchResult{
				Namespace: displayNamespaceName(page),
				Path:      page.Path,
				Title:     hit.Title,
				TitleHit:  hit.TitleHit,
				Anchors:   []string{},
				Snippet:   hit.Snippet,
				Score:     hit.Score,
				HitType:   "body",
			}
			if aggregated.TitleHit {
				aggregated.HitType = "title"
			}
			byPage[hit.PageId] = aggregated
			order = append(order, hit.PageId)
		}
		if hit.Score > aggregated.Score {
			aggregated.Score = hit.Score
		}
		if hit.Heading != "" && aggregated.Heading == "" {
			aggregated.Heading = hit.Heading
		}
		if hit.TitleHit {
			aggregated.TitleHit = true
			aggregated.HitType = "title"
		}
		aggregated.Anchors = append(aggregated.Anchors, hit.Anchor)
	}

	for _, pageID := range order {
		result.Items = append(result.Items, *byPage[pageID])
	}
	slices.SortStableFunc(result.Items, func(a, b PageSearchResult) int {
		if a.Score > b.Score {
			return -1
		}
		if a.Score < b.Score {
			return 1
		}
		return 0
	})
	if len(result.Items) > limit {
		result.Items = result.Items[:limit]
	}
	return result, nil
}

// displayNamespaceName 输出命名空间显示名。slug 机制移除后 namespace 列即
// 仓库顶层目录名（显示名 = 目录名 = URL 首段），直接输出（与 LoadPageDetail 一致）。
func displayNamespaceName(page *wikiPages.Entity) string {
	return page.Namespace
}
