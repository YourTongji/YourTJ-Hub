package inboxmailservice

import (
	"errors"
	"math"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

const reportPageSize = 20
const minimumRateBase = 5

type ReportQuery struct {
	ID     uint64 `json:"id"`
	Cursor uint64 `json:"cursor"`
}

// Keep operational secrets (notably task lease tokens) out of the API.
type RunProgress struct {
	ID           uint64     `json:"id"`
	Number       int        `json:"number"`
	Status       string     `json:"status"`
	StartedAt    *time.Time `json:"startedAt,omitempty"`
	FinishedAt   *time.Time `json:"finishedAt,omitempty"`
	EvaluationAt *time.Time `json:"evaluationAt,omitempty"`
	Scanned      int64      `json:"scanned"`
	Created      int64      `json:"created"`
	Deduped      int64      `json:"deduped"`
	Failed       int64      `json:"failed"`
	Cursor       string     `json:"cursor"`
	LastError    string     `json:"lastError,omitempty"`
}

type Metric struct {
	Count int64    `json:"count"`
	Base  int64    `json:"base"`
	Rate  *float64 `json:"rate,omitempty"`
}

type CampaignMetrics struct {
	Delivered        int64   `json:"delivered"`
	Read             Metric  `json:"read"`
	Popup            *Metric `json:"popup,omitempty"`
	Dismiss          *Metric `json:"dismiss,omitempty"`
	Snooze           *Metric `json:"snooze,omitempty"`
	CTA              *Metric `json:"cta,omitempty"`
	Claim            *Metric `json:"claim,omitempty"`
	FullClaim        *Metric `json:"fullClaim,omitempty"`
	ExpiredUnclaimed *Metric `json:"expiredUnclaimed,omitempty"`
}

type Report struct {
	CreatedBy  uint64          `json:"createdBy"`
	UpdatedBy  uint64          `json:"updatedBy"`
	Receipt    CampaignReceipt `json:"receipt"`
	AsOf       time.Time       `json:"asOf"`
	Runs       []RunProgress   `json:"runs"`
	NextCursor uint64          `json:"nextCursor,omitempty"`
	Metrics    CampaignMetrics `json:"metrics"`
}

func reportScope(db *gorm.DB, id, cursor uint64) (inboxmail.CampaignEntity, error) {
	var c inboxmail.CampaignEntity
	if id == 0 || id > math.MaxInt64 || cursor > math.MaxInt64 {
		return c, ErrInvalidCampaign
	}
	err := db.Where("id=? AND status<>?", id, inboxmail.CampaignStatusTest).Take(&c).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return c, ErrCampaignNotFound
	}
	return c, err
}

// ReportView has two disjoint wire shapes. Publishers cannot query per-person
// interaction metrics or run cursors (which can contain recipient IDs).
type ReportView interface{ reportView() }

type PublisherReport struct {
	Receipt CampaignReceipt `json:"receipt"`
	AsOf    time.Time       `json:"asOf"`
	Runs    []PublisherRun  `json:"runs"`
}

type PublisherRun struct {
	Number  int    `json:"number"`
	Status  string `json:"status"`
	Scanned int64  `json:"scanned"`
	Created int64  `json:"created"`
	Deduped int64  `json:"deduped"`
	Failed  int64  `json:"failed"`
}

func (PublisherReport) reportView() {}
func (Report) reportView()          {}

// Use an allow-list query. Adding new fields to the admin report cannot
// silently widen the publisher response. Never query interaction totals here.
func publisherReport(db *gorm.DB, c inboxmail.CampaignEntity, now time.Time) (PublisherReport, error) {
	out := PublisherReport{Receipt: receipt(c), AsOf: now.UTC(), Runs: []PublisherRun{}}
	err := db.Model(&inboxmail.CampaignRunEntity{}).
		Select("run_no AS number,status,processed_count AS scanned,delivered_count AS created,skipped_count AS deduped,failed_count AS failed").
		Where("campaign_id=?", c.Id).Order("run_no DESC").Limit(reportPageSize).Scan(&out.Runs).Error
	return out, err
}

func adminReport(db *gorm.DB, q ReportQuery, now time.Time) (Report, error) {
	out := Report{Runs: []RunProgress{}, AsOf: now.UTC()}
	c, err := reportScope(db, q.ID, q.Cursor)
	if err != nil {
		return out, err
	}
	out.Receipt = receipt(c)
	out.CreatedBy, out.UpdatedBy = c.CreatedBy, c.UpdatedBy
	var runs []inboxmail.CampaignRunEntity
	query := db.Where("campaign_id=?", q.ID)
	if q.Cursor != 0 {
		query = query.Where("id<?", q.Cursor)
	}
	if err := query.Order("id DESC").Limit(reportPageSize + 1).Find(&runs).Error; err != nil {
		return out, err
	}
	if len(runs) > reportPageSize {
		runs = runs[:reportPageSize]
		out.NextCursor = runs[reportPageSize-1].Id
	}
	for _, r := range runs {
		p := RunProgress{ID: r.Id, Number: r.RunNo, Status: r.Status, StartedAt: r.StartedAt, FinishedAt: r.FinishedAt, EvaluationAt: r.EvaluationAt,
			Scanned: r.ProcessedCount, Created: r.DeliveredCount, Deduped: r.SkippedCount, Failed: r.FailedCount, Cursor: r.Cursor}
		switch r.LastError {
		case "":
		case "inbox: invalid dispatch configuration":
			p.LastError = "invalid_configuration"
		default:
			p.LastError = "dispatch_failed"
		}
		out.Runs = append(out.Runs, p)
	}
	out.Metrics, err = campaignMetrics(db, c, out.AsOf)
	return out, err
}

func metric(count, base int64) *Metric {
	m := &Metric{Count: count, Base: base}
	if base >= minimumRateBase {
		ratio := float64(count) / float64(base)
		m.Rate = &ratio
	}
	return m
}

func hasAction(v inboxmail.MessageVersionEntity) bool {
	for _, b := range v.Blocks {
		if b.Type == "action_card" && validBlock(b) {
			return true
		}
	}
	return false
}

// Count at delivery grain, never by adding run counters. Collapse successful
// claims before joining, so a second attachment cannot double the read count.
// All deliveries in a campaign reference the same frozen attachment set.
func campaignMetrics(db *gorm.DB, c inboxmail.CampaignEntity, now time.Time) (CampaignMetrics, error) {
	var m CampaignMetrics
	var v inboxmail.MessageVersionEntity
	if err := db.Select("blocks").Where("id=?", c.MessageVersionId).Take(&v).Error; err != nil {
		return m, err
	}
	var attachments []inboxmail.CampaignAttachmentEntity
	if err := db.Select("id,expires_at").Where("campaign_id=?", c.Id).Find(&attachments).Error; err != nil {
		return m, err
	}
	var totals struct{ Delivered, Opened, Popup, Dismissed, Snoozed, Clicked, Claimed, FullCount, Expired int64 }
	sql := `COUNT(*) AS delivered, COUNT(CASE WHEN d.is_read THEN 1 END) AS opened,
        COUNT(d.first_impression_at) AS popup,
        COUNT(CASE WHEN d.first_impression_at IS NOT NULL THEN d.first_dismissed_at END) AS dismissed,
        COUNT(CASE WHEN d.first_impression_at IS NOT NULL THEN d.first_snoozed_at END) AS snoozed,
        COUNT(d.first_cta_at) AS clicked`
	var args []any
	query := db.Table("inbox_delivery AS d").
		Where("d.campaign_id=? AND d.status=? AND d.source_type<>?", c.Id, inboxmail.DeliveryStatusDelivered, inboxmail.DeliverySourceTest)
	if len(attachments) > 0 {
		// Expiry is a clock fact, even when the user never tried to claim.
		allExpired := true
		for _, a := range attachments {
			if end := earlierDeadline(c.ExpiresAt, a.ExpiresAt); end == nil || now.Before(*end) {
				allExpired = false
				break
			}
		}
		success := db.Model(&inboxmail.ClaimEntity{}).Select("delivery_id, user_id, COUNT(*) AS n").
			Where("campaign_id=? AND status IN ?", c.Id, []string{inboxmail.ClaimStatusGranted, inboxmail.ClaimStatusAlreadyOwned}).
			Group("delivery_id, user_id")
		query = query.Joins("LEFT JOIN (?) AS ok ON ok.delivery_id=d.id AND ok.user_id=d.user_id", success)
		sql += `, COUNT(ok.n) AS claimed, COUNT(CASE WHEN ok.n=? THEN 1 END) AS full_count,
            COUNT(CASE WHEN ok.n IS NULL AND (? OR d.expires_at<=?) THEN 1 END) AS expired`
		args = []any{len(attachments), allExpired, now}
	}
	if err := query.Select(sql, args...).Scan(&totals).Error; err != nil {
		return m, err
	}
	m.Delivered = totals.Delivered
	m.Read = *metric(totals.Opened, m.Delivered)
	if c.Presentation.PopupEnabled {
		m.Popup = metric(totals.Popup, m.Delivered)
		m.Dismiss = metric(totals.Dismissed, totals.Popup)
		m.Snooze = metric(totals.Snoozed, totals.Popup)
	}
	if hasAction(v) {
		m.CTA = metric(totals.Clicked, m.Delivered)
	}
	if len(attachments) > 0 {
		m.Claim = metric(totals.Claimed, m.Delivered)
		m.FullClaim = metric(totals.FullCount, m.Delivered)
		m.ExpiredUnclaimed = metric(totals.Expired, m.Delivered)
	}
	return m, nil
}
