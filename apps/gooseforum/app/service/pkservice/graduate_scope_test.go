package pkservice

import (
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
	"gorm.io/gorm"
)

// seedGraduateScopeFixture 种入同一外部学期 123 的本科与研究生数据：研究生字典名称为空，
// 院系/校区编码与本科共用，模拟一系统研究生接口只给编码不给名称的真实形态。
func seedGraduateScopeFixture(t *testing.T, conn *gorm.DB) uint64 {
	t.Helper()
	gradCal := pk.ScopeID(pk.AudienceGraduate, 123)
	models := []any{
		&pk.CalendarEntity{CalendarId: 123, Audience: string(pk.AudienceUndergraduate), ExternalId: 123, CalendarIdI18n: "2026-2027学年第2学期"},
		&pk.CalendarEntity{CalendarId: gradCal, Audience: string(pk.AudienceGraduate), ExternalId: 123},
		&pk.CampusEntity{Campus: "1", Audience: string(pk.AudienceUndergraduate), CampusI18n: "四平路校区"},
		&pk.CampusEntity{Campus: "1", Audience: string(pk.AudienceGraduate)},
		&pk.CampusEntity{Campus: "9", Audience: string(pk.AudienceGraduate)},
		&pk.FacultyEntity{Faculty: "000590", Audience: string(pk.AudienceUndergraduate), FacultyI18n: "数学科学学院"},
		&pk.FacultyEntity{Faculty: "000590", Audience: string(pk.AudienceGraduate)},
		&pk.FacultyEntity{Faculty: "000999", Audience: string(pk.AudienceGraduate)},
		&pk.CourseDetailEntity{Id: pk.ScopeID(pk.AudienceGraduate, 920001), Audience: string(pk.AudienceGraduate), Code: "210200201", CourseCode: "2102002", CourseName: "数值分析", Credit: ptr(3.0), Campus: "1", Faculty: "000590", CalendarId: gradCal},
		&pk.CourseDetailEntity{Id: 920002, Audience: string(pk.AudienceUndergraduate), Code: "210200299", CourseCode: "2102002", CourseName: "本科同号课", Credit: ptr(2.0), Campus: "1", Faculty: "000590", CalendarId: 123},
	}
	for _, m := range models {
		if err := conn.Create(m).Error; err != nil {
			t.Fatalf("create %T: %v", m, err)
		}
	}
	return gradCal
}

// TestGraduateDictionariesFallBackToUndergraduateNames：研究生学期/校区/院系列表按受众隔离，
// 空名称按同编码回退本科名称；无任何名称的条目不列出。
func TestGraduateDictionariesFallBackToUndergraduateNames(t *testing.T) {
	conn := setupPkServiceTest(t)
	gradCal := seedGraduateScopeFixture(t, conn)
	InvalidateCatalogCache()
	t.Cleanup(InvalidateCatalogCache)

	cals, err := ListCalendarsFor(pk.AudienceGraduate)
	if err != nil {
		t.Fatalf("ListCalendarsFor: %v", err)
	}
	if len(cals) != 1 || cals[0].CalendarId != gradCal || cals[0].CalendarName != "2026-2027学年第2学期" {
		t.Fatalf("graduate calendars = %+v, want scoped id with undergraduate name", cals)
	}
	ugCals, err := ListCalendars()
	if err != nil || len(ugCals) != 1 || ugCals[0].CalendarId != 123 {
		t.Fatalf("undergraduate calendars = %+v (%v), want only 123", ugCals, err)
	}

	campuses, err := ListCampusesFor(pk.AudienceGraduate)
	if err != nil {
		t.Fatalf("ListCampusesFor: %v", err)
	}
	if len(campuses) != 1 || campuses[0].CampusId != "1" || campuses[0].CampusName != "四平路校区" {
		t.Fatalf("graduate campuses = %+v, want only 1/四平路校区", campuses)
	}
	faculties, err := ListFacultiesFor(pk.AudienceGraduate)
	if err != nil {
		t.Fatalf("ListFacultiesFor: %v", err)
	}
	if len(faculties) != 1 || faculties[0].FacultyId != "000590" || faculties[0].FacultyName != "数学科学学院" {
		t.Fatalf("graduate faculties = %+v, want only 000590/数学科学学院", faculties)
	}
}

// TestGraduateCalendarRoutesCourseReads：带作用域位的 calendarId 只读研究生课程，
// 同课号的本科课程不串入；院系/校区名称按本科字典回退，并可按回退名称筛选。
func TestGraduateCalendarRoutesCourseReads(t *testing.T) {
	conn := setupPkServiceTest(t)
	gradCal := seedGraduateScopeFixture(t, conn)

	out, err := FindCourseDetailsByCodes(int(gradCal), []string{"2102002"})
	if err != nil {
		t.Fatalf("FindCourseDetailsByCodes: %v", err)
	}
	items := out["2102002"]
	if len(items) != 1 || items[0].Code != "210200201" || items[0].Campus != "四平路校区" {
		t.Fatalf("graduate details = %+v, want one graduate class on 四平路校区", items)
	}

	res, err := SearchCourses(SearchCourseParams{CalendarId: int(gradCal), Faculty: "数学科学学院"})
	if err != nil {
		t.Fatalf("SearchCourses: %v", err)
	}
	if len(res.Courses) != 1 || res.Courses[0].CourseName != "数值分析" || res.Courses[0].FacultyI18n != "数学科学学院" {
		t.Fatalf("graduate search = %+v, want 数值分析 with fallback faculty", res.Courses)
	}

	ugRes, err := SearchCourses(SearchCourseParams{CalendarId: 123})
	if err != nil {
		t.Fatalf("SearchCourses undergraduate: %v", err)
	}
	if len(ugRes.Courses) != 1 || ugRes.Courses[0].CourseName != "本科同号课" {
		t.Fatalf("undergraduate search = %+v, want only 本科同号课", ugRes.Courses)
	}
}
