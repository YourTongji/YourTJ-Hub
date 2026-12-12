package routes

import (
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/badgeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

func TestInboxCampaignAdminContract(t *testing.T) {
	const prefix = "/api/admin/inbox-mail/campaigns/"
	db, router := setupInboxMailContract(t)
	if err := db.AutoMigrate(inboxmail.AllModels()...); err != nil {
		t.Fatal(err)
	}
	admin := createContractAdmin(t, db)
	token := contractSessionToken(t, admin)
	for _, op := range []string{"create", "update", "publish", "pause", "resume", "cancel", "retract", "list", "options", "detail", "test-send", "report", "recipient"} {
		assertInteractionUnauthenticated(t, router, prefix+op, "{}", "auth-required.json")
		assertAdminOpsPermissionDenied(t, db, router, prefix+op, "admin-agent-create-permission-denied.json")
	}
	call := func(action, body string, status int) contractEnvelope {
		t.Helper()
		rec := serveJSON(router, prefix+action, body, token)
		if rec.Code != status {
			t.Fatalf("%s: got %d want %d, %s", action, rec.Code, status, rec.Body)
		}
		return decodeContractEnvelope(t, rec)
	}
	spec := fmt.Sprintf(`{"name":"test","message":{"title":"Welcome"},"scheduleType":"immediate","audience":{"kind":"filter","payload":{"where":{"field":"user_id","op":"eq","value":%d}}}}`, admin.Id)
	assertFixtureEnvelope(t, call("create", `{"sender":"other"}`, 400), contractFixture(t, "parse-failed.json"))
	assertFixtureEnvelope(t, call("create", `{"spec":{"name":"test"}}`, 400), contractFixture(t, "invalid-params.json"))
	assertFixtureEnvelope(t, call("pause", `{"id":999999999999,"revision":1,"confirmHash":"`+strings.Repeat("a", 64)+`"}`, 404), contractFixture(t, "inbox-not-found.json"))
	for _, tc := range []struct{ handler, payload, fixture string }{
		{"points", `{}`, "unsupported-reward"},
		{"badge", `{"badgeCode":"#"}`, "invalid-reward"},
	} {
		att := fmt.Sprintf(`,"attachments":[{"key":"gift","name":"draft","handler":%q,"payload":%s}]}`, tc.handler, tc.payload)
		assertFixtureEnvelope(t, call("create", `{"requestId":"reward","spec":`+strings.TrimSuffix(spec, "}")+att+`}`, 400), contractFixture(t, "inbox-"+tc.fixture+".json"))
	}
	var current inboxmailservice.CampaignReceipt
	success := func(action, body, expected string) {
		t.Helper()
		envelope := call(action, body, http.StatusOK)
		if err := json.Unmarshal(envelope.Result, &current); err != nil {
			t.Fatal(err)
		}
		if current.ID == 0 || current.MessageVersionID == 0 || len(current.ConfigHash) != 64 || current.Status != expected {
			t.Fatalf("bad response: %v", current)
		}
		var fields map[string]json.RawMessage
		if err := json.Unmarshal(envelope.Result, &fields); err != nil {
			t.Fatal(err)
		}
		fields["id"] = json.RawMessage("1")
		fields["messageVersionId"] = json.RawMessage("42")
		fields["configHash"] = json.RawMessage(`"` + strings.Repeat("a", 64) + `"`)
		normalized, err := json.Marshal(fields)
		if err != nil {
			t.Fatal(err)
		}
		envelope.Result = normalized
		assertFixtureEnvelope(t, envelope, contractFixture(t, "inbox-campaign-"+action+".json"))
	}
	success("create", `{"requestId":"welcome","spec":`+spec+`}`, "draft")
	update := fmt.Sprintf(`{"id":%d,"revision":1,"spec":%s}`, current.ID, strings.ReplaceAll(spec, "Welcome", "Edited"))
	success("update", update, "draft")
	command := func() string {
		return fmt.Sprintf(`{"id":%d,"revision":%d,"confirmHash":"%s"}`, current.ID, current.Revision, current.ConfigHash)
	}
	publish := command()
	if err := db.AutoMigrate(&badges.Entity{}); err != nil {
		t.Fatal(err)
	}
	badgeservice.InvalidateDefinitions()
	t.Cleanup(badgeservice.InvalidateDefinitions)
	var opts inboxmailservice.ComposerOptions
	if err := json.Unmarshal(call("options", "{}", 200).Result, &opts); err != nil || opts.Sender != "official" || len(opts.Fields) != len(inboxmailservice.AudienceFields()) || len(opts.Badges) == 0 {
		t.Fatal(opts, err)
	}
	var record inboxmailservice.CampaignRecord
	if err := json.Unmarshal(call("detail", fmt.Sprintf(`{"id":%d}`, current.ID), 200).Result, &record); err != nil || record.Receipt != current || record.Spec.Message.Title != "Edited" || record.VersionNo < 1 {
		t.Fatal(record, err)
	}
	var page inboxmailservice.CampaignPage
	if err := json.Unmarshal(call("list", "{}", 200).Result, &page); err != nil || len(page.Items) != 1 || page.Items[0].ID != current.ID {
		t.Fatal(page, err)
	}
	var sample inboxmailservice.TestReceipt
	if err := json.Unmarshal(call("test-send", publish, 200).Result, &sample); err != nil || !sample.DryRun || sample.DeliveryID == 0 {
		t.Fatal(sample, err)
	}
	assertFixtureEnvelope(t, call("test-send", `{"userId":1}`, 400), contractFixture(t, "parse-failed.json"))
	assertFixtureEnvelope(t, call("detail", `{"id":9999999}`, 404), contractFixture(t, "inbox-not-found.json"))
	success("publish", publish, "running")
	success("publish", publish, "running")
	assertFixtureEnvelope(t, call("update", update, 409), contractFixture(t, "inbox-conflict.json"))
	var report inboxmailservice.Report
	if err := json.Unmarshal(call("report", fmt.Sprintf(`{"id":%d}`, current.ID), 200).Result, &report); err != nil || report.Receipt.ID != current.ID || len(report.Runs) != 1 || report.Metrics.Delivered != 0 || report.Metrics.Claim != nil {
		t.Fatal(report, err)
	}
	var recipient inboxmailservice.RecipientReport
	if err := json.Unmarshal(call("recipient", fmt.Sprintf(`{"id":%d,"userId":%d}`, current.ID, admin.Id), 200).Result, &recipient); err != nil || recipient.UserID != admin.Id || len(recipient.Deliveries) != 0 || recipient.Audience != "matches" {
		t.Fatal(recipient, err)
	}
	assertFixtureEnvelope(t, call("recipient", fmt.Sprintf(`{"id":%d}`, current.ID), 400), contractFixture(t, "invalid-params.json"))
	assertFixtureEnvelope(t, call("report", `{"id":9999999}`, 404), contractFixture(t, "inbox-not-found.json"))
	assertFixtureEnvelope(t, call("recipient", `{"id":1,"export":true}`, 400), contractFixture(t, "parse-failed.json"))
	success("pause", command(), "paused")
	success("resume", command(), "running")
	success("cancel", command(), "cancelled")
	success("retract", command(), "cancelled")
	var n int64
	if err := db.Model(&inboxmail.DeliveryEntity{}).Where("campaign_id=?", current.ID).Count(&n).Error; err != nil || n != 0 {
		t.Fatalf("HTTP wrote %d deliveries: %v", n, err)
	}
}

func TestInboxTriggerRequestContract(t *testing.T) {
	db, router := setupInboxMailContract(t)
	if err := db.AutoMigrate(inboxmail.AllModels()...); err != nil {
		t.Fatal(err)
	}
	token := contractSessionToken(t, createContractAdmin(t, db))
	for _, tc := range []struct {
		event string
		code  int
	}{{"user.unknown", 400}, {"user.signup", 200}} {
		body := fmt.Sprintf(`{"requestId":"event","spec":{"name":"welcome","message":{"title":"Hello"},"audience":{"kind":"all"},"scheduleType":"event","trigger":{"event":%q,"schemaVersion":1}}}`, tc.event)
		rec := serveJSON(router, "/api/admin/inbox-mail/campaigns/create", body, token)
		if rec.Code != tc.code {
			t.Fatalf("event %s: %d %s", tc.event, rec.Code, rec.Body)
		}
		if tc.code == 400 {
			assertFixtureEnvelope(t, decodeContractEnvelope(t, rec), contractFixture(t, "invalid-params.json"))
		}
	}
}
