package routes

import (
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"testing"
	"time"
)

func TestInboxAudiencePreviewContract(t *testing.T) {
	const path = "/api/admin/inbox-mail/audience-preview"
	db, router := setupInboxMailContract(t)
	assertInteractionUnauthenticated(t, router, path, "{}", "auth-required.json")
	assertInteractionForbidden(t, db, router, path, "{}", "account-frozen.json")
	assertAdminOpsPermissionDenied(t, db, router, path, "admin-agent-create-permission-denied.json")
	admin := createContractAdmin(t, db)
	token := contractSessionToken(t, admin)
	for _, tc := range []struct{ body, fixture string }{
		{`{"kind":"filter","payload":{"where":{"field":"private_notes","op":"eq","value":"test"}}}`, "invalid-params.json"},
		{`{"kind":"all","select":"email"}`, "parse-failed.json"},
		{`{"kind":"filter","payload":"` + strings.Repeat("a", 32<<10) + `"}`, "parse-failed.json"},
	} {
		rec := serveJSON(router, path, tc.body, token)
		if rec.Code != http.StatusBadRequest {
			t.Fatalf("invalid preview: %d %s", rec.Code, rec.Body)
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, rec), contractFixture(t, tc.fixture))
	}
	body := fmt.Sprintf(`{"kind":"filter","payload":{"where":{"field":"user_id","op":"eq","value":%d}}}`, admin.Id)
	start := time.Now().Add(-time.Second)
	rec := serveJSON(router, path, body, token)
	if rec.Code != http.StatusOK {
		t.Fatalf("preview: %d %s", rec.Code, rec.Body)
	}
	got := decodeContractEnvelope(t, rec)
	var result map[string]json.RawMessage
	if err := json.Unmarshal(got.Result, &result); err != nil {
		t.Fatal(err)
	}
	var at time.Time
	if err := json.Unmarshal(result["evaluationAt"], &at); err != nil || at.Before(start) || at.After(time.Now()) {
		t.Fatal("unexpected server timestamp")
	}
	if string(result["sample"]) != fmt.Sprintf("[%d]", admin.Id) {
		t.Fatal("expected only the matched user ID")
	}
	result["evaluationAt"] = json.RawMessage(`"2026-03-01T12:00:00Z"`)
	result["sample"] = json.RawMessage("[42]")
	normalized, err := json.Marshal(result)
	if err != nil {
		t.Fatal(err)
	}
	got.Result = normalized
	assertFixtureEnvelope(t, got, contractFixture(t, "inbox-audience-preview.json"))
}
