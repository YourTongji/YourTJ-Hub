package skillsservice

import (
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pkservice"
)

func TestClassifyCourseNature(t *testing.T) {
	cases := []struct {
		name     string
		labels   []string
		wantKind NatureKind
		wantCat  string
	}{
		{"major required", []string{"专业必修"}, NatureMajorRequired, CategoryRequired},
		{"major required with suffix", []string{"  专业必修课  "}, NatureMajorRequired, CategoryRequired},
		{"general required", []string{"通识必修课"}, NatureGeneralRequired, CategoryRequired},
		{"major selective", []string{"专业课选修"}, NatureMajorSelective, CategorySelective},
		{"general selective module", []string{"人文经典与审美素养"}, NatureGeneralSelective, CategorySelective},
		{"generic elective", []string{"任选课程"}, NatureSelective, CategorySelective},
		{"first non-empty wins", []string{"", " ", "专业必修", "通识选修"}, NatureMajorRequired, CategoryRequired},
		{"empty defaults to other", nil, NatureOther, CategoryOther},
		{"unknown defaults to other", []string{"实践环节"}, NatureOther, CategoryOther},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			gotKind, gotCat := ClassifyCourseNature(tc.labels)
			if gotKind != tc.wantKind || gotCat != tc.wantCat {
				t.Fatalf("ClassifyCourseNature(%v) = (%q, %q), want (%q, %q)", tc.labels, gotKind, gotCat, tc.wantKind, tc.wantCat)
			}
		})
	}
}

func TestFormatWeekRangesAndSlot(t *testing.T) {
	if got := FormatWeekRanges([]int{1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16}); got != "1-16w" {
		t.Fatalf("got %q, want 1-16w", got)
	}
	if got := FormatWeekRanges([]int{1, 3, 5, 7, 9, 11, 13, 15}); got != "1-15w(odd)" {
		t.Fatalf("got %q, want 1-15w(odd)", got)
	}
	if got := FormatWeekRanges([]int{2, 4, 6, 8, 10, 12, 14, 16}); got != "2-16w(even)" {
		t.Fatalf("got %q, want 2-16w(even)", got)
	}
	if got := FormatWeekRanges([]int{1, 2, 3, 5, 7, 8}); got != "1-3,5,7-8w" {
		t.Fatalf("got %q, want 1-3,5,7-8w", got)
	}

	day := 1
	room := "B101"
	slot := FormatSlot(pkservice.ArrangementInfo{
		OccupyDay:  &day,
		OccupyTime: []int{1, 2},
		OccupyWeek: []int{1, 3, 5, 7},
		OccupyRoom: &room,
	})
	if slot != "Mon 1-2 (1-7w(odd)) B101" {
		t.Fatalf("FormatSlot = %q, want %q", slot, "Mon 1-2 (1-7w(odd)) B101")
	}

	fallback := FormatSlot(pkservice.ArrangementInfo{
		ArrangementText: "  待定时间  ",
	})
	if fallback != "待定时间" {
		t.Fatalf("fallback FormatSlot = %q, want %q", fallback, "待定时间")
	}
}

func TestCompactReviewText(t *testing.T) {
	got := CompactReviewText("<p>老师讲得<strong>很好</strong>，\n  作业不多。</p>", 100)
	if got != "老师讲得 很好 ， 作业不多。" {
		t.Fatalf("CompactReviewText = %q", got)
	}
	truncated := CompactReviewText("1234567890", 5)
	if truncated != "12345…" {
		t.Fatalf("truncated = %q, want 12345…", truncated)
	}
}

func TestRenderSkillMarkdown(t *testing.T) {
	md := RenderSkillMarkdown("https://example.edu/")
	for _, want := range []string{
		"name: yourtj-course-selection",
		"https://example.edu/api/v1/skills/course-selection/meta",
		"https://example.edu/api/v1/skills/course-selection/majors",
		"https://example.edu/api/v1/skills/course-selection/plan",
		"https://example.edu/api/v1/skills/course-selection/electives",
		"https://example.edu/api/v1/skills/course-selection/reviews",
	} {
		if !strings.Contains(md, want) {
			t.Fatalf("RenderSkillMarkdown missing %q", want)
		}
	}
}
