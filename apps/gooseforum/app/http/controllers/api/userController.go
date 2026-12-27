package api

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"mime/multipart"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/algorithm"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/captchaOpt"
	dbconnect "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/eventbus"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/i18n"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/imagepolicy"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/vo"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/filemodel/filedata"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderationLog"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userFollow"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agentservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/badgeservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/emailactivationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/eventhandlers"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/fileusageservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/mailservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/moderationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/oauthservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/tokenservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/urlconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/userservice"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

func GetCaptcha(req component.BetterRequest[component.Null]) component.Response {
	captchaId, captchaImg := captchaOpt.GenerateCaptcha()
	return component.SuccessResponse(map[string]any{
		"captchaId":  captchaId,
		"captchaImg": captchaImg,
	})
}

type GetUserCardReq struct {
	UserId uint64 `form:"userId" json:"userId" binding:"required"`
}

func GetUserCard(req component.BetterRequest[GetUserCardReq]) component.Response {
	userId := req.Params.UserId
	card, ok := userservice.GetUserCard(userId)
	if !ok {
		// 已注销（软删）账号仍可能保留历史内容，渲染专门的注销用户卡片（PRD R10）。
		if users.IsAccountClosed(userId) {
			return component.SuccessResponse(&vo.UserCard{
				UserId:          userId,
				AvatarUrl:       urlconfig.GetDefaultAvatar(),
				IsAccountClosed: true,
				Badges:          []badgeservice.UserBadge{},
				DisplayBadges:   []badgeservice.UserBadge{},
			})
		}
		return component.FailResponseCode(component.MessageUserNotFound, nil)
	}
	currentUserId := req.UserId
	card.IsSelf = currentUserId == userId
	card.IsFollowing = false
	card.IsMutualFollowing = false
	if currentUserId > 0 && currentUserId != userId {
		card.IsFollowing = userFollow.IsFollowing(currentUserId, userId)
		card.IsMutualFollowing = userFollow.MutualFollowingMap(currentUserId, []uint64{userId})[userId]
	}

	return component.SuccessResponse(card)
}

// emailChangeCooldown 邮箱变更冷静期：变更后 24 小时内新邮箱不能用于密码重置。
const emailChangeCooldown = 24 * time.Hour

type EditUserEmailReq struct {
	Email    string `json:"email" validate:"required,email"`
	Password string `json:"password" validate:"required"`
}

// EditUserEmail 两阶段换绑第一阶段（issue #678）：验证开关开启时只把新邮箱
// 写入暂存（pending_email）并向新地址发送确认邮件，当前 email 与激活状态
// 保持不变——旧邮箱在切换完成前持续可登录/找回/占用，封死「换绑释放旧邮箱
// →旧邮箱再注册」的养号循环。新邮箱激活链接验证通过后由
// users.CompletePendingEmailSwitch 原子切换（见 ActivateAccount）。
// 验证开关关闭时保留旧的即时切换语义（邮箱在该模式下不是验证通道）。
// 修改邮箱需要登录密码二次确认（与 ChangePassword 一致），校验失败在触碰数据库前拒绝。
func EditUserEmail(req component.BetterRequest[EditUserEmailReq]) component.Response {
	userEntity, err := req.GetUser()
	if err != nil {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}

	if err = algorithm.VerifyEncryptPassword(userEntity.Password, req.Params.Password); err != nil {
		if userEntity.Email == "" && oauthservice.HasOAuthBinding(userEntity.Id) {
			return component.FailResponseCode(component.MessageAuthPasswordOAuthRequired, nil)
		}
		return component.FailResponseCode(component.MessageAuthOldPasswordInvalid, nil)
	}

	newEmail := strings.ToLower(strings.TrimSpace(req.GetParams().Email))

	if err := component.ValidateEmailDomain(newEmail); err != nil {
		return component.FailResponseError(err)
	}

	// 重复绑定当前邮箱视同已占用（与旧语义一致；待激活账号重发验证邮件走
	// resend-activation-email）。
	if newEmail == userEntity.Email {
		return component.FailResponseCode(component.MessageAuthEmailExists, nil)
	}
	// 占用检查：当前 email + 其他账号仍在窗口内的换绑暂存（本人除外——
	// 重新暂存同一邮箱 = 再次发起换绑）。
	if users.ExistEmailOrFreshPending(newEmail, userEntity.Id) {
		return component.FailResponseCode(component.MessageAuthEmailExists, nil)
	}

	securityConfig := hotdataserve.GetSecuritySettingsConfigCache()
	if !securityConfig.EnableEmailVerification {
		// 邮箱不是验证通道：保留即时切换 + 重置激活的旧语义。
		oldEmail := userEntity.Email
		now := time.Now()
		if err = users.UpdateEmailVerificationDisabled(userEntity.Id, newEmail, now); err != nil {
			return component.FailResponseCode(component.MessageUserUpdateFailed, nil)
		}
		// 定向更新绕过了 SaveUser 的缓存刷新：手动失效，避免中间件 2 分钟读到旧邮箱/激活态。
		userservice.InvalidateUserInfoCache(userEntity.Id)
		userEntity.Email = newEmail
		userEntity.ClearPendingEmail()
		userEntity.IsActivated = users.ActivationPending
		userEntity.ActivatedAt = nil
		userEntity.EmailChangedAt = &now
		if err = emailactivationservice.SendActivationEmail(&userEntity); err != nil {
			slog.Info("验证邮件发送失败", "error", err)
		}
		queueEmailChangedNotice(userEntity, oldEmail, newEmail)
		return component.SuccessResponseCode("更新成功", component.MessageUserUpdateSuccess, nil)
	}

	// Claim and expire the address atomically with the registration path.
	oldEmail := userEntity.Email
	now := time.Now()
	// 定向列更新写入暂存（issue #678 review）：全行 Save 会把读取时的
	// password/token_version 一并回写，与并发的改密 CAS 互踩；定向更新
	// 只碰暂存两列，且天然受部分唯一索引约束。
	if err = users.StagePendingEmail(userEntity.Id, newEmail, now); err != nil {
		if errors.Is(err, users.ErrEmailOccupied) {
			return component.FailResponseCode(component.MessageAuthEmailExists, nil)
		}
		return component.FailResponseCode(component.MessageUserUpdateFailed, nil)
	}
	userservice.InvalidateUserInfoCache(userEntity.Id)
	userEntity.PendingEmail = newEmail
	userEntity.PendingEmailAt = &now
	// 新邮箱：变更确认邮件（令牌绑定 pending_email）。
	confirmationErr := emailactivationservice.SendPendingEmailActivation(&userEntity, newEmail)
	if confirmationErr != nil {
		slog.Info("换绑确认邮件入队未获确认", "error", confirmationErr)
	}

	// 旧邮箱：变更申请通知（失败只记日志，不阻断成功响应；这是邮箱所有者
	// 得知变更申请的主要途径，Error 级暴露以便告警/审计）。
	if oldEmail != "" {
		if err = mailservice.AddToQueue(mailservice.EmailTask{
			To:       oldEmail,
			Username: userEntity.Username,
			NewEmail: newEmail,
			Type:     "email_change_pending",
			Locale:   userEntity.Locale,
		}); err != nil {
			slog.Error("换绑申请通知入队失败", "userId", userEntity.Id, "oldEmail", oldEmail, "error", err)
		}
	}

	if confirmationErr != nil {
		return component.SuccessResponseCode("新邮箱已暂存，确认邮件发送状态未确认。如未收到，请在邮箱设置重发。", component.MessageUserEmailChangeEmailRetry, nil)
	}
	return component.SuccessResponseCode("验证邮件已发送，请在新邮箱完成确认", component.MessageUserUpdateSuccess, nil)
}

// queueEmailChangedNotice 向旧邮箱发送最终变更通知（即时切换路径复用；
// 两阶段路径的最终通知在切换完成时发送）。
func queueEmailChangedNotice(userEntity users.EntityComplete, oldEmail, newEmail string) {
	if oldEmail == "" {
		return
	}
	if err := mailservice.AddToQueue(mailservice.EmailTask{
		To:       oldEmail,
		Username: userEntity.Username,
		NewEmail: newEmail,
		Type:     "email_changed",
		Locale:   userEntity.Locale,
	}); err != nil {
		slog.Error("邮箱变更通知入队失败", "userId", userEntity.Id, "oldEmail", oldEmail, "error", err)
	}
}

func ResendActivationEmail(req component.BetterRequest[component.Null]) component.Response {
	userEntity, err := req.GetUser()
	if err != nil || userEntity.Id == 0 {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}

	result, err := emailactivationservice.Resend(userEntity)
	if err != nil {
		if errors.Is(err, emailactivationservice.ErrDisabled) {
			return component.FailResponseCode(component.MessageAuthActivationDisabled, nil)
		}
		if errors.Is(err, emailactivationservice.ErrAlreadyVerified) {
			return component.FailResponseCode(component.MessageAuthActivationAlreadyVerified, nil)
		}
		if errors.Is(err, emailactivationservice.ErrCooldown) {
			return component.FailResponseCode(component.MessageAuthActivationResendCooldown, component.MessageParams{
				"retryAfterSeconds": result.RetryAfterSeconds,
			})
		}
		if errors.Is(err, emailactivationservice.ErrDailyLimit) {
			return component.FailResponseCode(component.MessageAuthActivationResendDaily, component.MessageParams{
				"limit": result.DailyLimit,
			})
		}
		slog.Error("resend activation email failed", "userId", userEntity.Id, "err", err)
		return component.FailResponseCode(component.MessageAuthActivationResendFailed, nil)
	}

	return component.SuccessResponseCode(map[string]any{
		"remainingToday": result.RemainingToday,
	}, component.MessageAuthActivationResendSuccess, component.MessageParams{
		"remainingToday": result.RemainingToday,
	})
}

type EditUsernameReq struct {
	Username string `json:"username" validate:"required"`
}

// EditUsername updates the current user's username.
func EditUsername(req component.BetterRequest[EditUsernameReq]) component.Response {
	userEntity, err := req.GetUser()
	if err != nil {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}
	newUsername := req.GetParams().Username
	if !component.ValidateUsername(newUsername) {
		return component.FailResponseCode(component.MessageAuthUsernameInvalid, nil)
	}
	// 保留/禁用用户名检查
	if _, err := moderationservice.CheckUsernameAllowed(newUsername); err != nil {
		return component.FailResponseError(err)
	}
	if users.ExistUsername(newUsername) {
		return component.FailResponseCode(component.MessageAuthUsernameExists, nil)
	}
	err = userservice.UpdateUserFields(userEntity.Id, map[string]any{"username": newUsername})
	if err != nil {
		return component.FailResponseCode(component.MessageUserUpdateFailed, nil)
	}

	eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.UserSearchIndexUpdatedEvent{UserId: userEntity.Id})

	return component.SuccessResponseCode("更新成功", component.MessageUserUpdateSuccess, nil)
}

type EditUserInfoReq struct {
	Nickname            string                    `json:"nickname"`
	Bio                 string                    `json:"bio"`
	Signature           string                    `json:"signature"`
	Website             string                    `json:"website"`
	WebsiteName         string                    `json:"websiteName"`
	Locale              string                    `json:"locale,omitempty"`
	ExternalInformation users.ExternalInformation `json:"externalInformation"`
}

// EditUserInfo updates the current user's profile fields.
func EditUserInfo(req component.BetterRequest[EditUserInfoReq]) component.Response {
	userEntity, err := req.GetUser()
	if err != nil {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}

	// 昵称与用户名同一份保留/禁用名单（整串归一化全等），防冒充性昵称
	// （"官方/客服/管理员" 等）。昵称非空才检查；空 = 保留系统随机默认。
	if nickname := strings.TrimSpace(req.Params.Nickname); nickname != "" {
		if _, err := moderationservice.CheckNicknameAllowed(nickname); err != nil {
			return component.FailResponseError(err)
		}
	}
	// 个人资料自由文本（bio/signature/website/websiteName）做内容敏感词
	// 拦截（精确子串，block）。命中即拒并写审核日志，不落库。
	profileText := strings.Join([]string{
		req.Params.Bio,
		req.Params.Signature,
		req.Params.Website,
		req.Params.WebsiteName,
	}, "\n")
	if words := moderationservice.FindSensitiveWords(profileText); len(words) > 0 {
		word := words[0]
		moderationservice.SensitiveContentBlocked(req.UserId, moderationLog.SubjectUserProfile, 0, word, truncateExcerpt(profileText))
		return component.FailResponseCode(
			component.MessageContentSensitiveBlocked,
			component.MessageParams{"word": word, "words": words},
		)
	}

	userEntity.Nickname = req.Params.Nickname
	// 全字段覆盖：bio/signature 允许清空（空字符串也要落库）
	userEntity.Bio = req.Params.Bio
	userEntity.Signature = req.Params.Signature
	userEntity.Website = req.Params.Website
	userEntity.WebsiteName = req.Params.WebsiteName
	if strings.TrimSpace(req.Params.Locale) != "" {
		userEntity.Locale = i18n.Normalize(req.Params.Locale)
	}
	userEntity.ExternalInformation = req.Params.ExternalInformation
	externalInformationJSON, err := json.Marshal(userEntity.ExternalInformation)
	if err != nil {
		return component.FailResponseCode(component.MessageUserUpdateFailed, nil)
	}

	err = userservice.UpdateUserFields(userEntity.Id, map[string]any{
		"nickname":             userEntity.Nickname,
		"bio":                  userEntity.Bio,
		"signature":            userEntity.Signature,
		"website":              userEntity.Website,
		"website_name":         userEntity.WebsiteName,
		"locale":               userEntity.Locale,
		"external_information": string(externalInformationJSON),
	})
	if err != nil {
		return component.FailResponseCode(component.MessageUserUpdateFailed, nil)
	}
	eventbus.Publish(detachedRequestContext(req.GinContext), &eventhandlers.UserSearchIndexUpdatedEvent{UserId: userEntity.Id})
	return component.SuccessResponseCode("更新成功", component.MessageUserUpdateSuccess, nil)
}

type EditUserProfileCoverReq struct {
	ProfileCoverUrl string `json:"profileCoverUrl"`
}

// EditUserProfileCover updates the current user's profile cover.
func EditUserProfileCover(req component.BetterRequest[EditUserProfileCoverReq]) component.Response {
	userEntity, err := req.GetUser()
	if err != nil {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}

	coverURL := strings.TrimSpace(req.Params.ProfileCoverUrl)
	// 解析封面（存储配置缓存 + 文件库读）必须在事务外完成：事务里只走 tx 读写 file_usages/users。
	coverRef, err := fileusageservice.ResolveCover(userEntity.Id, coverURL)
	if err != nil {
		return component.FailResponseCode(component.MessageUserUpdateFailed, nil)
	}
	// 封面只有 URL、靠内容引用保护：URL 落库与 ACTIVE 引用必须同一事务，否则可能出现
	// 「URL 存下来但引用没写成」——访客读不到、孤儿清理也会删掉它（issue #1365）。
	if err := dbconnect.Connect().Transaction(func(tx *gorm.DB) error {
		if err := userservice.UpdateUserFieldsTx(tx, userEntity.Id, map[string]any{"profile_cover_url": coverURL}); err != nil {
			return err
		}
		return fileusageservice.ReplaceCoverTx(tx, userEntity.Id, coverRef)
	}); err != nil {
		return component.FailResponseCode(component.MessageUserUpdateFailed, nil)
	}
	userEntity.ProfileCoverUrl = coverURL
	userservice.InvalidateUserFields(userEntity.Id)
	return component.SuccessResponseCode("更新成功", component.MessageUserUpdateSuccess, nil)
}

type SetPresetAvatarReq struct {
	AvatarUrl string `json:"avatarUrl" validate:"required"`
}

// SetPresetAvatar switches the current user to a built-in avatar.
func SetPresetAvatar(req component.BetterRequest[SetPresetAvatarReq]) component.Response {
	userEntity, err := req.GetUser()
	if err != nil {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}

	avatarUrl := strings.TrimSpace(req.Params.AvatarUrl)
	if !isAllowedPresetAvatar(avatarUrl) {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}

	userEntity.AvatarUrl = avatarUrl
	if err := userservice.UpdateUserFields(userEntity.Id, map[string]any{"avatar_url": avatarUrl}); err != nil {
		return component.FailResponseCode(component.MessageUserUpdateFailed, nil)
	}
	return component.SuccessResponse(map[string]string{
		"avatarUrl": userEntity.GetWebAvatarUrl(),
	})
}

type WearBadgeReq struct {
	BadgeCode string `json:"badgeCode"`
}

func WearBadge(req component.BetterRequest[WearBadgeReq]) component.Response {
	badgeCode := strings.TrimSpace(req.Params.BadgeCode)
	if !userservice.SetWornBadge(req.UserId, badgeCode) {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}
	return component.SuccessResponseCode("更新成功", component.MessageUserUpdateSuccess, nil)
}

func isAllowedPresetAvatar(avatarUrl string) bool {
	for i := 1; i <= 12; i++ {
		if avatarUrl == fmt.Sprintf("/static/pic/%d.webp", i) {
			return true
		}
	}
	return false
}

// UploadAvatar stores a new avatar for the current user.
func UploadAvatar(c *gin.Context) {
	postingConfig := hotdataserve.GetPostingSettingsConfigCache()
	if !postingConfig.UploadControl.AllowAttachments {
		c.JSON(200, component.FailDataCode(component.MessageUploadAttachmentDisabled, nil))
		return
	}

	userId := c.GetUint64("userId")

	if userId == 0 {
		c.JSON(200, component.FailDataCode(component.MessageAuthRequired, nil))
		return
	}

	userEntity, err := users.Get(userId)
	if err != nil {
		c.JSON(200, component.FailDataCode(component.MessageUserFetchFailed, nil))
		return
	}

	if code, err := component.CheckUserPermission(&userEntity, component.PermissionActionUploadAttachment); err != nil {
		c.JSON(code, component.FailDataError(err))
		return
	}

	if postingConfig.UploadControl.NewUserUploadCooldownMinutes > 0 {
		cooldownTime := userEntity.CreatedAt.Add(time.Duration(postingConfig.UploadControl.NewUserUploadCooldownMinutes) * time.Minute)
		if time.Now().Before(cooldownTime) {
			minutes := postingConfig.UploadControl.NewUserUploadCooldownMinutes
			availableAt := cooldownTime.Format(time.RFC3339)
			c.JSON(200, component.FailDataCode(
				component.MessageUploadCooldown,

				component.MessageParams{"minutes": minutes, "availableAt": availableAt}))
			return
		}
	}

	targetID := userId
	if raw := c.PostForm("agentId"); raw != "" {
		agentID, parseErr := strconv.ParseUint(raw, 10, 64)
		if parseErr != nil || agentID == 0 {
			c.JSON(200, component.FailDataCode(component.MessageRequestInvalidParams, nil))
			return
		}
		if !agentservice.CanManage(userId, agentID) {
			c.JSON(200, component.FailDataCode(component.MessagePermissionDenied, nil))
			return
		}
		view, targetErr := agentservice.Get(agentID)
		if targetErr != nil {
			c.JSON(200, component.FailDataCode(component.MessageAdminAgentNotFound, nil))
			return
		}
		targetID = view.User.Id
	}
	files, err := avatarFormFiles(c)
	if err != nil {
		slog.Error(err.Error())
		c.JSON(200, component.FailDataCode(component.MessageUploadFileMissing, nil))
		return
	}

	fileCount := files.Count()
	if postingConfig.UploadControl.MaxDailyUploadsPerUser > 0 {
		count := filedata.CountDailyUploads(userId)
		if count+int64(fileCount) > int64(postingConfig.UploadControl.MaxDailyUploadsPerUser) {
			c.JSON(200, component.FailDataCode(
				component.MessageUploadDailyLimitAvatar,

				component.MessageParams{"count": count, "fileCount": fileCount}))
			return
		}
	}

	maxSize := avatarUploadMaxSize()
	if configMaxSize := int64(postingConfig.UploadControl.MaxAttachmentSizeKb) * 1024; configMaxSize > 0 && configMaxSize < maxSize {
		maxSize = configMaxSize
	}
	policy := imageUploadPolicy{MaxSize: maxSize, AllowedExts: imagepolicy.EffectiveAllowedExtensions(postingConfig.UploadControl.AuthorizedExtensions)}

	mainData, mainType, err := readAvatarUploadFile(files.Main, policy)
	if err != nil {
		writeAvatarUploadError(c, err)
		return
	}

	var fileEntities []*filedata.Entity
	if files.AvatarMedium == nil {
		fileEntity, err := filedata.SaveAvatar(userId, mainData, mainType)
		if err != nil {
			c.JSON(200, component.FailDataCode(
				component.MessageUploadSaveFailed,

				component.MessageParams{"error": err.Error()}))
			return
		}
		fileEntities = []*filedata.Entity{fileEntity}
	} else {
		uploads := make([]filedata.AvatarUpload, 0, 2)
		uploads = append(uploads, filedata.AvatarUpload{
			ContentType: mainType,
			Data:        mainData,
		})
		mediumData, mediumType, err := readAvatarUploadFile(files.AvatarMedium, policy)
		if err != nil {
			writeAvatarUploadError(c, err)
			return
		}
		uploads = append(uploads, filedata.AvatarUpload{
			ContentType: mediumType,
			Data:        mediumData,
		})

		fileEntities, err = filedata.SaveAvatarSet(userId, uploads)
		if err != nil {
			c.JSON(200, component.FailDataCode(
				component.MessageUploadSaveFailed,

				component.MessageParams{"error": err.Error()}))
			return
		}
	}

	userEntity.AvatarUrl = fileEntities[0].Name
	if targetID != userId {
		_, err = agentservice.Update(targetID, agentservice.UpdateParams{ActorID: userId, AvatarUrl: &userEntity.AvatarUrl})
	} else {
		err = userservice.UpdateUserFields(userEntity.Id, map[string]any{"avatar_url": userEntity.AvatarUrl})
	}
	if err != nil {
		if errors.Is(err, agentservice.ErrManagementDenied) {
			c.JSON(200, component.FailDataCode(component.MessagePermissionDenied, nil))
			return
		}
		c.JSON(200, component.FailDataCode(component.MessageUserUpdateFailed, nil))
		return
	}

	fileNames := make([]string, 0, len(fileEntities))
	for _, fileEntity := range fileEntities {
		if fileEntity != nil {
			fileNames = append(fileNames, fileEntity.Name)
		}
	}
	fileusageservice.ReplaceAvatar(targetID, fileNames)

	response := map[string]string{
		"avatarUrl": urlconfig.FilePath(fileEntities[0].Name),
	}
	if len(fileEntities) > 1 {
		response["avatarMediumUrl"] = urlconfig.FilePath(fileEntities[1].Name)
	}
	c.JSON(200, component.SuccessDataCode(response, component.MessageUploadSuccess, nil))
}

type avatarUploadFiles struct {
	Main         *multipart.FileHeader
	AvatarMedium *multipart.FileHeader
}

func (files avatarUploadFiles) Count() int {
	count := 0
	for _, file := range []*multipart.FileHeader{files.Main, files.AvatarMedium} {
		if file != nil {
			count++
		}
	}
	return count
}

func avatarFormFiles(c *gin.Context) (avatarUploadFiles, error) {
	main, err := c.FormFile("avatar")
	if err != nil {
		return avatarUploadFiles{}, err
	}

	files := avatarUploadFiles{Main: main}
	files.AvatarMedium, _ = c.FormFile("avatarMedium")
	return files, nil
}

func avatarUploadMaxSize() int64 {
	return int64(filedata.MaxFileSize)
}

func readAvatarUploadFile(file *multipart.FileHeader, policy imageUploadPolicy) ([]byte, string, error) {
	if failure := policy.validateDeclaredFilename(file.Filename, file.Size); failure != nil {
		return nil, "", &uploadFailureError{failure: failure}
	}
	if failure := policy.validateDeclaredExtension(file.Filename); failure != nil {
		return nil, "", &uploadFailureError{failure: failure}
	}

	src, err := file.Open()
	if err != nil {
		return nil, "", component.NewMessageError(component.MessageUploadOpenFailed, "打开文件失败", nil)
	}
	defer func() { _ = src.Close() }()

	fileData, err := io.ReadAll(io.LimitReader(src, policy.MaxSize+1))
	if err != nil {
		return nil, "", component.NewMessageError(component.MessageUploadReadFailed, "读取文件失败", nil)
	}
	if int64(len(fileData)) > policy.MaxSize {
		return nil, "", component.NewMessageError(
			component.MessageUploadFileTooLarge,
			fmt.Sprintf("文件大小超过限制，最大允许%dKB", policy.MaxSize/1024),
			component.MessageParams{"maxSizeKb": policy.MaxSize / 1024},
		)
	}
	// 头像与普通图片上传同口径（issue #408 / #1393）：真实类型只由文件头决定，与
	// 声明扩展名冲突时按真实类型存储；空/不支持/不可用字节只回稳定 messageCode。
	contentType, err := detectUploadedImageContent(bytes.NewReader(fileData))
	if err != nil {
		return nil, "", component.NewMessageError(imageContentFailureCode(err), "文件内容不是有效的图片格式", nil)
	}
	if failure := policy.validateDetectedContentType(contentType); failure != nil {
		return nil, "", &uploadFailureError{failure: failure}
	}
	return fileData, contentType, nil
}

// writeAvatarUploadError 保持头像路径的业务失败信封（HTTP 200 + messageCode）：
// 内容/扩展名失败直接回共用策略里的稳定码，其余错误仍走原映射。
func writeAvatarUploadError(c *gin.Context, err error) {
	var failureErr *uploadFailureError
	if errors.As(err, &failureErr) {
		c.JSON(http.StatusOK, failureErr.failure.Data)
		return
	}
	c.JSON(http.StatusOK, component.FailDataError(err))
}

// ChangePasswordReq is the password change request.
type ChangePasswordReq struct {
	OldPassword string `json:"oldPassword" validate:"required"`
	NewPassword string `json:"newPassword" validate:"required"`
}

// ChangePassword updates the current user's password.
func ChangePassword(req component.BetterRequest[ChangePasswordReq]) component.Response {
	userEntity, err := req.GetUser()
	if err != nil {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}
	// 机器人（Agent）账号没有可用密码，也不允许通过改密接口变更。
	if userEntity.IsBot() {
		return component.FailResponseCode(component.MessageAuthOldPasswordInvalid, nil)
	}
	if err = component.ValidatePassword(req.Params.NewPassword, 6); err != nil {
		return component.FailResponseError(err)
	}
	err = algorithm.VerifyEncryptPassword(userEntity.Password, req.Params.OldPassword)
	if err != nil {
		return component.FailResponseCode(component.MessageAuthOldPasswordInvalid, nil)
	}

	// CAS 落库（issue #678 review P1）：单条条件更新写入新哈希并自增
	// token_version（吊销全部既有会话与重置令牌），同时清除换绑暂存——
	// 改密证明账号已收回，已签发的换绑确认链接必须随之失效（激活令牌
	// 不绑定 token_version，不能靠自增吊销）。条件更新同时避免全行 Save
	// 与并发邮箱切换的竞态回写。
	passwordHash, hashErr := algorithm.MakePassword(req.Params.NewPassword)
	if hashErr != nil {
		return component.FailResponseCode(component.MessageAuthPasswordUpdateFailed, nil)
	}
	if err = users.ApplyPasswordChange(userEntity.Id, passwordHash, userEntity.TokenVersion); err != nil {
		if errors.Is(err, users.ErrConcurrentPasswordChange) {
			// 读取与写入之间凭据已被并发变更（改密/全端吊销）：按旧密码
			// 无效处理，客户端重试即走到最新凭据状态。
			slog.Info("密码变更 CAS 未命中", "userId", userEntity.Id)
			return component.FailResponseCode(component.MessageAuthOldPasswordInvalid, nil)
		}
		return component.FailResponseCode(component.MessageAuthPasswordUpdateFailed, nil)
	}
	userservice.InvalidateUserInfoCache(userEntity.Id)

	return component.SuccessResponseCode("密码修改成功", component.MessageAuthPasswordUpdateSuccess, nil)
}

// SetPasswordReq is the first-time password setup request (no old password).
type SetPasswordReq struct {
	NewPassword string `json:"newPassword" validate:"required"`
}

// SetPassword 为无本地可用密码的 OAuth 账号首次设置密码（issue #530）。
// 资格门禁：无邮箱 + 至少一个 OAuth 绑定 + 非 bot。有邮箱的 OAuth 绑定用户
// 走 forgot-password 邮件重置（旧密码校验保留作为会话劫持防线）。设置成功即
// SetPassword（TokenVersion++ 全端吊销），客户端需引导重新登录。设密后重复
// 调用仍允许（登录态本人操作 + password.change 限流），语义为再次改密。
func SetPassword(req component.BetterRequest[SetPasswordReq]) component.Response {
	userEntity, err := req.GetUser()
	if err != nil {
		return component.FailResponseCode(component.MessageUserFetchFailed, nil)
	}
	// 机器人（Agent）账号没有可用密码，也不允许设置。
	if userEntity.IsBot() {
		return component.FailResponseCode(component.MessageAuthOldPasswordInvalid, nil)
	}
	// 资格门禁：仅无邮箱的 OAuth 绑定账号可免旧密码设密。
	if userEntity.Email != "" || !oauthservice.HasOAuthBinding(userEntity.Id) {
		return component.FailResponseCode(component.MessageAuthPasswordSetNotAllowed, nil)
	}
	if err = component.ValidatePassword(req.Params.NewPassword, 6); err != nil {
		return component.FailResponseError(err)
	}

	// CAS 落库（与 ChangePassword 同口径，issue #678 review P1）：设密同样
	// 自增 token_version 并清除换绑暂存；无邮箱 OAuth 账号当前不可能有
	// 暂存（暂存要求与当前邮箱不同的新邮箱），清空是幂等防御。
	passwordHash, hashErr := algorithm.MakePassword(req.Params.NewPassword)
	if hashErr != nil {
		return component.FailResponseCode(component.MessageAuthPasswordUpdateFailed, nil)
	}
	if err = users.ApplyPasswordChange(userEntity.Id, passwordHash, userEntity.TokenVersion); err != nil {
		if errors.Is(err, users.ErrConcurrentPasswordChange) {
			slog.Info("密码设置 CAS 未命中", "userId", userEntity.Id)
			return component.FailResponseCode(component.MessageAuthOldPasswordInvalid, nil)
		}
		return component.FailResponseCode(component.MessageAuthPasswordUpdateFailed, nil)
	}
	userservice.InvalidateUserInfoCache(userEntity.Id)

	return component.SuccessResponseCode("密码设置成功，请使用新密码重新登录", component.MessageAuthPasswordUpdateSuccess, nil)
}

// ForgotPasswordReq is the password reset email request.
type ForgotPasswordReq struct {
	Email       string `json:"email" validate:"required,email"`
	CaptchaId   string `json:"captchaId,omitempty"`
	CaptchaCode string `json:"captchaCode,omitempty"`
	Website     string `json:"website,omitempty"` // 蜜罐字段，正常用户不可见
}

// ForgotPassword 忘记密码 - 发送重置邮件
func ForgotPassword(req component.BetterRequest[ForgotPasswordReq]) component.Response {
	// 蜜罐字段：填了即机器，静默拒绝（返回成功但不发邮件）。
	if strings.TrimSpace(req.Params.Website) != "" {
		slog.Warn("honeypot_hit", "action", "forgot-password", "ip", clientIPOf(req.GinContext), "userId", uint64(0))
		return component.SuccessResponseCode("操作成功：如果该邮箱已注册，您将收到密码重置邮件", component.MessageAuthResetMailQueued, nil)
	}

	securityConfig := hotdataserve.GetSecuritySettingsConfigCache()
	if ok, needCaptcha := checkCaptchaForRequest(req.GinContext, req.Params.CaptchaId, req.Params.CaptchaCode, securityConfig.CaptchaRequired, minSubmitSecondsFor(), "forgot-password"); !ok {
		if needCaptcha {
			return component.FailResponseCode(component.MessageCaptchaRequired, component.MessageParams{"action": "forgot-password"})
		}
		return component.FailResponseCode(component.MessageAuthCaptchaInvalid, nil)
	}

	userEntity, err := users.GetByEmail(req.Params.Email)
	if err != nil || userEntity.IsBot() {
		// 为了安全考虑，即使邮箱不存在（或命中机器人账号）也返回统一成功消息；
		// 先执行等量 dummy 工作（HMAC 签名 + 同步 noop 入队）抹平响应时间差。
		return forgotPasswordSilentSuccess(req.Params.Email)
	}

	// 冷静期：邮箱变更后 24 小时内，新邮箱不能用于密码重置。
	// 静默返回成功（与邮箱未注册完全一致，无枚举差异），但绝不入队重置邮件，
	// 防止会话 token 被接管后立刻用新邮箱重置密码。同样先执行等量 dummy 工作对齐耗时。
	if userEntity.EmailChangedAt != nil && time.Since(*userEntity.EmailChangedAt) < emailChangeCooldown {
		return forgotPasswordSilentSuccess(req.Params.Email)
	}
	token, err := tokenservice.GeneratePasswordResetToken(userEntity.Id, userEntity.Email, userEntity.TokenVersion)
	if err != nil {
		return component.FailResponseCode(component.MessageAuthResetTokenCreateFailed, nil)
	}

	err = mailservice.AddToQueue(mailservice.EmailTask{
		To:       userEntity.Email,
		Username: userEntity.Username,
		Token:    token,
		Type:     "reset_password",
		Locale:   userEntity.Locale,
	})
	if err != nil {
		slog.Error("添加密码重置邮件任务到队列失败", "error", err)
		return component.FailResponseCode(component.MessageAuthResetMailSendFailed, nil)
	}

	return component.SuccessResponseCode("操作成功：如果该邮箱已注册，您将收到密码重置邮件", component.MessageAuthResetMailQueued, nil)
}

// dummyTimingUsername 是 forgot-password 等时化 noop 任务中接近真实用户名长度的
// 固定占位值（用户名上限 32 字符），使 dummy 任务的序列化负载接近已注册路径的
// reset_password 任务（review #129 P2；不承诺字节级一致）。
const dummyTimingUsername = "timing-dummy-username-0123456789"

// forgotPasswordSilentSuccess 在"未知邮箱/机器人账号/邮箱变更冷静期"路径返回与
// 已注册路径一致的响应：先执行与已注册路径同类的工作（一次 HMAC 令牌签名 +
// 一次同步 task_queue 写入 email.noop 任务，由邮件 worker 静默消费、不发邮件），
// 抬高攻击者通过响应时间区分邮箱注册状态的测量成本（CWE-208，与 #109/#119 的
// 等时化思路一致）。dummy 工作失败时返回与已注册路径相同的失败码（令牌生成失败 →
// auth.passwordReset.tokenCreateFailed、队列写入失败 → auth.passwordReset.mailSendFailed），
// 使两条路径在任何状态下响应逐字节一致，不残留系统级故障窗口内的枚举信号。
// 注意：dummy 任务不声称与真实 reset_password 任务字节级负载或时序精确等价——
// 真实 JWT 长度随 userId/tokenVersion、Locale 随用户设置变化，Type 也因 worker 识别
// 而异；本函数只保证同类操作 + 相同的失败语义，不承诺精确的时序/负载等价。
func forgotPasswordSilentSuccess(email string) component.Response {
	dummyToken, err := tokenservice.GeneratePasswordResetToken(0, email, 0)
	if err != nil {
		slog.Error("forgot-password 等时化令牌生成失败", "email", email, "error", err)
		return component.FailResponseCode(component.MessageAuthResetTokenCreateFailed, nil)
	}
	if err := mailservice.AddToQueue(mailservice.EmailTask{
		To:       email,
		Username: dummyTimingUsername,
		Token:    dummyToken,
		Type:     "noop",
	}); err != nil {
		slog.Error("forgot-password 等时化队列写入失败", "email", email, "error", err)
		return component.FailResponseCode(component.MessageAuthResetMailSendFailed, nil)
	}
	return component.SuccessResponseCode("操作成功：如果该邮箱已注册，您将收到密码重置邮件", component.MessageAuthResetMailQueued, nil)
}

// ResetPasswordReq is the password reset confirmation request.
type ResetPasswordReq struct {
	Token       string `json:"token" validate:"required"`
	NewPassword string `json:"newPassword" validate:"required"`
}

// ResetPassword 重置密码
func ResetPassword(req component.BetterRequest[ResetPasswordReq]) component.Response {
	claims, err := tokenservice.ParsePasswordResetToken(req.Params.Token)
	if err != nil {
		return component.FailResponseCode(component.MessageAuthResetTokenInvalid, nil)
	}

	userEntity, err := users.Get(claims.UserId)
	if err != nil {
		return component.FailResponseCode(component.MessageUserNotFound, nil)
	}
	// 机器人（Agent）账号不参与密码重置流程。
	if userEntity.IsBot() {
		return component.FailResponseCode(component.MessageAuthResetTokenInvalid, nil)
	}

	if userEntity.Email != claims.Email {
		return component.FailResponseCode(component.MessageAuthResetTokenInvalid, nil)
	}

	// 重置令牌绑定签发时的 token_version（issue #106）：密码变更 / 撤销会自增
	// token_version，因此旧的重置链接在账户被重置或恢复后立即失效，无法重放。
	// 仅校验令牌签名与 email 不足以防止伪造链路接管账户。
	if userEntity.TokenVersion != claims.TokenVersion {
		return component.FailResponseCode(component.MessageAuthResetTokenInvalid, nil)
	}

	if userEntity.IsFrozen == users.StatusFrozen {
		return component.FailResponseCode(component.MessagePermissionUserFrozen, component.MessageParams{
			"action":     "写入",
			"actionCode": string(component.PermissionActionWrite),
		})
	}

	if err = component.ValidatePassword(req.Params.NewPassword, 6); err != nil {
		return component.FailResponseError(err)
	}

	// CAS 落库（issue #678 review P1，与 ChangePassword 同口径）：重置成功
	// 写新哈希 + token_version 自增（吊销既有会话/重置令牌），并清除换绑
	// 暂存——重置证明了对当前邮箱的控制权，视为账号找回完成，可能由攻击者
	// 会话发起的暂存确认链接必须随之失效。
	passwordHash, hashErr := algorithm.MakePassword(req.Params.NewPassword)
	if hashErr != nil {
		return component.FailResponseCode(component.MessageAuthResetFailed, nil)
	}
	if err = users.ApplyPasswordChange(userEntity.Id, passwordHash, userEntity.TokenVersion); err != nil {
		return component.FailResponseCode(component.MessageAuthResetFailed, nil)
	}
	userservice.InvalidateUserInfoCache(userEntity.Id)

	return component.SuccessResponseCode("密码重置成功", component.MessageAuthResetSuccess, nil)
}

// SetDisplayBadges changes the public card selection, independently of the worn
// avatar badge. Missing/null selection is invalid; [] deliberately hides all.
type DisplayBadgesReq struct {
	BadgeCodes *[]string `json:"badgeCodes"`
}

func SetDisplayBadges(req component.BetterRequest[DisplayBadgesReq]) component.Response {
	if req.Params.BadgeCodes == nil || !userservice.SetDisplayBadges(req.UserId, *req.Params.BadgeCodes) {
		return component.FailResponseCode(component.MessageRequestInvalidParams, nil)
	}
	return component.SuccessResponseCode("更新成功", component.MessageUserUpdateSuccess, nil)
}
