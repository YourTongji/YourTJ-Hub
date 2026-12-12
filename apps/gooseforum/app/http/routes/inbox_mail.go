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
	campaigns.POST("create", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(maxContentWriteBodyBytes, api.CreateInboxCampaign))
	campaigns.POST("update", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(maxContentWriteBodyBytes, api.UpdateInboxCampaign))
	for _, action := range []string{inboxmailservice.ActionPublish, inboxmailservice.ActionPause, inboxmailservice.ActionResume, inboxmailservice.ActionCancel, inboxmailservice.ActionRetract} {
		campaigns.POST(action, middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(4096, api.InboxCampaignAction(action)))
	}
	mail.POST("audience-preview", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(32<<10, api.PreviewInboxAudience))
	mail.POST("message-preview", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(maxContentWriteBodyBytes, api.PreviewInboxMessage))
}
