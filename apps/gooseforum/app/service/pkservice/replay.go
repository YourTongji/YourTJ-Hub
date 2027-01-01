package pkservice

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/academy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pk"
	"gorm.io/gorm"
)

// ReplayUndergraduate accepts ordered, complete page envelopes. It uses the
// live decoder and publisher, without HTTP, credentials or failure webhooks.
func ReplayUndergraduate(ctx context.Context, calendar uint64, paths []string) (academy.Batch, error) {
	var empty academy.Batch
	if len(paths) == 0 || !pk.ValidExternalID(calendar) {
		return empty, errors.New("expected a calendar and ordered course pages")
	}
	conn := db.ConnectContext(ctx)
	previous, err := academy.Active(conn, string(AudienceUndergraduate), calendar)
	if err != nil {
		return empty, err
	}
	stage := termStage{Base: previous.ID}
	for i, path := range paths {
		body, err := os.ReadFile(path)
		if err != nil {
			return empty, err
		}
		var meta struct {
			Page int `json:"pageNum_"`
			Size int `json:"pageSize_"`
		}
		if err = json.Unmarshal(body, &meta); err != nil || meta.Page != i+1 || meta.Size != onesystemPageSize {
			return empty, fmt.Errorf("incorrect course page %d", i+1)
		}
		page, err := decodeCoursePage(body, AudienceUndergraduate)
		if err != nil || page == nil || (page.Code != 200 && page.Code != 0) {
			return empty, fmt.Errorf("invalid course page %d", i+1)
		}
		if i == 0 {
			stage.Total = page.Data.Total_
		}
		if page.Data.Total_ != stage.Total || len(page.Data.List) != min(onesystemPageSize, stage.Total-i*onesystemPageSize) {
			return empty, fmt.Errorf("incomplete course page %d", i+1)
		}
		for _, row := range page.Data.List {
			if row.CalendarID == nil || *row.CalendarID != calendar {
				return empty, errors.New("incorrect calendar in course archive")
			}
		}
		stage.Rows = append(stage.Rows, page.Data.List...)
	}
	if len(paths) != (stage.Total+onesystemPageSize-1)/onesystemPageSize {
		return empty, errors.New("incomplete course archive")
	}
	if err = validateTerm(stage, calendar, AudienceUndergraduate); err != nil {
		return empty, err
	}
	claim, err := pk.CreateFetchLogForAudience(AudienceUndergraduate, calendar)
	if err != nil {
		return empty, err
	}
	claim.LastCommittedPage = len(paths)
	claim.TotalPages = len(paths)
	claim.RowsWritten = len(stage.Rows)
	err = conn.Transaction(func(tx *gorm.DB) error {
		if err := pk.SaveFetchLogTx(tx, claim); err != nil {
			return err
		}
		return publishTerm(tx, claim, stage, true, &calendarSyncResult{})
	})
	if err != nil {
		now := time.Now()
		claim.Status = pk.FetchStatusFailed
		claim.FinishedAt = &now
		claim.ErrorMsg = "offline replay failed"
		return empty, errors.Join(err, pk.SaveFetchLog(claim))
	}
	InvalidateCatalogCache()
	return academy.Active(conn, string(AudienceUndergraduate), calendar)
}
