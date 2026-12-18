package api

import (
	"errors"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/hotdataserve"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/topicpolicyservice"
	"gorm.io/gorm"
)

type TopicAgentRepliesReq struct {
	TopicId              uint64 `json:"topicId" validate:"required"`
	AgentRepliesDisabled *bool  `json:"agentRepliesDisabled" validate:"required"`
}

func UpdateTopicAgentReplies(req component.BetterRequest[TopicAgentRepliesReq]) component.Response {
	topic, err := topicpolicyservice.SetAgentRepliesDisabled(betterRequestContext(req), req.Params.TopicId, req.UserId, *req.Params.AgentRepliesDisabled)
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	if errors.Is(err, topicpolicyservice.ErrSettingDenied) {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	hotdataserve.InvalidateTopicListCacheForCategories(topic.CategoryIds...)
	return component.SuccessResponse(true)
}

type TopicSolutionReq struct {
	TopicID uint64 `json:"topicId" validate:"required"`
	Solved  *bool  `json:"solved" validate:"required"`
}

func SetTopicSolution(req component.BetterRequest[TopicSolutionReq]) component.Response {
	topic, err := topicpolicyservice.SetSolved(betterRequestContext(req), req.Params.TopicID, req.UserId, *req.Params.Solved)
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return component.FailResponseCode(component.MessageTopicNotFound, nil)
	}
	if errors.Is(err, topicpolicyservice.ErrSettingDenied) {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	hotdataserve.InvalidateTopicListCacheForCategories(topic.CategoryIds...)
	return component.SuccessResponse(true)
}
