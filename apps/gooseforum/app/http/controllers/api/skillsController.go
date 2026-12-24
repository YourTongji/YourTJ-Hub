package api

import (
	"errors"
	"log/slog"
	"net/http"
	"strconv"
	"strings"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/courseservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/skillsservice"
	"github.com/gin-gonic/gin"
)

// SkillFile serves one Markdown file of an installable agent skill, such as
// /skills/yourtj-course-selection/SKILL.md, with `<root>` replaced by the
// request origin. SKILL.md links to its sibling files for progressive disclosure.
func SkillFile(c *gin.Context) {
	body, ok := skillsservice.SkillFile(c.Param("skill"), c.Param("file"), component.GetBaseUri(c))
	if !ok {
		c.String(http.StatusNotFound, "skill file not found")
		return
	}
	c.Header("Cache-Control", "public, max-age=300")
	c.Header("Access-Control-Allow-Origin", "*")
	c.Header("X-Content-Type-Options", "nosniff")
	c.Data(http.StatusOK, "text/markdown; charset=utf-8", body)
}

// CourseSelectionSkillMeta returns compact calendars and elective type IDs.
func CourseSelectionSkillMeta(c *gin.Context) {
	calendarID := parseQueryInt(c, "calendarId")
	resp, err := skillsservice.GetMeta(calendarID)
	if err != nil {
		slog.Error("skills_meta_failed", "calendarId", calendarID, "error", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to load course selection metadata"})
		return
	}
	c.Header("Cache-Control", "public, max-age=120")
	c.JSON(http.StatusOK, resp)
}

// CourseSelectionSkillMajors returns available grades and filtered major codes.
func CourseSelectionSkillMajors(c *gin.Context) {
	calendarID := parseQueryInt(c, "calendarId")
	grade := parseQueryInt(c, "grade")
	q := c.Query("q")
	resp, err := skillsservice.GetMajors(calendarID, grade, q)
	if err != nil {
		slog.Error("skills_majors_failed", "calendarId", calendarID, "grade", grade, "error", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to load majors"})
		return
	}
	c.Header("Cache-Control", "public, max-age=120")
	c.JSON(http.StatusOK, resp)
}

// CourseSelectionSkillPlan returns a major's required & selective courses joined
// with compact course-review briefs and abbreviated schedule slots.
func CourseSelectionSkillPlan(c *gin.Context) {
	calendarID := parseQueryInt(c, "calendarId")
	grade := parseQueryInt(c, "grade")
	majorCode := strings.TrimSpace(c.Query("majorCode"))
	if grade <= 0 || majorCode == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "grade and majorCode are required"})
		return
	}
	resp, err := skillsservice.GetPlan(skillsservice.PlanQuery{
		CalendarID:     calendarID,
		Grade:          grade,
		MajorCode:      majorCode,
		Nature:         c.Query("nature"),
		Query:          c.Query("q"),
		Campus:         c.Query("campus"),
		IncludeReviews: parseQueryBool(c, "includeReviews", false),
		IncludeClasses: parseQueryBool(c, "includeClasses", true),
		Limit:          parseQueryInt(c, "limit"),
		Offset:         parseQueryInt(c, "offset"),
	})
	if err != nil {
		slog.Error("skills_plan_failed", "calendarId", calendarID, "grade", grade, "majorCode", majorCode, "error", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to load course plan"})
		return
	}
	c.Header("Cache-Control", "public, max-age=60")
	c.JSON(http.StatusOK, resp)
}

// CourseSelectionSkillElectives searches electives by category IDs, time slot,
// or keyword/campus/faculty, with optional review briefs.
func CourseSelectionSkillElectives(c *gin.Context) {
	typeIDs, err := parseCommaInts(c.Query("typeIds"))
	if err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "typeIds must be comma-separated integers"})
		return
	}
	day := parseQueryInt(c, "day")
	section := parseQueryInt(c, "section")
	if (day != 0 || section != 0) && (day < 1 || day > 7 || section < 1 || section > 6) {
		c.JSON(http.StatusBadRequest, gin.H{"error": "day must be 1..7 and section must be 1..6"})
		return
	}
	resp, err := skillsservice.GetElectives(skillsservice.ElectivesQuery{
		CalendarID:     parseQueryInt(c, "calendarId"),
		TypeIDs:        typeIDs,
		Day:            day,
		Section:        section,
		Query:          c.Query("q"),
		Campus:         c.Query("campus"),
		Faculty:        c.Query("faculty"),
		IncludeReviews: parseQueryBool(c, "includeReviews", false),
		Limit:          parseQueryInt(c, "limit"),
		Offset:         parseQueryInt(c, "offset"),
	})
	if err != nil {
		slog.Error("skills_electives_failed", "error", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to load electives"})
		return
	}
	c.Header("Cache-Control", "public, max-age=60")
	c.JSON(http.StatusOK, resp)
}

// CourseSelectionSkillReviews returns a compact review digest and cached AI
// summary (read-only) for a course identified by courseId or courseCode.
func CourseSelectionSkillReviews(c *gin.Context) {
	courseID := parseQueryUint64(c, "courseId")
	courseCode := strings.TrimSpace(c.Query("courseCode"))
	if courseID == 0 && courseCode == "" {
		c.JSON(http.StatusBadRequest, gin.H{"error": "courseId or courseCode is required"})
		return
	}
	resp, err := skillsservice.GetReviewsDigest(skillsservice.ReviewsQuery{
		CourseID:    courseID,
		CourseCode:  courseCode,
		TeacherName: c.Query("teacherName"),
		CalendarID:  parseQueryUint64(c, "calendarId"),
		Limit:       parseQueryInt(c, "limit"),
		MaxChars:    parseQueryInt(c, "maxChars"),
	})
	if err != nil {
		if errors.Is(err, courseservice.ErrCourseNotFound) {
			c.JSON(http.StatusNotFound, gin.H{"error": "course not found"})
			return
		}
		slog.Error("skills_reviews_failed", "courseId", courseID, "courseCode", courseCode, "error", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "failed to load course reviews"})
		return
	}
	c.Header("Cache-Control", "public, max-age=60")
	c.JSON(http.StatusOK, resp)
}

func parseQueryInt(c *gin.Context, key string) int {
	raw := strings.TrimSpace(c.Query(key))
	if raw == "" {
		return 0
	}
	v, err := strconv.Atoi(raw)
	if err != nil {
		return 0
	}
	return v
}

func parseQueryUint64(c *gin.Context, key string) uint64 {
	raw := strings.TrimSpace(c.Query(key))
	if raw == "" {
		return 0
	}
	v, err := strconv.ParseUint(raw, 10, 64)
	if err != nil {
		return 0
	}
	return v
}

func parseQueryBool(c *gin.Context, key string, def bool) bool {
	raw := strings.ToLower(strings.TrimSpace(c.Query(key)))
	switch raw {
	case "1", "true", "yes":
		return true
	case "0", "false", "no":
		return false
	default:
		return def
	}
}

func parseCommaInts(raw string) ([]int, error) {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return nil, nil
	}
	parts := strings.Split(trimmed, ",")
	out := make([]int, 0, len(parts))
	for _, p := range parts {
		s := strings.TrimSpace(p)
		if s == "" {
			continue
		}
		v, err := strconv.Atoi(s)
		if err != nil || v <= 0 {
			return nil, errors.New("invalid integer")
		}
		out = append(out, v)
	}
	if len(out) > 20 {
		out = out[:20]
	}
	return out, nil
}
