package pkservice

import (
	"encoding/json"
	"errors"
	"reflect"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
)

// graduateEnquiryClass describes EnquiryOfCourses, not manualArrange/page.
// teacherName is display text only. Without teacher assignments or timetable data,
// do not manufacture TeacherRaw IDs or derive slots from that text.
type graduateEnquiryClass struct {
	TeachClassID   *uint64  `json:"teachClassId"`
	TeachClassCode string   `json:"teachClassCode"`
	TeachClassName string   `json:"teachClassName"`
	CalendarName   string   `json:"calendarName"`
	CourseCode     string   `json:"courseCode"`
	NewCourseCode  string   `json:"newCourseCode"`
	CourseName     string   `json:"courseName"`
	Credits        *float64 `json:"credits"`
	Campus         string   `json:"campus"`
	Faculty        string   `json:"faculty"`
}

func decodeCoursePage(body []byte, audience Audience) (*coursePage, error) {
	var page coursePage
	if audience != AudienceGraduate {
		err := json.Unmarshal(body, &page)
		return &page, err
	}
	var enquiry onesystemPage[graduateEnquiryClass]
	// An explicitly empty level is valid. A missing or null count is not.
	enquiry.Data.Total_ = -1
	if err := json.Unmarshal(body, &enquiry); err != nil {
		return nil, err
	}
	page.Code, page.Msg, page.Data.Total_ = enquiry.Code, enquiry.Msg, enquiry.Data.Total_
	if page.Code != 0 && page.Code != 200 {
		return &page, nil
	}
	if page.Data.Total_ < 0 || page.Data.Total_ > 100000 {
		return nil, errors.New("invalid graduate class count")
	}
	page.Data.List = make([]CourseRaw, 0, len(enquiry.Data.List))
	for _, row := range enquiry.Data.List {
		if row.TeachClassID == nil || !pk.ValidExternalID(*row.TeachClassID) {
			return nil, errors.New("研究生教学班缺少有效的 teachClassId")
		}
		page.Data.List = append(page.Data.List, CourseRaw{
			Id: row.TeachClassID, Code: row.TeachClassCode, Name: row.TeachClassName,
			CalendarIdI18n: row.CalendarName, CourseCode: row.CourseCode, NewCourseCode: row.NewCourseCode,
			CourseName: row.CourseName, Credits: row.Credits, Campus: row.Campus, Faculty: row.Faculty,
		})
	}
	return &page, nil
}

// A class can be open to both training levels. Each individual stream must
// still account for every advertised row, including across page boundaries.
func (c *onesystemClient) mergeGraduatePage(dst, page *coursePage, stream int) error {
	current, other := c.graduateSeen[stream], c.graduateSeen[1-stream]
	for i := range page.Data.List {
		row := &page.Data.List[i]
		id := *row.Id // validated by decodeCoursePage
		if current[id] != nil {
			return errors.New("duplicate class within graduate training level")
		}
		current[id] = row
		if prior := other[id]; prior != nil {
			if !reflect.DeepEqual(prior, row) {
				return errors.New("conflicting class across graduate training levels")
			}
			continue
		}
		dst.Data.List = append(dst.Data.List, *row)
	}
	return nil
}
