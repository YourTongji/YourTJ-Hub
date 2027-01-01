package routes

import (
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/badgeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
)

func TestInboxCampaignAdminContract(t *testing.T) {
	const prefix = "/api/admin/inbox-mail/campaigns/"
	db, router := setupInboxMailContract(t)
	if err := ensureContractTables(db, inboxmail.AllModels()...); err != nil {
		t.Fatal(err)
	}
	admin := createContractAdmin(t, db)
	token := contractSessionToken(t, admin)
	for _, op := range []string{"create", "update", "publish", "pause", "resume", "cancel", "retract", "list", "options", "detail", "test-send", "prepare", "report", "recipient"} {
		assertInteractionUnauthenticated(t, router, prefix+op, "{}", "auth-required.json")
		assertAdminOpsPermissionDenied(t, db, router, prefix+op, "permission-denied.json")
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
	if err := ensureContractTables(db, &badges.Entity{}); err != nil {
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
	assertFixtureEnvelope(t, call("publish", publish, 409), contractFixture(t, "inbox-conflict.json"))
	accepted := func(action string) string {
		t.Helper()
		var review inboxmailservice.Confirmation
		body := strings.TrimSuffix(command(), "}") + fmt.Sprintf(`,"action":%q}`, action)
		if err := json.Unmarshal(call("prepare", body, 200).Result, &review); err != nil || len(review.Token) != 64 || review.ExpiresAt.IsZero() {
			t.Fatal("confirmation missing", err)
		}
		return strings.TrimSuffix(command(), "}") + fmt.Sprintf(`,"token":%q}`, review.Token)
	}
	publish = accepted("publish")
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
	success("pause", accepted("pause"), "paused")
	success("resume", accepted("resume"), "running")
	success("cancel", accepted("cancel"), "cancelled")
	success("retract", accepted("retract"), "cancelled")
	var n int64
	if err := db.Model(&inboxmail.DeliveryEntity{}).Where("campaign_id=?", current.ID).Count(&n).Error; err != nil || n != 0 {
		t.Fatalf("HTTP wrote %d deliveries: %v", n, err)
	}
}

func TestInboxTriggerRequestContract(t *testing.T) {
	db, router := setupInboxMailContract(t)
	if err := ensureContractTables(db, inboxmail.AllModels()...); err != nil {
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

func TestInboxCampaignRoleBoundaries(t *testing.T) {
	const prefix = "/api/admin/inbox-mail/"
	db, router := setupInboxMailContract(t)
	if err := ensureContractTables(db, append(inboxmail.AllModels(), &badges.Entity{})...); err != nil {
		t.Fatal(err)
	}
	session := func(p permission.Enum) string {
		user := createHTTPContractUser(t, db, contractTestID())
		grantContractPermission(t, db, user.Id, p)
		return contractSessionToken(t, user)
	}
	editor, other, manager, admin := session(permission.PageManager), session(permission.PageManager), session(permission.SiteManager), session(permission.Admin)
	call := func(who, path, body string, code int) contractEnvelope {
		t.Helper()
		res := serveJSON(router, prefix+path, body, who)
		if res.Code != code {
			t.Fatalf("%s: got %d want %d", path, res.Code, code)
		}
		return decodeContractEnvelope(t, res)
	}
	var options inboxmailservice.ComposerOptions
	if err := json.Unmarshal(call(editor, "campaigns/options", "{}", 200).Result, &options); err != nil || options.Sender != "official" {
		t.Fatal("invalid sender", err)
	}
	for _, f := range options.Fields {
		if f.Privacy == "restricted" || f.Privacy == "balance" {
			t.Fatal("field exposed", f.Key)
		}
	}
	spec := `{"name":"ordinary","message":{"title":"New letter"},"scheduleType":"immediate","audience":{"kind":"all"}}`
	create := func(spec string) string { return `{"requestId":"letter","spec":` + spec + `}` }
	for _, name := range []string{"sender", "senderId", "avatar", "frequencyOverride"} {
		call(admin, "campaigns/create", create(strings.TrimSuffix(spec, "}")+`,"`+name+`":"fake"}`), 400)
	}
	var c inboxmailservice.CampaignReceipt
	if err := json.Unmarshal(call(editor, "campaigns/create", create(spec), 200).Result, &c); err != nil || c.ID == 0 {
		t.Fatal(err)
	}
	id := fmt.Sprintf(`{"id":%d}`, c.ID)
	call(editor, "campaigns/detail", id, 200)
	call(other, "campaigns/detail", id, 403)
	call(manager, "campaigns/detail", id, 200)
	cmd := fmt.Sprintf(`{"id":%d,"revision":1,"confirmHash":"%s"`, c.ID, c.ConfigHash)
	for _, route := range []string{"prepare", "publish", "pause", "resume", "retract", "cancel", "report", "recipient"} {
		call(editor, "campaigns/"+route, cmd+"}", 403)
	}
	call(manager, "campaigns/recipient", id, 403)
	// One reader is enough to identify an individual's action if even a
	// numerator or denominator escapes the publisher projection.
	run := inboxmail.CampaignRunEntity{CampaignId: c.ID, RunNo: 1, Status: "completed", ProcessedCount: 1, DeliveredCount: 1, Cursor: "private-recipient-918", LastError: "private-error"}
	if err := db.Create(&run).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&inboxmail.DeliveryEntity{CampaignId: c.ID, MessageVersionId: c.MessageVersionID, UserId: 918, IsRead: true, DedupeKey: "report-private"}).Error; err != nil {
		t.Fatal(err)
	}
	limited := call(manager, "campaigns/report", id, 200).Result
	var summary map[string]json.RawMessage
	if err := json.Unmarshal(limited, &summary); err != nil || len(summary) != 3 || summary["asOf"] == nil || summary["receipt"] == nil || summary["runs"] == nil {
		t.Fatalf("publisher fields leaked: %s (%v)", limited, err)
	}
	var progress []map[string]json.RawMessage
	if err := json.Unmarshal(summary["runs"], &progress); err != nil || len(progress) != 1 || len(progress[0]) != 6 {
		t.Fatalf("run projection: %s", limited)
	}
	for _, field := range []string{"number", "status", "scanned", "created", "deduped", "failed"} {
		if progress[0][field] == nil {
			t.Fatalf("missing %s in %s", field, limited)
		}
	}
	if string(progress[0]["created"]) != "1" {
		t.Fatalf("wrong progress: %s", limited)
	}
	call(manager, "campaigns/report", fmt.Sprintf(`{"id":%d,"cursor":10}`, c.ID), 403)
	var full inboxmailservice.Report
	if err := json.Unmarshal(call(admin, "campaigns/report", id, 200).Result, &full); err != nil || full.Metrics.Read.Count != 1 || full.Metrics.Read.Rate != nil || len(full.Runs) != 1 || full.Runs[0].Cursor != run.Cursor {
		t.Fatalf("admin lost report: %+v (%v)", full, err)
	}
	call(manager, "campaigns/prepare", cmd+`,"action":"retract"}`, 403)
	call(manager, "campaigns/prepare", cmd+`,"action":"publish"}`, 200)
	call(manager, "campaigns/publish", cmd+`,"token":"fake"}`, 409)
	call(admin, "campaigns/prepare", cmd+`,"action":"rerun"}`, 400)
	private := `{"kind":"filter","payload":{"where":{"field":"auth.has_password","op":"eq","value":false}}}`
	call(editor, "audience-preview", private, 403)
	call(manager, "audience-preview", private, 403)
	call(admin, "audience-preview", private, 200)
	var preview inboxmailservice.AudiencePreview
	if err := json.Unmarshal(call(editor, "audience-preview", `{"kind":"all"}`, 200).Result, &preview); err != nil || preview.Sample == nil || len(preview.Sample) != 0 {
		t.Fatal("sample leaked", err)
	}
	if err := db.Create(&inboxmail.CampaignAttachmentEntity{CampaignId: c.ID, AttachmentKey: "gift", Handler: "badge"}).Error; err != nil {
		t.Fatal(err)
	}
	call(manager, "campaigns/prepare", cmd+`,"action":"publish"}`, 403)
	call(manager, "campaigns/publish", cmd+`,"token":"fake"}`, 403)
}

func TestInboxPrepareRateLimit(t *testing.T) {
	db, router := setupInboxMailContract(t)
	if err := ensureContractTables(db, inboxmail.AllModels()...); err != nil {
		t.Fatal(err)
	}
	u := createHTTPContractUser(t, db, contractTestID())
	grantContractPermission(t, db, u.Id, permission.SiteManager)
	token := contractSessionToken(t, u)
	const base = "/api/admin/inbox-mail/campaigns/"
	draft := serveJSON(router, base+"create", `{"requestId":"quota","spec":{"name":"notice","message":{"title":"Hello"},"scheduleType":"immediate","audience":{"kind":"all"}}}`, token)
	var c inboxmailservice.CampaignReceipt
	if err := json.Unmarshal(decodeContractEnvelope(t, draft).Result, &c); err != nil || c.ID == 0 {
		t.Fatal("create", draft.Code, err)
	}
	body := fmt.Sprintf(`{"id":%d,"revision":%d,"confirmHash":%q,"action":"publish"}`, c.ID, c.Revision, c.ConfigHash)
	restrictContractRateLimit(t, db, middleware.RateLimitInteract)
	for range 5 {
		if res := serveJSON(router, base+"prepare", body, token); res.Code != http.StatusOK {
			t.Fatalf("prepare %d", res.Code)
		}
	}
	res := serveJSON(router, base+"prepare", body, token)
	if res.Code != http.StatusTooManyRequests {
		t.Fatalf("prepare six times: got %d want 429", res.Code)
	}
	failure := decodeContractEnvelope(t, res)
	assertFixtureEnvelope(t, failure, contractFixture(t, "account-close-rate-limited.json"))
	assertRetryAfter(t, res, failure, middleware.RateLimitInteract)
}
