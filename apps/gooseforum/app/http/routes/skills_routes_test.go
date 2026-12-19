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

	t.Run("SKILL.md returns markdown stamped with origin", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/api/v1/skills/course-selection/SKILL.md", nil)
		req.Host = "hub.test"
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)
		if w.Code != http.StatusOK {
			t.Fatalf("status = %d, want 200", w.Code)
		}
		if ct := w.Header().Get("Content-Type"); !strings.Contains(ct, "text/markdown") {
			t.Fatalf("Content-Type = %q, want text/markdown", ct)
		}
		if !strings.Contains(w.Body.String(), "name: yourtj-course-selection") {
			t.Fatalf("missing frontmatter in SKILL.md: %q", w.Body.String())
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

	t.Run("skills page renders html", func(t *testing.T) {
		req := httptest.NewRequest(http.MethodGet, "/skills", nil)
		req.Host = "hub.test"
		w := httptest.NewRecorder()
		r.ServeHTTP(w, req)
		if w.Code != http.StatusOK {
			t.Fatalf("status = %d, want 200", w.Code)
		}
		if !strings.Contains(w.Body.String(), "skills.index") {
			t.Fatalf("expected skills.index component in HTML payload")
		}
	})
}
