package userservice

import (
	"context"
	"errors"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/feed"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/sticker"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/agenteventservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/appleauthservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/feedservice"
	"gorm.io/gorm"
)

// CloseAccount fences private libraries, removes or anonymizes inbox data
// and closes the account atomically. A failure leaves memberships usable.
// Asset rows and file references deliberately survive for shared history.
func CloseAccount(ctx context.Context, userID uint64, mode string) error {
	if mode != "delete" && mode != "anonymize" {
		return errors.New("invalid account closure mode")
	}
	err := dbconnect.ConnectContext(ctx).Transaction(func(tx *gorm.DB) error {
		if err := sticker.CloseLibraryTx(tx, userID); err != nil {
			return err
		}
		if err := appleauthservice.RevokeAndDeleteTx(ctx, tx, userID); err != nil {
			return err
		}
		if err := feed.CloseTx(tx, userID); err != nil {
			return err
		}
		if err := users.CloseAccountTx(tx, userID); err != nil {
			return err
		}
		// The account update fences inbox fan-out before clearing private rows.
		// A failed cleanup rolls back the account tombstone as well.
		scrub := inboxmail.DeleteUserDataTx
		if mode == "anonymize" {
			scrub = inboxmail.AnonymizeUserDataTx
		}
		if err := scrub(tx, userID); err != nil {
			return err
		}
		return agenteventservice.WithdrawActorTx(tx, userID)
	})
	if err == nil {
		feedservice.InvalidateAccount(userID)
	}
	return err
}
