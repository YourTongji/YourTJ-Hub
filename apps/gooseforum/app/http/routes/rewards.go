package routes

import (
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/api"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/middleware"
	"github.com/gin-gonic/gin"
)

func registerRewardsRoutes(login, forum gin.IRoutes) {
	login.GET("user/rewards", middleware.NoUpdateUserActivity, UpButterReq(api.MyRewards))
	login.POST("user/rewards/activity", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(128, api.RewardActivity))
	login.POST("user/rewards/order", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(1024, api.OrderFrame))
	forum.POST("topics/heat", middleware.CheckWritableAccount, middleware.RateLimit(middleware.RateLimitInteract), UpLimitedStrictJsonReq(1024, api.HeatTopic))
}
