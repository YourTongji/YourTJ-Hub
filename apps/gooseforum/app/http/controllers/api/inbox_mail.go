package api

import (
	"net/http"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

// InboxMessageInput deliberately has no sender, recipient, grant or author
// fields. A preview is safe to request repeatedly while composing a letter.
type InboxMessageInput struct {
	Title         string            `json:"title"`
	Summary       string            `json:"summary"`
	BodyMarkdown  string            `json:"bodyMarkdown"`
	Blocks        []inboxmail.Block `json:"blocks"`
	SchemaVersion int               `json:"schemaVersion"`
}

func (input InboxMessageInput) content() inboxmail.VersionContent {
	return inboxmail.VersionContent(input)
}

func PreviewInboxMessage(req component.BetterRequest[InboxMessageInput]) component.Response {
	view, err := inboxmailservice.Preview(req.Params.content())
	if err != nil {
		return component.BuildResponse(http.StatusBadRequest, component.FailDataCode(component.MessageRequestInvalidParams, nil))
	}
	return component.SuccessResponse(view)
}
