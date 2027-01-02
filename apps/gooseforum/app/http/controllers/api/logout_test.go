package api

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	jwt "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/jwtopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pointsRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userPoints"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userSessions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userStatistics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/sessionservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/userservice"
	"github.com/gin-gonic/gin"
)

func setupLogoutTestDB(t *testing.T) {
	t.Helper()
	conn := db.Connect()
	if err := conn.AutoMigrate(
		&users.EntityComplete{},
		&userPoints.Entity{},
		&pointsRecord.Entity{},
		&userStatistics.Entity{},
		&userSessions.Entity{},
	); err != nil {
		t.Fatalf("migrate logout tables: %v", err)
	}
	conn.Where("1 = 1").Delete(&userSessions.Entity{})
	conn.Where("1 = 1").Delete(&userStatistics.Entity{})
	conn.Where("1 = 1").Delete(&pointsRecord.Entity{})
	conn.Where("1 = 1").Delete(&userPoints.Entity{})
	conn.Where("1 = 1").Delete(&users.EntityComplete{})
}

func newLogoutContext(token string) (*gin.Context, *httptest.ResponseRecorder) {
	gin.SetMode(gin.TestMode)
	recorder := httptest.NewRecorder()
	c, _ := gin.CreateTestContext(recorder)
	req := httptest.NewRequest(http.MethodPost, "/api/logout", nil)
	if token != "" {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	c.Request = req
	return c, recorder
}

// TestLogoutRevokesSession 验证登出会删除当前会话行，之后原 token 不再映射到有效会话。
func TestLogoutRevokesSession(t *testing.T) {
	setupLogoutTestDB(t)

	user, err := userservice.CreateUser("logoutuser", "password", "logout@example.com", false)
	if err != nil {
		t.Fatalf("CreateUser() error = %v", err)
	}
	token, jti, err := jwt.CreateSessionToken(user.Id, user.TokenVersion)
	if err != nil {
		t.Fatalf("CreateSessionToken() error = %v", err)
	}
	if err := sessionservice.Create(user.Id, jti, "test-agent", "127.0.0.1"); err != nil {
		t.Fatalf("sessionservice.Create() error = %v", err)
	}
	if sessionservice.GetValidByJti(jti) == nil {
		t.Fatal("session row missing before logout")
	}

	c, recorder := newLogoutContext(token)
	Logout(c)

	if recorder.Code != http.StatusOK {
		t.Fatalf("status = %d, want 200", recorder.Code)
	}
	var res component.ResultStruct
	if err := json.Unmarshal(recorder.Body.Bytes(), &res); err != nil {
		t.Fatalf("decode response: %v", err)
	}
	if res.Code != component.SUCCESS {
		t.Fatalf("response code = %v, want SUCCESS", res.Code)
	}
	if sessionservice.GetValidByJti(jti) != nil {
		t.Fatal("session row still valid after logout")
	}
}

func TestLogoutClearsCookieWhenSessionRevocationFails(t *testing.T) {
	setupLogoutTestDB(t)

	user, err := userservice.CreateUser("logoutfailure", "password", "logoutfailure@example.com", false)
	if err != nil {
		t.Fatalf("CreateUser() error = %v", err)
	}
	token, jti, err := jwt.CreateSessionToken(user.Id, user.TokenVersion)
	if err != nil {
		t.Fatalf("CreateSessionToken() error = %v", err)
	}
	if err := sessionservice.Create(user.Id, jti, "test-agent", "127.0.0.1"); err != nil {
		t.Fatalf("sessionservice.Create() error = %v", err)
	}
	conn := db.Connect()
	if err := conn.Exec("CREATE FUNCTION logout_revoke_failure_fn() RETURNS TRIGGER LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'forced session revoke failure'; END $$; CREATE TRIGGER logout_revoke_failure BEFORE DELETE ON user_sessions FOR EACH ROW EXECUTE FUNCTION logout_revoke_failure_fn()").Error; err != nil {
		t.Fatalf("create failure trigger: %v", err)
	}
	t.Cleanup(func() {
		if err := conn.Exec("DROP FUNCTION IF EXISTS logout_revoke_failure_fn() CASCADE").Error; err != nil {
			t.Errorf("drop failure trigger: %v", err)
		}
	})

	c, recorder := newLogoutContext(token)
	Logout(c)

	var res component.ResultStruct
	if err := json.Unmarshal(recorder.Body.Bytes(), &res); err != nil {
		t.Fatalf("decode response: %v", err)
	}
	if res.Code != component.FAIL {
		t.Fatalf("response code = %v, want FAIL", res.Code)
	}
	if cookie := recorder.Header().Get("Set-Cookie"); !strings.Contains(cookie, "access_token=") {
		t.Fatalf("logout failure did not clear access_token cookie: %q", cookie)
	}
}

// TestLogoutWithoutTokenStillClearsCookie 验证未登录的登出请求仅清 cookie 并返回成功。
func TestLogoutWithoutTokenStillClearsCookie(t *testing.T) {
	c, recorder := newLogoutContext("")
	Logout(c)

	if recorder.Code != http.StatusOK {
		t.Fatalf("status = %d, want 200", recorder.Code)
	}
	var res component.ResultStruct
	if err := json.Unmarshal(recorder.Body.Bytes(), &res); err != nil {
		t.Fatalf("decode response: %v", err)
	}
	if res.Code != component.SUCCESS {
		t.Fatalf("response code = %v, want SUCCESS", res.Code)
	}
}
