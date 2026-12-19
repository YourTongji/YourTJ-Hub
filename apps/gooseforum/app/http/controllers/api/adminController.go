package api

import (
	"cmp"
	"context"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"net/url"
	"path/filepath"
	"slices"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/agentinstance"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/buildinfo"
	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/domainpolicy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/eventbus"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/headmarkup"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/imagepolicy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/jsonopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/llmprovider"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/markdown2html"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/randopt"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/ratelimit"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/securestore"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/datastruct"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/defaultconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/filemodel/filedata"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/badges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/category"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/dailyStats"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderationDecision"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderators"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/optRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/pageConfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/postRevisions"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/role"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topicCategoryIndex"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userActivities"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userStatistics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agenteventservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/badgeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/contentdeleteservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/dataservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/eventhandlers"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/filemigrateservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/fileusageservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/httpnotifyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/llmsservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/mailservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/moderationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/notificationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/oauthservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/optlogger"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/pointservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/publicationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/searchservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/stickerservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/storageservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/themeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/userservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	"github.com/gin-gonic/gin"
	"github.com/google/uuid"
	"github.com/samber/lo"
	"gorm.io/gorm"
)

type TrafficOverviewReq struct {
	StartDate string `json:"startDate"` // YYYY-MM-DD
	EndDate   string `json:"endDate"`   // YYYY-MM-DD
}

type DailyTraffic struct {
	Date              string `json:"date"`
	RegCount          int64  `json:"regCount"`
	TopicCount        int64  `json:"topicCount"`
	ReplyCount        int64  `json:"replyCount"`
	CourseReviewCount int64  `json:"courseReviewCount"`
}

func GetTrafficOverview(req component.BetterRequest[TrafficOverviewReq]) component.Response {
	startDate := req.Params.StartDate
	endDate := req.Params.EndDate

	if startDate == "" {
		// 保留既有的 8 个自然日缺省（今天 + 前 7 天）：内容贡献统计用 7 天，两者差异是
		// 有意的（issue #1166），不改动这个既有对外操作的缺省行为。
		startDate = time.Now().AddDate(0, 0, -7).Format("2006-01-02")
	}
	if endDate == "" {
		endDate = time.Now().Format("2006-01-02")
	}

	keys := []dailyStats.StatType{
		dailyStats.StatTypeRegCount,
		dailyStats.StatTypeTopicCount,
		dailyStats.StatTypeReplyCount,
		dailyStats.StatTypeCourseReviewCount,
	}

	stats, err := dailyStats.GetStatsInRange(keys, startDate, endDate)
	if err != nil {
		return component.FailResponseCode(component.MessageAdminStatsFetchFailed, nil)
	}

	// 按日期分组
	dailyMap := make(map[string]*DailyTraffic)

	// 初始化日期范围内的每一天
	curr, _ := time.Parse("2006-01-02", startDate)
	end, _ := time.Parse("2006-01-02", endDate)
	for !curr.After(end) {
		d := curr.Format("2006-01-02")
		dailyMap[d] = &DailyTraffic{Date: d}
		curr = curr.AddDate(0, 0, 1)
	}

	for _, s := range stats {
		dateStr := s.StatDate.Format("2006-01-02")
		if item, ok := dailyMap[dateStr]; ok {
			switch dailyStats.StatType(s.StatKey) {
			case dailyStats.StatTypeRegCount:
				item.RegCount = s.StatValue
			case dailyStats.StatTypeTopicCount:
				item.TopicCount = s.StatValue
			case dailyStats.StatTypeReplyCount:
				item.ReplyCount = s.StatValue
			case dailyStats.StatTypeCourseReviewCount:
				item.CourseReviewCount = s.StatValue
			}
		}
	}

	// 转换为数组并排序
	var result []*DailyTraffic
	curr, _ = time.Parse("2006-01-02", startDate)
	for !curr.After(end) {
		d := curr.Format("2006-01-02")
		result = append(result, dailyMap[d])
		curr = curr.AddDate(0, 0, 1)
	}

	return component.SuccessResponse(result)
}

type UserListReq struct {
	Username string `json:"username"`
	UserId   uint64 `json:"userId"`
	Email    string `json:"email"`
	Page     int    `json:"page"`
	PageSize int    `json:"pageSize"`
}

type UserItem struct {
	UserId   uint64 `json:"userId"`
	Username string `json:"username"`
	// Nickname 当前昵称；备注名显示 note(display name) 需要，无昵称时省略。
	Nickname       string                              `json:"nickname,omitempty"`
	AvatarUrl      string                              `json:"avatarUrl"`
	Email          string                              `json:"email"`
	Status         int8                                `json:"status"`
	ActorType      int8                                `json:"actorType"`
	Validate       int8                                `json:"validate"`
	Level          *xpservice.Level                    `json:"level,omitempty"`
	Prestige       int64                               `json:"prestige"`
	RoleList       []datastruct.Option[string, uint64] `json:"roleList"`
	RoleId         uint64                              `json:"roleId,omitempty"`
	CreateTime     string                              `json:"createTime"`
	LastActiveTime string                              `json:"lastActiveTime"`
	Badges         []badgeservice.UserBadge            `json:"badges"`
}

func UserList(req component.BetterRequest[UserListReq]) component.Response {
	var pageData = users.Page(users.PageQuery{
		Page:     req.Params.Page,
		PageSize: req.Params.PageSize,
		Username: req.Params.Username,
		UserId:   req.Params.UserId,
		Email:    req.Params.Email,
	})

	userIds := lo.Map(pageData.Data, func(item users.EntityComplete, _ int) uint64 {
		return item.Id
	})
	usList := userStatistics.GetByUserIds(userIds)
	usMap := lo.KeyBy(usList, func(v *userStatistics.Entity) uint64 {
		return v.UserId
	})
	roleEntityList := role.AllEffective()
	roleMap := lo.KeyBy(roleEntityList, func(v *role.Entity) uint64 {
		return v.Id
	})
	var levels map[uint64]xpservice.Level
	if economyconfig.Enabled() {
		var err error
		levels, err = xpservice.New(db.Connect()).PublicLevels(req.GinContext.Request.Context(), pageData.Data, time.Now())
		if err != nil {
			return component.FailResponseCode(component.MessageOperationFailed, nil)
		}
	}
	list := lo.Map(pageData.Data, func(t users.EntityComplete, _ int) UserItem {
		var current *xpservice.Level
		if level, ok := levels[t.Id]; ok {
			current = &level
		}
		var roleList []datastruct.Option[string, uint64]
		if roleEntity, ok := roleMap[t.RoleId]; ok {
			roleList = append(roleList, datastruct.Option[string, uint64]{
				Name:  roleEntity.RoleName,
				Value: roleEntity.Id,
			})
		}
		LastActiveTime := t.CreatedAt.Format(time.RFC3339)
		if usItem, ok := usMap[t.Id]; ok {
			LastActiveTime = usItem.LastActiveTime.Format(time.RFC3339)
		}
		return UserItem{
			UserId:         t.Id,
			AvatarUrl:      t.GetWebAvatarUrl(),
			Username:       t.Username,
			Nickname:       t.Nickname,
			Email:          t.Email,
			ActorType:      t.ActorType,
			Status:         t.IsFrozen,
			Validate:       t.IsActivated,
			Prestige:       economyconfig.LegacyPrestige(t.Prestige),
			Level:          current,
			RoleList:       roleList,
			RoleId:         t.RoleId,
			CreateTime:     t.CreatedAt.Format(time.RFC3339),
			LastActiveTime: LastActiveTime,
			Badges:         badgeservice.GetUserBadges(t.Id),
		}
	})
	return component.SuccessPage(
		list,
		pageData.Page,
		pageData.PageSize,
		pageData.Total,
	)
}

type BadgeSaveReq = badgeservice.Badge

func BadgeList(req component.BetterRequest[component.Null]) component.Response {
	return component.SuccessResponse(badgeservice.AllForAdmin())
}

func generateCustomBadgeCode() string {
	for range 16 {
		code := "custom_" + strings.ToLower(randopt.RandomString(10))
		if badges.GetByCode(code).Id == 0 {
			return code
		}
	}
	return fmt.Sprintf("custom_%x", time.Now().UnixNano())
}

func SaveBadge(req component.BetterRequest[BadgeSaveReq]) component.Response {
	params := req.Params
	params.Code = strings.TrimSpace(params.Code)
	params.Name = strings.TrimSpace(params.Name)
	if params.Name == "" {
		return component.FailResponseCode(component.MessageAdminBadgeNameRequired, nil)
	}
	if params.Type == "" {
		params.Type = badges.TypeCustom
	}
	if params.Type != badges.TypeSystem && params.Type != badges.TypeCustom {
		return component.FailResponseCode(component.MessageAdminBadgeTypeInvalid, nil)
	}
	if params.Code == "" {
		if params.Type == badges.TypeSystem {
			return component.FailResponseCode(component.MessageAdminBadgeCodeRequired, nil)
		}
		params.Code = generateCustomBadgeCode()
	}
	if params.GrantMode == "" {
		params.GrantMode = badges.GrantModeManual
	}
	if params.GrantMode != badges.GrantModeAuto && params.GrantMode != badges.GrantModeManual {
		return component.FailResponseCode(component.MessageAdminBadgeGrantModeInvalid, nil)
	}
	if params.IconType == "" {
		params.IconType = badges.IconTypeAsset
	}
	if params.Type == badges.TypeSystem {
		systemBadge := badgeservice.ResolveOne(params.Code)
		if systemBadge.Code == "" || systemBadge.Type != badges.TypeSystem {
			return component.FailResponseCode(component.MessageAdminBadgeSystemNotFound, nil)
		}
		params.GrantMode = systemBadge.GrantMode
	}

	entity := badges.GetByCode(params.Code)
	if entity.Id == 0 {
		entity.Code = params.Code
	}
	entity.Type = params.Type
	entity.GrantMode = params.GrantMode
	entity.Name = params.Name
	entity.Description = params.Description
	entity.IconType = params.IconType
	entity.IconKey = params.IconKey
	entity.IconURL = params.IconURL
	entity.Color = params.Color
	entity.Level = params.Level
	entity.IsEnabled = params.IsEnabled
	entity.IsWearable = params.IsWearable
	entity.SortOrder = params.SortOrder
	if err := badgeservice.SaveDefinition(req.GinContext.Request.Context(), &entity); err != nil {
		return component.FailResponseCode(component.MessageAdminBadgeSaveFailed, nil)
	}
	badgeservice.InvalidateDefinitions()
	userservice.ClearUserPublicProfileCache()
	return component.SuccessResponseCode("success", component.MessageOperationSuccess, nil)
}

type BadgeDeleteReq struct {
	Code string `json:"code"`
}

func DeleteBadge(req component.BetterRequest[BadgeDeleteReq]) component.Response {
	code := strings.TrimSpace(req.Params.Code)
	if code == "" {
		return component.FailResponseCode(component.MessageAdminBadgeCodeRequired, nil)
	}
	badge := badgeservice.ResolveOne(code)
	if badge.Type == badges.TypeSystem {
		return component.FailResponseCode(component.MessageAdminBadgeSystemDeleteBlock, nil)
	}
	if err := badgeservice.DeleteDefinition(req.GinContext.Request.Context(), code); err != nil {
		return component.FailResponseCode(component.MessageAdminBadgeDeleteFailed, nil)
	}
	badgeservice.InvalidateDefinitions()
	userservice.ClearUserPublicProfileCache()
	return component.SuccessResponseCode("success", component.MessageOperationSuccess, nil)
}

type UserBadgeOptionsReq struct {
	UserId uint64 `json:"userId"`
}

type UserBadgeOptionsResp struct {
	Options []badgeservice.Badge     `json:"options"`
	Active  []badgeservice.UserBadge `json:"active"`
}

func UserBadgeOptions(req component.BetterRequest[UserBadgeOptionsReq]) component.Response {
	return component.SuccessResponse(UserBadgeOptionsResp{
		Options: badgeservice.ManualGrantBadgesForAdmin(),
		Active:  badgeservice.GetUserBadges(req.Params.UserId),
	})
}

type SaveUserBadgesReq struct {
	UserId     uint64   `json:"userId"`
	BadgeCodes []string `json:"badgeCodes"`
}

func SaveUserBadges(req component.BetterRequest[SaveUserBadgesReq]) component.Response {
	userID := req.Params.UserId
	if userID == 0 {
		return component.FailResponseCode(component.MessageUserNotFound, nil)
	}
	allowed := lo.KeyBy(badgeservice.ManualGrantBadgesForAdmin(), func(item badgeservice.Badge) string { return item.Code })
	nextCodes := lo.Uniq(req.Params.BadgeCodes)
	nextSet := map[string]bool{}
	for _, code := range nextCodes {
		if _, ok := allowed[code]; !ok {
			continue
		}
		nextSet[code] = true
		_, _ = badgeservice.Grant(userID, code, userBadges.SourceManual, "管理员手动授予", req.UserId)
	}
	for _, active := range badgeservice.GetUserBadges(userID) {
		if active.Source != userBadges.SourceManual {
			continue
		}
		if !nextSet[active.Code] {
			_ = userBadges.Revoke(userID, active.Code)
		}
	}
	userservice.InvalidateUserPublicProfileCache(userID)
	return component.SuccessResponseCode("success", component.MessageOperationSuccess, nil)
}

type EditUserReq struct {
	UserId   uint64 `json:"userId"`
	Status   int8   `json:"status"`
	Validate int8   `json:"validate"`
	RoleId   uint64 `json:"roleId"`
}

func EditUser(req component.BetterRequest[EditUserReq]) component.Response {
	params := req.Params
	user, err := users.Get(params.UserId)
	if err != nil || user.Id == 0 {
		return component.FailResponseCode(component.MessageAdminTargetUserFetchFailed, nil)
	}
	// 机器人（Agent）账号不允许被授予任何角色（管理/版主等）。
	if user.IsBot() && params.RoleId != 0 {
		return component.FailResponseCode(component.MessageAdminAgentRoleNotAllowed, nil)
	}
	opt := false
	changes := make([]string, 0, 3)
	oldFrozen := user.IsFrozen
	oldActivated := user.IsActivated
	oldRoleID := user.RoleId
	if user.IsFrozen != params.Status {
		changes = append(changes, "status")
		user.IsFrozen = params.Status
		opt = true
	}
	if user.IsActivated != params.Validate {
		changes = append(changes, "activation")
		user.IsActivated = params.Validate
		opt = true
	}
	if user.RoleId != params.RoleId {
		changes = append(changes, "role")
		user.RoleId = params.RoleId
		opt = true
	}
	if opt {
		if err := userservice.UpdateUserFields(user.Id, map[string]any{
			"is_frozen":    user.IsFrozen,
			"is_activated": user.IsActivated,
			"role_id":      user.RoleId,
		}); err != nil {
			return component.FailResponseCode(component.MessageUserUpdateFailed, nil)
		}
		optlogger.UserOptCode(req.UserId, optlogger.EditUser, user.Id, "admin.opt.user.updated", optlogger.MessageParams{
			"userId":        user.Id,
			"changes":       changes,
			"oldFrozen":     oldFrozen,
			"newFrozen":     user.IsFrozen,
			"oldActivated":  oldActivated,
			"newActivated":  user.IsActivated,
			"oldRoleId":     oldRoleID,
			"newRoleId":     user.RoleId,
			"changedFields": strings.Join(changes, ", "),
		})
	}
	return component.SuccessResponseCode("success", component.MessageOperationSuccess, nil)
}

type TopicsListReq struct {
	Page     int    `form:"page"`
	PageSize int    `form:"pageSize"`
	Search   string `form:"search"`
	UserId   uint64 `form:"userId"`
	// AgentCommentDisabled 非空时按「Agent 评论策略」标记过滤（管理面板用）。
	AgentCommentDisabled *bool `form:"agentCommentDisabled"`
}

type TopicAdminBaseVo struct {
	Id            uint64   `json:"id"`
	Title         string   `json:"title"`
	Description   string   `json:"description"`
	CategoryId    []uint64 `json:"categoryId"`
	UserId        uint64   `json:"userId"`
	TopicStatus   int8     `json:"topicStatus"`
	ProcessStatus int8     `json:"processStatus"`
	CreatedAt     string   `json:"createdAt"`
	UpdatedAt     string   `json:"updatedAt"`
}

type TopicInfoAdminVo struct {
	TopicAdminBaseVo
	Username string `json:"username"`
	// Nickname 作者当前昵称；备注名显示 note(display name) 需要，无昵称时省略。
	Nickname      string `json:"nickname,omitempty"`
	UserAvatarUrl string `json:"userAvatarUrl"`
	ViewCount     uint64 `json:"viewCount"`
	ReplyCount    uint64 `json:"replyCount"`
	LikeCount     uint64 `json:"likeCount"`
	PinWeight     int    `json:"pinWeight"`
	// AgentCommentDisabled 该主题是否禁止 Agent 评论（Agent 评论策略面板）。
	AgentCommentDisabled bool `json:"agentCommentDisabled"`
}

type TopicSourceReq struct {
	TopicId uint64 `json:"topicId" validate:"required"`
}

type TopicSourceVo struct {
	TopicAdminBaseVo
	Content string `json:"content"`
}

func TopicsList(req component.BetterRequest[TopicsListReq]) component.Response {
	param := req.Params
	pageData := topics.PageForAdmin(topics.AdminPageQuery{Page: max(param.Page, 1), PageSize: param.PageSize, Search: param.Search, UserId: param.UserId, AgentCommentDisabled: param.AgentCommentDisabled})
	userIds := lo.Map(pageData.Data, func(t topics.Entity, _ int) uint64 {
		return t.UserId
	})
	userMap := users.GetMapByIds(userIds)
	return component.SuccessResponse(component.Page[TopicInfoAdminVo]{
		List: lo.Map(pageData.Data, func(t topics.Entity, _ int) TopicInfoAdminVo {
			username := ""
			nickname := ""
			userAvatarUrl := ""
			if user := userMap[t.UserId]; user != nil {
				username = user.Username
				nickname = user.Nickname
				userAvatarUrl = user.GetWebAvatarUrl()
			}
			if t.PersonaUID != "" {
				t.UserId = 0
				username = "匿名同学"
				nickname = ""
				userAvatarUrl = ""
			}
			// Description 只服务列表展示（line-clamp 摘要）；编辑器回填走 TopicSource，
			// 不能共用剥除，否则会静默丢掉正文里的 token。
			return TopicInfoAdminVo{
				TopicAdminBaseVo: TopicAdminBaseVo{
					Id:            t.Id,
					Title:         t.Title,
					Description:   markdown2html.StripStickerTokens(t.Excerpt),
					CategoryId:    t.CategoryIds,
					UserId:        t.UserId,
					TopicStatus:   t.Status,
					ProcessStatus: t.ProcessStatus,
					CreatedAt:     t.CreatedAt.Format(time.RFC3339),
					UpdatedAt:     t.UpdatedAt.Format(time.RFC3339),
				},
				Username:             username,
				Nickname:             nickname,
				UserAvatarUrl:        userAvatarUrl,
				ViewCount:            t.ViewCount,
				ReplyCount:           t.ReplyCount,
				LikeCount:            t.LikeCount,
				PinWeight:            t.PinWeight,
				AgentCommentDisabled: t.AgentCommentDisabled,
			}
		}),
		Page:    pageData.Page,
		Size:    pageData.PageSize,
		HasNext: pageData.HasNext,
	})
}

func TopicSource(req component.BetterRequest[TopicSourceReq]) component.Response {
	topic := topics.Get(req.Params.TopicId)
	if topic.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	firstPost := posts.Get(topic.FirstPostId)
	if firstPost.Id == 0 {
		firstPost, _ = posts.GetByTopicPostNoAtOrAfter(topic.Id, 1)
	}

	return component.SuccessResponse(TopicSourceVo{
		TopicAdminBaseVo: TopicAdminBaseVo{
			Id:          topic.Id,
			Title:       topic.Title,
			Description: topic.Excerpt,
			CategoryId:  topic.CategoryIds,
			UserId: func() uint64 {
				if topic.PersonaUID != "" {
					return 0
				}
				return topic.UserId
			}(),
			TopicStatus:   topic.Status,
			ProcessStatus: topic.ProcessStatus,
			CreatedAt:     topic.CreatedAt.Format(time.RFC3339),
			UpdatedAt:     topic.UpdatedAt.Format(time.RFC3339),
		},
		Content: firstPost.Content,
	})
}

type EditTopicReq struct {
	TopicId       uint64 `json:"topicId" validate:"required"`
	ProcessStatus int8   `json:"processStatus" validate:"oneof=0 1"` // 0正常 1封禁
}

type EditTopicPinReq struct {
	TopicId   uint64 `json:"topicId" validate:"required"`
	PinWeight int    `json:"pinWeight" validate:"min=0,max=1000000"`
}

type EditTopicCategoriesReq struct {
	TopicId    uint64   `json:"topicId" validate:"required"`
	CategoryId []uint64 `json:"categoryId" validate:"min=1,max=3"`
}

type DeleteTopicReq struct {
	TopicId uint64 `json:"topicId" validate:"required"`
	Reason  string `json:"reason" validate:"required,min=1,max=500"`
}

// DeletePostAsModeratorReq 管理端删除单个回复的请求。
type DeletePostAsModeratorReq struct {
	PostId uint64 `json:"postId" validate:"required"`
	Reason string `json:"reason" validate:"required,min=1,max=500"`
}

// DeletePostAsModerator 管理端治理删除单个回复：作者不可自行恢复，
// 记录审计日志与删除原因，并同步清理搜索/缓存/通知/附件。
func DeletePostAsModerator(req component.BetterRequest[DeletePostAsModeratorReq]) component.Response {
	if err := contentdeleteservice.DeletePostAsModerator(req.UserId, req.Params.PostId, req.Params.Reason); err != nil {
		return component.FailResponseError(err)
	}
	return component.SuccessResponseCode("操作成功", component.MessageOperationSuccess, nil)
}

// EditTopic updates topic moderation status.
func EditTopic(req component.BetterRequest[EditTopicReq]) component.Response {
	topic := topics.Get(req.Params.TopicId)
	if topic.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}

	if topic.ProcessStatus == req.Params.ProcessStatus {
		return component.SuccessResponseCode("操作成功", component.MessageOperationSuccess, nil)
	}

	if err := db.ConnectContext(requestContext(req.GinContext)).Transaction(func(tx *gorm.DB) error {
		// Keep the first-post authorization fence ahead of the topic lock,
		// matching event reads, source-linked replies and public edits.
		if topic.FirstPostId > 0 {
			if _, err := posts.GetUnscopedTx(tx, topic.FirstPostId); err != nil {
				return err
			}
		}
		if err := topics.UpdateProcessStatusTx(tx, topic.Id, req.Params.ProcessStatus); err != nil {
			return err
		}
		if req.Params.ProcessStatus != topics.ProcessStatusNormal {
			if err := agenteventservice.WithdrawContentTx(tx, topic.Id, 0); err != nil {
				return err
			}
		}
		if req.Params.ProcessStatus == topics.ProcessStatusNormal && topic.FirstPostId > 0 {
			p, err := posts.GetCurrentTx(tx, topic.FirstPostId)
			if err != nil {
				return err
			}
			if err := agenteventservice.CapturePublicTx(tx, &p); err != nil {
				return err
			}
		}
		return searchservice.EnqueueTopicSearchTask(tx, topic.Id)
	}); err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	topic.ProcessStatus = req.Params.ProcessStatus
	if topic.ProcessStatus == topics.ProcessStatusNormal {
		fileusageservice.PromotePendingTopicFiles(topic.Id, topic.FirstPostId)
	}

	// 记录操作日志
	statusCode := "unblocked"
	if req.Params.ProcessStatus == 1 {
		statusCode = "blocked"
	}
	optlogger.UserOptCode(req.UserId, optlogger.EditTopic, topic.Id, "admin.opt.topic.statusChanged", optlogger.MessageParams{
		"title":  topic.Title,
		"status": statusCode,
	})
	moderationservice.TopicStatusChanged(req.UserId, topic.Id, topic.Title, req.Params.ProcessStatus == 1)
	hotdataserve.InvalidateTopicListCacheForCategories(topic.CategoryIds...)
	// 封禁/解封不发布 Topic*Event，需同步清理 LLMS 公开投影缓存，避免封禁内容在 10s 窗口内继续导出。
	llmsservice.ClearCache()
	return component.SuccessResponseCode("操作成功", component.MessageOperationSuccess, nil)
}

// RestoreTopicReq 管理端恢复被治理删除话题的请求。
type RestoreTopicReq struct {
	TopicId uint64 `json:"topicId" validate:"required"`
}

// RestoreTopic 管理端恢复被治理删除（MODERATOR_REMOVED）的话题（review MEDIUM-2）。
// 管理端是治理删除的唯一恢复通道：作者不可恢复管理端删除；恢复后重建搜索索引、
// 清缓存、恢复附件可见性并写审计日志与埋点。
func RestoreTopic(req component.BetterRequest[RestoreTopicReq]) component.Response {
	if err := contentdeleteservice.RestoreTopicAsModerator(req.UserId, req.Params.TopicId); err != nil {
		return component.FailResponseError(err)
	}
	return component.SuccessResponseCode("操作成功", component.MessageContentRestoreSuccess, nil)
}

func DeleteTopic(req component.BetterRequest[DeleteTopicReq]) component.Response {
	// 用 UnscopedGet 读取：被管理端删除的话题 deleted_at 已置位，
	// 软删过滤的 Get 会返回空行，导致下方的幂等分支永远不可达（死代码）。
	// 必须先读到已删除行才能判断"重复删除直接成功"。
	topic := topics.UnscopedGet(req.Params.TopicId)
	if topic.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	// wiki 分站页面话题由 wiki 修订审核流程管理，禁止经论坛管理端删除，
	// 避免软删话题后残留 wiki_pages/wiki_page_revisions 孤儿页面。
	if topic.TopicType == topics.TopicTypeWiki {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}
	// 幂等：已处于管理端删除状态时直接成功，避免重复删除重置 deleted_at / 重复广播。
	if topic.VisibilityStatus == topics.VisibilityModeratorRemoved {
		return component.SuccessResponseCode("操作成功", component.MessageOperationSuccess, nil)
	}
	// 幂等：PURGED 是删除终态（MADR-0021，issue #555）：作者已永久删除的话题
	// 重复删除直接成功，不穿透 repo 层 sink-state 守卫返回笼统的「删除话题失败」
	// （与 DeletePostAsModerator 对 PURGED 的幂等语义对齐，review should）。
	if topic.RetentionStatus == topics.RetentionPurged {
		return component.SuccessResponseCode("操作成功", component.MessageOperationSuccess, nil)
	}

	reason := strings.TrimSpace(req.Params.Reason)
	if reason == "" {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}
	// 管理端治理删除：双状态机 MODERATOR_REMOVED + ContentDeletedEvent。
	// 不硬删 topic_category_index：版主日志/举报的按分类作用域查询依赖该索引定位话题，
	// 且公开列表已按 visibility_status=ACTIVE 过滤，删除话题不会因此出现在分类页。
	if err := contentdeleteservice.DeleteTopicAs(topic, req.UserId, topics.VisibilityModeratorRemoved, reason); err != nil {
		return component.FailResponseError(err)
	}
	return component.SuccessResponseCode("操作成功", component.MessageOperationSuccess, nil)
}

func EditTopicPin(req component.BetterRequest[EditTopicPinReq]) component.Response {
	topic := topics.Get(req.Params.TopicId)
	if topic.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	if topic.PinWeight == req.Params.PinWeight {
		return component.SuccessResponseCode("操作成功", component.MessageOperationSuccess, nil)
	}
	oldPinWeight := topic.PinWeight
	if err := topics.UpdatePinWeight(topic.Id, req.Params.PinWeight); err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	hotdataserve.InvalidateTopicListCacheForCategories(topic.CategoryIds...)
	optlogger.UserOptCode(req.UserId, optlogger.EditTopic, topic.Id, "admin.opt.topic.pinWeightChanged", optlogger.MessageParams{
		"title":        topic.Title,
		"oldPinWeight": oldPinWeight,
		"pinWeight":    req.Params.PinWeight,
	})
	return component.SuccessResponseCode("操作成功", component.MessageOperationSuccess, nil)
}

// EditTopicCategories updates topic categories.
func EditTopicCategories(req component.BetterRequest[EditTopicCategoriesReq]) component.Response {
	categoryIds := lo.Uniq(req.Params.CategoryId)
	if len(categoryIds) == 0 {
		return component.FailResponseCode(component.MessageAdminTopicCategoryRequired, nil)
	}
	if len(categoryIds) > 3 {
		return component.FailResponseCode(component.MessageAdminTopicCategoryTooMany, nil)
	}
	for _, categoryId := range categoryIds {
		if categoryId == 0 || category.Get(categoryId).Id == 0 {
			return component.FailResponseCode(component.MessageAdminCategoryNotFound, nil)
		}
	}

	topic := topics.Get(req.Params.TopicId)
	if topic.Id == 0 {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}

	oldCategoryIds := append([]uint64(nil), topic.CategoryIds...)
	topic.CategoryIds = categoryIds
	if err := db.ConnectContext(requestContext(req.GinContext)).Transaction(func(tx *gorm.DB) error {
		if err := topics.UpdateCategoryIDsTx(tx, topic.Id, categoryIds); err != nil {
			return err
		}
		if err := topicCategoryIndex.ReplaceTopicCategoriesTx(tx, topic.Id, categoryIds); err != nil {
			return err
		}
		return searchservice.EnqueueTopicSearchTask(tx, topic.Id)
	}); err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	optlogger.UserOptCode(req.UserId, optlogger.EditTopic, topic.Id, "admin.opt.topic.categoriesChanged", optlogger.MessageParams{
		"title":          topic.Title,
		"oldCategoryIds": oldCategoryIds,
		"categoryIds":    categoryIds,
	})
	hotdataserve.InvalidateTopicListCacheForCategories(append(oldCategoryIds, categoryIds...)...)
	// 分类变更不发布事件，同步清理 LLMS 投影缓存（投影内嵌 Categories 列表）。
	llmsservice.ClearCache()
	return component.SuccessResponseCode("操作成功", component.MessageOperationSuccess, nil)
}

type PermissionListReq struct {
}

func GetPermissionList(req component.BetterRequest[PermissionListReq]) component.Response {
	res := permission.BuildOptions(component.RequestLang(req.GinContext))
	return component.SuccessResponse(res)
}

type GetAllRoleItemReq struct {
}

func GetAllRoleItem(req component.BetterRequest[GetAllRoleItemReq]) component.Response {
	res := lo.Map(role.AllEffective(), func(t *role.Entity, _ int) datastruct.Option[string, uint64] {
		return datastruct.Option[string, uint64]{Name: t.RoleName, Label: t.RoleName, Value: t.Id}
	})
	return component.SuccessResponse(res)
}

type RoleListReq struct {
}

type RoleItem struct {
	RoleId      uint64           `json:"roleId"`
	RoleName    string           `json:"roleName"`
	Effective   int              `json:"effective"`
	Permissions []PermissionItem `json:"permissions"`
	CreateTime  string           `json:"createTime"`
}

type PermissionItem struct {
	Id   uint64 `json:"id"`
	Name string `json:"name"`
}

func RoleList(req component.BetterRequest[RoleListReq]) component.Response {
	lang := component.RequestLang(req.GinContext)
	pageData := role.Page(role.PageQuery{})
	roleIds := lo.Map(pageData.Data, func(t role.Entity, _ int) uint64 {
		return t.Id
	})
	rpGroup := make(map[uint64][]uint64)
	if len(roleIds) > 0 {
		rpGroup = rolePermissionRs.GetRsGroupByRoleIds(roleIds)
	}
	list := lo.Map(pageData.Data, func(t role.Entity, _ int) RoleItem {
		pList, ok := rpGroup[t.Id]
		permissionItemList := make([]PermissionItem, 0)
		if ok {
			permissionItemList = lo.Map(pList, func(t uint64, _ int) PermissionItem {
				p := permission.Enum(t)
				return PermissionItem{Id: p.Id(), Name: p.LocalizedName(lang)}
			})
		}
		return RoleItem{
			RoleId:      t.Id,
			RoleName:    t.RoleName,
			Effective:   t.Effective,
			Permissions: permissionItemList,
			CreateTime:  t.CreatedAt.Format(time.RFC3339),
		}
	})

	return component.SuccessPage(
		list,
		pageData.Page,
		pageData.PageSize,
		pageData.Total,
	)
}

type RoleSaveReq struct {
	Id          uint     `json:"id"`
	RoleName    string   `json:"roleName" validate:"required"`
	Permissions []uint64 `json:"permissions" validate:"required,min=1,max=100"`
}

func RoleSave(req component.BetterRequest[RoleSaveReq]) component.Response {
	var roleEntity role.Entity
	if req.Params.Id > 0 {
		roleEntity = role.Get(req.Params.Id)
	} else {
		roleEntity = role.Entity{
			Effective: 1,
		}
	}
	roleEntity.RoleName = req.Params.RoleName
	if err := role.SaveOrCreateById(&roleEntity); err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}

	rsList := rolePermissionRs.GetRsByRoleId(roleEntity.Id)
	canUpdateMap := lo.SliceToMap(req.Params.Permissions, func(id uint64) (uint64, bool) {
		return id, true
	})

	// 更新数据
	for _, item := range rsList {
		item.Effective = 0
		if _, ok := canUpdateMap[item.PermissionId]; ok {
			item.Effective = 1
			// 如果已经存在，从 map 中删除，避免重复插入
			delete(canUpdateMap, item.PermissionId)
		}
		rolePermissionRs.SaveOrCreateById(item)
	}
	// 插入新的条目
	for id := range canUpdateMap {
		rsItem := rolePermissionRs.Entity{
			RoleId:       roleEntity.Id,
			PermissionId: id,
			Effective:    1,
		}
		rolePermissionRs.SaveOrCreateById(&rsItem)
	}
	permission.InvalidateRole(roleEntity.Id)

	return component.SuccessResponse(true)
}

type RoleSaveDel struct {
	Id uint `json:"id"`
}

func RoleDel(req component.BetterRequest[RoleSaveDel]) component.Response {
	roleEntity := role.Get(req.Params.Id)
	if roleEntity.Id == 0 {
		return component.FailResponseCode(component.MessageAdminRoleNotFound, nil)
	}
	rsList := rolePermissionRs.GetRsByRoleId(roleEntity.Id)
	// 删除
	lo.ForEach(rsList, func(item *rolePermissionRs.Entity, _ int) {
		rolePermissionRs.DeleteEntity(item)
	})
	role.DeleteEntity(&roleEntity)
	permission.InvalidateRole(roleEntity.Id)
	return component.SuccessResponse(true)
}

type OptRecordPageReq struct {
	Page       int    `json:"page"`
	PageSize   int    `json:"pageSize"`
	OptUserId  uint64 `json:"optUserId"`
	OptType    int    `json:"optType"`
	TargetType int    `json:"targetType"`
	TargetId   int    `json:"targetId"`
}

func OptRecordPage(req component.BetterRequest[OptRecordPageReq]) component.Response {
	pageData := optRecord.Page(optRecord.PageQuery{
		Page:       req.Params.Page,
		PageSize:   component.BoundPageSizeWithRange(req.Params.PageSize, 10, 50),
		OptUserId:  req.Params.OptUserId,
		OptType:    req.Params.OptType,
		TargetType: req.Params.TargetType,
		TargetId:   req.Params.TargetId,
	})
	return component.SuccessPage(
		lo.Map(pageData.Data, func(item optRecord.Entity, _ int) optRecord.Entity {
			return item
		}),
		pageData.Page,
		pageData.PageSize,
		pageData.Total,
	)
}

type FileResourcePageReq struct {
	Page     int `json:"page"`
	PageSize int `json:"pageSize"`
}

type FileResourceItem struct {
	filedata.FileResource
	UploaderUsername string `json:"uploaderUsername"`
}

func FileResourcePage(req component.BetterRequest[FileResourcePageReq]) component.Response {
	pageData := filedata.FileResourcePage(req.Params.Page, component.BoundPageSizeWithRange(req.Params.PageSize, 10, 50))
	return component.SuccessPage(
		lo.Map(pageData.List, func(item filedata.FileResource, _ int) FileResourceItem {
			item.UserId = 0
			return FileResourceItem{FileResource: item, UploaderUsername: ""}
		}),
		pageData.Page,
		pageData.PageSize,
		pageData.MaxId,
	)
}

type CategoryListReq struct {
	Page     int `json:"page"`
	PageSize int `json:"pageSize"`
}

type CategoryItem struct {
	Id         uint64                  `json:"id"`
	Category   string                  `json:"category"`
	Desc       string                  `json:"desc"`
	Icon       string                  `json:"icon"`
	Color      string                  `json:"color"`
	Slug       string                  `json:"slug"`
	Sort       int                     `json:"sort"`
	Moderators []CategoryModeratorItem `json:"moderators"`
}

type CategoryModeratorItem struct {
	Id       uint64 `json:"id"`
	UserId   uint64 `json:"userId"`
	Username string `json:"username"`
	// Nickname 当前昵称；备注名显示 note(display name) 需要，无昵称时省略。
	Nickname  string `json:"nickname,omitempty"`
	AvatarUrl string `json:"avatarUrl"`
	Status    int    `json:"status"`
}

// GetCategoryList 获取分类列表
func GetCategoryList(req component.BetterRequest[CategoryListReq]) component.Response {
	categories := category.All()
	categoryIds := lo.Map(categories, func(item *category.Entity, _ int) uint64 {
		return item.Id
	})
	moderatorList := moderators.GetByCategoryIds(categoryIds)
	moderatorUserIds := lo.Uniq(lo.Map(moderatorList, func(item *moderators.Entity, _ int) uint64 {
		return item.UserId
	}))
	userMap := users.GetMapByIds(moderatorUserIds)
	moderatorGroup := lo.GroupBy(moderatorList, func(item *moderators.Entity) uint64 {
		return item.ScopeId
	})

	return component.SuccessResponse(lo.Map(categories, func(t *category.Entity, _ int) CategoryItem {
		return CategoryItem{
			Id:         t.Id,
			Category:   t.Name,
			Desc:       t.Desc,
			Icon:       t.Icon,
			Color:      t.Color,
			Slug:       t.Slug,
			Sort:       t.Sort,
			Moderators: buildCategoryModeratorItems(moderatorGroup[t.Id], userMap),
		}
	}))
}

func buildCategoryModeratorItems(moderatorList []*moderators.Entity, userMap map[uint64]*users.EntityComplete) []CategoryModeratorItem {
	return lo.Map(moderatorList, func(item *moderators.Entity, _ int) CategoryModeratorItem {
		user := userMap[item.UserId]
		username := ""
		nickname := ""
		avatarURL := ""
		if user != nil {
			username = user.Username
			nickname = user.Nickname
			avatarURL = user.GetWebAvatarUrl()
		}
		return CategoryModeratorItem{
			Id:        item.Id,
			UserId:    item.UserId,
			Username:  username,
			Nickname:  nickname,
			AvatarUrl: avatarURL,
			Status:    item.Status,
		}
	})
}

type AddCategoryModeratorReq struct {
	CategoryId uint64 `json:"categoryId" validate:"required"`
	UserId     uint64 `json:"userId"`
	Username   string `json:"username"`
}

type ModeratorUserReq struct {
	UserId   uint64 `json:"userId"`
	Username string `json:"username"`
}

func resolveModeratorUser(params ModeratorUserReq) (users.EntityComplete, bool) {
	if params.UserId != 0 {
		user, err := users.Get(params.UserId)
		return user, err == nil && user.Id != 0
	}
	username := strings.TrimSpace(params.Username)
	if username == "" {
		return users.EntityComplete{}, false
	}
	user, err := users.GetByUsername(username)
	return user, err == nil && user.Id != 0
}

func AddCategoryModerator(req component.BetterRequest[AddCategoryModeratorReq]) component.Response {
	categoryEntity := category.Get(req.Params.CategoryId)
	if categoryEntity.Id == 0 {
		return component.FailResponseCode(component.MessageAdminCategoryNotFound, nil)
	}
	if req.Params.UserId == 0 && strings.TrimSpace(req.Params.Username) == "" {
		return component.FailResponseCode(component.MessageAdminModeratorUserRequired, nil)
	}
	user, ok := resolveModeratorUser(ModeratorUserReq{UserId: req.Params.UserId, Username: req.Params.Username})
	if !ok {
		return component.FailResponseCode(component.MessageAdminModeratorUserNotFound, nil)
	}
	// 机器人（Agent）账号不允许成为版主。
	if user.IsBot() {
		return component.FailResponseCode(component.MessageAdminAgentRoleNotAllowed, nil)
	}

	entity := moderators.GetByUserScope(user.Id, moderators.ScopeCategory, categoryEntity.Id)
	entity.UserId = user.Id
	entity.ScopeType = moderators.ScopeCategory
	entity.ScopeId = categoryEntity.Id
	entity.Status = moderators.StatusEnabled
	if entity.CreatedBy == 0 {
		entity.CreatedBy = req.UserId
	}
	if err := moderators.Save(&entity); err != nil {
		slog.Error("save category moderator failed", "categoryId", categoryEntity.Id, "userId", user.Id, "err", err)
		return component.FailResponse()
	}
	moderationservice.Invalidate()
	optlogger.UserOptCode(req.UserId, optlogger.EditCategory, categoryEntity.Id, "admin.opt.category.moderatorAdded", optlogger.MessageParams{
		"categoryId":   categoryEntity.Id,
		"categoryName": categoryEntity.Name,
		"userId":       user.Id,
		"username":     user.Username,
	})
	return component.SuccessResponse(true)
}

func GetGlobalModeratorList(req component.BetterRequest[struct{}]) component.Response {
	moderatorList := moderators.GetByScope(moderators.ScopeGlobal, 0)
	moderatorUserIds := lo.Uniq(lo.Map(moderatorList, func(item *moderators.Entity, _ int) uint64 {
		return item.UserId
	}))
	userMap := users.GetMapByIds(moderatorUserIds)
	return component.SuccessResponse(buildCategoryModeratorItems(moderatorList, userMap))
}

func AddGlobalModerator(req component.BetterRequest[ModeratorUserReq]) component.Response {
	if req.Params.UserId == 0 && strings.TrimSpace(req.Params.Username) == "" {
		return component.FailResponseCode(component.MessageAdminModeratorUserRequired, nil)
	}
	user, ok := resolveModeratorUser(req.Params)
	if !ok {
		return component.FailResponseCode(component.MessageAdminModeratorUserNotFound, nil)
	}
	// 机器人（Agent）账号不允许成为版主。
	if user.IsBot() {
		return component.FailResponseCode(component.MessageAdminAgentRoleNotAllowed, nil)
	}
	entity := moderators.GetByUserScope(user.Id, moderators.ScopeGlobal, 0)
	entity.UserId = user.Id
	entity.ScopeType = moderators.ScopeGlobal
	entity.ScopeId = 0
	entity.Status = moderators.StatusEnabled
	if entity.CreatedBy == 0 {
		entity.CreatedBy = req.UserId
	}
	if err := moderators.Save(&entity); err != nil {
		slog.Error("save global moderator failed", "userId", user.Id, "err", err)
		return component.FailResponse()
	}
	moderationservice.Invalidate()
	return component.SuccessResponse(true)
}

func DeleteGlobalModerator(req component.BetterRequest[struct {
	Id uint64 `json:"id" validate:"required"`
}]) component.Response {
	entity := moderators.Get(req.Params.Id)
	if entity.Id == 0 || entity.ScopeType != moderators.ScopeGlobal {
		return component.FailResponseCode(component.MessageAdminModeratorNotFound, nil)
	}
	if err := moderators.Delete(&entity); err != nil {
		slog.Error("delete global moderator failed", "moderatorId", entity.Id, "err", err)
		return component.FailResponse()
	}
	moderationservice.Invalidate()
	return component.SuccessResponse(true)
}

func DeleteCategoryModerator(req component.BetterRequest[struct {
	Id uint64 `json:"id" validate:"required"`
}]) component.Response {
	entity := moderators.Get(req.Params.Id)
	if entity.Id == 0 || entity.ScopeType != moderators.ScopeCategory {
		return component.FailResponseCode(component.MessageAdminModeratorNotFound, nil)
	}
	categoryEntity := category.Get(entity.ScopeId)
	if err := moderators.Delete(&entity); err != nil {
		slog.Error("delete category moderator failed", "moderatorId", entity.Id, "err", err)
		return component.FailResponse()
	}
	moderationservice.Invalidate()
	optlogger.UserOptCode(req.UserId, optlogger.EditCategory, entity.ScopeId, "admin.opt.category.moderatorRemoved", optlogger.MessageParams{
		"categoryId":   entity.ScopeId,
		"categoryName": categoryEntity.Name,
		"userId":       entity.UserId,
	})
	return component.SuccessResponse(true)
}

type CategorySaveReq struct {
	Id       uint64 `json:"id"`
	Category string `json:"category" validate:"required"`
	Desc     string `json:"desc"`
	Icon     string `json:"icon"`
	Color    string `json:"color"`
	Slug     string `json:"slug"`
	Sort     int    `json:"sort"`
}

// SaveCategory 保存分类
func SaveCategory(req component.BetterRequest[CategorySaveReq]) component.Response {
	if len(strings.TrimSpace(req.Params.Category)) == 0 {
		return component.FailResponseCode(component.MessageAdminCategoryRequired, nil)
	}

	entity := category.Get(req.Params.Id)
	if req.Params.Id != 0 && entity.Id == 0 {
		return component.FailResponseCode(component.MessageAdminCategoryDataNotFound, nil)
	}
	entity.Name = req.Params.Category
	entity.Desc = req.Params.Desc
	entity.Icon = req.Params.Icon
	entity.Color = req.Params.Color
	entity.Slug = req.Params.Slug
	entity.Sort = req.Params.Sort

	if err := db.ConnectContext(requestContext(req.GinContext)).Transaction(func(tx *gorm.DB) error {
		if err := category.SaveTx(tx, &entity); err != nil {
			return err
		}
		return searchservice.EnqueueCategorySearchTask(tx, entity.Id)
	}); err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	hotdataserve.ClearCategoryCache()
	return component.SuccessResponse(true)
}

// DeleteCategory 删除分类
func DeleteCategory(req component.BetterRequest[struct {
	Id uint64 `json:"id"`
}]) component.Response {
	entity := category.Get(req.Params.Id)
	if entity.Id == 0 {
		return component.FailResponseCode(component.MessageAdminCategoryNotFound, nil)
	}
	if category.Count() == 1 {
		return component.FailResponseCode(component.MessageAdminCategoryKeepOne, nil)
	}
	if topicCategoryIndex.GetOneByCategoryId(entity.Id).Id > 0 {
		return component.FailResponseCode(component.MessageAdminCategoryHasTopics, nil)
	}
	if err := db.ConnectContext(requestContext(req.GinContext)).Transaction(func(tx *gorm.DB) error {
		if err := category.DeleteTx(tx, &entity); err != nil {
			return err
		}
		return searchservice.EnqueueCategorySearchTask(tx, entity.Id)
	}); err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	hotdataserve.ClearCategoryCache()
	return component.SuccessResponse(true)
}

func GetFriendLinks(req component.BetterRequest[component.Null]) component.Response {
	res := pageConfig.GetConfigByPageType(pageConfig.FriendShipLinks, defaultconfig.GetDefaultFriendLinksConfig())
	normalizeFriendLinks(res)
	return component.SuccessResponse(res)
}

type SaveFriendLinksReq struct {
	LinksInfo []pageConfig.FriendLinksGroup `json:"linksInfo"`
}

// SaveFriendLinks 保存友情链接：外链与 logo URL 经字段策略校验后落库。
func SaveFriendLinks(req component.BetterRequest[SaveFriendLinksReq]) component.Response {
	normalizeFriendLinks(req.Params.LinksInfo)
	if field := validateFriendLinksURLs(req.Params.LinksInfo); field != "" {
		return component.FailResponseCode(component.MessageAdminUrlInvalid, component.MessageParams{"field": field})
	}
	return savePageConfig(pageConfig.FriendShipLinks, req.Params.LinksInfo, hotdataserve.ClearFriendLinksConfigCache)
}

func normalizeFriendLinks(groups []pageConfig.FriendLinksGroup) {
	for i := range groups {
		if groups[i].Links == nil {
			groups[i].Links = []pageConfig.LinkItem{}
		}
	}
}

// GetSponsors 获取赞助商配置
func GetSponsors(req component.BetterRequest[component.Null]) component.Response {
	res := pageConfig.GetConfigByPageType(pageConfig.SponsorsPage, defaultconfig.GetDefaultSponsorsConfig())
	fillSponsorsConfigDefaults(&res)
	return component.SuccessResponse(res)
}

type SaveSponsorsReq struct {
	SponsorsInfo pageConfig.SponsorsConfig `json:"sponsorsInfo"`
}

// SaveSponsors 保存赞助商配置：外链、头像与联系按钮 URL 经字段策略校验后落库。
func SaveSponsors(req component.BetterRequest[SaveSponsorsReq]) component.Response {
	config := req.Params.SponsorsInfo
	fillSponsorsConfigDefaults(&config)
	if field := validateSponsorsURLs(&config); field != "" {
		return component.FailResponseCode(component.MessageAdminUrlInvalid, component.MessageParams{"field": field})
	}
	return savePageConfig(pageConfig.SponsorsPage, config, hotdataserve.ClearSponsorsConfigCache)
}

func fillSponsorsConfigDefaults(config *pageConfig.SponsorsConfig) {
	defaultConfig := defaultconfig.GetDefaultSponsorsConfig()
	if config.Sponsors.Level0 == nil {
		config.Sponsors.Level0 = []pageConfig.SponsorItem{}
	}
	if config.Sponsors.Level1 == nil {
		config.Sponsors.Level1 = []pageConfig.SponsorItem{}
	}
	if config.Sponsors.Level2 == nil {
		config.Sponsors.Level2 = []pageConfig.SponsorItem{}
	}
	if config.Sponsors.Level3 == nil {
		config.Sponsors.Level3 = []pageConfig.SponsorItem{}
	}
	if config.Content.Title == "" {
		config.Content.Title = defaultConfig.Content.Title
	}
	if config.Content.Description == "" {
		config.Content.Description = defaultConfig.Content.Description
	}
	if config.Contact.Title == "" {
		config.Contact.Title = defaultConfig.Contact.Title
	}
	if config.Contact.Description == "" {
		config.Contact.Description = defaultConfig.Contact.Description
	}
	if config.Contact.ButtonText == "" {
		config.Contact.ButtonText = defaultConfig.Contact.ButtonText
	}
	if config.Contact.ButtonLink == "" {
		config.Contact.ButtonLink = defaultConfig.Contact.ButtonLink
	}
	if config.Rules == nil {
		config.Rules = defaultConfig.Rules
	}
}

// GetSiteSettings 获取站点设置
func GetSiteSettings(req component.BetterRequest[component.Null]) component.Response {
	defaultSettings := defaultconfig.GetDefaultSiteSettingsConfig()
	res := pageConfig.GetSiteSettingsConfig(defaultSettings)
	return component.SuccessResponse(res)
}

func ServerVersion(req component.BetterRequest[component.Null]) component.Response {
	return component.SuccessResponse(buildinfo.Get())
}

type SaveSiteSettingsReq struct {
	Settings pageConfig.SiteSettingsConfig `json:"settings"`
}

// SaveSiteSettings 保存站点设置：站点 URL 与 logo URL 经字段策略校验后落库；
// 外链免确认白名单经 domainpolicy 归一化（小写、去重、去空行），含非法条目
// 时整单拒绝、绝不落库（issue #1200）；自定义 head 片段经 headmarkup 净化，
// 只保留可进 <head> 的元素，结构标签与外壳自有标签（issue #1244）落库即被剥离。
func SaveSiteSettings(req component.BetterRequest[SaveSiteSettingsReq]) component.Response {
	settings := req.Params.Settings
	if field := validateSiteSettingsURLs(&settings); field != "" {
		return component.FailResponseCode(component.MessageAdminUrlInvalid, component.MessageParams{"field": field})
	}
	// 部署期间仍打开的旧管理端页面不会提交 trustedExternalDomains：JSON 里键缺失
	// 时切片为 nil（显式空数组则是非 nil 空切片）。缺失按「保留现有清单」处理，
	// 避免一次无关的站点设置保存静默停用白名单；显式空数组仍是清空操作。
	if settings.TrustedExternalDomains == nil {
		settings.TrustedExternalDomains = pageConfig.GetSiteSettingsConfig(defaultconfig.GetDefaultSiteSettingsConfig()).TrustedExternalDomains
	}
	kept, dropped := domainpolicy.CanonicalizeList(settings.TrustedExternalDomains)
	if len(dropped) > 0 {
		return component.FailResponseCode(component.MessageAdminExternalDomainInvalid, component.MessageParams{"domain": strings.TrimSpace(dropped[0])})
	}
	settings.TrustedExternalDomains = kept
	settings.ExternalLinks = headmarkup.Sanitize(settings.ExternalLinks)
	return savePageConfig(pageConfig.SiteSettings, settings, func() {
		hotdataserve.ClearSiteSettingsConfigCache()
		oauthservice.RefreshOAuthProviders()
		llmsservice.ClearCache()
	})
}

func GetSiteChrome(req component.BetterRequest[component.Null]) component.Response {
	config := pageConfig.GetConfigByPageType(pageConfig.SiteChrome, defaultconfig.GetDefaultSiteChromeConfig())
	return component.SuccessResponse(config)
}

type SaveSiteChromeReq struct {
	Settings pageConfig.SiteChromeConfig `json:"settings"`
}

// SaveSiteChrome 保存站点 chrome：导航/footer 链接与品牌图 URL 经字段策略校验后落库。
func SaveSiteChrome(req component.BetterRequest[SaveSiteChromeReq]) component.Response {
	settings := req.Params.Settings
	if field := validateSiteChromeURLs(&settings); field != "" {
		return component.FailResponseCode(component.MessageAdminUrlInvalid, component.MessageParams{"field": field})
	}
	return savePageConfig(pageConfig.SiteChrome, settings, hotdataserve.ClearSiteChromeConfigCache)
}

func GetSiteTheme(req component.BetterRequest[component.Null]) component.Response {
	return component.SuccessResponse(themeservice.LoadConfig())
}

type SaveSiteThemeReq struct {
	Settings pageConfig.SiteThemeConfig `json:"settings" validate:"required"`
}

func SaveSiteTheme(req component.BetterRequest[SaveSiteThemeReq]) component.Response {
	config := themeservice.LoadConfig()
	config.Prepublish = &pageConfig.SiteThemePrepublish{
		Enabled:   req.Params.Settings.Enabled,
		Themes:    themeservice.CloneDefinitions(req.Params.Settings.Themes),
		UpdatedAt: time.Now().Format(time.RFC3339),
	}
	config = themeservice.NormalizeConfig(config)
	savePageConfig(pageConfig.SiteTheme, config, themeservice.ClearCaches)
	return component.SuccessResponse(config)
}

func PublishSiteTheme(req component.BetterRequest[component.Null]) component.Response {
	config := themeservice.LoadConfig()
	if config.Prepublish == nil {
		return component.SuccessResponse(config)
	}
	now := time.Now().Format(time.RFC3339)
	config.Enabled = config.Prepublish.Enabled
	config.Themes = themeservice.CloneDefinitions(config.Prepublish.Themes)
	config.PublishedAt = now
	config.Prepublish = nil
	config = themeservice.NormalizeConfig(config)
	savePageConfig(pageConfig.SiteTheme, config, themeservice.ClearCaches)
	return component.SuccessResponse(config)
}

// GetMailSettings 获取邮件设置：仅回显是否已配置密码，不回显密码明文/密文
// （issue #324 S2，参照 onesystem cookieConfigured 模式）。
func GetMailSettings(req component.BetterRequest[component.Null]) component.Response {
	return component.SuccessResponse(hotdataserve.GetMailSettingsView())
}

type SaveMailSettingsReq struct {
	Settings pageConfig.MailSettingsInput `json:"settings" validate:"required"`
}

// SaveMailSettings 保存邮件设置：smtpPassword 明文仅在请求瞬间存在——非空时
// securestore 加密后落库；为空/掩码时保留已存密文（issue #324 S2）。
func SaveMailSettings(req component.BetterRequest[SaveMailSettingsReq]) component.Response {
	input := req.Params.Settings
	entity := pageConfig.GetByPageType(pageConfig.EmailSettings)
	storage := jsonopt.Decode[pageConfig.MailSettingsStorage](entity.Config)
	storage.EnableMail = input.EnableMail
	storage.SmtpHost = input.SmtpHost
	storage.SmtpPort = input.SmtpPort
	storage.UseSSL = input.UseSSL
	storage.SmtpUsername = input.SmtpUsername
	storage.FromName = input.FromName
	storage.FromEmail = input.FromEmail
	if pwd := strings.TrimSpace(input.SmtpPassword); pwd != "" {
		sealed, err := securestore.EncryptPurpose(pwd, securestore.MailSmtpPasswordPurpose)
		if err != nil {
			return component.FailResponseError(fmt.Errorf("加密 SMTP 密码失败（请确认 app.signingKey 已配置）：%w", err))
		}
		storage.SmtpPasswordEncrypted = sealed
		storage.SmtpPassword = ""
	}
	return savePageConfig(pageConfig.EmailSettings, storage, hotdataserve.ClearMailSettingsConfigCache)
}

type TestMailConnectionReq struct {
	Settings  pageConfig.MailSettingsInput `json:"settings" validate:"required"`
	TestEmail string                       `json:"testEmail" validate:"required,email"`
}

type TestMailConnectionResp struct {
	Success     bool                    `json:"success"`
	MessageCode component.MessageCode   `json:"messageCode"`
	Params      component.MessageParams `json:"params,omitempty"`
}

// TestMailConnection 测试邮件连接
func TestMailConnection(req component.BetterRequest[TestMailConnectionReq]) component.Response {
	if req.Params.TestEmail == "" {
		return component.FailResponseCode(component.MessageAdminTestEmailRequired, nil)
	}

	cfg := req.Params.Settings.ToConfig()
	// 管理端 GET 不再回显密码：测试时密码留空则使用已存密码（issue #324 S2）。
	if cfg.SmtpPassword == "" {
		cfg.SmtpPassword = hotdataserve.GetMailSettingsConfigCache().SmtpPassword
	}
	err := mailservice.SendTestEmailWithConfig(cfg, req.Params.TestEmail)
	if err != nil {
		errText := err.Error()
		return component.SuccessResponse(TestMailConnectionResp{
			Success:     false,
			MessageCode: component.MessageAdminTestEmailFailed,
			Params:      component.MessageParams{"error": errText},
		})
	}

	return component.SuccessResponse(TestMailConnectionResp{
		Success:     true,
		MessageCode: component.MessageAdminTestEmailSuccess,
		Params:      component.MessageParams{"email": req.Params.TestEmail},
	})
}

// GetAnnouncement 获取公告设置
func GetAnnouncement(req component.BetterRequest[component.Null]) component.Response {
	config := pageConfig.GetConfigByPageType(pageConfig.Announcement, defaultconfig.GetDefaultAnnouncementConfig())
	return component.SuccessResponse(config)
}

type SaveAnnouncementReq struct {
	Settings pageConfig.AnnouncementConfig `json:"settings" validate:"required"`
}

// SaveAnnouncement 保存公告设置
func SaveAnnouncement(req component.BetterRequest[SaveAnnouncementReq]) component.Response {
	req.Params.Settings.PublishedAt = time.Now().Format(time.RFC3339)
	return savePageConfig(pageConfig.Announcement, req.Params.Settings, hotdataserve.ClearAnnouncementConfigCache)
}

// GetSecuritySettings 获取安全与注册设置
func GetSecuritySettings(req component.BetterRequest[component.Null]) component.Response {
	defaultSettings := defaultconfig.GetDefaultSecuritySettingsConfig()
	res := pageConfig.GetSecuritySettingsConfig(defaultSettings)
	return component.SuccessResponse(res)
}

type SaveSecuritySettingsReq struct {
	Settings pageConfig.SecurityAndRegistration `json:"settings" validate:"required"`
}

// SaveSecuritySettings 保存安全与注册设置
func SaveSecuritySettings(req component.BetterRequest[SaveSecuritySettingsReq]) component.Response {
	if req.Params.Settings.MaxDailySignups < -1 {
		req.Params.Settings.MaxDailySignups = -1
	}
	// 新增/更新的禁用用户名：自动冻结匹配的存量账号（幂等，重复保存不会重复处理）。
	// 归一化匹配（大小写/NFKC 全半角/零宽/leet）与策略层同规则，见
	// moderationservice.FreezeUsersByBannedUsernames；批量收集后一次扫描，避免
	// 逐个词全表扫描。
	current := pageConfig.GetSecuritySettingsConfig(defaultconfig.GetDefaultSecuritySettingsConfig())
	var addedBanned []string
	for _, username := range req.Params.Settings.BannedUsernames {
		normalized := strings.ToLower(strings.TrimSpace(username))
		if normalized == "" {
			continue
		}
		already := false
		for _, existing := range current.BannedUsernames {
			if strings.ToLower(strings.TrimSpace(existing)) == normalized {
				already = true
				break
			}
		}
		if !already {
			addedBanned = append(addedBanned, username)
		}
	}
	if len(addedBanned) > 0 {
		if err := moderationservice.FreezeUsersByBannedUsernames(addedBanned, req.UserId); err != nil {
			slog.Warn("freeze users for banned usernames failed", "bannedUsernames", addedBanned, "err", err)
		}
	}
	// 邮箱验证由关闭切到开启：先把存量待激活管理员批量激活，再落库新配置。
	// 顺序有意为之——开启后 CheckWritableAccount（issue #404）会以
	// permission.emailRequired 拦截全部 admin 端点（含本开关所在路由），
	// 若激活先行失败则中止保存、站点保持旧配置，管理员不会进入
	// 「配置已开启但自身仍 pending」的锁死态；重复保存幂等（已激活跳过）。
	// 普通存量 pending 用户不在激活范围，仍需走激活邮件流程。
	if req.Params.Settings.EnableEmailVerification && !current.EnableEmailVerification {
		if err := activatePendingAdminAccounts(); err != nil {
			slog.Error("activate pending admins on enabling email verification failed", "err", err)
			return component.FailResponseCode(component.MessageOperationFailed, nil)
		}
	}
	return savePageConfig(pageConfig.SecuritySettings, req.Params.Settings, hotdataserve.ClearSecuritySettingsConfigCache)
}

// activatePendingAdminAccounts 扫描仍处于待激活状态的管理端账号并逐个激活。
// 默认配置下邮箱验证关闭，密码注册（CreateUser needValid=true）仍会把账号存为
// pending，首个用户经 FirstUserInit 提升为管理员——开启邮箱验证后其所有写请求
// 都会被组级 CheckWritableAccount 拦截，必须在此刻同步激活。判定用
// permission.CheckAnyRole（角色持有 permission.All() 任一管理/治理权限，与
// adminApi 组各子组挂载的权限枚举一致；Admin 角色隐式覆盖其余全部），覆盖
// 首位管理员与 UserManager/SiteManager 等管理账号。逐用户走
// userservice.UpdateUserFields（定向 DB 更新 + 用户缓存失效），避免中间件 2 分钟
// TTL 缓存继续读到旧 pending 状态而把刚激活的管理账号再次锁死。冻结账号跳过
// （治理冻结优先于激活状态，不由本开关解除）。
func activatePendingAdminAccounts() error {
	// SQL 侧预过滤：只加载待激活且可能持有管理角色的账号，避免全表读。
	// role_id = 0（含 bot 账号）与已激活行不进内存；冻结账号仍需加载后在
	// 循环内跳过（治理冻结优先于激活状态，不由本开关解除）。
	var list []users.EntityComplete
	if err := db.Connect().Model(&users.EntityComplete{}).
		Where("is_activated = ? AND role_id > 0", users.ActivationPending).
		Find(&list).Error; err != nil {
		return err
	}
	for i := range list {
		user := &list[i]
		if user.IsFrozen == users.StatusFrozen {
			continue
		}
		if !permission.CheckAnyRole(user.RoleId) {
			continue
		}
		now := time.Now()
		user.ActivatedAt = &now
		if err := userservice.UpdateUserFields(user.Id, map[string]any{
			"is_activated": users.ActivationSuccess,
			"activated_at": now,
		}); err != nil {
			return err
		}
		slog.Info("activated pending admin while enabling email verification", "userId", user.Id)
	}
	return nil
}

// GetPostingSettings 获取发布内容设置
func GetPostingSettings(req component.BetterRequest[component.Null]) component.Response {
	defaultSettings := defaultconfig.GetDefaultPostingSettingsConfig()
	res := pageConfig.GetPostingSettingsConfig(defaultSettings)
	return component.SuccessResponse(res)
}

type SavePostingSettingsReq struct {
	Settings pageConfig.PostingContent `json:"settings" validate:"required"`
}

// SavePostingSettings 保存发布内容设置。
// maxDailyTopicsPerUser 非法负值归一为 0（不限额，issue #369），与读取路径
// GetPostingSettingsConfig 的归一化保持一致，避免管理端回显与生效语义分裂。
// uploadControl.authorizedExtensions 只允许内置图片扩展集合（imagepolicy）的子集
// （issue #408）：混入危险/非法扩展（.svg/.html/.js/.xml/.pdf、双扩展、空串等）
// 整单拒绝并回稳定错误码 admin.upload.extNotAllowed，绝不落库——配置保存的权威
// 校验在服务端，前端交互校验只是体验层。
func SavePostingSettings(req component.BetterRequest[SavePostingSettingsReq]) component.Response {
	settings := req.Params.Settings
	if settings.TextControl.MaxDailyTopicsPerUser < 0 {
		settings.TextControl.MaxDailyTopicsPerUser = 0
	}
	canonical, dropped := imagepolicy.CanonicalizeList(settings.UploadControl.AuthorizedExtensions)
	if len(dropped) > 0 {
		return component.FailResponseCode(component.MessageAdminUploadExtNotAllowed, component.MessageParams{
			"extensions": strings.Join(dropped, ", "),
		})
	}
	// 合法条目统一规范化为小写带点形式后落库（png → .png、.JPG → .jpg、去重）。
	settings.UploadControl.AuthorizedExtensions = canonical
	return savePageConfig(pageConfig.PostingSettings, settings, func() {
		hotdataserve.ClearPostingSettingsConfigCache()
		llmsservice.ClearCache()
	})
}

// GetRateLimitSettings 获取滥用防护（限流）设置
func GetRateLimitSettings(req component.BetterRequest[component.Null]) component.Response {
	// Show the same effective actions the middleware enforces, including defaults
	// added after an administrator last saved the configuration.
	return component.SuccessResponse(hotdataserve.GetRateLimitConfigCache())
}

type SaveRateLimitSettingsReq struct {
	Settings pageConfig.RateLimitConfig `json:"settings" validate:"required"`
}

// SaveRateLimitSettings 保存滥用防护（限流）设置
func SaveRateLimitSettings(req component.BetterRequest[SaveRateLimitSettingsReq]) component.Response {
	res := savePageConfig(pageConfig.RateLimitSettings, req.Params.Settings, hotdataserve.ClearRateLimitConfigCache)
	// 窗口/配额调整需对已存在的计数立即生效：清空内存计数，避免旧窗口的 entry.window
	// 继续作用于新配置（如 3600s → 60s 时旧 key 仍按 3600s 计数）。
	ratelimit.Default().ResetAll()
	return res
}

// GetMCPSettings 获取内置 MCP server 设置
func GetMCPSettings(req component.BetterRequest[component.Null]) component.Response {
	config := pageConfig.GetConfigByPageType(pageConfig.MCPSettings, defaultconfig.GetDefaultMCPSettingsConfig())
	return component.SuccessResponse(config)
}

type SaveMCPSettingsReq struct {
	Settings pageConfig.MCPSettingsConfig `json:"settings" validate:"required"`
}

// SaveMCPSettings 保存内置 MCP server 设置
func SaveMCPSettings(req component.BetterRequest[SaveMCPSettingsReq]) component.Response {
	return savePageConfig(pageConfig.MCPSettings, req.Params.Settings, hotdataserve.ClearMCPSettingsConfigCache)
}

// GetScheduleSettings 获取排课器节次作息表设置（未保存过时回内置默认 11 节作息；
// 存量旧 12 节配置读取侧归一为现行语义，管理端回显正确值，保存后存储自愈）
func GetScheduleSettings(req component.BetterRequest[component.Null]) component.Response {
	config := defaultconfig.NormalizeStoredScheduleSettings(
		pageConfig.GetConfigByPageType(pageConfig.ScheduleSettings, defaultconfig.GetDefaultScheduleSettingsConfig()),
	)
	return component.SuccessResponse(config)
}

type SaveScheduleSettingsReq struct {
	Settings pageConfig.ScheduleSettingsConfig `json:"settings" validate:"required"`
}

// SaveScheduleSettings 保存排课器节次作息表设置：条目需节次 1..12 且起止时间为
// 合法 HH:MM，任一条目非法整单拒绝（invalidParams，避免静默丢弃管理员输入）；
// 合法输入按节次升序排序并去重（同节次保留首个）后落库。
func SaveScheduleSettings(req component.BetterRequest[SaveScheduleSettingsReq]) component.Response {
	sectionTimes, ok := sanitizeScheduleSectionTimes(req.Params.Settings.SectionTimes)
	if !ok {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}
	// 排课器作息已无缓存读方（SSR 直读 DB，scheduleSettingsConfigCache 已删除），
	// 保存无需清缓存回调（review：GetScheduleSettingsConfigCache 全仓无调用方）。
	// 保存恒以现行 11 节编号盖章（review P1：存储版本标记，读取侧据此免猜测归一）。
	return savePageConfig(pageConfig.ScheduleSettings, pageConfig.ScheduleSettingsConfig{
		Numbering:    pageConfig.ScheduleNumberingCurrent,
		SectionTimes: sectionTimes,
	}, nil)
}

// isValidScheduleClockTime 校验严格 HH:MM（两位小时/分钟 + 冒号）且时钟值合法
// （time.Parse 的 "15" 布局可接受一位小时，故先做显式形状检查）。
func isValidScheduleClockTime(value string) bool {
	if len(value) != 5 || value[2] != ':' {
		return false
	}
	_, err := time.Parse("15:04", value)
	return err == nil
}

// sanitizeScheduleSectionTimes 校验并规范化节次条目：非法返回 false；
// 否则返回按节次升序、去重后的切片。起止时序（start < end，严格 HH:MM
// 下字典序即时间序）同样整单拒绝——管理端 UI 逐行校验时序，API 直连
// 客户端不能绕过该不变量。
func sanitizeScheduleSectionTimes(input []pageConfig.ScheduleSectionTime) ([]pageConfig.ScheduleSectionTime, bool) {
	seen := make(map[int]bool, len(input))
	times := make([]pageConfig.ScheduleSectionTime, 0, len(input))
	for _, item := range input {
		if item.Section < 1 || item.Section > 12 {
			return nil, false
		}
		if !isValidScheduleClockTime(item.Start) || !isValidScheduleClockTime(item.End) {
			return nil, false
		}
		// 严格 HH:MM 下字典序即时间序：start >= end（倒序或零时长）整单拒绝。
		if item.Start >= item.End {
			return nil, false
		}
		if seen[item.Section] {
			continue
		}
		seen[item.Section] = true
		times = append(times, item)
	}
	slices.SortFunc(times, func(a, b pageConfig.ScheduleSectionTime) int {
		return cmp.Compare(a.Section, b.Section)
	})
	return times, true
}

// GetAiSummarySettings 获取 AI 课程总结配置（B7, issue #181）。
// apiKey 仅回显是否已配置（明文/密文均不出现在响应中，issue #324 安全模式）。
func GetAiSummarySettings(req component.BetterRequest[component.Null]) component.Response {
	return component.SuccessResponse(hotdataserve.GetAiSummarySettingsView())
}

type SaveAiSummarySettingsReq struct {
	Settings pageConfig.AiSummarySettingsInput `json:"settings" validate:"required"`
}

// SaveAiSummarySettings 保存 AI 课程总结配置：apiKey 明文仅在请求瞬间存在——
// 非空时 securestore 加密后落库；为空时保留已存密文（issue #324 安全模式）。
func SaveAiSummarySettings(req component.BetterRequest[SaveAiSummarySettingsReq]) component.Response {
	input := req.Params.Settings
	if strings.TrimSpace(input.BaseURL) != "" {
		if !isValidHTTPURL(input.BaseURL) {
			return component.FailResponseCode(component.MessageAdminAiSummarySaveFailed,
				component.MessageParams{"error": "BaseURL 必须是合法的 http(s) URL"})
		}
	}
	entity := pageConfig.GetByPageType(pageConfig.AiSummarySettings)
	storage := jsonopt.Decode[pageConfig.AiSummarySettingsStorage](entity.Config)
	storage.Enabled = input.Enabled
	storage.GlobalPerMinute = input.GlobalPerMinute
	storage.BaseURL = strings.TrimRight(strings.TrimSpace(input.BaseURL), "/")
	storage.Model = strings.TrimSpace(input.Model)
	storage.Temperature = input.Temperature
	storage.MaxTokens = input.MaxTokens
	if key := strings.TrimSpace(input.APIKey); key != "" {
		sealed, err := securestore.EncryptPurpose(key, securestore.AiSummaryAPIKeyPurpose)
		if err != nil {
			return component.FailResponseError(fmt.Errorf("加密 AI 总结 apiKey 失败（请确认 app.signingKey 已配置）：%w", err))
		}
		storage.APIKeyEncrypted = sealed
	}
	// TODO: 尚无清除已存密钥的入口（apiKey 留空 = 保留已存密文）；如需显式
	// 清除需扩展保存契约（新字段或独立操作），另行跟进。
	return savePageConfig(pageConfig.AiSummarySettings, storage, hotdataserve.ClearAiSummarySettingsConfigCache)
}

// isValidHTTPURL 校验 BaseURL 为合法 http(s) 绝对 URL（允许内网/本机端点——
// 自托管 LLM 如 Ollama 常为内网地址，不做私网拒绝，仅防注入协议头）。
func isValidHTTPURL(raw string) bool {
	parsed, err := url.Parse(strings.TrimSpace(raw))
	if err != nil || parsed.Host == "" || (parsed.Scheme != "http" && parsed.Scheme != "https") || parsed.User != nil {
		return false
	}
	return true
}

// ListAiSummaryModelsReq 拉取模型列表请求：支持携带临时 baseUrl/apiKey 以便
// 「先测试再保存」；留空则使用当前已保存配置。
type ListAiSummaryModelsReq struct {
	BaseURL string `json:"baseUrl"`
	APIKey  string `json:"apiKey,omitempty"`
}

// ListAiSummaryModelsResp 模型列表响应。
type ListAiSummaryModelsResp struct {
	Models []llmprovider.ModelInfo `json:"models"`
}

// ListAiSummaryModels 拉取 OpenAI-compatible /models 列表（管理后台自动获取 model）。
// 未实现 /models 的服务返回明确错误，前端允许手动输入 model 兜底。
func ListAiSummaryModels(req component.BetterRequest[ListAiSummaryModelsReq]) component.Response {
	cfg := llmprovider.Config{
		BaseURL: strings.TrimRight(strings.TrimSpace(req.Params.BaseURL), "/"),
		APIKey:  strings.TrimSpace(req.Params.APIKey),
	}
	if strings.TrimSpace(cfg.BaseURL) == "" {
		stored := hotdataserve.GetAiSummarySettingsConfigCache()
		cfg.BaseURL = strings.TrimRight(stored.BaseURL, "/")
		cfg.APIKey = stored.APIKey
	}
	if strings.TrimSpace(cfg.BaseURL) == "" {
		return component.FailResponseCode(component.MessageAdminAiSummaryModelsFailed,
			component.MessageParams{"error": "请先填写 BaseURL（端点地址）"})
	}
	if !isValidHTTPURL(cfg.BaseURL) {
		return component.FailResponseCode(component.MessageAdminAiSummaryModelsFailed,
			component.MessageParams{"error": "BaseURL 必须是合法的 http(s) URL"})
	}
	ctx, cancel := context.WithTimeout(req.GinContext.Request.Context(), llmprovider.ModelsTimeout)
	defer cancel()
	models, err := cfg.ListModels(ctx)
	if err != nil {
		if errors.Is(err, llmprovider.ErrModelsUnsupported) {
			return component.FailResponseCode(component.MessageAdminAiSummaryModelsUnsupported, nil)
		}
		return component.FailResponseCode(component.MessageAdminAiSummaryModelsFailed,
			component.MessageParams{"error": "拉取模型列表失败"})
	}
	return component.SuccessResponse(ListAiSummaryModelsResp{Models: models})
}

// GetOnesystemSettings 获取一系统同步凭证配置：仅返回是否已配置，不回显密文或明文。
func GetOnesystemSettings(req component.BetterRequest[component.Null]) component.Response {
	config := hotdataserve.GetOnesystemSettingsConfigCache()
	graduateConfigured := strings.TrimSpace(config.GraduateXTokenEncrypted) != "" || strings.TrimSpace(config.GraduateCookieEncrypted) != ""
	return component.SuccessResponse(map[string]any{
		// 保留 cookieConfigured* 供旧客户端读取；新客户端按凭证类型/受众分别展示状态。
		"cookieConfigured":              strings.TrimSpace(config.CookieEncrypted) != "",
		"cookieConfiguredUndergraduate": strings.TrimSpace(config.CookieEncrypted) != "",
		"cookieConfiguredGraduate":      graduateConfigured,
		"xTokenConfiguredGraduate":      strings.TrimSpace(config.GraduateXTokenEncrypted) != "",
	})
}

type SaveOnesystemSettingsReq struct {
	// 两个字段均为可选：未提交表示保留原值，提交空串表示清除对应受众。
	UndergraduateCookie *string `json:"undergraduateCookie" validate:"omitempty,max=4096"`
	GraduateXToken      *string `json:"graduateXToken" validate:"omitempty,max=4096"`
	// GraduateCookie 是旧版 API 别名；其值按研究生 X-Token 处理，不再发送 Cookie 头。
	GraduateCookie *string `json:"graduateCookie" validate:"omitempty,max=4096"`
	// Cookie 兼容旧客户端；仅在新字段都未提交时作为本科凭证处理。
	Cookie *string `json:"cookie" validate:"omitempty,max=4096"`
}

// SaveOnesystemSettings 保存一系统凭证：securestore 加密后落库（密文经 OneSystemSettingsStorage
// 持久化，领域结构 json:"-" 防导出泄露），明文不持久化。清除时传空字符串。
func SaveOnesystemSettings(req component.BetterRequest[SaveOnesystemSettingsReq]) component.Response {
	undergraduate, graduate := req.Params.UndergraduateCookie, req.Params.GraduateXToken
	if graduate == nil {
		graduate = req.Params.GraduateCookie
	}
	if undergraduate == nil && graduate == nil {
		undergraduate = req.Params.Cookie
	}
	seal := func(value *string, purpose string) (string, error) {
		if value == nil {
			return "", nil
		}
		plain := strings.TrimSpace(*value)
		if plain == "" {
			return "", nil
		}
		sealed, err := securestore.EncryptPurpose(plain, purpose)
		if err != nil {
			return "", fmt.Errorf("加密一系统凭证失败（请确认 app.signingKey 已配置）：%w", err)
		}
		return sealed, nil
	}
	undergraduateSealed, err := seal(undergraduate, securestore.OneSystemCookiePurpose)
	if err != nil {
		return component.FailResponseError(err)
	}
	graduateSealed, err := seal(graduate, securestore.OneSystemXTokenPurpose)
	if err != nil {
		return component.FailResponseError(err)
	}
	pageConfig.UpdateOneSystemSettings(func(storage pageConfig.OneSystemSettingsStorage) pageConfig.OneSystemSettingsStorage {
		if undergraduate != nil {
			storage.CookieEncrypted = undergraduateSealed
		}
		if graduate != nil {
			storage.GraduateXTokenEncrypted = graduateSealed
			storage.GraduateCookieEncrypted = ""
		}
		return storage
	})
	hotdataserve.ClearOnesystemSettingsConfigCache()
	return component.SuccessResponseCode("success", component.MessageOperationSuccess, nil)
}

// GetHttpNotifySettings 获取 HTTP 通知设置：仅回显各端点是否已配置密钥，不回显
// 密钥明文/密文（issue #324 S1）。
func GetHttpNotifySettings(req component.BetterRequest[component.Null]) component.Response {
	return component.SuccessResponse(hotdataserve.GetHttpNotifyView())
}

type SaveHttpNotifySettingsReq struct {
	Settings pageConfig.HttpNotifyConfigInput `json:"settings" validate:"required"`
}

// SaveHttpNotifySettings 保存 HTTP 通知设置：各端点 secret 明文仅在请求瞬间存在——
// 非空时 securestore 加密后落库；为空时按 id（无 id 按 url）保留已存密文/存量明文
// （issue #324 S1）。飞书通道的 webhook URL 同样按凭据处理：非空时加密落库，为空
// 时保留同端点已存 URL 密文；缺 id 的端点由服务端补发 id，保证投递状态回写可按 id
// 匹配（凭据型 URL 不落明文，无法按 url 匹配，issue #1049）。
func SaveHttpNotifySettings(req component.BetterRequest[SaveHttpNotifySettingsReq]) component.Response {
	input := req.Params.Settings
	entity := pageConfig.GetByPageType(pageConfig.HttpNotify)
	storage := jsonopt.Decode[pageConfig.HttpNotifyStorageConfig](entity.Config)
	existing := make(map[string]pageConfig.HttpNotifyStorageEndpoint, len(storage.Endpoints))
	for _, e := range storage.Endpoints {
		key := e.Id
		if key == "" {
			key = e.URL
		}
		existing[key] = e
	}
	next := make([]pageConfig.HttpNotifyStorageEndpoint, 0, len(input.Endpoints))
	for _, ep := range input.Endpoints {
		channel := pageConfig.NormalizeHttpNotifyChannel(ep.ChannelType)
		if channel == "" {
			return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
		}
		// 地址非空时按通知目标策略校验（URL + DNS，issue #1280）：本机、链路本地、
		// 保留地址和解析不出的域名不允许保存；留空表示沿用已存密文，不做 DNS 校验。
		// 失败只回固定消息码，不回显解析到的地址。
		if plainURL := strings.TrimSpace(ep.URL); plainURL != "" {
			if err := httpnotifyservice.ValidateEndpointTarget(betterRequestContext(req), plainURL); err != nil {
				return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
			}
		}
		key := ep.Id
		if key == "" {
			key = ep.URL
		}
		orig := existing[key]
		id := ep.Id
		if id == "" {
			id = uuid.NewString()
		}
		endpointURL := ep.URL
		sealedURL := ""
		if pageConfig.HttpNotifyURLIsSecret(channel) {
			if plainURL := strings.TrimSpace(ep.URL); plainURL != "" {
				encrypted, err := securestore.EncryptPurpose(plainURL, securestore.HttpNotifyURLPurpose)
				if err != nil {
					return component.FailResponseError(fmt.Errorf("加密 webhook 地址失败（请确认 app.signingKey 已配置）：%w", err))
				}
				sealedURL = encrypted
			} else if pageConfig.HttpNotifyURLIsSecret(orig.ChannelType) {
				sealedURL = orig.URLEncrypted
			}
			endpointURL = ""
		}
		sealed := orig.SecretEncrypted
		legacy := orig.Secret
		if secret := strings.TrimSpace(ep.Secret); secret != "" {
			encrypted, err := securestore.EncryptPurpose(secret, securestore.HttpNotifySecretPurpose)
			if err != nil {
				return component.FailResponseError(fmt.Errorf("加密 webhook secret 失败（请确认 app.signingKey 已配置）：%w", err))
			}
			sealed = encrypted
			legacy = ""
		}
		next = append(next, pageConfig.HttpNotifyStorageEndpoint{
			Id:                 id,
			Name:               ep.Name,
			ChannelType:        channel,
			Enabled:            ep.Enabled,
			URL:                endpointURL,
			URLEncrypted:       sealedURL,
			Target:             strings.TrimSpace(ep.Target),
			Secret:             legacy,
			SecretEncrypted:    sealed,
			Events:             ep.Events,
			TimeoutSeconds:     ep.TimeoutSeconds,
			FailureCount:       ep.FailureCount,
			LastError:          ep.LastError,
			AbnormalTerminated: ep.AbnormalTerminated,
		})
	}
	return savePageConfig(pageConfig.HttpNotify, pageConfig.HttpNotifyStorageConfig{Enabled: input.Enabled, Endpoints: next}, hotdataserve.ClearHttpNotifyConfigCache)
}

type TestHttpNotifyEndpointReq struct {
	Endpoint pageConfig.HttpNotifyEndpointInput `json:"endpoint" validate:"required"`
}

// TestHttpNotifyEndpoint 用表单中的（可能未保存的）配置向单个回调地址同步发送一条
// 测试消息，不落库、不计入失败次数（issue #1049）。地址、密钥或接收目标留空时沿用同 id 端点的
// 已存值，与保存语义一致；只在通道类型未变时沿用（飞书地址是凭据，各通道密钥含义不同）。结果在
// 成功信封内返回，失败原因不含请求地址。
func TestHttpNotifyEndpoint(req component.BetterRequest[TestHttpNotifyEndpointReq]) component.Response {
	input := req.Params.Endpoint
	channel := pageConfig.NormalizeHttpNotifyChannel(input.ChannelType)
	if channel == "" {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}
	endpoint := pageConfig.HttpNotifyEndpoint{
		Id:             input.Id,
		Name:           input.Name,
		ChannelType:    channel,
		Enabled:        true,
		URL:            strings.TrimSpace(input.URL),
		Target:         strings.TrimSpace(input.Target),
		Secret:         strings.TrimSpace(input.Secret),
		TimeoutSeconds: input.TimeoutSeconds,
	}
	if input.Id != "" && (endpoint.URL == "" || endpoint.Secret == "" || endpoint.Target == "") {
		for _, stored := range hotdataserve.GetHttpNotifyConfigCache().Endpoints {
			if stored.Id != input.Id {
				continue
			}
			// 已存地址和密钥都只在通道类型未变时沿用：切换通道后旧 HMAC 密钥不是
			// 飞书签名密钥，也不是 AstrBot token，沿用只会得到令人困惑的签名失败。
			if pageConfig.NormalizeHttpNotifyChannel(stored.ChannelType) != channel {
				continue
			}
			if endpoint.URL == "" {
				endpoint.URL = stored.URL
			}
			if endpoint.Secret == "" {
				endpoint.Secret = stored.Secret
			}
			if endpoint.Target == "" {
				endpoint.Target = stored.Target
			}
		}
	}
	failed := func(message string) component.Response {
		return component.SuccessResponse(TestStorageConnectionResp{
			Success:     false,
			MessageCode: component.MessageAdminHttpNotifyTestFailed,
			Params:      component.MessageParams{"error": message},
		})
	}
	if endpoint.URL == "" {
		return failed("url is required")
	}
	baseURI := strings.TrimRight(hotdataserve.GetSiteSettingsConfigCache().SiteUrl, "/")
	if err := httpnotifyservice.SendTest(endpoint, baseURI, time.Now()); err != nil {
		return failed(err.Error())
	}
	return component.SuccessResponse(TestStorageConnectionResp{
		Success:     true,
		MessageCode: component.MessageAdminHttpNotifyTestSuccess,
	})
}

// GetStorageSettings 获取存储设置：仅回显是否已配置凭据，不回显凭据明文/密文
// （issue #324 S3）。
func GetStorageSettings(req component.BetterRequest[component.Null]) component.Response {
	return component.SuccessResponse(hotdataserve.GetStorageSettingsView())
}

type SaveStorageSettingsReq struct {
	Settings pageConfig.StorageSettingsInput `json:"settings" validate:"required"`
}

// SaveStorageSettings 保存存储设置：accessKey/secretKey 明文仅在请求瞬间存在——
// 非空时 securestore 加密后落库；为空时保留已存密文（issue #324 S3）。
func SaveStorageSettings(req component.BetterRequest[SaveStorageSettingsReq]) component.Response {
	input := req.Params.Settings
	provider := input.Provider
	if provider == "" {
		provider = storageservice.ProviderLocal
	}
	if provider != storageservice.ProviderLocal && provider != storageservice.ProviderS3 {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}
	if provider == storageservice.ProviderS3 && (input.Endpoint == "" || input.Bucket == "") {
		return component.FailResponseCode(component.MessageAdminStorageSaveFailed,
			component.MessageParams{"error": "S3 模式需要填写 Endpoint 与 Bucket"})
	}
	entity := pageConfig.GetByPageType(pageConfig.StorageSettingsPage)
	storage := jsonopt.Decode[pageConfig.StorageSettingsStorage](entity.Config)
	storage.Provider = provider
	storage.Endpoint = input.Endpoint
	storage.InternalEndpoint = input.InternalEndpoint
	storage.Bucket = input.Bucket
	storage.Region = input.Region
	storage.BucketLookup = input.BucketLookup
	storage.Secure = input.Secure
	storage.PublicUrlPrefix = input.PublicUrlPrefix
	// 缺省时保留已存值（兼容未携带该字段的旧客户端）；非 s3 提供方恒为 false。
	if input.ForceProxyUpload != nil {
		storage.ForceProxyUpload = *input.ForceProxyUpload
	}
	if provider != storageservice.ProviderS3 {
		storage.ForceProxyUpload = false
	}
	if key := strings.TrimSpace(input.AccessKey); key != "" {
		sealed, err := securestore.EncryptPurpose(key, securestore.StorageAccessKeyPurpose)
		if err != nil {
			return component.FailResponseError(fmt.Errorf("加密存储 accessKey 失败（请确认 app.signingKey 已配置）：%w", err))
		}
		storage.AccessKeyEncrypted = sealed
		storage.AccessKey = ""
	}
	if key := strings.TrimSpace(input.SecretKey); key != "" {
		sealed, err := securestore.EncryptPurpose(key, securestore.StorageSecretKeyPurpose)
		if err != nil {
			return component.FailResponseError(fmt.Errorf("加密存储 secretKey 失败（请确认 app.signingKey 已配置）：%w", err))
		}
		storage.SecretKeyEncrypted = sealed
		storage.SecretKey = ""
	}
	return savePageConfig(pageConfig.StorageSettingsPage, storage, func() {
		hotdataserve.ClearStorageSettingsConfigCache()
		// Sticker URL caches are composed from storage settings; drop them
		// together with the settings cache so a provider/URL-prefix switch
		// does not serve stale sticker URLs for the cache TTL.
		stickerservice.InvalidateCache()
	})
}

type TestStorageConnectionReq struct {
	Settings pageConfig.StorageSettingsInput `json:"settings" validate:"required"`
}

type TestStorageConnectionResp struct {
	Success     bool                    `json:"success"`
	MessageCode component.MessageCode   `json:"messageCode"`
	Params      component.MessageParams `json:"params,omitempty"`
}

// TestStorageConnection 测试存储连接（不落库）
func TestStorageConnection(req component.BetterRequest[TestStorageConnectionReq]) component.Response {
	cfg := req.Params.Settings.ToConfig()
	// 管理端 GET 不再回显凭据：测试时凭据留空则使用已存凭据（issue #324 S3）。
	if cfg.AccessKey == "" || cfg.SecretKey == "" {
		stored := hotdataserve.GetStorageSettingsConfigCache()
		if cfg.AccessKey == "" {
			cfg.AccessKey = stored.AccessKey
		}
		if cfg.SecretKey == "" {
			cfg.SecretKey = stored.SecretKey
		}
	}
	if cfg.Provider == "" {
		cfg.Provider = storageservice.ProviderLocal
	}
	if cfg.Provider == storageservice.ProviderLocal {
		return component.SuccessResponse(TestStorageConnectionResp{
			Success:     true,
			MessageCode: component.MessageAdminStorageTestSuccess,
		})
	}
	if err := storageservice.TestConnection(requestContext(req.GinContext), cfg); err != nil {
		return component.SuccessResponse(TestStorageConnectionResp{
			Success:     false,
			MessageCode: component.MessageAdminStorageTestFailed,
			Params:      component.MessageParams{"error": err.Error()},
		})
	}
	return component.SuccessResponse(TestStorageConnectionResp{
		Success:     true,
		MessageCode: component.MessageAdminStorageTestSuccess,
	})
}

type CreateStorageMigrateReq struct {
	ClearAfterMigrate bool `json:"clearAfterMigrate"`
}

// CreateStorageMigrateTask 创建文件迁移到对象存储的后台任务
func CreateStorageMigrateTask(req component.BetterRequest[CreateStorageMigrateReq]) component.Response {
	taskID, err := filemigrateservice.CreateMigrateTask(req.Params.ClearAfterMigrate)
	if err != nil {
		if errors.Is(err, errStorageProviderInvalid) {
			return component.FailResponseCode(component.MessageAdminStorageMigrateInvalidProvider, nil)
		}
		return component.FailResponseCode(component.MessageAdminStorageMigrateFailed,
			component.MessageParams{"error": err.Error()})
	}
	return successDataMap("taskId", taskID)
}

// GetStorageMigrateTasks 获取文件迁移任务列表
func GetStorageMigrateTasks(req component.BetterRequest[component.Null]) component.Response {
	tasks, err := filemigrateservice.ListMigrateTasks(20)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	return component.SuccessResponse(tasks)
}

// errStorageProviderInvalid marks "provider is not s3" without leaking details.
var errStorageProviderInvalid = errors.New("storage provider is not s3")

// 数据管理：导出
type CreateExportTaskReq struct {
	Tables []string `json:"tables" validate:"required"`
	Format string   `json:"format" validate:"required,oneof=json csv"`
}

// CreateExportTask 创建数据导出后台任务（issue #324 S4：操作审计）。
func CreateExportTask(req component.BetterRequest[CreateExportTaskReq]) component.Response {
	taskID, err := dataservice.ExportData(req.Params.Tables, req.Params.Format)
	if err != nil {
		return component.FailResponseCode(component.MessageAdminDataExportFailed,
			component.MessageParams{"error": err.Error()})
	}
	optlogger.UserOptCode(req.UserId, optlogger.ExportData, taskID, "admin.opt.data.exported", optlogger.MessageParams{
		"tables": req.Params.Tables,
		"format": req.Params.Format,
	})
	return successDataMap("taskId", taskID)
}

// ListExportTasks 获取导出任务列表
func ListExportTasks(req component.BetterRequest[component.Null]) component.Response {
	tasks, err := dataservice.ListExportTasks(20)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	return component.SuccessResponse(tasks)
}

// DownloadExportTask 下载导出文件（issue #324 S4：下载操作审计）。
func DownloadExportTask(c *gin.Context) {
	taskID := c.Param("taskId")
	task, err := taskQueue.GetByID(taskID)
	if err != nil || task.Id == 0 {
		c.JSON(http.StatusNotFound, component.FailDataCode(component.MessageAdminDataTaskNotFound, nil))
		return
	}
	if task.Type != dataservice.TaskTypeExport {
		c.JSON(http.StatusNotFound, component.FailDataCode(component.MessageAdminDataTaskNotFound, nil))
		return
	}
	if task.Status != taskQueue.StatusSuccess {
		c.JSON(http.StatusBadRequest, component.FailDataCode(component.MessageAdminDataTaskNotReady, nil))
		return
	}
	path, err := dataservice.ExportFilePath(&task)
	if err != nil {
		c.JSON(http.StatusBadRequest, component.FailDataCode(component.MessageAdminDataDownloadDenied, nil))
		return
	}
	fileName := filepath.Base(path)
	c.Header("Content-Disposition", fmt.Sprintf("attachment; filename=%q", fileName))
	optlogger.UserOptCode(c.GetUint64("userId"), optlogger.ExportData, task.Id, "admin.opt.data.exported.download", optlogger.MessageParams{
		"fileName": fileName,
	})
	c.File(path)
}

// ListImportTasks 获取导入任务状态列表。
func ListImportTasks(req component.BetterRequest[component.Null]) component.Response {
	tasks, err := dataservice.ListImportTasks(20)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	return component.SuccessResponse(tasks)
}

type ImportTaskReq struct {
	TaskId uint64 `uri:"taskId" validate:"required"`
}

// ReplayImportTask requeues a failed import while preserving its staged body.
func ReplayImportTask(req component.BetterRequest[ImportTaskReq]) component.Response {
	task, err := dataservice.ReplayImportTaskContext(requestContext(req.GinContext), req.Params.TaskId)
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed,
			component.MessageParams{"error": "导入任务当前不可重放"})
	}
	return component.SuccessResponse(task)
}

// ImportData 导入 JSON 数据（multipart file 字段）
func ImportData(c *gin.Context) {
	c.Request.Body = http.MaxBytesReader(c.Writer, c.Request.Body, dataservice.MaxImportSize)
	file, err := c.FormFile("file")
	if err != nil {
		c.JSON(http.StatusBadRequest, component.FailDataCode(component.MessageAdminDataImportFailed,
			component.MessageParams{"error": "未获取到上传文件"}))
		return
	}
	src, err := file.Open()
	if err != nil {
		c.JSON(http.StatusBadRequest, component.FailDataCode(component.MessageAdminDataImportFailed,
			component.MessageParams{"error": "读取上传文件失败，请稍后重试"}))
		return
	}
	defer func() { _ = src.Close() }()
	data, err := io.ReadAll(io.LimitReader(src, dataservice.MaxImportSize+1))
	if err != nil {
		c.JSON(http.StatusBadRequest, component.FailDataCode(component.MessageAdminDataImportFailed,
			component.MessageParams{"error": "读取上传文件失败，请稍后重试"}))
		return
	}
	if len(data) > dataservice.MaxImportSize {
		c.JSON(http.StatusBadRequest, component.FailDataCode(component.MessageAdminDataImportFailed,
			component.MessageParams{"error": "导入文件超过 50MB 限制"}))
		return
	}
	report, err := dataservice.EnqueueImport(c.Request.Context(), data, "json")
	if err != nil {
		if errors.Is(err, dataservice.ErrImportInvalidFormat) {
			c.JSON(http.StatusBadRequest, component.FailDataCode(component.MessageAdminDataImportInvalidFormat,
				component.MessageParams{"error": "导入文件格式无效"}))
			return
		}
		slog.Error("admin import enqueue failed", "error", err)
		c.JSON(http.StatusBadRequest, component.FailDataCode(component.MessageAdminDataImportFailed,
			component.MessageParams{"error": "导入任务暂存失败，请稍后重试"}))
		return
	}
	c.JSON(http.StatusOK, component.SuccessData(report))
}

// 审核队列：待审内容（ProcessStatus=2）
type ReviewQueueReq struct {
	Kind     string `json:"kind" validate:"required,oneof=topic post sticker"`
	Page     int    `json:"page"`
	PageSize int    `json:"pageSize"`
}

type ReviewQueueItem struct {
	RevisionId   uint64 `json:"revisionId,omitempty"`
	Content      string `json:"content,omitempty"`
	ReviewReason string `json:"reviewReason,omitempty"`
	Id           uint64 `json:"id"`
	Title        string `json:"title"`
	Excerpt      string `json:"excerpt"`
	UserId       uint64 `json:"userId"`
	// Username/Nickname 作者身份；备注名显示 note(display name) 需要昵称，无昵称时省略。
	Username      string `json:"username"`
	Nickname      string `json:"nickname,omitempty"`
	ProcessStatus int8   `json:"processStatus"`
	CreatedAt     string `json:"createdAt"`
	TopicId       uint64 `json:"topicId,omitempty"`
	PostNo        uint64 `json:"postNo,omitempty"`
	// Images 待审内容引用的图片（≤9）；PENDING 图片经 /file/img 授权预览读取。
	Images []string `json:"images"`
	// AiReview 仅当本条因 AI 图文审查转入待审时返回（issue #975）：触发规则、
	// 原始概率与截断的图片证据摘要，供审核员理解触因。
	AiReview *AiModerationDecisionItem `json:"aiReview,omitempty"`
	// AiChecking 先发后审模式下本条正在后台自动检查：通常很快自动公开或拒绝，
	// 审核员可以等待结果，也可以直接处理。
	AiChecking bool `json:"aiChecking,omitempty"`
}

// notifyReviewResult 审核完成后通知作者结论（issue #975）；通知失败只记日志，
// 不影响审核动作本身。
func notifyReviewResult(authorID uint64, approved bool, topicID uint64, title string, postID, postNo uint64) {
	if authorID == 0 {
		return
	}
	if err := notificationservice.SendReviewResultNotification(authorID, approved, topicID, title, postID, postNo); err != nil {
		slog.Error("send review result notification failed", "userId", authorID, "topicId", topicID, "postId", postID, "err", err)
	}
}

// reviewSubjectTitle 通知里的内容标题：无标题瞬间回落摘要（截断）。通知是纯文本，
// 摘要里的贴纸 token 在这里无法展开，先去 token 再截断以免只切出半个 token。
func reviewSubjectTitle(title, excerpt string) string {
	if strings.TrimSpace(title) != "" {
		return title
	}
	runes := []rune(markdown2html.StripStickerTokens(strings.TrimSpace(excerpt)))
	if len(runes) > 40 {
		return string(runes[:40]) + "…"
	}
	return string(runes)
}

// attachAiReview 为审核队列条目附加触发本次待审的 AI 决策。
func attachAiReview(items []ReviewQueueItem, subjectType string) {
	ids := make([]uint64, 0, len(items))
	for _, item := range items {
		ids = append(ids, item.Id)
	}
	decisions := moderationDecision.LatestForSubjects(subjectType, ids)
	revisionIDs := make([]uint64, 0, len(items))
	for _, item := range items {
		if item.RevisionId != 0 {
			revisionIDs = append(revisionIDs, item.RevisionId)
		}
	}
	checking := publicationservice.Checking(revisionIDs)
	for i := range items {
		if checking[items[i].RevisionId] {
			// 检查中的条目不展示上一版本的旧结论。
			items[i].AiChecking = true
			continue
		}
		decision, ok := decisions[items[i].Id]
		if !ok || decision.AppliedAction != moderationDecision.ActionReview || (items[i].RevisionId != 0 && decision.RevisionId != items[i].RevisionId) {
			continue
		}
		view := aiDecisionItem(decision)
		items[i].AiReview = &view
	}
}

// ReviewQueue 列出待审的主题或回复。
func ReviewQueue(req component.BetterRequest[ReviewQueueReq]) component.Response {
	return reviewQueue(req, nil)
}

// reviewQueue 审核队列共享实现：categoryIDs 非空时只列出这些分类内的内容
// （前台版主工作台按管辖分类审核，issue #975）。
func reviewQueue(req component.BetterRequest[ReviewQueueReq], categoryIDs []uint64) component.Response {
	page := req.Params.Page
	if page < 1 {
		page = 1
	}
	pageSize := req.Params.PageSize
	if pageSize < 1 || pageSize > 50 {
		pageSize = 20
	}
	items := make([]ReviewQueueItem, 0, pageSize)
	var total int64
	if req.Params.Kind == "sticker" {
		entities, count, err := stickerservice.PendingReview(requestContext(req.GinContext), page, pageSize)
		if err != nil {
			slog.Error("admin sticker review queue: load stickers failed", "error", err)
			return component.BuildResponse(http.StatusInternalServerError,
				component.FailDataCode(component.MessageAdminReviewFailed, nil))
		}
		total = count
		userIDs := make([]uint64, 0, len(entities))
		for _, entity := range entities {
			userIDs = append(userIDs, entity.CreatedBy)
		}
		userMap := users.GetMapByIds(userIDs)
		for _, entity := range entities {
			username := ""
			nickname := ""
			if user, ok := userMap[entity.CreatedBy]; ok {
				username, nickname = user.Username, user.Nickname
			}
			items = append(items, ReviewQueueItem{
				Id: entity.Id, Title: entity.Name,
				UserId: entity.CreatedBy, Username: username, Nickname: nickname,
				ProcessStatus: 2, CreatedAt: entity.CreatedAt.Format(time.RFC3339),
				Images: []string{stickerservice.ResolveURLFor(entity)},
			})
		}
		attachAiReview(items, moderationDecision.SubjectSticker)
	} else if req.Params.Kind == "topic" {
		result := topics.PagePendingReviewInCategories(page, pageSize, categoryIDs)
		total = result.Total
		userIDs := make([]uint64, 0, len(result.Data))
		for _, t := range result.Data {
			userIDs = append(userIDs, t.UserId)
		}
		userMap := users.GetMapByIds(userIDs)
		for _, t := range result.Data {
			post := posts.Get(t.FirstPostId)
			revision := postRevisions.Get(post.LatestRevisionId)
			// The author may have submitted another revision after the queue query.
			if len(categoryIDs) > 0 && revision.Id != 0 && !moderationservice.CanModerateAnyCategory(req.UserId, revision.CategoryIds) {
				continue
			}
			if revision.Id != 0 {
				publicationservice.ApplySnapshot(&t, &post, revision)
			}
			username := ""
			nickname := ""
			if u, ok := userMap[t.UserId]; ok {
				username = u.Username
				nickname = u.Nickname
			}
			excerpt := markdown2html.StripStickerTokens(t.Excerpt)
			if excerpt == "" {
				excerpt = t.Title
			}
			items = append(items, ReviewQueueItem{
				Id: t.Id, Title: t.Title, Excerpt: excerpt, RevisionId: revision.Id, Content: post.Content, ReviewReason: revision.ReviewReason,
				UserId: func() uint64 {
					if t.PersonaUID != "" {
						return 0
					}
					return t.UserId
				}(), Username: func() string {
					if t.PersonaUID != "" {
						return "匿名同学"
					}
					return username
				}(), Nickname: func() string {
					if t.PersonaUID != "" {
						return ""
					}
					return nickname
				}(),
				ProcessStatus: t.ProcessStatus,
				CreatedAt:     t.CreatedAt.Format(time.RFC3339),
				Images:        reviewQueueImages(t.ImageUrls),
			})
		}
		attachAiReview(items, moderationDecision.SubjectTopic)
	} else {
		result := posts.PagePendingReviewInCategories(page, pageSize, categoryIDs)
		total = result.Total
		userIDs := make([]uint64, 0, len(result.Data))
		for _, p := range result.Data {
			userIDs = append(userIDs, p.UserId)
		}
		userMap := users.GetMapByIds(userIDs)
		topicIDs := make([]uint64, 0, len(result.Data))
		for _, p := range result.Data {
			topicIDs = append(topicIDs, p.TopicId)
		}
		topicMap, err := topics.GetMapByIds(topicIDs)
		if err != nil {
			slog.Error("admin review queue: load topics failed", "error", err)
			return component.BuildResponse(http.StatusInternalServerError,
				component.FailDataCode(component.MessageAdminReviewFailed, nil))
		}
		for _, p := range result.Data {
			revision := postRevisions.Get(p.LatestRevisionId)
			if revision.Id != 0 {
				dummy := topics.Entity{}
				publicationservice.ApplySnapshot(&dummy, &p, revision)
			}
			username := ""
			nickname := ""
			if u, ok := userMap[p.UserId]; ok {
				username = u.Username
				nickname = u.Nickname
			}
			title := ""
			if t, ok := topicMap[p.TopicId]; ok {
				title = t.Title
			}
			excerpt := markdown2html.StripStickerTokens(p.Content)
			// 按 rune 截断，否则多字节汉字会被切成半个（对齐 moderationExcerpt）。
			if runes := []rune(excerpt); len(runes) > 120 {
				excerpt = string(runes[:120])
			}
			items = append(items, ReviewQueueItem{
				Id: p.Id, Title: title, Excerpt: excerpt, RevisionId: revision.Id, Content: p.Content, ReviewReason: revision.ReviewReason,
				UserId: func() uint64 {
					if p.IsAnonymous {
						return 0
					}
					return p.UserId
				}(), Username: func() string {
					if p.IsAnonymous {
						return "匿名同学"
					}
					return username
				}(), Nickname: func() string {
					if p.IsAnonymous {
						return ""
					}
					return nickname
				}(),
				ProcessStatus: p.ProcessStatus,
				CreatedAt:     p.CreatedAt.Format(time.RFC3339),
				TopicId:       p.TopicId, PostNo: p.PostNo,
				Images: reviewQueuePostImages(p.Content),
			})
		}
		attachAiReview(items, moderationDecision.SubjectPost)
	}
	return component.SuccessResponse(map[string]any{
		"items": items, "total": total, "page": page, "pageSize": pageSize,
	})
}

type ReviewActionReq struct {
	RevisionId uint64 `json:"revisionId"`
	Reason     string `json:"reason" validate:"max=512"`
	Kind       string `json:"kind" validate:"required,oneof=topic post sticker"`
	Id         uint64 `json:"id" validate:"required"`
	Approve    bool   `json:"approve"`
}

// ReviewAction 审核通过（ProcessStatus=0）或拒绝（ProcessStatus=1）。
func ReviewAction(req component.BetterRequest[ReviewActionReq]) component.Response {
	if req.Params.Kind == "sticker" {
		err := stickerservice.ReviewPersonalSticker(requestContext(req.GinContext), req.Params.Id, req.Params.Approve, req.UserId)
		switch {
		case errors.Is(err, stickerservice.ErrNotFound):
			return component.FailResponseCode(component.MessageAdminReviewNotFound, nil)
		case errors.Is(err, stickerservice.ErrReviewProcessed):
			return component.FailResponseCode(component.MessageAdminReviewProcessed, nil)
		case err != nil:
			return component.FailResponseCode(component.MessageAdminReviewFailed, nil)
		}
		optlogger.UserOptCode(req.UserId, optlogger.ReviewSticker, req.Params.Id, "admin.opt.review.sticker", optlogger.MessageParams{"approve": req.Params.Approve})
		return component.SuccessResponseCode("success", component.MessageOperationSuccess, nil)
	}
	return reviewContent(requestContext(req.GinContext), req.Params, req.UserId, false)
}

// reviewContent 审核动作的唯一实现：人工审核（后台队列/前台版主工作台）与先发后审
// 的自动结论（automatic=true，actorID=0）共用，保证状态、附件、搜索索引与补发事件
// 完全一致。自动结论不回写人工标签、不记操作日志；自动通过不通知作者（发布时
// 已告知通过后公开），自动拒绝照常通知。
func reviewContent(ctx context.Context, params ReviewActionReq, actorID uint64, automatic bool) component.Response {
	if !automatic && !params.Approve {
		var err error
		params.Reason, err = publicationservice.NormalizeRejectionReason(params.Reason)
		if err != nil {
			return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
		}
	}
	post := posts.Get(params.Id)
	if params.Kind == "topic" {
		post = posts.Get(topics.Get(params.Id).FirstPostId)
	}
	if post.LatestRevisionId != 0 {
		if params.RevisionId == 0 || params.RevisionId != post.LatestRevisionId {
			return component.FailResponseCode(component.MessageAdminReviewProcessed, nil)
		}
		action := moderationDecision.ActionBlock
		if params.Approve {
			action = moderationDecision.ActionAllow
		}
		if err := publicationservice.Review(ctx, params.RevisionId, action, params.Reason, actorID); err != nil {
			if errors.Is(err, publicationservice.ErrUnavailable) {
				return component.FailResponseCode(component.MessageAdminReviewProcessed, nil)
			}
			return component.FailResponseCode(component.MessageOperationFailed, nil)
		}
		if !automatic {
			optlogger.UserOptCode(actorID, optlogger.EditTopic, post.TopicId, "admin.opt.review.post", optlogger.MessageParams{"id": post.Id, "topicId": post.TopicId, "approve": params.Approve, "revisionId": params.RevisionId})
		}
		return component.SuccessResponseCode("success", component.MessageOperationSuccess, nil)
	}

	targetStatus := int8(0)
	if !params.Approve {
		targetStatus = 1
	}
	if params.Kind == "topic" {
		topic := topics.Get(params.Id)
		if topic.Id == 0 {
			return component.FailResponseCode(component.MessageAdminReviewNotFound, nil)
		}
		// wiki 分站内容走 wiki 修订审核流程（review N1）：禁止在论坛审核队列
		// 直接通过/拒绝 wiki 主题，避免绕过 wiki_page_revisions 状态流转。
		if topic.TopicType == topics.TopicTypeWiki {
			return component.FailResponseCode(component.MessageAdminReviewTargetInvalid, nil)
		}
		if topic.ProcessStatus != topics.ProcessStatusPending {
			return component.FailResponseCode(component.MessageAdminReviewProcessed, nil)
		}
		var priorPublic postRevisions.Entity
		var hasPriorPublic bool
		usePublicationBaseline := agentinstance.Current().ID != "" && agentinstance.Current().Epoch != ""
		if err := db.ConnectContext(ctx).Transaction(func(tx *gorm.DB) error {
			// Match first-post edits: post before topic, then participants/Agent.
			if topic.FirstPostId > 0 {
				if _, err := posts.GetUnscopedTx(tx, topic.FirstPostId); err != nil {
					return err
				}
			}
			if !params.Approve && !automatic {
				revisionID, err := publicationservice.RecordLegacyRejectionTx(tx, topic.FirstPostId, actorID, params.Reason)
				if err != nil {
					return err
				}
				params.RevisionId = revisionID
			}
			if err := topics.UpdateProcessStatusTx(tx, topic.Id, targetStatus); err != nil {
				return err
			}
			// 首楼同步状态
			if topic.FirstPostId > 0 {
				if err := posts.UpdateProcessStatusTx(tx, topic.FirstPostId, targetStatus); err != nil {
					return err
				}
				if params.Approve {
					if usePublicationBaseline {
						var err error
						priorPublic, hasPriorPublic, err = agenteventservice.PreviousPublicTx(tx, topic.FirstPostId)
						if err != nil {
							return err
						}
					}
					post, err := posts.GetUnscopedTx(tx, topic.FirstPostId)
					if err != nil {
						return err
					}
					if err := agenteventservice.CapturePublicTx(tx, &post); err != nil {
						return err
					}
				}
			}
			if !params.Approve {
				if err := agenteventservice.WithdrawContentTx(tx, topic.Id, 0); err != nil {
					return err
				}
			}
			if params.Approve && !hasPriorPublic {
				previouslyPublished := false
				if !usePublicationBaseline {
					var err error
					previouslyPublished, err = userActivities.HasRecordTx(tx, userActivities.ActionPost, userActivities.SubjectTopic, topic.Id)
					if err != nil {
						return err
					}
				}
				if !previouslyPublished {
					if err := pointservice.RewardPublicationTx(tx, topic.Id, topic.FirstPostId); err != nil {
						return err
					}
				}
			}
			return searchservice.EnqueueTopicSearchTask(tx, topic.Id)
		}); err != nil {
			if errors.Is(err, publicationservice.ErrUnavailable) {
				return component.FailResponseCode(component.MessageAdminReviewProcessed, nil)
			}
			return component.FailResponseCode(component.MessageAdminReviewFailed,
				component.MessageParams{"error": err.Error()})
		}
		topic.ProcessStatus = targetStatus
		if params.Approve {
			// 待审期间登记为 PENDING 的图片随内容一起公开（issue #975）。
			fileusageservice.PromotePendingTopicFiles(topic.Id, topic.FirstPostId)
		}
		// 审核后无条件重建搜索索引（issue #132）：拒绝（ProcessStatus→blocked）
		// 时 BuildSingleTopicSearchDocument 会把文档从索引删除，避免被拒话题
		// 残留在公共搜索；批准时 upsert 恢复（下方事件也会重建，幂等）。
		firstPost := posts.Get(topic.FirstPostId)
		if !automatic {
			moderationservice.RecordAIHumanOutcome(moderationDecision.SubjectTopic, topic.Id, postContentWrittenAt(firstPost), params.Approve, actorID)
		}
		if !automatic || !params.Approve {
			notifyReviewResult(topic.UserId, params.Approve, topic.Id, reviewSubjectTitle(topic.Title, topic.Excerpt), 0, 0)
		}
		hotdataserve.InvalidateTopicListCacheForCategories(topic.CategoryIds...)
		// 批准后补发事件：新建主题发完整发布事件（搜索索引/统计/积分/活动/通知），
		// 编辑主题仅重建索引与通知，避免重复积分。
		if params.Approve && topic.Status == 1 {
			if hasPriorPublic {
				eventbus.Publish(eventbus.DetachedContext(ctx), &eventhandlers.PostUpdatedEvent{TopicId: topic.Id, PostId: firstPost.Id, PostNo: firstPost.PostNo, UserId: firstPost.UserId, OldContent: priorPublic.Content, NewContent: firstPost.Content, IsAnonymous: firstPost.IsAnonymous})
			}
			if hasPriorPublic || (!usePublicationBaseline && userActivities.HasRecord(userActivities.ActionPost, userActivities.SubjectTopic, topic.Id)) {
				eventbus.Publish(eventbus.DetachedContext(ctx), &eventhandlers.TopicUpdatedEvent{Topic: &topic, FirstPost: &firstPost})
			} else {
				if topic.PersonaUID == "" {
					userStatistics.WriteTopic(topic.UserId)
				}
				eventbus.Publish(eventbus.DetachedContext(ctx), &eventhandlers.TopicPublishedEvent{Topic: &topic, FirstPost: &firstPost})
			}
		}
		if !automatic {
			optlogger.UserOptCode(actorID, optlogger.EditTopic, topic.Id, "admin.opt.review.topic",
				optlogger.MessageParams{"id": topic.Id, "approve": params.Approve, "revisionId": params.RevisionId})
		}
	} else {
		post := posts.Get(params.Id)
		if post.Id == 0 {
			return component.FailResponseCode(component.MessageAdminReviewNotFound, nil)
		}
		// 仅 wiki 首楼（post_no<=1）由 wiki 修订审核流程管理，禁止在论坛队列直接审核；
		// wiki 分站评论（post_no>1）仍走论坛审核队列（review N1）。
		if topicEntity := topics.GetSimple(post.TopicId); topicEntity.TopicType == topics.TopicTypeWiki && post.PostNo <= 1 {
			return component.FailResponseCode(component.MessageAdminReviewTargetInvalid, nil)
		}
		if post.ProcessStatus != posts.ProcessStatusPending {
			return component.FailResponseCode(component.MessageAdminReviewProcessed, nil)
		}
		topicEntity := topics.GetSimple(post.TopicId)
		var priorPublic postRevisions.Entity
		var hasPriorPublic bool
		usePublicationBaseline := agentinstance.Current().ID != "" && agentinstance.Current().Epoch != ""
		if err := db.ConnectContext(ctx).Transaction(func(tx *gorm.DB) error {
			if !params.Approve && !automatic {
				revisionID, err := publicationservice.RecordLegacyRejectionTx(tx, post.Id, actorID, params.Reason)
				if err != nil {
					return err
				}
				params.RevisionId = revisionID
			}
			if err := posts.UpdateProcessStatusTx(tx, post.Id, targetStatus); err != nil {
				return err
			}
			if params.Approve {
				if usePublicationBaseline {
					var err error
					priorPublic, hasPriorPublic, err = agenteventservice.PreviousPublicTx(tx, post.Id)
					if err != nil {
						return err
					}
				}
				if err := agenteventservice.CapturePublicTx(tx, &post); err != nil {
					return err
				}
			} else {
				if err := agenteventservice.WithdrawContentTx(tx, post.TopicId, post.Id); err != nil {
					return err
				}
			}
			if params.Approve && !hasPriorPublic {
				previouslyPublished := false
				if !usePublicationBaseline {
					var err error
					previouslyPublished, err = userActivities.HasRecordTx(tx, userActivities.ActionComment, userActivities.SubjectPost, post.Id)
					if err != nil {
						return err
					}
				}
				if !previouslyPublished {
					if err := pointservice.RewardPublicationTx(tx, topicEntity.Id, post.Id); err != nil {
						return err
					}
				}
			}
			return searchservice.EnqueueTopicSearchTask(tx, topicEntity.Id)
		}); err != nil {
			if errors.Is(err, publicationservice.ErrUnavailable) {
				return component.FailResponseCode(component.MessageAdminReviewProcessed, nil)
			}
			return component.FailResponseCode(component.MessageAdminReviewFailed,
				component.MessageParams{"error": err.Error()})
		}
		if params.Approve {
			fileusageservice.PromotePendingPostFiles(post.Id)
		}
		if !automatic {
			moderationservice.RecordAIHumanOutcome(moderationDecision.SubjectPost, post.Id, postContentWrittenAt(post), params.Approve, actorID)
		}
		if !automatic || !params.Approve {
			notifyReviewResult(post.UserId, params.Approve, topicEntity.Id, reviewSubjectTitle(topicEntity.Title, ""), post.Id, post.PostNo)
		}
		hotdataserve.InvalidateTopicListCacheForCategories(topicEntity.CategoryIds...)
		// 批准后补发事件：仅对新建待审回复补发（编辑场景创建时已发布过事件）。
		if params.Approve && hasPriorPublic {
			eventbus.Publish(eventbus.DetachedContext(ctx), &eventhandlers.PostUpdatedEvent{TopicId: post.TopicId, PostId: post.Id, PostNo: post.PostNo, UserId: post.UserId, OldContent: priorPublic.Content, NewContent: post.Content, IsAnonymous: post.IsAnonymous})
		}
		if params.Approve && !hasPriorPublic && (usePublicationBaseline || !userActivities.HasRecord(userActivities.ActionComment, userActivities.SubjectPost, post.Id)) {
			if !post.IsAnonymous {
				userStatistics.WriteComment(post.UserId)
			}
			topicEntity := topics.GetSimple(post.TopicId)
			replyToAuthorID := uint64(0)
			if post.ReplyToPostId > 0 {
				if parent := posts.Get(post.ReplyToPostId); parent.Id > 0 {
					replyToAuthorID = parent.UserId
				}
			}
			eventbus.Publish(eventbus.DetachedContext(ctx), &eventhandlers.CommentCreatedEvent{
				TopicId:             post.TopicId,
				PostId:              post.Id,
				PostNo:              post.PostNo,
				UserId:              post.UserId,
				Content:             post.Content,
				TopicAuthorId:       topicEntity.UserId,
				ReplyToPostId:       post.ReplyToPostId,
				ReplyToPostAuthorId: replyToAuthorID,
				IsAnonymous:         post.IsAnonymous, PersonaUID: post.PersonaUID,
			})
		}
		if !automatic {
			optlogger.UserOptCode(actorID, optlogger.EditTopic, post.TopicId, "admin.opt.review.post",
				optlogger.MessageParams{"id": post.Id, "topicId": post.TopicId, "approve": params.Approve, "revisionId": params.RevisionId})
		}
	}
	return component.SuccessResponseCode("success", component.MessageOperationSuccess, nil)
}

// GetTermsOfService 获取服务条款配置
func GetTermsOfService(req component.BetterRequest[component.Null]) component.Response {
	config := pageConfig.GetConfigByPageType(pageConfig.TermsOfService, defaultconfig.GetDefaultTermsOfServiceConfig())
	return component.SuccessResponse(config)
}

// GetPrivacyPolicy 获取隐私政策配置
func GetPrivacyPolicy(req component.BetterRequest[component.Null]) component.Response {
	config := pageConfig.GetConfigByPageType(pageConfig.PrivacyPolicy, defaultconfig.GetDefaultPrivacyPolicyConfig())
	return component.SuccessResponse(config)
}

type SaveTermsOfServiceReq struct {
	Settings pageConfig.TermsOfServiceConfig `json:"settings" validate:"required"`
}

// SaveTermsOfService 保存服务条款配置
func SaveTermsOfService(req component.BetterRequest[SaveTermsOfServiceReq]) component.Response {
	req.Params.Settings.HtmlContent = ""
	return savePageConfig(pageConfig.TermsOfService, req.Params.Settings, hotdataserve.ClearTermsOfServiceConfigCache)
}

type SavePrivacyPolicyReq struct {
	Settings pageConfig.PrivacyPolicyConfig `json:"settings" validate:"required"`
}

// SavePrivacyPolicy 保存隐私政策配置
func SavePrivacyPolicy(req component.BetterRequest[SavePrivacyPolicyReq]) component.Response {
	req.Params.Settings.HtmlContent = ""
	return savePageConfig(pageConfig.PrivacyPolicy, req.Params.Settings, hotdataserve.ClearPrivacyPolicyConfigCache)
}
