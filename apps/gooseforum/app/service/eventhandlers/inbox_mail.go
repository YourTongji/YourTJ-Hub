package eventhandlers

import (
	"context"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

// Only the account ID crosses the inbox boundary. Usernames and transport
// metadata have no role in campaign selection or idempotency.
func handleInboxMailSignUp(ctx context.Context, event *UserSignUpEvent) error {
	if event == nil {
		return inboxmailservice.ErrInvalidTrigger
	}
	return inboxmailservice.DispatchSignup(dbconnect.Connect().WithContext(ctx), event.UserId)
}
