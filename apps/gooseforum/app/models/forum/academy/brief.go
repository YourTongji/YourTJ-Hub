package academy

import (
	"encoding/json"
	"strings"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/course"
	"gorm.io/gorm"
)

// Brief aggregates one exact instructor or the entire team across course
// numbers. The class totals are independent and never receive unplaced history.
type Brief struct {
	CardID, OfferingID      uint64
	Code, Title, ClassCode  string
	Count, SectionCount     int
	Average, SectionAverage *float64
	Teachers                []string                  `gorm:"-"`
	Distribution            course.RatingDistribution `gorm:"-"`
}

// ClassBrief returns known=true for withdrawn or hidden sections. Such
// sections must not fall through to a different offering with a similar code.
func ClassBrief(db *gorm.DB, classID uint64) (Brief, bool, error) {
	var row struct {
		Brief
		Names, Histogram string
	}
	result := db.Raw(`WITH known AS MATERIALIZED (
   SELECT v.* FROM academy_section_version v WHERE v.teaching_class_id=?
 ), current_class AS (
  SELECT v.*, o.course_id card_id,o.id offering_id,c.primary_code,
         roster.ids,roster.names
  FROM known v
  JOIN academy_batch b ON b.id=v.batch_id AND b.active
  JOIN academy_course a ON a.id=v.course_id AND NOT a.hidden
  JOIN academy_section s ON s.id=v.section_id AND NOT s.hidden
  JOIN course_offering o ON o.teaching_class_id=v.teaching_class_id AND o.status=0 AND o.deleted_at IS NULL
  JOIN course c ON c.id=o.course_id AND c.status=0 AND c.deleted_at IS NULL
  CROSS JOIN LATERAL (
     SELECT array_agg(teacher_id ORDER BY teacher_id) ids,
            string_agg(source_name,chr(31) ORDER BY teacher_id) names
     FROM academy_section_teacher WHERE (batch_id,section_id)=(v.batch_id,v.section_id)
  ) roster
 )
 SELECT k.card_id,k.offering_id,k.primary_code code,k.title,k.class_code,k.names,
   scores.count,scores.average,scores.histogram,scores.section_count,scores.section_average
 FROM (SELECT 1 WHERE EXISTS(SELECT FROM known)) x LEFT JOIN current_class k ON true
 LEFT JOIN LATERAL (
    SELECT count(*) FILTER(WHERE matches) AS count,avg(rating) FILTER(WHERE matches AND rating>0) AS average,
     jsonb_build_array(count(*) FILTER(WHERE matches AND rating=1),count(*) FILTER(WHERE matches AND rating=2),
       count(*) FILTER(WHERE matches AND rating=3),count(*) FILTER(WHERE matches AND rating=4),
       count(*) FILTER(WHERE matches AND rating=5))::text histogram,
     count(*) FILTER(WHERE section_id=k.section_id) section_count,
     avg(rating) FILTER(WHERE section_id=k.section_id AND rating>0) section_average
    FROM (
     SELECT section_id,rating,CASE WHEN cardinality(k.ids)=1 THEN scope='teacher' AND teacher_id=k.ids[1]
           ELSE scope='team' AND team=k.ids END matches
     FROM academy_visible_review WHERE course_id=k.course_id AND scope<>'reference'
    ) ratings
 ) scores ON true`, classID).Scan(&row)
	if result.Error != nil || result.RowsAffected == 0 {
		return Brief{}, false, result.Error
	}
	if row.Names != "" {
		row.Teachers = strings.Split(row.Names, "\x1f")
	} else {
		row.Teachers = []string{}
	}
	if err := json.Unmarshal([]byte(row.Histogram), &row.Distribution); err != nil {
		return Brief{}, true, err
	}
	return row.Brief, true, nil
}
