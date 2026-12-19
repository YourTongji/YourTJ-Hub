package api

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/anonymousidentityservice"
	"log/slog"
	"net/http"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/agentinstance"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/markdown2html"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/forum"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderationLog"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agentservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agentwebhookservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agentwriteservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/moderationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/optlogger"
)

// AgentItem is the admin-facing view of one agent. The token hash never leaves
// the server; only the non-secret prefix is exposed.
type AgentItem struct {
	AgentId                uint64   `json:"agentId"`
	Username               string   `json:"username"`
	Nickname               string   `json:"nickname"`
	AvatarUrl              string   `json:"avatarUrl"`
	ProfileCoverUrl        string   `json:"profileCoverUrl"`
	Bio                    string   `json:"bio"`
	Signature              string   `json:"signature"`
	Website                string   `json:"website"`
	WebsiteName            string   `json:"websiteName"`
	Email                  string   `json:"email"`
	TokenPrefix            string   `json:"tokenPrefix"`
	WebhookEndpoint        string   `json:"webhookEndpoint"`
	Enabled                int8     `json:"enabled"`
	CreatedBy              uint64   `json:"createdBy"`
	LastUsedAt             *int64   `json:"lastUsedAt"`
	CreatedAt              int64    `json:"createdAt"`
	UpdatedAt              int64    `json:"updatedAt"`
	ConfigVersion          uint64   `json:"configVersion"`
	EventsEnabled          bool     `json:"eventsEnabled"`
	EventTypes             []string `json:"eventTypes"`
	SubscriptionGeneration uint64   `json:"subscriptionGeneration"`
	WebhookEnabled         bool     `json:"webhookEnabled"`
	EndpointGeneration     uint64   `json:"endpointGeneration"`
	SecretConfigured       bool     `json:"secretConfigured"`
	// WebhookAuthorizationConfigured only reports presence; the value is never returned.
	WebhookAuthorizationConfigured bool       `json:"webhookAuthorizationConfigured"`
	SecretVersion                  uint64     `json:"secretVersion"`
	LatestAcceptedAt               *time.Time `json:"latestAcceptedAt"`
	PendingCount                   int64      `json:"pendingCount"`
	PauseReason                    string     `json:"pauseReason"`
	SummaryUnavailable             bool       `json:"summaryUnavailable"`
}

func toAgentItem(view agentservice.AgentView) AgentItem {
	eventTypes := []string{}
	_ = json.Unmarshal([]byte(view.Agent.EventTypes), &eventTypes)
	summary := agentwebhookservice.AgentSummary{}
	summaryUnavailable := agentinstance.Current().ID == ""
	if !summaryUnavailable {
		var err error
		summary, err = agentwebhookservice.Summary(view.Agent.UserId)
		summaryUnavailable = err != nil
	}
	var lastUsedAt *int64
	if view.Agent.LastUsedAt != nil {
		value := view.Agent.LastUsedAt.UnixMilli()
		lastUsedAt = &value
	}
	return AgentItem{
		AgentId:         view.Agent.UserId,
		Username:        view.User.Username,
		Nickname:        view.User.Nickname,
		AvatarUrl:       view.User.GetWebAvatarUrl(),
		Email:           view.User.Email,
		ProfileCoverUrl: view.User.ProfileCoverUrl, Bio: view.User.Bio, Signature: view.User.Signature, Website: view.User.Website, WebsiteName: view.User.WebsiteName,
		TokenPrefix:     view.Agent.TokenPrefix,
		WebhookEndpoint: view.Agent.WebhookEndpoint,
		Enabled:         view.Agent.Enabled,
		CreatedBy:       view.Agent.CreatedBy,
		LastUsedAt:      lastUsedAt,
		CreatedAt:       view.Agent.CreatedAt.UnixMilli(),
		UpdatedAt:       view.Agent.UpdatedAt.UnixMilli(),
		ConfigVersion:   view.Agent.ConfigVersion, EventsEnabled: view.Agent.EventsEnabled, EventTypes: eventTypes,
		SubscriptionGeneration: view.Agent.SubscriptionGeneration, WebhookEnabled: view.Agent.WebhookEnabled, EndpointGeneration: view.Agent.EndpointGeneration,
		SecretConfigured: view.Agent.SecretCiphertext != "", SecretVersion: view.Agent.SecretVersion,
		WebhookAuthorizationConfigured: view.Agent.WebhookAuthorizationCiphertext != "",
		LatestAcceptedAt:               summary.LatestAcceptedAt, PendingCount: summary.PendingCount, PauseReason: summary.PauseReason, SummaryUnavailable: summaryUnavailable,
	}
}

// AgentCreateReq is the create payload. The token is returned exactly once.
type AgentCreateReq struct {
	Username        string `json:"username" validate:"required"`
	Nickname        string `json:"nickname"`
	WebhookEndpoint string `json:"webhookEndpoint"`
}

// AgentCreateResponse carries the created item plus the one-time plaintext token.
type AgentCreateResponse struct {
	Agent AgentItem `json:"agent"`
	Token string    `json:"token"`
}

func AgentList(req component.BetterRequest[component.Null]) component.Response {
	views := agentservice.List()
	list := make([]AgentItem, 0, len(views))
	for _, view := range views {
		if !agentservice.CanManage(req.UserId, view.Agent.UserId) {
			continue
		}
		list = append(list, toAgentItem(view))
	}
	return component.SuccessResponse(list)
}

func AgentCreate(req component.BetterRequest[AgentCreateReq]) component.Response {
	params := req.Params
	if !component.ValidateUsername(params.Username) {
		return component.FailResponseCode(component.MessageAdminAgentUsernameInvalid, nil)
	}
	// 保留/禁用用户名检查：Agent 用户名同样不允许占用官方/保留名。
	if _, err := moderationservice.CheckUsernameAllowed(params.Username); err != nil {
		return component.FailResponseError(err)
	}
	result, err := agentservice.Create(agentservice.CreateParams{
		Username:        params.Username,
		Nickname:        params.Nickname,
		WebhookEndpoint: params.WebhookEndpoint,
		CreatedBy:       req.UserId,
	})
	if err != nil {
		switch {
		case errors.Is(err, agentservice.ErrAgentUsernameExists):
			return component.FailResponseCode(component.MessageAdminAgentUsernameExists, nil)
		case errors.Is(err, agentservice.ErrAgentNicknameInvalid):
			return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
		case errors.Is(err, agentservice.ErrAgentWebhookInvalid):
			return component.FailResponseCode(component.MessageAdminAgentWebhookInvalid, nil)
		default:
			slog.Error("agent create failed", "username", params.Username, "error", err)
			return component.FailResponseCode(component.MessageAdminAgentCreateFailed, nil)
		}
	}
	optlogger.UserOptCode(req.UserId, optlogger.EditUser, result.Agent.UserId, "admin.opt.agent.created", optlogger.MessageParams{
		"agentId":  result.Agent.UserId,
		"username": result.User.Username,
	})
	return component.SuccessResponse(AgentCreateResponse{
		Agent: toAgentItem(agentservice.AgentView{Agent: result.Agent, User: result.User}),
		Token: result.Token,
	})
}

// AgentUpdateReq carries only the mutable fields. Non-nil pointer fields are
// applied; absent fields stay unchanged.
type AgentUpdateReq struct {
	AvatarUrl       *string `json:"avatarUrl"`
	ProfileCoverUrl *string `json:"profileCoverUrl"`
	Bio             *string `json:"bio"`
	Signature       *string `json:"signature"`
	Website         *string `json:"website"`
	WebsiteName     *string `json:"websiteName"`
	AgentId         uint64  `json:"agentId" validate:"required"`
	Nickname        *string `json:"nickname"`
	WebhookEndpoint *string `json:"webhookEndpoint"`
	Enabled         *int8   `json:"enabled"`
}

func AgentUpdate(req component.BetterRequest[AgentUpdateReq]) component.Response {
	if !agentservice.CanManage(req.UserId, req.Params.AgentId) {
		return component.FailResponseCode(component.MessagePermissionDenied, nil)
	}
	params := req.Params
	if params.Nickname != nil {
		if _, err := moderationservice.CheckNicknameAllowed(strings.TrimSpace(*params.Nickname)); err != nil {
			return component.FailResponseError(err)
		}
	}
	text := []string{}
	for _, field := range []*string{params.Bio, params.Signature, params.Website, params.WebsiteName} {
		if field != nil {
			text = append(text, *field)
		}
	}
	profileText := strings.Join(text, "\n")
	if words := moderationservice.FindSensitiveWords(profileText); len(words) > 0 {
		moderationservice.SensitiveContentBlocked(req.UserId, moderationLog.SubjectUserProfile, req.Params.AgentId, words[0], truncateExcerpt(profileText))
		return component.FailResponseCode(component.MessageContentSensitiveBlocked, component.MessageParams{"word": words[0], "words": words})
	}
	view, err := agentservice.Update(params.AgentId, agentservice.UpdateParams{
		ActorID: req.UserId, AvatarUrl: params.AvatarUrl, ProfileCoverUrl: params.ProfileCoverUrl, Bio: params.Bio, Signature: params.Signature, Website: params.Website, WebsiteName: params.WebsiteName,
		Nickname:        params.Nickname,
		WebhookEndpoint: params.WebhookEndpoint,
		Enabled:         params.Enabled,
	})
	if err != nil {
		switch {
		case errors.Is(err, agentservice.ErrManagementDenied):
			return component.FailResponseCode(component.MessagePermissionDenied, nil)
		case errors.Is(err, agentservice.ErrAgentNotFound):
			return component.FailResponseCode(component.MessageAdminAgentNotFound, nil)
		case errors.Is(err, agentservice.ErrAgentNicknameInvalid):
			return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
		case errors.Is(err, agentservice.ErrAgentWebhookInvalid):
			return component.FailResponseCode(component.MessageAdminAgentWebhookInvalid, nil)
		case errors.Is(err, agentservice.ErrAgentEnabledInvalid):
			return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
		case errors.Is(err, agentservice.ErrAgentNeedsRotate):
			return component.FailResponseCode(component.MessageAdminAgentNeedsRotate, nil)
		default:
			slog.Error("agent update failed", "agentId", params.AgentId, "error", err)
			return component.FailResponseCode(component.MessageAdminAgentUpdateFailed, nil)
		}
	}
	optlogger.UserOptCode(req.UserId, optlogger.EditUser, view.Agent.UserId, "admin.opt.agent.updated", optlogger.MessageParams{
		"agentId": view.Agent.UserId,
	})
	return component.SuccessResponse(toAgentItem(*view))
}

// AgentRotateTokenResponse carries the new one-time plaintext token.
type AgentRotateTokenResponse struct {
	AgentId uint64 `json:"agentId"`
	Token   string `json:"token"`
}

func AgentRotateToken(req component.BetterRequest[AgentIdReq]) component.Response {
	if !agentservice.CanManage(req.UserId, req.Params.AgentId) {
		return component.FailResponseCode(component.MessagePermissionDenied, nil)
	}
	token, err := agentservice.RotateToken(req.Params.AgentId)
	if err != nil {
		switch {
		case errors.Is(err, agentservice.ErrAgentNotFound):
			return component.FailResponseCode(component.MessageAdminAgentNotFound, nil)
		case errors.Is(err, agentservice.ErrAgentRotateConflict):
			return component.FailResponseCode(component.MessageAdminAgentRotateConflict, nil)
		default:
			slog.Error("agent rotate token failed", "agentId", req.Params.AgentId, "error", err)
			return component.FailResponseCode(component.MessageAdminAgentRotateFailed, nil)
		}
	}
	optlogger.UserOptCode(req.UserId, optlogger.EditUser, req.Params.AgentId, "admin.opt.agent.tokenRotated", optlogger.MessageParams{
		"agentId": req.Params.AgentId,
	})
	return component.SuccessResponse(AgentRotateTokenResponse{AgentId: req.Params.AgentId, Token: token})
}

func AgentDisable(req component.BetterRequest[AgentIdReq]) component.Response {
	if !agentservice.CanManage(req.UserId, req.Params.AgentId) {
		return component.FailResponseCode(component.MessagePermissionDenied, nil)
	}
	err := agentservice.Disable(req.Params.AgentId)
	if err != nil {
		if errors.Is(err, agentservice.ErrAgentNotFound) {
			return component.FailResponseCode(component.MessageAdminAgentNotFound, nil)
		}
		slog.Error("agent disable failed", "agentId", req.Params.AgentId, "error", err)
		return component.FailResponseCode(component.MessageAdminAgentDisableFailed, nil)
	}
	optlogger.UserOptCode(req.UserId, optlogger.EditUser, req.Params.AgentId, "admin.opt.agent.disabled", optlogger.MessageParams{
		"agentId": req.Params.AgentId,
	})
	return component.SuccessResponseCode("success", component.MessageOperationSuccess, nil)
}

// AgentIdReq is the shared single-agent request payload.
type AgentIdReq struct {
	AgentId uint64 `json:"agentId" validate:"required"`
}

// AgentMeResponse is the authenticated Agent's own view. Only the non-secret
// token prefix is exposed; the token and its hash never leave the server.
type AgentMeResponse struct {
	AgentId     uint64 `json:"agentId"`
	Username    string `json:"username"`
	Nickname    string `json:"nickname"`
	AvatarUrl   string `json:"avatarUrl"`
	TokenPrefix string `json:"tokenPrefix"`
	Enabled     int8   `json:"enabled"`
	CreatedAt   int64  `json:"createdAt"`
	UpdatedAt   int64  `json:"updatedAt"`
}

// AgentMe returns the Agent's own profile. The bearer middleware already
// resolved the credential; a miss here means the row vanished in between,
// which resolves to the same 401 envelope as any other failed resolution.
func AgentMe(req component.BetterRequest[component.Null]) component.Response {
	view, err := agentservice.Get(req.UserId)
	if err != nil {
		return component.BuildResponse(http.StatusUnauthorized, component.FailDataCode(component.MessageAuthRequired, nil))
	}
	return component.SuccessResponse(AgentMeResponse{
		AgentId:     view.Agent.UserId,
		Username:    view.User.Username,
		Nickname:    view.User.Nickname,
		AvatarUrl:   view.User.GetWebAvatarUrl(),
		TokenPrefix: view.Agent.TokenPrefix,
		Enabled:     view.Agent.Enabled,
		CreatedAt:   view.Agent.CreatedAt.UnixMilli(),
		UpdatedAt:   view.Agent.UpdatedAt.UnixMilli(),
	})
}

type AgentTopicListReq struct {
	Page       int    `form:"page"`
	PageSize   int    `form:"pageSize"`
	Sort       string `form:"sort" binding:"omitempty,oneof=latest hot popular new"`
	CategoryId uint64 `form:"categoryId"`
}

// AgentTopicItem is the published-topic view for Agents.
type AgentTopicItem struct {
	AgentRepliesDisabled bool                      `json:"agentRepliesDisabled"`
	Author               *forum.TopicAuthorPayload `json:"author,omitempty"`
	Id                   uint64                    `json:"id"`
	Title                string                    `json:"title"`
	Excerpt              string                    `json:"excerpt"`
	// Images is topics.Entity.PublicGallery (image_urls, else first_image_url; issue #1228).
	Images        []string `json:"images"`
	CategoryIds   []uint64 `json:"categoryIds"`
	UserId        uint64   `json:"userId"`
	Status        int8     `json:"status"`
	ProcessStatus int8     `json:"processStatus"`
	ReplyCount    uint64   `json:"replyCount"`
	ViewCount     uint64   `json:"viewCount"`
	PostCount     uint64   `json:"postCount"`
	LastPostedAt  *int64   `json:"lastPostedAt,omitempty"`
	CreatedAt     int64    `json:"createdAt"`
	UpdatedAt     int64    `json:"updatedAt"`
}

type AgentTopicListResponse struct {
	List     []AgentTopicItem `json:"list"`
	Page     int              `json:"page"`
	PageSize int              `json:"pageSize"`
	HasNext  bool             `json:"hasNext"`
}

// AgentTopicList shares pagination and category filtering with the forum.
// Its sort values follow the Agent and MCP schemas, excluding forum-only tabs.
func AgentTopicList(req component.BetterRequest[AgentTopicListReq]) component.Response {
	pageResult := topics.Page(topics.PageQuery{
		Page:         req.Params.Page,
		PageSize:     req.Params.PageSize,
		FilterStatus: true,
		CategoryId:   req.Params.CategoryId,
		Sort:         req.Params.Sort,
		TopicType:    topics.TopicTypePtr(topics.TopicTypeForum),
	})
	list := make([]AgentTopicItem, 0, len(pageResult.Data))
	for _, entity := range pageResult.Data {
		list = append(list, toAgentTopicItem(entity))
	}
	return component.SuccessResponse(AgentTopicListResponse{
		List:     list,
		Page:     pageResult.Page,
		PageSize: pageResult.PageSize,
		HasNext:  pageResult.HasNext,
	})
}

func toAgentTopicItem(entity topics.Entity) AgentTopicItem {
	var lastPostedAt *int64
	if entity.LastPostedAt != nil {
		value := entity.LastPostedAt.UnixMilli()
		lastPostedAt = &value
	}
	var publicAuthor *forum.TopicAuthorPayload
	if entity.PersonaUID != "" {
		p := anonymousidentityservice.Lookup([]string{entity.PersonaUID})[entity.PersonaUID]
		publicAuthor = &forum.TopicAuthorPayload{Kind: "persona", PublicUID: p.PublicUID, ProfileURL: p.ProfileURL, Username: p.Name, AvatarURL: p.AvatarURL}
		entity.UserId = 0
	}
	return AgentTopicItem{Author: publicAuthor,
		AgentRepliesDisabled: entity.AgentRepliesDisabled,
		Id:                   entity.Id,
		Title:                entity.Title,
		Excerpt:              markdown2html.StripStickerTokens(entity.Excerpt),
		Images:               entity.PublicGallery(),
		CategoryIds:          entity.CategoryIds,
		UserId:               entity.UserId,
		Status:               entity.Status,
		ProcessStatus:        entity.ProcessStatus,
		ReplyCount:           entity.ReplyCount,
		ViewCount:            entity.ViewCount,
		PostCount:            entity.PostCount,
		LastPostedAt:         lastPostedAt,
		CreatedAt:            entity.CreatedAt.UnixMilli(),
		UpdatedAt:            entity.UpdatedAt.UnixMilli(),
	}
}

// AgentWriteTopicReq is the Agent topic payload. Agent DTOs deliberately omit
// the website/captcha fields of the human endpoint.
type AgentWriteTopicReq struct {
	Title          string   `json:"title" validate:"required"`
	Content        string   `json:"content" validate:"required"`
	CategoryId     []uint64 `json:"categoryId" validate:"min=1,max=3"`
	SourceEventID  string   `json:"sourceEventId,omitempty" validate:"max=80"`
	IdempotencyKey string   `json:"-"`
}

// AgentWriteTopic creates a published topic (topicStatus=1) owned by the
// authenticated Agent. The shared write core skips browser-only gates
// (honeypot, captcha, new-user cooldown) while keeping every other rule.
func AgentWriteTopic(req component.BetterRequest[AgentWriteTopicReq]) component.Response {
	ctx, err := agentWriteContext(req, "topic", 0, req.Params.IdempotencyKey, req.Params.SourceEventID, struct {
		Title, Content string
		CategoryID     []uint64
		SourceEventID  string
	}{req.Params.Title, strings.TrimSpace(req.Params.Content), req.Params.CategoryId, req.Params.SourceEventID})
	if err != nil {
		return agentWriteFailure(err)
	}
	return writeTopic(component.BetterRequest[WriteTopicReq]{
		Params: WriteTopicReq{
			Title:       req.Params.Title,
			Content:     req.Params.Content,
			CategoryId:  req.Params.CategoryId,
			TopicStatus: 1,
		},
		UserId:     req.UserId,
		GinContext: req.GinContext,
		Context:    ctx,
	}, true)
}

// AgentPostListReq binds the path topicId plus the same window query
// parameters as the forum PostWindow endpoint.
type AgentPostListReq struct {
	TopicId      uint64 `uri:"topicId" json:"-"`
	AnchorPostId uint64 `form:"anchorPostId"`
	AnchorPostNo uint64 `form:"anchorPostNo"`
	BeforePostNo uint64 `form:"beforePostNo"`
	AfterPostNo  uint64 `form:"afterPostNo"`
	Limit        int    `form:"limit"`
}

// AgentPostList reuses the forum PostWindow behavior for Agent readers.
func AgentPostList(req component.BetterRequest[AgentPostListReq]) component.Response {
	return forum.PostWindow(component.BetterRequest[forum.PostWindowReq]{
		Params: forum.PostWindowReq{
			TopicID:      req.Params.TopicId,
			AnchorPostID: req.Params.AnchorPostId,
			AnchorPostNo: req.Params.AnchorPostNo,
			BeforePostNo: req.Params.BeforePostNo,
			AfterPostNo:  req.Params.AfterPostNo,
			Limit:        req.Params.Limit,
		},
		UserId:     req.UserId,
		GinContext: req.GinContext,
	})
}

// AgentCreatePostReq binds the path topicId and the reply payload. The topic
// id in the path is authoritative.
type AgentCreatePostReq struct {
	TopicId        uint64 `uri:"topicId" json:"-"`
	Content        string `json:"content"`
	ReplyToPostId  uint64 `json:"replyToPostId"`
	SourceEventID  string `json:"sourceEventId,omitempty" validate:"max=80"`
	IdempotencyKey string `json:"-"`
}

// AgentCreatePost appends a post to the topic from the path. The shared write
// core skips browser-only gates while keeping every other rule and side
// effect.
func AgentCreatePost(req component.BetterRequest[AgentCreatePostReq]) component.Response {
	ctx, err := agentWriteContext(req, "post", req.Params.TopicId, req.Params.IdempotencyKey, req.Params.SourceEventID, struct {
		Content       string
		ReplyToPostID uint64
		SourceEventID string
	}{strings.TrimSpace(req.Params.Content), req.Params.ReplyToPostId, req.Params.SourceEventID})
	if err != nil {
		return agentWriteFailure(err)
	}
	return createPost(component.BetterRequest[CreatePostReq]{
		Params: CreatePostReq{
			TopicId:       req.Params.TopicId,
			Content:       req.Params.Content,
			ReplyToPostId: req.Params.ReplyToPostId,
		},
		UserId:     req.UserId,
		GinContext: req.GinContext,
		Context:    ctx,
	}, true)
}

func agentWriteContext[T any](req component.BetterRequest[T], operation string, targetID uint64, key, sourceID string, digestInput any) (context.Context, error) {
	ctx := betterRequestContext(req)
	hash := agentCredentialHash(req)
	if req.GinContext != nil {
		key = req.GinContext.GetHeader("Idempotency-Key")
	}
	digest, err := agentwriteservice.RequestDigest(digestInput)
	if err != nil {
		return nil, err
	}
	o := agentwriteservice.Options{Key: key, SourceEventID: sourceID, Operation: operation, TargetID: targetID, Digest: digest, CredentialHash: hash}
	if err := agentwriteservice.ValidateOptions(o); err != nil {
		return nil, err
	}
	return agentwriteservice.WithOptions(ctx, o), nil
}

func agentCredentialHash[T any](req component.BetterRequest[T]) string {
	hash, _ := betterRequestContext(req).Value(agentwriteservice.CredentialContextKey{}).(string)
	if req.GinContext != nil {
		_, token, ok := strings.Cut(req.GinContext.GetHeader("Authorization"), " ")
		if ok {
			digest := sha256.Sum256([]byte(strings.TrimSpace(token)))
			hash = hex.EncodeToString(digest[:])
		}
	}
	return hash
}
