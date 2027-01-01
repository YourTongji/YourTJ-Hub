package routes

import (
	"encoding/json"
	"net/http"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

func TestInboxMailboxHTTPContract(t *testing.T) {
	const prefix = "/api/inbox-mail/"
	db, router := setupNotificationChatContractTest(t)
	registerInboxMailRoutes(router.Group("/api", middleware.CSRFProtection, middleware.JWTAuthCheck))
	if err := ensureContractTables(db, inboxmail.AllModels()...); err != nil {
		t.Fatal(err)
	}
	owner := createHTTPContractUser(t, db, contractTestID())
	other := createHTTPContractUser(t, db, contractTestID())
	token := contractSessionToken(t, owner)
	outsider := contractSessionToken(t, other)
	v, err := inboxmailservice.PublishMessage(db, "notice", "notice", inboxmail.VersionContent{Title: "公告", Summary: "新信"}, owner.Id)
	if err != nil {
		t.Fatal(err)
	}
	c := inboxmail.CampaignEntity{MessageVersionId: v.Id, Status: "completed"}
	if err := db.Create(&c).Error; err != nil {
		t.Fatal(err)
	}
	call := func(session, action, body string, status int, fixture string) {
		t.Helper()
		rec := serveJSON(router, prefix+action, body, session)
		if rec.Code != status {
			t.Fatalf("%s: got %d want %d %s", action, rec.Code, status, rec.Body)
		}
		if fixture != "" {
			assertFixtureEnvelope(t, decodeContractEnvelope(t, rec), contractFixture(t, fixture+".json"))
		}
	}
	checkSignals := func(want int64) {
		t.Helper()
		rec := serveAuthSecurityJSON(router, http.MethodGet, "/api/forum/unread-status", "", token)
		var signals struct {
			InboxMail   *bool  `json:"inboxMail"`
			UnreadCount *int64 `json:"unreadCount"`
			Claimable   *bool  `json:"claimable"`
		}
		if err := json.Unmarshal(decodeContractEnvelope(t, rec).Result, &signals); err != nil || signals.InboxMail == nil || *signals.InboxMail != (want > 0) || signals.UnreadCount == nil || *signals.UnreadCount != want || signals.Claimable == nil || *signals.Claimable {
			t.Fatalf("mail signals %s: %v", rec.Body, err)
		}
	}
	checkSignals(0)
	d := inboxmail.DeliveryEntity{Id: 7201, MessageVersionId: v.Id, CampaignId: c.Id, UserId: owner.Id, DedupeKey: "test-mail", CreatedAt: time.Date(2026, 1, 2, 3, 4, 5, 0, time.UTC)}
	if err := db.Create(&d).Error; err != nil {
		t.Fatal(err)
	}
	const body = `{"deliveryId":7201}`
	for _, action := range []string{"detail", "read", "archive", "unarchive", "read-all", "list", "cta"} {
		assertInteractionUnauthenticated(t, router, prefix+action, "{}", "auth-required.json")
		call(token, action, `{"userId":5}`, 400, "parse-failed")
		if action != "list" && action != "detail" {
			assertInteractionForbidden(t, db, router, prefix+action, "{}", "account-frozen.json")
		}
		if action != "read-all" && action != "list" {
			call(outsider, action, body, 404, "inbox-not-found")
		}
	}
	call(token, "cta", body, 400, "invalid-params")
	call(outsider, "read-all", "{}", 200, "")
	call(token, "list", "{}", 200, "inbox-mail-page")
	call(token, "detail", body, 200, "inbox-mail-content")
	checkSignals(1)
	call(token, "archive", body, 200, "inbox-mail-change")
	checkSignals(0)
	call(token, "unarchive", body, 200, "inbox-mail-change")
	checkSignals(1)
	call(token, "read-all", "{}", 200, "inbox-mail-change")
	checkSignals(0)
	call(token, "read", body, 200, "")
	call(token, "list", `{"filter":"other"}`, 400, "invalid-params")
	call(token, "detail", "{}", 400, "invalid-params")
	deadline := time.Date(2099, 1, 2, 3, 4, 5, 0, time.UTC)
	attachment := inboxmail.CampaignAttachmentEntity{Id: 74, CampaignId: c.Id, AttachmentKey: "welcome", Handler: "badge", Name: "欢迎徽章", Description: "欢迎加入", IconUrl: "/file/gift.png", ExpiresAt: &deadline, Payload: json.RawMessage(`{"badgeCode":"internal"}`)}
	if err := db.Create(&attachment).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Model(&d).Updates(map[string]any{"is_read": false, "claim_state": "unclaimed"}).Error; err != nil {
		t.Fatal(err)
	}
	call(token, "detail", body, 200, "inbox-mail-rewards")
	if err := ensureContractTables(db, &badges.Entity{}, &userBadges.Entity{}); err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&badges.Entity{Code: "internal", Name: "renamed", Type: badges.TypeCustom, GrantMode: badges.GrantModeManual, IsEnabled: true}).Error; err != nil {
		t.Fatal(err)
	}
	assertInteractionUnauthenticated(t, router, prefix+"claim-all", body, "auth-required.json")
	assertInteractionForbidden(t, db, router, prefix+"claim-all", body, "account-frozen.json")
	call(outsider, "claim-all", body, 403, "inbox-claim-denied")
	call(outsider, "claim-all", `{"deliveryId":990000}`, 403, "inbox-claim-denied")
	call(token, "claim-all", `{"deliveryId":7201,"userId":1}`, 400, "parse-failed")
	call(token, "claim-all", "{}", 400, "invalid-params")
	call(token, "claim-all", body, 200, "inbox-claim-all")
	call(token, "claim-all", body, 200, "inbox-claim-all")
	checkSignals(1)
	// Model a lost response where only the first grant committed before
	// delivery expiry. Reading its receipt cannot grant the other attachment.
	second := attachment
	second.Id, second.AttachmentKey, second.Name, second.Description = 75, "second", "纪念徽章", "纪念活动"
	if err := db.Create(&second).Error; err != nil {
		t.Fatal(err)
	}
	past := time.Date(2025, 1, 2, 3, 4, 5, 0, time.UTC)
	if err := db.Model(&d).Update("expires_at", past).Error; err != nil {
		t.Fatal(err)
	}
	call(token, "claim-all", body, 200, "inbox-claim-expired-receipt")
	call(outsider, "claim-all", body, 403, "inbox-claim-denied")
	call(token, "detail", body, 404, "inbox-not-found")
	if err := db.Model(&c).Update("retracted_at", past).Error; err != nil {
		t.Fatal(err)
	}
	call(token, "claim-all", body, 403, "inbox-claim-denied")
	checkSignals(0)
}

func TestInboxPopupHTTPContract(t *testing.T) {
	const prefix = "/api/inbox-mail/"
	db, router := setupNotificationChatContractTest(t)
	registerInboxMailRoutes(router.Group("/api", middleware.CSRFProtection, middleware.JWTAuthCheck))
	if err := ensureContractTables(db, inboxmail.AllModels()...); err != nil {
		t.Fatal(err)
	}
	owner := createHTTPContractUser(t, db, contractTestID())
	token := contractSessionToken(t, owner)
	outsider := contractSessionToken(t, createHTTPContractUser(t, db, contractTestID()))
	v, err := inboxmailservice.PublishMessage(db, "popup", "notice", inboxmail.VersionContent{Title: "公告", Summary: "新信"}, owner.Id)
	if err != nil {
		t.Fatal(err)
	}
	c := inboxmail.CampaignEntity{MessageVersionId: v.Id, Status: "completed", Presentation: inboxmail.PresentationSpec{PopupEnabled: true, SnoozeDays: 1}}
	if err := db.Create(&c).Error; err != nil {
		t.Fatal(err)
	}
	const id = 9223372036854775806
	d := inboxmail.DeliveryEntity{Id: id, MessageVersionId: v.Id, CampaignId: c.Id, UserId: owner.Id, DedupeKey: "popup-large", CreatedAt: time.Date(2026, 1, 2, 3, 4, 5, 0, time.UTC)}
	if err := db.Create(&d).Error; err != nil {
		t.Fatal(err)
	}
	call := func(session, path, body string, status int, fixture string) {
		t.Helper()
		rec := serveJSON(router, prefix+path, body, session)
		if rec.Code != status {
			t.Fatalf("%s: got %d want %d %s", path, rec.Code, status, rec.Body)
		}
		if fixture != "" {
			assertFixtureEnvelope(t, decodeContractEnvelope(t, rec), contractFixture(t, fixture+".json"))
		}
	}
	for _, action := range []string{"popup-candidate", "popup-action"} {
		assertInteractionUnauthenticated(t, router, prefix+action, "{}", "auth-required.json")
		call(token, action, `{"userId":2}`, 400, "parse-failed")
		call(token, action, "{}", 400, "invalid-params")
	}
	assertInteractionForbidden(t, db, router, prefix+"popup-action", "{}", "account-frozen.json")
	const session = `{"session":"sample_session_173808"}`
	const impression = `{"deliveryId":"9223372036854775806","session":"sample_session_173808","action":"impression"}`
	call(token, "list", "{}", 200, "inbox-mail-large")
	call(token, "list", `{"cursor":"9223372036854775806"}`, 200, "inbox-mail-empty")
	call(token, "detail", `{"deliveryId":"9223372036854775806"}`, 200, "inbox-mail-large-detail")
	for _, bad := range []string{`9223372036854775806`, `"9223372036854775808"`, `"01"`, `"1e3"`, `-1`, `1.1`, `null`} {
		call(token, "detail", `{"deliveryId":`+bad+"}", 400, "parse-failed")
	}
	call(outsider, "popup-candidate", session, 200, "inbox-popup-empty")
	call(outsider, "popup-action", impression, 404, "inbox-not-found")
	call(token, "popup-candidate", session, 200, "inbox-popup-candidate")
	call(token, "popup-action", impression, 200, "inbox-popup-shown")
	call(token, "popup-action", impression, 200, "inbox-popup-replay")
	call(token, "popup-candidate", session, 200, "inbox-popup-empty")
	call(token, "popup-action", `{"deliveryId":"9223372036854775806","session":"sample_session_173808","action":"never_show"}`, 200, "inbox-popup-muted")
	call(token, "popup-candidate", `{"session":"other_session_173808"}`, 200, "inbox-popup-empty")
	call(token, "list", "{}", 200, "inbox-mail-large")
}
