package academy

import (
	"database/sql"
	"errors"
	"fmt"
	"strconv"
	"strings"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/course"
	"gorm.io/gorm"
)

// CatalogRows never contains review text, staff numbers or viewer data.
type Card struct {
	ID                                          uint64
	Name, Code, Aliases, Staff, Terms, Campuses string
}
type CatalogRows struct {
	Cards    []Card
	Version  uint64
	Full     bool
	Sections []ClassRow
	History  []HistoryRow
	Scores   []ScoreRow
	Edges    []Edge
	Changed  []uint64
}
type ClassRow struct {
	CourseID, SectionID, BatchID, CalendarID, TeachingClassID, OfferingID, CardID uint64
	Title, Audience, RawCode, NewCode, ClassCode, DisplayCode                     string
	CreditX10                                                                     *int
	Campus, Faculty, Assessment, Language, Term, Schedule, Members                string
}
type HistoryRow struct {
	CourseID, TeacherID, CardID    uint64
	Audience, Title, Teacher, Code string
	CreditX10                      *int
}
type Edge struct{ Source, Destination uint64 }
type ScoreRow struct {
	CourseID, TeacherID         uint64
	Scope, Team                 string
	Reviews, Ratings, RatingSum int
}

func Revision(db *gorm.DB) (uint64, error) {
	var row struct{ Version uint64 }
	err := db.Table("academy_revision").Where("singleton").Take(&row).Error
	return row.Version, err
}

const cardRows = `WITH offering AS (
 SELECT o.course_id, string_agg(DISTINCT i.name,chr(31)) staff, string_agg(DISTINCT o.campus,chr(31)) campuses,
 string_agg(DISTINCT t.code,chr(31)) terms
 FROM course_offering o
 LEFT JOIN course_offering_instructor oi ON oi.offering_id=o.id
 LEFT JOIN course_instructor i ON i.id=oi.instructor_id AND i.deleted_at IS NULL AND i.status=0
 LEFT JOIN course_term t ON t.id=o.term_id AND t.deleted_at IS NULL AND t.status=0
 WHERE o.deleted_at IS NULL AND o.status=0 GROUP BY o.course_id
), aliases AS (
 SELECT course_id, string_agg(value,chr(31) ORDER BY id) aliases FROM course_alias
 WHERE deleted_at IS NULL GROUP BY course_id
)
SELECT c.id,c.name,c.primary_code code,a.aliases,
 concat_ws(chr(31),i.name,o.staff) staff,o.terms,o.campuses
 FROM course c LEFT JOIN offering o ON c.id=o.course_id LEFT JOIN aliases a ON c.id=a.course_id
 LEFT JOIN course_instructor i ON i.id=c.teacher_id AND i.deleted_at IS NULL AND i.status=0
 WHERE c.status=0 AND c.deleted_at IS NULL ORDER BY c.id`

const classRows = `WITH roster AS (
 SELECT t.batch_id,t.section_id,json_agg(json_build_object('id',t.teacher_id,'name',t.source_name)
    ORDER BY t.teacher_id)::text members
 FROM academy_section_teacher t JOIN academy_batch b ON b.id=t.batch_id AND b.active GROUP BY 1,2
)
SELECT v.course_id,v.section_id,v.batch_id,v.calendar_id,v.teaching_class_id,
       coalesce(o.id,0) offering_id,coalesce(o.course_id,0) card_id,
       c.title,c.audience,c.credit_x10,v.raw_code,v.new_code,v.class_code,v.display_code,
       v.details->>'campusName' campus,v.details->>'facultyName' faculty,
       v.details->>'languageName' language,v.details->>'assessmentName' assessment,
       v.details->>'term' term,
       coalesce(nullif(v.details->>'arrange',''),
       (SELECT string_agg(DISTINCT item->>'arrange',E'\n') FROM jsonb_array_elements(v.details->'roster') item),'') AS schedule,
       coalesce(r.members,'[]') members
FROM academy_section_version v
JOIN academy_batch b ON b.id=v.batch_id AND b.active
JOIN academy_section s ON s.id=v.section_id AND NOT s.hidden
JOIN academy_course c ON c.id=v.course_id AND NOT c.hidden
LEFT JOIN roster r USING(batch_id,section_id)
LEFT JOIN course_offering o ON o.teaching_class_id=v.teaching_class_id
LEFT JOIN course old ON old.id=o.course_id
WHERE o.id IS NULL OR (o.deleted_at IS NULL AND o.status=0 AND old.status=0 AND old.deleted_at IS NULL)
ORDER BY v.calendar_id DESC,v.section_id`

const historyRows = `WITH history AS (
  SELECT DISTINCT course_id,teacher_id FROM academy_history_teacher
  UNION SELECT DISTINCT course_id,teacher_id FROM academy_visible_review
)
SELECT h.course_id,h.teacher_id,t.display_name teacher,a.audience,a.title,a.credit_x10,
    c.id card_id,c.primary_code code FROM history h
JOIN academy_course a ON a.id=h.course_id AND NOT a.hidden
LEFT JOIN academy_teacher t ON t.id=h.teacher_id
LEFT JOIN academy_course_binding b ON b.course_id=h.course_id
LEFT JOIN course c ON c.id=b.card_id AND c.status=0 AND c.deleted_at IS NULL
WHERE EXISTS (SELECT 1 FROM academy_visible_review v WHERE v.course_id=h.course_id)`

const edges = `SELECT DISTINCT a.course_id AS source,b.course_id AS destination
 FROM course_relations r
 JOIN academy_course_binding a ON a.card_id=r.from_course_id
 JOIN academy_course_binding b ON b.card_id=r.to_course_id
 JOIN course c ON c.id=a.card_id AND c.status=0 AND c.deleted_at IS NULL
 JOIN course d ON d.id=b.card_id AND d.status=0 AND d.deleted_at IS NULL
 WHERE r.status='approved' AND r.manual AND r.relation_type='RELATED' AND r.deleted_at IS NULL
 AND a.course_id<>b.course_id`

// Snapshot reads the revision watermark and the matching rows in one snapshot.
// A gap or catalog edit requires a full rebuild. Small edits read only changed
// groups, including the case where all scores in a group have disappeared.
func Snapshot(db *gorm.DB, previous uint64) (out CatalogRows, err error) {
	err = db.Transaction(func(tx *gorm.DB) error {
		version, err := Revision(tx)
		if err != nil {
			return err
		}
		out.Version = version
		out.Full = previous == 0 || version < previous || version-previous > 256
		if !out.Full {
			var entries []struct {
				Version uint64
				IDs     string
			}
			if err = tx.Raw("SELECT version,array_to_string(course_ids,',') ids FROM academy_change WHERE version>? ORDER BY version", previous).Scan(&entries).Error; err != nil {
				return err
			}
			out.Full = uint64(len(entries)) != version-previous
			for _, entry := range entries {
				if entry.IDs == "" {
					out.Full = true
					break
				}
				for _, v := range strings.Split(entry.IDs, ",") {
					id, err := strconv.ParseUint(v, 10, 64)
					if err != nil {
						return err
					}
					out.Changed = append(out.Changed, id)
				}
			}
		}
		if out.Full {
			if err = tx.Raw(cardRows).Scan(&out.Cards).Error; err != nil {
				return err
			}
			if err = tx.Raw(classRows).Scan(&out.Sections).Error; err != nil {
				return err
			}
			if err = tx.Raw(historyRows).Scan(&out.History).Error; err != nil {
				return err
			}
			if err = tx.Raw(edges).Scan(&out.Edges).Error; err != nil {
				return err
			}
		}
		q := tx.Table("academy_stats").Select("course_id,teacher_id,scope,array_to_string(team,',') team,reviews,ratings,rating_sum")
		if !out.Full {
			q = q.Where("course_id IN ?", out.Changed)
		}
		return q.Find(&out.Scores).Error
	}, &sql.TxOptions{Isolation: sql.LevelRepeatableRead, ReadOnly: true})
	return
}

var ErrChanged = errors.New("academy roster or revision changed")

type Selection struct {
	SectionID uint64 `json:"sectionId"`
	BatchID   uint64 `json:"batchId"`
	TeacherID uint64 `json:"teacherId,omitempty"`
	Scope     string `json:"scope"`
}

// Lock the scope before touching compatibility rows or the revision singleton,
// in the same order as publication and rollback.
func lockTarget(tx *gorm.DB, offeringID uint64, sel Selection) (uint64, error) {
	if err := tx.Exec(`SELECT pg_advisory_xact_lock_shared(hashtextextended('academy/'||audience||'/'||calendar_id::text,0)) FROM academy_section WHERE id=?`, sel.SectionID).Error; err != nil {
		return 0, err
	}
	var row struct {
		CourseID uint64
		Count    int
		Member   bool
	}
	err := tx.Raw(`SELECT v.course_id,(SELECT count(*) FROM academy_section_teacher t WHERE t.batch_id=v.batch_id AND t.section_id=v.section_id) AS count,
 EXISTS(SELECT 1 FROM academy_section_teacher t WHERE t.batch_id=v.batch_id AND t.section_id=v.section_id AND t.teacher_id=?) member
 FROM academy_section_version v
 JOIN academy_section s ON s.id=v.section_id AND NOT s.hidden
 JOIN academy_course a ON a.id=v.course_id AND NOT a.hidden
 JOIN academy_batch b ON b.id=v.batch_id AND b.active
 JOIN course_offering o ON o.teaching_class_id=v.teaching_class_id AND o.status=0 AND o.deleted_at IS NULL
 JOIN course c ON c.id=o.course_id AND c.status=0 AND c.deleted_at IS NULL
 WHERE v.section_id=? AND v.batch_id=? AND o.id=? FOR SHARE OF s,a,b,o,c`, sel.TeacherID, sel.SectionID, sel.BatchID, offeringID).Scan(&row).Error
	if err != nil {
		return 0, err
	}
	if row.CourseID == 0 || (sel.Scope == "teacher" && !row.Member) || (sel.Scope == "team" && row.Count < 2) || (sel.Scope != "teacher" && sel.TeacherID != 0) || (sel.Scope != "teacher" && sel.Scope != "team" && sel.Scope != "course") {
		return 0, ErrChanged
	}
	return row.CourseID, nil
}

// PrepareSelectionTx passes the validated choice to the trigger for this
// transaction only. Automatic and explicit writes each project exactly once.
func PrepareSelectionTx(tx *gorm.DB, offeringID uint64, sel Selection) error {
	if _, err := lockTarget(tx, offeringID, sel); err != nil {
		return err
	}
	return tx.Exec(`SELECT set_config('yourtj.academy_selection',jsonb_build_object(
 'offering',?::bigint,'section',?::bigint,'batch',?::bigint,'scope',?::text,'teacher',?::bigint)::text,true)`,
		offeringID, sel.SectionID, sel.BatchID, sel.Scope, sel.TeacherID).Error
}

func SelectTargetTx(tx *gorm.DB, reviewID, offeringID uint64, sel Selection) error {
	courseID, err := lockTarget(tx, offeringID, sel)
	if err != nil {
		return err
	}
	result := tx.Exec(`UPDATE academy_review_target SET scope=?,course_id=?,teacher_id=nullif(?::bigint,0),section_id=?,batch_id=?,
 team=CASE WHEN ?='team' THEN ARRAY(SELECT teacher_id FROM academy_section_teacher WHERE section_id=? AND batch_id=? ORDER BY teacher_id) END,
 reason='author_selection' WHERE review_id=? AND NOT manual`,
		sel.Scope, courseID, sel.TeacherID, sel.SectionID, sel.BatchID, sel.Scope, sel.SectionID, sel.BatchID, reviewID)
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected != 1 {
		return ErrChanged
	}
	return nil
}

type Filter struct {
	CourseID, TeacherID, SectionID, BatchID uint64
	Scope                                   string
	Before                                  *course.ReviewEntity
	Limit                                   int
}

// Reviews applies moderation and scope before touching the review bodies.
func Reviews(db *gorm.DB, f Filter) (rows []course.ReviewEntity, total int64, err error) {
	err = db.Transaction(func(tx *gorm.DB) error {
		q := tx.Table("academy_visible_review AS v").Where("v.course_id=?", f.CourseID)
		switch f.Scope {
		case "teacher":
			q = q.Where("v.scope='teacher' AND v.teacher_id=?", f.TeacherID)
		case "team":
			q = q.Where(`v.scope='team' AND v.team=ARRAY(SELECT teacher_id FROM academy_section_teacher
     WHERE batch_id=? AND section_id=? ORDER BY teacher_id)`, f.BatchID, f.SectionID)
		case "section":
			q = q.Where("v.section_id=? AND v.scope<>'reference'", f.SectionID)
		case "course", "reference":
			q = q.Where("v.scope=?", f.Scope)
		case "", "all":
			q = q.Where("v.scope<>'reference'")
		default:
			return fmt.Errorf("invalid review scope")
		}
		if err := q.Session(&gorm.Session{}).Count(&total).Error; err != nil {
			return err
		}
		if f.Before != nil {
			q = q.Where("(v.created_at,v.review_id)<(?,?)", f.Before.CreatedAt, f.Before.Id)
		}
		return q.Joins("JOIN course_review r ON r.id=v.review_id").Select("r.*").Order("v.created_at DESC,v.review_id DESC").Limit(f.Limit).Scan(&rows).Error
	}, &sql.TxOptions{Isolation: sql.LevelRepeatableRead, ReadOnly: true})
	return
}
