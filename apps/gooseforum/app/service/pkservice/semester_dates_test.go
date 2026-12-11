package pkservice

import (
	"testing"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
)

// withSemesterDates 测试注入学期日期表，结束后恢复。
func withSemesterDates(t *testing.T, dates map[string]semesterDateRange) {
	t.Helper()
	original := loadSemesterDates
	loadSemesterDates = func() map[string]semesterDateRange { return dates }
	t.Cleanup(func() { loadSemesterDates = original })
}

func TestParseSemesterDatesValidConfig(t *testing.T) {
	raw := map[string]any{
		"2025-2026-1": map[string]any{"start": "2025-09-08", "end": "2026-01-18"},
		"2025-2026-2": map[string]string{"start": "2026-03-02", "end": "2026-07-11"},
	}
	got := parseSemesterDates(raw)
	if len(got) != 2 {
		t.Fatalf("parsed = %d entries, want 2", len(got))
	}
	first := got["2025-2026-1"]
	if first.Start == nil || first.End == nil {
		t.Fatalf("2025-2026-1 dates = %+v, want both set", first)
	}
	if first.Start.Format(semesterDateLayout) != "2025-09-08" {
		t.Errorf("start = %s, want 2025-09-08", first.Start.Format(semesterDateLayout))
	}
	if first.End.Format(semesterDateLayout) != "2026-01-18" {
		t.Errorf("end = %s, want 2026-01-18", first.End.Format(semesterDateLayout))
	}
	second := got["2025-2026-2"]
	if second.Start == nil || second.Start.Format(semesterDateLayout) != "2026-03-02" {
		t.Errorf("2025-2026-2 start = %+v, want 2026-03-02", second.Start)
	}
}

func TestParseSemesterDatesSkipsInvalid(t *testing.T) {
	raw := map[string]any{
		"bad-date":   map[string]any{"start": "not-a-date", "end": ""},
		"half-valid": map[string]any{"start": "2025-09-08", "end": "oops"},
		"wrong-type": "2025-09-08",
		"":           map[string]any{"start": "2025-09-08"},
	}
	got := parseSemesterDates(raw)
	// half-valid 保留合法端点 start，非法端点置 nil。
	if _, ok := got["bad-date"]; ok {
		t.Errorf("bad-date should be skipped entirely")
	}
	if _, ok := got["wrong-type"]; ok {
		t.Errorf("wrong-type should be skipped")
	}
	if _, ok := got[""]; ok {
		t.Errorf("empty key should be skipped")
	}
	half, ok := got["half-valid"]
	if !ok || half.Start == nil || half.End != nil {
		t.Errorf("half-valid = %+v (ok=%v), want start set and end nil", half, ok)
	}
}

func TestParseSemesterDatesNonMapRaw(t *testing.T) {
	for _, raw := range []any{nil, "string", 42, []any{"2025-2026-1"}} {
		if got := parseSemesterDates(raw); len(got) != 0 {
			t.Errorf("parseSemesterDates(%v) = %d entries, want 0", raw, len(got))
		}
	}
}

func TestParseSemesterDateCases(t *testing.T) {
	if got := parseSemesterDate("  "); got != nil {
		t.Errorf("blank date = %v, want nil", got)
	}
	if got := parseSemesterDate("2025/09/08"); got != nil {
		t.Errorf("wrong layout = %v, want nil", got)
	}
	got := parseSemesterDate(" 2025-09-08 ")
	if got == nil || got.Format(semesterDateLayout) != "2025-09-08" {
		t.Errorf("trimmed date = %v, want 2025-09-08", got)
	}
}

// TestWriteBatchTxFillsSemesterDates config 命中 calendar_id_i18n 时同步写入起止日期。
func TestWriteBatchTxFillsSemesterDates(t *testing.T) {
	migratePkTables(t)
	start := time.Date(2025, 9, 8, 0, 0, 0, 0, time.UTC)
	end := time.Date(2026, 1, 18, 0, 0, 0, 0, time.UTC)
	withSemesterDates(t, map[string]semesterDateRange{
		"2025-2026-1": {Start: &start, End: &end},
	})

	if _, err := writeBatchTx(121, []CourseRaw{richCourse()}); err != nil {
		t.Fatalf("writeBatchTx: %v", err)
	}
	var calendar pk.CalendarEntity
	if err := db.Connect().Where("calendar_id = ?", 121).First(&calendar).Error; err != nil {
		t.Fatalf("read calendar: %v", err)
	}
	if calendar.StartDate == nil || calendar.StartDate.Format(semesterDateLayout) != "2025-09-08" {
		t.Errorf("start_date = %+v, want 2025-09-08", calendar.StartDate)
	}
	if calendar.EndDate == nil || calendar.EndDate.Format(semesterDateLayout) != "2026-01-18" {
		t.Errorf("end_date = %+v, want 2026-01-18", calendar.EndDate)
	}
}

// TestWriteBatchTxLeavesDatesNullWithoutConfig 未配置时起止日期保持 NULL（向后兼容）。
func TestWriteBatchTxLeavesDatesNullWithoutConfig(t *testing.T) {
	migratePkTables(t)
	withSemesterDates(t, nil)

	if _, err := writeBatchTx(121, []CourseRaw{richCourse()}); err != nil {
		t.Fatalf("writeBatchTx: %v", err)
	}
	var calendar pk.CalendarEntity
	if err := db.Connect().Where("calendar_id = ?", 121).First(&calendar).Error; err != nil {
		t.Fatalf("read calendar: %v", err)
	}
	if calendar.StartDate != nil || calendar.EndDate != nil {
		t.Errorf("dates = (%+v, %+v), want both nil", calendar.StartDate, calendar.EndDate)
	}
}

// TestListCalendarsOutputsSemesterDates P1 输出纯日期字符串，未配置输出 null。
func TestListCalendarsOutputsSemesterDates(t *testing.T) {
	migratePkTables(t)
	start := time.Date(2025, 9, 8, 0, 0, 0, 0, time.UTC)
	end := time.Date(2026, 1, 18, 0, 0, 0, 0, time.UTC)
	if err := db.Connect().Create(&[]pk.CalendarEntity{
		{CalendarId: 121, CalendarIdI18n: "2025-2026-1", StartDate: &start, EndDate: &end},
		{CalendarId: 120, CalendarIdI18n: "2024-2025-2"},
	}).Error; err != nil {
		t.Fatalf("seed calendars: %v", err)
	}

	items, err := ListCalendars()
	if err != nil {
		t.Fatalf("ListCalendars: %v", err)
	}
	if len(items) != 2 {
		t.Fatalf("items = %d, want 2", len(items))
	}
	// calendarId 倒序：121 在前。
	first := items[0]
	if first.CalendarId != 121 {
		t.Fatalf("first calendarId = %d, want 121", first.CalendarId)
	}
	if first.StartDate == nil || *first.StartDate != "2025-09-08" {
		t.Errorf("startDate = %v, want \"2025-09-08\"", first.StartDate)
	}
	if first.EndDate == nil || *first.EndDate != "2026-01-18" {
		t.Errorf("endDate = %v, want \"2026-01-18\"", first.EndDate)
	}
	second := items[1]
	if second.StartDate != nil || second.EndDate != nil {
		t.Errorf("unconfigured dates = (%v, %v), want both nil", second.StartDate, second.EndDate)
	}
}

// TestFormatPkDate 验证日期格式化边界。
func TestFormatPkDate(t *testing.T) {
	if got := formatPkDate(nil); got != nil {
		t.Errorf("formatPkDate(nil) = %v, want nil", got)
	}
	in := time.Date(2026, 3, 2, 15, 30, 0, 0, time.UTC)
	got := formatPkDate(&in)
	if got == nil || *got != "2026-03-02" {
		t.Errorf("formatPkDate = %v, want \"2026-03-02\"", got)
	}
}

func TestListCalendarsCompletesMissingSemesterDates(t *testing.T) {
	const officialName = "2026-2027学年第1学期"
	for _, tc := range []struct {
		name     string
		id       uint64
		term     string
		dbStart  string
		dbEnd    string
		cfgStart string
		cfgEnd   string
		wantFrom string
		wantTo   string
	}{
		{name: "verified existing 122 row", id: 122, term: officialName, wantFrom: "2026-09-14", wantTo: "2027-01-15"},
		{name: "verified Chinese ordinal label", id: 122, term: "2026-2027学年第一学期", wantFrom: "2026-09-14", wantTo: "2027-01-15"},
		{name: "verified label with outer whitespace", id: 122, term: "  " + officialName + "  ", wantFrom: "2026-09-14", wantTo: "2027-01-15"},
		{name: "same calendar ID with unverified decoration", id: 122, term: officialName + "（其他）"},
		{name: "verified label variant with different ID", id: 123, term: "2026-2027学年第一学期"},
		{name: "persisted bounds take priority", id: 122, term: officialName,
			dbStart: "2026-09-21", dbEnd: "2027-01-08", cfgStart: "2026-09-22", cfgEnd: "2027-01-09",
			wantFrom: "2026-09-21", wantTo: "2027-01-08"},
		{name: "exact configured dates precede published defaults", id: 122, term: officialName,
			cfgStart: "2026-09-15", cfgEnd: "2027-01-16", wantFrom: "2026-09-15", wantTo: "2027-01-16"},
		{name: "inverted configured range is ignored", id: 122, term: officialName,
			cfgStart: "2027-01-14", cfgEnd: "2026-09-15", wantFrom: "2026-09-14", wantTo: "2027-01-15"},
		{name: "partial row keeps the existing bound", id: 122, term: officialName,
			dbStart: "2026-09-21", wantFrom: "2026-09-21", wantTo: "2027-01-15"},
		{name: "do not add an end before an existing start", id: 122, term: officialName,
			dbStart: "2027-01-16", wantFrom: "2027-01-16"},
		{name: "do not add a start after an existing end", id: 122, term: officialName,
			dbEnd: "2026-09-13", wantTo: "2026-09-13"},
		{name: "same name with other calendar ID", id: 123, term: officialName},
		{name: "same calendar ID with other name", id: 122, term: "2026-2027学年第2学期"},
		{name: "unverified unconfigured term stays null", id: 121, term: "2025-2026学年第2学期"},
		{name: "configuration fills earlier rows without a new sync", id: 121, term: "2025-2026学年第2学期",
			cfgStart: "2026-03-02", wantFrom: "2026-03-02"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			migratePkTables(t)
			withSemesterDates(t, map[string]semesterDateRange{
				tc.term: {Start: parseSemesterDate(tc.cfgStart), End: parseSemesterDate(tc.cfgEnd)},
			})
			row := pk.CalendarEntity{
				CalendarId: tc.id, CalendarIdI18n: tc.term,
				StartDate: parseSemesterDate(tc.dbStart), EndDate: parseSemesterDate(tc.dbEnd),
			}
			conn := db.Connect()
			if err := conn.Create(&row).Error; err != nil {
				t.Fatalf("seed calendar: %v", err)
			}
			items, err := ListCalendars()
			if err != nil || len(items) != 1 {
				t.Fatalf("ListCalendars() = (%v, %v), want one row", items, err)
			}
			assertDate := func(label string, got *string, want string) {
				t.Helper()
				if want == "" {
					if got != nil {
						t.Errorf("%s = %q, want null", label, *got)
					}
					return
				}
				if got == nil {
					t.Errorf("%s = null, want %q", label, want)
				} else if *got != want {
					t.Errorf("%s = %q, want %q", label, *got, want)
				}
			}
			assertDate("startDate", items[0].StartDate, tc.wantFrom)
			assertDate("endDate", items[0].EndDate, tc.wantTo)
			var persisted pk.CalendarEntity
			if err := conn.Where("calendar_id = ?", tc.id).First(&persisted).Error; err != nil {
				t.Fatalf("read calendar: %v", err)
			}
			assertDate("stored start_date", formatPkDate(persisted.StartDate), tc.dbStart)
			assertDate("stored end_date", formatPkDate(persisted.EndDate), tc.dbEnd)
		})
	}
}
