package api

import (
	"context"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

// PreviewInboxAudience accepts no user-supplied SQL, projection or decision time.
func PreviewInboxAudience(req component.BetterRequest[inboxmail.AudienceSpec]) component.Response {
	ctx, cancel := context.WithTimeout(req.GinContext.Request.Context(), 10*time.Second)
	defer cancel()
	return campaignResponse(inboxOperator(req).PreviewAudience(db.Connect().WithContext(ctx), req.Params, time.Now().UTC().Truncate(time.Microsecond)))
}
