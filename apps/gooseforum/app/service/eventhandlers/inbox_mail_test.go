package eventhandlers

import (
	"strconv"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/optRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/inboxmailservice"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
)

func TestInboxMailRegisteredSignUpEvent(t *testing.T) {
	db := dbconnect.Connect()
	if err := db.AutoMigrate(append(inboxmail.AllModels(), &users.EntityComplete{}, &rolePermissionRs.Entity{}, &optRecord.Entity{})...); err != nil {
		t.Fatal(err)
	}
	found := false
	for _, h := range Handlers() {
		if h.HandlerName() == "InboxMailUserSignUpHandler" {
			found = true
		}
	}
	if !found {
		t.Fatal("signup handler missing")
	}
	now := time.Now().UTC().Add(-time.Minute)
	spec := inboxmailservice.CampaignSpec{
		Name: "signup event", Message: inboxmailservice.MessageInput{Title: "Welcome"},
		Audience: inboxmail.AudienceSpec{Kind: "all"}, ScheduleType: inboxmail.ScheduleTypeEvent,
		Trigger: &inboxmail.TriggerSpec{Event: inboxmailservice.TriggerSignup, SchemaVersion: 1},
	}
	editor := users.EntityComplete{Id: 9300776, Username: "signup-mail-editor", RoleId: 9300776, CreatedAt: now.Add(-time.Hour)}
	if err := db.Create(&editor).Error; err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Unscoped().Delete(&editor) })
	grant := rolePermissionRs.Entity{RoleId: editor.RoleId, PermissionId: permission.Admin.Id()}
	if err := db.Create(&grant).Error; err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		db.Unscoped().Delete(&grant)
		db.Where("opt_user_id=?", editor.Id).Delete(&optRecord.Entity{})
	})
	operator, err := inboxmailservice.ResolveOperator(db, editor.Id)
	if err != nil {
		t.Fatal(err)
	}
	draft, err := operator.Create(db, "signup-"+strconv.FormatInt(time.Now().UnixNano(), 10), spec, now)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		db.Where("campaign_id=?", draft.ID).Delete(&inboxmail.DeliveryEntity{})
		db.Where("campaign_id=?", draft.ID).Delete(&inboxmail.CampaignRunEntity{})
		db.Delete(&inboxmail.CampaignEntity{}, draft.ID)
		// Published message versions are immutable, including during cleanup.
	})
	command := inboxmailservice.CampaignAction{ID: draft.ID, Revision: draft.Revision, ConfirmHash: draft.ConfigHash}
	review, err := operator.Prepare(db, inboxmailservice.ActionPublish, command, now)
	if err != nil {
		t.Fatal(err)
	}
	if _, err = operator.Act(db, inboxmailservice.ActionPublish, command, review.Token, now); err != nil {
		t.Fatal(err)
	}
	user := users.EntityComplete{Id: 9300775, Username: "signup-event-reader", CreatedAt: now.Add(time.Second)}
	if err = db.Create(&user).Error; err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { db.Unscoped().Delete(&user) })
	for range 2 {
		if err := handleInboxMailSignUp(t.Context(), &UserSignUpEvent{UserId: user.Id, Username: "not forwarded"}); err != nil {
			t.Fatal(err)
		}
	}
	var rows []inboxmail.DeliveryEntity
	if err := db.Where("campaign_id=?", draft.ID).Find(&rows).Error; err != nil || len(rows) != 1 || rows[0].UserId != user.Id || rows[0].TriggerEvent != "user.signup" || rows[0].TriggerEventId != "first" {
		t.Fatal(rows, err)
	}
}
