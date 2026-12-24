package pkservice

import (
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/localcache"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
)

var (
	// 每个受众一份字典缓存（本科 / 研究生）。
	calendarsCache      = &localcache.Cache[[]CalendarItem]{MaxEntries: 2}
	campusesCache       = &localcache.Cache[[]CampusItem]{MaxEntries: 2}
	facultiesCache      = &localcache.Cache[[]FacultyItem]{MaxEntries: 2}
	coursesByMajorCache = &localcache.Cache[[]CourseByMajorItem]{MaxEntries: 200}
)

const catalogCacheTTL = 10 * time.Minute

// InvalidateCatalogCache clears in-memory caches for PK calendars, campuses, faculties, and courses-by-major queries.
func InvalidateCatalogCache() {
	calendarsCache.Clear()
	campusesCache.Clear()
	facultiesCache.Clear()
	coursesByMajorCache.Clear()
}

// cloneSlice returns a shallow copy of items. Safe for structs composed solely of value types (e.g. CampusItem, FacultyItem).
func cloneSlice[T any](items []T) []T {
	if items == nil {
		return nil
	}
	out := make([]T, len(items))
	copy(out, items)
	return out
}

func cloneStringPtr(s *string) *string {
	if s == nil {
		return nil
	}
	cp := *s
	return &cp
}

func cloneIntPtr(i *int) *int {
	if i == nil {
		return nil
	}
	cp := *i
	return &cp
}

func cloneArrangementInfo(items []ArrangementInfo) []ArrangementInfo {
	if items == nil {
		return nil
	}
	out := make([]ArrangementInfo, len(items))
	for i, item := range items {
		out[i] = ArrangementInfo{
			ArrangementText: item.ArrangementText,
			OccupyDay:       cloneIntPtr(item.OccupyDay),
			OccupyTime:      cloneSlice(item.OccupyTime),
			OccupyWeek:      cloneSlice(item.OccupyWeek),
			OccupyRoom:      cloneStringPtr(item.OccupyRoom),
			TeacherAndCode:  cloneStringPtr(item.TeacherAndCode),
		}
	}
	return out
}

func cloneCourseClassItems(items []CourseClassItem) []CourseClassItem {
	if items == nil {
		return nil
	}
	out := make([]CourseClassItem, len(items))
	for i, item := range items {
		out[i] = CourseClassItem{
			Code:             item.Code,
			Teachers:         cloneSlice(item.Teachers),
			Campus:           item.Campus,
			TeachingLanguage: item.TeachingLanguage,
			ArrangementInfo:  cloneArrangementInfo(item.ArrangementInfo),
			IsExclusive:      item.IsExclusive,
		}
	}
	return out
}

func cloneCourseByMajorItems(items []CourseByMajorItem) []CourseByMajorItem {
	if items == nil {
		return nil
	}
	out := make([]CourseByMajorItem, len(items))
	for i, item := range items {
		out[i] = CourseByMajorItem{
			CourseCode:   item.CourseCode,
			CourseName:   item.CourseName,
			Faculty:      item.Faculty,
			FacultyI18n:  item.FacultyI18n,
			Credit:       item.Credit,
			Grade:        item.Grade,
			CourseNature: cloneSlice(item.CourseNature),
			Courses:      cloneCourseClassItems(item.Courses),
		}
	}
	return out
}

// cloneCalendars returns a deep copy of items, allocating fresh string pointers
// for StartDate and EndDate so caller mutations cannot taint the cached entries.
func cloneCalendars(items []CalendarItem) []CalendarItem {
	if items == nil {
		return nil
	}
	out := make([]CalendarItem, len(items))
	for i, item := range items {
		out[i] = CalendarItem{
			CalendarId:   item.CalendarId,
			CalendarName: item.CalendarName,
			StartDate:    cloneStringPtr(item.StartDate),
			EndDate:      cloneStringPtr(item.EndDate),
		}
	}
	return out
}

// CalendarItem P1 calendars 输出项。
type CalendarItem struct {
	CalendarId   uint64 `json:"calendarId"`
	CalendarName string `json:"calendarName"`
	// 学期起止日期（纯日期 "YYYY-MM-DD"）；没有已存、配置或已核验的日期时为 null。
	// 排课器用于「当前周次」定位与日期条展示。
	StartDate *string `json:"startDate"`
	EndDate   *string `json:"endDate"`
}

// formatPkDate 输出纯日期 "YYYY-MM-DD"；nil 保持 nil（未配置学期日期）。
func formatPkDate(t *time.Time) *string {
	if t == nil {
		return nil
	}
	s := t.Format("2006-01-02")
	return &s
}

// ListCalendars P1：最近 8 个本科学期（calendarId 倒序）。
func ListCalendars() ([]CalendarItem, error) {
	return ListCalendarsFor(pk.AudienceUndergraduate)
}

// ListCalendarsFor 返回某受众最近 8 个学期。研究生学期 calendarId 带作用域位；
// 上游常不带学期名与日期，按同一外部学期 ID 回退本科学期的名称与日期。
func ListCalendarsFor(audience pk.Audience) ([]CalendarItem, error) {
	items, err := calendarsCache.GetOrLoadE(string(audience), func() ([]CalendarItem, error) {
		entities, err := pk.ListCalendarsForAudience(audience, 8)
		if err != nil {
			return nil, err
		}
		items := make([]CalendarItem, 0, len(entities))
		configuredDates := loadSemesterDates()
		for _, e := range entities {
			name := e.CalendarIdI18n
			dates := semesterDateRange{Start: e.StartDate, End: e.EndDate}
			externalID := pk.ExternalID(audience, e.CalendarId)
			if audience == pk.AudienceGraduate {
				if base, baseErr := pk.GetCalendarByID(externalID); baseErr == nil {
					if name == "" {
						name = base.CalendarIdI18n
					}
					dates.fillMissing(semesterDateRange{Start: base.StartDate, End: base.EndDate})
				}
			}
			dates.fillMissing(configuredDates[name])
			if dates.Start == nil || dates.End == nil {
				dates.fillMissing(publishedUndergraduateSemesterDates(externalID, name))
			}
			if name == "" {
				// 无任何名称来源时不展示：学期选择器无法区分空名称。
				continue
			}
			items = append(items, CalendarItem{
				CalendarId:   e.CalendarId,
				CalendarName: name,
				StartDate:    formatPkDate(dates.Start),
				EndDate:      formatPkDate(dates.End),
			})
		}
		return items, nil
	}, catalogCacheTTL)
	if err != nil {
		return nil, err
	}
	return cloneCalendars(items), nil
}

// CampusItem P2 校区输出项。
type CampusItem struct {
	CampusId   string `json:"campusId"`
	CampusName string `json:"campusName"`
}

// ListCampuses P2：本科校区列表。
func ListCampuses() ([]CampusItem, error) {
	return ListCampusesFor(pk.AudienceUndergraduate)
}

// ListCampusesFor 返回某受众的校区；研究生字典空名按编码回退本科名称，仍无名称的不列出。
func ListCampusesFor(audience pk.Audience) ([]CampusItem, error) {
	items, err := campusesCache.GetOrLoadE(string(audience), func() ([]CampusItem, error) {
		entities, err := pk.ListCampusesForAudience(audience)
		if err != nil {
			return nil, err
		}
		fallback := map[string]string{}
		if audience != pk.AudienceUndergraduate {
			base, err := pk.ListCampuses()
			if err != nil {
				return nil, err
			}
			for _, e := range base {
				fallback[e.Campus] = e.CampusI18n
			}
		}
		items := make([]CampusItem, 0, len(entities))
		for _, e := range entities {
			name := e.CampusI18n
			if name == "" {
				name = fallback[e.Campus]
			}
			if name == "" && audience != pk.AudienceUndergraduate {
				continue
			}
			items = append(items, CampusItem{CampusId: e.Campus, CampusName: name})
		}
		return items, nil
	}, catalogCacheTTL)
	if err != nil {
		return nil, err
	}
	return cloneSlice(items), nil
}

// FacultyItem P2 院系输出项。
type FacultyItem struct {
	FacultyId   string `json:"facultyId"`
	FacultyName string `json:"facultyName"`
}

// ListFaculties P2：本科院系列表。
func ListFaculties() ([]FacultyItem, error) {
	return ListFacultiesFor(pk.AudienceUndergraduate)
}

// ListFacultiesFor 返回某受众的院系；研究生字典空名按编码回退本科名称，仍无名称的不列出
// （这些院系的课程仍可按课程名或课号搜索）。
func ListFacultiesFor(audience pk.Audience) ([]FacultyItem, error) {
	items, err := facultiesCache.GetOrLoadE(string(audience), func() ([]FacultyItem, error) {
		entities, err := pk.ListFacultiesForAudience(audience)
		if err != nil {
			return nil, err
		}
		fallback := map[string]string{}
		if audience != pk.AudienceUndergraduate {
			base, err := pk.ListFaculties()
			if err != nil {
				return nil, err
			}
			for _, e := range base {
				fallback[e.Faculty] = e.FacultyI18n
			}
		}
		items := make([]FacultyItem, 0, len(entities))
		for _, e := range entities {
			name := e.FacultyI18n
			if name == "" {
				name = fallback[e.Faculty]
			}
			if name == "" && audience != pk.AudienceUndergraduate {
				continue
			}
			items = append(items, FacultyItem{FacultyId: e.Faculty, FacultyName: name})
		}
		return items, nil
	}, catalogCacheTTL)
	if err != nil {
		return nil, err
	}
	return cloneSlice(items), nil
}
