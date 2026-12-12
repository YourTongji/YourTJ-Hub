package routes

import (
	"github.com/gin-gonic/gin"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/api"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
)

func registerInboxMailAdminRoutes(admin *gin.RouterGroup) {
	mail := admin.Group("inbox-mail")
	campaigns := mail.Group("campaigns")
	campaigns.POST("report", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(4096, api.GetInboxReport))
	campaigns.POST("recipient", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(4096, api.GetInboxRecipient))
	campaigns.POST("list", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(4096, api.ListInboxCampaigns))
	campaigns.POST("detail", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(4096, api.GetInboxCampaign))
	campaigns.POST("options", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(4096, api.GetInboxEditorOptions))
	campaigns.POST("test-send", middleware.CheckPermission(permission.Admin), middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(4096, api.SendInboxTest))
	campaigns.POST("create", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(maxContentWriteBodyBytes, api.CreateInboxCampaign))
	campaigns.POST("update", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(maxContentWriteBodyBytes, api.UpdateInboxCampaign))
	for _, action := range []string{inboxmailservice.ActionPublish, inboxmailservice.ActionPause, inboxmailservice.ActionResume, inboxmailservice.ActionCancel, inboxmailservice.ActionRetract} {
		campaigns.POST(action, middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(4096, api.InboxCampaignAction(action)))
	}
	mail.POST("audience-preview", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(32<<10, api.PreviewInboxAudience))
	mail.POST("message-preview", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(maxContentWriteBodyBytes, api.PreviewInboxMessage))
}

func registerInboxMailRoutes(login *gin.RouterGroup) {
	mail := login.Group("inbox-mail")
	mail.POST("list", UpLimitedStrictJsonReq(4096, api.ListInboxMail))
	mail.POST("detail", UpLimitedStrictJsonReq(4096, api.GetInboxMail))
	for _, action := range []string{"read", "archive", "unarchive"} {
		mail.POST(action, middleware.CheckWritableAccountAllowPendingActivation, UpLimitedStrictJsonReq(4096, api.ChangeInboxMail(action)))
	}
	mail.POST("read-all", middleware.CheckWritableAccountAllowPendingActivation, UpLimitedStrictJsonReq(4096, api.ReadAllInboxMail))
	mail.POST("cta", middleware.CheckWritableAccountAllowPendingActivation, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(4096, api.RecordInboxCTA))
	mail.POST("claim-all", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(4096, api.ClaimAllInboxMail))
}
