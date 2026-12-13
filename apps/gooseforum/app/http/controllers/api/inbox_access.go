package api

import (
	"errors"
	"net/http"

	"github.com/gin-gonic/gin"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/http/controllers/component"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
)

const inboxOperatorKey = "inboxMailOperator"

// The authenticated account and the database determine the operator. Check
// before binding JSON so a denied request cannot probe the campaign schema.
func RequireInboxAccess(minimum inboxmailservice.InboxLevel) gin.HandlerFunc {
	return func(c *gin.Context) {
		op, err := inboxmailservice.ResolveOperator(db.Connect().WithContext(c.Request.Context()), c.GetUint64("userId"))
		if err != nil && !errors.Is(err, inboxmailservice.ErrInboxPermission) {
			c.AbortWithStatusJSON(http.StatusInternalServerError, component.FailDataCode(component.MessageOperationFailed, nil))
			return
		}
		if !op.Allows(minimum) {
			c.AbortWithStatusJSON(http.StatusForbidden, component.FailDataCode(component.MessagePermissionDenied, nil))
			return
		}
		c.Set(inboxOperatorKey, op)
		c.Next()
	}
}

func inboxOperator[T any](req component.BetterRequest[T]) inboxmailservice.Operator {
	value, _ := req.GinContext.Get(inboxOperatorKey)
	op, _ := value.(inboxmailservice.Operator)
	return op
}
