package inboxmailservice

import (
	"errors"
	"math"
	"strings"
	"time"
	"unicode/utf8"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

type RecipientQuery struct {
	ID       uint64 `json:"id"`
	UserID   uint64 `json:"userId,omitempty"`
	Username string `json:"username,omitempty"`
	Cursor   uint64 `json:"cursor,omitempty"`
}

type RecipientReport struct {
	UserID      uint64         `json:"userId"`
	Username    string         `json:"username"`
	Audience    string         `json:"audience"`
	EvaluatedAt time.Time      `json:"evaluatedAt"`
	Deliveries  []DeliveryFact `json:"deliveries"`
	NextCursor  uint64         `json:"nextCursor,omitempty"`
}

type DeliveryFact struct {
	ID                uint64      `json:"id"`
	RunID             uint64      `json:"runId"`
	VersionID         uint64      `json:"versionId"`
	Status            string      `json:"status"`
	Source            string      `json:"source"`
	CreatedAt         time.Time   `json:"createdAt"`
	IsRead            bool        `json:"isRead"`
	ReadAt            *time.Time  `json:"readAt,omitempty"`
	Archived          bool        `json:"archived"`
	PopupState        string      `json:"popupState"`
	FirstImpressionAt *time.Time  `json:"firstImpressionAt,omitempty"`
	FirstCTAAt        *time.Time  `json:"firstCtaAt,omitempty"`
	SnoozeUntil       *time.Time  `json:"snoozeUntil,omitempty"`
	ClaimState        string      `json:"claimState"`
	Claims            []ClaimFact `json:"claims"`
}

type ClaimFact struct {
	Key       string     `json:"key"`
	Status    string     `json:"status"`
	SourceKey string     `json:"sourceKey"`
	LastError string     `json:"lastError,omitempty"`
	GrantedAt *time.Time `json:"grantedAt,omitempty"`
}

// No listing, prefixes or free-form predicates. Never return account fields
// used in a predicate. Current membership cannot reconstruct historical state.
func findRecipient(db *gorm.DB, q RecipientQuery, now time.Time) (RecipientReport, error) {
	out := RecipientReport{Deliveries: []DeliveryFact{}, EvaluatedAt: now.UTC()}
	q.Username = strings.TrimSpace(q.Username)
	if (q.UserID == 0) == (q.Username == "") || q.UserID > math.MaxInt64 || utf8.RuneCountInString(q.Username) > 64 {
		return out, ErrInvalidCampaign
	}
	c, err := reportScope(db, q.ID, q.Cursor)
	if err != nil {
		return out, err
	}
	var u users.EntityComplete
	query := db.Select("id,username,actor_type")
	if q.UserID != 0 {
		query = query.Where("id=?", q.UserID)
	} else {
		query = query.Where("username=?", q.Username)
	}
	err = query.Take(&u).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return out, ErrCampaignNotFound
	}
	if err != nil {
		return out, err
	}
	out.UserID, out.Username = u.Id, u.Username
	plan, err := CompileAudience(c.Audience, out.EvaluatedAt)
	if err != nil {
		return out, err
	}
	var matches int64
	if err := plan.eligible(db).Where("u.id=?", u.Id).Count(&matches).Error; err != nil {
		return out, err
	}
	switch {
	case matches > 0:
		out.Audience = "matches"
	case u.ActorType != users.ActorTypeHuman && !plan.includeBots:
		out.Audience = "excluded_actor"
	default:
		out.Audience = "excluded_filter"
	}
	query = db.Where("campaign_id=? AND user_id=? AND source_type<>?", c.Id, u.Id, inboxmail.DeliverySourceTest)
	if q.Cursor != 0 {
		query = query.Where("id<?", q.Cursor)
	}
	var rows []inboxmail.DeliveryEntity
	if err := query.Order("id DESC").Limit(reportPageSize + 1).Find(&rows).Error; err != nil {
		return out, err
	}
	if len(rows) > reportPageSize {
		rows = rows[:reportPageSize]
		out.NextCursor = rows[reportPageSize-1].Id
	}
	if len(rows) == 0 {
		return out, nil
	}
	ids := make([]uint64, 0, len(rows))
	for _, r := range rows {
		ids = append(ids, r.Id)
	}
	var attachments []inboxmail.CampaignAttachmentEntity
	if err := db.Select("id,attachment_key,expires_at").Where("campaign_id=?", c.Id).Order("sort_order,id").Find(&attachments).Error; err != nil {
		return out, err
	}
	var claims []inboxmail.ClaimEntity
	if err := db.Where("campaign_id=? AND user_id=? AND delivery_id IN ?", c.Id, u.Id, ids).Find(&claims).Error; err != nil {
		return out, err
	}
	byPair := make(map[[2]uint64]inboxmail.ClaimEntity, len(claims))
	for _, cl := range claims {
		byPair[[2]uint64{cl.DeliveryId, cl.AttachmentId}] = cl
	}
	for _, d := range rows {
		fact := DeliveryFact{ID: d.Id, RunID: d.CampaignRunId, VersionID: d.MessageVersionId, Source: d.SourceType, Status: d.Status,
			CreatedAt: d.CreatedAt, IsRead: d.IsRead, ReadAt: d.ReadAt, Archived: d.IsArchived, PopupState: d.PopupState,
			FirstImpressionAt: d.FirstImpressionAt, FirstCTAAt: d.FirstCTAAt, SnoozeUntil: d.PopupSnoozeUntil, Claims: []ClaimFact{}, ClaimState: inboxmail.ClaimStateNone}
		if d.Status == inboxmail.DeliveryStatusDelivered {
			states := make([]AttachmentView, 0, len(attachments))
			for _, a := range attachments {
				cl := byPair[[2]uint64{d.Id, a.Id}]
				status := cl.Status
				if status == "" {
					status = "unclaimed"
				}
				expires := earlierDeadline(earlierDeadline(c.ExpiresAt, d.ExpiresAt), a.ExpiresAt)
				if !inboxmail.IsSuccessfulClaimStatus(status) && expires != nil && !now.Before(*expires) {
					status = inboxmail.ClaimStatusExpired
				}
				line := ClaimFact{Key: a.AttachmentKey, Status: status, SourceKey: inboxmail.ClaimSourceKey(d.Id, a.Id), GrantedAt: cl.GrantedAt}
				if cl.LastError != "" {
					line.LastError = "grant_failed"
				}
				if cl.Id != 0 && cl.SourceKey != line.SourceKey {
					line.LastError = "source_mismatch"
				}
				states = append(states, AttachmentView{Status: status})
				fact.Claims = append(fact.Claims, line)
			}
			fact.ClaimState, _ = claimSummary(states)
		}
		out.Deliveries = append(out.Deliveries, fact)
	}
	return out, nil
}
