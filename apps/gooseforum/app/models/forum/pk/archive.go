package pk

import (
	"errors"
	"fmt"

	"gorm.io/gorm"
)

// Only public scheduling facts are archived. Private plans, credentials,
// fetch logs and student schedules are deliberately outside this list.
var archivedRelations = []struct{ table, column string }{
	{calendarTableName, "calendar_id"},
	{courseNatureByCalendarTableName, "calendar_id"},
	{courseDetailTableName, "calendar_id"},
	{teacherTableName, "teaching_class_id"},
	{majorCourseTableName, "course_id"},
	{teacherTimeslotTableName, "calendar_id"},
}

func InstallArchive(tx *gorm.DB) error {
	return tx.Exec(`CREATE TABLE IF NOT EXISTS pk_catalog_archive(
 batch_id bigint NOT NULL,audience text NOT NULL, calendar_id bigint NOT NULL,
 relation_name text NOT NULL, rows jsonb NOT NULL,
 PRIMARY KEY(batch_id,relation_name)
 )`).Error
}

// SaveArchiveTx captures complete, typed rows as part of the publication.
// Using a relation allowlist keeps future tables out of the replay by default.
func SaveArchiveTx(tx *gorm.DB, audience Audience, calendar, batch uint64) error {
	var found int
	if err := tx.Raw("SELECT count(*) FROM pk_catalog_archive WHERE batch_id=? AND audience=? AND calendar_id=?", batch, audience, calendar).Scan(&found).Error; err != nil {
		return err
	}
	if found == len(archivedRelations) {
		return nil
	}
	for _, r := range archivedRelations {
		args := []any{batch, audience, calendar, r.table, audience}
		filter := "x.calendar_id=?"
		if r.column != "calendar_id" {
			filter = "x." + r.column + " IN (SELECT id FROM pk_course_detail WHERE audience=? AND calendar_id=?)"
			args = append(args, audience)
		}
		stmt := `INSERT INTO pk_catalog_archive(batch_id,audience,calendar_id,relation_name,rows)
    SELECT ?::bigint,?::text,?::bigint,?::text,coalesce(jsonb_agg(to_jsonb(x)),'[]')
    FROM ` + r.table + " x WHERE x.audience=? AND " + filter + " ON CONFLICT DO NOTHING"
		if err := tx.Exec(stmt, append(args, ScopeID(audience, calendar))...).Error; err != nil {
			return fmt.Errorf("archive %s: %w", r.table, err)
		}
	}
	return nil
}

func RestoreArchiveTx(tx *gorm.DB, audience Audience, calendar, batch uint64, expected int) error {
	var found int
	if err := tx.Raw(`SELECT count(*) FROM pk_catalog_archive WHERE batch_id=? AND audience=? AND calendar_id=?`, batch, audience, calendar).Scan(&found).Error; err != nil {
		return err
	}
	if found != len(archivedRelations) {
		return errors.New("missing schedule archive")
	}
	if err := DeleteCalendarDataForAudienceTx(tx, audience, calendar); err != nil {
		return err
	}
	for _, r := range archivedRelations {
		result := tx.Exec("INSERT INTO "+r.table+" SELECT data.* FROM pk_catalog_archive a CROSS JOIN LATERAL jsonb_populate_recordset(NULL::"+r.table+",a.rows) data WHERE a.batch_id=? AND a.relation_name=? AND a.audience=? AND a.calendar_id=?", batch, r.table, audience, calendar)
		if result.Error != nil {
			return result.Error
		}
		if r.table == courseDetailTableName && result.RowsAffected != int64(expected) {
			return errors.New("incomplete archived schedule")
		}
	}
	return nil
}
