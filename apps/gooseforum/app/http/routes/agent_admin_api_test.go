package routes

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strconv"
	"strings"
	"testing"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/api"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/agentWebhook"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/agents"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userSessions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userStatistics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/userservice"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func setupAgentAdminTestDB(t *testing.T) {
	t.Helper()
	conn := db.Connect()
	if err := ensureContractTables(conn, &users.EntityComplete{}, &agents.Entity{}, &badges.Entity{}, &userBadges.Entity{}, &agentWebhook.Delivery{}, &agentWebhook.Attempt{}, &userStatistics.Entity{}, &userSessions.Entity{}, &rolePermissionRs.Entity{}); err != nil {
		t.Fatalf("migrate agent tables: %v", err)
	}
	conn.Where("1 = 1").Delete(&userSessions.Entity{})
	conn.Where("1 = 1").Delete(&rolePermissionRs.Entity{})
	conn.Where("1 = 1").Delete(&badges.Entity{})
	conn.Where("1 = 1").Delete(&userBadges.Entity{})
	conn.Where("1 = 1").Delete(&agents.Entity{})
	conn.Where("1 = 1").Delete(&agentWebhook.Delivery{})
	conn.Where("1 = 1").Delete(&agentWebhook.Attempt{})
	conn.Where("1 = 1").Delete(&userStatistics.Entity{})
	conn.Unscoped().Where("1 = 1").Delete(&users.EntityComplete{})
	if err := conn.Exec("SELECT setval('users_id_seq', GREATEST((SELECT last_value FROM users_id_seq), 10000000))").Error; err != nil {
		t.Fatalf("reserve fixture user IDs: %v", err)
	}
}

// agentAdminRouter registers the agent routes with an authenticated admin
// user injected via middleware, matching the production POST contract.
func agentAdminRouter(t *testing.T) *gin.Engine {
	t.Helper()
	const userID uint64 = 1
	admin := users.EntityComplete{Id: userID, Username: "agent-admin-" + strconv.FormatUint(userID, 10), RoleId: 1, IsActivated: users.ActivationSuccess, ActorType: users.ActorTypeHuman}
	if err := db.Connect().Create(&admin).Error; err != nil {
		t.Fatalf("create authenticated admin fixture: %v", err)
	}
	gin.SetMode(gin.TestMode)
	router := gin.New()
	router.Use(func(c *gin.Context) {
		c.Set("userId", userID)
		c.Next()
	})
	router.POST("api/admin/agent-list", UpButterReq(api.AgentList))
	router.POST("api/admin/agent-create", UpButterReq(api.AgentCreate))
	router.POST("api/admin/agent-update", UpButterReq(api.AgentUpdate))
	router.POST("api/admin/agent-rotate-token", UpButterReq(api.AgentRotateToken))
	router.POST("api/admin/agent-disable", UpButterReq(api.AgentDisable))
	return router
}

func protectedAgentAdminRouter() *gin.Engine {
	gin.SetMode(gin.TestMode)
	router := gin.New()
	adminAPI := router.Group("/api/admin", middleware.JWTAuthCheck, middleware.CheckWritableAccount)
	adminAPI.POST("/agent-list", middleware.CheckPermission(permission.Admin), UpButterReq(api.AgentList))
	return router
}

func postAgent(t *testing.T, router http.Handler, path, body string) (int, map[string]any) {
	t.Helper()
	req := httptest.NewRequest(http.MethodPost, path, strings.NewReader(body))
	req.Header.Set("Content-Type", "application/json")
	rec := httptest.NewRecorder()
	router.ServeHTTP(rec, req)
	var resp map[string]any
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("decode response %q: %v", rec.Body.String(), err)
	}
	return rec.Code, resp
}

func decodeAgentResult(t *testing.T, resp map[string]any) map[string]any {
	t.Helper()
	result, ok := resp["result"].(map[string]any)
	if !ok {
		t.Fatalf("result missing or wrong type in %#v", resp)
	}
	return result
}

func TestAgentCreateReturnsTokenOnceAndPersists(t *testing.T) {
	setupAgentAdminTestDB(t)
	router := agentAdminRouter(t)

	code, resp := postAgent(t, router, "/api/admin/agent-create", `{"username":"admin-agent-1","nickname":"Admin Agent","webhookEndpoint":"https://example.com/hook"}`)
	if code != http.StatusOK || resp["code"].(float64) != 0 {
		t.Fatalf("create failed: status=%d body=%s", code, mustJSON(resp))
	}
	result := decodeAgentResult(t, resp)
	token, _ := result["token"].(string)
	if !strings.HasPrefix(token, "agt_") {
		t.Fatalf("token = %q, want agt_ prefix", token)
	}
	agent := result["agent"].(map[string]any)
	if agent["username"] != "admin-agent-1" {
		t.Fatalf("agent username = %v", agent["username"])
	}
	if agent["enabled"].(float64) != 1 {
		t.Fatalf("agent enabled = %v, want 1", agent["enabled"])
	}
	if agent["webhookEndpoint"] != "https://example.com/hook" {
		t.Fatalf("webhook = %v", agent["webhookEndpoint"])
	}
	if _, hasHash := agent["tokenHash"]; hasHash {
		t.Fatal("tokenHash must not be exposed")
	}
	agentID := uint64(agent["agentId"].(float64))
	stored := agents.GetByUserID(agentID)
	if stored == nil || stored.TokenHash == "" || stored.TokenHash == token {
		t.Fatal("stored token must be a hash, not plaintext")
	}
	if stored.TokenPrefix != token[:len("agt_")+8] {
		t.Fatalf("stored prefix = %q, want %q", stored.TokenPrefix, token[:len("agt_")+8])
	}
}

func TestAgentCreateRejectsInvalidUsername(t *testing.T) {
	setupAgentAdminTestDB(t)
	router := agentAdminRouter(t)

	_, resp := postAgent(t, router, "/api/admin/agent-create", `{"username":"bad"}`)
	if resp["code"].(float64) == 0 {
		t.Fatalf("expected failure: %s", mustJSON(resp))
	}
	if resp["messageCode"] != "admin.agent.usernameInvalid" {
		t.Fatalf("messageCode = %v", resp["messageCode"])
	}
}

func TestAgentCreateRejectsDuplicateUsername(t *testing.T) {
	setupAgentAdminTestDB(t)
	router := agentAdminRouter(t)
	if _, resp := postAgent(t, router, "/api/admin/agent-create", `{"username":"dup-admin"}`); resp["code"].(float64) != 0 {
		t.Fatalf("first create failed: %s", mustJSON(resp))
	}
	_, resp := postAgent(t, router, "/api/admin/agent-create", `{"username":"dup-admin"}`)
	if resp["code"].(float64) == 0 {
		t.Fatal("duplicate create should fail")
	}
	if resp["messageCode"] != "admin.agent.usernameExists" {
		t.Fatalf("messageCode = %v", resp["messageCode"])
	}
}

func TestAgentCreateRejectsInvalidWebhook(t *testing.T) {
	setupAgentAdminTestDB(t)
	router := agentAdminRouter(t)
	_, resp := postAgent(t, router, "/api/admin/agent-create", `{"username":"bad-hook-admin","webhookEndpoint":"ftp://x"}`)
	if resp["code"].(float64) == 0 {
		t.Fatal("invalid webhook should fail")
	}
	if resp["messageCode"] != "admin.agent.webhookInvalid" {
		t.Fatalf("messageCode = %v", resp["messageCode"])
	}
}

func TestAgentListReturnsAgents(t *testing.T) {
	setupAgentAdminTestDB(t)
	router := agentAdminRouter(t)
	for _, username := range []string{"list-admin-1", "list-admin-2"} {
		if _, resp := postAgent(t, router, "/api/admin/agent-create", `{"username":"`+username+`"}`); resp["code"].(float64) != 0 {
			t.Fatalf("create %s failed: %s", username, mustJSON(resp))
		}
	}

	code, resp := postAgent(t, router, "/api/admin/agent-list", `{}`)
	if code != http.StatusOK || resp["code"].(float64) != 0 {
		t.Fatalf("list failed: %s", mustJSON(resp))
	}
	list, ok := resp["result"].([]any)
	if !ok || len(list) != 2 {
		t.Fatalf("list result = %#v, want 2 items", resp["result"])
	}
}

func TestAgentAdminRoutesRequireAdminPermission(t *testing.T) {
	setupAgentAdminTestDB(t)
	conn := db.Connect()
	regularRoleID := contractTestID()
	adminRoleID := contractTestID()
	for adminRoleID == regularRoleID {
		adminRoleID = contractTestID()
	}

	regularUser := createAgentAdminAuthUser(t, conn, contractTestID(), regularRoleID)
	adminUser := createAgentAdminAuthUser(t, conn, contractTestID(), adminRoleID)
	if err := conn.Create(&rolePermissionRs.Entity{
		RoleId:       adminRoleID,
		PermissionId: permission.Admin.Id(),
		Effective:    1,
	}).Error; err != nil {
		t.Fatalf("grant admin permission: %v", err)
	}
	permission.InvalidateRole(regularRoleID)
	permission.InvalidateRole(adminRoleID)
	t.Cleanup(func() {
		permission.InvalidateRole(regularRoleID)
		permission.InvalidateRole(adminRoleID)
	})

	router := protectedAgentAdminRouter()
	regular := serveJSON(router, "/api/admin/agent-list", `{}`, contractSessionToken(t, regularUser))
	if regular.Code != http.StatusForbidden {
		t.Fatalf("regular user status = %d, want 403: %s", regular.Code, regular.Body.String())
	}
	regularEnvelope := decodeContractEnvelope(t, regular)
	if regularEnvelope.MessageCode != "permission.denied" {
		t.Fatalf("regular user messageCode = %q, want permission.denied", regularEnvelope.MessageCode)
	}

	admin := serveJSON(router, "/api/admin/agent-list", `{}`, contractSessionToken(t, adminUser))
	if admin.Code != http.StatusOK {
		t.Fatalf("admin status = %d, want 200: %s", admin.Code, admin.Body.String())
	}
	adminEnvelope := decodeContractEnvelope(t, admin)
	if adminEnvelope.Code != 0 {
		t.Fatalf("admin response code = %d, want 0: %s", adminEnvelope.Code, admin.Body.String())
	}
}

func createAgentAdminAuthUser(t *testing.T, conn *gorm.DB, userID, roleID uint64) *users.EntityComplete {
	t.Helper()
	user := createHTTPContractUser(t, conn, userID)
	user.RoleId = roleID
	if err := conn.Model(user).Update("role_id", roleID).Error; err != nil {
		t.Fatalf("assign role %d to user %d: %v", roleID, userID, err)
	}
	userservice.RefreshUserCaches(user)
	return user
}

func TestAgentUpdateProfileWebhookAndEnable(t *testing.T) {
	setupAgentAdminTestDB(t)
	router := agentAdminRouter(t)
	_, resp := postAgent(t, router, "/api/admin/agent-create", `{"username":"upd-admin","nickname":"Before","webhookEndpoint":"https://a.example.com"}`)
	if resp["code"].(float64) != 0 {
		t.Fatalf("create failed: %s", mustJSON(resp))
	}
	agent := decodeAgentResult(t, resp)["agent"].(map[string]any)
	agentID := int(agent["agentId"].(float64))

	code, resp := postAgent(t, router, "/api/admin/agent-update", `{"agentId":`+strconv.Itoa(agentID)+`,"nickname":"After","webhookEndpoint":"https://b.example.com"}`)
	if code != http.StatusOK || resp["code"].(float64) != 0 {
		t.Fatalf("update failed: %s", mustJSON(resp))
	}
	updated := decodeAgentResult(t, resp)
	if updated["nickname"] != "After" {
		t.Fatalf("nickname = %v, want After", updated["nickname"])
	}
	if updated["webhookEndpoint"] != "https://b.example.com" {
		t.Fatalf("webhook = %v", updated["webhookEndpoint"])
	}
	_, resp = postAgent(t, router, "/api/admin/agent-update", `{"agentId":`+strconv.Itoa(agentID)+`,"enabled":0}`)
	if resp["code"].(float64) != 0 {
		t.Fatalf("disable via update failed: %s", mustJSON(resp))
	}
	if decodeAgentResult(t, resp)["enabled"].(float64) != 0 {
		t.Fatal("enabled should be 0 after disable")
	}
	// Re-enabling a disabled (revoked) agent requires rotation first.
	_, resp = postAgent(t, router, "/api/admin/agent-update", `{"agentId":`+strconv.Itoa(agentID)+`,"enabled":1}`)
	if resp["code"].(float64) == 0 || resp["messageCode"] != "admin.agent.needsRotate" {
		t.Fatalf("re-enable after disable should require rotation: %s", mustJSON(resp))
	}
}

func TestAgentRotateTokenReturnsNewTokenAndInvalidatesOld(t *testing.T) {
	setupAgentAdminTestDB(t)
	router := agentAdminRouter(t)
	_, resp := postAgent(t, router, "/api/admin/agent-create", `{"username":"rotate-admin"}`)
	if resp["code"].(float64) != 0 {
		t.Fatalf("create failed: %s", mustJSON(resp))
	}
	result := decodeAgentResult(t, resp)
	oldToken := result["token"].(string)
	agent := result["agent"].(map[string]any)
	agentID := int(agent["agentId"].(float64))

	code, resp := postAgent(t, router, "/api/admin/agent-rotate-token", `{"agentId":`+strconv.Itoa(agentID)+`}`)
	if code != http.StatusOK || resp["code"].(float64) != 0 {
		t.Fatalf("rotate failed: %s", mustJSON(resp))
	}
	newToken := decodeAgentResult(t, resp)["token"].(string)
	if newToken == oldToken || !strings.HasPrefix(newToken, "agt_") {
		t.Fatalf("new token = %q", newToken)
	}
	stored := agents.GetByUserID(uint64(agentID))
	if stored == nil || stored.TokenHash == "" {
		t.Fatal("rotated token hash missing")
	}
	if stored.TokenHash == sha256Hex(oldToken) {
		t.Fatal("old token hash still stored after rotate")
	}
}

func TestAgentDisableEndpoint(t *testing.T) {
	setupAgentAdminTestDB(t)
	router := agentAdminRouter(t)
	_, resp := postAgent(t, router, "/api/admin/agent-create", `{"username":"disable-admin"}`)
	if resp["code"].(float64) != 0 {
		t.Fatalf("create failed: %s", mustJSON(resp))
	}
	agent := decodeAgentResult(t, resp)["agent"].(map[string]any)
	agentID := int(agent["agentId"].(float64))

	code, resp := postAgent(t, router, "/api/admin/agent-disable", `{"agentId":`+strconv.Itoa(agentID)+`}`)
	if code != http.StatusOK || resp["code"].(float64) != 0 {
		t.Fatalf("disable failed: %s", mustJSON(resp))
	}
	stored := agents.GetByUserID(uint64(agentID))
	if stored == nil || stored.Enabled != agents.StatusDisabled {
		t.Fatalf("agent enabled = %v, want disabled", stored.Enabled)
	}
	if stored.TokenHash != "" {
		t.Fatal("disable must revoke the stored token hash")
	}
}

func TestAgentUpdateNotFound(t *testing.T) {
	setupAgentAdminTestDB(t)
	router := agentAdminRouter(t)
	_, resp := postAgent(t, router, "/api/admin/agent-update", `{"agentId":999999,"nickname":"X"}`)
	if resp["code"].(float64) == 0 {
		t.Fatal("update of missing agent should fail")
	}
	if resp["messageCode"] != "admin.agent.notFound" {
		t.Fatalf("messageCode = %v", resp["messageCode"])
	}
}

func sha256Hex(token string) string {
	sum := sha256.Sum256([]byte(token))
	return hex.EncodeToString(sum[:])
}

func mustJSON(v any) string {
	data, _ := json.Marshal(v)
	return string(data)
}
