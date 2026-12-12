package api

import (
	"context"
	"net/http"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

// PreviewInboxAudience accepts no user-supplied SQL, projection or decision time.
func PreviewInboxAudience(req component.BetterRequest[inboxmail.AudienceSpec]) component.Response {
	plan, err := inboxmailservice.CompileAudience(req.Params, time.Now().UTC().Truncate(time.Microsecond))
	if err != nil {
		return component.BuildResponse(http.StatusBadRequest, component.FailDataCode(component.MessageRequestInvalidParams, nil))
	}
	ctx, cancel := context.WithTimeout(req.GinContext.Request.Context(), 10*time.Second)
	defer cancel()
	preview, err := plan.Preview(db.Connect().WithContext(ctx))
	if err != nil {
		return component.BuildResponse(http.StatusInternalServerError, component.FailDataCode(component.MessageOperationFailed, nil))
	}
	return component.SuccessResponse(preview)
}
