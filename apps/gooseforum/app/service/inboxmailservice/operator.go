package inboxmailservice

import (
	"errors"
	"math"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

var ErrInboxPermission = errors.New("inboxmail: insufficient privileges")

// The three levels are cumulative. Persisted site permission numbers stay
// unchanged. ResolveOperator is the only bridge to the current role model.
type InboxLevel uint8

const (
	InboxMailEditor InboxLevel = iota + 1
	InboxMailPublisher
	InboxMailRewardPublisher
)

type Operator struct {
	id    uint64
	level InboxLevel
}

func ResolveOperator(db *gorm.DB, id uint64) (Operator, error) {
	var u users.EntityComplete
	if id == 0 || id > math.MaxInt64 {
		return Operator{}, ErrInboxPermission
	}
	err := db.Select("id,role_id,is_frozen").Where("id=?", id).Take(&u).Error
	if errors.Is(err, gorm.ErrRecordNotFound) {
		return Operator{}, ErrInboxPermission
	}
	if err != nil {
		return Operator{}, err
	}
	if u.RoleId == 0 || u.IsFrozen == users.StatusFrozen {
		return Operator{}, ErrInboxPermission
	}
	for _, mapping := range []struct {
		permission permission.Enum
		level      InboxLevel
	}{
		{permission.Admin, InboxMailRewardPublisher},
		{permission.SiteManager, InboxMailPublisher},
		{permission.PageManager, InboxMailEditor},
	} {
		if permission.CheckRoleTx(db, u.RoleId, mapping.permission) {
			return Operator{id: id, level: mapping.level}, nil
		}
	}
	return Operator{}, ErrInboxPermission
}
func (o Operator) Allows(level InboxLevel) bool {
	return o.id != 0 && level >= InboxMailEditor && o.level >= level
}

// Review gate shared by registry discovery and compilation. Adding a field
// requires classifying its exact source and privacy, not just adding SQL.
func audiencePrivacy(f fieldRule) (restricted, reviewed bool) {
	switch f.Key {
	case "user_id":
		return false, f.Source == "account" && f.Privacy == "identifier"
	case "account.actor_type", "account.frozen", "account.activated", "role", "registered_at":
		return false, f.Source == "account" && f.Privacy == "account"
	case "locale":
		return false, f.Source == "account" && f.Privacy == "preference"
	case "last_active", "stats.topics", "stats.replies", "stats.following", "stats.followers", "stats.likes_given", "stats.likes_received", "stats.collections":
		return false, f.Source == "statistics" && f.Privacy == "activity"
	case "badge.has":
		return false, f.Source == "badges" && f.Privacy == "activity"
	case "auth.has_password":
		return true, f.Source == "authentication" && f.Privacy == "restricted"
	case "points.current":
		return true, f.Source == "points" && f.Privacy == "balance"
	case "prestige":
		return true, f.Source == "account" && f.Privacy == "balance"
	}
	return true, false
}

func (o Operator) audience(spec inboxmail.AudienceSpec, at time.Time) (*AudiencePlan, error) {
	if !o.Allows(InboxMailEditor) {
		return nil, ErrInboxPermission
	}
	plan, err := CompileAudience(spec, at)
	if err != nil {
		return nil, err
	}
	if plan.restricted && !o.Allows(InboxMailRewardPublisher) {
		return nil, ErrInboxPermission
	}
	return plan, nil
}

func (o Operator) PreviewAudience(db *gorm.DB, spec inboxmail.AudienceSpec, at time.Time) (AudiencePreview, error) {
	plan, err := o.audience(spec, at)
	if err != nil {
		return AudiencePreview{}, err
	}
	out, err := plan.Preview(db)
	if !o.Allows(InboxMailRewardPublisher) {
		out.Sample = []uint64{}
	}
	return out, err
}

func (o Operator) Options() ComposerOptions {
	options := EditorOptions()
	if !o.Allows(InboxMailRewardPublisher) {
		fields := options.Fields[:0]
		for _, f := range options.Fields {
			if restricted, ok := audiencePrivacy(fieldRule{AudienceField: f}); ok && !restricted {
				fields = append(fields, f)
			}
		}
		options.Fields = fields
	}
	return options
}

func (o Operator) canRead(c inboxmail.CampaignEntity) error {
	if !o.Allows(InboxMailPublisher) && (c.Status != inboxmail.CampaignStatusDraft || c.CreatedBy != o.id) {
		return ErrInboxPermission
	}
	// Balance filters can exist in old campaigns. A privileged operator
	// may inspect, retire or replace one without evaluating its old balances.
	if economyconfig.Enabled() && o.Allows(InboxMailRewardPublisher) {
		_, err := parseAudience(c.Audience, time.Now().UTC())
		return err
	}
	_, err := o.audience(c.Audience, time.Now().UTC())
	return err
}

func (o Operator) List(db *gorm.DB, cursor uint64, limit int) (CampaignPage, error) {
	if !o.Allows(InboxMailEditor) {
		return CampaignPage{}, ErrInboxPermission
	}
	return listVisibleCampaigns(db, cursor, limit, o)
}

func (o Operator) Detail(db *gorm.DB, id uint64) (CampaignRecord, error) {
	r, err := CampaignInfo(db, id)
	if err != nil {
		return CampaignRecord{}, err
	}
	if err := o.canRead(inboxmail.CampaignEntity{CreatedBy: r.CreatedBy, Status: r.Receipt.Status, Audience: r.Spec.Audience}); err != nil {
		return CampaignRecord{}, err
	}
	return r, nil
}

func (o Operator) Report(db *gorm.DB, q ReportQuery, now time.Time) (ReportView, error) {
	if !o.Allows(InboxMailPublisher) {
		return nil, ErrInboxPermission
	}
	c, err := reportScope(db, q.ID, q.Cursor)
	if err != nil {
		return nil, err
	}
	if err := o.canRead(c); err != nil {
		return nil, err
	}
	if o.Allows(InboxMailRewardPublisher) {
		return campaignReport(db, c, q.Cursor, now)
	}
	if q.Cursor != 0 {
		return nil, ErrInboxPermission
	}
	return publisherReport(db, c, now)
}

func (o Operator) Recipient(db *gorm.DB, q RecipientQuery, now time.Time) (RecipientReport, error) {
	if !o.Allows(InboxMailRewardPublisher) {
		return RecipientReport{}, ErrInboxPermission
	}
	return findRecipient(db, q, now)
}

func (o Operator) Create(db *gorm.DB, requestID string, s CampaignSpec, now time.Time) (CampaignReceipt, error) {
	if _, err := o.audience(s.Audience, now); err != nil {
		return CampaignReceipt{}, err
	}
	return createDraftCampaign(db, o.id, requestID, s, now)
}

// Lock the campaign before checking its current audience, attachments and
// revision. A privilege downgrade after opening the editor must take effect.
func (o Operator) withCampaign(db *gorm.DB, id uint64, fn func(*gorm.DB, inboxmail.CampaignEntity) error) error {
	if !o.Allows(InboxMailEditor) {
		return ErrInboxPermission
	}
	if id == 0 || id > math.MaxInt64 {
		return ErrInvalidCampaign
	}
	return db.Transaction(func(tx *gorm.DB) error {
		c, err := lockCampaign(tx, id)
		if err != nil {
			return err
		}
		current, err := ResolveOperator(tx, o.id)
		if err != nil {
			return err
		}
		if current.level != o.level {
			return ErrInboxPermission
		}
		if err := current.canRead(c); err != nil {
			return err
		}
		return fn(tx, c)
	})
}

func (o Operator) Update(db *gorm.DB, id, revision uint64, s CampaignSpec, now time.Time) (CampaignReceipt, error) {
	var out CampaignReceipt
	if _, err := o.audience(s.Audience, now); err != nil {
		return out, err
	}
	err := o.withCampaign(db, id, func(tx *gorm.DB, _ inboxmail.CampaignEntity) error {
		var err error
		out, err = updateDraftCampaign(tx, o.id, id, revision, s, now)
		return err
	})
	return out, err
}

func (o Operator) SendTest(db *gorm.DB, cmd CampaignAction, now time.Time) (TestReceipt, error) {
	var out TestReceipt
	err := o.withCampaign(db, cmd.ID, func(tx *gorm.DB, _ inboxmail.CampaignEntity) error {
		var err error
		var actor users.EntityComplete
		if err := tx.Clauses(clause.Locking{Strength: "SHARE"}).Select("id").Where("id=?", o.id).Take(&actor).Error; err != nil {
			return err
		}
		out, err = deliverTestMail(tx, o.id, cmd, now)
		return err
	})
	return out, err
}
