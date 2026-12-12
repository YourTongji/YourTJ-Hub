package routes

import (
	"encoding/json"
	"net/http"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

func TestInboxMailboxHTTPContract(t *testing.T) {
	const prefix = "/api/inbox-mail/"
	db, router := setupNotificationChatContractTest(t)
	registerInboxMailRoutes(router.Group("/api", middleware.CSRFProtection, middleware.JWTAuthCheck))
	if err := db.AutoMigrate(inboxmail.AllModels()...); err != nil {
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
	for _, action := range []string{"detail", "read", "archive", "unarchive", "read-all", "list"} {
		assertInteractionUnauthenticated(t, router, prefix+action, "{}", "auth-required.json")
		call(token, action, `{"userId":5}`, 400, "parse-failed")
		if action != "list" && action != "detail" {
			assertInteractionForbidden(t, db, router, prefix+action, "{}", "account-frozen.json")
		}
		if action != "read-all" && action != "list" {
			call(outsider, action, body, 404, "inbox-not-found")
		}
	}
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
}
