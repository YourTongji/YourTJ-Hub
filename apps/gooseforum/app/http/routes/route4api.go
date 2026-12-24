package routes

import (
	"errors"
	"io/fs"
	"log/slog"
	"net/http"
	"net/http/httputil"
	"net/url"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/preferences"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/setting"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/api"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/forum"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/pk"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/oidcservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/resource"
	"github.com/gin-contrib/gzip"
	"github.com/gin-gonic/gin"
)

func gzipEnabled() bool {
	return preferences.GetBool("server.gzip", true)
}

// Already-compressed image and font formats do not benefit from gzip and
// must not receive a spurious Vary: Accept-Encoding header.
var gzipExcludedExtensions = []string{
	".png", ".gif", ".jpeg", ".jpg", ".webp", ".avif", ".ico", ".woff2",
}

func assertRouter(ginApp *gin.Engine) {
	assetsFs, _ := resource.GetAssetsFS()
	staticFS, _ := resource.GetStaticFS()
	staticRoute := ginApp.Group("/")
	if gzipEnabled() {
		staticRoute.Use(gzip.Gzip(gzip.DefaultCompression, gzip.WithExcludedExtensions(gzipExcludedExtensions)))
		slog.Info("static assets gzip enabled")
	} else {
		slog.Info("static assets gzip disabled")
	}
	// dev 模式：/assets/* 反向代理到 Vite 开发服务器（同源相对路径，本机与局域网均可访问）
	if devServer := viteDevServerURL(); devServer != "" {
		target, err := url.Parse(devServer)
		if err != nil {
			slog.Error("vite dev server url parse", "err", err)
		} else {
			proxy := httputil.NewSingleHostReverseProxy(target)
			staticRoute.Any("assets/*path", gin.WrapH(proxy))
			slog.Info("assets proxied to vite dev server", "target", devServer)
		}
	} else {
		// 生产 /assets：Vite 产物文件名带内容哈希，字节变更必然换 URL ——
		// 一年 immutable 缓存安全，二次访问零重验证请求。gin 组中间件随
		// Use() 累加，挂载级子组保证 AssetsCache 只被本挂载捕获，不泄漏到
		// /static（反之 BrowserCache 也不会改写 /assets 的 immutable 头）。
		assetsRoute := staticRoute.Group("/")
		assetsRoute.Use(middleware.AssetsCache)
		assetsRoute.StaticFS("assets", http.FS(assetsFs))
	}
	staticMount := staticRoute.Group("/")
	staticMount.Use(middleware.BrowserCache)
	staticMount.StaticFS("static", http.FS(decorationStaticFS{embedded: staticFS}))
}

func viteDevServerURL() string {
	// 生产环境无条件禁用 Vite 代理：即使配置了 resource.devServer，
	// 也不能把 /assets/* 代理到开发服务器（避免生产事故）。
	if setting.IsProduction() {
		return ""
	}
	return preferences.GetString("resource.devServer", "http://localhost:3010")
}

func viewRoute(ginApp *gin.Engine) {
	ginApp.GET("/reload", func(c *gin.Context) {
		if setting.IsProduction() {
			c.String(http.StatusNotFound, "404")
			return
		}
		forum.ReloadTemplates()
		c.String(200, "模板已刷新")
	})

	viewRouteApp := ginApp.Group("")
	viewRouteApp.Use(middleware.JWTAuth)
	if gzipEnabled() {
		viewRouteApp.Use(gzip.Gzip(gzip.DefaultCompression, gzip.WithExcludedExtensions(gzipExcludedExtensions)))
		slog.Info("view gzip enabled")
	} else {
		slog.Info("view gzip disabled")
	}

	viewRouteApp.GET("/", homeMarkdownRateLimit, forum.Home)
	viewRouteApp.GET("/p/post/:id", forum.TopicDetail)
	viewRouteApp.GET("/p/post/:id/:postNo", forum.TopicDetail)
	viewRouteApp.GET("/topics/:id", forum.TopicDetail)
	viewRouteApp.GET("/topics/:id/:postNo", forum.TopicDetail)
	viewRouteApp.GET("/a/:publicUid", middleware.NoUpdateUserActivity, forum.AnonymousProfile)
	viewRouteApp.GET("/a/:publicUid/avatar.svg", middleware.NoUpdateUserActivity, forum.AnonymousAvatar)
	viewRouteApp.GET("/u/:userId", forum.UserProfile)
	viewRouteApp.GET("/u/:userId/:section", forum.UserProfile)
	viewRouteApp.GET("/u/:userId/:section/:subsection", forum.UserProfile)
	viewRouteApp.GET("/c/:slug/:id", forum.Category)
	viewRouteApp.GET("/c/:slug/:id/l/:sort", forum.Category)
	viewRouteApp.GET("/links", forum.Links)
	viewRouteApp.GET("/sponsors", forum.Sponsors)
	viewRouteApp.GET("/messages", middleware.CheckLogin, forum.Messages)
	viewRouteApp.GET("/drafts", middleware.CheckLogin, forum.Drafts)
	viewRouteApp.GET("/moderation", middleware.CheckLogin, forum.Moderation)
	viewRouteApp.GET("/settings", middleware.CheckLogin, forum.Settings)
	viewRouteApp.GET("/theme-preview", middleware.CheckLogin, middleware.CheckAnyPermissionOrNotFound, forum.ThemePreview)
	viewRouteApp.GET("/notifications", middleware.CheckLogin, forum.Notifications)
	viewRouteApp.GET("/publish", middleware.CheckLogin, forum.Publish)
	viewRouteApp.GET("/search", forum.Search)
	viewRouteApp.GET("/map", forum.CampusMap)
	viewRouteApp.GET("/campus", forum.Campus)
	viewRouteApp.GET("/wiki", forum.WikiHome)
	viewRouteApp.GET("/wiki/*path", forum.WikiDetail)
	viewRouteApp.GET("/courses", middleware.RateLimit(middleware.RateLimitCourseCatalog), forum.CourseCatalog)
	viewRouteApp.GET("/courses/:courseId", middleware.RateLimit(middleware.RateLimitCourseCatalog), forum.CourseDetail)
	viewRouteApp.GET("/moderation/course-reviews", middleware.CheckLogin, forum.CourseReviewModeration)
	viewRouteApp.GET("/moderation/action", middleware.CheckLogin, forum.ModerationAction)
	viewRouteApp.GET("/moderation/courses", middleware.CheckLogin, forum.CourseManagement)
	viewRouteApp.GET("/schedule", middleware.RateLimit(middleware.RateLimitCourseCatalog), forum.Schedule)
	viewRouteApp.GET("/admin", middleware.CheckLogin, middleware.CheckManagementEntryOrNotFound, forum.Manage)
	viewRouteApp.GET("/admin/*path", middleware.CheckLogin, middleware.CheckManagementEntryOrNotFound, forum.Manage)
	viewRouteApp.GET("/login", forum.Login)
	viewRouteApp.GET("/register/tongji", forum.TongjiRegistration)
	viewRouteApp.GET("/reset-password", forum.ResetPassword)
	viewRouteApp.GET("/terms", forum.Terms)
	viewRouteApp.GET("/privacy", forum.Privacy)

	viewRouteApp.GET("/activate", controllers.ActivateAccount)

	ginApp.GET("/site-theme.css", forum.SiteThemeCSS)
}

// homeMarkdownRateLimit applies the llms.index quota to markdown-negotiated
// homepage requests while the index is enabled, so Accept negotiation cannot
// bypass /llms.txt. The header-only body served while the index is disabled
// does not consume the quota.
//
// This is a regular chain middleware: RateLimit's c.Next() advances to the
// page handler and its abort stops the chain before rendering, so the quota
// check does not depend on handler position. The enabled flag is re-read per
// request from the 5s config cache; a panel toggle racing a request can
// mischarge at most that one request, self-healing on the next cache refresh.
func homeMarkdownRateLimit(c *gin.Context) {
	if forum.ServesHomeMarkdown(c) && hotdataserve.GetPostingSettingsConfigCache().LLMS.Enabled {
		middleware.RateLimit(middleware.RateLimitLLMSIndex)(c)
		return
	}
	c.Next()
}

func siteInfoRoute(ginApp *gin.Engine) {
	ginApp.GET("/robots.txt", controllers.RenderRobotsTxt)
	registerMCPServerCard(ginApp)
	ginApp.GET("/sitemap.xml", controllers.RenderSitemapXml)
	ginApp.GET("/rss.xml", controllers.RenderRss)
	// LLMS 公开入口是派生文本投影：full 冷缓存全量重建、不同 {id}.md 会打穿 topic 级缓存，
	// 需独立限流配额（index 宽松、full 严格、topic 中等），避免被脚本高频打满。
	ginApp.GET("/llms.txt", middleware.RateLimit(middleware.RateLimitLLMSIndex), controllers.RenderLLMSIndex)
	ginApp.GET("/llms-full.txt", middleware.RateLimit(middleware.RateLimitLLMSFull), controllers.RenderLLMSFull)
	// Installable agent skills (Markdown): SKILL.md plus the reference files it links to.
	ginApp.GET("/skills/:skill/:file", middleware.RateLimit(middleware.RateLimitCourseCatalog), api.SkillFile)
	ginApp.GET("/p/posts/:document", middleware.RateLimit(middleware.RateLimitLLMSTopic), controllers.RenderLLMSTopic)
	// PWA 静态入口（根 scope）：Service Worker 必须可被根路径注册才能控制
	// 全站页面（push 通知在页面关闭后由浏览器投递给 SW）；manifest 供 iOS
	// 「添加到主屏幕」识别（Web Push 的 iOS 前置条件）。
	ginApp.GET("/sw.js", servePWAStatic("sw.js", "text/javascript"))
	ginApp.GET("/manifest.webmanifest", servePWAStatic("manifest.webmanifest", "application/manifest+json"))
}

// servePWAStatic 从 resource/static 读取并直出 PWA 文件。
// /sw.js 必须 no-cache：浏览器按 24h HTTP 缓存会延迟 SW 更新（注册方另以
// updateViaCache:'none' 双保险）；manifest 允许短缓存。
func servePWAStatic(name, contentType string) func(*gin.Context) {
	return func(c *gin.Context) {
		staticFS, err := resource.GetStaticFS()
		if err != nil {
			c.String(http.StatusInternalServerError, "static fs unavailable")
			return
		}
		content, err := fs.ReadFile(staticFS, name)
		if err != nil {
			c.String(http.StatusNotFound, "not found")
			return
		}
		c.Header("Content-Type", contentType)
		if name == "sw.js" {
			c.Header("Cache-Control", "no-cache")
		} else {
			c.Header("Cache-Control", "public, max-age=3600")
		}
		c.Status(http.StatusOK)
		_, _ = c.Writer.Write(content)
	}
}

func apiRoute(ginApp *gin.Engine) {
	campusRoutes(ginApp)
	ginApp.GET("/.well-known/apple-app-site-association", api.AppleWebCredentialsAssociation)
	ginApp.GET("/.well-known/assetlinks.json", api.AndroidDigitalAssetLinks)
	ginApp.GET("/.well-known/applinking.json", api.HarmonyAppLinkingAssociation)
	baseApi := ginApp.Group("api")
	if gzipEnabled() {
		apiGzip := gzip.Gzip(
			gzip.DefaultCompression,
			gzip.WithExcludedExtensions(gzipExcludedExtensions),
			gzip.WithExcludedPaths([]string{"/api/forum/events"}),
		)
		baseApi.Use(apiGzip)
		slog.Info("api gzip enabled")
	} else {
		slog.Info("api gzip disabled")
	}

	baseApi.POST("login", middleware.RateLimit(middleware.RateLimitLogin), api.Login)
	baseApi.GET("login-public-key", api.LoginPublicKey)
	baseApi.GET("auth/passkey/status", api.PasskeyStatus)
	baseApi.POST("auth/passkey/login/begin", middleware.RateLimit(middleware.RateLimitLogin), passkeyBodyLimit(8<<10), api.PasskeyAuthenticationBegin)
	baseApi.POST("auth/passkey/login/finish", middleware.RateLimit(middleware.RateLimitLogin), passkeyBodyLimit(64<<10), api.PasskeyAuthenticationFinish)
	baseApi.GET("auth/tongji/registration", api.TongjiRegistrationStatus)
	baseApi.POST("auth/tongji/registration", middleware.RateLimit(middleware.RateLimitRegister), api.TongjiRegister)
	baseApi.POST("register", middleware.RateLimit(middleware.RateLimitRegister), api.Register)
	baseApi.POST("logout", middleware.CSRFProtection, api.Logout)

	baseApi.GET("get-captcha", UpQueryReq(api.GetCaptcha))
	baseApi.GET("user-card", middleware.JWTAuth, UpQueryReq(api.GetUserCard))
	baseApi.POST(
		"link-previews/resolve",
		middleware.CSRFProtection,
		middleware.JWTAuth,
		middleware.RateLimit(middleware.RateLimitLinkPreview),
		UpLimitedJsonReq(16<<10, api.ResolveLinkPreviews),
	)
	// 站点主题公开下发（mobile Route A）：公开只读，无鉴权；数据源与
	// /site-theme.css 一致（page_config SiteTheme 发布态），未启用返回空。
	baseApi.GET("site-theme/tokens", ginUpNP(api.GetPublicSiteThemeTokens))
	// 外链免确认白名单公开下发（issue #1200）：公开只读，无鉴权；数据源与
	// SSR payload layout.site.trustedExternalDomains 一致（page_config SiteSettings）。
	baseApi.GET("external-link-policy", ginUpNP(api.GetExternalLinkPolicy))
	baseApi.POST("forgot-password", middleware.RateLimit(middleware.RateLimitForgotPassword), UpButterReq(api.ForgotPassword))
	baseApi.POST("reset-password", middleware.RateLimit(middleware.RateLimitResetPassword), UpButterReq(api.ResetPassword))
	baseApi.GET("auth/:provider", func(c *gin.Context) {
		if c.Param("provider") == "tongji" {
			middleware.RateLimit(middleware.RateLimitLogin)(c)
		}
	}, api.ProviderLogin)
	baseApi.GET("auth/:provider/callback", middleware.JWTAuth, api.ProviderCallback)

	// 内建 OIDC Provider（/api/oauth）。逐个静态挂载已实现端点，避免
	// oauth/*path catch-all 与论坛自身的 oauth/bindings 路由发生 Gin 冲突。
	// 未启用或配置错误时不注册路由，但错误必须记录（生产误配 fail closed
	// 时便于排查）。authorize 与 token 使用独立配额，且在进入 Provider 前限流。
	if oidcHandler, err := oidcservice.Router(); err != nil {
		if !errors.Is(err, oidcservice.ErrOIDCDisabled) {
			slog.Error("OIDC provider router init failed", "error", err)
		}
	} else if oidcHandler != nil {
		wrapped := gin.WrapH(oidcHandler)
		baseApi.GET("oauth/.well-known/openid-configuration", wrapped)
		baseApi.GET("oauth/authorize", middleware.RateLimit(middleware.RateLimitOIDCAuthorize), wrapped)
		baseApi.GET("oauth/authorize/callback", wrapped)
		baseApi.GET("oauth/token", middleware.RateLimit(middleware.RateLimitOIDCToken), wrapped)
		baseApi.POST("oauth/token", middleware.RateLimit(middleware.RateLimitOIDCToken), wrapped)
		baseApi.GET("oauth/userinfo", wrapped)
		baseApi.POST("oauth/userinfo", wrapped)
		baseApi.GET("oauth/keys", wrapped)
	}

	baseApi.POST("auth/totp/verify", middleware.TOTPChallengeAuth, api.TotpVerify)
	baseApi.POST("auth/apple/exchange", middleware.RateLimit(middleware.RateLimitLogin), api.AppleExchange)
	baseApi.POST("auth/oidc/exchange", middleware.RateLimit(middleware.RateLimitLogin), api.OidcExchange)
	baseApi.GET("auth/mobile-web-session", middleware.RateLimit(middleware.RateLimitLogin), api.MobileWebSession)

	// CSRF 防护（issue #406）：挂在认证之前的写组中间件（fileServer 组与
	// logout 路由同样 CSRF 前置），先于 JWTAuthCheck 拦截跨站 Cookie 写请求，
	// 避免被拒请求触发 JWT 续期 / 会话延长 / 活跃度事件（Codex review P2）。
	// 仅校验「Cookie 可认证 + 状态变更方法」请求（Bearer 客户端豁免），详见
	// middleware/csrfProtection.go 与 docs/product/identity-and-access.md
	// 「认证与 CSRF 边界」。不挂全局，避免与 #407 全局安全头中间件冲突；
	// GET/HEAD/OPTIONS 与匿名请求原样放行（匿名 POST 仍由 JWTAuthCheck 回 401）。
	loginApi := ginApp.Group("api")
	if gzipEnabled() {
		loginApi.Use(gzip.Gzip(gzip.DefaultCompression, gzip.WithExcludedExtensions(gzipExcludedExtensions)))
	}
	loginApi.Use(middleware.CSRFProtection, middleware.JWTAuthCheck)
	registerInboxMailRoutes(loginApi)
	loginApi.POST("set-user-info", middleware.CheckWritableAccount, UpButterReq(api.EditUserInfo))
	loginApi.POST("user/passkeys/reauth", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPasswordChange), passkeyBodyLimit(8<<10), api.PasskeyReauthenticate)
	loginApi.POST("user/passkeys/registration/begin", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPasswordChange), passkeyBodyLimit(8<<10), api.PasskeyRegistrationBegin)
	loginApi.POST("user/passkeys/registration/finish", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPasswordChange), passkeyBodyLimit(64<<10), api.PasskeyRegistrationFinish)
	loginApi.GET("user/passkeys", api.PasskeyCredentialList)
	loginApi.POST("user/passkeys/rename", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPasswordChange), passkeyBodyLimit(8<<10), api.PasskeyCredentialRename)
	loginApi.POST("user/passkeys/revoke", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPasswordChange), passkeyBodyLimit(8<<10), api.PasskeyCredentialRevoke)
	loginApi.POST("set-user-profile-cover", middleware.CheckWritableAccount, UpButterReq(api.EditUserProfileCover))
	loginApi.POST("set-user-email", middleware.CheckWritableAccountAllowPendingActivation, middleware.RateLimit(middleware.RateLimitEmailChange), UpButterReq(api.EditUserEmail))
	loginApi.GET("resend-activation-email", UpQueryReq(api.GetActivationStatus))
	loginApi.POST("resend-activation-email", middleware.CheckWritableAccountAllowPendingActivation, UpButterReq(api.ResendActivationEmail))
	loginApi.POST("set-user-name", middleware.CheckWritableAccount, UpButterReq(api.EditUsername))
	loginApi.POST("set-preset-avatar", middleware.CheckWritableAccount, UpButterReq(api.SetPresetAvatar))
	loginApi.GET("user-notes", UpQueryReq(api.GetPrivateNotes))
	loginApi.GET("user-blocks", UpQueryReq(api.GetUserBlocks))
	loginApi.POST("user-block", middleware.CheckWritableAccountAllowPendingActivation, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedJsonReq(4096, api.SetUserBlock))
	loginApi.POST("user-note", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitUserNote), UpLimitedJsonReq(4096, api.SetPrivateNote))
	loginApi.POST("display-badges", middleware.CheckWritableAccount, UpLimitedJsonReq(4096, api.SetDisplayBadges))
	loginApi.GET("user/decorations", UpButterReq(api.MyDecorations))
	loginApi.POST("user/decorations/equip", middleware.CheckWritableAccount, UpLimitedJsonReq(4096, api.EquipDecorations))
	loginApi.POST("wear-badge", middleware.CheckWritableAccount, UpButterReq(api.WearBadge))
	loginApi.POST("upload-avatar", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitUpload), api.UploadAvatar)
	loginApi.POST("change-password", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPasswordChange), UpButterReq(api.ChangePassword))
	// set-password（issue #530）：无邮箱 OAuth 绑定账号首次设密，免旧密码；
	// 资格门禁在控制器内（Email=="" && HasOAuthBinding），限流复用 password.change。
	loginApi.POST("set-password", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPasswordChange), UpButterReq(api.SetPassword))
	loginApi.POST("auth/:provider/unbind", middleware.CheckWritableAccount, UpButterReq(api.UnbindOAuth))
	loginApi.POST("auth/apple/bind", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitLogin), api.AppleBind)
	loginApi.GET("oauth/bindings", UpButterReq(api.GetOAuthBindings))
	loginApi.GET("user/sessions", UpButterReq(api.ListSessions))
	loginApi.POST("user/sessions/revoke", UpButterReq(api.RevokeSession))
	loginApi.POST("user/sessions/revoke-all", UpButterReq(api.RevokeAllSessions))
	// Profile privacy reduces disclosure, so restricted accounts may still
	// manage it; the owner always comes from the session (issue #1124).
	loginApi.GET("user/privacy-settings", UpQueryReq(api.GetPrivacySettings))
	loginApi.PATCH("user/privacy-settings", middleware.RateLimit(middleware.RateLimitInteract), api.UpdatePrivacySettings)
	// TOTP 写操作校验账户密码或 6 位验证码（setup/enable/disable），挂 RateLimit 防止暴力破解；
	// 同时挂 CheckWritableAccount：pending/冻结账号不得变更 2FA 状态（issue #427，与
	// change-password 等账户写操作口径一致）；status 只读 enabled 标志、不验证任何凭据，
	// 无需限流也不挂写门禁。
	loginApi.POST("user/totp/setup", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitTotpSetup), UpButterReq(api.TotpSetup))
	loginApi.POST("user/totp/enable", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitTotpEnable), UpButterReq(api.TotpEnable))
	loginApi.POST("user/totp/disable", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitTotpDisable), UpButterReq(api.TotpDisable))
	loginApi.GET("user/totp/status", UpButterReq(api.TotpStatus))

	// PK 排课器 13 端点（Issue #187）：公开只读，统一 {code,msg,data} 信封，
	// 与现有 /api/forum 的 {result,code,messageCode,params} 信封并列。
	// 限流复用课程目录配额（只读目录类访问）。
	pkApi := baseApi.Group("pk")
	pkApi.GET("calendars", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkQueryReq(pkcontroller.ListCalendars))
	pkApi.GET("campuses", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkQueryReq(pkcontroller.ListCampuses))
	pkApi.GET("faculties", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkQueryReq(pkcontroller.ListFaculties))
	pkApi.POST("grades", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkJsonReq(pkcontroller.Grades))
	pkApi.POST("majors", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkJsonReq(pkcontroller.Majors))
	pkApi.POST("courses-by-major", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkJsonReq(pkcontroller.CoursesByMajor))
	pkApi.POST("optional-types", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkJsonReq(pkcontroller.OptionalTypes))
	pkApi.POST("courses-by-nature", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkJsonReq(pkcontroller.CoursesByNature))
	pkApi.POST("course-details", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkJsonReq(pkcontroller.CourseDetails))
	pkApi.POST("course-search", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkJsonReq(pkcontroller.CourseSearch))
	pkApi.POST("courses-by-time", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkJsonReq(pkcontroller.CoursesByTime))
	pkApi.GET("latest-update", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkNoReq(pkcontroller.LatestUpdate))
	pkApi.POST("course-info-sync", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkJsonReq(pkcontroller.CourseInfoSync))
	pkApi.GET("course-review-brief", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkQueryReq(pkcontroller.CourseReviewBrief))
	pkApi.GET("section-times", middleware.RateLimit(middleware.RateLimitCourseCatalog), pkNoReq(pkcontroller.SectionTimes))
	// 排课方案云端同步（issue #537）：登录端点，独立 pk.plans 配额（写不与
	// 目录读抢配额）；PUT/DELETE 叠加 CheckWritableAccount（冻结账号不可写，
	// GET 放行对齐「冻结可读」先例）。CSRFProtection 前置于认证（issue #406
	// 契约：cookie 可认证的写组必须挂 CSRF；对 Bearer 客户端与 GET 自豁免，
	// 移动端不受影响）。
	pkLoginApi := pkApi.Group("", middleware.CSRFProtection, middleware.JWTAuthCheck)
	pkLoginApi.GET("plan-items", middleware.RateLimit(middleware.RateLimitPkPlans), pkAuthNoReq(pkcontroller.GetPlanItems))
	pkLoginApi.PUT("plan-items", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPkPlans), pkAuthJsonReq(pkcontroller.PutPlanItem))
	pkLoginApi.DELETE("plan-items", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPkPlans), pkAuthJsonReq(pkcontroller.DeletePlanItem))
	pkLoginApi.GET("plans", middleware.RateLimit(middleware.RateLimitPkPlans), pkAuthNoReq(pkcontroller.GetPlans))
	pkLoginApi.PUT("plans", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPkPlans), pkAuthJsonReq(pkcontroller.PutPlans))
	pkLoginApi.DELETE("plans", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPkPlans), pkAuthNoReq(pkcontroller.DeletePlans))

	forumApi := baseApi.Group("forum")
	forumApi.POST("feed/events", middleware.CSRFProtection, middleware.JWTAuthCheck, api.FeedEvents)
	forumApi.POST("feed/refresh", middleware.CSRFProtection, middleware.JWTAuthCheck, forum.FeedRefresh)
	forumApi.POST("feed/reconcile", middleware.CSRFProtection, middleware.JWTAuthCheck, forum.FeedReconcile)
	forumApi.GET("get-site-statistics", ginUpNP(api.GetSiteStatistics))
	forumApi.GET("search", middleware.JWTAuth, UpQueryReq(forum.SearchJSON))
	forumApi.GET("courses", middleware.RateLimit(middleware.RateLimitCourseCatalog), UpQueryReq(forum.CourseListJSON))
	forumApi.GET("courses/:courseId", middleware.RateLimit(middleware.RateLimitCourseCatalog), middleware.JWTAuth, UpUriQueryReq(forum.CourseDetailJSON))
	// 课程评价列表：公开可读，可选 JWT 仅用于 viewer 状态，不要求登录。
	forumApi.GET("courses/:courseId/reviews", middleware.RateLimit(middleware.RateLimitCourseCatalog), middleware.JWTAuth, UpUriQueryReq(forum.ListCourseReviews))
	// 相关课程：同教师其他课 + 同课程其他教师（公开只读，与课程目录共用限流配额）。
	forumApi.GET("courses/:courseId/related", middleware.RateLimit(middleware.RateLimitCourseCatalog), UpUriQueryReq(forum.CourseRelatedJSON))
	// 表情包库：公开只读（启用列表供编辑器选择器与客户端 token 替换）。
	forumApi.GET("stickers", middleware.RateLimit(middleware.RateLimitStickerList), ginUpNP(api.PublicStickerList))
	forumApi.GET("sticker-packs", middleware.RateLimit(middleware.RateLimitStickerList), ginUpNP(api.PublicStickerPacks))
	forumApi.POST("stickers/resolve", middleware.RateLimit(middleware.RateLimitStickerList), UpLimitedJsonReq(64<<10, api.ResolveStickers))
	// 贴纸市场（issue #1429）：公开只读，只列出管理员已上架、已导入的表情包。
	forumApi.GET("sticker-market", middleware.RateLimit(middleware.RateLimitStickerList), UpQueryReq(api.StickerMarket))
	forumApi.GET("sticker-market/pack", middleware.RateLimit(middleware.RateLimitStickerList), UpQueryReq(api.StickerMarketPack))
	// wiki 分站：公开读。
	// wiki 分站：公开读（GitHub SSOT：内容由仓库同步，无站内写）。
	wikiApi := baseApi.Group("wiki")
	wikiApi.GET("tree", UpButterReq(api.WikiTree))
	wikiApi.GET("namespaces", UpButterReq(api.WikiNamespaces))
	wikiApi.GET("home", UpButterReq(api.WikiHome))
	// wiki 站内局内搜索（前端搜索面板；段落级 Meilisearch 索引，公开只读）。
	wikiApi.GET("search", UpQueryReq(forum.WikiSearchJSON))
	// wiki GitHub webhook：PR merge 后即时同步（独立验签，无 JWT）。
	// 公开端点加限流（review MEDIUM）：防未认证调用方以超大 body 刷 HMAC
	// 计算（CPU DoS）与重放触发全量同步。
	wikiApi.POST("webhook", middleware.RateLimit(middleware.RateLimitWikiWebhook), api.WikiWebhook)
	// 课程 AI 总结（B7, issue #181）：公开只读；可选 JWT 先于 RateLimit 解析
	// 用户身份（course.summary 的 limitPerUser / skipAdmin 依赖 userId），
	// 未登录调用者仍可读（JWTAuth 可选）。
	// check 预检（?check=true）走独立 course.summary.check 配额，不消耗生成配额
	// （review P2：浏览 N 门课程页的挂载预检不得耗尽 per-User 生成配额）。
	forumApi.GET("courses/:courseId/summary", middleware.JWTAuth, middleware.RateLimitCourseSummaryAware(), UpUriQueryReq(forum.GetCourseSummary))
	forumApi.GET("posts/window", middleware.JWTAuth, middleware.NoUpdateUserActivity, UpQueryReq(forum.PostWindow))
	// 帖子版本历史：公开只读（话题可见即可读），可选 JWT 仅用于 viewer 状态，
	// 不要求登录；待审版本正文在控制器内对非版主屏蔽。
	forumApi.GET("posts/revisions", middleware.JWTAuth, middleware.NoUpdateUserActivity, UpQueryReq(forum.PostRevisions))

	// Origin is checked before stateful auth: a rejected cookie request must not
	// refresh its JWT or extend its session while opening a long-lived stream.
	forumApi.GET("events", middleware.StreamOriginProtection, middleware.JWTAuthCheck, middleware.NoUpdateUserActivity, api.StreamEvents)
	forumLoginApi := forumApi.Use(middleware.CSRFProtection, middleware.JWTAuthCheck)
	forumLoginApi.GET("mention-targets", middleware.RateLimit(middleware.RateLimitInteract), UpQueryReq(api.MentionTargets))
	forumLoginApi.GET("my-stickers", middleware.NoUpdateUserActivity, UpButterReq(api.MyStickers))
	forumLoginApi.POST("my-sticker-save", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedJsonReq(64<<10, api.SaveMySticker))
	forumLoginApi.POST("my-sticker-delete", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedJsonReq(64<<10, api.DeleteMySticker))
	forumLoginApi.POST("my-stickers-order", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedJsonReq(64<<10, api.OrderMyStickers))
	forumLoginApi.GET("my-sticker-packs", middleware.NoUpdateUserActivity, UpButterReq(api.MyStickerPacks))
	forumLoginApi.POST("my-sticker-pack-save", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedJsonReq(64<<10, api.SaveMyStickerPack))
	forumLoginApi.POST("my-sticker-pack-delete", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedJsonReq(64<<10, api.DeleteMyStickerPack))
	forumLoginApi.GET("unread-status", middleware.NoUpdateUserActivity, UpButterReq(api.GetUnreadStatus))
	forumLoginApi.GET("notification-preferences", middleware.NoUpdateUserActivity, UpButterReq(api.GetNotificationPreferences))
	forumLoginApi.PUT("notification-preferences", middleware.CheckWritableAccountAllowPendingActivation, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(4<<10, api.UpdateNotificationPreferences))
	forumLoginApi.GET("notifications", middleware.NoUpdateUserActivity, UpQueryReq(api.NotificationList))
	// 未读清理（notification/chat mark-read）用放行变体：pending 用户仅清理自己的
	// 读状态、不产生内容写（issue #427），未读角标无需等待激活才能清除；冻结
	// 拦截保留。
	forumLoginApi.POST("notification/mark-read", middleware.CheckWritableAccountAllowPendingActivation, UpButterReq(api.MarkAsRead))
	forumLoginApi.POST("notification/mark-all-read", middleware.CheckWritableAccountAllowPendingActivation, UpButterReq(api.MarkAllAsRead))
	forumLoginApi.GET("push/preferences", middleware.NoUpdateUserActivity, UpButterReq(api.GetPushPreferences))
	forumLoginApi.PUT("push/preferences", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(4<<10, api.UpdatePushPreferences))
	forumLoginApi.GET("push/config", middleware.NoUpdateUserActivity, UpButterReq(api.GetPushConfig))
	forumLoginApi.POST("push/subscribe", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.SubscribePush))
	forumLoginApi.POST("push/unsubscribe", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.UnsubscribePush))
	forumLoginApi.POST("push/device/register", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.RegisterPushDevice))
	forumLoginApi.POST("push/device/unregister", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.UnregisterPushDevice))
	forumLoginApi.GET("anonymous/state", middleware.NoUpdateUserActivity, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AnonymousState))
	forumLoginApi.POST("anonymous/privacy", middleware.AnonymousPrivateResponse, middleware.NoUpdateUserActivity, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AnonymousPrivacy))
	forumLoginApi.POST("anonymous/batches", middleware.NoUpdateUserActivity, middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AnonymousGenerate))
	forumLoginApi.POST("anonymous/confirm", middleware.NoUpdateUserActivity, middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AnonymousConfirm))
	forumLoginApi.POST("anonymous/disable", middleware.NoUpdateUserActivity, middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AnonymousDisable))
	forumLoginApi.POST("anonymous/govern", middleware.NoUpdateUserActivity, middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AnonymousGovern))
	forumLoginApi.POST("anonymous/reveal", middleware.NoUpdateUserActivity, middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AnonymousReveal))
	forumLoginApi.POST("topics/write", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitTopicWrite), UpLimitedButterReq(maxContentWriteBodyBytes, api.WriteTopic))
	forumLoginApi.POST("topics/status", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitTopicStatus), UpButterReq(api.UpdateTopicStatus))
	forumLoginApi.POST("topics/delete", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.DeleteTopicByUser))
	forumLoginApi.GET("user/deleted-content", middleware.NoUpdateUserActivity, UpQueryReq(api.DeletedContentList))
	forumLoginApi.GET("user/my-content", middleware.NoUpdateUserActivity, UpQueryReq(api.MyContentList))
	forumLoginApi.POST("user/content-batch-delete", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.BatchDeleteContent))
	forumLoginApi.POST("user/content-restore", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.RestoreContent))
	forumLoginApi.POST("user/content-purge", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.PurgeContent))
	// 账号/内容生命周期销毁类写路由（隐私擦除、注销账号）用放行变体：pending
	// 用户（未验证邮箱、不打算/无法验证）仍可注销自有账号自救，控制器自带
	// ownership/密码/限流校验（issue #415 review P2）；普通写仍被
	// CheckWritableAccount 拦截。
	forumLoginApi.POST("user/content-event", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.ReportContentEvent))
	forumLoginApi.POST("user/account-close", middleware.CheckWritableAccountAllowPendingActivation, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AccountClose))
	forumLoginApi.POST("posts/create", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPostCreate), UpLimitedButterReq(maxContentWriteBodyBytes, api.CreatePost))
	forumLoginApi.POST("posts/update", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPostUpdate), UpLimitedButterReq(maxContentWriteBodyBytes, api.UpdatePost))
	forumLoginApi.POST("posts/delete", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPostDelete), UpButterReq(api.DeletePost))
	forumLoginApi.POST("posts/like", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.LikePost))
	forumLoginApi.POST("posts/bookmark", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.BookmarkPost))
	forumLoginApi.POST("topics/like", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.LikeTopic))
	forumLoginApi.POST("topics/repost", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.RepostTopic))
	forumLoginApi.POST("posts/solution", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.SetPostSolution))
	forumLoginApi.POST("topics/agent-replies", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.UpdateTopicAgentReplies))
	forumLoginApi.POST("topics/bookmark", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.BookmarkTopic))
	forumLoginApi.POST("topics/watch", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.WatchTopic))
	forumLoginApi.POST("follow-user", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.FollowUser))
	forumLoginApi.POST("report", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(forum.CreateReport))
	// 课评写接口：登录 + 可写账号 + 独立限流。
	forumLoginApi.GET("my-course-reviews", UpQueryReq(forum.OwnCourseReviews))
	forumLoginApi.POST("course-reviews", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitReviewWrite), UpJsonReq(forum.CreateCourseReview))
	forumLoginApi.PATCH("course-reviews/:reviewId", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitReviewWrite), UpUriJsonReq(forum.UpdateCourseReview))
	forumLoginApi.DELETE("course-reviews/:reviewId", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitReviewWrite), UpUriReq(forum.DeleteCourseReview))
	forumLoginApi.PUT("course-reviews/:reviewId/helpful", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitReviewHelpful), UpUriReq(forum.MarkReviewHelpful))
	forumLoginApi.DELETE("course-reviews/:reviewId/helpful", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitReviewHelpful), UpUriReq(forum.UnmarkReviewHelpful))
	forumLoginApi.PUT("course-reviews/:reviewId/dislike", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitReviewDislike), UpUriReq(forum.MarkReviewDislike))
	forumLoginApi.DELETE("course-reviews/:reviewId/dislike", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitReviewDislike), UpUriReq(forum.UnmarkReviewDislike))
	forumLoginApi.POST("course-reviews/:reviewId/reports", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitReviewReport), UpUriJsonReq(forum.ReportCourseReview))
	// 课程收藏：登录 + 可写账号 + 独立限流（对齐 topics/bookmark 的 action 1/2 幂等）。
	forumLoginApi.POST("courses/bookmark", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitCourseBookmark), UpButterReq(forum.BookmarkCourse))
	// 课评审核：独立 CourseManager 权限；身份揭示仅 Admin（控制器内二次校验）。
	// 审核操作挂 course.review.moderate 限流（60s per-IP 60 / per-User 30，issue #176 B4）。
	// 权限校验前置到 RateLimit 之前：未授权请求直接 403，不消耗共享 per-IP 配额
	// （否则任意登录用户可耗尽同 IP 审核员的限流池，DoS 审核功能，security review F1）。
	forumLoginApi.POST("moderation/course-review-status", middleware.CheckWritableAccount, middleware.CheckPermission(permission.CourseManager), middleware.RateLimit(middleware.RateLimitReviewModerate), UpButterReq(forum.ModerationCourseReviewStatus))
	forumLoginApi.POST("moderation/course-review-reports", middleware.NoUpdateUserActivity, middleware.CheckPermission(permission.CourseManager), middleware.RateLimit(middleware.RateLimitReviewModerate), UpButterReq(forum.ModerationCourseReviewReportList))
	forumLoginApi.POST("moderation/course-review-reveal", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitReviewReveal), UpButterReq(forum.ModerationCourseReviewReveal))
	// 匿名楼层作者揭示（issue #524）：仅 Admin（控制器内 IsAdmin 校验），
	// 理由必填并写 opt_record 审计；独立 post.reveal 限流。
	forumLoginApi.POST("moderation/post-reveal", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitPostReveal), UpButterReq(forum.ModerationPostReveal))
	// 课评管理：课程/评价 CRUD + 统计重建（CourseManager 权限，控制器内校验）。
	forumLoginApi.POST("moderation/course-list", middleware.NoUpdateUserActivity, UpButterReq(forum.AdminCourseList))
	forumLoginApi.POST("moderation/course-create", middleware.CheckWritableAccount, UpButterReq(forum.AdminCourseCreate))
	forumLoginApi.POST("moderation/course-update", middleware.CheckWritableAccount, UpButterReq(forum.AdminCourseUpdate))
	forumLoginApi.POST("moderation/course-delete", middleware.CheckWritableAccount, UpButterReq(forum.AdminCourseDelete))
	forumLoginApi.POST("moderation/course-review-list", middleware.NoUpdateUserActivity, UpButterReq(forum.AdminReviewList))
	forumLoginApi.POST("moderation/course-review-edit", middleware.CheckWritableAccount, UpButterReq(forum.AdminReviewUpdate))
	forumLoginApi.POST("moderation/course-review-delete", middleware.CheckWritableAccount, UpButterReq(forum.AdminReviewDelete))
	forumLoginApi.POST("moderation/course-stats-rebuild", middleware.CheckWritableAccount, UpButterReq(forum.AdminCourseStatsRebuild))
	forumLoginApi.POST("moderation/course-relation-list", middleware.NoUpdateUserActivity, UpButterReq(forum.AdminCourseRelationList))
	forumLoginApi.POST("moderation/course-relation-approve", middleware.CheckWritableAccount, UpButterReq(forum.AdminCourseRelationApprove))
	forumLoginApi.POST("moderation/course-relation-ignore", middleware.CheckWritableAccount, UpButterReq(forum.AdminCourseRelationIgnore))
	forumLoginApi.POST("moderation/course-relation-create", middleware.CheckWritableAccount, UpButterReq(forum.AdminCourseRelationCreate))
	forumLoginApi.POST("moderation/course-relation-reset", middleware.CheckWritableAccount, UpButterReq(forum.AdminCourseRelationReset))
	forumLoginApi.POST("moderation/course-merge", middleware.CheckWritableAccount, UpButterReq(forum.AdminCourseMerge))
	forumLoginApi.POST("moderation/course-merge-undo", middleware.CheckWritableAccount, UpButterReq(forum.AdminCourseMergeUndo))
	forumLoginApi.POST("moderation/topic-status", middleware.CheckWritableAccount, UpButterReq(forum.UpdateModerationTopicStatus))
	forumLoginApi.POST("moderation/post-status", middleware.CheckWritableAccount, UpButterReq(forum.UpdateModerationPostStatus))
	forumLoginApi.POST("moderation/reports", middleware.NoUpdateUserActivity, UpButterReq(forum.ModerationReportList))
	forumLoginApi.POST("moderation/report-status", middleware.CheckWritableAccount, UpButterReq(forum.UpdateModerationReportStatus))
	forumLoginApi.POST("moderation/logs", middleware.NoUpdateUserActivity, UpButterReq(forum.ModerationLogList))
	forumLoginApi.POST("moderation/view-deleted-content", middleware.CheckWritableAccount, UpButterReq(forum.ViewDeletedContent))
	forumLoginApi.POST("content/appeals", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedJsonReq(8192, api.SubmitContentAppeal))
	forumLoginApi.GET("content/appeals", middleware.NoUpdateUserActivity, UpQueryReq(api.ContentAppeals))
	forumLoginApi.POST("moderation/appeals", middleware.NoUpdateUserActivity, UpLimitedJsonReq(8192, api.ModerationAppeals))
	forumLoginApi.POST("moderation/appeal-action", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedJsonReq(8192, api.ModerationAppealAction))
	forumLoginApi.POST("moderation/review-queue", middleware.NoUpdateUserActivity, UpButterReq(api.ModerationReviewQueue))
	forumLoginApi.POST("moderation/review-action", middleware.CheckWritableAccount, UpButterReq(api.ModerationReviewAction))
	// 通知卡片快捷审批确认页（issue #1049）：token 只防篡改，权限按当前会话复核。
	forumLoginApi.POST("moderation/approval-action/preview", middleware.NoUpdateUserActivity, UpButterReq(api.ModerationApprovalActionPreview))
	forumLoginApi.POST("moderation/approval-action/execute", middleware.CheckWritableAccount, UpButterReq(api.ModerationApprovalActionExecute))

	chatApi := forumApi.Group("chat", middleware.CSRFProtection, middleware.JWTAuthCheck)

	// Agent public API: opaque bearer-token authentication only. Writes reuse
	// the human topic/post rate limits keyed by IP and bot userId.
	// AI-native course selection skill API: public read-only compact endpoints
	// reusing pkservice and courseservice to minimize agent token consumption.
	skillsApi := baseApi.Group("v1/skills/course-selection")
	skillsApi.GET("meta", middleware.RateLimit(middleware.RateLimitCourseCatalog), api.CourseSelectionSkillMeta)
	skillsApi.GET("majors", middleware.RateLimit(middleware.RateLimitCourseCatalog), api.CourseSelectionSkillMajors)
	skillsApi.GET("plan", middleware.RateLimit(middleware.RateLimitCourseCatalog), api.CourseSelectionSkillPlan)
	skillsApi.GET("electives", middleware.RateLimit(middleware.RateLimitCourseCatalog), api.CourseSelectionSkillElectives)
	skillsApi.GET("reviews", middleware.RateLimit(middleware.RateLimitCourseCatalog), api.CourseSelectionSkillReviews)

	agentApi := baseApi.Group("v1/agent", middleware.AgentAuth)
	agentApi.GET("me", UpButterReq(api.AgentMe))
	agentApi.GET("events", middleware.RateLimit(middleware.RateLimitInteract), UpQueryReq(api.AgentEvents))
	agentApi.GET("events/:eventId", middleware.RateLimit(middleware.RateLimitInteract), UpUriQueryReq(api.AgentEvent))
	agentApi.POST("events/ack", middleware.RateLimit(middleware.RateLimitInteract), UpLimitedJsonReq(16384, api.AgentAckEvents))
	agentApi.GET("topics", UpQueryReq(api.AgentTopicList))
	agentApi.POST("topics", middleware.RateLimit(middleware.RateLimitTopicWrite), UpLimitedJsonReq(maxContentWriteBodyBytes, api.AgentWriteTopic))
	agentApi.GET("topics/:topicId/posts", UpUriQueryReq(api.AgentPostList))
	agentApi.POST("topics/:topicId/posts", middleware.RateLimit(middleware.RateLimitPostCreate), UpUriLimitedJsonReq(maxContentWriteBodyBytes, api.AgentCreatePost))
	agentApi.GET("search", UpQueryReq(forum.SearchJSON))
	chatApi.POST("send", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitMessageSend), UpButterReq(api.SendMessage))
	chatApi.POST("forward", middleware.CheckWritableAccount, middleware.RateLimitChatForward(), UpLimitedJsonReq(8192, api.ForwardMessages))
	chatApi.POST("messages", UpButterReq(api.GetMessages))
	chatApi.POST("mark-read", middleware.CheckWritableAccountAllowPendingActivation, UpButterReq(api.MarkChatRead))
	chatApi.POST("mark-visible", middleware.CheckWritableAccountAllowPendingActivation, UpButterReq(api.MarkChatVisibleRead))
	chatApi.POST("message-read-states", UpButterReq(api.GetChatMessageReadStates))

	adminApi := baseApi.Group("admin", middleware.CSRFProtection, middleware.JWTAuthCheck, middleware.CheckWritableAccount)
	registerInboxMailAdminRoutes(adminApi)

	adminApi.GET("decorations", middleware.CheckPermission(permission.SiteManager), UpButterReq(api.DecorationList))
	adminApi.POST("decoration-save", middleware.CheckPermission(permission.SiteManager), UpLimitedJsonReq(4096, api.SaveDecoration))
	adminApi.POST("badge-asset", middleware.CheckPermission(permission.SiteManager), api.UploadBadgeAsset)
	adminApi.POST("decoration-asset", middleware.CheckPermission(permission.SiteManager), api.UploadDecorationAsset)
	adminApi.GET("user-decorations", middleware.CheckPermission(permission.UserManager), UpQueryReq(api.UserDecorations))
	adminApi.POST("decoration-grant", middleware.CheckPermission(permission.UserManager), UpLimitedJsonReq(4096, api.GrantDecoration))
	adminApi.POST("decoration-revoke", middleware.CheckPermission(permission.UserManager), UpLimitedJsonReq(4096, api.RevokeDecoration))

	adminApi.GET("feed/summary", middleware.CheckPermission(permission.Admin), UpButterReq(api.FeedSummary))
	anonymousAdmin := adminApi.Group("anonymous-identities", middleware.AnonymousPrivateResponse, middleware.NoUpdateUserActivity, middleware.CheckPermission(permission.UserManager), middleware.CheckPermission(permission.RevealAnonymousIdentity))
	anonymousAdmin.POST("list", UpButterReq(api.AdminAnonymousList))
	anonymousAdmin.POST("govern", UpButterReq(api.AdminAnonymousGovern))
	adminApi.POST("traffic-overview", middleware.CheckPermission(permission.Admin), UpButterReq(api.GetTrafficOverview))
	// 内容贡献统计（issue #1145）：只读内容表的板块/用户维度统计，与推荐遥测无关。
	registerAdminStatsRoutes(adminApi)

	adminApi.
		Group("", middleware.CheckPermission(permission.UserManager)).
		POST("user-list", UpButterReq(api.UserList)).
		POST("user-edit", UpButterReq(api.EditUser)).
		POST("user-badge-options", UpButterReq(api.UserBadgeOptions)).
		POST("save-user-badges", UpButterReq(api.SaveUserBadges)).
		GET("get-all-role-item", UpButterReq(api.GetAllRoleItem))

	adminApi.Group("", middleware.CheckPermission(permission.TopicsManager)).
		POST("topics/list", UpButterReq(api.TopicsList)).
		POST("topics/source", UpButterReq(api.TopicSource)).
		POST("topics/edit", UpButterReq(api.EditTopic)).
		POST("topics/delete", UpButterReq(api.DeleteTopic)).
		POST("topics/restore", UpButterReq(api.RestoreTopic)).
		POST("posts/delete", UpButterReq(api.DeletePostAsModerator)).
		POST("topics/pin-edit", UpButterReq(api.EditTopicPin)).
		POST("topics/categories-edit", UpButterReq(api.EditTopicCategories)).
		POST("category-list", UpButterReq(api.GetCategoryList)).
		POST("category-save", UpButterReq(api.SaveCategory)).
		POST("category-delete", UpButterReq(api.DeleteCategory)).
		POST("global-moderator-list", UpButterReq(api.GetGlobalModeratorList)).
		POST("global-moderator-add", UpButterReq(api.AddGlobalModerator)).
		POST("global-moderator-delete", UpButterReq(api.DeleteGlobalModerator)).
		POST("category-moderator-add", UpButterReq(api.AddCategoryModerator)).
		POST("category-moderator-delete", UpButterReq(api.DeleteCategoryModerator))

	adminApi.Group("", middleware.CheckPermission(permission.RoleManager)).
		POST("get-permission-list", UpButterReq(api.GetPermissionList)).
		POST("role-list", UpButterReq(api.RoleList)).
		POST("role-save", UpButterReq(api.RoleSave)).
		POST("role-delete", UpButterReq(api.RoleDel))

	adminApi.Group("", middleware.CheckPermission(permission.Admin)).
		POST("opt-record-page", UpButterReq(api.OptRecordPage)).
		POST("agent-create", UpButterReq(api.AgentCreate)).
		GET("agent-comment-policy", UpButterReq(api.GetAgentCommentPolicy)).
		POST("save-agent-comment-policy", UpButterReq(api.SaveAgentCommentPolicy)).
		POST("set-agent-comment-topic-policy", UpButterReq(api.SetAgentCommentTopicPolicy))

	// Agent handlers validate creator ownership or station administrator status.
	adminApi.Group("").
		POST("agent-list", UpButterReq(api.AgentList)).
		POST("agent-update", UpButterReq(api.AgentUpdate)).
		POST("agent-rotate-token", UpButterReq(api.AgentRotateToken)).
		POST("agent-disable", UpButterReq(api.AgentDisable)).
		POST("agent-webhook-config", UpLimitedJsonReq(4096, api.AgentWebhookConfigure)).
		POST("agent-webhook-rotate-secret", middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AgentWebhookRotateSecret)).
		POST("agent-webhook-test", middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AgentWebhookTest)).
		POST("agent-webhook-deliveries", UpButterReq(api.AgentWebhookDeliveries)).
		POST("agent-webhook-redeliver", middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AgentWebhookRedeliver)).
		POST("agent-interaction-intents", UpButterReq(api.AgentInteractionIntents)).
		POST("agent-interaction-replay", middleware.RateLimit(middleware.RateLimitInteract), UpButterReq(api.AgentInteractionReplay)).
		POST("agents/content-source", UpButterReq(api.AgentContentSource)).
		POST("agents/edit-topic", middleware.RateLimit(middleware.RateLimitTopicWrite), UpLimitedButterReq(maxContentWriteBodyBytes, api.AgentEditTopic)).
		POST("agents/edit-post", middleware.RateLimit(middleware.RateLimitPostUpdate), UpLimitedButterReq(maxContentWriteBodyBytes, api.AgentEditPost))

	adminApi.Group("", middleware.CheckPermission(permission.PageManager)).
		GET("friend-links", UpButterReq(api.GetFriendLinks)).
		POST("save-friend-links", UpButterReq(api.SaveFriendLinks)).
		GET("sponsors", UpButterReq(api.GetSponsors)).
		POST("save-sponsors", UpButterReq(api.SaveSponsors)).
		GET("announcement", UpButterReq(api.GetAnnouncement)).
		POST("save-announcement", UpButterReq(api.SaveAnnouncement)).
		GET("wiki/tree", UpButterReq(api.WikiAdminTree)).
		GET("wiki/sync/status", UpButterReq(api.WikiSyncStatus)).
		POST("wiki/sync", UpButterReq(api.WikiSyncRun)).
		GET("wiki/sync/runs", UpButterReq(api.WikiSyncRuns)).
		GET("wiki/sync/webhook-secret", UpButterReq(api.GetWikiWebhookSecret)).
		POST("wiki/sync/webhook-secret", UpJsonReq(api.SaveWikiWebhookSecret)).
		GET("wiki/sync/cdn", UpButterReq(api.GetWikiAssetCDN)).
		POST("wiki/sync/cdn", UpJsonReq(api.SaveWikiAssetCDN))

	adminApi.Group("", middleware.CheckPermission(permission.SiteManager)).
		GET("search/indexes", UpButterReq(api.GetSearchMaintenance)).
		POST("search/maintenance", UpButterReq(api.CreateSearchMaintenance)).
		GET("server-version", UpButterReq(api.ServerVersion)).
		GET("site-settings", UpButterReq(api.GetSiteSettings)).
		POST("save-site-settings", UpButterReq(api.SaveSiteSettings)).
		GET("site-chrome", UpButterReq(api.GetSiteChrome)).
		POST("save-site-chrome", UpButterReq(api.SaveSiteChrome)).
		GET("site-theme", UpButterReq(api.GetSiteTheme)).
		POST("save-site-theme", UpButterReq(api.SaveSiteTheme)).
		POST("publish-site-theme", UpButterReq(api.PublishSiteTheme)).
		GET("mail-settings", UpButterReq(api.GetMailSettings)).
		POST("save-mail-settings", UpButterReq(api.SaveMailSettings)).
		POST("test-mail-connection", UpButterReq(api.TestMailConnection)).
		GET("security-settings", UpButterReq(api.GetSecuritySettings)).
		POST("save-security-settings", UpButterReq(api.SaveSecuritySettings)).
		GET("posting-settings", UpButterReq(api.GetPostingSettings)).
		POST("save-posting-settings", UpButterReq(api.SavePostingSettings)).
		GET("rate-limit-settings", UpButterReq(api.GetRateLimitSettings)).
		POST("save-rate-limit-settings", UpButterReq(api.SaveRateLimitSettings)).
		GET("storage-settings", UpButterReq(api.GetStorageSettings)).
		POST("save-storage-settings", UpButterReq(api.SaveStorageSettings)).
		POST("test-storage-connection", UpButterReq(api.TestStorageConnection)).
		POST("storage-migrate-task", UpButterReq(api.CreateStorageMigrateTask)).
		GET("storage-migrate-tasks", UpButterReq(api.GetStorageMigrateTasks)).
		GET("http-notify-settings", UpButterReq(api.GetHttpNotifySettings)).
		POST("save-http-notify-settings", UpButterReq(api.SaveHttpNotifySettings)).
		POST("test-http-notify-endpoint", UpButterReq(api.TestHttpNotifyEndpoint)).
		GET("badges", UpButterReq(api.BadgeList)).
		GET("mcp-settings", UpButterReq(api.GetMCPSettings)).
		POST("save-mcp-settings", UpButterReq(api.SaveMCPSettings)).
		GET("campus/calendar-rules", api.CampusCalendarRules).
		POST("campus/calendar-rules", api.SaveCampusCalendarRules).
		POST("campus/calendar-rules/parse", api.ParseCampusCalendarRules).
		GET("schedule-settings", UpButterReq(api.GetScheduleSettings)).
		POST("save-schedule-settings", UpButterReq(api.SaveScheduleSettings)).
		GET("onesystem-settings", UpButterReq(api.GetOnesystemSettings)).
		POST("save-onesystem-settings", UpButterReq(api.SaveOnesystemSettings)).
		// 排课数据同步（issue #248 自愈入口）：触发同步 + 查询各学期状态。
		POST("pk/sync-calendar", UpButterReq(api.SyncPkCalendar)).
		POST("pk/materialize-calendar", UpButterReq(api.MaterializePkCalendar)).
		GET("pk/sync-status", UpButterReq(api.PkSyncStatus)).
		// 排课数据定时同步配置（issue #569）：读取/保存 cron 定时任务设置。
		GET("pk/sync-schedule-settings", UpButterReq(api.GetPkSyncScheduleSettings)).
		POST("pk/sync-schedule-settings", UpButterReq(api.SavePkSyncScheduleSettings)).
		POST("pk/validate-credential", UpButterReq(api.ValidatePkCredential)).
		GET("ai-summary-settings", UpButterReq(api.GetAiSummarySettings)).
		POST("save-ai-summary-settings", UpButterReq(api.SaveAiSummarySettings)).
		POST("ai-summary-models", UpButterReq(api.ListAiSummaryModels)).
		GET("ai-moderation-settings", UpButterReq(api.GetAiModerationSettings)).
		POST("save-ai-moderation-settings", UpButterReq(api.SaveAiModerationSettings)).
		POST("ai-moderation/decisions", UpButterReq(api.ListAiModerationDecisions)).
		POST("ai-moderation/decisions/label", UpButterReq(api.LabelAiModerationDecision)).
		POST("ai-moderation/replay", UpButterReq(api.ReplayAiModerationDecisions)).
		POST("ai-moderation/test", UpButterReq(api.TestAiModerationConnection)).
		POST("badge-save", UpButterReq(api.SaveBadge)).
		POST("badge-delete", UpButterReq(api.DeleteBadge)).
		GET("stickers", UpButterReq(api.StickerList)).
		POST("sticker-save", UpButterReq(api.SaveSticker)).
		POST("sticker-delete", UpButterReq(api.DeleteSticker)).
		POST("sticker-import", api.ImportStickerPack).
		GET("sticker-packs", UpButterReq(api.AdminStickerPacks)).
		POST("sticker-pack-save", UpButterReq(api.AdminStickerPackSave)).
		POST("sticker-pack-delete", UpButterReq(api.AdminStickerPackDelete)).
		POST("sticker-batch", UpButterReq(api.AdminStickerBatch)).
		GET("sticker-market", UpQueryReq(api.AdminStickerMarket)).
		POST("sticker-market-sync", UpButterReq(api.AdminStickerMarketSync)).
		GET("sticker-market-pack", UpQueryReq(api.AdminStickerMarketPack)).
		GET("sticker-market-cover", api.AdminStickerMarketCover).
		POST("sticker-market-import", UpButterReq(api.AdminStickerMarketImport)).
		POST("sticker-market-pack-save", UpButterReq(api.AdminStickerMarketPackSave)).
		POST("sticker-market-item-save", UpButterReq(api.AdminStickerMarketItemSave)).
		POST("sticker-market-pack-create", UpButterReq(api.AdminStickerMarketPackCreate)).
		POST("sticker-market-upload", api.AdminStickerMarketUpload).
		GET("terms-of-service", UpButterReq(api.GetTermsOfService)).
		POST("save-terms-of-service", UpButterReq(api.SaveTermsOfService)).
		GET("privacy-policy", UpButterReq(api.GetPrivacyPolicy)).
		POST("save-privacy-policy", UpButterReq(api.SavePrivacyPolicy)).
		POST("file-resources", UpButterReq(api.FileResourcePage)).
		POST("img-upload", api.SaveAdminImgByGinContext).
		POST("data/export", UpButterReq(api.CreateExportTask)).
		GET("data/export/tasks", UpButterReq(api.ListExportTasks)).
		GET("data/export/download/:taskId", api.DownloadExportTask).
		POST("data/import", api.ImportData).
		GET("data/import/tasks", UpButterReq(api.ListImportTasks)).
		POST("data/import/tasks/:taskId/replay", UpUriReq(api.ReplayImportTask)).
		POST("review-queue", UpButterReq(api.ReviewQueue)).
		POST("review-action", UpButterReq(api.ReviewAction))

}

func passkeyBodyLimit(maxBytes int64) gin.HandlerFunc {
	return func(c *gin.Context) {
		if c.Request.ContentLength > maxBytes {
			c.JSON(http.StatusBadRequest, component.FailDataCode(component.MessageRequestParseFailed, nil))
			c.Abort()
			return
		}
		c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, maxBytes)
		c.Next()
	}
}

func fileServer(ginApp *gin.Engine) {
	r := ginApp.Group("file", middleware.CSRFProtection)
	r.POST("/img-upload", middleware.JWTAuthCheck, middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitUpload), api.SaveImgByGinContext)
	r.POST("/img-upload/init", middleware.JWTAuthCheck, middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitUpload), api.InitDirectImageUpload)
	r.POST("/img-upload/complete", middleware.JWTAuthCheck, middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitUpload), api.CompleteDirectImageUpload)
	r.POST("/img-upload/abort", middleware.JWTAuthCheck, middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitUpload), api.AbortDirectImageUpload)
	r.GET("/img/*filename", api.GetFileByFileName)
}

// Shared with HTTP contract tests so permission and aggregate-query budgets stay
// on the production registration path. Authorization precedes budget charging.
func registerAdminStatsRoutes(adminAPI *gin.RouterGroup) {
	stats := adminAPI.Group("/stats", middleware.CheckPermission(permission.Admin), middleware.RateLimit(middleware.RateLimitAdminStats))
	stats.POST("/category-summary", UpButterReq(api.AdminStatsCategorySummary))
	stats.POST("/category-trend", UpButterReq(api.AdminStatsCategoryTrend))
	stats.POST("/user-ranking", UpButterReq(api.AdminStatsUserRanking))
	stats.POST("/user-detail", UpButterReq(api.AdminStatsUserDetail))
}
