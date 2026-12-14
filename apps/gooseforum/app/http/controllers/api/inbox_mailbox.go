package api

import (
	"errors"
	"net/http"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

type InboxDeliveryRequest struct {
	DeliveryID inboxmailservice.MailID `json:"deliveryId"`
}

func ListInboxMail(req component.BetterRequest[inboxmailservice.MailQuery]) component.Response {
	return mailboxResponse(inboxmailservice.ListMail(inboxDB(req), req.UserId, req.Params, time.Now().UTC()))
}

func GetInboxMail(req component.BetterRequest[InboxDeliveryRequest]) component.Response {
	return mailboxResponse(inboxmailservice.MailDetail(inboxDB(req), req.UserId, uint64(req.Params.DeliveryID), time.Now().UTC()))
}

func ChangeInboxMail(action string) func(component.BetterRequest[InboxDeliveryRequest]) component.Response {
	return func(req component.BetterRequest[InboxDeliveryRequest]) component.Response {
		return mailboxResponse(inboxmailservice.ChangeMail(inboxDB(req), req.UserId, uint64(req.Params.DeliveryID), action, time.Now().UTC()))
	}
}

func ReadAllInboxMail(req component.BetterRequest[struct{}]) component.Response {
	return mailboxResponse(inboxmailservice.ChangeMail(inboxDB(req), req.UserId, 0, "read-all", time.Now().UTC()))
}

func ClaimAllInboxMail(req component.BetterRequest[InboxDeliveryRequest]) component.Response {
	return mailboxResponse(inboxmailservice.ClaimAll(inboxDB(req), req.UserId, uint64(req.Params.DeliveryID)))
}

func mailboxResponse(result any, err error) component.Response {
	switch {
	case err == nil:
		return component.SuccessResponse(result)
	case errors.Is(err, inboxmailservice.ErrMailParams):
		return component.BuildResponse(http.StatusBadRequest, component.FailDataCode(component.MessageRequestInvalidParams, nil))
	case errors.Is(err, inboxmailservice.ErrMailForbidden):
		return component.BuildResponse(http.StatusForbidden, component.FailDataCode(component.MessagePermissionDenied, nil))
	case errors.Is(err, inboxmailservice.ErrMailNotFound):
		return component.BuildResponse(http.StatusNotFound, component.FailDataCode(component.MessagePageNotFound, nil))
	default:
		return component.BuildResponse(http.StatusInternalServerError, component.FailDataCode(component.MessageOperationFailed, nil))
	}
}

func RecordInboxCTA(req component.BetterRequest[InboxDeliveryRequest]) component.Response {
	return mailboxResponse(inboxmailservice.RecordCTA(inboxDB(req), req.UserId, uint64(req.Params.DeliveryID), time.Now().UTC()))
}

func FindInboxPopup(req component.BetterRequest[inboxmailservice.PopupQuery]) component.Response {
	return mailboxResponse(inboxmailservice.FindPopup(inboxDB(req), req.UserId, req.Params, time.Now().UTC()))
}

func ChangeInboxPopup(req component.BetterRequest[inboxmailservice.PopupAction]) component.Response {
	return mailboxResponse(inboxmailservice.ChangePopup(inboxDB(req), req.UserId, req.Params))
}
