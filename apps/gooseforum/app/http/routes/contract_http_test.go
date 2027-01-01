package routes

import (
	"crypto/rand"
	"crypto/rsa"
	"crypto/sha256"
	"crypto/x509"
	"encoding/base64"
	"encoding/json"
	"encoding/pem"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"reflect"
	"runtime"
	"strconv"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/jwtopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/logincrypto"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/ratelimit"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/api"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/defaultconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/category"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/dailyStats"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/fileUsage"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderators"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pageConfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pointsRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postRevisions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicCategoryIndex"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicUserStat"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userActivities"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userPoints"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userSessions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userStatistics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userTotp"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/sessionservice"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

type contractEnvelope struct {
	Result      json.RawMessage `json:"result"`
	Code        int             `json:"code"`
	MessageCode string          `json:"messageCode"`
	Params      map[string]any  `json:"params"`
}

func setupHTTPContractTest(t *testing.T) (*gorm.DB, *gin.Engine) {
	t.Helper()
	gin.SetMode(gin.TestMode)
	ratelimit.Default().ResetAll()
	hotdataserve.ClearRateLimitConfigCache()
	hotdataserve.ClearSecuritySettingsConfigCache()
	hotdataserve.ClearPostingSettingsConfigCache()
	t.Cleanup(func() {
		ratelimit.Default().ResetAll()
		hotdataserve.ClearRateLimitConfigCache()
		hotdataserve.ClearSecuritySettingsConfigCache()
		hotdataserve.ClearPostingSettingsConfigCache()
	})

	conn := dbconnect.Connect()
	if err := ensureContractTables(conn,
		&users.EntityComplete{},
		&users.PrivacySettingsEntity{},
		&userStatistics.Entity{},
		&userSessions.Entity{},
		&userTotp.Entity{},
		&topics.Entity{},
		&postRevisions.Entity{},
		&taskQueue.Entity{},
		&posts.Entity{},
		&category.Entity{},
		&topicCategoryIndex.Entity{},
		&topicUserAction.Entity{},
		&topicUserStat.Entity{},
		&fileUsage.Entity{},
		&dailyStats.Entity{},
		&userActivities.Entity{},
		&userPoints.Entity{},
		&pointsRecord.Entity{},
		&userBadges.Entity{},
		&moderators.Entity{},
		&pageConfig.Entity{},
	); err != nil {
		t.Fatalf("migrate HTTP contract test tables: %v", err)
	}

	configureHTTPContractTestSettings(t, conn)
	router := gin.New()
	router.POST("/api/login", middleware.RateLimit(middleware.RateLimitLogin), api.Login)
	router.POST(
		"/api/auth/oidc/exchange",
		middleware.RateLimit(middleware.RateLimitLogin),
		api.OidcExchange,
	)
	forumAPI := router.Group("/api/forum")
	forumLoginAPI := forumAPI.Use(middleware.JWTAuthCheck)
	forumLoginAPI.POST(
		"/topics/write",
		middleware.CheckWritableAccount,
		middleware.RateLimit(middleware.RateLimitTopicWrite),
		UpLimitedButterReq(maxContentWriteBodyBytes, api.WriteTopic),
	)
	return conn, router
}

func configureHTTPContractTestSettings(t *testing.T, conn *gorm.DB) {
	t.Helper()
	pageTypes := []string{pageConfig.SecuritySettings, pageConfig.PostingSettings, pageConfig.RateLimitSettings}
	previous := make(map[string]*pageConfig.Entity, len(pageTypes))
	for _, pageType := range pageTypes {
		var entity pageConfig.Entity
		result := conn.Where("page_type = ?", pageType).First(&entity)
		if result.Error == nil {
			copy := entity
			previous[pageType] = &copy
		} else if result.Error != nil && result.Error != gorm.ErrRecordNotFound {
			t.Fatalf("read existing %s config: %v", pageType, result.Error)
		}
	}
	t.Cleanup(func() {
		for _, pageType := range pageTypes {
			if entity := previous[pageType]; entity != nil {
				if err := conn.Save(entity).Error; err != nil {
					t.Errorf("restore %s config: %v", pageType, err)
				}
			} else if err := conn.Where("page_type = ?", pageType).Delete(&pageConfig.Entity{}).Error; err != nil {
				t.Errorf("delete test %s config: %v", pageType, err)
			}
		}
		hotdataserve.ClearRateLimitConfigCache()
		hotdataserve.ClearSecuritySettingsConfigCache()
		hotdataserve.ClearPostingSettingsConfigCache()
	})

	security := defaultconfig.GetDefaultSecuritySettingsConfig()
	security.CaptchaRequired = false
	security.EnableEmailVerification = false
	persistHTTPContractConfig(t, conn, pageConfig.SecuritySettings, security)
	persistHTTPContractConfig(t, conn, pageConfig.PostingSettings, defaultconfig.GetDefaultPostingSettingsConfig())
	persistHTTPContractConfig(t, conn, pageConfig.RateLimitSettings, pageConfig.RateLimitConfig{
		Enabled: true,
		Actions: []pageConfig.RateLimitRule{
			{Action: middleware.RateLimitLogin, WindowSeconds: 60, LimitPerIp: 5},
			{Action: middleware.RateLimitTopicWrite, WindowSeconds: 60, LimitPerIp: 5},
			{Action: middleware.RateLimitTotpSetup, WindowSeconds: 60, LimitPerIp: 5, LimitPerUser: 5},
			{Action: middleware.RateLimitTotpEnable, WindowSeconds: 60, LimitPerIp: 5, LimitPerUser: 5},
			{Action: middleware.RateLimitTotpDisable, WindowSeconds: 60, LimitPerIp: 5, LimitPerUser: 5},
		},
	})
	hotdataserve.ClearRateLimitConfigCache()
	hotdataserve.ClearSecuritySettingsConfigCache()
	hotdataserve.ClearPostingSettingsConfigCache()
}

func persistHTTPContractConfig(t *testing.T, conn *gorm.DB, pageType string, config any) {
	t.Helper()
	encoded, err := json.Marshal(config)
	if err != nil {
		t.Fatalf("encode %s config: %v", pageType, err)
	}
	entity := pageConfig.Entity{PageType: pageType, Config: string(encoded)}
	if err := conn.Where("page_type = ?", pageType).Assign(entity).FirstOrCreate(&entity).Error; err != nil {
		t.Fatalf("save %s config: %v", pageType, err)
	}
}

// restorePageConfigAfterTest 在测试改写 pageConfig 行之前登记还原：原有行写回，
// 原本没有该行则删除。共享 harness 复用同一个进程级缓存，未还原的行会让后续
// 用例读到别人开的开关（如邮件服务启用状态）。
func restorePageConfigAfterTest(t *testing.T, conn *gorm.DB, pageType string) {
	t.Helper()
	var previous pageConfig.Entity
	hadPrevious := conn.Where("page_type = ?", pageType).Take(&previous).Error == nil
	t.Cleanup(func() {
		if hadPrevious {
			if err := conn.Save(&previous).Error; err != nil {
				t.Errorf("restore %s config: %v", pageType, err)
			}
			return
		}
		if err := conn.Where("page_type = ?", pageType).Delete(&pageConfig.Entity{}).Error; err != nil {
			t.Errorf("delete %s config: %v", pageType, err)
		}
	})
}

var lastContractTestID atomic.Uint64

// contractTestID reserves room for fixtures that derive neighboring IDs from
// a base. Wall-clock timestamps alone can repeat on coarse or adjusted clocks.
func contractTestID() uint64 {
	const fixtureIDStride = 1024
	now := uint64(time.Now().UnixNano())
	for {
		previous := lastContractTestID.Load()
		next := max(now, previous+fixtureIDStride)
		if lastContractTestID.CompareAndSwap(previous, next) {
			return next
		}
	}
}

func createHTTPContractUser(t *testing.T, conn *gorm.DB, id uint64) *users.EntityComplete {
	t.Helper()
	user := users.MakeUser("contract"+strconv.FormatUint(id, 10), "secret123", fmt.Sprintf("contract-%d@example.test", id))
	user.Id = id
	user.IsActivated = users.ActivationSuccess
	user.CreatedAt = time.Now().Add(-48 * time.Hour)
	if err := conn.Create(user).Error; err != nil {
		t.Fatalf("create contract user: %v", err)
	}
	if err := conn.Create(&userStatistics.Entity{UserId: id}).Error; err != nil {
		t.Fatalf("create contract user statistics: %v", err)
	}
	return user
}

func contractSessionToken(t *testing.T, user *users.EntityComplete) string {
	t.Helper()
	token, jti, err := jwtopt.CreateSessionToken(user.Id, user.TokenVersion)
	if err != nil {
		t.Fatalf("create session token: %v", err)
	}
	if err := sessionservice.Create(user.Id, jti, "contract-test", "127.0.0.1"); err != nil {
		t.Fatalf("create session: %v", err)
	}
	return token
}

func encryptLoginPassword(t *testing.T, password string) string {
	t.Helper()
	return encryptLoginPasswordAt(t, password, time.Now().UnixMilli())
}

func encryptLoginPasswordAt(t *testing.T, password string, ts int64) string {
	t.Helper()
	block, _ := pem.Decode([]byte(logincrypto.PublicKeyPEM()))
	if block == nil {
		t.Fatal("decode login public key PEM")
	}
	publicKey, err := x509.ParsePKIXPublicKey(block.Bytes)
	if err != nil {
		t.Fatalf("parse login public key: %v", err)
	}
	rsaPublicKey, ok := publicKey.(*rsa.PublicKey)
	if !ok {
		t.Fatal("login public key is not RSA")
	}
	payload, err := json.Marshal(logincrypto.PasswordPayload{Password: password, Ts: ts})
	if err != nil {
		t.Fatalf("marshal encrypted password payload: %v", err)
	}
	ciphertext, err := rsa.EncryptOAEP(sha256.New(), rand.Reader, rsaPublicKey, payload, nil)
	if err != nil {
		t.Fatalf("encrypt login password: %v", err)
	}
	return base64.StdEncoding.EncodeToString(ciphertext)
}

func serveJSON(router http.Handler, path string, body string, token string) *httptest.ResponseRecorder {
	return serveAuthSecurityJSON(router, http.MethodPost, path, body, token)
}

func decodeContractEnvelope(t *testing.T, recorder *httptest.ResponseRecorder) contractEnvelope {
	t.Helper()
	var envelope contractEnvelope
	if err := json.Unmarshal(recorder.Body.Bytes(), &envelope); err != nil {
		t.Fatalf("decode response %q: %v", recorder.Body.String(), err)
	}
	return envelope
}

// decodeUserCardIsAccountClosed 解析 user-card 响应中的 isAccountClosed 字段，
// 供注销缓存即时性等需要逐字段断言的用例复用。
func decodeUserCardIsAccountClosed(t *testing.T, recorder *httptest.ResponseRecorder) bool {
	t.Helper()
	var card struct {
		IsAccountClosed bool `json:"isAccountClosed"`
	}
	if err := json.Unmarshal(decodeContractEnvelope(t, recorder).Result, &card); err != nil {
		t.Fatalf("decode user card result: %v", err)
	}
	return card.IsAccountClosed
}

func contractFixture(t *testing.T, filename string) contractEnvelope {
	t.Helper()
	_, testFile, _, ok := runtime.Caller(0)
	if !ok {
		t.Fatal("resolve contract fixture path")
	}
	root := filepath.Join(filepath.Dir(testFile), "..", "..", "..", "..", "..")
	path := filepath.Join(root, "packages", "api-contract", "fixtures", filename)
	contents, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("read fixture %s: %v", filename, err)
	}
	var fixture contractEnvelope
	if err := json.Unmarshal(contents, &fixture); err != nil {
		t.Fatalf("decode fixture %s: %v", filename, err)
	}
	return fixture
}

func assertFixtureEnvelope(t *testing.T, actual contractEnvelope, fixture contractEnvelope) {
	t.Helper()
	if actual.Code != fixture.Code {
		t.Fatalf("code = %d, want fixture code %d", actual.Code, fixture.Code)
	}
	if fixture.MessageCode != "" && actual.MessageCode != fixture.MessageCode {
		t.Fatalf("messageCode = %q, want fixture messageCode %q", actual.MessageCode, fixture.MessageCode)
	}
	assertFixtureResult(t, actual.Result, fixture.Result)
	assertFixtureParams(t, actual.Params, fixture.Params)
}

func assertFixtureResult(t *testing.T, actual json.RawMessage, fixture json.RawMessage) {
	t.Helper()
	var actualValue any
	if err := json.Unmarshal(actual, &actualValue); err != nil {
		t.Fatalf("decode response result %q: %v", actual, err)
	}
	var fixtureValue any
	if err := json.Unmarshal(fixture, &fixtureValue); err != nil {
		t.Fatalf("decode fixture result %q: %v", fixture, err)
	}

	switch fixtureValue.(type) {
	case nil, string, bool, map[string]any, []any:
		if !reflect.DeepEqual(actualValue, fixtureValue) {
			t.Fatalf("result = %#v, want fixture result %#v", actualValue, fixtureValue)
		}
	case float64:
		if _, ok := actualValue.(float64); !ok {
			t.Fatalf("result = %#v, want numeric result as in fixture", actualValue)
		}
	default:
		t.Fatalf("unsupported fixture result type %T", fixtureValue)
	}
}

func assertFixtureParams(t *testing.T, actual map[string]any, fixture map[string]any) {
	t.Helper()
	for name, fixtureValue := range fixture {
		actualValue, ok := actual[name]
		if !ok {
			t.Fatalf("params.%s is missing, want fixture value %#v", name, fixtureValue)
		}
		if name == "retryAfterSeconds" {
			// The fixture establishes the field's presence; its countdown varies with request time.
			if retryAfterSeconds, ok := actualValue.(float64); !ok || retryAfterSeconds < 1 {
				t.Fatalf("params.%s = %#v, want positive number", name, actualValue)
			}
			continue
		}
		if !reflect.DeepEqual(actualValue, fixtureValue) {
			t.Fatalf("params.%s = %#v, want fixture value %#v", name, actualValue, fixtureValue)
		}
	}
	// 断言实际响应不包含 fixture 未声明的额外参数，防止原始解析错误串等敏感信息泄漏回归
	// （例如 parse-failed.json 声明 params:{}，若 400 又带上 params.error 应在此失败）。
	for name := range actual {
		if _, declared := fixture[name]; !declared {
			t.Fatalf("params.%s = %#v is present but not declared in fixture", name, actual[name])
		}
	}
}

func TestLoginHTTPContract(t *testing.T) {
	conn, router := setupHTTPContractTest(t)
	user := createHTTPContractUser(t, conn, contractTestID())

	body, err := json.Marshal(map[string]string{
		"username":          user.Username,
		"encryptedPassword": encryptLoginPassword(t, "secret123"),
	})
	if err != nil {
		t.Fatalf("marshal login request: %v", err)
	}
	recorder := serveJSON(router, "/api/login", string(body), "")
	if recorder.Code != http.StatusOK {
		t.Fatalf("login status = %d, want 200: %s", recorder.Code, recorder.Body.String())
	}
	response := decodeContractEnvelope(t, recorder)
	assertFixtureEnvelope(t, response, contractFixture(t, "login-success.json"))
	if string(response.Result) != `"登录成功"` {
		t.Fatalf("login result = %s, want login success message", response.Result)
	}
	if recorder.Header().Get("New-Token") == "" {
		t.Fatal("login response missing New-Token header")
	}
	if !strings.Contains(recorder.Header().Get("Set-Cookie"), "access_token=") {
		t.Fatal("login response missing access_token session cookie")
	}
}

func TestLoginHTTPContractBusinessFailureAndRateLimit(t *testing.T) {
	t.Run("business failure remains HTTP 200", func(t *testing.T) {
		_, router := setupHTTPContractTest(t)
		body, err := json.Marshal(map[string]string{
			"username":          "missing-contract-user",
			"encryptedPassword": encryptLoginPassword(t, "incorrect123"),
		})
		if err != nil {
			t.Fatalf("marshal invalid login request: %v", err)
		}
		recorder := serveJSON(router, "/api/login", string(body), "")
		if recorder.Code != http.StatusOK {
			t.Fatalf("business failure status = %d, want 200", recorder.Code)
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "account-close-invalid-credentials.json"))
	})

	t.Run("stale encrypted password payload stays an invalid-request business failure", func(t *testing.T) {
		_, router := setupHTTPContractTest(t)
		body, err := json.Marshal(map[string]string{
			"username":          "missing-contract-user",
			"encryptedPassword": encryptLoginPasswordAt(t, "secret123", time.Now().Add(-10*time.Minute).UnixMilli()),
		})
		if err != nil {
			t.Fatalf("marshal stale-payload login request: %v", err)
		}
		recorder := serveJSON(router, "/api/login", string(body), "")
		if recorder.Code != http.StatusOK {
			t.Fatalf("stale-payload status = %d, want 200", recorder.Code)
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "login-invalid-request.json"))
	})

	t.Run("rate limit returns 429 with retry metadata", func(t *testing.T) {
		_, router := setupHTTPContractTest(t)
		for attempt := 0; attempt < 5; attempt++ {
			recorder := serveJSON(router, "/api/login", "{", "")
			if recorder.Code != http.StatusOK {
				t.Fatalf("attempt %d status = %d, want 200", attempt+1, recorder.Code)
			}
		}
		recorder := serveJSON(router, "/api/login", "{", "")
		if recorder.Code != http.StatusTooManyRequests {
			t.Fatalf("rate limited status = %d, want 429", recorder.Code)
		}
		response := decodeContractEnvelope(t, recorder)
		assertFixtureEnvelope(t, response, contractFixture(t, "login-rate-limited.json"))
		assertRetryAfter(t, recorder, response, middleware.RateLimitLogin)
	})
}

func TestOidcExchangeHTTPContractInvalidRequest(t *testing.T) {
	_, router := setupHTTPContractTest(t)
	recorder := serveJSON(router, "/api/auth/oidc/exchange", "{", "")
	if recorder.Code != http.StatusBadRequest {
		t.Fatalf("OIDC exchange invalid request status = %d, want 400", recorder.Code)
	}
	assertFixtureEnvelope(
		t,
		decodeContractEnvelope(t, recorder),
		contractFixture(t, "invalid-format.json"),
	)
}

func TestWriteTopicHTTPContract(t *testing.T) {
	t.Run("success", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		user := createHTTPContractUser(t, conn, contractTestID())
		categoryID := contractTestID()
		if err := conn.Create(&category.Entity{Id: categoryID, Name: "Contract", Slug: fmt.Sprintf("contract-%d", categoryID)}).Error; err != nil {
			t.Fatalf("create contract category: %v", err)
		}
		body := fmt.Sprintf(`{"title":"Contract topic","content":"Contract topic content is long enough for default posting rules.","categoryId":[%d],"topicStatus":1}`, categoryID)
		recorder := serveJSON(router, "/api/forum/topics/write", body, contractSessionToken(t, user))
		if recorder.Code != http.StatusOK {
			t.Fatalf("topic success status = %d, want 200: %s", recorder.Code, recorder.Body.String())
		}
		response := decodeContractEnvelope(t, recorder)
		assertFixtureEnvelope(t, response, contractFixture(t, "topic-write-success.json"))
		var topicID uint64
		if err := json.Unmarshal(response.Result, &topicID); err != nil || topicID == 0 {
			t.Fatalf("topic success result = %s, want positive numeric topic id: %v", response.Result, err)
		}
	})

	t.Run("unicode title limit counts code points", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		posting := defaultconfig.GetDefaultPostingSettingsConfig()
		posting.TextControl.MinTitleLength = 3
		posting.TextControl.MaxTitleLength = 4
		persistHTTPContractConfig(t, conn, pageConfig.PostingSettings, posting)
		hotdataserve.ClearPostingSettingsConfigCache()

		user := createHTTPContractUser(t, conn, contractTestID())
		categoryID := contractTestID()
		if err := conn.Create(&category.Entity{Id: categoryID, Name: "Unicode", Slug: fmt.Sprintf("unicode-%d", categoryID)}).Error; err != nil {
			t.Fatalf("create unicode category: %v", err)
		}
		token := contractSessionToken(t, user)
		for _, title := range []string{"aaaa", "汉汉汉汉", "😀😀😀😀", "a汉😀b"} {
			body := fmt.Sprintf(`{"title":%q,"content":"Unicode title contract content.","categoryId":[%d],"topicStatus":1}`, title, categoryID)
			recorder := serveJSON(router, "/api/forum/topics/write", body, token)
			if recorder.Code != http.StatusOK {
				t.Fatalf("title %q status = %d, want 200: %s", title, recorder.Code, recorder.Body.String())
			}
			if response := decodeContractEnvelope(t, recorder); response.Code != 0 {
				t.Fatalf("title %q response = %#v, must pass title length validation", title, response)
			}
		}

		// Keep length boundary requests independent from the five-write rate limit.
		ratelimit.Default().ResetAll()
		shortBody := fmt.Sprintf(`{"title":"汉😀","content":"Unicode title contract content.","categoryId":[%d],"topicStatus":1}`, categoryID)
		shortResponse := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", shortBody, token))
		if shortResponse.MessageCode != "topic.title.tooShort" || shortResponse.Params["minLength"] != float64(3) {
			t.Fatalf("short Unicode title response = %#v", shortResponse)
		}

		body := fmt.Sprintf(`{"title":"汉汉汉汉汉","content":"Unicode title contract content.","categoryId":[%d],"topicStatus":1}`, categoryID)
		recorder := serveJSON(router, "/api/forum/topics/write", body, token)
		response := decodeContractEnvelope(t, recorder)
		if response.MessageCode != "topic.title.tooLong" || response.Params["maxLength"] != float64(4) {
			t.Fatalf("too-long title response = %#v, want topic.title.tooLong maxLength=4", response)
		}
	})

	t.Run("unicode topic content limit counts code points", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		posting := defaultconfig.GetDefaultPostingSettingsConfig()
		posting.TextControl.MinPostLength = 3
		posting.TextControl.MaxPostLength = 4
		persistHTTPContractConfig(t, conn, pageConfig.PostingSettings, posting)
		hotdataserve.ClearPostingSettingsConfigCache()

		user := createHTTPContractUser(t, conn, contractTestID())
		categoryID := contractTestID()
		if err := conn.Create(&category.Entity{Id: categoryID, Name: "Unicode Content", Slug: fmt.Sprintf("unicode-content-%d", categoryID)}).Error; err != nil {
			t.Fatalf("create unicode content category: %v", err)
		}
		token := contractSessionToken(t, user)
		body := fmt.Sprintf(`{"title":"Valid title","content":"汉😀ab","categoryId":[%d],"topicStatus":1}`, categoryID)
		if response := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", body, token)); response.Code != 0 {
			t.Fatalf("four-rune content response = %#v, must pass content length validation", response)
		}

		shortBody := fmt.Sprintf(`{"title":"Valid title","content":"汉😀","categoryId":[%d],"topicStatus":1}`, categoryID)
		shortResponse := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", shortBody, token))
		if shortResponse.MessageCode != "topic.content.tooShort" || shortResponse.Params["minLength"] != float64(3) {
			t.Fatalf("short Unicode body response = %#v", shortResponse)
		}

		body = fmt.Sprintf(`{"title":"Valid title","content":"汉汉汉汉汉","categoryId":[%d],"topicStatus":1}`, categoryID)
		response := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", body, token))
		if response.MessageCode != "topic.content.tooLong" || response.Params["maxLength"] != float64(4) {
			t.Fatalf("too-long content response = %#v, want topic.content.tooLong maxLength=4", response)
		}
	})

	t.Run("moment accepts empty title and stores no derived title", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		user := createHTTPContractUser(t, conn, contractTestID())
		categoryID := contractTestID()
		if err := conn.Create(&category.Entity{Id: categoryID, Name: "Moments", Slug: fmt.Sprintf("moments-%d", categoryID)}).Error; err != nil {
			t.Fatalf("create moment category: %v", err)
		}
		body := fmt.Sprintf(`{"title":"","content":"Sunny campus moment body without a title.","categoryId":[%d],"topicStatus":1,"contentType":2}`, categoryID)
		recorder := serveJSON(router, "/api/forum/topics/write", body, contractSessionToken(t, user))
		if recorder.Code != http.StatusOK {
			t.Fatalf("moment write status = %d, want 200: %s", recorder.Code, recorder.Body.String())
		}
		response := decodeContractEnvelope(t, recorder)
		if response.Code != 0 {
			t.Fatalf("moment write response = %#v, want success with empty title", response)
		}
		var topicID uint64
		if err := json.Unmarshal(response.Result, &topicID); err != nil || topicID == 0 {
			t.Fatalf("moment write result = %s, want positive numeric topic id: %v", response.Result, err)
		}
		topic := topics.Get(topicID)
		if topic.Id == 0 || topic.Title != "" {
			t.Fatalf("stored topic = %#v, want empty title", topic)
		}
		firstPost := posts.Get(topic.FirstPostId)
		if firstPost.ContentType != posts.ContentTypeThought {
			t.Fatalf("first post contentType = %d, want %d", firstPost.ContentType, posts.ContentTypeThought)
		}
	})

	t.Run("whitespace-only moment title normalizes to empty", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		user := createHTTPContractUser(t, conn, contractTestID())
		categoryID := contractTestID()
		if err := conn.Create(&category.Entity{Id: categoryID, Name: "Blank Moments", Slug: fmt.Sprintf("blank-moments-%d", categoryID)}).Error; err != nil {
			t.Fatalf("create blank moment category: %v", err)
		}
		body := fmt.Sprintf(`{"title":"   ","content":"Moment body survives blank title normalization.","categoryId":[%d],"topicStatus":1,"contentType":2}`, categoryID)
		response := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", body, contractSessionToken(t, user)))
		if response.Code != 0 {
			t.Fatalf("blank-title moment response = %#v, want success", response)
		}
		var topicID uint64
		if err := json.Unmarshal(response.Result, &topicID); err != nil || topicID == 0 {
			t.Fatalf("blank-title moment result = %s, want topic id: %v", response.Result, err)
		}
		if topic := topics.Get(topicID); topic.Title != "" {
			t.Fatalf("stored title = %q, want normalized empty title", topic.Title)
		}
	})

	t.Run("forum topic still rejects an empty title with the legacy failure", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		user := createHTTPContractUser(t, conn, contractTestID())
		categoryID := contractTestID()
		if err := conn.Create(&category.Entity{Id: categoryID, Name: "Required Titles", Slug: fmt.Sprintf("required-titles-%d", categoryID)}).Error; err != nil {
			t.Fatalf("create required-title category: %v", err)
		}
		body := fmt.Sprintf(`{"title":"","content":"Article body that is long enough for posting rules.","categoryId":[%d],"topicStatus":1,"contentType":3}`, categoryID)
		recorder := serveJSON(router, "/api/forum/topics/write", body, contractSessionToken(t, user))
		if recorder.Code != http.StatusOK {
			t.Fatalf("empty article title status = %d, want legacy HTTP 200 validation failure", recorder.Code)
		}
		response := decodeContractEnvelope(t, recorder)
		if response.MessageCode != "common.request.invalidParams" || len(response.Params) != 0 {
			t.Fatalf("empty article title response = %#v, want common.request.invalidParams without params", response)
		}
	})

	t.Run("visible text length ignores Markdown syntax", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		posting := defaultconfig.GetDefaultPostingSettingsConfig()
		posting.TextControl.MinPostLength = 3
		posting.TextControl.MaxPostLength = 4
		persistHTTPContractConfig(t, conn, pageConfig.PostingSettings, posting)
		hotdataserve.ClearPostingSettingsConfigCache()

		user := createHTTPContractUser(t, conn, contractTestID())
		categoryID := contractTestID()
		if err := conn.Create(&category.Entity{Id: categoryID, Name: "Visible Text", Slug: fmt.Sprintf("visible-text-%d", categoryID)}).Error; err != nil {
			t.Fatalf("create visible text category: %v", err)
		}
		token := contractSessionToken(t, user)

		// 样例数超过写操作限流配额，逐条重置，避免 429 掩盖长度校验。
		tooShort := []string{
			"**a**",                           // 粗体标记：可见 1 码点
			"[ab](https://example.com)",       // 链接：仅标签计入，可见 2
			"![x](https://example.com/i.png)", // 图片：可见 0
			"[:sticker:smile:]",               // 贴纸：可见 0
			"https://example.com",             // 裸链接：可见 0
			"**你好**",                          // 可见 2
		}
		for _, content := range tooShort {
			ratelimit.Default().ResetAll()
			body := fmt.Sprintf(`{"title":"Valid title","content":%q,"categoryId":[%d],"topicStatus":1}`, content, categoryID)
			response := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", body, token))
			if response.MessageCode != "topic.content.tooShort" || response.Params["minLength"] != float64(3) {
				t.Fatalf("content %q response = %#v, want topic.content.tooShort minLength=3", content, response)
			}
		}

		ratelimit.Default().ResetAll()
		tooLong := "**你好世界**[ab](https://example.com)" // 可见 6 码点，超过上限 4
		body := fmt.Sprintf(`{"title":"Valid title","content":%q,"categoryId":[%d],"topicStatus":1}`, tooLong, categoryID)
		response := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", body, token))
		if response.MessageCode != "topic.content.tooLong" || response.Params["maxLength"] != float64(4) {
			t.Fatalf("content %q response = %#v, want topic.content.tooLong maxLength=4", tooLong, response)
		}

		ratelimit.Default().ResetAll()
		accepted := "**你好世界**" // 可见 4 码点，正好达到下限与上限
		body = fmt.Sprintf(`{"title":"Valid title","content":%q,"categoryId":[%d],"topicStatus":1}`, accepted, categoryID)
		if response := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", body, token)); response.Code != 0 {
			t.Fatalf("content %q response = %#v, want success at 4 visible runes", accepted, response)
		}

		ratelimit.Default().ResetAll()
		// 源文本远超上限、可见文字正好 4：链接目标不计入上限。
		destinationOnly := "[你好世界](https://example.com/very/long/path/that/exceeds/the/limit)"
		body = fmt.Sprintf(`{"title":"Valid title","content":%q,"categoryId":[%d],"topicStatus":1}`, destinationOnly, categoryID)
		if response := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", body, token)); response.Code != 0 {
			t.Fatalf("content %q response = %#v, want success: link destination is not visible text", destinationOnly, response)
		}
	})

	t.Run("oversized markdown source is rejected", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		posting := defaultconfig.GetDefaultPostingSettingsConfig()
		posting.TextControl.MinPostLength = 3
		posting.TextControl.MaxPostLength = 15
		persistHTTPContractConfig(t, conn, pageConfig.PostingSettings, posting)
		hotdataserve.ClearPostingSettingsConfigCache()

		user := createHTTPContractUser(t, conn, contractTestID())
		categoryID := contractTestID()
		if err := conn.Create(&category.Entity{Id: categoryID, Name: "Oversized Source", Slug: fmt.Sprintf("oversized-source-%d", categoryID)}).Error; err != nil {
			t.Fatalf("create oversized source category: %v", err)
		}
		token := contractSessionToken(t, user)

		// 可见文字 5 个码点（满足下限与上限），但链接目标把源文本堆到 5000+ 码点：
		// 源文本护栏拒绝，maxPostLength 不能变成无限存档 Markdown 的邀请。
		source := "[aaaaa](" + strings.Repeat("x", 5000) + ")"
		body := fmt.Sprintf(`{"title":"Valid title","content":%q,"categoryId":[%d],"topicStatus":1}`, source, categoryID)
		response := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", body, token))
		if response.MessageCode != "topic.content.tooLong" || response.Params["maxLength"] != float64(15) {
			t.Fatalf("oversized source response = %#v, want topic.content.tooLong maxLength=15", response)
		}

		ratelimit.Default().ResetAll()
		// 正常长度的链接不受护栏影响（源文本低于护栏下限）。
		withinGuard := "[你好世界](https://example.com/a/b)"
		body = fmt.Sprintf(`{"title":"Valid title","content":%q,"categoryId":[%d],"topicStatus":1}`, withinGuard, categoryID)
		if response := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", body, token)); response.Code != 0 {
			t.Fatalf("within-guard source response = %#v, want success", response)
		}
	})

	t.Run("oversized source with short visible text is rejected as tooLong", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		posting := defaultconfig.GetDefaultPostingSettingsConfig()
		posting.TextControl.MinPostLength = 3
		posting.TextControl.MaxPostLength = 15
		persistHTTPContractConfig(t, conn, pageConfig.PostingSettings, posting)
		hotdataserve.ClearPostingSettingsConfigCache()

		user := createHTTPContractUser(t, conn, contractTestID())
		categoryID := contractTestID()
		if err := conn.Create(&category.Entity{Id: categoryID, Name: "Guard Order", Slug: fmt.Sprintf("guard-order-%d", categoryID)}).Error; err != nil {
			t.Fatalf("create guard order category: %v", err)
		}
		token := contractSessionToken(t, user)

		// 源文本超护栏且可见文字也低于下限：护栏是纯字节扫描，必须先于
		// VisibleTextLength 的 goldmark 解析执行，按 tooLong 拒绝。
		source := "[a](" + strings.Repeat("x", 5000) + ")"
		body := fmt.Sprintf(`{"title":"Valid title","content":%q,"categoryId":[%d],"topicStatus":1}`, source, categoryID)
		response := decodeContractEnvelope(t, serveJSON(router, "/api/forum/topics/write", body, token))
		if response.MessageCode != "topic.content.tooLong" || response.Params["maxLength"] != float64(15) {
			t.Fatalf("oversized source with short visible response = %#v, want topic.content.tooLong maxLength=15", response)
		}
	})

	t.Run("oversized request body is rejected", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		user := createHTTPContractUser(t, conn, contractTestID())
		categoryID := contractTestID()
		if err := conn.Create(&category.Entity{Id: categoryID, Name: "Oversized Body", Slug: fmt.Sprintf("oversized-body-%d", categoryID)}).Error; err != nil {
			t.Fatalf("create oversized body category: %v", err)
		}

		// 超过路由硬上限的请求体按解析失败 400 拒绝，不进入控制器；宽松绑定只对
		// 上限内的解析错误保持 HTTP 200 业务失败语义。
		body := fmt.Sprintf(`{"title":"Valid title","content":%q,"categoryId":[%d],"topicStatus":1}`, strings.Repeat("a", maxContentWriteBodyBytes), categoryID)
		recorder := serveJSON(router, "/api/forum/topics/write", body, contractSessionToken(t, user))
		if recorder.Code != http.StatusBadRequest {
			t.Fatalf("oversized body status = %d, want 400: %s", recorder.Code, recorder.Body.String())
		}
		if response := decodeContractEnvelope(t, recorder); response.MessageCode != "common.request.parseFailed" {
			t.Fatalf("oversized body response = %#v, want common.request.parseFailed", response)
		}
	})

	t.Run("missing session returns 401", func(t *testing.T) {
		_, router := setupHTTPContractTest(t)
		recorder := serveJSON(router, "/api/forum/topics/write", `{}`, "")
		if recorder.Code != http.StatusUnauthorized {
			t.Fatalf("unauthenticated status = %d, want 401", recorder.Code)
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "auth-required.json"))
	})

	t.Run("frozen account returns 403", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		user := createHTTPContractUser(t, conn, contractTestID())
		if err := conn.Model(user).Update("is_frozen", users.StatusFrozen).Error; err != nil {
			t.Fatalf("freeze contract user: %v", err)
		}
		recorder := serveJSON(router, "/api/forum/topics/write", `{}`, contractSessionToken(t, user))
		if recorder.Code != http.StatusForbidden {
			t.Fatalf("frozen account status = %d, want 403", recorder.Code)
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "account-frozen.json"))
	})

	t.Run("malformed body remains a legacy HTTP 200 validation failure", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		user := createHTTPContractUser(t, conn, contractTestID())
		recorder := serveJSON(router, "/api/forum/topics/write", "{", contractSessionToken(t, user))
		if recorder.Code != http.StatusOK {
			t.Fatalf("invalid topic request status = %d, want 200", recorder.Code)
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "invalid-params.json"))
	})

	t.Run("rate limit returns 429 with retry metadata", func(t *testing.T) {
		conn, router := setupHTTPContractTest(t)
		user := createHTTPContractUser(t, conn, contractTestID())
		token := contractSessionToken(t, user)
		for attempt := 0; attempt < 5; attempt++ {
			recorder := serveJSON(router, "/api/forum/topics/write", "{", token)
			if recorder.Code != http.StatusOK {
				t.Fatalf("attempt %d status = %d, want 200", attempt+1, recorder.Code)
			}
		}
		recorder := serveJSON(router, "/api/forum/topics/write", "{", token)
		if recorder.Code != http.StatusTooManyRequests {
			t.Fatalf("rate limited status = %d, want 429", recorder.Code)
		}
		response := decodeContractEnvelope(t, recorder)
		assertFixtureEnvelope(t, response, contractFixture(t, "topic-write-rate-limited.json"))
		assertRetryAfter(t, recorder, response, middleware.RateLimitTopicWrite)
	})
}

func assertRetryAfter(t *testing.T, recorder *httptest.ResponseRecorder, response contractEnvelope, action string) {
	t.Helper()
	retryAfter, err := strconv.Atoi(recorder.Header().Get("Retry-After"))
	if err != nil || retryAfter < 1 {
		t.Fatalf("Retry-After = %q, want positive integer", recorder.Header().Get("Retry-After"))
	}
	if response.Params["action"] != action {
		t.Fatalf("rate limit action = %#v, want %q", response.Params["action"], action)
	}
	retryAfterSeconds, ok := response.Params["retryAfterSeconds"].(float64)
	if !ok || retryAfterSeconds < 1 {
		t.Fatalf("retryAfterSeconds = %#v, want positive number", response.Params["retryAfterSeconds"])
	}
	if int(retryAfterSeconds) != retryAfter {
		t.Fatalf("retryAfterSeconds = %v, Retry-After = %d", retryAfterSeconds, retryAfter)
	}
}
