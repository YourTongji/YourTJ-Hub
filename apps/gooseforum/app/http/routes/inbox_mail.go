package routes

import (
	"github.com/gin-gonic/gin"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/api"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
)

func registerInboxMailAdminRoutes(admin *gin.RouterGroup) {
	mail := admin.Group("inbox-mail")
	mail.POST("audience-preview", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(32<<10, api.PreviewInboxAudience))
	mail.POST("message-preview", middleware.CheckPermission(permission.Admin), UpLimitedStrictJsonReq(maxContentWriteBodyBytes, api.PreviewInboxMessage))
}
