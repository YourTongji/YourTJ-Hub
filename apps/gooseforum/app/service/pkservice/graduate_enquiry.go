package pkservice

import (
	"encoding/json"
	"errors"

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
	if err := json.Unmarshal(body, &enquiry); err != nil {
		return nil, err
	}
	page.Code, page.Msg, page.Data.Total_ = enquiry.Code, enquiry.Msg, enquiry.Data.Total_
	if page.Code != 0 && page.Code != 200 {
		return &page, nil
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
