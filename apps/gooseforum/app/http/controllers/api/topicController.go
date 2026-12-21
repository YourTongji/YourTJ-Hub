package api

import (
	"context"
	"errors"
	"log/slog"
	"strings"
	"time"
	"unicode/utf8"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/eventbus"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/markdown2html"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/forum"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/agentWrites"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderationDecision"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postRevisions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicCategoryIndex"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicUserAction"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userFollow"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userStatistics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agentcommentservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agenteventservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agentwriteservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/anonymousidentityservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/contentdeleteservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/eventhandlers"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/feedservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/fileusageservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/llmsservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/moderationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pointservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/postservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/publicationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/searchservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/topicpolicyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/topicunseenservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/userservice"
	"github.com/gin-gonic/gin"
	"github.com/spf13/cast"
	"gorm.io/gorm"
)

func requestContext(c *gin.Context) context.Context {
	if c == nil || c.Request == nil {
		return context.Background()
	}
	return c.Request.Context()
}

func betterRequestContext[T any](req component.BetterRequest[T]) context.Context {
	ctx := req.Context
	if ctx == nil {
		ctx = requestContext(req.GinContext)
	}
	if req.GinContext != nil {
		ctx = feedservice.AttributionContext(ctx, req.UserId, cast.ToUint64(req.GinContext.GetHeader("X-Goose-Feed-Topic")), req.GinContext.GetHeader("X-Goose-Feed-Trace"), cast.ToInt(req.GinContext.GetHeader("X-Goose-Feed-Position")))
	}
	return ctx
}

func detachedRequestContext(c *gin.Context) context.Context {
	return eventbus.DetachedContext(requestContext(c))
}

func detachedJobContext(c *gin.Context) (context.Context, context.CancelFunc) {
	return context.WithCancel(detachedRequestContext(c))
}

// checkContentPolicy 检查内容是否命中敏感词。
// 返回 (pendingReview, word, err)：word 保留为首个命中词；拦截错误的 params
// 同时带完整的 words，供编辑器准确标记所有命中段落。
//   - pendingReview=true：命中且配置为转人工审核，调用方应将 ProcessStatus 置为待审（2）。
//   - err!=nil：命中且配置为直接拦截，调用方应拒绝写入并返回错误。
func checkContentPolicy(userId uint64, content string, subjectType string, subjectId uint64) (bool, string, error) {
	securityConfig := hotdataserve.GetSecuritySettingsConfigCache()
	if len(securityConfig.SensitiveWords) == 0 {
		return false, "", nil
	}
	// 既查 Markdown 原文，也查去掉格式标记后的可见文本。这样整词包裹
	// （**赌博**）和格式插入词中（赌**博**）都不能绕过内容策略。
	visibleContent := markdown2html.ExtractVisibleText(content)
	words := moderationservice.FindSensitiveWordsInTextsWithConfig(
		[]string{content, visibleContent}, securityConfig,
	)
	hit := len(words) > 0
	if !hit {
		return false, "", nil
	}
	word := words[0]
	excerpt := content
	if len(excerpt) > 100 {
		excerpt = excerpt[:100]
	}
	if securityConfig.SensitiveAction == "review" {
		moderationservice.SensitiveContentReview(userId, subjectType, subjectId, word, excerpt)
		return true, word, nil
	}
	moderationservice.SensitiveContentBlocked(userId, subjectType, subjectId, word, excerpt)
	return false, word, component.NewMessageError(
		component.MessageContentSensitiveBlocked,
		"内容包含敏感词，已被拦截",
		component.MessageParams{"word": word, "words": words},
	)
}

// truncateExcerpt 截断内容为审核日志摘要。
func truncateExcerpt(content string) string {
	if len(content) <= 100 {
		return content
	}
	return content[:100]
}

func GetSiteStatistics() component.Response {
	return component.SuccessResponse(hotdataserve.GetSiteStatisticsData())
}

// Markdown 源文本护栏（issue #890 review）：可见文字是面向用户的长度口径，
// 链接目标、图片、表格与贴纸等语法不受可见长度约束；只看可见文字会让
// maxPostLength 变成「可存档无限 Markdown」的邀请（例如 200 KB 链接目标配
// 5 个可见字）。因此源文本码点数还不得超过 maxPostLength 的
// maxPostSourceRatio 倍；同时保留下限，避免 maxPostLength 配得很小时连一条
// 正常的长链接都发不出去。标题是纯文本，仍按自身上限计数。
const (
	maxPostSourceRatio = 4
	minPostSourceLimit = 4096
)

// postSourceLimit 返回正文/回复 Markdown 源文本的码点数护栏。
func postSourceLimit(maxPostLength int) int {
	if limit := maxPostLength * maxPostSourceRatio; limit > minPostSourceLimit {
		return limit
	}
	return minPostSourceLimit
}

type WriteTopicReq struct {
	AgentRepliesDisabled bool     `json:"agentRepliesDisabled"`
	Identity             string   `json:"identity,omitempty"`
	TopicId              uint64   `json:"topicId"`
	Content              string   `json:"content" validate:"required"`
	Title                string   `json:"title"` // 瞬间（contentType=2）可留空，其余类型由 writeTopic 强制非空
	CategoryId           []uint64 `json:"categoryId" validate:"min=1,max=3"`
	TopicStatus          int8     `json:"topicStatus" validate:"oneof=0 1"`
	Website              string   `json:"website,omitempty"` // 蜜罐字段，正常用户不可见
	CaptchaId            string   `json:"captchaId,omitempty"`
	CaptchaCode          string   `json:"captchaCode,omitempty"`
	ContentType          int8     `json:"contentType" validate:"oneof=0 1 2 3"` // 内容类型：0=默认, 1=提问, 2=想法, 3=文章
	Images               []string `json:"images,omitempty"`
	QuoteTopicId         uint64   `json:"quoteTopicId,omitempty"`
}

func isPublicForumTopicForQuoteOrRepost(topic *topics.Entity) bool {
	if topic == nil || topic.Id == 0 || topic.TopicType != topics.TopicTypeForum {
		return false
	}
	if topic.Status != 1 || topic.ProcessStatus != topics.ProcessStatusNormal || topic.VisibilityStatus != topics.VisibilityActive || topic.DeletedAt.Valid {
		return false
	}
	if topic.FirstPostId == 0 {
		return false
	}
	firstPost := posts.Get(topic.FirstPostId)
	return firstPost.Id > 0 &&
		firstPost.TopicId == topic.Id &&
		firstPost.ProcessStatus == posts.ProcessStatusNormal &&
		firstPost.VisibilityStatus == posts.VisibilityActive &&
		!firstPost.DeletedAt.Valid
}

// WriteTopic creates or updates a topic and its first post.
func WriteTopic(req component.BetterRequest[WriteTopicReq]) component.Response {
	if req.Params.Identity == "persona" {
		req.GinContext.Set(middleware.SkipUpdateUserActivity, true)
	}
	if req.Params.Identity != "" && req.Params.Identity != "member" && req.Params.Identity != "persona" {
		return component.FailResponseCode(component.MessagePermissionDenied, nil)
	}
	return writeTopic(req, false)
}

// writeTopic is the shared topic write core. The agent flag skips
// browser-only guards (honeypot, captcha, new-user cooldown); every other
// rule and side effect behaves identically for human and Agent writers.
func writeTopic(req component.BetterRequest[WriteTopicReq], agent bool) component.Response {
	return writeTopicWithMaintenance(req, agent, nil)
}

func writeTopicWithMaintenance(req component.BetterRequest[WriteTopicReq], agent bool, maintenance *botContentMaintenance) component.Response {
	// 获取发布设置
	postingConfig := hotdataserve.GetPostingSettingsConfigCache()

	// 瞬间（thought）允许无标题：空白标题规范化为空串，不从正文自动提取。
	// 非瞬间类型必须携带标题；该检查必须排在验证码/蜜罐/权限之前，与原先
	// bind-time validate:"required" 的语义一致——无效请求不消耗验证码等一次性凭据。
	if req.Params.ContentType == posts.ContentTypeThought && strings.TrimSpace(req.Params.Title) == "" {
		req.Params.Title = ""
	}
	if req.Params.Title == "" && req.Params.ContentType != posts.ContentTypeThought {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}

	userEntity, err := req.GetUser()
	if err != nil || userEntity.Id == 0 {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}
	// 蜜罐字段：填了即机器，静默拒绝。Agent 请求不携带该字段。
	if !agent && strings.TrimSpace(req.Params.Website) != "" {
		slog.Warn("honeypot_hit", "action", "topic.write", "ip", clientIPOf(req.GinContext), "userId", req.UserId)
		return component.SuccessResponse(true)
	}

	// 新用户高频发帖触发验证码（浏览器专用，Agent 跳过）
	if !agent && maintenance == nil {
		rateLimitConfig := hotdataserve.GetRateLimitConfigCache()
		if newUserCaptchaRequired(userEntity.CreatedAt, req.UserId, "topic.write", rateLimitConfig.NewUserCaptchaAfterPosts, rateLimitConfig.NewUserCaptchaDays) {
			if ok, needCaptcha := checkCaptchaForRequest(req.GinContext, req.Params.CaptchaId, req.Params.CaptchaCode, true, rateLimitConfig.MinSubmitSeconds, "topic.write"); !ok {
				if needCaptcha {
					return component.FailResponseCode(component.MessageCaptchaRequired, component.MessageParams{"action": "topic.write"})
				}
				return component.FailResponseCode(component.MessageAuthCaptchaInvalid, nil)
			}
		}
	}

	// 统一权限检查
	if _, err := component.CheckUserPermission(&userEntity, component.PermissionActionPost); err != nil {
		return component.FailResponseError(err)
	}

	// 图集数量上限：与快捷发布选择器/契约描述一致（服务端单一事实源）。
	// 超限按参数错误拒绝，防止单请求撑爆 image_urls 列与 usage 行。
	// 上限按站内候选计（先于归属过滤的粗筛）：能解析出 /file/img/ 文件名的才算
	// 候选，是否真实存在/是否本人/是否就绪由下面的归属过滤判断；外链这类解析
	// 不出文件名的 URL 既不计入上限也不会落库，计入会让正常正文发不出去
	// （issue #1315）。
	gallery := fileusageservice.GalleryImageURLs(req.Params.Images)
	if len(gallery) > fileusageservice.MaxGalleryImagesPerTopicWrite {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}

	titleLength := utf8.RuneCountInString(req.Params.Title)
	// 空标题仅瞬间合法，跳过最小长度校验；填写了标题的瞬间仍受最小/最大长度约束。
	if titleLength > 0 && titleLength < postingConfig.TextControl.MinTitleLength {
		minLength := postingConfig.TextControl.MinTitleLength
		return component.FailResponseCode(
			component.MessageTopicTitleTooShort,

			component.MessageParams{"minLength": minLength})

	}

	if titleLength > postingConfig.TextControl.MaxTitleLength {
		maxLength := postingConfig.TextControl.MaxTitleLength
		return component.FailResponseCode(
			component.MessageTopicTitleTooLong,

			component.MessageParams{"maxLength": maxLength})

	}

	// 源文本护栏是纯字节扫描，先于 VisibleTextLength 的 goldmark 解析执行：
	// 注定超限的请求体（如 2 MiB 链接目标）零解析成本被拒，也不做无意义的
	// 下限判定。
	maxLength := postingConfig.TextControl.MaxPostLength
	if utf8.RuneCountInString(req.Params.Content) > postSourceLimit(maxLength) {
		return component.FailResponseCode(
			component.MessageTopicContentTooLong,

			component.MessageParams{"maxLength": maxLength})

	}

	// 正文长度按渲染后可见文字统计（issue #890）：Markdown 标记、链接目标、
	// 图片与贴纸 token 不计入，纯图片/纯链接内容不能绕过下限。
	visibleLength := markdown2html.VisibleTextLength(req.Params.Content)
	if visibleLength < postingConfig.TextControl.MinPostLength {
		minLength := postingConfig.TextControl.MinPostLength
		return component.FailResponseCode(
			component.MessageTopicContentTooShort,

			component.MessageParams{"minLength": minLength})

	}

	if visibleLength > maxLength {
		return component.FailResponseCode(
			component.MessageTopicContentTooLong,

			component.MessageParams{"maxLength": maxLength})

	}

	// 检查新用户冷却时间（浏览器专用，Agent 跳过）
	if !agent && maintenance == nil && postingConfig.TextControl.NewUserPostCooldownMinutes > 0 {
		cooldownTime := userEntity.CreatedAt.Add(time.Duration(postingConfig.TextControl.NewUserPostCooldownMinutes) * time.Minute)
		if time.Now().Before(cooldownTime) {
			minutes := postingConfig.TextControl.NewUserPostCooldownMinutes
			availableAt := cooldownTime.Format(time.RFC3339)
			return component.FailResponseCode(
				component.MessageTopicPostCooldown,

				component.MessageParams{"minutes": minutes, "availableAt": availableAt})

		}
	}

	// Committed Agent writes replay before moderation routing and creation quotas.
	if agent {
		cached, lookupErr := agentwriteservice.Lookup(betterRequestContext(req), req.UserId)
		if lookupErr != nil {
			return agentWriteFailure(lookupErr)
		}
		if cached != nil {
			return agentReplayResponse(req.UserId, cached)
		}
	}
	pendingReview := false

	var topic topics.Entity
	var firstPost posts.Entity
	var oldCategoryIds []uint64

	// 未指定或默认内容类型自动规范为文章类型（ContentTypeArticle = 3）
	if req.Params.ContentType == posts.ContentTypeRegular {
		req.Params.ContentType = posts.ContentTypeArticle
	}

	if req.Params.TopicId != 0 {
		topic = topics.Get(req.Params.TopicId)
		// wiki 分站页面由 wiki 修订审核流程管理，禁止经论坛编辑端点直接改写
		// topic 行/首楼，避免绕过 wiki_page_revisions 版本流（review N1）。
		if topic.TopicType == topics.TopicTypeWiki {
			return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
		}
		if topic.UserId != req.UserId {
			return component.FailResponseCode(component.MessageTopicOwnerMismatch, nil)
		}
		// quote_topic_id is immutable after creation; reject attempts to retarget it.
		if req.Params.QuoteTopicId != 0 && req.Params.QuoteTopicId != topic.QuoteTopicId {
			return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
		}
		firstPost = posts.Get(topic.FirstPostId)
		if firstPost.Id == 0 {
			firstPost, _ = posts.GetByTopicPostNoAtOrAfter(topic.Id, 1)
		}
		if firstPost.ContentType == posts.ContentTypeRegular {
			firstPost.ContentType = posts.ContentTypeArticle
		}
		oldCategoryIds = append([]uint64(nil), topic.CategoryIds...)
		// Prevent changing contentType on published topics with replies
		if topic.Id > 0 && req.Params.ContentType != firstPost.ContentType && topic.PostCount > 1 {
			return component.FailResponseCode(component.MessageTopicContentTypeChangeNotAllowed, nil)
		}
	} else {
		// Validate quoted target before consuming daily quota or creating rows.
		if req.Params.QuoteTopicId > 0 {
			quoted := topics.Get(req.Params.QuoteTopicId)
			if !isPublicForumTopicForQuoteOrRepost(&quoted) {
				return component.FailResponseCode(component.MessageTopicNotFound, nil)
			}
			topic.QuoteTopicId = req.Params.QuoteTopicId
		}
		// 每日新主题上限只约束「新建主题」：编辑/回复不受影响（issue #369）。
		// 0（含归一后的负值）= 不限额。
		if postingConfig.TextControl.MaxDailyTopicsPerUser > 0 && topics.CantWriteNew(req.UserId, int64(postingConfig.TextControl.MaxDailyTopicsPerUser)) {
			return component.FailResponseCode(component.MessageTopicDailyLimit, nil)
		}
		topic.UserId = req.UserId
		topic.AgentRepliesDisabled = req.Params.AgentRepliesDisabled
	}
	if req.Params.TopicId == 0 {
		if agent && req.Params.Identity != "" && req.Params.Identity != "member" {
			return component.FailResponseCode(component.MessageCommentAnonymousNotAllowed, nil)
		}
		uid, err := anonymousidentityservice.Default(betterRequestContext(req)).Resolve(req.UserId, req.Params.Identity)
		if err != nil {
			return component.FailResponseCode(component.MessageCode(anonymousidentityservice.ErrorCode(err)), nil)
		}
		topic.PersonaUID = uid
		firstPost.PersonaUID = uid
		firstPost.IsAnonymous = uid != ""
	} else if req.Params.Identity != "" && ((req.Params.Identity == "persona") != (topic.PersonaUID != "")) {
		return component.FailResponseCode(component.MessageCommentAnonymousNotAllowed, nil)
	}
	if topic.PersonaUID != "" {
		req.GinContext.Set(middleware.SkipUpdateUserActivity, true)
	}
	wasPublic := topic.Id != 0 && topic.Status == 1 && topic.ProcessStatus == topics.ProcessStatusNormal && firstPost.ProcessStatus == posts.ProcessStatusNormal
	topic.CategoryIds = req.Params.CategoryId
	topic.Status = req.Params.TopicStatus
	images, err := fileusageservice.ResolveOwnedInlineImages(req.UserId, req.Params.Content, gallery)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	topic.Title = req.Params.Title
	topic.Excerpt = markdown2html.ExtractDescription(req.Params.Content, 200)
	topic.FirstImageURL = markdown2html.ExtractFirstImageURL(req.Params.Content)
	topic.ImageUrls = markdown2html.ExtractImageURLs(req.Params.Content)
	if len(req.Params.Images) > 0 {
		// 显式图集仅接受当前用户自己已上传且就绪的文件：非本人条目在此丢弃，
		// 避免把他人文件登记成 ACTIVE 内容引用（否则删除/隐私清除后文件仍会
		// 因活引用被 GC 跳过并持续公网可读，见 fileusageservice.FilterOwnedImageURLs）。
		topic.ImageUrls = fileusageservice.FilterOwnedImageURLs(req.UserId, gallery)
		if topic.FirstImageURL == "" && len(topic.ImageUrls) > 0 {
			topic.FirstImageURL = topic.ImageUrls[0]
		}
	}
	// The request only chooses a route; all model work runs after the durable save.
	var aiCheck *moderationservice.AIModeration
	if req.Params.TopicStatus == 1 {
		var aiPending bool
		aiCheck, aiPending = applyAIModeration(betterRequestContext(req), moderationservice.AIContentInput{
			AuthorID: req.UserId, SubjectType: moderationDecision.SubjectTopic, SubjectID: req.Params.TopicId,
			Title: req.Params.Title, Content: req.Params.Content, Gallery: topic.ImageUrls,
		})
		pendingReview = aiPending
	}
	if pendingReview {
		topic.ProcessStatus = topics.ProcessStatusPending
	}
	if pendingReview {
		firstPost.TopicId, firstPost.PostNo, firstPost.UserId = topic.Id, 1, req.UserId
		firstPost.Content, firstPost.RenderedHTML = req.Params.Content, postservice.RenderPostHTML(req.Params.Content)
		firstPost.RenderedVersion, firstPost.ContentType = markdown2html.GetPostVersion(), req.Params.ContentType
		if agent {
			var reservation *agentwriteservice.Reservation
			var replay *agentWrites.Entry
			err = publicationservice.SubmitWithHooks(betterRequestContext(req), &topic, &firstPost, func(tx *gorm.DB) error {
				var beginErr error
				reservation, replay, beginErr = agentwriteservice.BeginTx(betterRequestContext(req), tx, req.UserId)
				return beginErr
			}, func(tx *gorm.DB) error {
				return agentwriteservice.FinishTx(betterRequestContext(req), tx, req.UserId, reservation, topic.Id, firstPost.Id)
			})
			if errors.Is(err, agentwriteservice.ErrReplay) {
				return agentReplayResponse(req.UserId, replay)
			}
			if err != nil {
				return agentWriteFailure(err)
			}
		} else if err := submitMaintainedContent(betterRequestContext(req), &topic, &firstPost, maintenance); err != nil {
			if maintenance != nil {
				return botContentFailure(err)
			}
			return component.FailResponseCode(component.MessageOperationFailed, nil)
		}
		hotdataserve.InvalidateTopicListCacheForCategories(append(oldCategoryIds, topic.CategoryIds...)...)
		recordSuccessfulWrite(req.UserId, "topic.write")
		return publishSuccess(topic.Id, true)
	}
	// 覆写首帖正文前保存旧内容/旧状态：存量帖子（无版本快照）首次编辑时
	// 惰性播种 v1 = 旧正文；v1 的状态必须取旧状态，而非本次待审覆写后的
	// Pending（否则此前公开的旧正文会对非版主永久隐藏，review 发现）。
	oldContent := firstPost.Content
	oldProcessStatus := firstPost.ProcessStatus
	topic.ProcessStatus, firstPost.ProcessStatus = topics.ProcessStatusNormal, posts.ProcessStatusNormal
	if topic.Id > 0 {
		if firstPost.Id == 0 {
			return component.FailResponseCode(component.MessageTopicNotFound, nil)
		}
		firstPost.Content = req.Params.Content
		firstPost.RenderedHTML = postservice.RenderPostHTML(req.Params.Content)
		firstPost.RenderedVersion = markdown2html.GetPostVersion()
		firstPost.ContentType = req.Params.ContentType
		if pendingReview {
			firstPost.ProcessStatus = posts.ProcessStatusPending
		}
	}
	// 记录是否为编辑：事务内 topics.CreateTx 会回填 topic.Id，因此提交后分支判断
	// 必须使用此快照（isEdit），不能复用已被回填的 topic.Id。
	isEdit := topic.Id > 0
	// Markdown mention/sticker resolution can query the database. Render before
	// opening the content transaction so SQLite's single connection cannot wait
	// on itself, and PostgreSQL does not hold content locks during rendering.
	renderedContent := firstPost.RenderedHTML
	if !isEdit {
		renderedContent = postservice.RenderPostHTML(req.Params.Content)
	}
	var reservation *agentwriteservice.Reservation
	var replay *agentWrites.Entry
	// 单事务原子提交：话题 + 首帖 + 指针（首/末帖 ID、最后回复时间）+ 分类索引。
	// 任一步失败整体回滚，不留孤立话题/缺首帖/缺分类索引；事件与缓存失效仅在提交后执行。
	err = db.ConnectContext(betterRequestContext(req)).Transaction(func(tx *gorm.DB) error {
		if maintenance != nil {
			if err := maintenance.CheckTx(tx); err != nil {
				return err
			}
		}
		if agent {
			var reserveErr error
			reservation, replay, reserveErr = agentwriteservice.BeginTx(betterRequestContext(req), tx, req.UserId)
			if reserveErr != nil {
				return reserveErr
			}
		}
		if isEdit {
			// 锁序与 UpdatePost 首楼分支保持一致（posts → topics）：先写
			// firstPost 行、再写 topic 派生字段。若这里先锁 topics 再锁
			// posts，与 UpdatePost 的 posts→topics 形成锁环，同一话题双
			// 路径并发编辑时可能死锁（数据库回滚其中一个事务）。
			if err := postservice.LockPersonaContentTx(tx, &firstPost); err != nil {
				return err
			}
			if err := posts.SaveTx(tx, &firstPost); err != nil {
				return err
			}
			if topic.Status != 1 || firstPost.ProcessStatus != posts.ProcessStatusNormal || firstPost.IsAnonymous {
				if err := agenteventservice.WithdrawContentTx(tx, topic.Id, 0); err != nil {
					return err
				}
			}

			// 首楼编辑追加版本历史 + 最后编辑者/时间（与 UpdatePost 同语义）。
			// 存量帖子无版本快照时用旧正文惰性播种 v1（状态取编辑前 oldProcessStatus）。
			if err := postservice.AppendPostRevisionWithOld(tx, &firstPost, maintenanceEditor(req.UserId, maintenance), firstPost.ProcessStatus, oldContent, oldProcessStatus); err != nil {
				return err
			}
			// 只更新话题编辑者可写的字段（标题/分类/上下架/摘要/首图等），
			// 不整行保存事务外读取的 topic——整行 Save 会把并发新建回复
			// 刚写入的 post_count/post_seq/posters/last_post_id/
			// last_posted_at 回写为旧值，导致统计倒退或 post_seq 复写后
			// 新回复撞 post_no 唯一约束（与 UpdatePost 首楼分支同源问题）。
			if err := topics.UpdateTopicEditableTx(tx, &topic); err != nil {
				return err
			}
		} else {
			topic.PostCount = 1
			topic.PostSeq = 1
			topic.Posters = []topics.Poster{{UserID: req.UserId}}
			if topic.PersonaUID != "" {
				topic.Posters = nil
			}
			if err := topics.CreateTx(tx, &topic); err != nil {
				return err
			}
			firstPost = posts.Entity{
				PersonaUID: topic.PersonaUID, IsAnonymous: topic.PersonaUID != "",
				TopicId:         topic.Id,
				PostNo:          1,
				UserId:          req.UserId,
				Content:         req.Params.Content,
				RenderedHTML:    renderedContent,
				RenderedVersion: markdown2html.GetPostVersion(),
				ProcessStatus:   posts.ProcessStatusNormal,
				ContentType:     req.Params.ContentType,
			}
			if pendingReview {
				firstPost.ProcessStatus = posts.ProcessStatusPending
			}
			if err := posts.CreateTx(tx, &firstPost); err != nil {
				return err
			}
			// 新话题播种版本 v1（editor = 作者）。
			if err := postservice.SeedPostRevision(tx, &firstPost); err != nil {
				return err
			}
			topic.FirstPostId = firstPost.Id
			topic.LastPostId = firstPost.Id
			now := time.Now()
			topic.LastPostedAt = &now
			if err := topics.SaveTx(tx, &topic); err != nil {
				return err
			}
		}
		if !agent {
			var plan *agenteventservice.WriteCapturePlan
			if maintenance != nil {
				plan = maintenance.Capture
			}
			if err := agenteventservice.CapturePublicTx(tx, &firstPost, plan); err != nil {
				return err
			}
		}
		if err := topicCategoryIndex.ReplaceTopicCategoriesTx(tx, topic.Id, req.Params.CategoryId); err != nil {
			return err
		}
		if err := fileusageservice.RegisterTopicInlineImagesTx(tx, topic.Id, req.UserId, images,
			topic.ProcessStatus == topics.ProcessStatusPending || topic.Status == 0); err != nil {
			return err
		}
		if err := searchservice.EnqueueTopicSearchTask(tx, topic.Id); err != nil {
			return err
		}
		if topic.QuoteTopicId > 0 {
			isNowPublic := topic.Status == 1 && !pendingReview
			if !wasPublic && isNowPublic {
				if err := topics.IncrementRepostTx(tx, topic.QuoteTopicId); err != nil {
					return err
				}
			} else if wasPublic && !isNowPublic {
				if err := topics.DecrementRepostTx(tx, topic.QuoteTopicId); err != nil {
					return err
				}
			}
		}
		if !wasPublic {
			if err := pointservice.RewardPublicationTx(tx, topic.Id, firstPost.Id); err != nil {
				return err
			}
		}
		if maintenance != nil {
			return maintenance.AuditTx(tx)
		}
		if agent {
			return agentwriteservice.FinishTx(betterRequestContext(req), tx, req.UserId, reservation, topic.Id, firstPost.Id)
		}
		return nil
	})
	if errors.Is(err, agentwriteservice.ErrReplay) {
		return agentReplayResponse(req.UserId, replay)
	}
	if err != nil {
		if maintenance != nil {
			return botContentFailure(err)
		}
		if agent {
			return agentWriteFailure(err)
		}
		slog.Error("topic write transaction failed", "topicId", topic.Id, "isEdit", isEdit, "err", err)
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}

	finishAIModeration(aiCheck, topic.Id)
	categoryIDs := append(append([]uint64(nil), oldCategoryIds...), topic.CategoryIds...)
	if topic.QuoteTopicId > 0 {
		if quoted := topics.Get(topic.QuoteTopicId); quoted.Id > 0 {
			categoryIDs = append(categoryIDs, quoted.CategoryIds...)
		}
	}
	hotdataserve.InvalidateTopicListCacheForCategories(categoryIDs...)
	if isEdit {
		// 编辑分支：无条件重建搜索索引——下架（TopicStatus=0）或转入待审
		// （ProcessStatus=Pending）时 BuildSingleTopicSearchDocument 会把文档
		// 从索引删除，避免非公开内容残留在公共搜索（issue #132）。
		// LLMS 投影缓存同步失效，避免下架内容在 10s 窗口内继续导出。
		llmsservice.ClearCache()
		// 待审（pendingReview）内容未上线，跳过业务事件发布（通知/webhook/统计/积分），
		// 由审核批准路径补发对应事件，避免敏感内容在审核前外泄。
		if topic.Status == 1 && !pendingReview {
			if topic.QuoteTopicId > 0 && !wasPublic {
				eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.TopicQuotePublishedEvent{
					Topic: &topic, FirstPost: &firstPost,
				})
			}
			eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.TopicUpdatedEvent{Topic: &topic, FirstPost: &firstPost})
			eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.PostUpdatedEvent{
				TopicId: topic.Id, PostId: firstPost.Id, PostNo: firstPost.PostNo, UserId: req.UserId,
				OldContent: oldContent, NewContent: firstPost.Content, IsAnonymous: firstPost.IsAnonymous, PersonaUID: firstPost.PersonaUID,
			})
		}
	} else {
		if topic.Status == 1 && !pendingReview && topic.PersonaUID == "" {
			userStatistics.WriteTopic(req.UserId)
		}
		userservice.InvalidateUserPublicProfileCache(req.UserId)
		if topic.Status == 1 && !pendingReview {
			eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.TopicPublishedEvent{Topic: &topic, FirstPost: &firstPost})
		}
		if err := topicunseenservice.MarkVisited(req.UserId, topic.Id, firstPost.Id, time.Now()); err != nil {
			slog.Warn("mark created topic visited failed", "userId", req.UserId, "topicId", topic.Id, "error", err)
		}
	}
	recordSuccessfulWrite(req.UserId, "topic.write")
	return publishSuccess(topic.Id, pendingReview)
}

type TopicStatusReq struct {
	TopicId     uint64 `json:"topicId" validate:"required"`
	TopicStatus int8   `json:"topicStatus" validate:"oneof=0 1"`
}

func UpdateTopicStatus(req component.BetterRequest[TopicStatusReq]) component.Response {
	topic := topics.Get(req.Params.TopicId)
	if topic.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	// wiki 分站页面上下架/发布由 wiki 修订流程管理，禁止经论坛端点操作。
	if topic.TopicType == topics.TopicTypeWiki {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}
	if topic.UserId != req.UserId {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}
	if topic.VisibilityStatus != topics.VisibilityActive {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}
	if req.Params.TopicStatus == 1 && topic.Status == 0 {
		first := posts.Get(topic.FirstPostId)
		input := moderationservice.AIContentInput{AuthorID: req.UserId, SubjectType: moderationDecision.SubjectTopic, SubjectID: topic.Id, Title: topic.Title, Content: first.Content, Gallery: topic.ImageUrls}
		if moderationservice.NeedsSubmissionReview(betterRequestContext(req), input) {
			topic.Status = 1
			if err := publicationservice.Submit(betterRequestContext(req), &topic, &first); err != nil {
				return component.FailResponseCode(component.MessageTopicSaveFailed, nil)
			}
			hotdataserve.InvalidateTopicListCacheForCategories(topic.CategoryIds...)
			return publishSuccess(true, true)
		}
	}
	nextStatus := req.Params.TopicStatus
	if nextStatus == 1 && topic.ProcessStatus != topics.ProcessStatusNormal {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}
	if topic.Status == nextStatus {
		return component.SuccessResponse(true)
	}
	statusChanged := false
	if err := db.ConnectContext(betterRequestContext(req)).Transaction(func(tx *gorm.DB) error {
		var first posts.Entity
		if topic.FirstPostId > 0 {
			var err error
			first, err = posts.GetUnscopedTx(tx, topic.FirstPostId)
			if err != nil {
				return err
			}
		}
		locked, err := topics.GetUnscopedTx(tx, topic.Id)
		if err != nil {
			return err
		}
		if locked.UserId != req.UserId || locked.VisibilityStatus != topics.VisibilityActive || locked.DeletedAt.Valid ||
			(nextStatus == 1 && locked.ProcessStatus != topics.ProcessStatusNormal) {
			return gorm.ErrRecordNotFound
		}
		if locked.Status == nextStatus {
			return nil
		}
		firstPostPublic := first.Id > 0 && first.TopicId == locked.Id &&
			first.ProcessStatus == posts.ProcessStatusNormal && !first.DeletedAt.Valid &&
			first.VisibilityStatus == posts.VisibilityActive
		wasPublic := locked.Status == 1 && locked.ProcessStatus == topics.ProcessStatusNormal && firstPostPublic
		if err := topics.UpdateStatusTx(tx, locked.Id, nextStatus); err != nil {
			return err
		}
		topic = locked
		topic.Status = nextStatus
		statusChanged = true
		if topic.QuoteTopicId > 0 {
			if nextStatus == 1 && firstPostPublic {
				if err := topics.IncrementRepostTx(tx, topic.QuoteTopicId); err != nil {
					return err
				}
			} else if wasPublic {
				if err := topics.DecrementRepostTx(tx, topic.QuoteTopicId); err != nil {
					return err
				}
			}
		}
		if nextStatus == 1 && topic.FirstPostId > 0 {
			p, err := posts.GetCurrentTx(tx, topic.FirstPostId)
			if err != nil {
				return err
			}
			if err := agenteventservice.CapturePublicTx(tx, &p); err != nil {
				return err
			}
		}
		if nextStatus != 1 {
			if err := agenteventservice.WithdrawContentTx(tx, topic.Id, 0); err != nil {
				return err
			}
		}
		if nextStatus == 1 {
			if err := pointservice.RewardPublicationTx(tx, topic.Id, topic.FirstPostId); err != nil {
				return err
			}
		}
		return searchservice.EnqueueTopicSearchTask(tx, topic.Id)
	}); err != nil {
		return component.FailResponseCode(component.MessageTopicSaveFailed, nil)
	}
	if !statusChanged {
		return component.SuccessResponse(true)
	}
	firstPost := posts.Get(topic.FirstPostId)
	statusCategories := append([]uint64(nil), topic.CategoryIds...)
	if topic.QuoteTopicId > 0 {
		if quoted := topics.Get(topic.QuoteTopicId); quoted.Id > 0 {
			statusCategories = append(statusCategories, quoted.CategoryIds...)
		}
	}
	hotdataserve.InvalidateTopicListCacheForCategories(statusCategories...)
	// 无条件重建搜索索引（issue #132）：1→0（取消发布）时
	// BuildSingleTopicSearchDocument 会把文档从索引删除，避免已下架话题
	// 残留在公共搜索；0→1（重新发布）时 upsert 恢复，幂等无害。
	// 不发布 TopicUpdatedEvent：下架属用户隐私操作，不触发 webhook 通知。
	llmsservice.ClearCache()
	if topic.Status == 1 {
		fileusageservice.PromotePendingTopicFiles(topic.Id, firstPost.Id)
		eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.TopicPublishedEvent{Topic: &topic, FirstPost: &firstPost})
	}
	return component.SuccessResponse(true)
}

type CreatePostReq struct {
	Identity      string `json:"identity,omitempty"`
	TopicId       uint64 `json:"topicId"`
	Content       string `json:"content"`
	ReplyToPostId uint64 `json:"replyToPostId"`
	IsAnonymous   bool   `json:"isAnonymous"`       // 匿名发布（仅 wiki 评论区，issue #524）
	Website       string `json:"website,omitempty"` // 蜜罐字段，正常用户不可见
	CaptchaId     string `json:"captchaId,omitempty"`
	CaptchaCode   string `json:"captchaCode,omitempty"`
}

func CreatePost(req component.BetterRequest[CreatePostReq]) component.Response {
	return createPost(req, false)
}

// isInQuestionTopic checks if the topic's first post is a question type
func isInQuestionTopic(topicEntity *topics.Entity) bool {
	if topicEntity.FirstPostId == 0 {
		return false
	}
	firstPost := posts.Get(topicEntity.FirstPostId)
	return firstPost.ContentType == posts.ContentTypeQuestion
}

// isAnswerPost checks if a reply is an answer (reply to the question itself on a question topic)
func isAnswerPost(replyToPostId uint64, topicEntity *topics.Entity) bool {
	return replyToPostId == topicEntity.FirstPostId && isInQuestionTopic(topicEntity)
}

// createPost is the shared post write core. The agent flag skips browser-only
// guards (honeypot, captcha, new-user cooldown); every other rule and side
// effect behaves identically for human and Agent writers.
func createPost(req component.BetterRequest[CreatePostReq], agent bool) component.Response {
	postingConfig := hotdataserve.GetPostingSettingsConfigCache()

	userEntity, err := req.GetUser()
	if err != nil || userEntity.Id == 0 {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}
	// 蜜罐字段：填了即机器，静默拒绝。Agent 请求不携带该字段。
	if !agent && strings.TrimSpace(req.Params.Website) != "" {
		slog.Warn("honeypot_hit", "action", "post.create", "ip", clientIPOf(req.GinContext), "userId", req.UserId)
		return component.SuccessResponse(true)
	}

	// 新用户高频发帖触发验证码（浏览器专用，Agent 跳过）
	if !agent {
		rateLimitConfig := hotdataserve.GetRateLimitConfigCache()
		if newUserCaptchaRequired(userEntity.CreatedAt, req.UserId, "post.create", rateLimitConfig.NewUserCaptchaAfterPosts, rateLimitConfig.NewUserCaptchaDays) {
			if ok, needCaptcha := checkCaptchaForRequest(req.GinContext, req.Params.CaptchaId, req.Params.CaptchaCode, true, rateLimitConfig.MinSubmitSeconds, "post.create"); !ok {
				if needCaptcha {
					return component.FailResponseCode(component.MessageCaptchaRequired, component.MessageParams{"action": "post.create"})
				}
				return component.FailResponseCode(component.MessageAuthCaptchaInvalid, nil)
			}
		}
	}

	// 统一权限检查
	if _, err := component.CheckUserPermission(&userEntity, component.PermissionActionComment); err != nil {
		return component.FailResponseError(err)
	}

	content := strings.TrimSpace(req.Params.Content)
	// 源文本护栏是纯字节扫描，先于 VisibleTextLength 的 goldmark 解析执行：
	// 注定超限的请求体（如 2 MiB 链接目标）零解析成本被拒。
	maxLength := postingConfig.TextControl.MaxPostLength
	if utf8.RuneCountInString(content) > postSourceLimit(maxLength) {
		return component.FailResponseCode(
			component.MessageCommentContentTooLong,

			component.MessageParams{"maxLength": maxLength})

	}

	// 长度按渲染后可见文字统计（issue #890），与正文校验同一口径。
	visibleLength := markdown2html.VisibleTextLength(content)
	if visibleLength < postingConfig.TextControl.MinPostLength {
		minLength := postingConfig.TextControl.MinPostLength
		return component.FailResponseCode(
			component.MessageCommentContentTooShort,

			component.MessageParams{"minLength": minLength})

	}

	if visibleLength > maxLength {
		return component.FailResponseCode(
			component.MessageCommentContentTooLong,

			component.MessageParams{"maxLength": maxLength})

	}

	// 评论也受发帖冷却限制（浏览器专用，Agent 跳过）
	if !agent && postingConfig.TextControl.NewUserPostCooldownMinutes > 0 {
		cooldownTime := userEntity.CreatedAt.Add(time.Duration(postingConfig.TextControl.NewUserPostCooldownMinutes) * time.Minute)
		if time.Now().Before(cooldownTime) {
			minutes := postingConfig.TextControl.NewUserPostCooldownMinutes
			availableAt := cooldownTime.Format(time.RFC3339)
			return component.FailResponseCode(
				component.MessageCommentPostCooldown,

				component.MessageParams{"minutes": minutes, "availableAt": availableAt})

		}
	}

	topicEntity := topics.GetSimple(req.Params.TopicId)
	if topicEntity.Id == 0 || !forum.CanViewTopicSimple(&topicEntity, req.UserId) {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}

	var parentPost posts.Entity
	if req.Params.ReplyToPostId > 0 {
		parentPost = posts.Get(req.Params.ReplyToPostId)
		if parentPost.Id == 0 || parentPost.TopicId != req.Params.TopicId {
			return component.FailResponseCode(component.MessageCommentParentPostMissing, nil)
		}
	}

	// 匿名发布仅限 wiki 页面评论区（topic_type=wiki 的回复，issue #524）：
	// 普通论坛主题不支持匿名，拒绝避免匿名能力越界扩散到论坛正文。
	if req.Params.IsAnonymous &&
		(topicEntity.TopicType != topics.TopicTypeWiki || req.Params.ReplyToPostId == 0) {
		return component.FailResponseCode(component.MessageCommentAnonymousNotAllowed, nil)
	}

	personaUID := ""
	if req.Params.Identity == "persona" {
		req.GinContext.Set(middleware.SkipUpdateUserActivity, true)
	}
	if req.Params.Identity != "" && req.Params.Identity != "member" {
		if agent || topicEntity.TopicType != topics.TopicTypeForum || req.Params.IsAnonymous {
			return component.FailResponseCode(component.MessageCommentAnonymousNotAllowed, nil)
		}
		var resolveErr error
		personaUID, resolveErr = anonymousidentityservice.Default(betterRequestContext(req)).Resolve(req.UserId, req.Params.Identity)
		if resolveErr != nil {
			return component.FailResponseCode(component.MessageCode(anonymousidentityservice.ErrorCode(resolveErr)), nil)
		}
	}
	postEntity := &posts.Entity{
		TopicId:         req.Params.TopicId,
		Content:         content,
		RenderedHTML:    postservice.RenderPostHTML(content),
		RenderedVersion: markdown2html.GetPostVersion(),
		UserId:          req.UserId,
		ReplyToPostId:   req.Params.ReplyToPostId,
		IsAnonymous:     req.Params.IsAnonymous || personaUID != "",
		PersonaUID:      personaUID,
	}

	// Committed replies replay before policy and asynchronous review routing.
	if agent {
		cached, lookupErr := agentwriteservice.Lookup(betterRequestContext(req), req.UserId)
		if lookupErr != nil {
			return agentWriteFailure(lookupErr)
		}
		if cached != nil {
			return agentReplayResponse(req.UserId, cached)
		}
		// 幂等重放先于策略检查：已提交的成功写不受后续策略变更影响；
		// 新写入则在此按全站开关与主题标记拒绝。
		if !agentcommentservice.AllowsAgentComment(topicEntity) {
			return agentWriteFailure(agentcommentservice.ErrAgentCommentDisabled)
		}
	}
	if topicEntity.AgentRepliesDisabled && userEntity.IsBot() {
		return component.FailResponseCode(component.MessageTopicAgentRepliesDisabled, nil)
	}
	pendingReview := false

	var aiCheck *moderationservice.AIModeration
	if !pendingReview {
		var aiPending bool
		aiCheck, aiPending = applyAIModeration(betterRequestContext(req), moderationservice.AIContentInput{
			AuthorID: req.UserId, SubjectType: moderationDecision.SubjectPost, Content: content,
		})
		pendingReview = aiPending
	}
	if pendingReview {
		postEntity.ProcessStatus = posts.ProcessStatusPending
	}
	images, resolveErr := fileusageservice.ResolveOwnedInlineImages(req.UserId, postEntity.Content, nil)
	if resolveErr != nil {
		return component.FailResponseCode(component.MessageCommentCreateFailed, nil)
	}
	registerPublication := func(tx *gorm.DB) error {
		if err := fileusageservice.RegisterPostInlineImagesTx(tx, postEntity.Id, req.UserId, images, pendingReview); err != nil {
			return err
		}
		return pointservice.RewardPublicationTx(tx, postEntity.TopicId, postEntity.Id)
	}

	if agent {
		var reservation *agentwriteservice.Reservation
		var replay *agentWrites.Entry
		before := func(tx *gorm.DB) error {
			var beginErr error
			reservation, replay, beginErr = agentwriteservice.BeginTx(betterRequestContext(req), tx, req.UserId)
			return beginErr
		}
		after := func(tx *gorm.DB) error {
			if !pendingReview {
				if err := registerPublication(tx); err != nil {
					return err
				}
			}
			return agentwriteservice.FinishTx(betterRequestContext(req), tx, req.UserId, reservation, postEntity.TopicId, postEntity.Id)
		}
		if pendingReview {
			err = publicationservice.SubmitWithHooks(betterRequestContext(req), &topicEntity, postEntity, before, after)
		} else {
			err = postservice.CreateTopicPostWithHooks(postEntity, topicEntity, before, after)
		}
		if errors.Is(err, agentwriteservice.ErrReplay) {
			return agentReplayResponse(req.UserId, replay)
		}
	} else if pendingReview {
		err = publicationservice.Submit(betterRequestContext(req), &topicEntity, postEntity)
	} else {
		err = postservice.CreateTopicPostWithHooks(postEntity, topicEntity, nil, registerPublication)
	}
	if err != nil {
		if errors.Is(err, topicpolicyservice.ErrAgentRepliesDisabled) {
			return component.FailResponseCode(component.MessageTopicAgentRepliesDisabled, nil)
		}
		if agent {
			return agentWriteFailure(err)
		}
		return component.FailResponseCode(
			component.MessageCommentCreateFailed,

			component.MessageParams{"error": err.Error()})

	}
	if err := topicunseenservice.MarkVisited(req.UserId, topicEntity.Id, postEntity.Id, time.Now()); err != nil {
		slog.Warn("mark created post visited failed", "userId", req.UserId, "topicId", topicEntity.Id, "postId", postEntity.Id, "error", err)
	}
	if !pendingReview {
		finishAIModeration(aiCheck, postEntity.Id)
	}
	if !pendingReview {
		if !postEntity.IsAnonymous {
			userStatistics.WriteComment(req.UserId)
		}
	}
	userservice.InvalidateUserPublicProfileCache(req.UserId)
	hotdataserve.InvalidateTopicListCacheForCategories(topicEntity.CategoryIds...)

	// 获取父 post 作者 ID
	var parentPostAuthorID uint64
	if req.Params.ReplyToPostId > 0 {
		parentPostAuthorID = parentPost.UserId
	}

	// 待审（pendingReview）内容未上线，跳过事件发布（通知/webhook/统计/积分），
	// 批准后由 ReviewAction 补发对应事件，避免敏感内容在审核前外泄。
	if !pendingReview {
		eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.CommentCreatedEvent{
			TopicId:             topicEntity.Id,
			PostId:              postEntity.Id,
			PostNo:              postEntity.PostNo,
			UserId:              req.UserId,
			Content:             req.Params.Content,
			TopicAuthorId:       topicEntity.UserId,
			ReplyToPostId:       req.Params.ReplyToPostId,
			ReplyToPostAuthorId: parentPostAuthorID,
			IsAnonymous:         postEntity.IsAnonymous, PersonaUID: postEntity.PersonaUID,
		})
	}
	// 发帖计数无条件累加（与 WriteTopic 的 topic.write 一致），
	// 保证待审内容也计入"新用户连续发帖"验证码门槛，避免滥用防护被绕过。
	recordSuccessfulWrite(req.UserId, "post.create")

	// Determine if this is an answer (for question topics)
	isAnswer := isAnswerPost(req.Params.ReplyToPostId, &topicEntity)

	return publishSuccess(map[string]any{
		"id":              postEntity.Id,
		"postNo":          postEntity.PostNo,
		"renderedContent": postEntity.RenderedHTML,
		"isAnswer":        isAnswer,
	}, pendingReview)
}

type DeletePostReq struct {
	PostId   uint64 `json:"postId"`
	Force    bool   `json:"force"`
	Password string `json:"password"`
}

type UpdatePostReq struct {
	PostId  uint64 `json:"postId"`
	Content string `json:"content"`
}

// UpdatePost 编辑帖子内容。首楼（PostNo=1）与回复同权限：作者本人。
// 首楼编辑联动话题摘要/首图（列表卡片与搜索文档派生自首楼）并重建
// 搜索索引；所有内容编辑在同一事务内追加版本历史（post_revisions，
// 用户只读查看）并更新最后编辑者/时间。
func UpdatePost(req component.BetterRequest[UpdatePostReq]) component.Response {
	return updatePostWithMaintenance(req, nil)
}

func updatePostWithMaintenance(req component.BetterRequest[UpdatePostReq], maintenance *botContentMaintenance) component.Response {
	postingConfig := hotdataserve.GetPostingSettingsConfigCache()
	postEntity := posts.Get(req.Params.PostId)
	if postEntity.PersonaUID != "" {
		req.GinContext.Set(middleware.SkipUpdateUserActivity, true)
	}
	if postEntity.Id == 0 {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	if postEntity.UserId != req.UserId {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}
	user, err := req.GetUser()
	if err != nil {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}
	if _, err := component.CheckUserPermission(&user, component.PermissionActionComment); err != nil {
		return component.FailResponseError(err)
	}
	// 话题可见性守卫：与 LikePost/BookmarkPost 一致，禁止在读路径不可见（隐藏/封禁）的话题中编辑回复
	topicEntity := topics.GetSimple(postEntity.TopicId)
	canEditTopic := forum.CanViewTopicSimple(&topicEntity, req.UserId) || (postEntity.PostNo == 1 && topicEntity.UserId == req.UserId)
	if topicEntity.Id == 0 || topicEntity.VisibilityStatus != topics.VisibilityActive || postEntity.VisibilityStatus != posts.VisibilityActive || !canEditTopic {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	// wiki 分站首楼由 wiki_page_revisions 版本流独占（review High：此前
	// UpdatePost 可直改 wiki 首楼，绕过版本流 + 写时敏感词拦截，导致 posts
	// 行与 published_revision_no 指向的修订脱同步，下次 wiki Edit 静默覆盖）。
	// 回复流（post_no>1）不受影响。
	if topicEntity.TopicType == topics.TopicTypeWiki && postEntity.PostNo <= 1 {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}

	content := strings.TrimSpace(req.Params.Content)
	// 源文本护栏是纯字节扫描，先于 VisibleTextLength 的 goldmark 解析执行：
	// 注定超限的请求体（如 2 MiB 链接目标）零解析成本被拒。
	maxLength := postingConfig.TextControl.MaxPostLength
	if utf8.RuneCountInString(content) > postSourceLimit(maxLength) {
		return component.FailResponseCode(
			component.MessageCommentContentTooLong,

			component.MessageParams{"maxLength": maxLength})

	}

	// 长度按渲染后可见文字统计（issue #890），与正文校验同一口径。
	visibleLength := markdown2html.VisibleTextLength(content)
	if visibleLength < postingConfig.TextControl.MinPostLength {
		minLength := postingConfig.TextControl.MinPostLength
		return component.FailResponseCode(
			component.MessageCommentContentTooShort,

			component.MessageParams{"minLength": minLength})

	}

	if visibleLength > maxLength {
		return component.FailResponseCode(
			component.MessageCommentContentTooLong,

			component.MessageParams{"maxLength": maxLength})

	}

	// Sensitive words and AI share the durable submission path.
	pendingReview := false
	// AI 图文审查：首楼编辑按话题审查（与审核队列的话题条目对齐），回复按回复审查。
	var aiCheck *moderationservice.AIModeration
	if !pendingReview && topicEntity.Status == 1 {
		aiInput := moderationservice.AIContentInput{
			AuthorID: req.UserId, SubjectType: moderationDecision.SubjectPost, SubjectID: postEntity.Id, Content: content,
		}
		if postEntity.PostNo == 1 {
			aiInput.SubjectType, aiInput.SubjectID, aiInput.Title, aiInput.Gallery = moderationDecision.SubjectTopic, topicEntity.Id, topicEntity.Title, topicEntity.ImageUrls
		}
		var aiPending bool
		aiCheck, aiPending = applyAIModeration(betterRequestContext(req), aiInput)
		pendingReview = aiPending
	}
	// 覆写正文前捕获旧状态：存量帖子首次编辑惰性播种 v1 时，v1 的状态
	// 必须取编辑前的旧状态，而非被本次待审覆写后的 Pending（否则此前
	// 公开的旧正文会对非版主永久隐藏，post_revisions review 发现）。
	oldProcessStatus := postEntity.ProcessStatus
	if pendingReview {
		postEntity.ProcessStatus = posts.ProcessStatusPending
	}
	// 覆写正文前保存旧内容：存量帖子（无版本快照）首次编辑时惰性播种
	// v1 = 旧正文，避免原始正文永久丢失（已有 v1 的帖子走正常追加）。
	oldContent := postEntity.Content
	postEntity.Content = content
	postEntity.RenderedHTML = postservice.RenderPostHTML(content)
	postEntity.RenderedVersion = markdown2html.GetPostVersion()

	isFirstPost := postEntity.PostNo == 1
	if isFirstPost {
		// 首楼是话题正文：摘要/首图与待审状态随正文联动（与 writeTopic
		// 编辑分支同语义），保证列表卡片、搜索文档与正文一致。
		topicEntity.Excerpt = markdown2html.ExtractDescription(content, 200)
		topicEntity.FirstImageURL = markdown2html.ExtractFirstImageURL(content)
		if postEntity.ContentType == posts.ContentTypeArticle {
			topicEntity.ImageUrls = markdown2html.ExtractImageURLs(content)
		}
		if topicEntity.FirstImageURL == "" && len(topicEntity.ImageUrls) > 0 {
			topicEntity.FirstImageURL = topicEntity.ImageUrls[0]
		}
		if pendingReview {
			topicEntity.ProcessStatus = topics.ProcessStatusPending
		}
	}

	if pendingReview {
		if err := submitMaintainedContent(betterRequestContext(req), &topicEntity, &postEntity, maintenance); err != nil {
			if maintenance != nil {
				return botContentFailure(err)
			}
			return component.FailResponseCode(component.MessagePostUpdateFailed, nil)
		}
		return publishSuccess(map[string]any{"id": postEntity.Id, "postNo": postEntity.PostNo, "content": content, "renderedContent": postEntity.RenderedHTML, "updatedAt": time.Now().Format(time.RFC3339), "lastEditorId": maintenanceEditor(req.UserId, maintenance), "lastEditedAt": postEntity.LastEditedAt.Format(time.RFC3339), "revisionCount": postRevisions.CountByPostIds([]uint64{postEntity.Id})[postEntity.Id]}, true)
	}
	postEntity.ProcessStatus = posts.ProcessStatusNormal
	if isFirstPost {
		topicEntity.ProcessStatus = topics.ProcessStatusNormal
	}

	images, imageErr := fileusageservice.ResolveOwnedInlineImages(req.UserId, postEntity.Content, nil)
	if imageErr != nil {
		return component.FailResponseCode(component.MessagePostUpdateFailed, nil)
	}
	var topicImages []fileusageservice.Usage
	if isFirstPost {
		topicImages, imageErr = fileusageservice.ResolveOwnedInlineImages(req.UserId, postEntity.Content, topicEntity.ImageUrls)
		if imageErr != nil {
			return component.FailResponseCode(component.MessagePostUpdateFailed, nil)
		}
	}
	now := time.Now()
	if err := db.ConnectContext(betterRequestContext(req)).Transaction(func(tx *gorm.DB) error {
		if maintenance != nil {
			if err := maintenance.CheckTx(tx); err != nil {
				return err
			}
		}
		if err := postservice.LockPersonaContentTx(tx, &postEntity); err != nil {
			return err
		}
		if err := posts.SaveTx(tx, &postEntity); err != nil {
			return err
		}
		if postEntity.PostNo > 1 && postEntity.IsSolution {
			if err := posts.SyncTopicSolvedTx(tx, postEntity.TopicId); err != nil {
				return err
			}
		}
		if postEntity.ProcessStatus != posts.ProcessStatusNormal || postEntity.IsAnonymous {
			targetPostID := postEntity.Id
			if isFirstPost {
				targetPostID = 0
			}
			if err := agenteventservice.WithdrawContentTx(tx, postEntity.TopicId, targetPostID); err != nil {
				return err
			}
		}
		// 版本历史与帖子更新同事务：追加失败则整体回滚，不留无版本的编辑。
		if err := postservice.AppendPostRevisionWithOld(tx, &postEntity, maintenanceEditor(req.UserId, maintenance), postEntity.ProcessStatus, oldContent, oldProcessStatus); err != nil {
			return err
		}
		if isFirstPost {
			// 首楼编辑只更新由正文派生的字段，绝不整行保存事务外读取的
			// topicEntity——整行 Save 会把并发回复刚写入的 post_count/
			// post_seq/posters/last_post_id/last_posted_at 回写为旧值，
			// 导致统计倒退或 post_seq 复写后新回复撞 post_no 唯一约束。
			if err := topics.UpdateFirstPostDerivedTx(tx, &topicEntity); err != nil {
				return err
			}
			if err := searchservice.EnqueueTopicSearchTask(tx, topicEntity.Id); err != nil {
				return err
			}
		}
		var plan *agenteventservice.WriteCapturePlan
		if maintenance != nil {
			plan = maintenance.Capture
		}
		if err := agenteventservice.CapturePublicTx(tx, &postEntity, plan); err != nil {
			return err
		}
		if isFirstPost {
			if err := fileusageservice.RegisterTopicInlineImagesTx(tx, topicEntity.Id, req.UserId, topicImages,
				topicEntity.ProcessStatus == topics.ProcessStatusPending || topicEntity.Status == 0); err != nil {
				return err
			}
		}
		if err := fileusageservice.RegisterPostInlineImagesTx(tx, postEntity.Id, req.UserId, images,
			postEntity.ProcessStatus == posts.ProcessStatusPending || topicEntity.Status == 0); err != nil {
			return err
		}
		if maintenance != nil {
			return maintenance.AuditTx(tx)
		}
		return nil
	}); err != nil {
		if maintenance != nil {
			return botContentFailure(err)
		}
		return component.FailResponseCode(
			component.MessagePostUpdateFailed,

			component.MessageParams{"error": err.Error()})
	}
	postEntity.LastEditorId = maintenanceEditor(req.UserId, maintenance)
	postEntity.LastEditedAt = &now

	if isFirstPost {
		finishAIModeration(aiCheck, topicEntity.Id)
	} else {
		finishAIModeration(aiCheck, postEntity.Id)
	}
	if isFirstPost {
		// 首楼编辑联动：附件重映射、列表缓存、搜索索引与业务事件
		// （TopicUpdatedEvent 驱动通知/webhook/搜索），与 writeTopic 编辑分支一致。
		hotdataserve.InvalidateTopicListCacheForCategories(topicEntity.CategoryIds...)
		llmsservice.ClearCache()
		if topicEntity.Status == 1 && !pendingReview {
			eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.TopicUpdatedEvent{Topic: &topicEntity, FirstPost: &postEntity})
		}
	} else {
		// 回复编辑不发布事件，同步清理 LLMS 投影缓存。
		llmsservice.ClearCache()
	}
	// 编辑后 mention 增量通知（issue #563）：正文已上线（非待审）才发布，
	// 处理器按旧/新内容集合差只通知新增 mention。待审编辑批准后不补发
	// （与创建路径相反：创建时未发事件、批准时补发；编辑批准走下方）。
	if !pendingReview && topicEntity.Status == 1 && topicEntity.ProcessStatus == topics.ProcessStatusNormal {
		eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.PostUpdatedEvent{
			TopicId:     postEntity.TopicId,
			PostId:      postEntity.Id,
			PostNo:      postEntity.PostNo,
			UserId:      req.UserId,
			OldContent:  oldContent,
			NewContent:  postEntity.Content,
			IsAnonymous: postEntity.IsAnonymous, PersonaUID: postEntity.PersonaUID,
		})
	}

	return publishSuccess(map[string]any{
		"id":              postEntity.Id,
		"postNo":          postEntity.PostNo,
		"content":         postEntity.Content,
		"renderedContent": postEntity.RenderedHTML,
		"updatedAt":       postEntity.UpdatedAt.Format(time.RFC3339),
		"lastEditorId":    postEntity.LastEditorId,
		"lastEditedAt":    postEntity.LastEditedAt.Format(time.RFC3339),
		"revisionCount":   postRevisions.CountByPostIds([]uint64{postEntity.Id})[postEntity.Id],
	}, pendingReview)
}

func DeletePost(req component.BetterRequest[DeletePostReq]) component.Response {
	if err := contentdeleteservice.CheckDeleteRate(req.UserId, 1, req.Params.Force, req.Params.Password); err != nil {
		return component.FailResponseError(err)
	}
	// issue #553：Unscoped 读取以区分「从未存在 / 已由本人删除 / 首楼」三种失败，
	// 重复删除保留错误但返回细分 messageCode（post.alreadyDeleted）。
	postEntity := posts.UnscopedGet(req.Params.PostId)
	if postEntity.Id == 0 {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	// 话题可见性守卫必须先于业务分类（review blocker）：首楼恒为 ACTIVE，
	// 若 PostNo<=1 检查先行，非属主可借 firstPostUndeletable 探测隐藏话题存在性。
	// 隐藏话题的首楼：属主仍见 firstPostUndeletable，其他人一律 post.notFound。
	topicEntity := topics.GetSimple(postEntity.TopicId)
	if topicEntity.Id == 0 || !forum.CanViewTopicSimple(&topicEntity, req.UserId) {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	// 非活跃行不向任何人泄露状态：仅属主重复删除「自己删的、仍在恢复窗口内的
	// 回复」返回 alreadyDeleted（与 service 行锁幂等分支共用共享谓词）；
	// 级联删除的首楼、已 PURGED 的自删行、管理删除/隐私擦除行保持 post.notFound。
	if postEntity.VisibilityStatus != posts.VisibilityActive {
		if contentdeleteservice.IsSelfDeletedRecoverableReply(postEntity, req.UserId) {
			return component.FailResponseCode(component.MessagePostAlreadyDeleted, nil)
		}
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	if postEntity.PostNo <= 1 {
		return component.FailResponseCode(component.MessagePostFirstPostUndeletable, nil)
	}
	if postEntity.UserId != req.UserId {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}

	// PR #99 删除生命周期：软删 + 墓碑态（保留讨论树），替代 dev 的物理删除实现。
	result, err := contentdeleteservice.DeletePostByUser(req.UserId, req.Params.PostId)
	if err != nil {
		return component.FailResponseError(err)
	}
	return component.SuccessResponse(result)
}

type LikeTopicReq struct {
	TopicId uint64 `json:"topicId"`
	Action  int    `json:"action" validate:"min=1,max=2"` // 1 点赞，2 取消
}

func LikeTopic(req component.BetterRequest[LikeTopicReq]) component.Response {
	topicEntity := topics.Get(req.Params.TopicId)
	if topicEntity.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	state := topicUserAction.GetByTopicId(req.UserId, topicEntity.Id)
	// 仅"新增互动"要求话题可见；已持状态者可取消（Action=2）清理对已隐藏/封禁话题的
	// 既有点赞，避免 like_count 与 user_action 行被永久卡住（无状态者仍按不可见拒绝）。
	if !forum.CanViewTopicSimple(&topicEntity, req.UserId) && !(req.Params.Action == 2 && state.Id != 0) {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	targetLiked := req.Params.Action == 1
	if state.Id == 0 && !targetLiked {
		return component.SuccessResponse(true)
	}
	if state.Id != 0 && (state.LikedAt != nil) == targetLiked {
		return component.SuccessResponse(true)
	}
	changed, err := topicUserAction.SetState(betterRequestContext(req), req.UserId, topicEntity.Id, "liked_at", targetLiked)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	if changed {
		// 仅状态迁移时执行统计与事件副作用（并发重复请求不会重复计数）
		if targetLiked {
			topics.IncrementLike(topicEntity)
			if topicEntity.PersonaUID == "" {
				userStatistics.LikeTopic(topicEntity.UserId)
				userStatistics.GivenLike(req.UserId)
			}
			userservice.InvalidateUserPublicProfileCache(topicEntity.UserId)
			userservice.InvalidateUserPublicProfileCache(req.UserId)
			hotdataserve.InvalidateTopicListCacheForCategories(topicEntity.CategoryIds...)

			// 发送点赞事件
			eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.TopicLikedEvent{
				UserId:  topicEntity.UserId,
				TopicId: topicEntity.Id,
				Title:   topicEntity.Title,
				LikerId: req.UserId,
			})
		} else {
			topics.DecrementLike(topicEntity)
			if topicEntity.PersonaUID == "" {
				userStatistics.CancelLikeTopic(topicEntity.UserId)
				userStatistics.CancelGivenLike(req.UserId)
			}
			userservice.InvalidateUserPublicProfileCache(topicEntity.UserId)
			userservice.InvalidateUserPublicProfileCache(req.UserId)
			hotdataserve.InvalidateTopicListCacheForCategories(topicEntity.CategoryIds...)
		}
	}
	return component.SuccessResponse(true)
}

type RepostTopicReq struct {
	TopicId uint64 `json:"topicId"`
	Action  int    `json:"action" validate:"min=1,max=2"` // 1 转发，2 取消
}

// RepostTopicResult reports the authoritative repost state and count after the action.
type RepostTopicResult struct {
	Reposted    bool   `json:"reposted"`
	RepostCount uint64 `json:"repostCount"`
}

func RepostTopic(req component.BetterRequest[RepostTopicReq]) component.Response {
	topicEntity := topics.Get(req.Params.TopicId)
	if topicEntity.Id == 0 && req.Params.Action == 2 {
		topicEntity = topics.UnscopedGet(req.Params.TopicId)
	}
	if topicEntity.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	if topicEntity.TopicType == topics.TopicTypeWiki {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}
	state := topicUserAction.GetByTopicId(req.UserId, topicEntity.Id)
	// Action=1 requires a publicly readable forum topic; action=2 stays allowed
	// for users who hold an existing action row even if the topic was hidden/deleted.
	if !isPublicForumTopicForQuoteOrRepost(&topicEntity) && (req.Params.Action != 2 || state.Id == 0) {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	targetReposted := req.Params.Action == 1
	changed, err := topicUserAction.SetState(betterRequestContext(req), req.UserId, topicEntity.Id, "reposted_at", targetReposted)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	if changed {
		hotdataserve.InvalidateTopicListCacheForCategories(topicEntity.CategoryIds...)
		userservice.InvalidateUserPublicProfileCache(req.UserId)
		if targetReposted && req.UserId != topicEntity.UserId {
			eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.TopicRepostedEvent{
				UserId:     topicEntity.UserId,
				TopicId:    topicEntity.Id,
				Title:      topicEntity.Title,
				ReposterId: req.UserId,
			})
		}
	}
	updated := topics.UnscopedGet(topicEntity.Id)
	return component.SuccessResponse(RepostTopicResult{
		Reposted:    targetReposted,
		RepostCount: updated.RepostCount,
	})
}

type BookmarkTopicReq struct {
	TopicId uint64 `json:"topicId"`
	Action  int    `json:"action" validate:"min=1,max=2"` // 1 收藏，2 取消
}

func BookmarkTopic(req component.BetterRequest[BookmarkTopicReq]) component.Response {
	topicEntity := topics.Get(req.Params.TopicId)
	if topicEntity.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	state := topicUserAction.GetByTopicId(req.UserId, topicEntity.Id)
	// 仅"新增互动"要求话题可见；已持状态者可取消（Action=2）清理对已隐藏/封禁话题的既有收藏。
	if !forum.CanViewTopicSimple(&topicEntity, req.UserId) && !(req.Params.Action == 2 && state.Id != 0) {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}

	targetBookmarked := req.Params.Action == 1
	if state.Id == 0 && !targetBookmarked {
		return component.SuccessResponse(true)
	}
	if state.Id != 0 && (state.BookmarkedAt != nil) == targetBookmarked {
		return component.SuccessResponse(true)
	}

	changed, err := topicUserAction.SetState(betterRequestContext(req), req.UserId, topicEntity.Id, "bookmarked_at", targetBookmarked)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	if changed {
		updateBookmarkStats(req.UserId, targetBookmarked)
		userservice.InvalidateUserPublicProfileCache(req.UserId)
	}
	return component.SuccessResponse(true)
}

func updateBookmarkStats(userID uint64, bookmarked bool) {
	if bookmarked {
		userStatistics.Collection(userID)
		return
	}
	userStatistics.CancelCollection(userID)
}

type WatchTopicReq struct {
	TopicId uint64 `json:"topicId"`
	Action  int    `json:"action" validate:"min=1,max=2"` // 1 关注，2 取消
}

func WatchTopic(req component.BetterRequest[WatchTopicReq]) component.Response {
	topicEntity := topics.Get(req.Params.TopicId)
	if topicEntity.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	state := topicUserAction.GetByTopicId(req.UserId, topicEntity.Id)
	// 仅"新增互动"要求话题可见；已持状态者可取消（Action=2）退订对已隐藏/封禁话题的关注。
	if !forum.CanViewTopicSimple(&topicEntity, req.UserId) && !(req.Params.Action == 2 && state.Id != 0) {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}

	targetWatched := req.Params.Action == 1
	if state.Id == 0 && !targetWatched {
		return component.SuccessResponse(true)
	}
	if state.Id != 0 && (state.WatchedAt != nil) == targetWatched {
		return component.SuccessResponse(true)
	}

	topicUserAction.SetWatched(req.UserId, topicEntity.Id, targetWatched)
	return component.SuccessResponse(true)
}

type LikePostReq struct {
	PostId uint64 `json:"postId" validate:"required"`
	Action int    `json:"action" validate:"min=1,max=2"` // 1 点赞，2 取消
}

// LikePost 楼层点赞/取消点赞，计数以 post_user_action 行数聚合
func LikePost(req component.BetterRequest[LikePostReq]) component.Response {
	postEntity := posts.Get(req.Params.PostId)
	if postEntity.Id == 0 {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	topicEntity := topics.GetSimple(postEntity.TopicId)
	if topicEntity.Id == 0 {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	state := postUserAction.GetByPostId(req.UserId, postEntity.Id)
	// 仅"新增互动"要求话题可见；已持状态者可取消（Action=2）清理对已隐藏/封禁话题的既有点赞。
	if !forum.CanViewTopicSimple(&topicEntity, req.UserId) && !(req.Params.Action == 2 && state.Id != 0) {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}

	targetLiked := req.Params.Action == 1
	if state.Id == 0 && !targetLiked {
		return component.SuccessResponse(true)
	}
	if state.Id != 0 && (state.LikedAt != nil) == targetLiked {
		return component.SuccessResponse(true)
	}

	changed, err := postUserAction.SetState(betterRequestContext(req), req.UserId, postEntity.Id, postEntity.TopicId, "liked_at", targetLiked)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	if changed {
		// 仅状态迁移时执行统计与事件副作用（并发重复请求不会重复计数）
		if targetLiked {
			if postEntity.PersonaUID == "" {
				userStatistics.GivenLike(req.UserId)
			}
			// 楼层点赞计入作者"获赞"统计，并发布点赞事件（动态/徽章/通知）
			if postEntity.PersonaUID == "" {
				userStatistics.LikeTopic(postEntity.UserId)
			}
			eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.PostLikedEvent{
				UserId:     postEntity.UserId,
				PostId:     postEntity.Id,
				PostNo:     postEntity.PostNo,
				TopicId:    postEntity.TopicId,
				TopicTitle: topicEntity.Title,
				LikerId:    req.UserId,
			})
		} else {
			if postEntity.PersonaUID == "" {
				userStatistics.CancelGivenLike(req.UserId)
				userStatistics.CancelLikeTopic(postEntity.UserId)
			}
		}
		userservice.InvalidateUserPublicProfileCache(postEntity.UserId)
		userservice.InvalidateUserPublicProfileCache(req.UserId)
	}
	return component.SuccessResponse(true)
}

type BookmarkPostReq struct {
	PostId uint64 `json:"postId" validate:"required"`
	Action int    `json:"action" validate:"min=1,max=2"` // 1 收藏，2 取消
}

// BookmarkPost 楼层收藏/取消收藏
func BookmarkPost(req component.BetterRequest[BookmarkPostReq]) component.Response {
	postEntity := posts.Get(req.Params.PostId)
	if postEntity.Id == 0 {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	topicEntity := topics.GetSimple(postEntity.TopicId)
	if topicEntity.Id == 0 {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	state := postUserAction.GetByPostId(req.UserId, postEntity.Id)
	// 仅"新增互动"要求话题可见；已持状态者可取消（Action=2）清理对已隐藏/封禁话题的既有收藏。
	if !forum.CanViewTopicSimple(&topicEntity, req.UserId) && !(req.Params.Action == 2 && state.Id != 0) {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}

	targetBookmarked := req.Params.Action == 1
	if state.Id == 0 && !targetBookmarked {
		return component.SuccessResponse(true)
	}
	if state.Id != 0 && (state.BookmarkedAt != nil) == targetBookmarked {
		return component.SuccessResponse(true)
	}

	changed, err := postUserAction.SetState(betterRequestContext(req), req.UserId, postEntity.Id, postEntity.TopicId, "bookmarked_at", targetBookmarked)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	if changed {
		updateBookmarkStats(req.UserId, targetBookmarked)
		userservice.InvalidateUserPublicProfileCache(req.UserId)
	}
	return component.SuccessResponse(true)
}

type FollowUserReq struct {
	Id     uint64 `json:"id"`
	Action int    `json:"action" validate:"min=1,max=2"` // 1 关注，2 取消
}

// FollowUserResult 反映动作执行后的真实关注状态；幂等重复调用返回同一形状。
type FollowUserResult struct {
	IsFollowing       bool `json:"isFollowing"`
	IsMutualFollowing bool `json:"isMutualFollowing"`
}

// followUserResult 从库中读取执行后的状态，保存失败时不会谎报已关注。
func followUserResult(userID, targetID uint64) component.Response {
	following := userFollow.IsFollowing(userID, targetID)
	mutual := following && userFollow.MutualFollowingMap(userID, []uint64{targetID})[targetID]
	return component.SuccessResponse(FollowUserResult{IsFollowing: following, IsMutualFollowing: mutual})
}

func FollowUser(req component.BetterRequest[FollowUserReq]) component.Response {
	// 不能关注自己（issue #594）：在触碰关注关系、统计与通知前直接拒绝。
	// 仅拦截 action=1（关注）；action=2（取消）保持幂等成功，便于存量自关注行自愈。
	if req.Params.Id == req.UserId && req.Params.Action == 1 {
		return component.FailResponseCode(component.MessageUserSelfFollow, nil)
	}
	userEntity, _ := users.Get(req.Params.Id)
	if userEntity.Id == 0 {
		return component.FailResponseCode(component.MessageUserNotFound, nil)
	}
	userFollowEntity := userFollow.GetByUserId(req.UserId, req.Params.Id)
	if userFollowEntity.Id == 0 {
		userFollowEntity.UserId = req.UserId
		userFollowEntity.FollowUserId = req.Params.Id
	}
	var targetStatus int
	if req.Params.Action == 1 {
		targetStatus = 1
	} else {
		targetStatus = 0
	}

	if userFollowEntity.Status == targetStatus {
		return followUserResult(req.UserId, req.Params.Id)
	}
	userFollowEntity.Status = targetStatus
	if userFollow.SaveOrCreateById(&userFollowEntity) > 0 {
		if req.Params.Action == 1 {
			userStatistics.Following(req.UserId)
			userStatistics.Follower(req.Params.Id)
			userservice.InvalidateUserPublicProfileCache(req.UserId)
			userservice.InvalidateUserPublicProfileCache(req.Params.Id)

			// 发送关注通知
			followerUser, _ := req.GetUser()
			eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.UserFollowedEvent{
				UserId:       req.Params.Id,
				FollowerId:   req.UserId,
				FollowerName: followerUser.Username,
			})
		} else {
			userStatistics.CancelFollowing(req.UserId)
			userStatistics.CancelFollower(req.Params.Id)
			userservice.InvalidateUserPublicProfileCache(req.UserId)
			userservice.InvalidateUserPublicProfileCache(req.Params.Id)
		}
	}
	return followUserResult(req.UserId, req.Params.Id)
}
