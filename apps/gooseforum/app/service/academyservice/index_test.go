package academyservice

import (
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"sync"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/pgtest"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/course"
	"gorm.io/gorm"
)

func newCatalog(t *testing.T) *gorm.DB {
	t.Helper()
	db, err := gorm.Open(pgtest.Dialector(t))
	if err != nil {
		t.Fatal(err)
	}
	if err = db.AutoMigrate(&course.Entity{}, &course.OfferingEntity{}, &course.RelationEntity{}, &course.InstructorEntity{}, &course.OfferingInstructorEntity{}, &course.TermEntity{}, &course.AliasEntity{}, &course.ReviewEntity{}); err != nil {
		t.Fatal(err)
	}
	if err = academy.Install(db); err != nil {
		t.Fatal(err)
	}
	execSQL(t, db, `INSERT INTO course(id,primary_code) VALUES(1,'OLD');
 INSERT INTO course_offering(id,course_id,teaching_class_id) VALUES(1,1,11),(2,1,12),(3,1,13);
 INSERT INTO academy_course(id,title,credit_x10,audience) VALUES(1,'编程',30,'undergraduate');
 INSERT INTO academy_teacher(id,issuer,display_name,staff_code) VALUES(1,'test','李明','ABC1234'),(2,'test','陈雪','ZYX9876');
 INSERT INTO academy_batch(id,audience,calendar_id,source,fingerprint,parser_version,rule_version,page_count,row_count,active,sealed_at)
 VALUES(1,'undergraduate',12,'test','a',1,1,1,3,true,now());
 INSERT INTO academy_section(id,audience,calendar_id,external_id) VALUES(1,'undergraduate',12,11),(2,'undergraduate',12,12),(3,'undergraduate',12,13);
 INSERT INTO academy_section_version(batch_id,section_id,audience,calendar_id,course_id,teaching_class_id,raw_code,new_code,class_code,display_code,title,credit_x10,details)
 SELECT 1,id,'undergraduate',12,1,external_id,'001','NEW','00'||id,'A'||id,'编程',30,jsonb_build_object('campusName',CASE WHEN id=1 THEN '东' ELSE '西' END,'arrange','李明(ABC1234)')
 FROM academy_section;
 INSERT INTO academy_section_teacher VALUES(1,1,1,'李明'),(1,2,2,'陈雪'),(1,3,1,'李明'),(1,3,2,'陈雪');
 SELECT academy_refresh('{}')`)
	return db
}
func execSQL(t *testing.T, db *gorm.DB, q string) {
	t.Helper()
	if err := db.Exec(q).Error; err != nil {
		t.Fatal(err)
	}
}
func TestSearchRequiresOneSection(t *testing.T) {
	db := newCatalog(t)
	var idx Index
	for _, word := range []string{"编程李明", "李明 编程", "001", "ＮＥＷ", "liming", "lm", "A1"} {
		page, err := idx.Search(t.Context(), db, Query{CourseID: 1, Keyword: word, Campus: "东"})
		b, marshalErr := json.Marshal(page)
		if marshalErr != nil {
			t.Fatal(marshalErr)
		}
		if err != nil || page.Total != 1 || len(page.Items[0].Options) != 1 || strings.Contains(string(b), "ABC1234") {
			t.Fatalf("unexpected %q %s %v", word, b, err)
		}
	}
	page, err := idx.Search(t.Context(), db, Query{Keyword: "陈雪", Campus: "东"})
	if err != nil || page.Total != 0 {
		t.Fatalf("mixed sections: %+v %v", page, err)
	}
}
func TestReviewVisibilityAcrossReplicas(t *testing.T) {
	db := newCatalog(t)
	var a, b Index
	for _, idx := range []*Index{&a, &b} {
		if err := idx.Rebuild(t.Context(), db); err != nil {
			t.Fatal(err)
		}
	}
	initial := a.Version()
	check := func(expected Stats) {
		t.Helper()
		for _, idx := range []*Index{&a, &b} {
			p, err := idx.Search(t.Context(), db, Query{CourseID: 1})
			if err != nil || p.Total != 1 || p.Items[0].Stats != expected {
				t.Fatalf("expected %+v, got %+v %v", expected, p, err)
			}
		}
	}
	execSQL(t, db, "INSERT INTO course_review(id,offering_id,rating) VALUES(1,1,5),(2,3,4)")
	check(Stats{2, 2, 9})
	if a.Builds() != 1 || b.Builds() != 1 {
		t.Fatal("rebuilt instead of catching up")
	}
	if _, err := b.Search(t.Context(), db, Query{Version: initial}); !errors.Is(err, academy.ErrChanged) {
		t.Fatal(err)
	}
	if err := academy.SelectTargetTx(db, 1, 1, academy.Selection{Scope: "teacher", TeacherID: 2, BatchID: 1, SectionID: 1}); !errors.Is(err, academy.ErrChanged) {
		t.Fatal("accepted foreign teacher", err)
	}
	if err := academy.SelectTargetTx(db, 2, 3, academy.Selection{Scope: "teacher", TeacherID: 1, BatchID: 1, SectionID: 3}); err != nil {
		t.Fatal(err)
	}
	rows, n, err := academy.Reviews(db, academy.Filter{Scope: "teacher", TeacherID: 1, CourseID: 1, Limit: 10})
	if err != nil || n != 2 || len(rows) != 2 {
		t.Fatal(n, len(rows), err)
	}
	execSQL(t, db, "UPDATE course_review SET status=1 WHERE id=1; UPDATE course_review SET rating=1 WHERE id=2")
	check(Stats{1, 1, 1})
	execSQL(t, db, "DELETE FROM course_review WHERE id=2")
	check(Stats{})
	execSQL(t, db, "UPDATE course_review SET status=0 WHERE id=1;DELETE FROM academy_change")
	check(Stats{1, 1, 5})
	if a.Builds() != 2 {
		t.Fatal("missing history was not rebuilt")
	}
	execSQL(t, db, "UPDATE course SET status=1")
	p, err := a.Search(t.Context(), db, Query{CourseID: 1, WithHistory: true})
	if err != nil || p.Total != 0 {
		t.Fatal("hidden course", err, p)
	}
}
func TestConcurrentScores(t *testing.T) {
	db := newCatalog(t)
	var idx Index
	var wg sync.WaitGroup
	for i := range 12 {
		wg.Go(func() {
			if err := db.Exec(fmt.Sprintf("INSERT INTO course_review(id,offering_id,rating) VALUES(%d,1,4)", i+1)).Error; err != nil {
				t.Error(err)
			}
			if _, err := idx.Search(t.Context(), db, Query{}); err != nil {
				t.Error(err)
			}
		})
	}
	wg.Wait()
	p, err := idx.Search(t.Context(), db, Query{})
	if err != nil || p.Total != 1 || p.Items[0].Stats != (Stats{12, 12, 48}) {
		t.Fatal(p, err)
	}
}
