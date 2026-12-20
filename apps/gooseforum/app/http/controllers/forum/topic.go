package forum

import (
	"context"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/decorationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/publicationservice"
	"log/slog"
	"net/http"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/i18n"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/pageutil"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postRevisions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/badgeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/feedservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/moderationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/postservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/topicaccessservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/topicpolicyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/topicunseenservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/topicviewservice"
	"github.com/gin-gonic/gin"
	"github.com/spf13/cast"
)

const postWindowLimit = 20

func TopicDetail(c *gin.Context) {
	id := cast.ToUint64(c.Param("id"))
	if id == 0 {
		renderNotFound(c)
		return
	}

	topic := topics.Get(id)
	if topic.Id == 0 {
		topic = topics.UnscopedGet(id)
	}
	if topic.Id == 0 {
		renderNotFound(c)
		return
	}
	// 彻底删除（PURGED）的内容对 SEO 返回 410 Gone（PRD R12）。
	if topic.RetentionStatus == topics.RetentionPurged {
		renderGone(c)
		return
	}
	loginUser := component.GetLoginUser(c)
	if !canViewTopic(&topic, loginUser.UserId) {
		renderNotFound(c)
		return
	}
	postNo := cast.ToUint64(c.Param("postNo"))
	if postNo > topic.PostSeq {
		postNo = topic.PostSeq
	}

	firstPost := posts.Get(topic.FirstPostId)
	if firstPost.Id == 0 && topic.VisibilityStatus != topics.VisibilityActive {
		firstPost = posts.UnscopedGet(topic.FirstPostId)
	}
	if firstPost.Id == 0 {
		firstPost, _ = posts.GetByTopicPostNoAtOrAfter(topic.Id, 1)
	}
	if firstPost.Id == 0 {
		// 主题已无任何可见楼层（首楼被删除/擦除且无可见回复）：按不存在处理，
		// 避免渲染「有标题无正文」的空页（issue #492）。
		renderNotFound(c)
		return
	}
	liveTopic, liveFirstPost := topic, firstPost
	revision := publicationservice.OwnerSnapshot(&topic, &firstPost, loginUser.UserId, false)
	postservice.EnsureRenderedHTML(&firstPost)
	if loginUser.UserId > 0 {
		if err := topicunseenservice.MarkVisited(loginUser.UserId, topic.Id, topic.LastPostId, time.Now()); err != nil {
			slog.Warn("mark topic visited failed", "userId", loginUser.UserId, "topicId", topic.Id, "error", err)
		}
	}
	props := buildTopicDetailProps(c, &topic, &firstPost, &liveTopic, &liveFirstPost, postNo)
	if revision.Id != 0 {
		// OwnerSnapshot projects the pending first-post revision onto the copies
		// used for display, while write paths validate the persisted public rows.
		// Keep the reply permission hint on that same published state.
		props.Permissions.CanPost = canPostTopic(loginUser.UserId, &liveTopic, &liveFirstPost, moderationservice.CanModerateAnyCategory(loginUser.UserId, liveTopic.CategoryIds))
	}
	payload := PagePayload{
		Component: PageComponentTopic,
		Props:     props,
		Meta:      buildTopicMeta(c, props.Topic, props.PostStream.Posts),
		Layout:    buildLayout(c, activeKeyForTopic(props.Topic)),
		URL:       buildPageURL(c),
		Version:   payloadVersion,
	}
	renderPage(c, "topic.gohtml", payload)
	if shouldCountTopicView(&topic) {
		topicviewservice.RecordView(topic.Id)
		if foregroundPage(c) && topic.VisibilityStatus == topics.VisibilityActive && firstPost.ProcessStatus == posts.ProcessStatusNormal && firstPost.VisibilityStatus == posts.VisibilityActive {
			feedservice.CaptureView(loginUser.UserId, topic.Id, topic.UserId)
			feedservice.CaptureOpened(loginUser.UserId, topic.Id, c.GetHeader("X-Goose-Feed-Trace"), cast.ToInt(c.GetHeader("X-Goose-Feed-Position")))
			feedservice.CaptureActivity(loginUser.UserId)
		}
	}
}

type PostWindowReq struct {
	TopicID      uint64 `form:"topicId"`
	AnchorPostID uint64 `form:"anchorPostId"`
	AnchorPostNo uint64 `form:"anchorPostNo"`
	BeforePostNo uint64 `form:"beforePostNo"`
	AfterPostNo  uint64 `form:"afterPostNo"`
	Limit        int    `form:"limit"`
}

func PostWindow(req component.BetterRequest[PostWindowReq]) component.Response {
	topicID := req.Params.TopicID
	if topicID == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}

	topicEntity := topics.GetSimple(topicID)
	if topicEntity.Id == 0 {
		topicEntity = topics.UnscopedGet(topicID)
	}
	if topicEntity.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	if !canViewTopic(&topicEntity, req.UserId) {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}

	limit := req.Params.Limit
	if limit <= 0 || limit > 50 {
		limit = postWindowLimit
	}

	canModeratePosts := moderationservice.CanModerateAnyCategory(req.UserId, topicEntity.CategoryIds)
	viewer := posts.WindowViewer{UserID: req.UserId, CanModerate: canModeratePosts}
	var postEntities []*posts.Entity
	hasBefore := false
	var hasAfter bool

	switch {
	case req.Params.AnchorPostNo > 0:
		anchor, ok := posts.GetByTopicPostNoAtOrAfter(topicID, req.Params.AnchorPostNo, viewer)
		if !ok {
			anchor, ok = posts.GetByTopicPostNoAtOrBefore(topicID, req.Params.AnchorPostNo, viewer)
		}
		if !ok || anchor.Id == 0 || anchor.TopicId != topicID || anchor.PostNo < 1 {
			return component.FailResponseCode(component.MessagePostNotFound, nil)
		}
		beforeLimit := min(5, limit/2)
		afterLimit := limit - beforeLimit - 1
		beforePosts := posts.GetByTopicPostNoBefore(topicID, anchor.PostNo, beforeLimit+1, viewer)
		afterPosts := posts.GetByTopicPostNoAfter(topicID, anchor.PostNo, afterLimit+1, viewer)
		hasBefore = len(beforePosts) > beforeLimit
		hasAfter = len(afterPosts) > afterLimit
		if hasBefore {
			beforePosts = beforePosts[1:]
		}
		if hasAfter {
			afterPosts = afterPosts[:afterLimit]
		}
		postEntities = append(postEntities, beforePosts...)
		postEntities = append(postEntities, &anchor)
		postEntities = append(postEntities, afterPosts...)
	case req.Params.AnchorPostID > 0:
		anchor := posts.Get(req.Params.AnchorPostID)
		if anchor.Id == 0 {
			anchor = posts.UnscopedGet(req.Params.AnchorPostID)
		}
		if anchor.Id == 0 || anchor.TopicId != topicID || anchor.PostNo < 1 {
			return component.FailResponseCode(component.MessagePostNotFound, nil)
		}
		beforeLimit := min(5, limit/2)
		afterLimit := limit - beforeLimit - 1
		beforePosts := posts.GetByTopicIdBefore(topicID, anchor.Id, beforeLimit+1, viewer)
		afterPosts := posts.GetByTopicIdAfter(topicID, anchor.Id, afterLimit+1, viewer)
		hasBefore = len(beforePosts) > beforeLimit
		hasAfter = len(afterPosts) > afterLimit
		if hasBefore {
			beforePosts = beforePosts[1:]
		}
		if hasAfter {
			afterPosts = afterPosts[:afterLimit]
		}
		postEntities = append(postEntities, beforePosts...)
		postEntities = append(postEntities, &anchor)
		postEntities = append(postEntities, afterPosts...)
	case req.Params.BeforePostNo > 0:
		postEntities = posts.GetByTopicPostNoBefore(topicID, req.Params.BeforePostNo, limit+1, viewer)
		hasBefore = len(postEntities) > limit
		if hasBefore {
			postEntities = postEntities[1:]
		}
		hasAfter = true
	case req.Params.AfterPostNo > 0:
		postEntities = posts.GetByTopicPostNoAfter(topicID, req.Params.AfterPostNo, limit+1, viewer)
		hasAfter = len(postEntities) > limit
		if hasAfter {
			postEntities = postEntities[:limit]
		}
		hasBefore = true
	default:
		postEntities = posts.GetByTopicPostNoAfter(topicID, 0, limit+1, viewer)
		hasAfter = len(postEntities) > limit
		if hasAfter {
			postEntities = postEntities[:limit]
		}
	}

	userIDs := make([]uint64, 0, len(postEntities))
	seenUserIDs := make(map[uint64]struct{}, len(postEntities))
	for _, item := range postEntities {
		if item == nil {
			continue
		}
		if _, seen := seenUserIDs[item.UserId]; seen {
			continue
		}
		seenUserIDs[item.UserId] = struct{}{}
		userIDs = append(userIDs, item.UserId)
	}
	userMap := users.GetMapByIds(userIDs)
	maxPostNo := uint64(0)
	if topicEntity.PostSeq > 0 {
		maxPostNo = topicEntity.PostSeq
	}
	if maxPostNo == 0 && topicEntity.ReplyCount > 0 {
		maxPostSeq := posts.GetMaxPostNoByTopicId(topicID)
		if maxPostSeq > 0 {
			maxPostNo = maxPostSeq
		}
	}

	// Get first post to determine content type
	var firstPost *posts.Entity
	if topicEntity.FirstPostId > 0 {
		post := posts.Get(topicEntity.FirstPostId)
		firstPost = &post
	}
	questionOwnerID := uint64(0)
	if topicpolicyservice.IsMarkableQuestion(&topicEntity, firstPost) {
		questionOwnerID = topicEntity.UserId
	}

	window := buildPostWindowPayloadFromEntities(
		postEntities,
		userMap,
		req.UserId,
		canModeratePosts,
		hasBefore,
		hasAfter,
		int64(maxPostNo),
		maxPostNo,
		req.Params.AnchorPostID,
		firstPost,
		questionOwnerID,
	)
	attachFirstPostGallery(window.Posts, topicEntity.PublicGallery())
	return component.SuccessResponse(window)
}

// canViewTopic 话题详情读路径的可见性：在共享谓词之上允许作者阅读自己待审中的
// 话题（topicaccessservice.CanRead）。调用方：TopicDetail、PostWindow。
func canViewTopic(entity *topics.Entity, userID uint64) bool {
	return topicaccessservice.CanRead(entity, userID)
}

// CanViewTopicSimple is the shared read-path visibility predicate for topics
// loaded via the simple projection (topics.GetSimple). It is used by read paths
// (e.g. PostWindow, reportTargetInfo) and by topic write actions
// (posts/create, topics/like, etc.) so that hidden (Status != 1) and moderated
// (ProcessStatus != 0) topics are rejected with the same shape callers see on
// the read path, see issue #112 (CWE-862).
func CanViewTopicSimple(entity *topics.Entity, userID uint64) bool {
	return topicaccessservice.CanView(entity, userID)
}

func shouldCountTopicView(entity *topics.Entity) bool {
	return entity.Status == 1 && entity.ProcessStatus == 0 && entity.VisibilityStatus == topics.VisibilityActive
}

func renderNotFound(c *gin.Context) {
	renderNotFoundWithMessage(c, component.MessagePageNotFound)
}

// renderGone 内容已被永久删除（PURGED），对 SEO 返回 410 Gone（PRD R12）。
func renderGone(c *gin.Context) {
	payload := PagePayload{
		Component: PageComponentError,
		Props: ErrorPageProps{
			Code:  "410",
			Title: i18n.T(requestLang(c), "meta.contentGone"),
		},
		Meta: PageMeta{
			Title: pageTitle(i18n.T(requestLang(c), "meta.contentGone")),
		},
		Layout:  buildLayout(c, "topics"),
		URL:     buildPageURL(c),
		Version: payloadVersion,
	}
	renderPageWithStatus(c, http.StatusGone, "error.gohtml", payload)
}

func renderNotFoundWithMessage(c *gin.Context, messageCode component.MessageCode) {
	payload := PagePayload{
		Component: PageComponentError,
		Props: ErrorPageProps{
			Code:        "404",
			Title:       i18n.T(requestLang(c), "meta.notFound"),
			MessageCode: messageCode,
		},
		Meta: PageMeta{
			Title: pageTitle(i18n.T(requestLang(c), "meta.notFound")),
		},
		Layout:  buildLayout(c, "topics"),
		URL:     buildPageURL(c),
		Version: payloadVersion,
	}

	renderPageWithStatus(c, http.StatusNotFound, "error.gohtml", payload)
}

func activeKeyForTopic(topic TopicDetailPayload) string {
	if len(topic.Categories) > 0 {
		return "category_" + cast.ToString(topic.Categories[0].ID)
	}
	return "topics"
}

type PostRevisionsReq struct {
	PostID        uint64 `form:"postId"`
	BeforeVersion uint64 `form:"beforeVersion"`
	Limit         int    `form:"limit"`
}

// PostRevisions 返回某帖的版本历史（用户只读查看，无回滚/写入接口）。
// 可见性与楼层窗口一致：话题可见即可读历史；已删除/匿名化帖的全部版本
// 正文清空，待审（pending）版本与封禁帖正文仅版主可见，普通用户看到
// 空内容 + 状态标记，避免敏感内容经历史泄露。
// 版本按版本号游标分页（beforeVersion=0 取最新一页，返回升序 + hasMore）。
func PostRevisions(req component.BetterRequest[PostRevisionsReq]) component.Response {
	postEntity := posts.Get(req.Params.PostID)
	if postEntity.Id == 0 {
		postEntity = posts.UnscopedGet(req.Params.PostID)
	}
	if postEntity.Id == 0 {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	topicEntity := topics.GetSimple(postEntity.TopicId)
	if topicEntity.Id == 0 {
		topicEntity = topics.UnscopedGet(postEntity.TopicId)
	}
	if topicEntity.Id == 0 || !CanViewTopicSimple(&topicEntity, req.UserId) {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}

	limit := pageutil.BoundPageSize(req.Params.Limit)
	versions, hasMore := postRevisions.PageByPostId(postEntity.Id, req.Params.BeforeVersion, limit)
	canModerate := moderationservice.CanModerateAnyCategory(req.UserId, topicEntity.CategoryIds)
	// 帖子级可见性（与 buildPostPayloads 的楼层正文过滤同语义）：
	// 删除/匿名化帖无条件清空全部版本正文；封禁/待审帖正文仅版主可见。
	postDeleted := isAuthorDeletedVisibility(postEntity.VisibilityStatus) || isModeratorRemovedVisibility(postEntity.VisibilityStatus)
	postModerated := postEntity.ProcessStatus == posts.ProcessStatusBlocked || postEntity.ProcessStatus == posts.ProcessStatusPending

	editorIDs := make([]uint64, 0, len(versions))
	seen := make(map[uint64]struct{}, len(versions))
	for _, v := range versions {
		if v == nil {
			continue
		}
		if _, ok := seen[v.EditorId]; !ok {
			seen[v.EditorId] = struct{}{}
			editorIDs = append(editorIDs, v.EditorId)
		}
	}
	userMap := users.GetMapByIds(editorIDs)
	wornBadges := badgeservice.GetWornBadges(selectedWornBadges(userMap))
	decorations := decorationservice.EffectiveBatch(context.Background(), editorIDs)

	type revisionPayload struct {
		Version       uint64             `json:"version"`
		Editor        TopicAuthorPayload `json:"editor"`
		Content       string             `json:"content"`
		RenderedHTML  string             `json:"renderedHTML"`
		ProcessStatus int8               `json:"processStatus"`
		CreatedAt     string             `json:"createdAt"`
	}
	list := make([]revisionPayload, 0, len(versions))
	for _, v := range versions {
		if v == nil {
			continue
		}
		content := v.Content
		rendered := v.RenderedHTML
		// masked：对非版主屏蔽的版本（删除帖的全部版本、待审/封禁版本），
		// 编辑者身份一并匿名化，避免泄露「该内容在审核/已删、被谁编辑过、
		// 何时编辑」的元数据——楼层窗口刻意不提供这些信息（review 发现）。
		masked := false
		canReviewVersion := canModerate
		if postEntity.PostNo == 1 && postEntity.LatestRevisionId != 0 {
			canReviewVersion = canReviewVersion && moderationservice.CanModerateAnyCategory(req.UserId, v.CategoryIds)
		}
		if postDeleted {
			// 删除/匿名化帖的版本快照不得绕过删除留存原文
			content = ""
			rendered = ""
			masked = true
		} else if (v.ProcessStatus != posts.ProcessStatusNormal || postModerated) && !canReviewVersion {
			// 非正常状态版本（待审/封禁）与封禁/待审帖正文对非版主屏蔽，
			// 与楼层窗口过滤同语义；封禁版正文在帖子解封后也不得泄露
			// 给非版主（此前只屏蔽 Pending 版本，漏掉 Blocked）。
			content = ""
			rendered = ""
			masked = true
		}
		// History preserves authored content; mutable sticker definitions still
		// resolve at read time, after visibility masking, to avoid stale image URLs.
		if !masked && strings.Contains(content, "[:sticker:") {
			rendered = postservice.RenderPostHTML(content)
		}
		editor := userPayloadWithWornBadge(v.EditorId, userMap, wornBadges[v.EditorId])
		editor.Decoration = decorations[v.EditorId]
		if postEntity.IsAnonymous {
			// 匿名楼层（issue #524）：所有版本的编辑者均为匿名作者本人
			// （v1 EditorId 即真实作者 uid），公开历史不得回显，否则
			// 一次未登录请求即可完成去匿名化。
			editor = anonymousPostAuthor()
			if postEntity.PersonaUID != "" {
				editor = personaAuthor(postEntity.PersonaUID)
			}
		} else if masked {
			editor = userPayloadWithWornBadge(0, nil, nil)
		}
		list = append(list, revisionPayload{
			Version:       v.Version,
			Editor:        editor,
			Content:       content,
			RenderedHTML:  rendered,
			ProcessStatus: v.ProcessStatus,
			CreatedAt:     v.CreatedAt.Format(time.RFC3339),
		})
	}
	nextCursor := uint64(0)
	if len(list) > 0 {
		nextCursor = list[0].Version - 1
	}
	return component.SuccessResponse(map[string]any{
		"postId":        postEntity.Id,
		"versions":      list,
		"hasMore":       hasMore,
		"beforeVersion": nextCursor,
	})
}
