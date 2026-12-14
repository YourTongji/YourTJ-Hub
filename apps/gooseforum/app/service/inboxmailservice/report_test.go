package inboxmailservice

import (
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

func adminReport(db *gorm.DB, q ReportQuery, now time.Time) (Report, error) {
	out := Report{Runs: []RunProgress{}, AsOf: now.UTC()}
	c, err := reportScope(db, q.ID, q.Cursor)
	if err != nil {
		return out, err
	}
	return campaignReport(db, c, q.Cursor, now)
}

func TestInboxAdminReport(t *testing.T) { testInboxAdminReport(t, openDB(t)) }
func TestPostgreSQLInboxAdminReport(t *testing.T) {
	testInboxAdminReport(t, openInboxPostgres(t))
}

func testInboxAdminReport(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	now := time.Now().UTC().Truncate(time.Microsecond)
	for i := 1; i <= 7; i++ {
		if err := db.Create(&users.EntityComplete{Id: uint64(i), Username: fmt.Sprintf("reader%d", i), CreatedAt: now.Add(-time.Hour)}).Error; err != nil {
			t.Fatal(err)
		}
	}
	noRewards := createCampaign(t, db, "plain-report", basicCampaign(), now)
	empty, err := adminReport(db, ReportQuery{ID: noRewards.ID}, now)
	if err != nil || empty.Runs == nil || empty.Metrics.Claim != nil || empty.Metrics.Popup != nil || empty.Metrics.CTA != nil || empty.Metrics.Delivered != 0 {
		t.Fatal(empty, err)
	}
	if _, err := adminReport(db, ReportQuery{ID: 1234567}, now); !errors.Is(err, ErrCampaignNotFound) {
		t.Fatal(err)
	}
	if _, err := adminReport(db, ReportQuery{ID: 0}, now); !errors.Is(err, ErrInvalidCampaign) {
		t.Fatal(err)
	}
	seedBadge(t, db, "guide")
	seedBadge(t, db, "campus")
	spec := basicCampaign()
	spec.Presentation.PopupEnabled = true
	spec.Message.Blocks = []inboxmail.Block{block("action_card", `{"label":"Open","url":"/"}`)}
	spec.Attachments = []AttachmentInput{badgeInput(t, "gift", "guide"), badgeInput(t, "second", "campus")}
	end := now.Add(time.Hour)
	spec.Attachments[0].ExpiresAt = &end
	spec.Attachments[1].ExpiresAt = &end
	c := act(t, db, "publish", createCampaign(t, db, "report", spec, now), now)
	run, _ := readRunTask(t, db, c.ID)
	if err := db.Model(&run).Updates(map[string]any{
		"processed_count": 8, "delivered_count": 6, "skipped_count": 2, "cursor": "7", "status": "running",
		"lease_token": "secret-lease", "evaluation_at": now, "started_at": now,
	}).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&inboxmail.CampaignRunEntity{CampaignId: c.ID, RunNo: 2, Status: "failed", DeliveredCount: 6, FailedCount: 3, LastError: "sensitive payload"}).Error; err != nil {
		t.Fatal(err)
	}
	var as []inboxmail.CampaignAttachmentEntity
	if err := db.Where("campaign_id=?", c.ID).Order("id").Find(&as).Error; err != nil || len(as) != 2 {
		t.Fatal(as, err)
	}
	for i := 1; i <= 8; i++ {
		d := inboxmail.DeliveryEntity{CampaignId: c.ID, MessageVersionId: c.MessageVersionID, CampaignRunId: run.Id,
			UserId: uint64(i), DedupeKey: fmt.Sprintf("report-%d", i), ClaimState: "unclaimed", IsRead: i <= 3}
		if i <= 5 {
			d.FirstImpressionAt = &now
		}
		if i == 1 {
			d.FirstDismissedAt = &now
			d.FirstSnoozedAt = &now

			d.PopupState = "muted"
		}
		if i == 7 {
			d.Status = "failed"
		}
		if i == 8 {
			d.SourceType = "test"
		}
		if err := db.Create(&d).Error; err != nil {
			t.Fatal(err)
		}
		if i == 1 {
			if _, err := RecordCTA(db, 2, d.Id, now); !errors.Is(err, ErrMailNotFound) {
				t.Fatal("foreign CTA", err)
			}
			if changed, err := RecordCTA(db, 1, d.Id, now); err != nil || changed.Changed != 1 {
				t.Fatal("CTA", changed, err)
			}
			if changed, err := RecordCTA(db, 1, d.Id, now.Add(time.Minute)); err != nil || changed.Changed != 0 {
				t.Fatal("replay", changed, err)
			}
		}
		if i <= 2 {
			for j, a := range as {
				status, reason := "granted", ""
				if j == 1 {
					status = "already_owned"
					if i == 2 {
						status, reason = "failed", "grant_failed"
					}
				}
				cl := inboxmail.ClaimEntity{CampaignId: c.ID, UserId: d.UserId, DeliveryId: d.Id, AttachmentId: a.Id, Handler: a.Handler,
					Status: status, LastError: reason, SourceKey: inboxmail.ClaimSourceKey(d.Id, a.Id)}
				if err := db.Create(&cl).Error; err != nil {
					t.Fatal(err)
				}
			}
		}
		if i == 2 {
			small, err := adminReport(db, ReportQuery{ID: c.ID}, now)
			if err != nil || small.Metrics.Read.Rate != nil || small.Metrics.Delivered != 2 {
				t.Fatal(small, err)
			}
		}
	}
	report, err := adminReport(db, ReportQuery{ID: c.ID}, now)
	if err != nil || len(report.Runs) != 2 || report.Runs[0].Failed != 3 || report.Runs[1].Scanned != 8 || report.Runs[1].Deduped != 2 || report.Runs[1].Cursor != "7" || report.Runs[1].EvaluationAt == nil {
		t.Fatal(report, err)
	}
	encoded, err := json.Marshal(report)
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(encoded), "secret-lease") || strings.Contains(string(encoded), "sensitive") {
		t.Fatal(string(encoded))
	}
	m := report.Metrics
	check := func(name string, v *Metric, num, den int64) {
		t.Helper()
		if v == nil || v.Count != num || v.Base != den || v.Rate == nil || *v.Rate != float64(num)/float64(den) {
			t.Fatalf("%s: %+v want %d/%d", name, v, num, den)
		}
	}
	if m.Delivered != 6 {
		t.Fatalf("retry added deliveries: %d", m.Delivered)
	}
	check("read", &m.Read, 3, 6)
	check("popup", m.Popup, 5, 6)
	check("dismiss", m.Dismiss, 1, 5)
	check("snooze", m.Snooze, 1, 5)
	check("cta", m.CTA, 1, 6)
	check("claim", m.Claim, 2, 6)
	check("full", m.FullClaim, 1, 6)
	check("expired", m.ExpiredUnclaimed, 0, 6)
	if err := db.Model(&run).Update("processed_count", 9).Error; err != nil {
		t.Fatal(err)
	}
	after, err := adminReport(db, ReportQuery{ID: c.ID, Cursor: report.Runs[0].ID}, end)
	if err != nil || len(after.Runs) != 1 || after.Runs[0].Scanned != 9 {
		t.Fatal(after, err)
	}
	check("expired (no visit)", after.Metrics.ExpiredUnclaimed, 4, 6)
	rec, err := findRecipient(db, RecipientQuery{ID: c.ID, Username: "reader2"}, now)
	if err != nil || rec.UserID != 2 || rec.Audience != "matches" || len(rec.Deliveries) != 1 {
		t.Fatal(rec, err)
	}
	d := rec.Deliveries[0]
	if !d.IsRead || len(d.Claims) != 2 || d.Claims[1].LastError != "grant_failed" || d.Claims[1].SourceKey != inboxmail.ClaimSourceKey(d.ID, as[1].Id) || d.ClaimState != "partial" {
		t.Fatal(d)
	}
	rec, err = findRecipient(db, RecipientQuery{ID: c.ID, UserID: 1}, now)
	if err != nil || len(rec.Deliveries) != 1 || rec.Deliveries[0].PopupState != "muted" || rec.Deliveries[0].ClaimState != "claimed" {
		t.Fatal(rec, err)
	}
	rec, err = findRecipient(db, RecipientQuery{ID: noRewards.ID, UserID: 1}, now)
	if err != nil || rec.Deliveries == nil || len(rec.Deliveries) != 0 {
		t.Fatal(rec, err)
	}
	for _, q := range []RecipientQuery{{ID: c.ID}, {ID: c.ID, UserID: 1, Username: "reader1"}, {ID: c.ID, Username: "   "}} {
		if _, err := findRecipient(db, q, now); !errors.Is(err, ErrInvalidCampaign) {
			t.Fatal(q, err)
		}
	}
	if _, err := findRecipient(db, RecipientQuery{ID: c.ID, Username: "reader%"}, now); !errors.Is(err, ErrCampaignNotFound) {
		t.Fatal(err)
	}
}

func TestInboxReportPrivateWindow(t *testing.T) {
	db := openDB(t)
	migrateCampaigns(t, db)
	now := time.Now().UTC()
	accounts := []users.EntityComplete{
		{Id: 11, Username: "viewer", CreatedAt: now.Add(-time.Hour)},
		{Id: 12, Username: "bot", ActorType: users.ActorTypeBot, CreatedAt: now.Add(-time.Hour)},
	}
	if err := db.Create(&accounts).Error; err != nil {
		t.Fatal(err)
	}
	spec := basicCampaign()
	spec.Audience = inboxmail.AudienceSpec{Kind: "filter", Payload: json.RawMessage(`{"where":{"field":"user_id","op":"eq","value":12}}`)}
	campaign := createCampaign(t, db, "private-report", spec, now)
	runs := make([]inboxmail.CampaignRunEntity, reportPageSize+1)
	deliveries := make([]inboxmail.DeliveryEntity, len(runs))
	for i := range runs {
		runs[i] = inboxmail.CampaignRunEntity{CampaignId: campaign.ID, RunNo: i + 1}
		deliveries[i] = inboxmail.DeliveryEntity{CampaignId: campaign.ID, MessageVersionId: campaign.MessageVersionID,
			UserId: 11, SourceType: "trigger", DedupeKey: fmt.Sprintf("event-%d", i)}
	}
	if err := db.Create(&runs).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&deliveries).Error; err != nil {
		t.Fatal(err)
	}
	first, err := adminReport(db, ReportQuery{ID: campaign.ID}, now)
	if err != nil || first.CreatedBy != 7 || first.UpdatedBy != 7 || len(first.Runs) != reportPageSize || first.NextCursor != runs[1].Id || first.Metrics.Claim != nil || first.Metrics.Read.Rate == nil || *first.Metrics.Read.Rate != 0 {
		t.Fatal(first, err)
	}
	next, err := adminReport(db, ReportQuery{ID: campaign.ID, Cursor: first.NextCursor}, now)
	if err != nil || len(next.Runs) != 1 || next.NextCursor != 0 || next.Runs[0].ID != runs[0].Id || next.Metrics.Delivered != int64(len(runs)) {
		t.Fatal(next, err)
	}
	q := RecipientQuery{ID: campaign.ID, UserID: 11}
	account, err := findRecipient(db, q, now)
	if err != nil || account.Audience != "excluded_filter" || len(account.Deliveries) != reportPageSize || account.NextCursor != deliveries[1].Id || account.Deliveries[0].Claims == nil {
		t.Fatal(account, err)
	}
	q.Cursor = account.NextCursor
	account, err = findRecipient(db, q, now)
	if err != nil || len(account.Deliveries) != 1 || account.NextCursor != 0 || account.Deliveries[0].ID != deliveries[0].Id {
		t.Fatal(account, err)
	}
	bot, err := findRecipient(db, RecipientQuery{ID: campaign.ID, Username: "bot"}, now)
	if err != nil || bot.Audience != "excluded_actor" || len(bot.Deliveries) != 0 {
		t.Fatal(bot, err)
	}
}
