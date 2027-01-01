package pk

import "gorm.io/gorm"

// StageCatalogTx exports a complete term to a transaction-local relation.
// It exposes only teaching facts. Personal schedules never enter the index.
func StageCatalogTx(tx *gorm.DB, audience Audience, calendar uint64) error {
	if err := tx.Exec("DROP TABLE IF EXISTS pg_temp.academy_input").Error; err != nil {
		return err
	}
	return tx.Exec(`CREATE TEMP TABLE academy_input ON COMMIT DROP AS
    WITH staff AS (
        SELECT teaching_class_id, jsonb_agg(jsonb_build_object(
            'code',btrim(teacher_code),'name',btrim(teacher_name),
            'arrange',coalesce(arrange_info_text,'')) ORDER BY teacher_code,teacher_name,id) roster
        FROM pk_teacher WHERE audience=? AND deleted_at IS NULL GROUP BY teaching_class_id
    ), majors AS (
        SELECT mc.course_id,jsonb_agg(m.name ORDER BY m.name) AS restrictions
        FROM pk_major_course mc JOIN pk_major m ON m.id=mc.major_id AND m.audience=mc.audience
        WHERE mc.audience=? AND m.deleted_at IS NULL GROUP BY mc.course_id
    )
    SELECT d.audience, c.external_id calendar_id, d.external_id,d.id teaching_class_id,
           btrim(d.course_name) title, d.credit, round(d.credit::numeric*10)::integer credit_x10,
           CASE WHEN d.credit IS NULL THEN 'unknown:'||c.external_id||':'||d.external_id ELSE '' END discriminator,
           d.course_code raw_code,d.new_course_code new_code,d.code class_code,d.new_code display_code,
           coalesce(staff.roster,'[]') roster,
           jsonb_build_object('term',c.calendar_id_i18n,'campus',d.campus,'faculty',d.faculty,
             'assessment',d.assessment_mode,'language',d.teaching_language,'hours',d.period,
             'weeklyHours',d.week_hour,'startWeek',d.start_week,'endWeek',d.end_week,
             'capacity',d.number,'enrolled',d.elc_number,'majors',coalesce(majors.restrictions,'[]'),
             'arrange',d.raw_arrangement,'name',d.name,'label',d.course_label_id,'roster',coalesce(staff.roster,'[]'),
             'campusName',coalesce(campus.campus_i18n,d.campus),
             'facultyName',coalesce(f.faculty_i18n,d.faculty),
             'assessmentName',coalesce(a.assessment_mode_i18n,d.assessment_mode),
             'languageName',coalesce(l.teaching_language_i18n,d.teaching_language)) details
    FROM pk_course_detail d JOIN pk_calendar c ON c.audience=d.audience AND c.calendar_id=d.calendar_id
    LEFT JOIN staff ON staff.teaching_class_id=d.id LEFT JOIN majors ON majors.course_id=d.id
    LEFT JOIN pk_campus campus ON campus.audience=d.audience AND campus.campus=d.campus AND campus.deleted_at IS NULL
    LEFT JOIN pk_faculty f ON f.audience=d.audience AND f.faculty=d.faculty AND f.deleted_at IS NULL
    LEFT JOIN pk_assessment a ON a.audience=d.audience AND a.assessment_mode=d.assessment_mode AND a.deleted_at IS NULL
    LEFT JOIN pk_language l ON l.audience=d.audience AND l.teaching_language=d.teaching_language AND l.deleted_at IS NULL
    WHERE d.audience=? AND c.external_id=? AND d.deleted_at IS NULL AND c.deleted_at IS NULL`,
		audience, audience, audience, calendar).Error
}

// CatalogTerms lists scopes that have an actual published schedule.
func CatalogTerms(tx *gorm.DB) ([]CalendarEntity, error) {
	var terms []CalendarEntity
	err := tx.Where("calendar_id IN (SELECT DISTINCT calendar_id FROM pk_course_detail WHERE deleted_at IS NULL)").Order("calendar_id").Find(&terms).Error
	return terms, err
}
