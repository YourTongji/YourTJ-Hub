package routes

import (
	"time"

	"github.com/gin-gonic/gin"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/api"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

func registerInboxMailAdminRoutes(admin *gin.RouterGroup) {
	mail := admin.Group("inbox-mail")
	campaigns := mail.Group("campaigns")
	edit := api.RequireInboxAccess(inboxmailservice.InboxMailEditor)
	publish := api.RequireInboxAccess(inboxmailservice.InboxMailPublisher)
	adminOnly := api.RequireInboxAccess(inboxmailservice.InboxMailRewardPublisher)
	campaigns.POST("prepare", publish, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(4096, api.PrepareInboxCampaign))
	campaigns.POST("report", publish, UpLimitedStrictJsonReq(4096, api.GetInboxReport))
	campaigns.POST("recipient", adminOnly, UpLimitedStrictJsonReq(4096, api.GetInboxRecipient))
	campaigns.POST("list", edit, UpLimitedStrictJsonReq(4096, api.ListInboxCampaigns))
	campaigns.POST("detail", edit, UpLimitedStrictJsonReq(4096, api.GetInboxCampaign))
	campaigns.POST("options", edit, UpLimitedStrictJsonReq(4096, api.GetInboxEditorOptions))
	campaigns.POST("test-send", edit, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(4096, api.SendInboxTest))
	campaigns.POST("create", edit, UpLimitedStrictJsonReq(maxContentWriteBodyBytes, api.CreateInboxCampaign))
	campaigns.POST("update", edit, UpLimitedStrictJsonReq(maxContentWriteBodyBytes, api.UpdateInboxCampaign))
	for _, action := range []string{inboxmailservice.ActionPublish, inboxmailservice.ActionPause, inboxmailservice.ActionResume, inboxmailservice.ActionCancel, inboxmailservice.ActionRetract} {
		campaigns.POST(action, publish, UpLimitedStrictJsonReq(4096, api.InboxCampaignAction(action)))
	}
	mail.POST("audience-preview", edit, UpLimitedStrictJsonReq(32<<10, api.PreviewInboxAudience))
	mail.POST("message-preview", edit, UpLimitedStrictJsonReq(maxContentWriteBodyBytes, api.PreviewInboxMessage))
}

func measureMailbox(op string) gin.HandlerFunc {
	return func(c *gin.Context) {
		start := time.Now()
		c.Next()
		inboxmailservice.ObserveMailbox(op, c.Writer.Status(), time.Since(start))
	}
}

func registerInboxMailRoutes(login *gin.RouterGroup) {
	mail := login.Group("inbox-mail")
	mail.POST("list", UpLimitedStrictJsonReq(4096, api.ListInboxMail))
	mail.POST("detail", measureMailbox("detail"), UpLimitedStrictJsonReq(4096, api.GetInboxMail))
	mail.POST("popup-candidate", measureMailbox("popup-candidate"), UpLimitedStrictJsonReq(4096, api.FindInboxPopup))
	mail.POST("popup-action", middleware.CheckWritableAccountAllowPendingActivation, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(4096, api.ChangeInboxPopup))
	for _, action := range []string{"read", "archive", "unarchive"} {
		mail.POST(action, measureMailbox(action), middleware.CheckWritableAccountAllowPendingActivation, UpLimitedStrictJsonReq(4096, api.ChangeInboxMail(action)))
	}
	mail.POST("read-all", measureMailbox("read-all"), middleware.CheckWritableAccountAllowPendingActivation, UpLimitedStrictJsonReq(4096, api.ReadAllInboxMail))
	mail.POST("cta", middleware.CheckWritableAccountAllowPendingActivation, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(4096, api.RecordInboxCTA))
	mail.POST("claim-all", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(4096, api.ClaimAllInboxMail))
}
