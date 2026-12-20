package skillsservice

import (
	"errors"
	"fmt"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/course"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/courseservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pkservice"
)

func u64Ptr(v uint64) *uint64  { return &v }
func f64Ptr(v float64) *float64 { return &v }

func setupSkillsTestDB(t *testing.T) {
	t.Helper()
	conn := dbconnect.Connect()
	if err := conn.AutoMigrate(
		&pk.CourseDetailEntity{},
		&pk.CourseNatureEntity{},
		&pk.CourseNatureByCalendarEntity{},
		&pk.TeacherEntity{},
		&pk.TeacherTimeslotEntity{},
		&pk.FacultyEntity{},
		&pk.CampusEntity{},
		&pk.LanguageEntity{},
		&pk.CalendarEntity{},
		&course.Entity{},
		&course.AliasEntity{},
		&course.InstructorEntity{},
		&course.CourseStatsEntity{},
		&course.OfferingEntity{},
		&course.OfferingInstructorEntity{},
		&course.OfferingStatsEntity{},
		&course.ReviewEntity{},
		&course.CourseAiSummaryEntity{},
		&course.TermEntity{},
	); err != nil {
		t.Fatalf("auto migrate: %v", err)
	}
	pkservice.ResetPkAuxiliaryStateForTest()
	reviewBriefCache.Clear()
}

func TestGetElectivesFiltersRequiredAndPagesPast100(t *testing.T) {
	setupSkillsTestDB(t)
	conn := dbconnect.Connect()

	const calID = 99120
	const aud = string(pk.AudienceUndergraduate)
	scopedCal := pk.ScopeID(pk.AudienceUndergraduate, calID)

	t.Cleanup(func() {
		conn.Exec("DELETE FROM pk_teacher_timeslot WHERE calendar_id = ?", scopedCal)
		conn.Exec("DELETE FROM pk_teacher WHERE teaching_class_id >= 990000")
		conn.Exec("DELETE FROM pk_course_detail WHERE calendar_id = ?", scopedCal)
		conn.Exec("DELETE FROM pk_course_nature_by_calendar WHERE calendar_id = ?", scopedCal)
		conn.Exec("DELETE FROM pk_calendar WHERE calendar_id = ?", scopedCal)
	})

	if err := conn.Create(&pk.CalendarEntity{
		Audience:       aud,
		CalendarId:     scopedCal,
		CalendarIdI18n: "2026-2027-1",
	}).Error; err != nil {
		t.Fatal(err)
	}

	natures := []pk.CourseNatureByCalendarEntity{
		{Audience: aud, CalendarId: scopedCal, CourseLabelId: 10, CourseLabelName: "专业必修"},
		{Audience: aud, CalendarId: scopedCal, CourseLabelId: 20, CourseLabelName: "通识选修课"},
		{Audience: aud, CalendarId: scopedCal, CourseLabelId: 30, CourseLabelName: "人文经典与审美素养"},
	}
	if err := conn.Create(&natures).Error; err != nil {
		t.Fatal(err)
	}

	// Required course sharing keyword "AI" must never appear in /electives.
	if err := conn.Create(&pk.CourseDetailEntity{
		Audience:      aud,
		Id:            990001,
		CalendarId:    scopedCal,
		Code:          "REQAI01",
		CourseCode:    "REQAI",
		CourseName:    "AI Foundation Required",
		CourseLabelId: u64Ptr(10),
		Credit:        f64Ptr(3),
	}).Error; err != nil {
		t.Fatal(err)
	}

	// Seed 105 elective courses sharing keyword "AI".
	for i := 1; i <= 105; i++ {
		id := uint64(990100 + i)
		labelID := uint64(20)
		if i == 1 {
			labelID = 30
		}
		code := fmt.Sprintf("ELAI%03d", i)
		if err := conn.Create(&pk.CourseDetailEntity{
			Audience:      aud,
			Id:            id,
			CalendarId:    scopedCal,
			Code:          code + "01",
			CourseCode:    code,
			CourseName:    fmt.Sprintf("AI Elective %03d", i),
			CourseLabelId: u64Ptr(labelID),
			Credit:        f64Ptr(2),
		}).Error; err != nil {
			t.Fatal(err)
		}
		if err := conn.Create(&pk.TeacherEntity{
			Audience:        aud,
			TeachingClassId: id,
			TeacherCode:     fmt.Sprintf("T%03d", i),
			TeacherName:     fmt.Sprintf("Prof%03d", i),
			ArrangeInfoText: "星期一1-2节[1-16周] B101",
		}).Error; err != nil {
			t.Fatal(err)
		}
	}

	// Page 1: total must be 105 (not 100), required excluded, teachers & slots hydrated.
	page1, err := GetElectives(ElectivesQuery{
		CalendarID: calID,
		Query:      "AI",
		Limit:      20,
		Offset:     0,
	})
	if err != nil {
		t.Fatalf("GetElectives page1: %v", err)
	}
	if page1.Total != 105 {
		t.Fatalf("page1.Total = %d, want 105", page1.Total)
	}
	if !page1.HasMore || page1.Returned != 20 {
		t.Fatalf("page1 returned=%d hasMore=%v, want 20/true", page1.Returned, page1.HasMore)
	}
	for _, c := range page1.Courses {
		if c.Code == "REQAI" {
			t.Fatalf("required course leaked into /electives: %+v", c)
		}
	}
	if len(page1.Courses[0].Teachers) == 0 || len(page1.Courses[0].Slots) == 0 {
		t.Fatalf("expected hydrated teachers and slots on elective item, got %+v", page1.Courses[0])
	}

	// Page beyond 100 must succeed and return the last 5 courses.
	tail, err := GetElectives(ElectivesQuery{
		CalendarID: calID,
		Query:      "AI",
		Limit:      20,
		Offset:     100,
	})
	if err != nil {
		t.Fatalf("GetElectives tail: %v", err)
	}
	if tail.Total != 105 || tail.Returned != 5 || tail.HasMore {
		t.Fatalf("tail total=%d returned=%d hasMore=%v, want 105/5/false", tail.Total, tail.Returned, tail.HasMore)
	}

	// Combining typeIds + day + section must honor typeIds instead of ignoring it.
	combined, err := GetElectives(ElectivesQuery{
		CalendarID: calID,
		TypeIDs:    []int{30},
		Day:        1,
		Section:    1,
		Limit:      20,
	})
	if err != nil {
		t.Fatalf("GetElectives combined: %v", err)
	}
	if combined.Total != 1 || combined.Courses[0].Code != "ELAI001" {
		t.Fatalf("combined got total=%d courses=%+v, want only ELAI001", combined.Total, combined.Courses)
	}
}

func TestGetReviewsDigestStrictTeacherMatch(t *testing.T) {
	setupSkillsTestDB(t)
	conn := dbconnect.Connect()

	t.Cleanup(func() {
		conn.Exec("DELETE FROM course_stats WHERE course_id IN (995001, 995002)")
		conn.Exec("DELETE FROM course WHERE id IN (995001, 995002)")
		conn.Exec("DELETE FROM course_instructor WHERE id IN (995011, 995012)")
	})

	alice := course.InstructorEntity{Id: 995011, Name: "Alice", NormalizedName: "alice"}
	bob := course.InstructorEntity{Id: 995012, Name: "Bob", NormalizedName: "bob"}
	if err := conn.Create(&[]course.InstructorEntity{alice, bob}).Error; err != nil {
		t.Fatal(err)
	}
	c1 := course.Entity{Id: 995001, PrimaryCode: "MULTI101", Name: "Multi Teacher", TeacherId: alice.Id, Status: 0}
	c2 := course.Entity{Id: 995002, PrimaryCode: "MULTI101", Name: "Multi Teacher", TeacherId: bob.Id, Status: 0}
	if err := conn.Create(&[]course.Entity{c1, c2}).Error; err != nil {
		t.Fatal(err)
	}

	// Unmatched explicit teacherName must return ErrCourseNotFound, never Alice's digest.
	_, err := GetReviewsDigest(ReviewsQuery{
		CourseCode:  "MULTI101",
		TeacherName: "NonExistentTeacher",
	})
	if !errors.Is(err, courseservice.ErrCourseNotFound) {
		t.Fatalf("unmatched teacherName err = %v, want ErrCourseNotFound", err)
	}

	// Matching teacherName returns Bob's exact course card.
	digest, err := GetReviewsDigest(ReviewsQuery{
		CourseCode:  "MULTI101",
		TeacherName: "Bob",
	})
	if err != nil {
		t.Fatalf("matched teacherName err = %v", err)
	}
	if digest.CourseID != c2.Id || digest.Teacher != "Bob" {
		t.Fatalf("got courseId=%d teacher=%q, want %d/Bob", digest.CourseID, digest.Teacher, c2.Id)
	}
}
