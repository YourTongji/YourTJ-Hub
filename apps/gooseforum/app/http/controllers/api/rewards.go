package api

import (
	"errors"
	"regexp"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/decorationservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/economyservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"github.com/gin-gonic/gin"
)

func rewardService(c *gin.Context) (*economyservice.Service, error) {
	c.Header("Cache-Control", "private, no-store")
	return economyservice.New(dbconnect.ConnectContext(c.Request.Context()))
}

func rewardResponse(result any, err error) component.Response {
	if err == nil {
		return component.SuccessResponse(result)
	}
	code := component.MessageOperationFailed
	switch {
	case errors.Is(err, s.ErrInvalid), errors.Is(err, s.ErrConflict):
		code = component.MessageRequestInvalidParams
	case errors.Is(err, xpservice.ErrIneligible), errors.Is(err, decorationservice.ErrUnavailable):
		code = component.MessagePermissionDenied
	}
	return component.FailResponseCode(code, nil)
}

func MyRewards(req component.BetterRequest[component.Null]) component.Response {
	svc, err := rewardService(req.GinContext)
	if err != nil {
		return rewardResponse(nil, err)
	}
	return rewardResponse(svc.Wallet(req.GinContext.Request.Context(), req.UserId, time.Now()))
}

type rewardReceipt struct {
	Status string `json:"status"`
}

func RewardActivity(req component.BetterRequest[struct{}]) component.Response {
	svc, err := rewardService(req.GinContext)
	if err != nil {
		return rewardResponse(nil, err)
	}
	done, err := svc.Heartbeat(req.GinContext.Request.Context(), req.UserId, time.Now())
	status := "accepted"
	if done {
		status = "complete"
	}
	return rewardResponse(rewardReceipt{Status: status}, err)
}

var rewardKey = regexp.MustCompile(`^[a-zA-Z0-9_-]{8,100}$`)

type OrderFrameInput struct {
	SKU       string `json:"sku" validate:"required"`
	RequestID string `json:"requestId" validate:"required"`
}

func OrderFrame(req component.BetterRequest[OrderFrameInput]) component.Response {
	svc, err := rewardService(req.GinContext)
	if err != nil {
		return rewardResponse(nil, err)
	}
	if !rewardKey.MatchString(req.Params.RequestID) {
		return rewardResponse(nil, s.ErrInvalid)
	}
	status, err := svc.Purchase(req.GinContext.Request.Context(), req.UserId, req.Params.SKU, req.Params.RequestID)
	return rewardResponse(rewardReceipt{Status: status}, err)
}

type HeatTopicInput struct {
	TopicID   uint64 `json:"topicId" validate:"required"`
	Amount    int64  `json:"amount" validate:"required"`
	RequestID string `json:"requestId" validate:"required"`
}

func HeatTopic(req component.BetterRequest[HeatTopicInput]) component.Response {
	svc, err := rewardService(req.GinContext)
	if err != nil {
		return rewardResponse(nil, err)
	}
	if !rewardKey.MatchString(req.Params.RequestID) {
		return rewardResponse(nil, s.ErrInvalid)
	}
	status, err := svc.Heat(req.GinContext.Request.Context(), req.UserId, req.Params.TopicID, req.Params.Amount, req.Params.RequestID)
	return rewardResponse(rewardReceipt{Status: status}, err)
}
