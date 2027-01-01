package pkservice

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"slices"
	"testing"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
)

func TestGraduateEnquiryClassIDsReachDatabase(t *testing.T) {
	migratePkTables(t)
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var q struct {
			Condition struct {
				Level string `json:"trainingLevel"`
			}
		}
		if err := json.NewDecoder(r.Body).Decode(&q); err != nil {
			t.Error(err)
			return
		}
		rows := `{"id":null,"teachingClassId":null,"teachClassId":501,"teachClassCode":"CA01","teachClassName":"Class A","courseName":"Course A","courseCode":"CA","newCourseCode":"NEWCA","credits":2.5,"campus":"Fixture campus","faculty":"Fixture faculty","calendarName":"Fixture","teacherName":"Fixture Teacher","timeTableList":[]}`
		total := 1
		if q.Condition.Level == "6" {
			rows += `,{"id":null,"teachingClassId":null,"teachClassId":502,"teachClassCode":"T502","teachClassName":"Class B","courseName":"Course B","calendarName":"Fixture"}`
			total++
		}
		if _, err := fmt.Fprintf(w, `{"code":200,"data":{"total_":%d,"list":[%s]}}`, total, rows); err != nil {
			t.Error(err)
		}
	}))
	defer server.Close()
	c := newOnesystemClientForAudience(AudienceGraduate)
	c.baseURL = server.URL
	report, err := syncWithClaimForAudience(context.Background(), c, "fixture", AudienceGraduate, 122, 1, false, nil, false)
	if err != nil {
		t.Fatal(err)
	}
	if report.TeachingClassInserted != 2 {
		t.Fatalf("committed %d classes, want 2 distinct classes", report.TeachingClassInserted)
	}
	var rows []pk.CourseDetailEntity
	if err := db.Connect().Where("audience = ? AND calendar_id = ?", "graduate", pk.ScopeID(pk.AudienceGraduate, 122)).Order("external_id").Find(&rows).Error; err != nil {
		t.Fatal(err)
	}
	if len(rows) != 2 || rows[0].ExternalId != 501 || rows[1].ExternalId != 502 {
		t.Fatal("incorrect graduate class IDs persisted")
	}
	if rows[0].EffectiveClassCode() != "CA01" || rows[0].Name != "Class A" || rows[0].CourseCode != "CA" || rows[0].NewCourseCode != "NEWCA" || rows[0].CourseName != "Course A" || rows[0].Campus != "Fixture campus" || rows[0].Faculty != "Fixture faculty" || rows[0].Credit == nil || *rows[0].Credit != 2.5 {
		t.Fatal("course and teaching-class fields changed meaning")
	}
	calendar, err := pk.GetCalendarByAudienceID(pk.AudienceGraduate, 122)
	if err != nil || calendar.CalendarIdI18n != "Fixture" {
		t.Fatal("graduate term label missing")
	}
	var teachers int64
	if err := db.Connect().Model(&pk.TeacherEntity{}).Count(&teachers).Error; err != nil || teachers != 0 {
		t.Fatal("display-only teacher name must not create an instructor ID")
	}
	var slots int64
	if err := db.Connect().Model(&pk.TeacherTimeslotEntity{}).Count(&slots).Error; err != nil || slots != 0 {
		t.Fatal("empty timeTableList should not create time slots")
	}
}

func writeGraduatePage(t *testing.T, w http.ResponseWriter, total int, ids []int) {
	t.Helper()
	rows := make([]map[string]any, 0, len(ids))
	for _, id := range ids {
		rows = append(rows, map[string]any{"id": nil, "teachingClassId": nil, "teachClassId": id, "teachClassCode": fmt.Sprintf("G%d", id), "teachClassName": "Fixture class", "courseName": "Fixture course", "calendarName": "Fixture term"})
	}
	if err := json.NewEncoder(w).Encode(map[string]any{"code": 200, "data": map[string]any{"total_": total, "list": rows}}); err != nil {
		t.Error(err)
	}
}

func TestGraduateEmptyRefreshPreservesPreviousClasses(t *testing.T) {
	migratePkTables(t)
	empty := false
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		ids := []int{312}
		if empty {
			ids = nil
		}
		writeGraduatePage(t, w, len(ids), ids)
	}))
	defer server.Close()
	sync := func() error {
		c := newOnesystemClientForAudience(AudienceGraduate)
		c.baseURL = server.URL
		_, err := syncWithClaimForAudience(context.Background(), c, "fixture", AudienceGraduate, 122, 1, false, nil, false)
		return err
	}
	if err := sync(); err != nil {
		t.Fatal(err)
	}
	empty = true
	if err := sync(); err == nil {
		t.Fatal("expected empty refresh to fail")
	}
	if n := countCourseDetails(t, pk.ScopeID(pk.AudienceGraduate, 122)); n != 1 {
		t.Fatalf("after empty refresh got %d existing classes, want 1", n)
	}
}

func TestGraduatePagedDedupAndUndergraduateIsolation(t *testing.T) {
	migratePkTables(t)
	const term = 122
	ctx := context.Background()
	ug := newSyncClient(t, &fakeOneSystem{cookieOK: true, courses: []CourseRaw{rawCourse(1, "UG001")}})
	if _, err := syncWith(ctx, ug, "fixture", term, 1, false); err != nil {
		t.Fatal(err)
	}
	shared := term*100000 + 1 // fakeOneSystem offsets the undergraduate class by calendar.
	pages := map[string]int{}
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var q struct {
			Condition struct {
				Level string `json:"trainingLevel"`
			}
			Page int `json:"pageNum_"`
		}
		if err := json.NewDecoder(r.Body).Decode(&q); err != nil {
			t.Error(err)
			return
		}
		pages[fmt.Sprintf("%s/%d", q.Condition.Level, q.Page)]++
		var ids []int
		total := 201
		if q.Condition.Level == "4" {
			switch q.Page {
			case 1:
				for i := 0; i < 200; i++ {
					ids = append(ids, shared+i)
				}
			case 2:
				ids = []int{shared + 200}
			}
		} else {
			total = 2
			if q.Page == 1 {
				ids = []int{shared, shared + 200}
			}
		}
		writeGraduatePage(t, w, total, ids)
	}))
	defer srv.Close()
	c := newOnesystemClientForAudience(AudienceGraduate)
	c.baseURL = srv.URL
	rep, err := syncWithClaimForAudience(ctx, c, "fixture", AudienceGraduate, term, 1, false, nil, false)
	if err != nil {
		t.Fatal(err)
	}
	if pages["4/2"] != 1 || pages["6/2"] != 0 || rep.TeachingClassInserted != 201 {
		t.Fatalf("unexpected pages/count: %v/%d", pages, rep.TeachingClassInserted)
	}
	var ugRow, gradRow pk.CourseDetailEntity
	for aud, dst := range map[pk.Audience]*pk.CourseDetailEntity{pk.AudienceUndergraduate: &ugRow, pk.AudienceGraduate: &gradRow} {
		if err := db.Connect().Where("audience = ? AND external_id = ?", string(aud), shared).First(dst).Error; err != nil {
			t.Fatal(err)
		}
	}
	if ugRow.Id == gradRow.Id || ugRow.Code == gradRow.Code || ugRow.CalendarId == gradRow.CalendarId {
		t.Fatal("shared external ID crossed source boundaries")
	}
}

func TestGraduateRejectsForeignIDField(t *testing.T) {
	body := []byte(`{"code":200,"data":{"total_":1,"list":[{"id":502,"teachingClassId":503,"teachClassId":null}]}}`)
	if _, err := decodeCoursePage(body, AudienceGraduate); err == nil {
		t.Fatal("accepted unrelated fields as graduate class ID")
	}
	page, err := decodeCoursePage(body, AudienceUndergraduate)
	if err != nil || len(page.Data.List) != 1 || page.Data.List[0].Id == nil || *page.Data.List[0].Id != 502 {
		t.Fatal("manual-arrangement class ID changed")
	}
}

func TestGraduateResumeAfterCommittedPages(t *testing.T) {
	const term = 122
	const total = 401 // three pages of at most 200 master's classes; no doctoral classes
	for _, tc := range []struct {
		name           string
		lastPage, rows int
		stale, empty   bool
		wantPages      []int
	}{
		{"failed zero at 2/3", 2, 0, false, false, []int{1, 2, 3}},
		{"stale zero at 3/3", 3, 0, true, false, []int{1, 2, 3}},
		{"legacy partial without staged proof restarts", 2, 400, false, false, []int{1, 2, 3}},
		{"empty retry preserves old data", 3, 0, false, true, []int{1}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			migratePkTables(t)
			// Zero-write logs may coexist with rows from a previous import.
			seed := []CourseRaw{rawCourse(999, "OLD")}
			if tc.rows > 0 {
				seed = nil
				for i := 1; i <= tc.rows; i++ {
					seed = append(seed, rawCourse(i, fmt.Sprintf("CLS%d", i)))
				}
			}
			if _, err := writeBatchWithLeaseTxForAudience(nil, AudienceGraduate, term, seed); err != nil {
				t.Fatal(err)
			}
			log, err := pk.CreateFetchLogForAudience(AudienceGraduate, term)
			if err != nil {
				t.Fatal(err)
			}
			log.LastCommittedPage, log.TotalPages, log.RowsWritten = tc.lastPage, 3, tc.rows
			log.Status = pk.FetchStatusFailed
			if tc.stale {
				log.Status = pk.FetchStatusRunning
			}
			if err := pk.SaveFetchLog(log); err != nil {
				t.Fatal(err)
			}
			if tc.stale {
				if err := db.Connect().Model(log).Update("started_at", time.Now().Add(-2*fetchLogStaleWindow)).Error; err != nil {
					t.Fatal(err)
				}
			}

			var pages []int
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				var q struct {
					Page      int `json:"pageNum_"`
					Condition struct {
						Level string `json:"trainingLevel"`
					} `json:"condition"`
				}
				if err := json.NewDecoder(r.Body).Decode(&q); err != nil {
					t.Error(err)
					return
				}
				if q.Condition.Level != "4" {
					writeGraduatePage(t, w, 0, nil)
					return
				}
				pages = append(pages, q.Page)
				if tc.empty {
					writeGraduatePage(t, w, 0, nil)
					return
				}
				var ids []int
				for id := (q.Page-1)*onesystemPageSize + 1; id <= min(q.Page*onesystemPageSize, total); id++ {
					ids = append(ids, id)
				}
				writeGraduatePage(t, w, total, ids)
			}))
			defer server.Close()
			client := newOnesystemClientForAudience(AudienceGraduate)
			client.baseURL = server.URL
			_, err = syncWithClaimForAudience(t.Context(), client, "fixture", AudienceGraduate, term, 1, false, nil, false)
			if (err != nil) != tc.empty || !slices.Equal(pages, tc.wantPages) {
				t.Fatalf("pages %v, want %v; sync error %v", pages, tc.wantPages, err)
			}
			var ids []int
			if err := db.Connect().Model(&pk.CourseDetailEntity{}).Where("calendar_id = ?", pk.ScopeID(AudienceGraduate, term)).Order("external_id").Pluck("external_id", &ids).Error; err != nil {
				t.Fatal(err)
			}
			if tc.empty {
				if !slices.Equal(ids, []int{999}) {
					t.Fatalf("lost original classes: %v", ids)
				}
				return
			}
			if len(ids) != total {
				t.Fatalf("got %d IDs, want %d", len(ids), total)
			}
			for i, id := range ids {
				if id != i+1 {
					t.Fatalf("ID at %d = %d, want %d", i, id, i+1)
				}
			}
		})
	}
}

func TestGraduateStageChecksBothCounts(t *testing.T) {
	stage := termStage{Total: 3, Rows: []CourseRaw{rawCourse(1, "CLS1"), rawCourse(2, "CLS2")}}
	for _, counts := range [][2]int{{}, {1, 1}, {3, 0}} {
		stage.GraduateCounts = counts
		if err := validateTerm(stage, 122, AudienceGraduate); err == nil {
			t.Fatalf("accepted incomplete staged counts %v", counts)
		}
	}
	stage.GraduateCounts = [2]int{2, 1}
	if err := validateTerm(stage, 122, AudienceGraduate); err != nil {
		t.Fatalf("rejected a class shared by both levels: %v", err)
	}
}

func TestGraduateIncompleteStreamsKeepPublishedTerm(t *testing.T) {
	const term = 122
	for _, scenario := range []string{"same ID on two pages", "conflicting levels", "missing count", "negative count"} {
		t.Run(scenario, func(t *testing.T) {
			migratePkTables(t)
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				var q struct {
					Condition struct {
						Level string `json:"trainingLevel"`
					}
					Page int `json:"pageNum_"`
				}
				if err := json.NewDecoder(r.Body).Decode(&q); err != nil {
					t.Error(err)
					return
				}
				if r.Header.Get("X-Token") == "seed" {
					writeGraduatePage(t, w, 1, []int{999})
					return
				}
				if q.Condition.Level == "6" {
					switch scenario {
					case "missing count":
						_, _ = fmt.Fprint(w, `{"code":200,"data":{"list":[]}}`)
					case "negative count":
						writeGraduatePage(t, w, -1, nil)
					case "conflicting levels":
						_, _ = fmt.Fprint(w, `{"code":200,"data":{"total_":1,"list":[{"teachClassId":1,"teachClassCode":"G1","teachClassName":"Fixture class","courseName":"Different course","calendarName":"Fixture term"}]}}`)
					default:
						writeGraduatePage(t, w, 1, []int{1})
					}
					return
				}
				if scenario == "same ID on two pages" {
					ids := []int{1}
					if q.Page == 1 {
						for i := 2; i <= onesystemPageSize; i++ {
							ids = append(ids, i)
						}
					}
					writeGraduatePage(t, w, onesystemPageSize+1, ids)
					return
				}
				writeGraduatePage(t, w, 2, []int{1, 2})
			}))
			defer server.Close()
			run := func(token string) error {
				client := newOnesystemClientForAudience(AudienceGraduate)
				client.baseURL = server.URL
				_, err := syncWithClaimForAudience(t.Context(), client, token, AudienceGraduate, term, 1, false, nil, false)
				return err
			}
			if err := run("seed"); err != nil {
				t.Fatal(err)
			}
			if err := run("fixture"); err == nil {
				t.Error("published an incomplete graduate roster")
			}
			var rows []pk.CourseDetailEntity
			if err := db.Connect().Where("audience = ? AND calendar_id = ?", AudienceGraduate, pk.ScopeID(AudienceGraduate, term)).Find(&rows).Error; err != nil {
				t.Fatal(err)
			}
			if len(rows) != 1 || rows[0].ExternalId != 999 {
				t.Fatalf("previous roster replaced with %d classes", len(rows))
			}
		})
	}
}
