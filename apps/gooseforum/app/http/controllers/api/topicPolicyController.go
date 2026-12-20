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

type PostSolutionReq struct {
	PostId uint64 `json:"postId" validate:"required"`
	Solved *bool  `json:"solved" validate:"required"`
}

type PostSolutionResult struct {
	TopicId uint64 `json:"topicId"`
	Solved  bool   `json:"solved"`
}

func SetPostSolution(req component.BetterRequest[PostSolutionReq]) component.Response {
	topic, solved, err := topicpolicyservice.SetPostSolution(betterRequestContext(req), req.Params.PostId, req.UserId, *req.Params.Solved)
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return component.FailResponseCode(component.MessagePostNotFound, nil)
	}
	if errors.Is(err, topicpolicyservice.ErrSettingDenied) {
		return component.FailResponseCode(component.MessageTopicOperationDenied, nil)
	}
	if err != nil {
		return component.FailResponseCode(component.MessageOperationFailed, nil)
	}
	hotdataserve.InvalidateTopicListCacheForCategories(topic.CategoryIds...)
	return component.SuccessResponse(PostSolutionResult{TopicId: topic.Id, Solved: solved})
}
