package api

import (
	"net/http"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

// InboxMessageInput deliberately has no sender, recipient, grant or author
// fields. A preview is safe to request repeatedly while composing a letter.
type InboxMessageInput = inboxmailservice.MessageInput

func PreviewInboxMessage(req component.BetterRequest[InboxMessageInput]) component.Response {
	view, err := inboxmailservice.Preview(req.Params.Content())
	if err != nil {
		return component.BuildResponse(http.StatusBadRequest, component.FailDataCode(component.MessageRequestInvalidParams, nil))
	}
	return component.SuccessResponse(view)
}
