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

// isTopicPublic 判断页面对应 topic 是否对公开读可见（与 filterPublicPages 同一条件）：
// topic 已发布、未封禁/待审、未软删、可见性正常。
func isTopicPublic(topic *topics.Entity) bool {
	if topic == nil || topic.Id == 0 {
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

	// 按 pageId 去重后批量读取元数据列与 topic 可见性，避免多段命中触发 N+1 SELECT *
	// 反复拉取百万字节级正文与渲染 HTML（issue #1869）。
	seenPageID := make(map[uint64]struct{}, len(resp.Hits))
	uniquePageIDs := make([]uint64, 0, len(resp.Hits))
	for _, hit := range resp.Hits {
		if hit.PageId == 0 {
			continue
		}
		if _, ok := seenPageID[hit.PageId]; ok {
			continue
		}
		seenPageID[hit.PageId] = struct{}{}
		uniquePageIDs = append(uniquePageIDs, hit.PageId)
	}
	pages := wikiPages.ListMetaByIDs(uniquePageIDs)
	pageByID := make(map[uint64]*wikiPages.Entity, len(pages))
	topicIDs := make([]uint64, 0, len(pages))
	for _, p := range pages {
		if p == nil || p.Id == 0 {
			continue
		}
		pageByID[p.Id] = p
		if p.TopicId != 0 {
			topicIDs = append(topicIDs, p.TopicId)
		}
	}
	topicMap := map[uint64]topics.Entity{}
	if len(topicIDs) > 0 {
		var err error
		topicMap, err = topics.GetMapByIds(topicIDs)
		if err != nil {
			return nil, err
		}
	}

	// 页面聚合：同 pageId 的段落命中合并为一条结果；先按 hit 顺序收集，最后
	// 按最高 score 降序。不可见页面（topic 已删/隐藏）直接剔除。
	byPage := make(map[uint64]*PageSearchResult)
	var order []uint64
	for _, hit := range resp.Hits {
		page := pageByID[hit.PageId]
		if page == nil {
			continue
		}
		topic, hasTopic := topicMap[page.TopicId]
		if !hasTopic || !isTopicPublic(&topic) {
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
