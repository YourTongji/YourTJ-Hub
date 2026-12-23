package routes

import (
	"errors"
	"fmt"
	"net/http"
	"strings"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/taskQueue"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"gorm.io/gorm"
)

func TestTwoPhaseEmailChangeReportsConfirmationQueueFailure(t *testing.T) {
	useContractTempKV(t)
	conn, router := setupTwoPhaseEmailTest(t)
	user := createHTTPContractUser(t, conn, contractTestID())
	oldEmail := user.Email
	newEmail := fmt.Sprintf("receipt-new-%d@example.test", user.Id)
	withRouteTestSigningKey(t, "test-email-change-receipt-key")
	const callback = "test:email_change_receipt"
	injected := errors.New("simulated queue insertion failure")
	if err := conn.Callback().Create().Before("gorm:create").Register(callback, func(tx *gorm.DB) {
		if tx.Statement.Table == (&taskQueue.Entity{}).TableName() {
			_ = tx.AddError(injected)
		}
	}); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = conn.Callback().Create().Remove(callback) })

	body := fmt.Sprintf(`{"email":%q,"password":"secret123"}`, newEmail)
	recorder := serveJSON(router, "/api/set-user-email", body, contractSessionToken(t, user))
	row, err := users.Get(user.Id)
	if err != nil || row.Email != oldEmail || row.PendingEmail != newEmail || row.EmailChangedAt != nil {
		t.Fatalf("pending change did not preserve account state: %v", err)
	}
	for _, task := range getEmailTasks(t) {
		if task.To == newEmail {
			t.Fatal("rejected confirmation unexpectedly created a mail task")
		}
	}
	response := decodeContractEnvelope(t, recorder)
	if recorder.Code != http.StatusOK || response.Code != 0 || strings.Contains(recorder.Body.String(), injected.Error()) {
		t.Fatalf("expected safely staged response: %d %s", recorder.Code, recorder.Body.String())
	}
	if response.MessageCode != "user.emailChange.emailRetry" {
		t.Fatalf("staged change with definitely unqueued email has wrong receipt: %s", response.MessageCode)
	}
}

func TestTwoPhaseEmailChangeOldNoticeFailureKeepsConfirmationReceipt(t *testing.T) {
	useContractTempKV(t)
	conn, router := setupTwoPhaseEmailTest(t)
	user := createHTTPContractUser(t, conn, contractTestID())
	newEmail := fmt.Sprintf("receipt-confirmed-%d@example.test", user.Id)
	withRouteTestSigningKey(t, "test-email-change-receipt-key")
	const callback = "test:email_change_old_notice"
	inserts := 0
	if err := conn.Callback().Create().Before("gorm:create").Register(callback, func(tx *gorm.DB) {
		if tx.Statement.Table == (&taskQueue.Entity{}).TableName() {
			inserts++
			if inserts == 2 {
				_ = tx.AddError(errors.New("simulated old-address notice insertion failure"))
			}
		}
	}); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = conn.Callback().Create().Remove(callback) })

	body := fmt.Sprintf(`{"email":%q,"password":"secret123"}`, newEmail)
	recorder := serveJSON(router, "/api/set-user-email", body, contractSessionToken(t, user))
	response := decodeContractEnvelope(t, recorder)
	if inserts != 2 || recorder.Code != http.StatusOK || response.Code != 0 || response.MessageCode != "user.updateSuccess" {
		t.Fatalf("old-address notice failure changed new-address receipt: inserts=%d response=%s", inserts, recorder.Body.String())
	}
	found := false
	for _, task := range getEmailTasks(t) {
		if task.Type == "activation" && task.To == newEmail {
			found = true
		}
		if task.Type == "email_change_pending" && task.To == user.Email {
			t.Fatal("rejected old-address notice unexpectedly created a mail task")
		}
	}
	if !found {
		t.Fatal("confirmation for new address was not queued")
	}
}
