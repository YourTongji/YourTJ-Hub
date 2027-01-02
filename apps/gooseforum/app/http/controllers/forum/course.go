package forum

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"unicode/utf8"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/i18n"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/course"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/courseservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/searchservice"
	"github.com/gin-gonic/gin"
	"github.com/spf13/cast"
)

// CourseCatalog 课程目录 SSR 页面（/courses）。
func CourseCatalog(c *gin.Context) {
	page := parsePositiveInt(c.DefaultQuery("page", "1"), 1)
	size := parsePositiveInt(c.DefaultQuery("size", "20"), 20)
	ctx, cancel := context.WithTimeout(c.Request.Context(), courseservice.CatalogRequestTimeout)
	defer cancel()
	c.Request = c.Request.WithContext(ctx)
	props, err := buildCourseCatalogProps(c, page, size)
	if err != nil {
		status := courseCatalogErrorStatus(err)
		if status == http.StatusServiceUnavailable {
			c.Header("Retry-After", "2")
		}
		renderInternalErrorWithStatus(c, status)
		return
	}
	payload := PagePayload{
		Component: PageComponentCourse,
		Props:     props,
		Meta:      buildCourseMeta(c),
		Layout:    buildLayout(c, "courses"),
		URL:       buildPageURL(c),
		Version:   payloadVersion,
	}
	renderAppShell(c, payload)
}

// CourseDetail 课程详情 SSR 页面（/courses/:courseId）。
func CourseDetail(c *gin.Context) {
	courseId := cast.ToUint64(c.Param("courseId"))
	detail, err := courseservice.GetCourseDetail(courseId)
	if err != nil {
		if errors.Is(err, courseservice.ErrCourseNotFound) {
			renderNotFoundWithMessage(c, component.MessagePageNotFound)
			return
		}
		slog.Error("course_detail_read_failed", "courseId", courseId, "error", err)
		renderInternalError(c)
		return
	}
	payload := PagePayload{
		Component: PageComponentCourseDetail,
		Props:     buildCourseDetailProps(detail),
		Meta:      buildCourseMeta(c),
		Layout:    buildLayout(c, "courses"),
		URL:       buildPageURL(c),
		Version:   payloadVersion,
	}
	renderAppShell(c, payload)
}

// CourseListReq 课程目录 JSON API 请求参数。
// OnlyWithReviews 用 string 承接以便解析 1/true/on 等多种布尔表示（见 parseBoolLike）。
type CourseListReq struct {
	Keyword         string   `form:"keyword"`
	Department      []string `form:"department"`
	TermCode        []string `form:"term"`
	Campus          []string `form:"campus"`
	Instructor      []string `form:"instructor"`
	OnlyWithReviews string   `form:"onlyWithReviews"`
	SortBy          string   `form:"sortBy"`
	Page            int      `form:"page"`
	Size            int      `form:"size"`
}

// CourseListJSON 课程目录 JSON API（公开只读，供前端异步加载与后续移动端使用）。
// page/size 越界值按 service 归一化处理（page>=1、1<=size<=50），
// OpenAPI 契约（listCourses page/size description）已声明该 clamp 行为。
// Department/TermCode/Campus/Instructor 支持重复参数多值（并集）。
func CourseListJSON(req component.BetterRequest[CourseListReq]) component.Response {
	if utf8.RuneCountInString(req.Params.Keyword) > 100 {
		return component.BuildResponse(http.StatusBadRequest, component.FailDataCode(component.MessageRequestInvalidParams, nil))
	}
	pageData, err := courseservice.ListCatalogContext(req.GinContext.Request.Context(), courseservice.CatalogQuery{
		Keyword:    strings.TrimSpace(req.Params.Keyword),
		Department: req.Params.Department,
		TermCode:   req.Params.TermCode,
		Campus:     req.Params.Campus,
		Instructor: req.Params.Instructor,
		HasReview:  parseBoolLike(req.Params.OnlyWithReviews),
		SortBy:     strings.TrimSpace(req.Params.SortBy),
		Page:       req.Params.Page,
		Size:       req.Params.Size,
	})
	if err != nil {
		slog.Error("course_catalog_list_failed", "error", err)
		status := courseCatalogErrorStatus(err)
		if status == http.StatusServiceUnavailable {
			req.GinContext.Header("Retry-After", "2")
		}
		return component.BuildResponse(status,
			component.FailDataCode(component.MessageOperationFailed, nil))
	}
	return component.SuccessResponse(pageData)
}

// CourseDetailReq 课程详情 JSON API 请求参数。
type CourseDetailReq struct {
	CourseId uint64 `uri:"courseId"`
}

func CourseDetailJSON(req component.BetterRequest[CourseDetailReq]) component.Response {
	// The public catalog cache is shared, but this response contains per-user state.
	req.GinContext.Header("Cache-Control", "private, no-store")
	if req.Params.CourseId == 0 {
		return component.BuildResponse(http.StatusBadRequest,
			component.FailDataCode(component.MessageRequestInvalidParams, nil))
	}
	detail, err := courseservice.GetCourseDetailForUser(req.GinContext.Request.Context(), req.Params.CourseId, component.LoginUserId(req.GinContext))
	if err != nil {
		if errors.Is(err, courseservice.ErrCourseNotFound) {
			return component.BuildResponse(http.StatusNotFound,
				component.FailDataCode(component.MessagePageNotFound, nil))
		}
		slog.Error("course_detail_read_failed", "courseId", req.Params.CourseId, "error", err)
		return component.BuildResponse(http.StatusInternalServerError,
			component.FailDataCode(component.MessageOperationFailed, nil))
	}
	return component.SuccessResponse(detail)
}

// CourseRelatedReq 相关课程 JSON API 请求参数。
type CourseRelatedReq struct {
	CourseId uint64 `uri:"courseId"`
}

// CourseRelatedJSON 相关课程 JSON API（公开只读）：同教师其他课 + 同课程其他教师，
// 各前 5 条带评分与评论数。课程不存在或已隐藏时返回 404（与 CourseDetailJSON 一致）。
func CourseRelatedJSON(req component.BetterRequest[CourseRelatedReq]) component.Response {
	if req.Params.CourseId == 0 {
		return component.BuildResponse(http.StatusBadRequest,
			component.FailDataCode(component.MessageRequestInvalidParams, nil))
	}
	related, err := courseservice.GetCourseRelated(req.Params.CourseId)
	if err != nil {
		if errors.Is(err, courseservice.ErrCourseNotFound) {
			return component.BuildResponse(http.StatusNotFound,
				component.FailDataCode(component.MessagePageNotFound, nil))
		}
		slog.Error("course_related_read_failed", "courseId", req.Params.CourseId, "error", err)
		return component.BuildResponse(http.StatusInternalServerError,
			component.FailDataCode(component.MessageOperationFailed, nil))
	}
	return component.SuccessResponse(related)
}

// buildCourseCatalogProps 构建课程目录 SSR props；分页与分页回显以 service 归一化后的结果为准。
func buildCourseCatalogProps(c *gin.Context, page, size int) (CourseCatalogProps, error) {
	keyword := strings.TrimSpace(c.Query("keyword"))
	department := c.QueryArray("department")
	termCode := c.QueryArray("term")
	campus := c.QueryArray("campus")
	instructor := c.QueryArray("instructor")
	onlyWithReviews := parseBoolLike(c.Query("onlyWithReviews"))
	sortBy := strings.TrimSpace(c.Query("sortBy"))
	pageData, err := courseservice.ListCatalogContext(c.Request.Context(), courseservice.CatalogQuery{
		Keyword:    keyword,
		Department: department,
		TermCode:   termCode,
		Campus:     campus,
		Instructor: instructor,
		HasReview:  onlyWithReviews,
		SortBy:     sortBy,
		Page:       page,
		Size:       size,
	})
	if err != nil {
		return CourseCatalogProps{}, err
	}
	facets, err := courseservice.GetCatalogFacets(c.Request.Context())
	if err != nil {
		return CourseCatalogProps{}, err
	}
	// issue #331 R5：表格收藏状态（登录用户已收藏课程 id）；未登录为空。
	bookmarkedIds, bookmarkErr := course.ListBookmarkedCourseIDsContext(c.Request.Context(), component.LoginUserId(c))
	if bookmarkErr != nil {
		slog.Error("course_bookmarked_ids_failed", "error", bookmarkErr)
		bookmarkedIds = []uint64{}
	}
	nextPage := 0
	if pageData.HasNext {
		nextPage = pageData.Page + 1
	}
	return CourseCatalogProps{
		Query: CourseCatalogQueryPayload{
			Keyword:    keyword,
			Department: department,
			TermCode:   termCode,
			Campus:     campus,
			Instructor: instructor,
			HasReview:  onlyWithReviews,
			SortBy:     sortBy,
			Page:       pageData.Page,
			Size:       pageData.Size,
		},
		Courses:             pageData.List,
		Departments:         facets.Departments,
		Terms:               facets.Terms,
		Campuses:            facets.Campuses,
		BookmarkedCourseIDs: bookmarkedIds,
		Pagination: PaginationPayload{
			Page:     pageData.Page,
			NextPage: nextPage,
			HasNext:  pageData.HasNext,
			NextURL:  buildCourseListURL(c, nextPage, pageData.Size),
		},
	}, nil
}

func buildCourseDetailProps(detail courseservice.CourseDetail) CourseDetailProps {
	return CourseDetailProps{Course: detail}
}

func buildCourseListURL(c *gin.Context, page, size int) string {
	if page <= 0 {
		return ""
	}
	params := url.Values{}
	params.Set("page", strconv.Itoa(page))
	// 用 service 归一化后的 size 生成链接，避免越界值（如 size=100）被原样回显，
	// 导致下一页请求落到未归一化的分页参数上（重复条目/后续页不可达）。
	params.Set("size", strconv.Itoa(size))
	if v := strings.TrimSpace(c.Query("keyword")); v != "" {
		params.Set("keyword", v)
	}
	for _, v := range c.QueryArray("department") {
		params.Add("department", v)
	}
	for _, v := range c.QueryArray("term") {
		params.Add("term", v)
	}
	for _, v := range c.QueryArray("campus") {
		params.Add("campus", v)
	}
	for _, v := range c.QueryArray("instructor") {
		params.Add("instructor", v)
	}
	if parseBoolLike(c.Query("onlyWithReviews")) {
		params.Set("onlyWithReviews", "1")
	}
	if v := strings.TrimSpace(c.Query("sortBy")); v != "" {
		params.Set("sortBy", v)
	}
	return "/courses?" + params.Encode()
}

// parseBoolLike 解析布尔 query 参数：1/true/on（大小写不敏感）视为 true，其余视为 false。
// 前端/JSON API 可能以不同形式传 onlyWithReviews，统一在此归一化。
func parseBoolLike(v string) bool {
	switch strings.ToLower(strings.TrimSpace(v)) {
	case "1", "true", "on":
		return true
	default:
		return false
	}
}

func buildCourseMeta(c *gin.Context) PageMeta {
	lang := requestLang(c)
	return PageMeta{
		Title:       pageTitle(i18n.T(lang, "course")),
		Description: i18n.T(lang, "meta.courseDesc"),
		Canonical:   component.GetBaseUri(c) + c.Request.URL.Path,
	}
}

// Overload, cancelled work and configured search outages are retriable failures,
// not empty successful catalogs or generic upstream disconnects.
func courseCatalogErrorStatus(err error) int {
	if errors.Is(err, courseservice.ErrCatalogBusy) || errors.Is(err, searchservice.ErrCourseSearchUnavailable) || errors.Is(err, context.DeadlineExceeded) || errors.Is(err, context.Canceled) {
		return http.StatusServiceUnavailable
	}
	return http.StatusInternalServerError
}
