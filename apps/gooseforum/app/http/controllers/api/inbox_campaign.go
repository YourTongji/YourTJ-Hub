package api

import (
	"errors"
	"net/http"
	"time"

	"gorm.io/gorm"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

type InboxCampaignCreate struct {
	RequestID string                        `json:"requestId"`
	Spec      inboxmailservice.CampaignSpec `json:"spec"`
}

type InboxCampaignUpdate struct {
	ID       uint64                        `json:"id"`
	Revision uint64                        `json:"revision"`
	Spec     inboxmailservice.CampaignSpec `json:"spec"`
}

func inboxDB[T any](req component.BetterRequest[T]) *gorm.DB {
	return db.Connect().WithContext(req.GinContext.Request.Context())
}

func CreateInboxCampaign(req component.BetterRequest[InboxCampaignCreate]) component.Response {
	result, err := inboxOperator(req).Create(inboxDB(req), req.Params.RequestID, req.Params.Spec, time.Now().UTC())
	return campaignResponse(result, err)
}

func UpdateInboxCampaign(req component.BetterRequest[InboxCampaignUpdate]) component.Response {
	p := req.Params
	result, err := inboxOperator(req).Update(inboxDB(req), p.ID, p.Revision, p.Spec, time.Now().UTC())
	return campaignResponse(result, err)
}

type InboxPrepareRequest struct {
	inboxmailservice.CampaignAction
	Action string `json:"action"`
}
type InboxDecisionRequest struct {
	inboxmailservice.CampaignAction
	Token string `json:"token"`
}

func PrepareInboxCampaign(req component.BetterRequest[InboxPrepareRequest]) component.Response {
	p := req.Params
	return campaignResponse(inboxOperator(req).Prepare(inboxDB(req), p.Action, p.CampaignAction, time.Now().UTC()))
}

// A review names an intended action. Only a route can execute it.
func InboxCampaignAction(action string) func(component.BetterRequest[InboxDecisionRequest]) component.Response {
	return func(req component.BetterRequest[InboxDecisionRequest]) component.Response {
		result, err := inboxOperator(req).Act(inboxDB(req), action, req.Params.CampaignAction, req.Params.Token, time.Now().UTC())
		return campaignResponse(result, err)
	}
}

func campaignResponse(result any, err error) component.Response {
	switch {
	case err == nil:
		return component.SuccessResponse(result)
	case errors.Is(err, inboxmailservice.ErrInboxPermission):
		return component.BuildResponse(http.StatusForbidden, component.FailDataCode(component.MessagePermissionDenied, nil))
	case errors.Is(err, inboxmailservice.ErrUnsupportedReward):
		return component.BuildResponse(http.StatusBadRequest, component.FailDataCode(component.MessageRequestInvalidParams, component.MessageParams{"reason": "unsupportedReward"}))
	case errors.Is(err, inboxmailservice.ErrInvalidReward):
		return component.BuildResponse(http.StatusBadRequest, component.FailDataCode(component.MessageRequestInvalidParams, component.MessageParams{"reason": "invalidReward"}))
	case errors.Is(err, inboxmailservice.ErrInvalidCampaign), errors.Is(err, inboxmailservice.ErrInvalidAudience), errors.Is(err, inboxmailservice.ErrInvalidContent):
		return component.BuildResponse(http.StatusBadRequest, component.FailDataCode(component.MessageRequestInvalidParams, nil))
	case errors.Is(err, inboxmailservice.ErrCampaignNotFound):
		return component.BuildResponse(http.StatusNotFound, component.FailDataCode(component.MessagePageNotFound, nil))
	case errors.Is(err, inboxmailservice.ErrCampaignConflict):
		return component.BuildResponse(http.StatusConflict, component.FailDataCode(component.MessageOperationFailed, nil))
	default:
		return component.BuildResponse(http.StatusInternalServerError, component.FailDataCode(component.MessageOperationFailed, nil))
	}
}

type InboxCampaignListRequest struct {
	Cursor uint64 `json:"cursor"`
	Limit  int    `json:"limit"`
}

type InboxCampaignID struct {
	ID uint64 `json:"id"`
}

func ListInboxCampaigns(req component.BetterRequest[InboxCampaignListRequest]) component.Response {
	return campaignResponse(inboxOperator(req).List(inboxDB(req), req.Params.Cursor, req.Params.Limit))
}

func GetInboxCampaign(req component.BetterRequest[InboxCampaignID]) component.Response {
	return campaignResponse(inboxOperator(req).Detail(inboxDB(req), req.Params.ID))
}

func GetInboxEditorOptions(req component.BetterRequest[struct{}]) component.Response {
	return component.SuccessResponse(inboxOperator(req).Options())
}

func SendInboxTest(req component.BetterRequest[inboxmailservice.CampaignAction]) component.Response {
	return campaignResponse(inboxOperator(req).SendTest(inboxDB(req), req.Params, time.Now().UTC()))
}

func GetInboxReport(req component.BetterRequest[inboxmailservice.ReportQuery]) component.Response {
	return campaignResponse(inboxOperator(req).Report(inboxDB(req), req.Params, time.Now().UTC()))
}

func GetInboxRecipient(req component.BetterRequest[inboxmailservice.RecipientQuery]) component.Response {
	return campaignResponse(inboxOperator(req).Recipient(inboxDB(req), req.Params, time.Now().UTC()))
}
