package searchservice

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"strings"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/academyservice"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/meiliconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/category"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/course"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/meilisearch/meilisearch-go"
	"github.com/samber/lo"
	"github.com/spf13/cast"
)

// Search scope values.
const (
	ScopeAll        = "all"
	ScopeTopics     = "topics"
	ScopeUsers      = "users"
	ScopeCategories = "categories"
	ScopeCourses    = "courses"
)

// MaxAggregateLimit caps per-scope result counts.
const MaxAggregateLimit = 30

// AggregateSearchRequest is an aggregate search across topics, users, categories and courses.
type AggregateSearchRequest struct {
	Query  string
	Scope  string // all / topics / users / categories / courses
	Limit  int
	Offset int
	// TopicType 仅过滤 topics scope；nil=不过滤（默认论坛聚合搜索应排除 wiki，由调用方传 0）。
	TopicType *int8
}

// UserSearchResult 用户搜索结果（展示数据由 DB 重构填充）
type UserSearchResult struct {
	ID        uint64 `json:"id"`
	Username  string `json:"username"`
	Nickname  string `json:"nickname"`
	AvatarURL string `json:"avatarUrl"`
	Bio       string `json:"bio"`
}

// CategorySearchResult 分类搜索结果（展示数据由 DB 重构填充）
type CategorySearchResult struct {
	ID    uint64 `json:"id"`
	Name  string `json:"name"`
	Slug  string `json:"slug"`
	Icon  string `json:"icon"`
	Color string `json:"color"`
	Desc  string `json:"desc"`
}

// CourseSearchResult 课程搜索结果（展示数据由 PG 重构填充；B1 携带评分聚合）。
// (code, teacher) 复合身份模型下 TeacherId/TeacherName 为卡片身份教师
// （teacher_id=0 无教师时为空），Instructors 保留 offering 级教师并集。
type CourseSearchResult struct {
	ID          uint64   `json:"id"`
	PrimaryCode string   `json:"primaryCode"`
	Name        string   `json:"name"`
	Department  string   `json:"department"`
	CreditX10   int      `json:"creditX10"`
	Aliases     []string `json:"aliases"`
	TeacherId   uint64   `json:"teacherId"`
	TeacherName string   `json:"teacherName"`
	Instructors []string `json:"instructors"`
	Terms       []string `json:"terms"`
	Campus      []string `json:"campus"`
	// RatingAvg 非 NULL rating 均分；无评分时 null。
	RatingAvg   *float64 `json:"ratingAvg,omitempty"`
	ReviewCount int      `json:"reviewCount,omitempty"`
}

// AggregateSearchResponse 分组聚合搜索结果。
type AggregateSearchResponse struct {
	Topics          []SearchResult         `json:"topics"`
	Users           []UserSearchResult     `json:"users"`
	Categories      []CategorySearchResult `json:"categories"`
	Courses         []CourseSearchResult   `json:"courses"`
	Total           int64                  `json:"total"`
	UsersTotal      int64                  `json:"usersTotal"`
	CategoriesTotal int64                  `json:"categoriesTotal"`
	CoursesTotal    int64                  `json:"coursesTotal"`
	FailedScopes    []string               `json:"failedScopes"`
}

// NormalizeScope 归一整合法 scope，非法值回退 all。
func NormalizeScope(raw string) string {
	switch raw {
	case ScopeTopics, ScopeUsers, ScopeCategories, ScopeCourses:
		return raw
	default:
		return ScopeAll
	}
}

// scopeQueries 按 scope 构建 multi-search 的 query 切片。
func scopeQueries(req AggregateSearchRequest) []*meilisearch.SearchRequest {
	queries := make([]*meilisearch.SearchRequest, 0, 4)
	limit := req.Limit
	if limit <= 0 || limit > MaxAggregateLimit {
		limit = MaxAggregateLimit
	}
	if req.Scope == ScopeAll || req.Scope == ScopeTopics {
		topicQuery := &meilisearch.SearchRequest{
			IndexUID:             TopicIndex,
			Query:                req.Query,
			Limit:                int64(limit),
			Offset:               int64(req.Offset),
			AttributesToRetrieve: []string{"id", "title"},
		}
		if req.TopicType != nil {
			// Meilisearch filter 接受字符串或字符串数组（filter 表达式本身），
			// 不接受 {"filter": [...]} 包装对象（review B1：会导致 topics 域 400 失败）。
			topicQuery.Filter = []string{"topicType = " + cast.ToString(*req.TopicType)}
		}
		queries = append(queries, topicQuery)
	}
	if req.Scope == ScopeAll || req.Scope == ScopeUsers {
		queries = append(queries, &meilisearch.SearchRequest{
			IndexUID:             UserIndex,
			Query:                req.Query,
			Limit:                int64(limit),
			AttributesToRetrieve: []string{"id", "username", "nickname"},
		})
	}
	if req.Scope == ScopeAll || req.Scope == ScopeCategories {
		queries = append(queries, &meilisearch.SearchRequest{
			IndexUID:             CategoryIndex,
			Query:                req.Query,
			Limit:                int64(limit),
			AttributesToRetrieve: []string{"id", "name", "slug"},
		})
	}
	if (req.Scope == ScopeAll || req.Scope == ScopeCourses) && !academyservice.Default.Ready() {
		queries = append(queries, &meilisearch.SearchRequest{
			IndexUID:             CourseIndex,
			Query:                req.Query,
			Limit:                int64(limit),
			AttributesToRetrieve: []string{"id", "primaryCode", "name", "department", "creditX10", "aliases", "instructors", "terms", "campus"},
		})
	}
	return queries
}

// searchSingleIndex 对单索引执行一次搜索（multi-search 失败时的回退路径）。
func searchSingleIndex(ctx context.Context, query *meilisearch.SearchRequest) (*meilisearch.SearchResponse, error) {
	client := meiliconnect.GetClient()
	index := client.Index(query.IndexUID)
	return index.Search(ctx, query.Query, &meilisearch.SearchRequest{
		Limit:                query.Limit,
		Offset:               query.Offset,
		Filter:               query.Filter,
		AttributesToRetrieve: query.AttributesToRetrieve,
	})
}

// AggregateSearch 聚合搜索：一次 multi-search 请求，失败时逐索引回退（部分降级）。
func AggregateSearch(req AggregateSearchRequest) (*AggregateSearchResponse, error) {
	req.Query = strings.TrimSpace(req.Query)
	if req.Query == "" {
		return &AggregateSearchResponse{
			Topics:     []SearchResult{},
			Users:      []UserSearchResult{},
			Categories: []CategorySearchResult{},
			Courses:    []CourseSearchResult{},
		}, nil
	}
	if len([]rune(req.Query)) > 100 {
		return nil, errors.New("query too long (max 100 characters)")
	}
	localCourses := (req.Scope == ScopeAll || req.Scope == ScopeCourses || req.Scope == "") && academyservice.Default.Ready()
	if !meiliconnect.IsAvailable() && !localCourses {
		return nil, ErrSearchUnavailable
	}
	req.Scope = NormalizeScope(req.Scope)

	// meilisearch-go 0.37 起搜索接口要求 ctx；AggregateSearch 是同步入口，
	// 用固定上限的局部 ctx 兜住整轮 multi-search 与回退搜索。
	ctx, cancel := context.WithTimeout(context.Background(), searchQueryTimeout)
	defer cancel()

	queries := scopeQueries(req)

	resp := &AggregateSearchResponse{
		Topics:     []SearchResult{},
		Users:      []UserSearchResult{},
		Categories: []CategorySearchResult{},
		Courses:    []CourseSearchResult{},
	}

	local := academyservice.Default.Ready() && (req.Scope == ScopeAll || req.Scope == ScopeCourses)
	if local {
		hits, err := academyservice.Default.Cards(ctx, dbconnect.Connect(), req.Query)
		if err != nil {
			if req.Scope == ScopeCourses || !meiliconnect.IsAvailable() {
				return nil, ErrSearchUnavailable
			}
			resp.FailedScopes = append(resp.FailedScopes, CourseIndex)
		} else {
			limit := req.Limit
			if limit <= 0 || limit > MaxAggregateLimit {
				limit = MaxAggregateLimit
			}
			resp.CoursesTotal = int64(len(hits))
			populateCourses(resp, hits[:min(len(hits), limit)])
		}
		if len(queries) == 0 {
			return resp, nil
		}
		if !meiliconnect.IsAvailable() {
			for _, q := range queries {
				resp.FailedScopes = append(resp.FailedScopes, q.IndexUID)
			}
			return resp, nil
		}
	}
	multiResp, err := meiliconnect.GetClient().MultiSearch(ctx, &meilisearch.MultiSearchRequest{
		Federation: nil,
		Queries:    queries,
	})
	if err != nil {
		// multi-search fail-fast：回退逐索引搜索，成功返回、失败记入 failedScopes
		slog.Warn("multi-search failed, falling back to per-index search", "err", err)
		multiResp = nil
	}

	// 按 queries 顺序解析各域结果
	for i, query := range queries {
		var searchResp *meilisearch.SearchResponse
		if multiResp != nil && i < len(multiResp.Results) {
			searchResp = &multiResp.Results[i]
		} else {
			var sErr error
			searchResp, sErr = searchSingleIndex(ctx, query)
			if sErr != nil {
				slog.Warn("per-index search failed", "index", query.IndexUID, "err", sErr)
				resp.FailedScopes = append(resp.FailedScopes, query.IndexUID)
				continue
			}
		}
		if err := collectScopeResults(resp, query.IndexUID, searchResp); err != nil {
			return nil, err
		}
	}

	if !local && len(resp.FailedScopes) == len(queries) && len(resp.FailedScopes) > 0 || local && len(resp.FailedScopes) == len(queries)+1 {
		return nil, ErrSearchUnavailable
	}
	return resp, nil
}

// collectScopeResults 把单索引搜索结果解析进对应分区（仅收集 ID，展示数据由 DB 重构）。
// topics 域按 DB 重构展示数据（issue #132 防御层），该查询失败必须上抛，
// 不能把 DB 故障伪装成"搜索无结果"。
func collectScopeResults(resp *AggregateSearchResponse, indexUID string, searchResp *meilisearch.SearchResponse) error {
	switch indexUID {
	case TopicIndex:
		type topicHit struct {
			ID    uint64 `json:"id"`
			Title string `json:"title"`
		}
		ids := lo.FilterMap(searchResp.Hits, func(hit meilisearch.Hit, _ int) (uint64, bool) {
			item := topicHit{}
			if err := hit.Decode(&item); err != nil {
				slog.Error("failed to decode topic search hit", "err", err)
				return 0, false
			}
			return item.ID, item.ID > 0
		})
		// 防御层（issue #132）：索引可能因事件时序与 DB 短暂不一致
		// （如取消发布/送审后事件尚未落地），按 DB 当前状态过滤，
		// 确保非公开话题绝不出现在公共搜索结果中。
		topicMap, err := topics.GetMapByIds(ids)
		if err != nil {
			return fmt.Errorf("load topics for search results: %w", err)
		}
		results := lo.FilterMap(ids, func(id uint64, _ int) (SearchResult, bool) {
			t, ok := topicMap[id]
			if !ok || !isTopicPubliclySearchable(&t) {
				return SearchResult{}, false
			}
			return SearchResult{ID: t.Id, Title: t.Title}, true
		})
		resp.Topics = append(resp.Topics, results...)
		resp.Total = searchResp.EstimatedTotalHits
	case UserIndex:
		type userHit struct {
			ID       uint64 `json:"id"`
			Username string `json:"username"`
		}
		ids := lo.FilterMap(searchResp.Hits, func(hit meilisearch.Hit, _ int) (uint64, bool) {
			item := userHit{}
			if err := hit.Decode(&item); err != nil {
				slog.Error("failed to decode user search hit", "err", err)
				return 0, false
			}
			return item.ID, item.ID > 0
		})
		userMap := users.GetMapByIds(ids)
		resp.Users = lo.FilterMap(ids, func(id uint64, _ int) (UserSearchResult, bool) {
			user, ok := userMap[id]
			if !ok || user == nil {
				return UserSearchResult{}, false
			}
			return UserSearchResult{
				ID:        user.Id,
				Username:  user.Username,
				Nickname:  user.Nickname,
				AvatarURL: user.GetWebAvatarUrl(),
				Bio:       user.Bio,
			}, true
		})
		resp.UsersTotal = searchResp.EstimatedTotalHits
	case CategoryIndex:
		type categoryHit struct {
			ID   uint64 `json:"id"`
			Name string `json:"name"`
		}
		ids := lo.FilterMap(searchResp.Hits, func(hit meilisearch.Hit, _ int) (uint64, bool) {
			item := categoryHit{}
			if err := hit.Decode(&item); err != nil {
				slog.Error("failed to decode category search hit", "err", err)
				return 0, false
			}
			return item.ID, item.ID > 0
		})
		catMap := make(map[uint64]*category.Entity, len(ids))
		for _, cat := range category.All() {
			catMap[cat.Id] = cat
		}
		resp.Categories = lo.FilterMap(ids, func(id uint64, _ int) (CategorySearchResult, bool) {
			cat, ok := catMap[id]
			if !ok || cat == nil {
				return CategorySearchResult{}, false
			}
			return CategorySearchResult{
				ID:    cat.Id,
				Name:  cat.Name,
				Slug:  cat.Slug,
				Icon:  cat.Icon,
				Color: cat.Color,
				Desc:  cat.Desc,
			}, true
		})
		resp.CategoriesTotal = searchResp.EstimatedTotalHits
	case CourseIndex:
		// Meili hit 的 DisplayedAttributes 已包含 aliases/instructors/terms/campus，
		// 直接从 hit 解码展示字段，避免前端这些展示位恒为空。
		hits := lo.FilterMap(searchResp.Hits, func(hit meilisearch.Hit, _ int) (academyservice.CardHit, bool) {
			item := academyservice.CardHit{}
			if err := hit.Decode(&item); err != nil {
				slog.Error("failed to decode course search hit", "err", err)
				return academyservice.CardHit{}, false
			}
			return item, item.ID > 0
		})
		populateCourses(resp, hits)
		resp.CoursesTotal = searchResp.EstimatedTotalHits
	}
	return nil
}

func populateCourses(resp *AggregateSearchResponse, hits []academyservice.CardHit) {
	courseMap := course.GetMapByIds(lo.Map(hits, func(h academyservice.CardHit, _ int) uint64 { return h.ID }))
	// B1：课程评分聚合（搜索命中展示评分）。
	ids := make([]uint64, 0, len(hits))
	for _, h := range hits {
		ids = append(ids, h.ID)
	}
	courseStats := course.ListCourseStatsByIDs(ids)
	// 卡片身份教师：按 teacher_id 批量解析姓名（无教师卡保持空）。
	teacherIds := make([]uint64, 0, len(hits))
	for _, h := range hits {
		if c, ok := courseMap[h.ID]; ok && c != nil && c.TeacherId != 0 {
			teacherIds = append(teacherIds, c.TeacherId)
		}
	}
	teacherNameByID := make(map[uint64]string)
	if len(teacherIds) > 0 {
		if teachers, err := course.ListInstructorsByIDs(teacherIds); err == nil {
			for _, t := range teachers {
				teacherNameByID[t.Id] = t.Name
			}
		}
	}
	resp.Courses = lo.FilterMap(hits, func(h academyservice.CardHit, _ int) (CourseSearchResult, bool) {
		c, ok := courseMap[h.ID]
		if !ok || c == nil || c.Status != course.StatusVisible {
			return CourseSearchResult{}, false
		}
		r := CourseSearchResult{
			ID:          c.Id,
			PrimaryCode: c.PrimaryCode,
			Name:        c.Name,
			Department:  c.Department,
			CreditX10:   c.CreditX10,
			Aliases:     h.Aliases,
			TeacherId:   c.TeacherId,
			TeacherName: teacherNameByID[c.TeacherId],
			Instructors: h.Instructors,
			Terms:       h.Terms,
			Campus:      h.Campus,
		}
		if s, ok := courseStats[h.ID]; ok {
			if s.RatingCount > 0 {
				avg := float64(s.RatingSum) / float64(s.RatingCount)
				r.RatingAvg = &avg
			}
			r.ReviewCount = s.ReviewCount
		}
		return r, true
	})
}
