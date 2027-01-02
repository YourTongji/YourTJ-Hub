// Package academycontract exercises the production route registration with
// real triggers, authentication and visibility in its own PostgreSQL schema.
package academycontract

import (
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"os"
	"reflect"
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/courseservice"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/jwtopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/preferences"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/ratelimit"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/routes"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/migration"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/academyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/sessionservice"
	"github.com/gin-gonic/gin"
)

func TestAcademyHTTPContractPostgres(t *testing.T) {
	db := dbconnect.Connect()
	t.Cleanup(dbconnect.Close)
	if err := db.AutoMigrate(migration.SchemaModels()...); err != nil {
		t.Fatal(err)
	}
	if err := academy.Install(db); err != nil {
		t.Fatal(err)
	}
	user := users.MakeUser("privateauthor", "fixture-only", "demo@example.invalid")
	user.Activate()
	if err := db.Create(user).Error; err != nil {
		t.Fatal(err)
	}
	token, jti, err := jwtopt.CreateSessionToken(user.Id, user.TokenVersion)
	if err != nil {
		t.Fatal(err)
	}
	if err := sessionservice.Create(user.Id, jti, "contract", "127.0.0.1"); err != nil {
		t.Fatal(err)
	}
	if err := db.Exec(`SET yourtj.academy_bulk='on';
 INSERT INTO course(id,name,primary_code) VALUES (1,'编程','001');
 INSERT INTO course_offering(id,course_id,teaching_class_id) VALUES(1,1,11);
 INSERT INTO academy_teacher(id,issuer,staff_code,display_name) VALUES(1,'sample','privatecode','李明');
 INSERT INTO academy_course(id,audience,title,credit_x10) VALUES(1,'undergraduate','编程',30);
 INSERT INTO academy_section(id,audience,calendar_id,external_id) VALUES(1,'undergraduate',12,11);
 INSERT INTO academy_batch(id,audience,calendar_id,source,fingerprint,parser_version,rule_version,page_count,row_count,active,sealed_at) VALUES(1,'undergraduate',12,'test','a',1,1,1,1,true,now());
 INSERT INTO academy_section_version(batch_id,section_id,audience,calendar_id,course_id,teaching_class_id,raw_code,new_code,class_code,display_code,title,credit_x10,details)
 VALUES (1,1,'undergraduate',12,1,11,'001','','','','编程',30,'{}');
 INSERT INTO academy_section_teacher VALUES(1,1,1,'李明');
 SET yourtj.academy_bulk='off';`).Error; err != nil {
		t.Fatal(err)
	}
	router := gin.New()
	routes.RegisterByGin(router)
	call := func(path, body string, signed bool, status int) string {
		t.Helper()
		method := http.MethodGet
		if body != "" {
			method = http.MethodPost
		}
		req := httptest.NewRequest(method, "/api/"+path, strings.NewReader(body))
		req.Header.Set("Content-Type", "application/json")
		if signed {
			req.Header.Set("Authorization", "Bearer "+token)
		}
		rec := httptest.NewRecorder()
		router.ServeHTTP(rec, req)
		if path == "forum/course-reviews" && strings.Contains(body, "target") && rec.Code == 200 && rec.Header().Get("X-Academy-Version") == "" {
			t.Fatal("missing revision on write")
		}
		data := rec.Body.String()
		if rec.Code != status {
			t.Fatalf("%s status %d, expected %d: %s", path, rec.Code, status, data)
		}
		if strings.Contains(data, "privatecode") || strings.Contains(data, "privateauthor") {
			t.Fatal("private identity in public response")
		}
		return data
	}
	const input = `{"offeringId":1,"rating":4,"content":"课堂练习很实用","isAnonymous":true,"target":{"batchId":1,"sectionId":1,"scope":"teacher","teacherId":1}}`
	t.Cleanup(func() { preferences.Set("academy.enabled", true); preferences.Set("academy.scopedWrites", true) })
	preferences.Set("academy.enabled", false)
	call("forum/academy/courses", "", false, 503)
	call("forum/academy/reviews?courseId=1", "", false, 503)
	if academyservice.Default.Ready() {
		t.Fatal("disabled lookup activated the legacy search override")
	}
	if body := call("forum/course-reviews", input, true, 409); !strings.Contains(body, "review.rosterChanged") {
		t.Error("unclassified conflict", body)
	}
	preferences.Set("academy.enabled", true)
	preferences.Set("academy.scopedWrites", false)
	if body := call("forum/course-reviews", input, true, 409); !strings.Contains(body, "review.rosterChanged") {
		t.Error("unclassified conflict", body)
	}
	preferences.Set("academy.scopedWrites", true)
	ratelimit.Default().ResetAll() // Simulate a fresh client after the configuration rollback.
	call("forum/course-reviews", strings.Replace(input, `"teacherId":1`, `"teacherId":2`, 1), true, 409)
	before, _ := academy.Revision(db)
	call("forum/course-reviews", input, true, 200)
	after, err := academy.Revision(db)
	if err != nil || after != before+1 {
		t.Errorf("expected one target refresh: %d -> %d (%v)", before, after, err)
	}
	got := call("forum/academy/courses?courseId=1", "", false, 200)
	expected, err := os.ReadFile("../../../../../../packages/api-contract/fixtures/academy-courses.json")
	if err != nil {
		t.Fatal(err)
	}
	var a, b map[string]any
	if json.Unmarshal([]byte(got), &a) != nil || json.Unmarshal(expected, &b) != nil || !reflect.DeepEqual(a, b) {
		t.Fatalf("different from shared fixture: %s", got)
	}
	call("forum/academy/courses?version=99", "", false, 409)
	call("forum/academy/courses?size=51", "", false, 400)
	call("forum/courses?keyword="+strings.Repeat("a", 101), "", false, 400)
	call("forum/academy/reviews?scope=teacher&courseId=1", "", false, 400)
	call("forum/academy/reviews?courseId=1&cursor=bad", "", false, 400)
	for _, url := range []string{"forum/academy/reviews?scope=teacher&teacherId=1&courseId=1", "forum/courses/1/reviews"} {
		if guest := call(url, "", false, 200); !strings.Contains(guest, `"canEdit":false`) || !strings.Contains(guest, "课堂练习") {
			t.Fatalf("guest: %s", guest)
		}
		if owner := call(url, "", true, 200); !strings.Contains(owner, `"canEdit":true`) {
			t.Fatalf("owner: %s", owner)
		}
	}
	for _, body := range []string{strings.Split(input, `,"target"`)[0] + "}", input} {
		if err := db.Exec("UPDATE course_review SET status=2; UPDATE academy_review_target SET manual=true,scope='course',teacher_id=NULL").Error; err != nil {
			t.Fatal(err)
		}
		ratelimit.Default().ResetAll()
		call("forum/course-reviews", body, true, 200)
		var valid bool
		if err := db.Raw("SELECT NOT manual AND scope='teacher' AND teacher_id=1 FROM academy_review_target").Scan(&valid).Error; err != nil || !valid {
			t.Errorf("stale target after rewriting: %v", err)
		}
	}
	// A review from another code can contribute to the same teacher's
	// history, but not to the chosen section's own total.
	if err := db.Exec(`INSERT INTO course(id,name,primary_code) VALUES(2,'编程','002');
    INSERT INTO course_offering(id,course_id,teaching_class_id) VALUES(2,2,22);
    INSERT INTO course_review(id,offering_id,rating) VALUES(100,2,2);
    UPDATE academy_review_target SET scope='teacher',teacher_id=1,course_id=1 WHERE review_id=100`).Error; err != nil {
		t.Fatal(err)
	}
	path := "pk/course-review-brief?courseCode=001&teachingClassId=11"
	if brief := call(path, "", false, 200); !strings.Contains(brief, `"reviewCount":2`) || !strings.Contains(brief, `"reviewCount":1`) || !strings.Contains(brief, `"teacherName":"李明"`) {
		t.Fatalf("brief contains wrong class or teacher totals: %s", brief)
	}
	// Hold a visibility lock until the writer is queued. The hider must
	// still be able to advance the revision before releasing the section.
	hider := db.Begin()
	defer hider.Rollback()
	if err := hider.Exec("SELECT id FROM academy_section WHERE id=1 FOR UPDATE").Error; err != nil {
		t.Fatal(err)
	}
	done := make(chan error, 1)
	go func() {
		_, err := courseservice.CreateReview(999, courseservice.CreateReviewInput{
			OfferingId: 1, Content: "stale", Rating: 4,
			Target: &academy.Selection{BatchID: 1, SectionID: 1, Scope: "teacher", TeacherID: 1},
		})
		done <- err
	}()
	deadline := time.Now().Add(4 * time.Second)
	for {
		var waiting bool
		if err := hider.Raw("SELECT EXISTS (SELECT 1 FROM pg_locks WHERE NOT granted AND pg_backend_pid()=ANY(pg_blocking_pids(pid)))").Scan(&waiting).Error; err != nil {
			t.Fatal(err)
		}
		if waiting {
			break
		}
		select {
		case early := <-done:
			t.Fatal("writer returned before roster lock", early)
		default:
		}
		if time.Now().After(deadline) {
			pool, _ := db.DB()
			t.Fatal("review writer did not queue on roster", pool.Stats())
		}
		time.Sleep(5 * time.Millisecond)
	}
	if err := hider.Exec("UPDATE academy_section SET hidden=true").Error; err != nil {
		t.Fatal(err)
	}
	if err := hider.Commit().Error; err != nil {
		t.Fatal(err)
	}
	if err := <-done; !errors.Is(err, academy.ErrChanged) {
		t.Fatalf("expected stale selection, got %v", err)
	}
	if brief := call(path, "", false, 200); !strings.Contains(brief, `"courseId":0`) {
		t.Fatalf("hidden class: %s", brief)
	}
	if err := db.Exec("UPDATE course_review SET status=1").Error; err != nil {
		t.Fatal(err)
	}
	if guest := call("forum/academy/reviews?courseId=1", "", false, 200); !strings.Contains(guest, `"total":0`) {
		t.Fatal(guest)
	}
}
