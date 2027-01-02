package routes

import (
	"encoding/json"
	"net/http"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/optRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func setupInboxMailContract(t *testing.T) (*gorm.DB, *gin.Engine) {
	t.Helper()
	db, router := setupHTTPContractTest(t)
	if err := ensureContractTables(db, &rolePermissionRs.Entity{}, &optRecord.Entity{}); err != nil {
		t.Fatal(err)
	}
	registerInboxMailAdminRoutes(router.Group("/api/admin", middleware.CSRFProtection, middleware.JWTAuthCheck, middleware.CheckWritableAccount))
	return db, router
}

func TestInboxMessagePreviewHTTPContract(t *testing.T) {
	const path = "/api/admin/inbox-mail/message-preview"
	db, router := setupInboxMailContract(t)
	assertInteractionUnauthenticated(t, router, path, "{}", "auth-required.json")
	assertInteractionForbidden(t, db, router, path, "{}", "account-frozen.json")
	assertAdminOpsPermissionDenied(t, db, router, path, "permission-denied.json")
	admin := createContractAdmin(t, db)
	token := contractSessionToken(t, admin)
	fixture := contractFixture(t, "inbox-message-preview.json")
	var fields map[string]json.RawMessage
	if err := json.Unmarshal(fixture.Result, &fields); err != nil {
		t.Fatal(err)
	}
	delete(fields, "renderedHTML")
	body, err := json.Marshal(fields)
	if err != nil {
		t.Fatal(err)
	}
	result := serveJSON(router, path, string(body), token)
	if result.Code != http.StatusOK {
		t.Fatalf("preview %d: %s", result.Code, result.Body)
	}
	assertFixtureEnvelope(t, decodeContractEnvelope(t, result), fixture)

	for _, tc := range []struct{ body, fixture string }{
		{`{"title":"unknown","blocks":[{"type":"future","payload":{}}]}`, "invalid-params.json"},
		{`{"title":"unsafe","blocks":[{"type":"action_card","payload":{"url":"//other.example","label":"open"}}]}`, "invalid-params.json"},
		{`{"title":"preview","sender":"admin"}`, "parse-failed.json"},
		{`{"title":"preview","bodyMarkdown":"` + strings.Repeat("a", maxContentWriteBodyBytes) + `"}`, "parse-failed.json"},
	} {
		r := serveJSON(router, path, tc.body, token)
		if r.Code != http.StatusBadRequest {
			t.Fatalf("invalid preview %d: %s", r.Code, r.Body)
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, r), contractFixture(t, tc.fixture))
	}
}
