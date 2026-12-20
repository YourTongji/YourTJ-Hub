// Package skillsservice provides compact, token-efficient read-only APIs and
// an installable SKILL.md for AI agents helping students plan Tongji courses.
//
// It deliberately reuses existing pkservice and courseservice public read APIs
// without adding new database tables, migrations, or write surfaces.
package skillsservice

import (
	"fmt"
	"math"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"unicode/utf8"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/localcache"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/courseservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pkservice"
	"time"
)

const (
	DefaultPlanLimit          = 20
	DefaultElectivesLimit     = 20
	DefaultReviewsLimit       = 5
	DefaultReviewMaxChars     = 280
	maxReviewEnrichPerRequest = 20

	MaxListLimit     = 50
	MaxReviewsLimit  = 20
	MaxReviewMaxChar = 1000
)

var (
	reviewBriefCache    = localcache.Cache[cachedReviewEntry]{MaxEntries: 1024}
	reviewBriefCacheTTL = 2 * time.Minute
)

type cachedReviewEntry struct {
	brief *CompactReviewBrief
}

// NatureKind is the normalized course-nature classification aligned with
// docs/product/courses-and-scheduling.md#web-方案内的在修学分.
type NatureKind string

const (
	NatureMajorRequired    NatureKind = "major_required"
	NatureMajorSelective   NatureKind = "major_selective"
	NatureGeneralRequired  NatureKind = "general_required"
	NatureGeneralSelective NatureKind = "general_selective"
	NatureRequired         NatureKind = "required"
	NatureSelective        NatureKind = "selective"
	NatureOther            NatureKind = "other"
)

// Category constants group NatureKind values into required / selective / other.
const (
	CategoryRequired  = "required"
	CategorySelective = "selective"
	CategoryOther     = "other"
)

// ClassifyCourseNature maps the first non-empty label in courseNature to its
// canonical NatureKind and high-level category (required / selective / other).
func ClassifyCourseNature(labels []string) (NatureKind, string) {
	first := ""
	for _, raw := range labels {
		if trimmed := strings.TrimSpace(raw); trimmed != "" {
			first = trimmed
			break
		}
	}
	if first == "" {
		return NatureOther, CategoryOther
	}
	switch first {
	case "专业必修", "专业必修课":
		return NatureMajorRequired, CategoryRequired
	case "通识必修", "通识必修课":
		return NatureGeneralRequired, CategoryRequired
	case "专业选修", "专业选修课", "专业课选修":
		return NatureMajorSelective, CategorySelective
	case "通识选修", "通识选修课",
		"人文经典与审美素养",
		"工程能力与创新思维",
		"社会发展与国际视野",
		"科学探索与生命关怀":
		return NatureGeneralSelective, CategorySelective
	}
	if strings.Contains(first, "必修") {
		return NatureRequired, CategoryRequired
	}
	if strings.Contains(first, "选修") || strings.Contains(first, "任选") || strings.Contains(first, "个性") {
		return NatureSelective, CategorySelective
	}
	return NatureOther, CategoryOther
}

func matchesNatureFilter(filter string, kind NatureKind, category string) bool {
	f := strings.ToLower(strings.TrimSpace(filter))
	if f == "" || f == "all" {
		return true
	}
	if f == category {
		return true
	}
	return f == string(kind)
}

var dayShortNames = map[int]string{
	1: "Mon",
	2: "Tue",
	3: "Wed",
	4: "Thu",
	5: "Fri",
	6: "Sat",
	7: "Sun",
}

// FormatSlot compacts a pkservice.ArrangementInfo into a minimal single-line string,
// e.g. "Mon 1-2 (1-16w) B101", saving ~90% tokens compared to nested JSON arrays.
func FormatSlot(info pkservice.ArrangementInfo) string {
	if info.OccupyDay == nil || len(info.OccupyTime) == 0 {
		return strings.TrimSpace(info.ArrangementText)
	}
	day, ok := dayShortNames[*info.OccupyDay]
	if !ok {
		return strings.TrimSpace(info.ArrangementText)
	}
	parts := []string{day + " " + formatIntRange(info.OccupyTime)}
	if len(info.OccupyWeek) > 0 {
		if weeks := FormatWeekRanges(info.OccupyWeek); weeks != "" {
			parts = append(parts, "("+weeks+")")
		}
	}
	if info.OccupyRoom != nil {
		if room := strings.TrimSpace(*info.OccupyRoom); room != "" {
			parts = append(parts, room)
		}
	}
	return strings.Join(parts, " ")
}

func formatIntRange(nums []int) string {
	if len(nums) == 0 {
		return ""
	}
	sorted := make([]int, len(nums))
	copy(sorted, nums)
	slices.Sort(sorted)
	sorted = slices.Compact(sorted)
	if len(sorted) == 1 {
		return strconv.Itoa(sorted[0])
	}
	var b strings.Builder
	start := sorted[0]
	prev := sorted[0]
	for i := 1; i < len(sorted); i++ {
		if sorted[i] == prev+1 {
			prev = sorted[i]
			continue
		}
		writeRange(&b, start, prev)
		b.WriteByte(',')
		start = sorted[i]
		prev = sorted[i]
	}
	writeRange(&b, start, prev)
	return b.String()
}

func writeRange(b *strings.Builder, start, end int) {
	b.WriteString(strconv.Itoa(start))
	if end > start {
		b.WriteByte('-')
		b.WriteString(strconv.Itoa(end))
	}
}

// FormatWeekRanges compresses a list of week numbers into compact notation:
// e.g. [1..16] -> "1-16w", odd [1,3..15] -> "1-15w(odd)", even [2,4..16] -> "2-16w(even)".
func FormatWeekRanges(weeks []int) string {
	if len(weeks) == 0 {
		return ""
	}
	sorted := make([]int, len(weeks))
	copy(sorted, weeks)
	slices.Sort(sorted)
	sorted = slices.Compact(sorted)
	if len(sorted) == 1 {
		return strconv.Itoa(sorted[0]) + "w"
	}
	if len(sorted) >= 3 && isArithmeticStep2(sorted) {
		parity := "even"
		if sorted[0]%2 == 1 {
			parity = "odd"
		}
		return fmt.Sprintf("%d-%dw(%s)", sorted[0], sorted[len(sorted)-1], parity)
	}
	return formatIntRange(sorted) + "w"
}

func isArithmeticStep2(sorted []int) bool {
	for i := 1; i < len(sorted); i++ {
		if sorted[i]-sorted[i-1] != 2 {
			return false
		}
	}
	return true
}

func roundRating(v *float64) *float64 {
	if v == nil || math.IsNaN(*v) || math.IsInf(*v, 0) {
		return nil
	}
	r := math.Round(*v*100) / 100
	return &r
}

var (
	htmlTagRe    = regexp.MustCompile(`<[^>]+>`)
	multiSpaceRe = regexp.MustCompile(`\s+`)
)

// CompactReviewText strips simple HTML tags, collapses whitespace, and trims
// to maxRunes for minimal token usage.
func CompactReviewText(raw string, maxRunes int) string {
	if maxRunes <= 0 {
		maxRunes = DefaultReviewMaxChars
	}
	cleaned := htmlTagRe.ReplaceAllString(raw, " ")
	cleaned = strings.ReplaceAll(cleaned, "\r", " ")
	cleaned = multiSpaceRe.ReplaceAllString(cleaned, " ")
	cleaned = strings.TrimSpace(cleaned)
	if utf8.RuneCountInString(cleaned) <= maxRunes {
		return cleaned
	}
	runes := []rune(cleaned)
	return strings.TrimSpace(string(runes[:maxRunes])) + "…"
}

func clampInt(val, def, maxVal int) int {
	if val <= 0 {
		return def
	}
	if val > maxVal {
		return maxVal
	}
	return val
}

// ---- Public DTOs (compact JSON field names for low token usage) ----

type CompactCalendar struct {
	ID    uint64 `json:"id"`
	Name  string `json:"name"`
	Start string `json:"start,omitempty"`
	End   string `json:"end,omitempty"`
}

type CompactOptionalType struct {
	ID   int    `json:"id"`
	Name string `json:"name"`
}

type MetaResponse struct {
	ActiveCalendarID int                   `json:"activeCalendarId"`
	Calendars        []CompactCalendar     `json:"calendars"`
	OptionalTypes    []CompactOptionalType `json:"optionalTypes"`
}

type CompactMajor struct {
	Code string `json:"code"`
	Name string `json:"name"`
}

type MajorsResponse struct {
	CalendarID int            `json:"calendarId"`
	Grade      int            `json:"grade,omitempty"`
	Grades     []int          `json:"grades"`
	Total      int            `json:"total"`
	Majors     []CompactMajor `json:"majors"`
}

type CompactAISummary struct {
	Consensus string   `json:"consensus"`
	Keywords  []string `json:"keywords,omitempty"`
	Pros      []string `json:"pros,omitempty"`
	Cons      []string `json:"cons,omitempty"`
}

type CompactReviewBrief struct {
	CourseID uint64            `json:"courseId,omitempty"`
	Rating   *float64          `json:"rating,omitempty"`
	Count    int               `json:"count"`
	AI       *CompactAISummary `json:"ai,omitempty"`
}

type CompactClass struct {
	Code     string   `json:"code"`
	Teachers []string `json:"teachers,omitempty"`
	Campus   string   `json:"campus,omitempty"`
	Lang     string   `json:"lang,omitempty"`
	Excl     bool     `json:"excl,omitempty"`
	Slots    []string `json:"slots,omitempty"`
}

type CompactPlanCourse struct {
	Code     string              `json:"code"`
	Name     string              `json:"name"`
	Credit   float64             `json:"credit"`
	Nature   NatureKind          `json:"nature"`
	Category string              `json:"category"`
	Labels   []string            `json:"labels,omitempty"`
	Review   *CompactReviewBrief `json:"review,omitempty"`
	Classes  []CompactClass      `json:"classes,omitempty"`
}

type PlanCounts struct {
	Required  int `json:"required"`
	Selective int `json:"selective"`
	Other     int `json:"other"`
}

type PlanResponse struct {
	CalendarID int                 `json:"calendarId"`
	Grade      int                 `json:"grade"`
	MajorCode  string              `json:"majorCode"`
	Counts     PlanCounts          `json:"counts"`
	Total      int                 `json:"total"`
	Offset     int                 `json:"offset"`
	Returned   int                 `json:"returned"`
	HasMore    bool                `json:"hasMore"`
	Courses    []CompactPlanCourse `json:"courses"`
}

type PlanQuery struct {
	CalendarID     int
	Grade          int
	MajorCode      string
	Nature         string
	Query          string
	Campus         string
	IncludeReviews bool
	IncludeClasses bool
	Limit          int
	Offset         int
}

type CompactElectiveCourse struct {
	Code     string              `json:"code"`
	Name     string              `json:"name"`
	Credit   float64             `json:"credit,omitempty"`
	Faculty  string              `json:"faculty,omitempty"`
	Labels   []string            `json:"labels,omitempty"`
	Campus   []string            `json:"campus,omitempty"`
	Teachers []string            `json:"teachers,omitempty"`
	Slots    []string            `json:"slots,omitempty"`
	Review   *CompactReviewBrief `json:"review,omitempty"`
}

type ElectivesResponse struct {
	CalendarID int                     `json:"calendarId"`
	Total      int                     `json:"total"`
	Offset     int                     `json:"offset"`
	Returned   int                     `json:"returned"`
	HasMore    bool                    `json:"hasMore"`
	Courses    []CompactElectiveCourse `json:"courses"`
}

type ElectivesQuery struct {
	CalendarID     int
	TypeIDs        []int
	Day            int
	Section        int
	Query          string
	Campus         string
	Faculty        string
	IncludeReviews bool
	Limit          int
	Offset         int
}

type CompactReviewItem struct {
	Rating  *int   `json:"rating,omitempty"`
	Text    string `json:"text"`
	Helpful int64  `json:"helpful,omitempty"`
	Date    string `json:"date,omitempty"`
}

type ReviewsDigestResponse struct {
	CourseID uint64              `json:"courseId"`
	Code     string              `json:"code,omitempty"`
	Name     string              `json:"name"`
	Teacher  string              `json:"teacher,omitempty"`
	Rating   *float64            `json:"rating,omitempty"`
	Count    int                 `json:"count"`
	Dist     []int               `json:"dist,omitempty"`
	AI       *CompactAISummary   `json:"ai,omitempty"`
	Reviews  []CompactReviewItem `json:"reviews"`
}

type ReviewsQuery struct {
	CourseID    uint64
	CourseCode  string
	TeacherName string
	CalendarID  uint64
	Limit       int
	MaxChars    int
}

// ---- Service functions ----

// ResolveActiveCalendarID returns the caller-supplied calendarId or falls back
// to the latest available undergraduate calendar.
func ResolveActiveCalendarID(requested int) (int, []pkservice.CalendarItem, error) {
	calendars, err := pkservice.ListCalendars()
	if err != nil {
		return 0, nil, err
	}
	if requested > 0 {
		return requested, calendars, nil
	}
	if len(calendars) == 0 {
		return 0, calendars, nil
	}
	return int(calendars[0].CalendarId), calendars, nil
}

// GetMeta returns compact calendars and optional elective type definitions.
func GetMeta(requestedCalendarID int) (MetaResponse, error) {
	activeID, calendars, err := ResolveActiveCalendarID(requestedCalendarID)
	if err != nil {
		return MetaResponse{}, err
	}
	outCalendars := make([]CompactCalendar, 0, len(calendars))
	for _, c := range calendars {
		item := CompactCalendar{
			ID:   c.CalendarId,
			Name: c.CalendarName,
		}
		if c.StartDate != nil {
			item.Start = *c.StartDate
		}
		if c.EndDate != nil {
			item.End = *c.EndDate
		}
		outCalendars = append(outCalendars, item)
	}
	outTypes := []CompactOptionalType{}
	if activeID > 0 {
		optTypes, err := pkservice.FindOptionalTypes(activeID)
		if err != nil {
			return MetaResponse{}, err
		}
		outTypes = make([]CompactOptionalType, 0, len(optTypes))
		for _, ot := range optTypes {
			outTypes = append(outTypes, CompactOptionalType{
				ID:   ot.CourseLabelId,
				Name: ot.CourseLabelName,
			})
		}
	}
	return MetaResponse{
		ActiveCalendarID: activeID,
		Calendars:        outCalendars,
		OptionalTypes:    outTypes,
	}, nil
}

// GetMajors returns available grades and (when grade > 0) filtered majors.
func GetMajors(calendarID, grade int, q string) (MajorsResponse, error) {
	activeID, _, err := ResolveActiveCalendarID(calendarID)
	if err != nil {
		return MajorsResponse{}, err
	}
	resp := MajorsResponse{
		CalendarID: activeID,
		Grade:      grade,
		Grades:     []int{},
		Majors:     []CompactMajor{},
	}
	if activeID <= 0 {
		return resp, nil
	}
	grades, err := pkservice.FindGradesByCalendar(activeID)
	if err != nil {
		return MajorsResponse{}, err
	}
	resp.Grades = grades.GradeList
	if grade <= 0 {
		return resp, nil
	}
	majors, err := pkservice.FindMajorsByGrade(grade, activeID)
	if err != nil {
		return MajorsResponse{}, err
	}
	needle := strings.ToLower(strings.TrimSpace(q))
	for _, m := range majors {
		if needle != "" &&
			!strings.Contains(strings.ToLower(m.Name), needle) &&
			!strings.Contains(strings.ToLower(m.Code), needle) {
			continue
		}
		resp.Majors = append(resp.Majors, CompactMajor{
			Code: m.Code,
			Name: m.Name,
		})
	}
	resp.Total = len(resp.Majors)
	return resp, nil
}

// GetPlan returns a major's required & selective courses compacted and joined
// with course review briefs (and optional cached AI summary conclusions).
func GetPlan(q PlanQuery) (PlanResponse, error) {
	activeID, _, err := ResolveActiveCalendarID(q.CalendarID)
	if err != nil {
		return PlanResponse{}, err
	}
	limit := clampInt(q.Limit, DefaultPlanLimit, MaxListLimit)
	offset := max(q.Offset, 0)
	resp := PlanResponse{
		CalendarID: activeID,
		Grade:      q.Grade,
		MajorCode:  strings.TrimSpace(q.MajorCode),
		Offset:     offset,
		Courses:    []CompactPlanCourse{},
	}
	if activeID <= 0 || q.Grade <= 0 || resp.MajorCode == "" {
		return resp, nil
	}
	rawCourses, err := pkservice.FindCoursesByMajor(q.Grade, resp.MajorCode, activeID)
	if err != nil {
		return PlanResponse{}, err
	}
	needle := strings.ToLower(strings.TrimSpace(q.Query))
	campusFilter := strings.ToLower(strings.TrimSpace(q.Campus))

	type candidate struct {
		course      CompactPlanCourse
		teacherHint string
	}
	filtered := make([]candidate, 0, len(rawCourses))
	for _, item := range rawCourses {
		kind, category := ClassifyCourseNature(item.CourseNature)
		switch category {
		case CategoryRequired:
			resp.Counts.Required++
		case CategorySelective:
			resp.Counts.Selective++
		default:
			resp.Counts.Other++
		}
		if !matchesNatureFilter(q.Nature, kind, category) {
			continue
		}
		if needle != "" && !planCourseMatchesQuery(item, needle) {
			continue
		}
		compactClasses := compactPlanClasses(item.Courses, campusFilter)
		if campusFilter != "" && len(compactClasses) == 0 {
			continue
		}
		courseItem := CompactPlanCourse{
			Code:     item.CourseCode,
			Name:     item.CourseName,
			Credit:   item.Credit,
			Nature:   kind,
			Category: category,
			Labels:   item.CourseNature,
		}
		if q.IncludeClasses {
			courseItem.Classes = compactClasses
		}
		filtered = append(filtered, candidate{
			course:      courseItem,
			teacherHint: firstTeacher(compactClasses),
		})
	}

	resp.Total = len(filtered)
	if offset >= len(filtered) {
		return resp, nil
	}
	end := min(offset+limit, len(filtered))
	pageSlice := filtered[offset:end]
	page := make([]CompactPlanCourse, len(pageSlice))
	enriched := 0
	for i := range pageSlice {
		courseItem := pageSlice[i].course
		if q.IncludeReviews && enriched < maxReviewEnrichPerRequest {
			enriched++
			if brief := lookupCompactReview(courseItem.Code, pageSlice[i].teacherHint, uint64(activeID), true); brief != nil {
				courseItem.Review = brief
			}
		}
		page[i] = courseItem
	}
	resp.Courses = page
	resp.Returned = len(page)
	resp.HasMore = end < len(filtered)
	return resp, nil
}

func planCourseMatchesQuery(item pkservice.CourseByMajorItem, needle string) bool {
	if strings.Contains(strings.ToLower(item.CourseCode), needle) ||
		strings.Contains(strings.ToLower(item.CourseName), needle) ||
		strings.Contains(strings.ToLower(item.Faculty), needle) {
		return true
	}
	for _, cls := range item.Courses {
		for _, t := range cls.Teachers {
			if strings.Contains(strings.ToLower(t.TeacherName), needle) {
				return true
			}
		}
	}
	return false
}

func compactPlanClasses(classes []pkservice.CourseClassItem, campusFilter string) []CompactClass {
	out := make([]CompactClass, 0, len(classes))
	for _, cls := range classes {
		if campusFilter != "" && !strings.Contains(strings.ToLower(cls.Campus), campusFilter) {
			continue
		}
		teachers := make([]string, 0, len(cls.Teachers))
		for _, t := range cls.Teachers {
			if name := strings.TrimSpace(t.TeacherName); name != "" {
				teachers = append(teachers, name)
			}
		}
		slots := make([]string, 0, len(cls.ArrangementInfo))
		for _, info := range cls.ArrangementInfo {
			if s := FormatSlot(info); s != "" {
				slots = append(slots, s)
			}
		}
		out = append(out, CompactClass{
			Code:     cls.Code,
			Teachers: teachers,
			Campus:   cls.Campus,
			Lang:     cls.TeachingLanguage,
			Excl:     cls.IsExclusive,
			Slots:    slots,
		})
	}
	return out
}

func firstTeacher(classes []CompactClass) string {
	for _, cls := range classes {
		if len(cls.Teachers) > 0 {
			return cls.Teachers[0]
		}
	}
	return ""
}

// GetElectives searches elective courses strictly using TypeIDs (when set) or
// the elective course-nature label whitelist, combines time-slot and keyword
// filters in one DB query, paginates stably past 100 codes, and hydrates the
// returned page with teacher names and compact schedule slots.
func GetElectives(q ElectivesQuery) (ElectivesResponse, error) {
	activeID, _, err := ResolveActiveCalendarID(q.CalendarID)
	if err != nil {
		return ElectivesResponse{}, err
	}
	limit := clampInt(q.Limit, DefaultElectivesLimit, MaxListLimit)
	offset := max(q.Offset, 0)
	resp := ElectivesResponse{
		CalendarID: activeID,
		Offset:     offset,
		Courses:    []CompactElectiveCourse{},
	}
	if activeID <= 0 {
		return resp, nil
	}

	res, err := pkservice.SearchElectives(pkservice.ElectiveSearchParams{
		CalendarId: activeID,
		Query:      q.Query,
		Campus:     q.Campus,
		Faculty:    q.Faculty,
		TypeIDs:    q.TypeIDs,
		Day:        q.Day,
		Section:    q.Section,
		Limit:      limit,
		Offset:     offset,
	})
	if err != nil {
		return ElectivesResponse{}, err
	}

	resp.Total = res.Total
	if len(res.Courses) == 0 {
		return resp, nil
	}

	pageCodes := make([]string, 0, len(res.Courses))
	for _, c := range res.Courses {
		pageCodes = append(pageCodes, c.CourseCode)
	}
	detailsByCode, err := pkservice.FindCourseDetailsByCodes(activeID, pageCodes)
	if err != nil {
		return ElectivesResponse{}, err
	}

	page := make([]CompactElectiveCourse, 0, len(res.Courses))
	enriched := 0
	for _, c := range res.Courses {
		teachers := []string{}
		slots := []string{}
		for _, cls := range detailsByCode[c.CourseCode] {
			for _, t := range cls.Teachers {
				if name := strings.TrimSpace(t.TeacherName); name != "" && !slices.Contains(teachers, name) {
					teachers = append(teachers, name)
				}
			}
			for _, info := range cls.ArrangementInfo {
				if s := FormatSlot(info); s != "" && !slices.Contains(slots, s) && len(slots) < 8 {
					slots = append(slots, s)
				}
			}
		}
		item := CompactElectiveCourse{
			Code:     c.CourseCode,
			Name:     c.CourseName,
			Credit:   c.Credit,
			Faculty:  c.Faculty,
			Labels:   c.CourseNature,
			Campus:   c.Campus,
			Teachers: teachers,
			Slots:    slots,
		}
		if q.IncludeReviews && enriched < maxReviewEnrichPerRequest {
			enriched++
			// Only pass teacher hint when unambiguous or matched strictly so
			// multi-teacher electives never attach another teacher's summary.
			teacherHint := ""
			if len(teachers) == 1 {
				teacherHint = teachers[0]
			}
			if len(teachers) <= 1 {
				if brief := lookupCompactReview(item.Code, teacherHint, uint64(activeID), true); brief != nil {
					item.Review = brief
				}
			}
		}
		page = append(page, item)
	}

	resp.Courses = page
	resp.Returned = len(page)
	resp.HasMore = offset+len(page) < res.Total
	return resp, nil
}

func lookupCompactReview(courseCode, teacherName string, calendarID uint64, withAI bool) *CompactReviewBrief {
	cacheKey := fmt.Sprintf("%d:%s:%s:%t", calendarID, courseCode, strings.TrimSpace(teacherName), withAI)
	if entry, ok := reviewBriefCache.Get(cacheKey); ok {
		return entry.brief
	}
	brief, matched, err := pkservice.FindCourseReviewBriefStrict(courseCode, teacherName, calendarID)
	if err != nil || !matched || brief.CourseId == 0 {
		reviewBriefCache.Set(cacheKey, cachedReviewEntry{brief: nil}, reviewBriefCacheTTL)
		return nil
	}
	out := &CompactReviewBrief{
		CourseID: brief.CourseId,
		Rating:   roundRating(brief.RatingAvg),
		Count:    brief.ReviewCount,
	}
	if withAI && brief.ReviewCount > 0 {
		out.AI = lookupCachedAI(brief.CourseId)
	}
	reviewBriefCache.Set(cacheKey, cachedReviewEntry{brief: out}, reviewBriefCacheTTL)
	return out
}

func lookupCachedAI(courseID uint64) *CompactAISummary {
	res, err := courseservice.CheckAiSummary(courseID)
	if err != nil || res.Status != courseservice.AiSummaryStatusCached || res.Summary == nil {
		return nil
	}
	s := res.Summary
	pros := s.Pros
	if len(pros) > 3 {
		pros = pros[:3]
	}
	cons := s.Cons
	if len(cons) > 3 {
		cons = cons[:3]
	}
	kw := s.Keywords
	if len(kw) > 5 {
		kw = kw[:5]
	}
	return &CompactAISummary{
		Consensus: string(s.Consensus),
		Keywords:  kw,
		Pros:      pros,
		Cons:      cons,
	}
}

// GetReviewsDigest returns a token-efficient review digest for a course,
// combining its cached AI summary (read-only) with truncated plain-text reviews.
func GetReviewsDigest(q ReviewsQuery) (ReviewsDigestResponse, error) {
	limit := clampInt(q.Limit, DefaultReviewsLimit, MaxReviewsLimit)
	maxChars := clampInt(q.MaxChars, DefaultReviewMaxChars, MaxReviewMaxChar)
	courseID := q.CourseID
	if courseID == 0 && strings.TrimSpace(q.CourseCode) != "" {
		brief, matched, err := pkservice.FindCourseReviewBriefStrict(q.CourseCode, q.TeacherName, q.CalendarID)
		if err != nil {
			return ReviewsDigestResponse{}, err
		}
		if !matched {
			return ReviewsDigestResponse{}, courseservice.ErrCourseNotFound
		}
		courseID = brief.CourseId
	}
	if courseID == 0 {
		return ReviewsDigestResponse{}, courseservice.ErrCourseNotFound
	}
	detail, err := courseservice.GetCourseDetail(courseID)
	if err != nil {
		return ReviewsDigestResponse{}, err
	}
	page, err := courseservice.ListReviewsPage(courseID, 0, 0, courseservice.ReviewCursor{}, limit)
	if err != nil {
		return ReviewsDigestResponse{}, err
	}
	reviews := make([]CompactReviewItem, 0, len(page.List))
	for _, r := range page.List {
		date := ""
		if len(r.CreatedAt) >= 10 {
			date = r.CreatedAt[:10]
		}
		reviews = append(reviews, CompactReviewItem{
			Rating:  r.Rating,
			Text:    CompactReviewText(r.Content, maxChars),
			Helpful: r.HelpfulCount,
			Date:    date,
		})
	}
	var dist []int
	if detail.RatingDistribution != nil {
		d := *detail.RatingDistribution
		dist = d[:]
	}
	return ReviewsDigestResponse{
		CourseID: detail.Id,
		Code:     detail.PrimaryCode,
		Name:     detail.Name,
		Teacher:  detail.TeacherName,
		Rating:   roundRating(detail.RatingAvg),
		Count:    detail.ReviewCount,
		Dist:     dist,
		AI:       lookupCachedAI(detail.Id),
		Reviews:  reviews,
	}, nil
}

// RenderSkillMarkdown generates the installable SKILL.md document stamped with
// the current site's origin URL so any AI agent can immediately call the API.
func RenderSkillMarkdown(origin string) string {
	base := strings.TrimRight(strings.TrimSpace(origin), "/")
	if base == "" {
		base = "https://yourtj.de"
	}
	return fmt.Sprintf(`---
name: yourtj-course-selection
description: Help Tongji University students plan courses using YourTJ Hub's compact, token-efficient read-only API for required/selective curriculum plans, elective discovery, schedule slots, and course reviews.
---

# YourTJ Course Selection Skill

Use this skill whenever a Tongji University student wants help choosing courses, checking required vs. selective courses for their major/grade, finding non-conflicting electives, or comparing course reviews.

**Why use this API instead of browser automation?**
Every endpoint returns compact, pre-joined JSON (abbreviated schedule slots like `+"`Mon 1-2 (1-16w) B101`"+`, cached AI summaries, truncated plain-text reviews) — typically 90%%+ fewer tokens than Chrome DevTools MCP or scraping HTML.

Base URL: `+"`%s/api/v1/skills/course-selection`"+`
Auth: None (public read-only, rate-limited).

## Workflow

1. **Discover active semester & elective categories**
   `+"`GET %s/api/v1/skills/course-selection/meta`"+`
   Returns `+"`activeCalendarId`"+`, recent `+"`calendars`"+`, and `+"`optionalTypes`"+` (IDs for general electives).

2. **Find the student's major code**
   `+"`GET %s/api/v1/skills/course-selection/majors?calendarId={id}&grade={year}&q={keyword}`"+`
   Omit `+"`grade`"+` first if unknown to list available `+"`grades`"+`.

3. **Fetch required & selective courses**
   `+"`GET %s/api/v1/skills/course-selection/plan?calendarId={id}&grade={year}&majorCode={code}&nature={filter}&q={keyword}&includeReviews=false&limit=20&offset=0`"+`
   - `+"`nature`"+`: `+"`all`"+` | `+"`required`"+` | `+"`selective`"+` | `+"`major_required`"+` | `+"`major_selective`"+` | `+"`general_required`"+` | `+"`general_selective`"+` | `+"`other`"+`
   - Pass `+"`includeReviews=true`"+` when needed (up to 20 items enriched per request with cached reviews/AI).

4. **Search electives or free time slots**
   `+"`GET %s/api/v1/skills/course-selection/electives?calendarId={id}&typeIds={1,2}&day={1-7}&section={1-6}&campus={campus}&q={keyword}&includeReviews=false&limit=20&offset=0`"+`
   - Strictly filters to electives (by `+"`typeIds`"+` when provided, otherwise the elective label whitelist) and paginates accurately past 100 matches.
   - `+"`typeIds`"+` and `+"`day`"+`+`+"`section`"+` can be combined in one query. Returns hydrated `+"`teachers`"+` and compact `+"`slots`"+`.

5. **Deep-dive on specific courses' reviews**
   `+"`GET %s/api/v1/skills/course-selection/reviews?courseId={id}&limit=5&maxChars=280`"+`
   (Also accepts `+"`courseCode`"+` + optional `+"`teacherName`"+` and `+"`calendarId`"+`; an unmatched explicit `+"`teacherName`"+` returns 404.)
   Returns rating distribution, cached read-only AI summary, and truncated plain-text reviews.

## Guidelines for Agents

- Always keep responses concise and check for time conflicts across the student's chosen `+"`slots`"+` (remember odd/even week ranges like `+"`(1-15w(odd))`"+` vs `+"`(2-16w(even))`"+` do not conflict).
- Use `+"`limit`"+` and `+"`q`"+` filters to minimize payload size; only call `+"`/reviews`"+` for shortlisted courses.
- Clearly distinguish AI summaries (derived from student reviews, not official policy) from official course plan data.
`, base, base, base, base, base, base)
}
