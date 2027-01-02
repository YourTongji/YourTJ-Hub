package pkservice

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"reflect"
	"strings"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/courseservice"
	"gorm.io/gorm"
)

// Never serialize upstream credentials or response envelopes into a stage.
// GraduateCounts records distinct classes per level (4, 6) before merging.
type termStage struct {
	Base           uint64
	Total          int
	GraduateCounts [2]int
	Rows           []CourseRaw
}

func stageTerm(ctx context.Context, client *onesystemClient, credential string, log *pk.FetchLogEntity, resume bool, materialize bool) (calendarSyncResult, error) {
	var result calendarSyncResult
	audience := pk.DefaultAudience(log.Audience)
	calendar := pk.ExternalID(audience, log.CalendarId)
	fail := func(err error) (calendarSyncResult, error) { return result, markFailed(log, err) }
	restart := func(err error) (calendarSyncResult, error) {
		log.Stage = ""
		log.LastCommittedPage = 0
		log.TotalPages = 0
		log.RowsWritten = 0
		return fail(err)
	}
	current, err := academy.Active(db.ConnectContext(ctx), log.Audience, calendar)
	if err != nil {
		return fail(err)
	}
	stage := termStage{Base: current.ID}
	// The graduate API merges two independently paged streams. A single
	// cursor cannot validate both boundaries, so restart an incomplete merge.
	if resume && (audience == AudienceUndergraduate || log.LastCommittedPage == log.TotalPages) && log.Stage != "" && json.Unmarshal([]byte(log.Stage), &stage) == nil && stage.Base == current.ID && len(stage.Rows) > 0 && len(stage.Rows) == log.RowsWritten && log.LastCommittedPage <= log.TotalPages {
		result.resumePage = log.LastCommittedPage + 1
	} else {
		stage = termStage{Base: current.ID}
		log.LastCommittedPage = 0
		log.TotalPages = 0
		log.RowsWritten = 0
		log.Stage = ""
	}
	if audience == AudienceUndergraduate && log.LastCommittedPage > 0 && log.LastCommittedPage < log.TotalPages {
		boundary, err := client.fetchPage(ctx, credential, int(calendar), log.LastCommittedPage, onesystemPageSize)
		if err != nil {
			return fail(err)
		}
		result.pages++
		start := (log.LastCommittedPage - 1) * onesystemPageSize
		if start < 0 || start+onesystemPageSize != len(stage.Rows) || boundary.Data.Total_ != stage.Total || !samePage(stage.Rows[start:], boundary.Data.List) {
			return restart(errors.New("source changed at resume boundary, restart sync"))
		}
	}
	for page := log.LastCommittedPage + 1; page == 1 || page <= log.TotalPages; page++ {
		p, err := client.fetchPage(ctx, credential, int(calendar), page, onesystemPageSize)
		if err != nil {
			return fail(err)
		}
		result.pages++
		total := p.Data.Total_
		if total <= 0 || total > 100000 {
			return restart(errors.New("课程查询未返回有效数量的教学班，已保留原有学期数据"))
		}
		if page == 1 {
			stage.Total = total
			log.TotalPages = p.PageCount
			if log.TotalPages == 0 {
				log.TotalPages = (total + onesystemPageSize - 1) / onesystemPageSize
			}
		}
		if total != stage.Total {
			return restart(errors.New("course page total changed during sync"))
		}
		if audience == AudienceUndergraduate && len(p.Data.List) != min(onesystemPageSize, total-(page-1)*onesystemPageSize) {
			return restart(fmt.Errorf("incomplete course page %d", page))
		}
		stage.Rows = append(stage.Rows, p.Data.List...)
		if len(stage.Rows)-log.RowsWritten >= batchRows || page == log.TotalPages {
			if audience == AudienceGraduate {
				for i, seen := range client.graduateSeen {
					stage.GraduateCounts[i] = len(seen)
				}
			}
			payload, err := json.Marshal(stage)
			if err != nil {
				return restart(err)
			}
			next := *log
			next.LastCommittedPage = page
			next.RowsWritten = len(stage.Rows)
			next.Stage = string(payload)
			if err := pk.SaveFetchLog(&next); err != nil {
				return result, err
			}
			result.inserted += next.RowsWritten - log.RowsWritten
			result.batches++
			*log = next
		}
	}
	if err := validateTerm(stage, calendar, audience); err != nil {
		return restart(err)
	}
	err = db.ConnectContext(ctx).Transaction(func(tx *gorm.DB) error {
		return publishTerm(tx, log, stage, materialize, &result)
	})
	if err != nil {
		return fail(err)
	}
	InvalidateCatalogCache()
	courseservice.InvalidateCatalogFacetsCache()
	courseservice.InvalidateAllCourseDetailCache()
	return result, nil
}

func samePage(saved, current []CourseRaw) bool {
	if len(saved) != len(current) {
		return false
	}
	for i, a := range saved {
		b := current[i]
		// Occupancy can change while a student selects a course.
		a.ElcNumber, b.ElcNumber = nil, nil
		if !reflect.DeepEqual(a, b) {
			return false
		}
	}
	return true
}

func validateTerm(stage termStage, calendar uint64, audience Audience) error {
	if len(stage.Rows) == 0 || (audience == AudienceUndergraduate && len(stage.Rows) != stage.Total) {
		return errors.New("incomplete teaching roster")
	}
	if audience == AudienceGraduate {
		masters, doctoral := stage.GraduateCounts[0], stage.GraduateCounts[1]
		if masters+doctoral != stage.Total || len(stage.Rows) < max(masters, doctoral) || len(stage.Rows) > stage.Total {
			return errors.New("incomplete graduate teaching roster")
		}
	}
	classes := make(map[uint64]bool, len(stage.Rows))
	teachers := make(map[uint64]bool)
	for _, row := range stage.Rows {
		id, ok := courseClassID(row)
		if !ok || !pk.ValidExternalID(id) || classes[id] || strings.TrimSpace(row.CourseName) == "" {
			return errors.New("missing or conflicting class identity")
		}
		classes[id] = true
		if row.CalendarID != nil && *row.CalendarID != calendar {
			return errors.New("teaching class belongs to another calendar")
		}
		for _, t := range row.TeacherList {
			key, ok := teacherID(t)
			if !ok || !pk.ValidExternalID(key) || teachers[key] {
				return errors.New("missing or duplicate teacher assignment")
			}
			teachers[key] = true
		}
	}
	return nil
}

// Side effects are restricted to this connection until commit. A late
// failure also rolls back the schedule, slots, compatibility cards and cursor.
func publishTerm(tx *gorm.DB, log *pk.FetchLogEntity, stage termStage, materialize bool, result *calendarSyncResult) error {
	audience := pk.DefaultAudience(log.Audience)
	calendar := pk.ExternalID(audience, log.CalendarId)
	if err := pk.RenewFetchLogLeaseTx(tx, log); err != nil {
		return err
	}
	if err := tx.Exec("SET LOCAL yourtj.academy_bulk='on'").Error; err != nil {
		return err
	}
	if _, err := academy.LockScope(tx, audience, calendar, stage.Base); err != nil {
		return err
	}
	if err := pk.DeleteCalendarDataForAudienceTx(tx, audience, calendar); err != nil {
		return err
	}
	for i := 0; i < len(stage.Rows); i += batchRows {
		batch := stage.Rows[i:min(len(stage.Rows), i+batchRows)]
		n, err := writeBatchTxInnerForAudience(tx, audience, calendar, batch)
		if err != nil {
			return err
		}
		if n != len(batch) {
			return errors.New("incomplete schedule write")
		}
	}
	terms := []uint64{calendar}
	teachers, err := pk.ListTeacherTimeslotSourceTx(tx, audience, terms)
	if err != nil {
		return err
	}
	slots, err := buildTimeslotRows(teachers)
	if err != nil {
		return err
	}
	if err = pk.ReplaceTeacherTimeslotsForAudienceTx(tx, audience, terms, slots); err != nil {
		return err
	}
	result.timeslots = len(slots)
	if materialize {
		report, err := courseservice.MaterializeFromPkTx(tx, audience, terms, log)
		if err != nil {
			return fmt.Errorf("物化课评目录失败：%w", err)
		}
		result.materialized = report.CoursesInserted + report.CoursesUpdated
	}
	published, err := academy.PublishTx(tx, audience, calendar, log.TotalPages, len(stage.Rows), stage.Base)
	if err == nil && materialize && published.ID == stage.Base {
		err = academy.RefreshCardsTx(tx)
	}
	if err != nil {
		return err
	}
	now := time.Now()
	next := *log
	next.Status = pk.FetchStatusCompleted
	next.FinishedAt = &now
	next.ErrorMsg = ""
	next.Stage = ""
	return pk.SaveFetchLogTx(tx, &next)
}

// RollbackCatalog restores the previous timeline and publishes a fresh
// revision. It never rewinds moderation or replaces an intervening import.
func RollbackCatalog(ctx context.Context, expected, target uint64) error {
	err := db.ConnectContext(ctx).Transaction(func(tx *gorm.DB) error {
		b, err := academy.RollbackTx(tx, expected, target)
		if err != nil {
			return err
		}
		if _, err = courseservice.MaterializeFromPkTx(tx, pk.Audience(b.Audience), []uint64{b.CalendarID}, nil); err != nil {
			return err
		}
		return academy.FinishRollbackTx(tx, b, expected)
	})
	if err == nil {
		InvalidateCatalogCache()
		courseservice.InvalidateCatalogFacetsCache()
		courseservice.InvalidateAllCourseDetailCache()
	}
	return err
}
