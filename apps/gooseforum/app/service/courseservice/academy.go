package courseservice

import (
	"context"
	"encoding/base64"
	"strconv"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/course"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/academyservice"
)

type AcademyReviewQuery struct {
	CourseID  uint64 `form:"courseId"`
	TeacherID uint64 `form:"teacherId"`
	SectionID uint64 `form:"sectionId"`
	BatchID   uint64 `form:"batchId"`
	Scope     string `form:"scope"`
	Cursor    string `form:"cursor"`
	Size      int    `form:"size"`
}

func ListAcademicReviews(ctx context.Context, viewer uint64, q AcademyReviewQuery) (ReviewPageResult, error) {
	var out ReviewPageResult
	if q.CourseID == 0 || q.Size < 0 || q.Size > MaxReviewPageSize || len(q.Cursor) > 100 {
		return out, academyservice.ErrInvalid
	}
	if q.Size == 0 {
		q.Size = 15
	}
	switch q.Scope {
	case "teacher", "team", "section", "course", "reference", "all", "":
	default:
		return out, academyservice.ErrInvalid
	}
	if (q.Scope == "teacher") != (q.TeacherID != 0) || (q.Scope == "team" || q.Scope == "section") != (q.SectionID != 0) || (q.Scope == "team") != (q.BatchID != 0) {
		return out, academyservice.ErrInvalid
	}
	f := academy.Filter{CourseID: q.CourseID, TeacherID: q.TeacherID, SectionID: q.SectionID, BatchID: q.BatchID, Scope: q.Scope, Limit: q.Size + 1}
	if q.Cursor != "" {
		b, err := base64.RawURLEncoding.DecodeString(q.Cursor)
		ts, pk, found := strings.Cut(string(b), "/")
		mic, e1 := strconv.ParseInt(ts, 10, 64)
		id, e2 := strconv.ParseUint(pk, 10, 63)
		if err != nil || !found || e1 != nil || e2 != nil || id == 0 || mic < 0 {
			return out, ErrReviewInvalidCursor
		}
		f.Before = &course.ReviewEntity{Id: id, CreatedAt: time.UnixMicro(mic).UTC()}
	}
	rows, total, err := academy.Reviews(dbconnect.Connect().WithContext(ctx), f)
	if err != nil {
		return out, err
	}
	if len(rows) > q.Size {
		rows = rows[:q.Size]
		last := rows[q.Size-1]
		out.NextCursor = base64.RawURLEncoding.EncodeToString([]byte(strconv.FormatInt(last.CreatedAt.UnixMicro(), 10) + "/" + strconv.FormatUint(last.Id, 10)))
	}
	out.Total = total
	out.List, err = listReviewPayloads(rows, viewer)
	if out.List == nil {
		out.List = []ReviewPayload{}
	}
	return out, err
}

// ClassBrief lets the scheduling service consume the same attribution as
// the comparison page. Legacy-only installations retain the old card lookup.
func ClassBrief(classID uint64) (academy.Brief, bool, error) {
	if !academyservice.Default.Ready() {
		return academy.Brief{}, false, nil
	}
	return academy.ClassBrief(dbconnect.Connect(), classID)
}
