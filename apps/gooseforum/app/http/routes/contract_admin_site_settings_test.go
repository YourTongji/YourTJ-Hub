package routes

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/netip"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/buildinfo"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/safefetch"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/securestore"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/api"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pageConfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/httpnotifyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/themeservice"
	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

// 本文件覆盖 SiteManager 权限组 24 条站点设置路由的契约测试（issue #277 P3 切片五）。
// 各 pageConfig 行在子测试间清理，避免同进程共享库串扰；GET 成功场景一律显式持久化
// 确定性配置，不依赖 defaultconfig 内嵌默认值；security/posting/rateLimit 三类行由
// 共享 harness（setupHTTPContractTest）管理，本文件覆盖后由双方 cleanup 依次恢复。

// 契约主题配置：与 fixtures/admin-site-theme-success.json 完全一致（全字段、合法值，
// normalize 恒等）。名称必须是内建默认主题名 gf-light/gf-dark，否则 normalize 会把
// 未知名称改写成 fallback 主题名。
const contractSiteThemeLightJSON = `{"name":"gf-light","label":"契约亮色","colorScheme":"light","tokens":{` +
	`"color-base-100":"#ffffff","color-base-200":"#f6f6f6","color-base-300":"#e6e6e6",` +
	`"color-base-content":"#1a1a1a","color-icon-muted":"#6b6b6b","color-line":"#d6d6d6",` +
	`"color-primary":"#2563eb","color-primary-content":"#ffffff","color-secondary":"#0d9488",` +
	`"color-secondary-content":"#ffffff","color-accent":"#7c3aed","color-accent-content":"#ffffff",` +
	`"color-neutral":"#374151","color-neutral-content":"#ffffff","color-info":"#0284c7",` +
	`"color-info-content":"#ffffff","color-success":"#16a34a","color-success-content":"#ffffff",` +
	`"color-warning":"#d97706","color-warning-content":"#1a1a1a","color-error":"#dc2626",` +
	`"color-error-content":"#ffffff","radius-selector":"0.5rem","radius-field":"0.25rem",` +
	`"radius-box":"0.75rem","size-selector":"0.25rem","size-field":"0.25rem","border":"1px","depth":"0"}}`

const contractSiteThemeDarkJSON = `{"name":"gf-dark","label":"契约暗色","colorScheme":"dark","tokens":{` +
	`"color-base-100":"#1f2937","color-base-200":"#111827","color-base-300":"#030712",` +
	`"color-base-content":"#f9fafb","color-icon-muted":"#9ca3af","color-line":"#374151",` +
	`"color-primary":"#3b82f6","color-primary-content":"#ffffff","color-secondary":"#14b8a6",` +
	`"color-secondary-content":"#ffffff","color-accent":"#8b5cf6","color-accent-content":"#ffffff",` +
	`"color-neutral":"#4b5563","color-neutral-content":"#ffffff","color-info":"#38bdf8",` +
	`"color-info-content":"#ffffff","color-success":"#22c55e","color-success-content":"#ffffff",` +
	`"color-warning":"#f59e0b","color-warning-content":"#1a1a1a","color-error":"#ef4444",` +
	`"color-error-content":"#ffffff","radius-selector":"0.5rem","radius-field":"0.25rem",` +
	`"radius-box":"0.75rem","size-selector":"0.25rem","size-field":"0.25rem","border":"1px","depth":"0"}}`

const contractSiteThemeConfigJSON = `{"version":3,"enabled":true,"themes":[` +
	contractSiteThemeLightJSON + `,` + contractSiteThemeDarkJSON +
	`],"publishedAt":"2026-01-02T03:04:05Z"}`

// setupAdminSiteContractTest 在共享 harness（setupHTTPContractTest）之上注册
// SiteManager 权限组 24 条路由，中间件链与 route4api.go 的生产注册保持一致
// （JWTAuthCheck + CheckWritableAccount 公共链 + CheckPermission(SiteManager) 子组）。
// 站点设置相关缓存（含 onesystem 凭证缓存与主题缓存）在首尾清空，避免共享进程内串扰。
func setupAdminSiteContractTest(t *testing.T) (*gorm.DB, *gin.Engine) {
	t.Helper()
	conn, router := setupHTTPContractTest(t)
	if err := ensureContractTables(conn, &rolePermissionRs.Entity{}); err != nil {
		t.Fatalf("migrate admin site contract tables: %v", err)
	}
	clearAdminSiteCaches()
	t.Cleanup(clearAdminSiteCaches)

	siteAPI := router.Group("/api/admin",
		middleware.JWTAuthCheck,
		middleware.CheckWritableAccount,
		middleware.CheckPermission(permission.SiteManager),
	)
	siteAPI.GET("/server-version", UpButterReq(api.ServerVersion))
	siteAPI.GET("/site-settings", UpButterReq(api.GetSiteSettings))
	siteAPI.POST("/save-site-settings", UpButterReq(api.SaveSiteSettings))
	siteAPI.GET("/site-chrome", UpButterReq(api.GetSiteChrome))
	siteAPI.POST("/save-site-chrome", UpButterReq(api.SaveSiteChrome))
	siteAPI.GET("/site-theme", UpButterReq(api.GetSiteTheme))
	siteAPI.POST("/save-site-theme", UpButterReq(api.SaveSiteTheme))
	siteAPI.POST("/publish-site-theme", UpButterReq(api.PublishSiteTheme))
	siteAPI.GET("/security-settings", UpButterReq(api.GetSecuritySettings))
	siteAPI.POST("/save-security-settings", UpButterReq(api.SaveSecuritySettings))
	siteAPI.GET("/posting-settings", UpButterReq(api.GetPostingSettings))
	siteAPI.POST("/save-posting-settings", UpButterReq(api.SavePostingSettings))
	siteAPI.GET("/rate-limit-settings", UpButterReq(api.GetRateLimitSettings))
	siteAPI.POST("/save-rate-limit-settings", UpButterReq(api.SaveRateLimitSettings))
	siteAPI.GET("/http-notify-settings", UpButterReq(api.GetHttpNotifySettings))
	siteAPI.POST("/save-http-notify-settings", UpButterReq(api.SaveHttpNotifySettings))
	siteAPI.POST("/test-http-notify-endpoint", UpButterReq(api.TestHttpNotifyEndpoint))
	siteAPI.GET("/onesystem-settings", UpButterReq(api.GetOnesystemSettings))
	siteAPI.POST("/save-onesystem-settings", UpButterReq(api.SaveOnesystemSettings))
	siteAPI.GET("/ai-summary-settings", UpButterReq(api.GetAiSummarySettings))
	siteAPI.POST("/save-ai-summary-settings", UpButterReq(api.SaveAiSummarySettings))
	siteAPI.POST("/ai-summary-models", UpButterReq(api.ListAiSummaryModels))
	siteAPI.GET("/terms-of-service", UpButterReq(api.GetTermsOfService))
	siteAPI.POST("/save-terms-of-service", UpButterReq(api.SaveTermsOfService))
	siteAPI.GET("/privacy-policy", UpButterReq(api.GetPrivacyPolicy))
	siteAPI.POST("/save-privacy-policy", UpButterReq(api.SavePrivacyPolicy))
	return conn, router
}

func clearAdminSiteCaches() {
	hotdataserve.ClearSiteSettingsConfigCache()
	hotdataserve.ClearSiteChromeConfigCache()
	hotdataserve.ClearHttpNotifyConfigCache()
	hotdataserve.ClearOnesystemSettingsConfigCache()
	hotdataserve.ClearAiSummarySettingsConfigCache()
	hotdataserve.ClearTermsOfServiceConfigCache()
	hotdataserve.ClearPrivacyPolicyConfigCache()
	themeservice.ClearCaches()
}

// createContractSiteManager 创建登录用户并授予 SiteManager 权限
// （复用 grantContractPermission：独立角色 ID，规避 10min 权限缓存串扰）。
func createContractSiteManager(t *testing.T, conn *gorm.DB) *users.EntityComplete {
	t.Helper()
	user := createHTTPContractUser(t, conn, contractTestID())
	grantContractPermission(t, conn, user.Id, permission.SiteManager)
	return user
}

// serveAdminSiteOK 以 SiteManager 身份调用路由并断言 HTTP 200 + fixture 信封。
func serveAdminSiteOK(t *testing.T, conn *gorm.DB, router *gin.Engine, method, path, body, fixture string) {
	t.Helper()
	recorder := serveAdminSiteRaw(t, conn, router, method, path, body)
	assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, fixture))
}

// serveAdminSiteRaw 以 SiteManager 身份调用路由，返回原始 recorder 供动态结果的结构化断言。
func serveAdminSiteRaw(t *testing.T, conn *gorm.DB, router *gin.Engine, method, path, body string) *httptest.ResponseRecorder {
	t.Helper()
	manager := createContractSiteManager(t, conn)
	recorder := serveAuthSecurityJSON(router, method, path, body, contractSessionToken(t, manager))
	if recorder.Code != http.StatusOK {
		t.Fatalf("status = %d, want 200: %s", recorder.Code, recorder.Body.String())
	}
	return recorder
}

// adminSiteGuardScenarios 跑 24 条路由公共的中间件守卫场景：
// 未登录 401 / 冻结账号 403 / 无 SiteManager 权限 403（params.permission="站点管理"）。
func adminSiteGuardScenarios(t *testing.T, method, path, fixturePrefix string) {
	t.Run("missing session returns 401", func(t *testing.T) {
		_, router := setupAdminSiteContractTest(t)
		recorder := serveAuthSecurityJSON(router, method, path, `{}`, "")
		if recorder.Code != http.StatusUnauthorized {
			t.Fatalf("unauthenticated status = %d, want 401: %s", recorder.Code, recorder.Body.String())
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "auth-required.json"))
	})

	t.Run("frozen account returns 403", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		user := createHTTPContractUser(t, conn, contractTestID())
		if err := conn.Model(user).Update("is_frozen", users.StatusFrozen).Error; err != nil {
			t.Fatalf("freeze contract user: %v", err)
		}
		recorder := serveAuthSecurityJSON(router, method, path, `{}`, contractSessionToken(t, user))
		if recorder.Code != http.StatusForbidden {
			t.Fatalf("frozen account status = %d, want 403: %s", recorder.Code, recorder.Body.String())
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "account-frozen.json"))
	})

	t.Run("user without SiteManager returns 403", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		user := createHTTPContractUser(t, conn, contractTestID())
		recorder := serveAuthSecurityJSON(router, method, path, `{}`, contractSessionToken(t, user))
		if recorder.Code != http.StatusForbidden {
			t.Fatalf("permission denied status = %d, want 403: %s", recorder.Code, recorder.Body.String())
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "admin-ai-summary-settings-permission-denied.json"))
	})
}

// decodeSiteResult 把成功信封的 result 解码为 map 供动态字段（时间戳等）结构化断言。
func decodeSiteResult(t *testing.T, recorder *httptest.ResponseRecorder) map[string]any {
	t.Helper()
	response := decodeContractEnvelope(t, recorder)
	if response.Code != 0 {
		t.Fatalf("envelope = %#v, want success", response)
	}
	var result map[string]any
	if err := json.Unmarshal(response.Result, &result); err != nil {
		t.Fatalf("decode result %s: %v", response.Result, err)
	}
	return result
}

func TestAdminServerVersionHTTPContract(t *testing.T) {
	path := "/api/admin/server-version"

	t.Run("success returns the compiled build metadata", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodGet, path, "")
		response := decodeContractEnvelope(t, recorder)
		var info buildinfo.Info
		if err := json.Unmarshal(response.Result, &info); err != nil {
			t.Fatalf("decode server version result %s: %v", response.Result, err)
		}
		if want := buildinfo.Get(); info != want {
			t.Fatalf("server version = %#v, want buildinfo.Get() %#v", info, want)
		}
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-server-version")
}

func TestAdminGetSiteSettingsHTTPContract(t *testing.T) {
	path := "/api/admin/site-settings"

	t.Run("success returns the stored site settings", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.SiteSettings, pageConfig.SiteSettingsConfig{
			SiteName:        "契约站点",
			SiteLogo:        "/static/logo.webp",
			SiteDescription: "契约描述",
			SiteKeywords:    "契约,测试",
			SiteUrl:         "https://contract.example.test",
			SiteEmail:       "hi@contract.example.test",
			ExternalLinks: "<meta name=\"keywords\" content=\"contract,test\"/>\n" +
				"<link rel=\"alternate\" href=\"https://contract.example.test/feed.atom\"/>",
			TrustedExternalDomains: []string{"github.com", "bilibili.com"},
		})
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-site-settings-success.json")
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-site-settings")
}

func TestAdminSaveSiteSettingsHTTPContract(t *testing.T) {
	path := "/api/admin/save-site-settings"

	t.Run("success replaces the stored site settings", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.SiteSettings).Delete(&pageConfig.Entity{})
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"siteName":"新站点","siteLogo":"","siteDescription":"d","siteKeywords":"k","siteUrl":"https://new.example.test","siteEmail":"","externalLinks":"","trustedExternalDomains":["github.com"]}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.SiteSettings, pageConfig.SiteSettingsConfig{})
		if stored.SiteName != "新站点" || stored.SiteUrl != "https://new.example.test" {
			t.Fatalf("stored site settings = %#v, want submitted values", stored)
		}
		if len(stored.TrustedExternalDomains) != 1 || stored.TrustedExternalDomains[0] != "github.com" {
			t.Fatalf("stored trustedExternalDomains = %#v, want [github.com]", stored.TrustedExternalDomains)
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-site-settings")
}

func TestAdminGetSiteChromeHTTPContract(t *testing.T) {
	path := "/api/admin/site-chrome"

	t.Run("success returns the stored chrome configuration", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.SiteChrome, pageConfig.SiteChromeConfig{
			Header: []pageConfig.ChromeItem{
				{ID: "sponsors", Enabled: true, Type: "link", Label: "Sponsors", I18nLabel: "shell.nav.sponsors", URL: "/sponsors"},
			},
			MainMenu: []pageConfig.ChromeItem{
				{ID: "home", Enabled: true, Type: "link", Label: "首页", I18nLabel: "shell.nav.home", URL: "/"},
			},
			Resources: []pageConfig.ChromeItem{
				{ID: "docs", Enabled: false, Type: "link", Label: "文档", I18nLabel: "shell.nav.docs", URL: "/docs"},
			},
			SidebarGroups: []pageConfig.ChromeGroup{
				{ID: "g1", Title: "契约分组", I18nLabel: "shell.group.contract", Items: []pageConfig.ChromeItem{
					{ID: "i1", Enabled: true, Type: "link", Label: "条目", I18nLabel: "shell.item.contract", URL: "/item"},
				}},
			},
			FooterInfo: pageConfig.FooterInfo{
				Primary: []pageConfig.PItem{{Content: "契约页脚"}},
				List:    []pageConfig.FooterItem{{Name: "GitHub", Url: "https://example.test"}},
			},
			BrandType: "text",
			BrandText: "契约品牌",
		})
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-site-chrome-success.json")
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-site-chrome")
}

func TestAdminSaveSiteChromeHTTPContract(t *testing.T) {
	path := "/api/admin/save-site-chrome"

	t.Run("success replaces the stored chrome configuration", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.SiteChrome).Delete(&pageConfig.Entity{})
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"header":[],"mainMenu":[],"resources":[],"sidebarGroups":[],"footerInfo":{"primary":[],"list":[]},"brandType":"text","brandText":"新品牌","brandImage":""}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.SiteChrome, pageConfig.SiteChromeConfig{})
		if stored.BrandText != "新品牌" {
			t.Fatalf("stored chrome = %#v, want submitted brandText", stored)
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-site-chrome")
}

func TestAdminGetSiteThemeHTTPContract(t *testing.T) {
	path := "/api/admin/site-theme"

	t.Run("success returns the normalized stored theme configuration", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.SiteTheme, json.RawMessage(contractSiteThemeConfigJSON))
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-site-theme-success.json")
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-site-theme")
}

func TestAdminSaveSiteThemeHTTPContract(t *testing.T) {
	path := "/api/admin/save-site-theme"

	t.Run("success stages an unpublished draft and keeps the published themes", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.SiteTheme, json.RawMessage(contractSiteThemeConfigJSON))
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":false,"themes":[`+contractSiteThemeLightJSON+`,`+contractSiteThemeDarkJSON+`]}}`)
		result := decodeSiteResult(t, recorder)
		if result["enabled"] != true {
			t.Fatalf("result.enabled = %#v, want the previously published value true", result["enabled"])
		}
		if result["publishedAt"] != "2026-01-02T03:04:05Z" {
			t.Fatalf("result.publishedAt = %#v, want the previously published timestamp", result["publishedAt"])
		}
		prepublish, ok := result["prepublish"].(map[string]any)
		if !ok {
			t.Fatalf("result.prepublish = %#v, want staged draft", result["prepublish"])
		}
		if prepublish["enabled"] != false {
			t.Fatalf("prepublish.enabled = %#v, want submitted false", prepublish["enabled"])
		}
		if updatedAt, _ := prepublish["updatedAt"].(string); updatedAt == "" {
			t.Fatal("prepublish.updatedAt is empty, want a server-stamped RFC 3339 time")
		}
		themes, _ := prepublish["themes"].([]any)
		if len(themes) != 2 {
			t.Fatalf("prepublish.themes = %#v, want two staged themes", prepublish["themes"])
		}
		stored := themeservice.LoadConfig()
		if stored.Prepublish == nil || stored.Prepublish.Enabled {
			t.Fatalf("stored prepublish = %#v, want the staged draft with enabled=false", stored.Prepublish)
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-site-theme")
}

func TestAdminPublishSiteThemeHTTPContract(t *testing.T) {
	path := "/api/admin/publish-site-theme"

	t.Run("success promotes the staged draft and stamps publishedAt", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.SiteTheme, json.RawMessage(contractSiteThemeConfigJSON))
		serveAdminSiteRaw(t, conn, router, http.MethodPost, "/api/admin/save-site-theme",
			`{"settings":{"enabled":false,"themes":[`+contractSiteThemeLightJSON+`,`+contractSiteThemeDarkJSON+`]}}`)
		result := decodeSiteResult(t, serveAdminSiteRaw(t, conn, router, http.MethodPost, path, `{}`))
		if result["enabled"] != false {
			t.Fatalf("result.enabled = %#v, want the promoted draft value false", result["enabled"])
		}
		if _, exists := result["prepublish"]; exists {
			t.Fatalf("result.prepublish = %#v, want the draft cleared after publish", result["prepublish"])
		}
		publishedAt, _ := result["publishedAt"].(string)
		if publishedAt == "" || publishedAt == "2026-01-02T03:04:05Z" {
			t.Fatalf("result.publishedAt = %q, want a freshly stamped RFC 3339 time", publishedAt)
		}
	})

	t.Run("without a draft the publish is a no-op", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.SiteTheme, json.RawMessage(contractSiteThemeConfigJSON))
		result := decodeSiteResult(t, serveAdminSiteRaw(t, conn, router, http.MethodPost, path, `{}`))
		if result["publishedAt"] != "2026-01-02T03:04:05Z" {
			t.Fatalf("result.publishedAt = %#v, want the untouched stored timestamp", result["publishedAt"])
		}
		if _, exists := result["prepublish"]; exists {
			t.Fatalf("result.prepublish = %#v, want no draft", result["prepublish"])
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-publish-site-theme")
}

func TestAdminGetSecuritySettingsHTTPContract(t *testing.T) {
	path := "/api/admin/security-settings"

	t.Run("success returns the stored security settings", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.SecuritySettings, pageConfig.SecurityAndRegistration{
			EnableSignup:            true,
			EnableEmailVerification: false,
			MaxDailySignups:         -1,
			AllowedDomains:          []string{"tongji.edu.cn"},
			ReservedUsernames:       []string{"admin", "administrator", "root", "system", "moderator", "developer", "api", "oauth", "settings", "misskey"},
			BannedUsernames:         []string{},
			SensitiveWords:          []string{"代开发票", "办证刻章", "枪支弹药", "六合彩", "冰毒", "海洛因"},
			SensitiveAction:         "block",
			CaptchaRequired:         false,
		})
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-security-settings-success.json")
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-security-settings")
}

func TestAdminSaveSecuritySettingsHTTPContract(t *testing.T) {
	path := "/api/admin/save-security-settings"

	t.Run("success replaces the stored security settings", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enableSignup":false,"enableEmailVerification":true,"maxDailySignups":7,"allowedDomains":[],"reservedUsernames":[],"bannedUsernames":["banned-contract-new"],"sensitiveWords":[],"sensitiveAction":"block","captchaRequired":true}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.SecuritySettings, pageConfig.SecurityAndRegistration{})
		if stored.EnableSignup || !stored.CaptchaRequired || stored.SensitiveAction != "block" || stored.MaxDailySignups != 7 {
			t.Fatalf("stored security settings = %#v, want submitted values", stored)
		}
		if len(stored.BannedUsernames) != 1 || stored.BannedUsernames[0] != "banned-contract-new" {
			t.Fatalf("stored bannedUsernames = %#v, want the submitted entry", stored.BannedUsernames)
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-security-settings")
}

// TestAdminSaveSecuritySettingsEnableVerificationBackfillsPendingAdmins 复现
// issue #415 review P1：默认配置（邮箱验证关闭）下密码注册仍把账号存为 pending
// （含首个用户经 FirstUserInit 提升的管理员）。管理员开启邮箱验证后，组级
// CheckWritableAccount（route4api.go adminApi 组）会拦截其后续全部管理请求
// （含关闭开关的 save-security-settings 本身）——SaveSecuritySettings 必须在
// EnableEmailVerification false→true 转换时先把存量 pending 管理端账号批量激活
// （逐用户 userservice.SaveUser，即时刷新中间件读取的用户缓存），否则 SMTP 不可用
// 或激活链接过期时管理员没有任何控制台路径可撤销开关。普通存量 pending 用户
// 不在激活范围，仍需走激活邮件/resend 流程。
func TestAdminSaveSecuritySettingsEnableVerificationBackfillsPendingAdmins(t *testing.T) {
	const savePath = "/api/admin/save-security-settings"
	const enableBody = `{"settings":{"enableSignup":true,"enableEmailVerification":true,"allowedDomains":[],"reservedUsernames":[],"bannedUsernames":[],"sensitiveWords":[],"sensitiveAction":"block","captchaRequired":false}}`

	t.Run("enabling verification activates pending admins and keeps the acting admin writable", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		actor := createContractSiteManager(t, conn)
		peer := createContractSiteManager(t, conn)
		for _, user := range []*users.EntityComplete{actor, peer} {
			if err := conn.Model(user).Update("is_activated", users.ActivationPending).Error; err != nil {
				t.Fatalf("mark site manager %d pending: %v", user.Id, err)
			}
			user.IsActivated = users.ActivationPending
		}
		// 请求进入时缓存里仍是旧配置（关闭）→ 中间件放行，到达控制器。
		recorder := serveAuthSecurityJSON(router, http.MethodPost, savePath, enableBody, contractSessionToken(t, actor))
		if recorder.Code != http.StatusOK {
			t.Fatalf("save status = %d, want 200: %s", recorder.Code, recorder.Body.String())
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "admin-agent-disable-success.json"))
		// 两个 pending 管理端账号立即激活（DB 直读，不依赖缓存）。
		for _, user := range []*users.EntityComplete{actor, peer} {
			row, err := users.Get(user.Id)
			if err != nil || row.IsActivated != users.ActivationSuccess {
				t.Fatalf("user %d is_activated = %d, want activated after enable", user.Id, row.IsActivated)
			}
		}
		// 执行者（曾 pending）的用户缓存已被 backfill 即时刷新：开关已开启，
		// 仍可再次调用 save-security-settings（撤销开关的控制台路径未被锁死）。
		followUp := serveAuthSecurityJSON(router, http.MethodPost, savePath, enableBody, contractSessionToken(t, actor))
		if followUp.Code != http.StatusOK {
			t.Fatalf("follow-up save status = %d, want 200 (acting admin must not be locked out): %s", followUp.Code, followUp.Body.String())
		}
	})

	t.Run("enabling verification leaves frozen pending admins frozen and pending", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		actor := createContractSiteManager(t, conn)
		frozenPeer := createContractSiteManager(t, conn)
		for _, user := range []*users.EntityComplete{actor, frozenPeer} {
			if err := conn.Model(user).Update("is_activated", users.ActivationPending).Error; err != nil {
				t.Fatalf("mark site manager %d pending: %v", user.Id, err)
			}
			user.IsActivated = users.ActivationPending
		}
		// 冻结管理员同样 pending：治理冻结优先于激活状态，backfill 不得解冻激活。
		if err := conn.Model(frozenPeer).Update("is_frozen", users.StatusFrozen).Error; err != nil {
			t.Fatalf("freeze site manager %d: %v", frozenPeer.Id, err)
		}
		frozenPeer.IsFrozen = users.StatusFrozen

		recorder := serveAuthSecurityJSON(router, http.MethodPost, savePath, enableBody, contractSessionToken(t, actor))
		if recorder.Code != http.StatusOK {
			t.Fatalf("save status = %d, want 200: %s", recorder.Code, recorder.Body.String())
		}
		// 执行者（未冻结）正常激活；冻结账号保持 pending + frozen。
		row, err := users.Get(actor.Id)
		if err != nil || row.IsActivated != users.ActivationSuccess {
			t.Fatalf("actor %d is_activated = %d, want activated", actor.Id, row.IsActivated)
		}
		frozenRow, err := users.Get(frozenPeer.Id)
		if err != nil || frozenRow.IsActivated != users.ActivationPending || frozenRow.IsFrozen != users.StatusFrozen {
			t.Fatalf("frozen peer %d activated = %d, frozen = %d; want both untouched (governance freeze wins)",
				frozenPeer.Id, frozenRow.IsActivated, frozenRow.IsFrozen)
		}
	})

	t.Run("enabling verification leaves ordinary pending users pending", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		actor := createContractSiteManager(t, conn)
		if err := conn.Model(actor).Update("is_activated", users.ActivationPending).Error; err != nil {
			t.Fatalf("mark site manager %d pending: %v", actor.Id, err)
		}
		actor.IsActivated = users.ActivationPending
		regular := createHTTPContractUser(t, conn, contractTestID())
		if err := conn.Model(regular).Update("is_activated", users.ActivationPending).Error; err != nil {
			t.Fatalf("mark regular user %d pending: %v", regular.Id, err)
		}
		regular.IsActivated = users.ActivationPending

		recorder := serveAuthSecurityJSON(router, http.MethodPost, savePath, enableBody, contractSessionToken(t, actor))
		if recorder.Code != http.StatusOK {
			t.Fatalf("save status = %d, want 200: %s", recorder.Code, recorder.Body.String())
		}
		row, err := users.Get(regular.Id)
		if err != nil || row.IsActivated != users.ActivationPending {
			t.Fatalf("ordinary pending user %d is_activated = %d, want still pending", regular.Id, row.IsActivated)
		}
	})

	t.Run("keeping verification disabled does not activate pending admins", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		actor := createContractSiteManager(t, conn)
		peer := createContractSiteManager(t, conn)
		for _, user := range []*users.EntityComplete{actor, peer} {
			if err := conn.Model(user).Update("is_activated", users.ActivationPending).Error; err != nil {
				t.Fatalf("mark site manager %d pending: %v", user.Id, err)
			}
			user.IsActivated = users.ActivationPending
		}
		disableBody := `{"settings":{"enableSignup":true,"enableEmailVerification":false,"allowedDomains":[],"reservedUsernames":[],"bannedUsernames":[],"sensitiveWords":[],"sensitiveAction":"block","captchaRequired":false}}`
		recorder := serveAuthSecurityJSON(router, http.MethodPost, savePath, disableBody, contractSessionToken(t, actor))
		if recorder.Code != http.StatusOK {
			t.Fatalf("save status = %d, want 200: %s", recorder.Code, recorder.Body.String())
		}
		row, err := users.Get(peer.Id)
		if err != nil || row.IsActivated != users.ActivationPending {
			t.Fatalf("pending admin %d is_activated = %d, want still pending when verification stays disabled", peer.Id, row.IsActivated)
		}
	})

	t.Run("re-saving verification enabled does not re-trigger backfill", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		actor := createContractSiteManager(t, conn)
		peer := createContractSiteManager(t, conn)
		if err := conn.Model(peer).Update("is_activated", users.ActivationPending).Error; err != nil {
			t.Fatalf("mark site manager %d pending: %v", peer.Id, err)
		}
		peer.IsActivated = users.ActivationPending
		// false→true 转换触发一次 backfill。
		first := serveAuthSecurityJSON(router, http.MethodPost, savePath, enableBody, contractSessionToken(t, actor))
		if first.Code != http.StatusOK {
			t.Fatalf("first save status = %d, want 200: %s", first.Code, first.Body.String())
		}
		if row, err := users.Get(peer.Id); err != nil || row.IsActivated != users.ActivationSuccess {
			t.Fatalf("peer %d is_activated = %d, want activated after false->true", peer.Id, row.IsActivated)
		}
		// 人为把 peer 重新置为 pending（模拟开关开启后新出现的 pending 管理账号：
		// 走激活邮件流程），再次保存 true 属 true→true，不得再次 backfill。
		if err := conn.Model(peer).Update("is_activated", users.ActivationPending).Error; err != nil {
			t.Fatalf("mark site manager %d pending again: %v", peer.Id, err)
		}
		second := serveAuthSecurityJSON(router, http.MethodPost, savePath, enableBody, contractSessionToken(t, actor))
		if second.Code != http.StatusOK {
			t.Fatalf("second save status = %d, want 200: %s", second.Code, second.Body.String())
		}
		if row, err := users.Get(peer.Id); err != nil || row.IsActivated != users.ActivationPending {
			t.Fatalf("peer %d is_activated = %d, want still pending on true->true (no re-backfill)", peer.Id, row.IsActivated)
		}
	})
}

func TestAdminGetPostingSettingsHTTPContract(t *testing.T) {
	path := "/api/admin/posting-settings"

	t.Run("success returns the stored posting settings", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		posting := pageConfig.PostingContent{}
		posting.TextControl.MinPostLength = 5
		posting.TextControl.MaxPostLength = 20000
		posting.TextControl.MinTitleLength = 4
		posting.TextControl.MaxTitleLength = 120
		posting.TextControl.NewUserPostCooldownMinutes = 10
		posting.TextControl.MaxDailyTopicsPerUser = 20
		posting.UploadControl.AllowAttachments = true
		posting.UploadControl.AuthorizedExtensions = []string{"png", "jpg"}
		posting.UploadControl.MaxAttachmentSizeKb = 2048
		posting.UploadControl.MaxDailyUploadsPerUser = 20
		posting.UploadControl.NewUserUploadCooldownMinutes = 30
		posting.LLMS = pageConfig.LLMSConfig{Enabled: true, FullText: false, Files: true}
		persistContractPageConfig(t, conn, pageConfig.PostingSettings, posting)
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-posting-settings-success.json")
	})

	// 旧配置升级（issue #369）：存量 postingSettings 行缺 maxDailyTopicsPerUser 时，
	// 读取路径按默认值补齐，避免升级后被当作 0=不限额。
	t.Run("legacy stored config without the topic limit returns the default", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.PostingSettings, map[string]any{
			"textControl": map[string]any{
				"minPostLength": 5, "maxPostLength": 20000,
				"minTitleLength": 4, "maxTitleLength": 120,
				"newUserPostCooldownMinutes": 10,
			},
			"uploadControl": map[string]any{
				"allowAttachments": true, "authorizedExtensions": []string{"png", "jpg"},
				"maxAttachmentSizeKb": 2048, "maxDailyUploadsPerUser": 20, "newUserUploadCooldownMinutes": 30,
			},
			"llms": map[string]any{"enabled": false, "fullText": false, "files": false},
		})
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodGet, path, "")
		textControl := postingTextControl(t, recorder)
		if got := int(textControl["maxDailyTopicsPerUser"].(float64)); got != 10 {
			t.Fatalf("maxDailyTopicsPerUser = %d, want default 10", got)
		}
	})

	// 非法值归一化（issue #369）：存量负值在读取路径归一为 0（不限额）。
	t.Run("stored negative topic limit is normalized to zero", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.PostingSettings, map[string]any{
			"textControl": map[string]any{
				"minPostLength": 5, "maxPostLength": 20000,
				"minTitleLength": 4, "maxTitleLength": 120,
				"newUserPostCooldownMinutes": 10, "maxDailyTopicsPerUser": -5,
			},
			"uploadControl": map[string]any{
				"allowAttachments": true, "authorizedExtensions": []string{"png", "jpg"},
				"maxAttachmentSizeKb": 2048, "maxDailyUploadsPerUser": 20, "newUserUploadCooldownMinutes": 30,
			},
			"llms": map[string]any{"enabled": false, "fullText": false, "files": false},
		})
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodGet, path, "")
		textControl := postingTextControl(t, recorder)
		if got := int(textControl["maxDailyTopicsPerUser"].(float64)); got != 0 {
			t.Fatalf("maxDailyTopicsPerUser = %d, want normalized 0", got)
		}
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-posting-settings")
}

// postingTextControl 从 posting-settings GET 响应中取出 textControl 对象。
func postingTextControl(t *testing.T, recorder *httptest.ResponseRecorder) map[string]any {
	t.Helper()
	result := decodeSiteResult(t, recorder)
	textControl, ok := result["textControl"].(map[string]any)
	if !ok {
		t.Fatalf("textControl missing in response: %#v", result)
	}
	return textControl
}

func TestAdminSavePostingSettingsHTTPContract(t *testing.T) {
	path := "/api/admin/save-posting-settings"

	t.Run("success replaces the stored posting settings", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"textControl":{"minPostLength":1,"maxPostLength":1000,"minTitleLength":2,"maxTitleLength":50,"newUserPostCooldownMinutes":0,"maxDailyTopicsPerUser":7},"uploadControl":{"allowAttachments":false,"authorizedExtensions":["webp"],"maxAttachmentSizeKb":512,"maxDailyUploadsPerUser":5,"newUserUploadCooldownMinutes":0},"llms":{"enabled":false,"fullText":true,"files":false}}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.PostingSettings, pageConfig.PostingContent{})
		if stored.TextControl.MaxPostLength != 1000 || stored.UploadControl.MaxAttachmentSizeKb != 512 || !stored.LLMS.FullText || stored.TextControl.MaxDailyTopicsPerUser != 7 {
			t.Fatalf("stored posting settings = %#v, want submitted values", stored)
		}
	})

	// 非法值归一化（issue #369）：提交负值在保存路径归一为 0（不限额）并落库。
	t.Run("negative submitted topic limit is normalized to zero", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"textControl":{"minPostLength":1,"maxPostLength":1000,"minTitleLength":2,"maxTitleLength":50,"newUserPostCooldownMinutes":0,"maxDailyTopicsPerUser":-1},"uploadControl":{"allowAttachments":false,"authorizedExtensions":["webp"],"maxAttachmentSizeKb":512,"maxDailyUploadsPerUser":5,"newUserUploadCooldownMinutes":0},"llms":{"enabled":false,"fullText":true,"files":false}}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.PostingSettings, pageConfig.PostingContent{})
		if stored.TextControl.MaxDailyTopicsPerUser != 0 {
			t.Fatalf("maxDailyTopicsPerUser = %d, want normalized 0", stored.TextControl.MaxDailyTopicsPerUser)
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-posting-settings")
}

func TestAdminGetRateLimitSettingsHTTPContract(t *testing.T) {
	path := "/api/admin/rate-limit-settings"

	t.Run("success returns effective rate-limit settings with stored overrides", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.RateLimitSettings, pageConfig.RateLimitConfig{
			Enabled:   true,
			SkipAdmin: true,
			Actions: []pageConfig.RateLimitRule{
				{Action: "topic-write", WindowSeconds: 60, LimitPerIp: 5, LimitPerUser: 3},
			},
			NewUserCaptchaAfterPosts: 3,
			NewUserCaptchaDays:       7,
			MinSubmitSeconds:         2,
		})
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-rate-limit-settings-success.json")
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-rate-limit-settings")
}

func TestAdminSaveRateLimitSettingsHTTPContract(t *testing.T) {
	path := "/api/admin/save-rate-limit-settings"

	t.Run("success replaces the stored rate-limit settings", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":false,"skipAdmin":false,"actions":[{"action":"login","windowSeconds":30,"limitPerIp":10,"limitPerUser":0}],"newUserCaptchaAfterPosts":0,"newUserCaptchaDays":0,"minSubmitSeconds":0}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.RateLimitSettings, pageConfig.RateLimitConfig{})
		if stored.Enabled || len(stored.Actions) != 1 || stored.Actions[0].Action != "login" {
			t.Fatalf("stored rate-limit settings = %#v, want submitted values", stored)
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-rate-limit-settings")
}

func TestAdminGetHttpNotifySettingsHTTPContract(t *testing.T) {
	path := "/api/admin/http-notify-settings"

	t.Run("success returns the stored notify settings with the secret configured state only", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		sealed, err := securestore.EncryptPurpose("contract-secret", securestore.HttpNotifySecretPurpose)
		if err != nil {
			t.Fatalf("encrypt contract webhook secret: %v", err)
		}
		sealedURL, err := securestore.EncryptPurpose("https://open.feishu.cn/open-apis/bot/v2/hook/contract-hook-token", securestore.HttpNotifyURLPurpose)
		if err != nil {
			t.Fatalf("encrypt contract feishu webhook url: %v", err)
		}
		persistContractPageConfig(t, conn, pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{
			Enabled: true,
			Endpoints: []pageConfig.HttpNotifyStorageEndpoint{
				{Id: "ep1", Name: "契约 webhook", Enabled: true, URL: "https://hook.example.test/notify",
					SecretEncrypted: sealed, Events: []string{"topic.created"}, TimeoutSeconds: 5},
				// 飞书 webhook 地址是凭据：只落库密文，GET 不回显（issue #1049）。
				{Id: "ep2", Name: "飞书审批群", ChannelType: pageConfig.HttpNotifyChannelFeishu, Enabled: true,
					URLEncrypted: sealedURL, Events: []string{"moderation.report.post.created"}, TimeoutSeconds: 3},
				// AstrBot：地址与目标会话明文回显，API token 与 secret 同样只回显是否已配置。
				{Id: "ep3", Name: "AstrBot 群", ChannelType: pageConfig.HttpNotifyChannelAstrBot, Enabled: true,
					URL: "http://astrbot.example.test:9966/send", Target: "aiocqhttp:GroupMessage:123456",
					SecretEncrypted: sealed, Events: []string{"moderation.review.topic.requested"}, TimeoutSeconds: 3},
			},
		})
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-http-notify-settings-success.json")
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-http-notify-settings")
}

func TestAdminSaveHttpNotifySettingsHTTPContract(t *testing.T) {
	path := "/api/admin/save-http-notify-settings"

	t.Run("success replaces the stored notify settings and encrypts the secret", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.HttpNotify).Delete(&pageConfig.Entity{})
			hotdataserve.ClearHttpNotifyConfigCache()
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":true,"endpoints":[{"id":"ep9","name":"新 webhook","enabled":true,"url":"https://93.184.216.34/hook","secret":"new-secret","events":["post.created"],"timeoutSeconds":3,"failureCount":0,"lastError":"","abnormalTerminated":false}]}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{})
		if len(stored.Endpoints) != 1 || stored.Endpoints[0].Id != "ep9" {
			t.Fatalf("stored notify settings = %#v, want submitted endpoint", stored.Endpoints)
		}
		sealed := stored.Endpoints[0].SecretEncrypted
		if sealed == "" {
			t.Fatalf("stored notify settings = %#v, want an encrypted webhook secret", stored.Endpoints)
		}
		if plain, err := securestore.DecryptPurpose(sealed, securestore.HttpNotifySecretPurpose); err != nil || plain != "new-secret" {
			t.Fatalf("stored webhook secret decrypt = %q, err %v; want %q", plain, err, "new-secret")
		}
	})

	t.Run("blank secret keeps the stored secret for the matching endpoint", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		sealed, err := securestore.EncryptPurpose("keep-secret", securestore.HttpNotifySecretPurpose)
		if err != nil {
			t.Fatalf("encrypt: %v", err)
		}
		persistContractPageConfig(t, conn, pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{
			Enabled: true,
			Endpoints: []pageConfig.HttpNotifyStorageEndpoint{
				{Id: "ep9", Name: "新 webhook", Enabled: true, URL: "https://93.184.216.34/hook",
					SecretEncrypted: sealed, Events: []string{"post.created"}, TimeoutSeconds: 3},
			},
		})
		hotdataserve.ClearHttpNotifyConfigCache()
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.HttpNotify).Delete(&pageConfig.Entity{})
			hotdataserve.ClearHttpNotifyConfigCache()
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":true,"endpoints":[{"id":"ep9","name":"新 webhook","enabled":true,"url":"https://93.184.216.34/hook","secret":"","events":["post.created"],"timeoutSeconds":3,"failureCount":0,"lastError":"","abnormalTerminated":false}]}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{})
		if plain, err := securestore.DecryptPurpose(stored.Endpoints[0].SecretEncrypted, securestore.HttpNotifySecretPurpose); err != nil || plain != "keep-secret" {
			t.Fatalf("stored webhook secret decrypt = %q, err %v; want kept %q", plain, err, "keep-secret")
		}
	})

	t.Run("feishu webhook url is encrypted, kept when blank, and never stored in plaintext", func(t *testing.T) {
		// 保存会解析目标 DNS；钉住 resolver 让本用例不依赖真实 DNS。
		useLocalNotifyReceiver(t)
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.HttpNotify).Delete(&pageConfig.Entity{})
			hotdataserve.ClearHttpNotifyConfigCache()
		})
		hook := "https://open.feishu.cn/open-apis/bot/v2/hook/contract-feishu-token"
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":true,"endpoints":[{"name":"飞书","channelType":"feishu","enabled":true,"url":"`+hook+`","secret":"","events":["moderation.report.post.created"],"timeoutSeconds":3,"failureCount":0,"lastError":"","abnormalTerminated":false}]}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{})
		if len(stored.Endpoints) != 1 || stored.Endpoints[0].Id == "" || stored.Endpoints[0].URL != "" {
			t.Fatalf("stored feishu endpoint = %#v, want a server id and no plaintext url", stored.Endpoints)
		}
		if plain, err := securestore.DecryptPurpose(stored.Endpoints[0].URLEncrypted, securestore.HttpNotifyURLPurpose); err != nil || plain != hook {
			t.Fatalf("stored feishu url decrypt = %q, err %v", plain, err)
		}
		id := stored.Endpoints[0].Id
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":true,"endpoints":[{"id":"`+id+`","name":"飞书","channelType":"feishu","enabled":true,"url":"","secret":"","events":["moderation.report.post.created"],"timeoutSeconds":3,"failureCount":0,"lastError":"","abnormalTerminated":false}]}}`,
			"admin-agent-disable-success.json")
		kept := pageConfig.GetConfigByPageType(pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{})
		if kept.Endpoints[0].URLEncrypted != stored.Endpoints[0].URLEncrypted {
			t.Fatalf("blank feishu url must keep the stored ciphertext: %#v", kept.Endpoints)
		}
		hotdataserve.ClearHttpNotifyConfigCache()
		if runtime := hotdataserve.GetHttpNotifyConfigCache(); len(runtime.Endpoints) != 1 || runtime.Endpoints[0].URL != hook {
			t.Fatalf("runtime config must decrypt the feishu url: %#v", runtime.Endpoints)
		}
	})

	t.Run("astrbot target session is stored trimmed and the api token encrypted", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.HttpNotify).Delete(&pageConfig.Entity{})
			hotdataserve.ClearHttpNotifyConfigCache()
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":true,"endpoints":[{"id":"ep-bot","name":"AstrBot","channelType":"astrbot","enabled":true,"url":"http://192.168.1.10:9966/send","target":" aiocqhttp:GroupMessage:1 ","secret":"bot-token","events":["moderation.review.topic.requested"],"timeoutSeconds":3,"failureCount":0,"lastError":"","abnormalTerminated":false}]}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{})
		if len(stored.Endpoints) != 1 || stored.Endpoints[0].Target != "aiocqhttp:GroupMessage:1" || stored.Endpoints[0].URL != "http://192.168.1.10:9966/send" {
			t.Fatalf("stored astrbot endpoint = %#v", stored.Endpoints)
		}
		if plain, err := securestore.DecryptPurpose(stored.Endpoints[0].SecretEncrypted, securestore.HttpNotifySecretPurpose); err != nil || plain != "bot-token" {
			t.Fatalf("stored astrbot token decrypt = %q, err %v", plain, err)
		}
	})

	t.Run("unknown channel type is rejected", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":true,"endpoints":[{"id":"x","name":"x","channelType":"slack","enabled":true,"url":"https://x.test","secret":"","events":[],"timeoutSeconds":3,"failureCount":0,"lastError":"","abnormalTerminated":false}]}}`,
			"invalid-params.json")
	})

	// issue #1280：保存是第一条出站链路的闸门，本机/链路本地与解析不出地址的目标
	// 在落库前就被拒绝，且不回显目标细节。
	t.Run("local or unresolvable notify target is rejected before saving", func(t *testing.T) {
		// 两个 IP 字面量由 URL 层直接拒绝；解析不出的域名用注入的 resolver 模拟，
		// 让本子测试不依赖真实 DNS。
		for _, tc := range []struct {
			hook     string
			resolver safefetch.Resolver
		}{
			{"http://127.0.0.1:8080/hook", nil},
			{"http://169.254.169.254/latest/meta-data/", nil},
			{"https://no-such-host.invalid/hook", notifyFailingResolver{}},
		} {
			t.Run(tc.hook, func(t *testing.T) {
				if tc.resolver != nil {
					t.Cleanup(httpnotifyservice.SetNotifyClientForTest(safefetch.New(safefetch.Config{Resolver: tc.resolver})))
				}
				conn, router := setupAdminSiteContractTest(t)
				t.Cleanup(func() {
					conn.Where("page_type = ?", pageConfig.HttpNotify).Delete(&pageConfig.Entity{})
					hotdataserve.ClearHttpNotifyConfigCache()
				})
				recorder := serveAdminSiteRaw(t, conn, router, http.MethodPost, path,
					`{"settings":{"enabled":true,"endpoints":[{"id":"ep-local","name":"local","enabled":true,"url":"`+tc.hook+`","secret":"s","events":["topic.published"],"timeoutSeconds":3,"failureCount":0,"lastError":"","abnormalTerminated":false}]}}`)
				var envelope struct {
					Code        int    `json:"code"`
					MessageCode string `json:"messageCode"`
				}
				if err := json.Unmarshal(recorder.Body.Bytes(), &envelope); err != nil || envelope.Code == 0 {
					t.Fatalf("save accepted %q: %s", tc.hook, recorder.Body.String())
				}
				if envelope.MessageCode != "common.request.invalidParams" {
					t.Fatalf("messageCode = %q, want common.request.invalidParams", envelope.MessageCode)
				}
				if strings.Contains(recorder.Body.String(), "127.0.0.1") || strings.Contains(recorder.Body.String(), "169.254") {
					t.Fatalf("save failure leaks the target: %s", recorder.Body.String())
				}
				if stored := pageConfig.GetConfigByPageType(pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{}); len(stored.Endpoints) != 0 {
					t.Fatalf("rejected target was stored: %#v", stored.Endpoints)
				}
			})
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-http-notify-settings")
}

// notifyTestResolver 把所有域名解析成公网地址：通知策略照旧判定，只有拨号目标被
// 覆盖，契约测试才能打到 httptest 接收端。
type notifyTestResolver struct{}

func (notifyTestResolver) LookupNetIP(context.Context, string, string) ([]netip.Addr, error) {
	return []netip.Addr{netip.MustParseAddr("8.8.8.8")}, nil
}

// notifyFailingResolver 让所有域名解析失败，用来确定性地覆盖“解析不出”的分支。
type notifyFailingResolver struct{}

func (notifyFailingResolver) LookupNetIP(context.Context, string, string) ([]netip.Addr, error) {
	return nil, fmt.Errorf("host not found")
}

// useLocalNotifyReceiver 让 HTTP 通知投递拨到 httptest 的 loopback 接收端
// （httpnotifyservice.SetNotifyClientForTest 仅测试用，生产不设置）。
func useLocalNotifyReceiver(t *testing.T) {
	t.Helper()
	t.Cleanup(httpnotifyservice.SetNotifyClientForTest(safefetch.New(safefetch.Config{
		Resolver: notifyTestResolver{},
		DialContext: func(ctx context.Context, network, address string) (net.Conn, error) {
			_, port, err := net.SplitHostPort(address)
			if err != nil {
				return nil, err
			}
			return (&net.Dialer{}).DialContext(ctx, network, net.JoinHostPort("127.0.0.1", port))
		},
	})))
}

// notifyReceiverURL 把 httptest 地址换成普通域名 + 真实端口，接收端不变。
func notifyReceiverURL(t *testing.T, server *httptest.Server) string {
	t.Helper()
	_, port, err := net.SplitHostPort(server.Listener.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	return "http://notify.test:" + port
}

func TestAdminTestHttpNotifyEndpointHTTPContract(t *testing.T) {
	path := "/api/admin/test-http-notify-endpoint"
	useLocalNotifyReceiver(t)
	type delivery struct {
		event string
		body  string
	}
	receiver := func(t *testing.T, status int, reply string) (string, <-chan delivery) {
		t.Helper()
		received := make(chan delivery, 4)
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			body, _ := io.ReadAll(r.Body)
			received <- delivery{r.Header.Get("X-Goose-Event"), string(body)}
			w.WriteHeader(status)
			_, _ = w.Write([]byte(reply))
		}))
		t.Cleanup(server.Close)
		return notifyReceiverURL(t, server) + "/hook", received
	}
	endpointBody := func(id, channel, url string) string {
		return `{"endpoint":{"id":"` + id + `","name":"测试","channelType":"` + channel + `","enabled":false,"url":"` + url + `","secret":"","events":[],"timeoutSeconds":2,"failureCount":0,"lastError":"","abnormalTerminated":false}}`
	}

	t.Run("generic endpoint receives a webhook.test event", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		hook, received := receiver(t, http.StatusNoContent, "")
		serveAdminSiteOK(t, conn, router, http.MethodPost, path, endpointBody("", "generic", hook), "admin-test-http-notify-endpoint-success.json")
		if got := <-received; got.event != "webhook.test" || !strings.Contains(got.body, `"event":"webhook.test"`) {
			t.Fatalf("test delivery = %+v", got)
		}
	})

	t.Run("receiver failure is reported without touching the stored failure state", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		hook, received := receiver(t, http.StatusInternalServerError, "")
		persistContractPageConfig(t, conn, pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{
			Enabled: true,
			Endpoints: []pageConfig.HttpNotifyStorageEndpoint{
				{Id: "ep-test", Name: "测试", Enabled: true, URL: hook, Events: []string{"topic.published"}, TimeoutSeconds: 2},
			},
		})
		hotdataserve.ClearHttpNotifyConfigCache()
		t.Cleanup(hotdataserve.ClearHttpNotifyConfigCache)
		serveAdminSiteOK(t, conn, router, http.MethodPost, path, endpointBody("ep-test", "generic", hook), "admin-test-http-notify-endpoint-failed.json")
		<-received
		stored := pageConfig.GetConfigByPageType(pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{})
		if stored.Endpoints[0].FailureCount != 0 || stored.Endpoints[0].LastError != "" || !stored.Endpoints[0].Enabled {
			t.Fatalf("a test delivery must not change the stored failure state: %+v", stored.Endpoints[0])
		}
	})

	t.Run("blank feishu url reuses the stored webhook only for the same channel", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		hook, received := receiver(t, http.StatusOK, `{"code":0,"msg":"success"}`)
		sealedURL, err := securestore.EncryptPurpose(hook, securestore.HttpNotifyURLPurpose)
		if err != nil {
			t.Fatal(err)
		}
		persistContractPageConfig(t, conn, pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{
			Enabled: true,
			Endpoints: []pageConfig.HttpNotifyStorageEndpoint{
				{Id: "ep-feishu", Name: "飞书", ChannelType: pageConfig.HttpNotifyChannelFeishu, Enabled: true,
					URLEncrypted: sealedURL, Events: []string{"moderation.report.post.created"}, TimeoutSeconds: 2},
			},
		})
		hotdataserve.ClearHttpNotifyConfigCache()
		t.Cleanup(hotdataserve.ClearHttpNotifyConfigCache)
		serveAdminSiteOK(t, conn, router, http.MethodPost, path, endpointBody("ep-feishu", "feishu", ""), "admin-test-http-notify-endpoint-success.json")
		if got := <-received; !strings.Contains(got.body, `"msg_type":"interactive"`) || !strings.Contains(got.body, `"content":"测试"`) {
			t.Fatalf("feishu test card = %s", got.body)
		}
		var envelope struct {
			Result struct {
				Success bool              `json:"success"`
				Params  map[string]string `json:"params"`
			} `json:"result"`
		}
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodPost, path, endpointBody("ep-feishu", "generic", ""))
		if err := json.Unmarshal(recorder.Body.Bytes(), &envelope); err != nil || envelope.Result.Success || envelope.Result.Params["error"] != "url is required" {
			t.Fatalf("switching channel must not reuse the stored feishu url: %s", recorder.Body.String())
		}
	})

	t.Run("astrbot endpoint pushes text to the target session with the stored token", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		received := make(chan map[string]string, 1)
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			var data map[string]string
			_ = json.NewDecoder(r.Body).Decode(&data)
			data["path"] = r.URL.Path
			data["authorization"] = r.Header.Get("Authorization")
			received <- data
			_, _ = w.Write([]byte(`{"status":"queued","message_id":"m1","queue_size":1}`))
		}))
		t.Cleanup(server.Close)
		sealed, err := securestore.EncryptPurpose("bot-token", securestore.HttpNotifySecretPurpose)
		if err != nil {
			t.Fatal(err)
		}
		persistContractPageConfig(t, conn, pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{
			Enabled: true,
			Endpoints: []pageConfig.HttpNotifyStorageEndpoint{
				{Id: "ep-bot", Name: "AstrBot", ChannelType: pageConfig.HttpNotifyChannelAstrBot, Enabled: true,
					URL: notifyReceiverURL(t, server), Target: "old", SecretEncrypted: sealed, TimeoutSeconds: 2},
			},
		})
		hotdataserve.ClearHttpNotifyConfigCache()
		t.Cleanup(hotdataserve.ClearHttpNotifyConfigCache)
		body := `{"endpoint":{"id":"ep-bot","name":"AstrBot","channelType":"astrbot","enabled":true,"url":"` + notifyReceiverURL(t, server) + `","target":"aiocqhttp:GroupMessage:1","secret":"","events":[],"timeoutSeconds":2,"failureCount":0,"lastError":"","abnormalTerminated":false}}`
		serveAdminSiteOK(t, conn, router, http.MethodPost, path, body, "admin-test-http-notify-endpoint-success.json")
		got := <-received
		if got["path"] != "/send" || got["authorization"] != "Bearer bot-token" || got["umo"] != "aiocqhttp:GroupMessage:1" || !strings.HasPrefix(got["content"], "【测试】") {
			t.Fatalf("astrbot test delivery = %v", got)
		}
		// SID 留空时沿用已存的接收目标，与 URL、密钥一致。
		serveAdminSiteOK(t, conn, router, http.MethodPost, path, strings.Replace(body, `"target":"aiocqhttp:GroupMessage:1"`, `"target":""`, 1), "admin-test-http-notify-endpoint-success.json")
		if got := <-received; got["umo"] != "old" {
			t.Fatalf("blank target must reuse the stored session: %v", got)
		}
	})

	t.Run("url without a host fails with a readable reason", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		var envelope struct {
			Result struct {
				Success bool              `json:"success"`
				Params  map[string]string `json:"params"`
			} `json:"result"`
		}
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodPost, path, endpointBody("", "generic", "http://:9966/send"))
		if err := json.Unmarshal(recorder.Body.Bytes(), &envelope); err != nil || envelope.Result.Success || !strings.Contains(envelope.Result.Params["error"], "invalid notify url") {
			t.Fatalf("hostless url = %s", recorder.Body.String())
		}
	})

	t.Run("blank secret is not reused after the channel type changes", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		hook, received := receiver(t, http.StatusOK, `{"code":0,"msg":"success"}`)
		sealed, err := securestore.EncryptPurpose("generic-hmac-secret", securestore.HttpNotifySecretPurpose)
		if err != nil {
			t.Fatal(err)
		}
		persistContractPageConfig(t, conn, pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{
			Enabled: true,
			Endpoints: []pageConfig.HttpNotifyStorageEndpoint{
				{Id: "ep-switch", Name: "切换", Enabled: true, URL: hook, SecretEncrypted: sealed, Events: []string{"topic.published"}, TimeoutSeconds: 2},
			},
		})
		hotdataserve.ClearHttpNotifyConfigCache()
		t.Cleanup(hotdataserve.ClearHttpNotifyConfigCache)
		serveAdminSiteOK(t, conn, router, http.MethodPost, path, endpointBody("ep-switch", "feishu", hook), "admin-test-http-notify-endpoint-success.json")
		if got := <-received; strings.Contains(got.body, `"sign"`) {
			t.Fatalf("the stored generic HMAC secret must not be used as the feishu signing secret: %s", got.body)
		}
	})

	t.Run("unknown channel type is rejected", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		serveAdminSiteOK(t, conn, router, http.MethodPost, path, endpointBody("x", "slack", "https://x.test"), "invalid-params.json")
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-test-http-notify-endpoint")
}

func TestAdminGetOnesystemSettingsHTTPContract(t *testing.T) {
	path := "/api/admin/onesystem-settings"

	t.Run("success reports only whether the credential is configured", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		conn.Where("page_type = ?", pageConfig.OneSystemSettings).Delete(&pageConfig.Entity{})
		hotdataserve.ClearOnesystemSettingsConfigCache()
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.OneSystemSettings).Delete(&pageConfig.Entity{})
			hotdataserve.ClearOnesystemSettingsConfigCache()
		})
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-onesystem-settings-success.json")
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-onesystem-settings")
}

func TestAdminSaveOnesystemSettingsHTTPContract(t *testing.T) {
	path := "/api/admin/save-onesystem-settings"

	t.Run("success encrypts the cookie and stores only the ciphertext", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.OneSystemSettings).Delete(&pageConfig.Entity{})
			hotdataserve.ClearOnesystemSettingsConfigCache()
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"cookie":"session=contract-cookie"}`, "admin-agent-disable-success.json")
		stored := pageConfig.GetByPageType(pageConfig.OneSystemSettings)
		if !strings.Contains(stored.Config, `"cookieEncrypted"`) {
			t.Fatalf("stored onesystem config = %q, want a cookieEncrypted field", stored.Config)
		}
		if strings.Contains(stored.Config, "contract-cookie") {
			t.Fatalf("stored onesystem config = %q, want no plaintext cookie", stored.Config)
		}
		result := decodeSiteResult(t, serveAdminSiteRaw(t, conn, router, http.MethodGet, "/api/admin/onesystem-settings", ""))
		if result["cookieConfigured"] != true {
			t.Fatalf("cookieConfigured = %#v, want true after saving a cookie", result["cookieConfigured"])
		}
	})

	t.Run("blank cookie clears the stored credential", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.OneSystemSettings).Delete(&pageConfig.Entity{})
			hotdataserve.ClearOnesystemSettingsConfigCache()
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"cookie":"session=contract-cookie"}`, "admin-agent-disable-success.json")
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"cookie":"  "}`, "admin-agent-disable-success.json")
		result := decodeSiteResult(t, serveAdminSiteRaw(t, conn, router, http.MethodGet, "/api/admin/onesystem-settings", ""))
		if result["cookieConfigured"] != false {
			t.Fatalf("cookieConfigured = %#v, want false after clearing", result["cookieConfigured"])
		}
	})

	t.Run("graduate X-Token is stored separately from undergraduate Cookie", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.OneSystemSettings).Delete(&pageConfig.Entity{})
			hotdataserve.ClearOnesystemSettingsConfigCache()
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"graduateXToken":"contract-graduate-token"}`, "admin-agent-disable-success.json")
		stored := pageConfig.GetByPageType(pageConfig.OneSystemSettings)
		if !strings.Contains(stored.Config, `"graduateXTokenEncrypted"`) {
			t.Fatalf("stored onesystem config = %q, want graduateXTokenEncrypted", stored.Config)
		}
		if strings.Contains(stored.Config, "contract-graduate-token") {
			t.Fatalf("stored onesystem config = %q, want no plaintext graduate X-Token", stored.Config)
		}
		result := decodeSiteResult(t, serveAdminSiteRaw(t, conn, router, http.MethodGet, "/api/admin/onesystem-settings", ""))
		if result["xTokenConfiguredGraduate"] != true || result["cookieConfiguredGraduate"] != true {
			t.Fatalf("graduate configured state = %#v, want both true", result)
		}
	})

	t.Run("cookie longer than 4096 characters fails validation", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		manager := createContractSiteManager(t, conn)
		recorder := serveAuthSecurityJSON(router, http.MethodPost, path,
			`{"cookie":"`+strings.Repeat("a", 4097)+`"}`, contractSessionToken(t, manager))
		if recorder.Code != http.StatusOK {
			t.Fatalf("validation failure status = %d, want 200: %s", recorder.Code, recorder.Body.String())
		}
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "invalid-params.json"))
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-onesystem-settings")
}

func TestAdminGetAiSummarySettingsHTTPContract(t *testing.T) {
	path := "/api/admin/ai-summary-settings"

	t.Run("success returns the stored AI summary settings with the apiKey configured state only", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		sealed, err := securestore.EncryptPurpose("contract-ai-key", securestore.AiSummaryAPIKeyPurpose)
		if err != nil {
			t.Fatalf("encrypt contract ai key: %v", err)
		}
		temp := 0.3
		maxTokens := 1024
		persistContractPageConfig(t, conn, pageConfig.AiSummarySettings, pageConfig.AiSummarySettingsStorage{
			Enabled:         true,
			GlobalPerMinute: 10,
			BaseURL:         "https://api.openai.com/v1",
			Model:           "gpt-4o",
			APIKeyEncrypted: sealed,
			Temperature:     &temp,
			MaxTokens:       &maxTokens,
		})
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-ai-summary-settings-success.json")
	})

	t.Run("default view when nothing stored exposes no provider config", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodGet, path, "")
		envelope := decodeContractEnvelope(t, recorder)
		if envelope.Code != 0 {
			t.Fatalf("code = %d, want 0", envelope.Code)
		}
		var view struct {
			Enabled          bool   `json:"enabled"`
			GlobalPerMinute  int    `json:"globalPerMinute"`
			BaseURL          string `json:"baseUrl"`
			Model            string `json:"model"`
			APIKeyConfigured bool   `json:"apiKeyConfigured"`
		}
		if err := json.Unmarshal(envelope.Result, &view); err != nil {
			t.Fatalf("decode view %q: %v", envelope.Result, err)
		}
		if view.Enabled || view.GlobalPerMinute != 5 || view.BaseURL != "" || view.Model != "" || view.APIKeyConfigured {
			t.Fatalf("default view = %#v, want disabled defaults with no provider config", view)
		}
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-ai-summary-settings")
}

func TestAdminSaveAiSummarySettingsHTTPContract(t *testing.T) {
	path := "/api/admin/save-ai-summary-settings"

	t.Run("success replaces the stored AI summary settings and encrypts the api key", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.AiSummarySettings).Delete(&pageConfig.Entity{})
			hotdataserve.ClearAiSummarySettingsConfigCache()
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":true,"globalPerMinute":20,"baseUrl":"https://api.siliconflow.cn/v1","model":"Qwen/Qwen2.5-7B-Instruct","apiKey":"new-ai-key","temperature":0.2,"maxTokens":2048}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.AiSummarySettings, pageConfig.AiSummarySettingsStorage{})
		if !stored.Enabled || stored.GlobalPerMinute != 20 || stored.BaseURL != "https://api.siliconflow.cn/v1" || stored.Model != "Qwen/Qwen2.5-7B-Instruct" {
			t.Fatalf("stored AI summary settings = %#v, want submitted values", stored)
		}
		if plain, err := securestore.DecryptPurpose(stored.APIKeyEncrypted, securestore.AiSummaryAPIKeyPurpose); err != nil || plain != "new-ai-key" {
			t.Fatalf("stored apiKey decrypt = %q, err %v; want %q", plain, err, "new-ai-key")
		}
		if stored.Temperature == nil || *stored.Temperature != 0.2 {
			t.Fatalf("stored temperature = %#v, want 0.2", stored.Temperature)
		}
		if stored.MaxTokens == nil || *stored.MaxTokens != 2048 {
			t.Fatalf("stored maxTokens = %#v, want 2048", stored.MaxTokens)
		}
		if strings.Contains(storedAsJSON(t, conn, pageConfig.AiSummarySettings), "new-ai-key") {
			t.Fatal("plaintext api key leaked into stored config")
		}
	})

	t.Run("blank apiKey keeps the stored encrypted key", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		sealed, _ := securestore.EncryptPurpose("keep-ai-key", securestore.AiSummaryAPIKeyPurpose)
		persistContractPageConfig(t, conn, pageConfig.AiSummarySettings, pageConfig.AiSummarySettingsStorage{
			Enabled:         true,
			GlobalPerMinute: 5,
			BaseURL:         "https://api.openai.com/v1",
			Model:           "gpt-4o",
			APIKeyEncrypted: sealed,
		})
		hotdataserve.ClearAiSummarySettingsConfigCache()
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.AiSummarySettings).Delete(&pageConfig.Entity{})
			hotdataserve.ClearAiSummarySettingsConfigCache()
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":true,"globalPerMinute":5,"baseUrl":"https://api.openai.com/v1","model":"gpt-4o","apiKey":""}}`,
			"admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.AiSummarySettings, pageConfig.AiSummarySettingsStorage{})
		if plain, err := securestore.DecryptPurpose(stored.APIKeyEncrypted, securestore.AiSummaryAPIKeyPurpose); err != nil || plain != "keep-ai-key" {
			t.Fatalf("stored apiKey decrypt = %q, err %v; want kept %q", plain, err, "keep-ai-key")
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-ai-summary-settings")
}

func TestAdminGetTermsOfServiceHTTPContract(t *testing.T) {
	path := "/api/admin/terms-of-service"

	t.Run("success returns the stored terms-of-service configuration", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.TermsOfService, pageConfig.TermsOfServiceConfig{
			Enabled: true,
			Content: "# 服务条款\n契约内容",
		})
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-terms-of-service-success.json")
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-terms-of-service")
}

func TestAdminSaveTermsOfServiceHTTPContract(t *testing.T) {
	path := "/api/admin/save-terms-of-service"

	t.Run("success replaces the stored terms without persisting rendered HTML", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.TermsOfService).Delete(&pageConfig.Entity{})
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":true,"content":"# 新条款"}}`, "admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.TermsOfService, pageConfig.TermsOfServiceConfig{})
		if !stored.Enabled || stored.Content != "# 新条款" {
			t.Fatalf("stored terms = %#v, want submitted values", stored)
		}
		entity := pageConfig.GetByPageType(pageConfig.TermsOfService)
		if strings.Contains(entity.Config, "htmlContent") {
			t.Fatalf("stored terms config = %q, want no rendered HTML field", entity.Config)
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-terms-of-service")
}

func TestAdminGetPrivacyPolicyHTTPContract(t *testing.T) {
	path := "/api/admin/privacy-policy"

	t.Run("success returns the stored privacy-policy configuration", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		persistContractPageConfig(t, conn, pageConfig.PrivacyPolicy, pageConfig.PrivacyPolicyConfig{
			Enabled: true,
			Content: "# 隐私政策\n契约内容",
		})
		serveAdminSiteOK(t, conn, router, http.MethodGet, path, "", "admin-privacy-policy-success.json")
	})

	adminSiteGuardScenarios(t, http.MethodGet, path, "admin-privacy-policy")
}

func TestAdminSavePrivacyPolicyHTTPContract(t *testing.T) {
	path := "/api/admin/save-privacy-policy"

	t.Run("success replaces the stored policy without persisting rendered HTML", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.PrivacyPolicy).Delete(&pageConfig.Entity{})
		})
		serveAdminSiteOK(t, conn, router, http.MethodPost, path,
			`{"settings":{"enabled":false,"content":"# 新政策"}}`, "admin-agent-disable-success.json")
		stored := pageConfig.GetConfigByPageType(pageConfig.PrivacyPolicy, pageConfig.PrivacyPolicyConfig{})
		if stored.Enabled || stored.Content != "# 新政策" {
			t.Fatalf("stored policy = %#v, want submitted values", stored)
		}
		entity := pageConfig.GetByPageType(pageConfig.PrivacyPolicy)
		if strings.Contains(entity.Config, "htmlContent") {
			t.Fatalf("stored policy config = %q, want no rendered HTML field", entity.Config)
		}
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-save-privacy-policy")
}

// TestAdminListAiSummaryModelsHTTPContract 拉取模型列表端点（OpenAI-compatible
// /models）：临时参数探测 + 未实现 /models 服务的容错 + 守卫场景。
func TestAdminListAiSummaryModelsHTTPContract(t *testing.T) {
	path := "/api/admin/ai-summary-models"

	t.Run("success returns the model list from the probed endpoint", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if r.URL.Path != "/models" {
				t.Fatalf("path = %q, want /models", r.URL.Path)
			}
			if got := r.Header.Get("Authorization"); got != "Bearer probe-key" {
				t.Fatalf("authorization = %q, want Bearer probe-key", got)
			}
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"data":[{"id":"gpt-4o","owned_by":"openai"},{"id":"gpt-4o-mini","owned_by":"openai"},{"id":"Qwen/Qwen2.5-7B-Instruct","owned_by":"siliconflow"}]}`))
		}))
		defer srv.Close()
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodPost, path,
			fmt.Sprintf(`{"baseUrl":%q,"apiKey":"probe-key"}`, srv.URL))
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "admin-ai-summary-models-success.json"))
	})

	t.Run("provider without /models reports modelsUnsupported", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		srv := httptest.NewServer(http.NotFoundHandler())
		defer srv.Close()
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodPost, path,
			fmt.Sprintf(`{"baseUrl":%q}`, srv.URL))
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "admin-ai-summary-models-unsupported.json"))
	})

	t.Run("empty baseUrl without stored config fails", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodPost, path, `{}`)
		response := decodeContractEnvelope(t, recorder)
		if response.MessageCode != "admin.aiSummary.modelsFailed" {
			t.Fatalf("messageCode = %q, want admin.aiSummary.modelsFailed", response.MessageCode)
		}
	})

	t.Run("empty request probes the stored configuration with the stored key", func(t *testing.T) {
		conn, router := setupAdminSiteContractTest(t)
		sealed, err := securestore.EncryptPurpose("stored-probe-key", securestore.AiSummaryAPIKeyPurpose)
		if err != nil {
			t.Fatalf("encrypt stored probe key: %v", err)
		}
		srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if got := r.Header.Get("Authorization"); got != "Bearer stored-probe-key" {
				t.Fatalf("authorization = %q, want Bearer stored-probe-key", got)
			}
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"data":[{"id":"gpt-4o","owned_by":"openai"},{"id":"gpt-4o-mini","owned_by":"openai"},{"id":"Qwen/Qwen2.5-7B-Instruct","owned_by":"siliconflow"}]}`))
		}))
		defer srv.Close()
		persistContractPageConfig(t, conn, pageConfig.AiSummarySettings, pageConfig.AiSummarySettingsStorage{
			Enabled:         true,
			GlobalPerMinute: 5,
			BaseURL:         srv.URL,
			APIKeyEncrypted: sealed,
		})
		hotdataserve.ClearAiSummarySettingsConfigCache()
		t.Cleanup(func() {
			conn.Where("page_type = ?", pageConfig.AiSummarySettings).Delete(&pageConfig.Entity{})
			hotdataserve.ClearAiSummarySettingsConfigCache()
		})
		recorder := serveAdminSiteRaw(t, conn, router, http.MethodPost, path, `{}`)
		assertFixtureEnvelope(t, decodeContractEnvelope(t, recorder), contractFixture(t, "admin-ai-summary-models-success.json"))
	})

	adminSiteGuardScenarios(t, http.MethodPost, path, "admin-ai-summary-models")
}
