package pk

import "gorm.io/gorm"

// 研究生字典常缺中文名；院系与校区编码和本科共用，空名回退本科字典（主键唯一，不会放大行数）。
const (
	facultyFallbackJoin = "LEFT JOIN pk_faculty fu ON fu.audience = '" + string(AudienceUndergraduate) + "' AND fu.faculty = pk_course_detail.faculty"
	campusFallbackJoin  = "LEFT JOIN pk_campus cu ON cu.audience = '" + string(AudienceUndergraduate) + "' AND cu.campus = pk_course_detail.campus"
	facultyI18nSQL      = "COALESCE(NULLIF(f.faculty_i18n, ''), fu.faculty_i18n, '')"
	campusI18nSQL       = "COALESCE(NULLIF(ca.campus_i18n, ''), cu.campus_i18n, '')"
)

// MajorCourseRow P5 courses-by-major 的明细行（含年级与 i18n 列）。
type MajorCourseRow struct {
	Id                   uint64
	Code                 string
	CourseCode           string
	CourseName           string
	CourseLabelId        int
	Credit               float64
	Campus               string
	Faculty              string
	TeachingLanguage     string
	CalendarId           int
	Grade                int
	FacultyI18n          string
	CampusI18n           string
	CourseLabelName      string
	TeachingLanguageI18n string
}

// ListMajorCourseRows 查询某专业（code）计划内教学班明细，包含更早年级（grade <= 当前）。
func ListMajorCourseRows(calendarId int, code string, grade int) ([]MajorCourseRow, error) {
	var rows []MajorCourseRow
	err := courseDetailBuilder().
		Select(
			`pk_course_detail.id, `+effectiveClassCodeSQL+` AS code,
			 `+effectiveCourseCodeSQL+` AS course_code,
			 pk_course_detail.course_name, pk_course_detail.course_label_id,
			 pk_course_detail.credit, pk_course_detail.campus, pk_course_detail.faculty,
			 pk_course_detail.teaching_language, pk_course_detail.calendar_id,
			 pk_major.grade, f.faculty_i18n, ca.campus_i18n,
			 n.course_label_name, l.teaching_language_i18n`).
		Joins("JOIN pk_major_course mac ON mac.audience = pk_course_detail.audience AND mac.course_id = pk_course_detail.id").
		Joins("JOIN pk_major ON pk_major.audience = mac.audience AND pk_major.id = mac.major_id").
		Where("pk_course_detail.audience = ?", AudienceOfID(uint64(calendarId))).
		Joins("LEFT JOIN pk_faculty f ON f.audience = pk_course_detail.audience AND f.faculty = pk_course_detail.faculty").
		Joins("LEFT JOIN pk_campus ca ON ca.audience = pk_course_detail.audience AND ca.campus = pk_course_detail.campus").
		Joins("LEFT JOIN pk_course_nature_by_calendar n ON n.audience = pk_course_detail.audience AND n.course_label_id = pk_course_detail.course_label_id AND n.calendar_id = pk_course_detail.calendar_id").
		Joins("LEFT JOIN pk_language l ON l.audience = pk_course_detail.audience AND l.teaching_language = pk_course_detail.teaching_language").
		Where("pk_course_detail.calendar_id = ?", uint64(calendarId)).
		Where("pk_major.code = ?", code).
		Where("pk_major.grade <= ?", grade).
		Order(effectiveCourseCodeSQL + " ASC, " + effectiveClassCodeSQL + " ASC").
		Scan(&rows).Error
	if err != nil {
		return nil, err
	}
	return rows, nil
}

// CourseDetailRow P8/P12/P13 课程明细行（含 i18n 列）。
type CourseDetailRow struct {
	Id                   uint64
	Code                 string
	CourseCode           string
	SourceCourseCode     string
	CourseName           string
	CourseLabelId        int
	Credit               float64
	Campus               string
	TeachingLanguage     string
	Faculty              string
	CalendarId           int
	CampusI18n           string
	TeachingLanguageI18n string
	NewCourseCode        string
	NewCode              string
}

// ListCourseDetailRowsByCodes 按 courseCode 批量查教学班明细（P8/P12）。
func ListCourseDetailRowsByCodes(calendarId int, codes []string) ([]CourseDetailRow, error) {
	unique := make([]string, 0, len(codes))
	seen := make(map[string]struct{}, len(codes))
	for _, code := range codes {
		code = trimSpace(code)
		if code == "" {
			continue
		}
		if _, ok := seen[code]; ok {
			continue
		}
		seen[code] = struct{}{}
		unique = append(unique, code)
	}
	if len(unique) == 0 {
		return nil, nil
	}
	var rows []CourseDetailRow
	for _, part := range chunkString(unique, MAX_SQL_VARS) {
		var batch []CourseDetailRow
		if err := courseDetailBuilder().
			Select(
				`pk_course_detail.id, `+effectiveClassCodeSQL+` AS code,
				 `+effectiveCourseCodeSQL+` AS course_code,
				 pk_course_detail.course_code AS source_course_code,
				 pk_course_detail.course_name, pk_course_detail.course_label_id,
				 pk_course_detail.credit, pk_course_detail.campus,
				 pk_course_detail.teaching_language, pk_course_detail.faculty,
				 pk_course_detail.calendar_id, `+campusI18nSQL+` AS campus_i18n, l.teaching_language_i18n`).
			Joins("LEFT JOIN pk_campus ca ON ca.audience = pk_course_detail.audience AND ca.campus = pk_course_detail.campus").
			Joins(campusFallbackJoin).
			Joins("LEFT JOIN pk_language l ON l.audience = pk_course_detail.audience AND l.teaching_language = pk_course_detail.teaching_language").
			Where("pk_course_detail.audience = ?", AudienceOfID(uint64(calendarId))).
			Where("pk_course_detail.calendar_id = ?", uint64(calendarId)).
			Where("("+effectiveCourseCodeSQL+" IN ? OR pk_course_detail.course_code IN ?)", part, part).
			Order(effectiveCourseCodeSQL + " ASC, " + effectiveClassCodeSQL + " ASC").
			Scan(&batch).Error; err != nil {
			return nil, err
		}
		rows = append(rows, batch...)
	}
	return rows, nil
}

// ListAllCourseDetailRowsByCodes 按 courseCode 查该课程的全部教学班（含 i18n 列），
// 不限定专业（P5 第二查询：一个 courseCode 的所有班级都展示）。
func ListAllCourseDetailRowsByCodes(calendarId int, codes []string) ([]MajorCourseRow, error) {
	unique := make([]string, 0, len(codes))
	seen := make(map[string]struct{}, len(codes))
	for _, code := range codes {
		code = trimSpace(code)
		if code == "" {
			continue
		}
		if _, ok := seen[code]; ok {
			continue
		}
		seen[code] = struct{}{}
		unique = append(unique, code)
	}
	if len(unique) == 0 {
		return nil, nil
	}
	var rows []MajorCourseRow
	for _, part := range chunkString(unique, MAX_SQL_VARS) {
		var batch []MajorCourseRow
		if err := courseDetailBuilder().
			Select(
				`pk_course_detail.id, `+effectiveClassCodeSQL+` AS code,
				 `+effectiveCourseCodeSQL+` AS course_code,
				 pk_course_detail.course_name, pk_course_detail.course_label_id,
				 pk_course_detail.credit, pk_course_detail.campus, pk_course_detail.faculty,
				 pk_course_detail.teaching_language, pk_course_detail.calendar_id,
				 `+facultyI18nSQL+` AS faculty_i18n, `+campusI18nSQL+` AS campus_i18n,
				 n.course_label_name, l.teaching_language_i18n`).
			Joins("LEFT JOIN pk_faculty f ON f.audience = pk_course_detail.audience AND f.faculty = pk_course_detail.faculty").
			Joins(facultyFallbackJoin).
			Joins("LEFT JOIN pk_campus ca ON ca.audience = pk_course_detail.audience AND ca.campus = pk_course_detail.campus").
			Joins(campusFallbackJoin).
			Joins("LEFT JOIN pk_course_nature_by_calendar n ON n.audience = pk_course_detail.audience AND n.course_label_id = pk_course_detail.course_label_id AND n.calendar_id = pk_course_detail.calendar_id").
			Joins("LEFT JOIN pk_language l ON l.audience = pk_course_detail.audience AND l.teaching_language = pk_course_detail.teaching_language").
			Where("pk_course_detail.audience = ?", AudienceOfID(uint64(calendarId))).
			Where("pk_course_detail.calendar_id = ?", uint64(calendarId)).
			Where("("+effectiveCourseCodeSQL+" IN ? OR pk_course_detail.course_code IN ?)", part, part).
			Order(effectiveCourseCodeSQL + " ASC, " + effectiveClassCodeSQL + " ASC").
			Scan(&batch).Error; err != nil {
			return nil, err
		}
		rows = append(rows, batch...)
	}
	return rows, nil
}

// FindCourseDetailByCodeAnyCalendar 不限学期按 courseCode 查最近的一条教学班
// （P13 course-review-brief 不带 calendarId，取任意学期最近记录）。
func FindCourseDetailByCodeAnyCalendar(code string) (CourseDetailRow, error) {
	code = trimSpace(code)
	var row CourseDetailRow
	err := courseDetailBuilder().
		Select(
			`pk_course_detail.id, `+effectiveClassCodeSQL+` AS code,
			 `+effectiveCourseCodeSQL+` AS course_code,
			 pk_course_detail.course_name, pk_course_detail.course_label_id,
			 pk_course_detail.credit, pk_course_detail.campus,
			 pk_course_detail.teaching_language, pk_course_detail.faculty,
			 pk_course_detail.calendar_id, pk_course_detail.new_course_code,
			 pk_course_detail.new_code`).
		Where("pk_course_detail.audience = ?", AudienceUndergraduate).
		Where("("+effectiveCourseCodeSQL+" = ? OR pk_course_detail.course_code = ?)", code, code).
		Order("pk_course_detail.calendar_id DESC, pk_course_detail.id ASC").
		Limit(1).
		Scan(&row).Error
	if err != nil {
		return row, err
	}
	if row.Id == 0 {
		return row, gorm.ErrRecordNotFound
	}
	return row, nil
}

// ListClassCodesByCourseCode 返回某课程的教学班课号
// （P13 教学班级课评摘要匹配 offering.class_code 用；按学期新旧、id 排序）。
// calendarId > 0 时只返回该学期：跨学期班号复用（同一 code 出现在多个 calendar）时，
// 若不限定学期会把历史学期的班级也查出来，offering 匹配随之串学期。
func ListClassCodesByCourseCode(courseCode string, calendarId uint64) ([]string, error) {
	code := trimSpace(courseCode)
	if code == "" {
		return []string{}, nil
	}
	b := courseDetailBuilder().
		Where("pk_course_detail.audience = ?", AudienceOfID(calendarId)).
		Where("("+effectiveCourseCodeSQL+" = ? OR pk_course_detail.course_code = ?)", code, code).
		Where(effectiveClassCodeSQL + " <> ''")
	if calendarId > 0 {
		b = b.Where("pk_course_detail.calendar_id = ?", calendarId)
	}
	var codes []string
	err := b.Order("pk_course_detail.calendar_id DESC, pk_course_detail.id ASC").
		Pluck(effectiveClassCodeSQL, &codes).Error
	if err != nil {
		return nil, err
	}
	return codes, nil
}

// CourseSearchQuery P9 course-search 过滤条件。
type CourseSearchQuery struct {
	CalendarId  int
	CourseName  string
	CourseCode  string
	TeacherCode string
	TeacherName string
	Campus      string
	Faculty     string
	SizeLimit   int
}

// searchCourseFilter 应用 P9 高级检索过滤条件，返回带过滤的查询（JOIN 教师行会重复，只用于过滤/DISTINCT）。
func searchCourseFilter(q CourseSearchQuery) *gorm.DB {
	b := courseDetailBuilder().
		Joins("LEFT JOIN pk_faculty f ON f.audience = pk_course_detail.audience AND f.faculty = pk_course_detail.faculty").
		Joins(facultyFallbackJoin).
		Joins("LEFT JOIN pk_campus ca ON ca.audience = pk_course_detail.audience AND ca.campus = pk_course_detail.campus").
		Joins(campusFallbackJoin).
		Joins("LEFT JOIN pk_course_nature_by_calendar n ON n.audience = pk_course_detail.audience AND n.course_label_id = pk_course_detail.course_label_id AND n.calendar_id = pk_course_detail.calendar_id").
		Joins("LEFT JOIN pk_teacher ON pk_teacher.audience = pk_course_detail.audience AND pk_teacher.teaching_class_id = pk_course_detail.id").
		Where("pk_course_detail.audience = ?", AudienceOfID(uint64(q.CalendarId))).
		Where("pk_course_detail.calendar_id = ?", uint64(q.CalendarId))
	if q.CourseName != "" {
		b = b.Where("pk_course_detail.course_name LIKE ?", "%"+q.CourseName+"%")
	}
	if q.CourseCode != "" {
		b = b.Where("("+effectiveCourseCodeSQL+" = ? OR "+effectiveClassCodeSQL+" = ? OR pk_course_detail.course_code = ? OR pk_course_detail.code = ?)",
			q.CourseCode, q.CourseCode, q.CourseCode, q.CourseCode)
	}
	if q.Campus != "" {
		b = b.Where("(pk_course_detail.campus = ? OR "+campusI18nSQL+" = ?)", q.Campus, q.Campus)
	}
	if q.Faculty != "" {
		b = b.Where("(pk_course_detail.faculty = ? OR "+facultyI18nSQL+" = ?)", q.Faculty, q.Faculty)
	}
	if q.TeacherCode != "" {
		b = b.Where("pk_teacher.teacher_code = ?", q.TeacherCode)
	}
	if q.TeacherName != "" {
		b = b.Where("pk_teacher.teacher_name = ?", q.TeacherName)
	}
	return b
}

// SearchCourseCodes 返回满足过滤的 DISTINCT course_code（LIMIT 先于聚合，保证最多返回 sizeLimit 个课程）。
func SearchCourseCodes(q CourseSearchQuery) ([]string, error) {
	if q.SizeLimit <= 0 {
		q.SizeLimit = 100
	}
	var rows []struct {
		CourseCode string
	}
	err := searchCourseFilter(q).
		Select("DISTINCT " + effectiveCourseCodeSQL + " AS course_code").
		Where(effectiveCourseCodeSQL + " <> ''").
		Order(effectiveCourseCodeSQL + " ASC").
		Limit(q.SizeLimit).
		Scan(&rows).Error
	if err != nil {
		return nil, err
	}
	codes := make([]string, 0, len(rows))
	for _, row := range rows {
		codes = append(codes, row.CourseCode)
	}
	return codes, nil
}

// SearchCourseRows 高级检索（P9）：先取 DISTINCT 课程码（LIMIT 100），再按这些码查明细，
// 返回明细行供 Go 侧按 courseCode 聚合（避免 JOIN 教师产生多行撑爆 LIMIT）。
func SearchCourseRows(q CourseSearchQuery) ([]CourseAggRow, error) {
	codes, err := SearchCourseCodes(q)
	if err != nil {
		return nil, err
	}
	if len(codes) == 0 {
		return nil, nil
	}
	rows, err := ListAllCourseDetailRowsByCodes(q.CalendarId, codes)
	if err != nil {
		return nil, err
	}
	agg := make([]CourseAggRow, 0, len(rows))
	for _, r := range rows {
		agg = append(agg, CourseAggRow{
			CourseCode:      r.CourseCode,
			CourseName:      r.CourseName,
			Credit:          r.Credit,
			FacultyI18n:     r.FacultyI18n,
			CourseLabelName: r.CourseLabelName,
			CampusI18n:      r.CampusI18n,
		})
	}
	return agg, nil
}

// ElectiveSearchQuery defines DB-level elective filtering and stable pagination.
type ElectiveSearchQuery struct {
	CalendarId     int
	Query          string
	Campus         string
	Faculty        string
	TypeIDs        []int
	ElectiveLabels []string
	Day            int
	SlotSections   []int
	LikePatterns   []string
	AuxiliaryReady bool
	Limit          int
	Offset         int
}

// ElectiveSearchPage holds the exact total matching elective course codes and
// the hydrated aggregate rows for the requested page.
type ElectiveSearchPage struct {
	Total int
	Codes []string
	Rows  []CourseAggRow
}

// SearchElectiveCoursePage filters electives strictly by TypeIDs (when set) or
// ElectiveLabels, supports combining time-slot and keyword filters in one query,
// and paginates stably over DISTINCT effective course codes with no 100-code cap.
func SearchElectiveCoursePage(q ElectiveSearchQuery) (ElectiveSearchPage, error) {
	if q.Limit <= 0 {
		q.Limit = 20
	}
	if q.Offset < 0 {
		q.Offset = 0
	}
	scopedCal := ScopeID(AudienceUndergraduate, uint64(q.CalendarId))

	buildBase := func() *gorm.DB {
		b := courseDetailBuilder().
			Joins("LEFT JOIN pk_faculty f ON f.audience = pk_course_detail.audience AND f.faculty = pk_course_detail.faculty").
			Joins("LEFT JOIN pk_campus ca ON ca.audience = pk_course_detail.audience AND ca.campus = pk_course_detail.campus").
			Joins("LEFT JOIN pk_course_nature_by_calendar n ON n.audience = pk_course_detail.audience AND n.course_label_id = pk_course_detail.course_label_id AND n.calendar_id = pk_course_detail.calendar_id").
			Joins("LEFT JOIN pk_teacher ON pk_teacher.audience = pk_course_detail.audience AND pk_teacher.teaching_class_id = pk_course_detail.id").
			Where("pk_course_detail.audience = ?", AudienceUndergraduate).
			Where("pk_course_detail.calendar_id = ?", scopedCal).
			Where(effectiveCourseCodeSQL + " <> ''")

		if len(q.TypeIDs) > 0 {
			b = b.Where("pk_course_detail.course_label_id IN ?", q.TypeIDs)
		} else if len(q.ElectiveLabels) > 0 {
			b = b.Where("n.course_label_name IN ?", q.ElectiveLabels)
		}
		if q.Campus != "" {
			b = b.Where("(pk_course_detail.campus = ? OR LOWER(ca.campus_i18n) LIKE LOWER(?))", q.Campus, "%"+q.Campus+"%")
		}
		if q.Faculty != "" {
			b = b.Where("(pk_course_detail.faculty = ? OR LOWER(f.faculty_i18n) LIKE LOWER(?))", q.Faculty, "%"+q.Faculty+"%")
		}
		if q.Query != "" {
			pat := "%" + q.Query + "%"
			b = b.Where(
				"(LOWER("+effectiveCourseCodeSQL+") LIKE LOWER(?) OR LOWER(pk_course_detail.course_name) LIKE LOWER(?) OR LOWER(f.faculty_i18n) LIKE LOWER(?) OR LOWER(pk_teacher.teacher_name) LIKE LOWER(?))",
				pat, pat, pat, pat,
			)
		}
		if q.Day >= 1 && q.Day <= 7 && len(q.SlotSections) > 0 {
			if q.AuxiliaryReady {
				b = b.Where(
					"EXISTS (SELECT 1 FROM pk_teacher_timeslot ts WHERE ts.audience = pk_course_detail.audience AND ts.teaching_class_id = pk_course_detail.id AND ts.calendar_id = ? AND ts.occupy_day = ? AND ts.occupy_section IN ?)",
					scopedCal, q.Day, q.SlotSections,
				)
			} else if len(q.LikePatterns) > 0 {
				var orConds *gorm.DB
				for i, pat := range q.LikePatterns {
					if i == 0 {
						orConds = b.Session(&gorm.Session{NewDB: true}).Where("pk_teacher.arrange_info_text LIKE ?", pat)
					} else {
						orConds = orConds.Or("pk_teacher.arrange_info_text LIKE ?", pat)
					}
				}
				b = b.Where(orConds)
			}
		}
		return b
	}

	var total int64
	if err := buildBase().
		Select("COUNT(DISTINCT " + effectiveCourseCodeSQL + ")").
		Scan(&total).Error; err != nil {
		return ElectiveSearchPage{}, err
	}
	if total == 0 || int64(q.Offset) >= total {
		return ElectiveSearchPage{Total: int(total)}, nil
	}

	var codeRows []struct {
		CourseCode string
	}
	if err := buildBase().
		Select("DISTINCT " + effectiveCourseCodeSQL + " AS course_code").
		Order(effectiveCourseCodeSQL + " ASC").
		Limit(q.Limit).
		Offset(q.Offset).
		Scan(&codeRows).Error; err != nil {
		return ElectiveSearchPage{}, err
	}
	codes := make([]string, 0, len(codeRows))
	for _, r := range codeRows {
		codes = append(codes, r.CourseCode)
	}
	if len(codes) == 0 {
		return ElectiveSearchPage{Total: int(total)}, nil
	}
	detailRows, err := ListAllCourseDetailRowsByCodes(q.CalendarId, codes)
	if err != nil {
		return ElectiveSearchPage{}, err
	}
	agg := make([]CourseAggRow, 0, len(detailRows))
	for _, r := range detailRows {
		agg = append(agg, CourseAggRow{
			CourseCode:      r.CourseCode,
			CourseName:      r.CourseName,
			Credit:          r.Credit,
			FacultyI18n:     r.FacultyI18n,
			CourseLabelName: r.CourseLabelName,
			CampusI18n:      r.CampusI18n,
		})
	}
	return ElectiveSearchPage{
		Total: int(total),
		Codes: codes,
		Rows:  agg,
	}, nil
}

func trimSpace(v string) string {
	start := 0
	for start < len(v) && (v[start] == ' ' || v[start] == '\t' || v[start] == '\n' || v[start] == '\r') {
		start++
	}
	end := len(v)
	for end > start && (v[end-1] == ' ' || v[end-1] == '\t' || v[end-1] == '\n' || v[end-1] == '\r') {
		end--
	}
	return v[start:end]
}

func chunkString(arr []string, size int) [][]string {
	var out [][]string
	for i := 0; i < len(arr); i += size {
		end := i + size
		if end > len(arr) {
			end = len(arr)
		}
		out = append(out, arr[i:end])
	}
	return out
}
