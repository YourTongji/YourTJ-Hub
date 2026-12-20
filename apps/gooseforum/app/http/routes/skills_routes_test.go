package routes

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/gin-gonic/gin"
)

func TestCourseSelectionSkillRoutes(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	RegisterByGin(r)

	t.Run("skill files are served from the site with the request origin", func(t *testing.T) {
		for _, file := range []string{"SKILL.md", "reference.md", "examples.md"} {
			req := httptest.NewRequest(http.MethodGet, "/skills/yourtj-course-selection/"+file, nil)
			req.Host = "hub.test"
			w := httptest.NewRecorder()
			r.ServeHTTP(w, req)
			if w.Code != http.StatusOK {
				t.Fatalf("%s status = %d, want 200", file, w.Code)
			}
			if ct := w.Header().Get("Content-Type"); !strings.Contains(ct, "text/markdown") {
				t.Fatalf("%s Content-Type = %q, want text/markdown", file, ct)
			}
			if strings.Contains(w.Body.String(), "<root>") {
				t.Fatalf("%s still contains the <root> placeholder", file)
			}
		}
		req := httptest.NewRequest(http.MethodGet, "/skills/yourtj-course-selection/SKILL.md", nil)
		req.Host = "hub.test"
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)
		if body := w.Body.String(); !strings.Contains(body, "name: yourtj-course-selection") || !strings.Contains(body, "/schedule#import=") {
			t.Fatalf("SKILL.md missing frontmatter or stamped origin: %q", body)
		}
	})

	t.Run("unknown skill files return 404", func(t *testing.T) {
		for _, path := range []string{"/skills/yourtj-course-selection/missing.md", "/skills/unknown/SKILL.md", "/skills/yourtj-course-selection/skill_files.go"} {
			req := httptest.NewRequest(http.MethodGet, path, nil)
			w := httptest.NewRecorder()
			r.ServeHTTP(w, req)
			if w.Code != http.StatusNotFound {
				t.Fatalf("%s status = %d, want 404", path, w.Code)
			}
		}
	})

	t.Run("plan validates required params", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/skills/course-selection/plan", nil)
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)
		if w.Code != http.StatusBadRequest {
			t.Fatalf("status = %d, want 400", w.Code)
		}
	})

	t.Run("electives validates typeIds and time slot", func(t *testing.T) {
		for _, path := range []string{
			"/api/v1/skills/course-selection/electives?typeIds=abc",
			"/api/v1/skills/course-selection/electives?day=9&section=1",
			"/api/v1/skills/course-selection/electives?day=1&section=9",
		} {
			req := httptest.NewRequest(http.MethodGet, path, nil)
			w := httptest.NewRecorder()
			r.ServeHTTP(w, req)
			if w.Code != http.StatusBadRequest {
				t.Fatalf("%s status = %d, want 400", path, w.Code)
			}
		}
	})

	t.Run("reviews validates identifier", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/skills/course-selection/reviews", nil)
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)
		if w.Code != http.StatusBadRequest {
			t.Fatalf("status = %d, want 400", w.Code)
		}
	})

}
