package inboxmailservice

import (
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"testing"
	"time"

	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/optRecord"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
)

func TestInboxGovernance(t *testing.T)           { testInboxGovernance(t, openDB(t)) }
func TestPostgreSQLInboxGovernance(t *testing.T) { testInboxGovernance(t, openInboxPostgres(t)) }

func seedOperator(t *testing.T, db *gorm.DB, id uint64, level permission.Enum) Operator {
	t.Helper()
	if err := db.AutoMigrate(&rolePermissionRs.Entity{}); err != nil {
		t.Fatal(err)
	}
	u := users.EntityComplete{Id: id, Username: fmt.Sprintf("editor%d", id), RoleId: id, CreatedAt: time.Now().Add(-time.Hour)}
	if err := db.Create(&u).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&rolePermissionRs.Entity{RoleId: id, PermissionId: level.Id()}).Error; err != nil {
		t.Fatal(err)
	}
	op, err := ResolveOperator(db, id)
	if err != nil {
		t.Fatal(err)
	}
	return op
}

func testInboxGovernance(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	editor := seedOperator(t, db, 7, permission.PageManager)
	publisher := seedOperator(t, db, 8, permission.SiteManager)
	admin := seedOperator(t, db, 9, permission.Admin)
	peer := seedOperator(t, db, 10, permission.Admin)
	if editor.Allows(InboxMailPublisher) || !publisher.Allows(InboxMailEditor) || publisher.Allows(InboxMailRewardPublisher) || !admin.Allows(InboxMailRewardPublisher) {
		t.Fatal("wrong role mapping")
	}
	now := time.Now().UTC().Truncate(time.Microsecond)
	spec := basicCampaign()
	spec.Message.BodyMarkdown = "private draft text"
	private := spec
	private.Audience = inboxmail.AudienceSpec{Kind: "filter", Payload: json.RawMessage(`{"where":{"any":[{"field":"user_id","op":"eq","value":7},{"field":"auth.has_password","op":"eq","value":false}]}}`)}
	for _, o := range []Operator{editor, publisher} {
		if _, err := o.Create(db, "private", private, now); !errors.Is(err, ErrInboxPermission) {
			t.Fatal("private draft", err)
		}
		if _, err := o.PreviewAudience(db, private.Audience, now); !errors.Is(err, ErrInboxPermission) {
			t.Fatal("private preview", err)
		}
		if _, err := o.Recipient(db, RecipientQuery{ID: 1, UserID: 7}, now); !errors.Is(err, ErrInboxPermission) {
			t.Fatal("private lookup", err)
		}
	}
	secret, err := admin.Create(db, "private", private, now)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := publisher.Detail(db, secret.ID); !errors.Is(err, ErrInboxPermission) {
		t.Fatal("sensitive detail", err)
	}
	if _, err := publisher.Update(db, secret.ID, secret.Revision, spec, now); !errors.Is(err, ErrInboxPermission) {
		t.Fatal("sensitive overwrite", err)
	}
	seedBadge(t, db, "campus")
	spec.MaxRecipients = 2
	spec.Attachments = []AttachmentInput{badgeInput("gift", "campus")}
	draft, err := editor.Create(db, "public", spec, now)
	if err != nil {
		t.Fatal(err)
	}
	retry, err := editor.Create(db, "public", spec, now)
	if err != nil || retry != draft {
		t.Fatal(retry, err)
	}
	page, err := editor.List(db, 0, 20)
	if err != nil || len(page.Items) != 1 || page.Items[0].ID != draft.ID {
		t.Fatal(page, err)
	}
	for _, o := range []Operator{editor, publisher} {
		if _, err := o.Prepare(db, ActionPublish, campaignCommand(draft), now); !errors.Is(err, ErrInboxPermission) {
			t.Fatal("reward confirmation", err)
		}
		if _, err := o.Act(db, ActionPublish, campaignCommand(draft), "", now); !errors.Is(err, ErrInboxPermission) {
			t.Fatal("reward publication", err)
		}
	}
	q := campaignCommand(draft)
	if _, err := admin.Act(db, ActionPublish, q, "", now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("missing token", err)
	}
	first, err := admin.Prepare(db, ActionPublish, q, now)
	if err != nil || len(first.Token) < 32 || first.EstimatedRecipients != 4 || first.EstimatedGrants != 2 || first.Attachments != 1 {
		t.Fatal("invalid review", err)
	}
	if _, err := peer.Act(db, ActionPublish, q, first.Token, now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("wrong actor", err)
	}
	if _, err := admin.Act(db, ActionCancel, q, first.Token, now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("wrong action", err)
	}
	if _, err := admin.Act(db, ActionPublish, q, first.Token, first.ExpiresAt); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("expired token", err)
	}
	latest, err := admin.Prepare(db, ActionPublish, q, now)
	if err != nil || latest.Token == first.Token {
		t.Fatal(err)
	}
	if _, err := admin.Act(db, ActionPublish, q, first.Token, now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("superseded", err)
	}
	published, err := admin.Act(db, ActionPublish, q, latest.Token, now)
	if err != nil || published.Status != "running" {
		t.Fatal(published, err)
	}
	if same, err := admin.Act(db, ActionPublish, q, latest.Token, now); err != nil || same != published {
		t.Fatal("lost response", err)
	}
	q = campaignCommand(published)
	if _, err := admin.Act(db, ActionRetract, q, latest.Token, now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("wrong operation", err)
	}
	challenge, err := admin.Prepare(db, ActionRetract, q, now)
	if err != nil {
		t.Fatal(err)
	}
	if err := db.Where("role_id=?", 9).Delete(&rolePermissionRs.Entity{}).Error; err != nil {
		t.Fatal(err)
	}
	if _, err := admin.Act(db, ActionRetract, q, challenge.Token, now); !errors.Is(err, ErrInboxPermission) {
		t.Fatal("permission revoked", err)
	}
	challenge, err = peer.Prepare(db, ActionRetract, q, now)
	if err != nil {
		t.Fatal(err)
	}
	if r, err := peer.Act(db, ActionRetract, q, challenge.Token, now); err != nil || !r.Retracted {
		t.Fatal(r, err)
	}
	var logs []optRecord.Entity
	if err := db.Where("target_id = ?", fmt.Sprint(draft.ID)).Order("id").Find(&logs).Error; err != nil || len(logs) != 3 {
		t.Fatalf("audit records %d: %v", len(logs), err)
	}
	if logs[1].OptUserId != 9 || logs[2].OptUserId != 10 || logs[1].CreatedAt.IsZero() {
		t.Fatal("wrong actor/time")
	}
	var event struct {
		Params map[string]any `json:"params"`
	}
	if err := json.Unmarshal([]byte(logs[1].OptInfo), &event); err != nil {
		t.Fatal(err)
	}
	p := event.Params
	if p["action"] != "publish" || p["beforeHash"] != draft.ConfigHash || p["afterHash"] != published.ConfigHash || p["estimatedRecipients"] != float64(4) || p["estimatedGrants"] != float64(2) || p["versionId"] != float64(draft.MessageVersionID) {
		t.Fatal("incomplete audit")
	}
	for _, log := range logs {
		for _, disallowed := range []string{"private draft text", "auth.has_password", "campus", latest.Token, first.Token, challenge.Token} {
			if strings.Contains(log.OptInfo, disallowed) {
				t.Fatal("private value in audit")
			}
		}
	}
}

func TestInboxApprovalRollback(t *testing.T) { testInboxApprovalRollback(t, openDB(t)) }
func TestPostgreSQLInboxApprovalRollback(t *testing.T) {
	testInboxApprovalRollback(t, openInboxPostgres(t))
}
func testInboxApprovalRollback(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	op := seedOperator(t, db, 8, permission.SiteManager)
	now := time.Now().UTC()
	spec := basicCampaign()
	draft, err := op.Create(db, "ordinary", spec, now)
	if err != nil {
		t.Fatal(err)
	}
	cmd := campaignCommand(draft)
	check, err := op.Prepare(db, ActionPublish, cmd, now)
	if err != nil {
		t.Fatal(err)
	}
	spec.Name = "changed"
	changed, err := op.Update(db, draft.ID, draft.Revision, spec, now)
	if err != nil {
		t.Fatal(err)
	}
	cmd = campaignCommand(changed)
	if _, err := op.Act(db, ActionPublish, cmd, check.Token, now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("changed config", err)
	}
	check, err = op.Prepare(db, ActionPublish, cmd, now)
	if err != nil {
		t.Fatal(err)
	}
	reject := "CREATE TRIGGER reject_audit BEFORE INSERT ON opt_record BEGIN SELECT RAISE(ABORT,'audit unavailable'); END"
	if db.Dialector.Name() == "postgres" {
		reject = "ALTER TABLE opt_record ADD CONSTRAINT reject_audit CHECK (false) NOT VALID"
	}
	if err := db.Exec(reject).Error; err != nil {
		t.Fatal(err)
	}
	if _, err := op.Act(db, ActionPublish, cmd, check.Token, now); err == nil {
		t.Fatal("publish without audit")
	}
	actual, err := op.Detail(db, changed.ID)
	if err != nil || actual.Receipt != changed {
		t.Fatal(actual.Receipt, err)
	}
	var runs int64
	if err := db.Model(&inboxmail.CampaignRunEntity{}).Count(&runs).Error; err != nil || runs != 0 {
		t.Fatal("leaked run", runs, err)
	}
}

func TestInboxAudienceReviewGate(t *testing.T) {
	for _, r := range audienceFields {
		if _, ok := audiencePrivacy(r); !ok {
			t.Fatal("registry entry lacks privacy review", r.Key)
		}
	}
	for _, r := range []fieldRule{
		field("new_field", "id", "eq", "account", "identifier", "u.id"),
		field("locale", "locale", "eq", "authentication", "preference", "u.locale"),
		field("auth.has_password", "bool", "eq", "authentication", "account", "1"),
	} {
		if _, ok := audiencePrivacy(r); ok {
			t.Fatal("unreviewed field", r.Key)
		}
	}
}

func TestInboxLegacyCampaignControl(t *testing.T) { testInboxLegacyCampaignControl(t, openDB(t)) }
func TestPostgreSQLInboxLegacyCampaignControl(t *testing.T) {
	testInboxLegacyCampaignControl(t, openInboxPostgres(t))
}

func testInboxLegacyCampaignControl(t *testing.T, db *gorm.DB) {
	migrateCampaigns(t, db)
	admin := seedOperator(t, db, 8, permission.Admin)
	now := time.Now().UTC()
	c, err := admin.Create(db, "legacy", basicCampaign(), now)
	if err != nil {
		t.Fatal(err)
	}
	if err := db.Model(&inboxmail.CampaignEntity{}).Where("id=?", c.ID).Update("config_hash", "").Error; err != nil {
		t.Fatal(err)
	}
	current, err := admin.Detail(db, c.ID)
	if err != nil || current.Receipt.ConfigHash == "" || current.Receipt != c {
		t.Fatal("lost canonical hash", err)
	}
	report, err := admin.Report(db, ReportQuery{ID: c.ID}, now)
	if err != nil || report.(Report).Receipt != c {
		t.Fatal("report omits config", err)
	}
	cmd := campaignCommand(c)
	wrong := cmd
	wrong.ConfirmHash = ""
	if _, err := admin.Prepare(db, ActionCancel, wrong, now); !errors.Is(err, ErrCampaignConflict) {
		t.Fatal("unsigned legacy action", err)
	}
	check, err := admin.Prepare(db, ActionCancel, cmd, now)
	if err != nil {
		t.Fatal(err)
	}
	out, err := admin.Act(db, ActionCancel, cmd, check.Token, now)
	if err != nil || out.Status != inboxmail.CampaignStatusCancelled || out.ConfigHash != c.ConfigHash {
		t.Fatal("cannot cancel", err)
	}
	var row inboxmail.CampaignEntity
	if err := db.Where("id=?", c.ID).Take(&row).Error; err != nil || row.ConfigHash != c.ConfigHash {
		t.Fatal("stale persisted config", err)
	}
}
