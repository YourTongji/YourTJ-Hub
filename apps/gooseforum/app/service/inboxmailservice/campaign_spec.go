package inboxmailservice

import (
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

const DedupeOnce = "campaign_version_user"

var (
	ErrInvalidCampaign  = errors.New("inboxmail: invalid campaign")
	ErrCampaignConflict = errors.New("inboxmail: campaign state changed")
	ErrCampaignNotFound = errors.New("inboxmail: campaign not found")
)

type MessageInput struct {
	Title         string            `json:"title"`
	Summary       string            `json:"summary"`
	BodyMarkdown  string            `json:"bodyMarkdown"`
	Blocks        []inboxmail.Block `json:"blocks"`
	SchemaVersion int               `json:"schemaVersion"`
}

func (m MessageInput) Content() inboxmail.VersionContent { return inboxmail.VersionContent(m) }

type AttachmentInput struct {
	Key         string          `json:"key"`
	Handler     string          `json:"handler"`
	Name        string          `json:"name"`
	Description string          `json:"description"`
	Payload     json.RawMessage `json:"payload"`
	ExpiresAt   *time.Time      `json:"expiresAt,omitempty"`
}

type CampaignSpec struct {
	Trigger       *inboxmail.TriggerSpec     `json:"trigger,omitempty"`
	Name          string                     `json:"name"`
	Message       MessageInput               `json:"message"`
	Audience      inboxmail.AudienceSpec     `json:"audience"`
	Presentation  inboxmail.PresentationSpec `json:"presentation"`
	Attachments   []AttachmentInput          `json:"attachments"`
	ScheduleType  string                     `json:"scheduleType"`
	ScheduledAt   *time.Time                 `json:"scheduledAt,omitempty"`
	StartsAt      *time.Time                 `json:"startsAt,omitempty"`
	EndsAt        *time.Time                 `json:"endsAt,omitempty"`
	ExpiresAt     *time.Time                 `json:"expiresAt,omitempty"`
	Category      string                     `json:"category"`
	Priority      int                        `json:"priority"`
	MaxRecipients uint64                     `json:"maxRecipients"`
	DedupePolicy  string                     `json:"dedupePolicy"`
}

func instant(t *time.Time) *time.Time {
	if t == nil {
		return nil
	}
	v := t.UTC().Truncate(time.Microsecond)
	return &v
}

// Normalize identically before hashing an HTTP request or a reloaded draft.
// Avoid float64 coercion of IDs, and ignore JSON object-key order.
func (s *CampaignSpec) normalize() {
	if s.Category == "" {
		s.Category = "general"
	}
	if s.DedupePolicy == "" {
		s.DedupePolicy = defaultDedupe(s.ScheduleType)
	}
	if s.Message.SchemaVersion == 0 {
		s.Message.SchemaVersion = inboxmail.DefaultContentSchemaVersion
	}
	if s.Message.Blocks == nil {
		s.Message.Blocks = []inboxmail.Block{}
	}
	if s.Attachments == nil {
		s.Attachments = []AttachmentInput{}
	}
	s.ScheduledAt = instant(s.ScheduledAt)
	s.StartsAt = instant(s.StartsAt)
	s.EndsAt = instant(s.EndsAt)
	s.ExpiresAt = instant(s.ExpiresAt)
	s.Attachments = append([]AttachmentInput{}, s.Attachments...)
	for i := range s.Attachments {
		s.Attachments[i].ExpiresAt = instant(s.Attachments[i].ExpiresAt)
	}
}

func (s CampaignSpec) hash() (string, error) {
	raw, err := json.Marshal(s)
	if err != nil {
		return "", ErrInvalidCampaign
	}
	dec := json.NewDecoder(bytes.NewReader(raw))
	dec.UseNumber()
	var payload any
	if err := dec.Decode(&payload); err != nil {
		return "", ErrInvalidCampaign
	}
	canonical, err := json.Marshal(payload)
	if err != nil {
		return "", ErrInvalidCampaign
	}
	return fmt.Sprintf("%x", sha256.Sum256(canonical)), nil
}

func (s CampaignSpec) due(now time.Time) time.Time {
	due := now
	for _, v := range []*time.Time{s.ScheduledAt, s.StartsAt} {
		if v != nil && v.After(due) {
			due = *v
		}
	}
	return due
}

func (s CampaignSpec) validate(now time.Time) error {
	if strings.TrimSpace(s.Name) == "" || utf8.RuneCountInString(s.Name) > 128 || !referenceKey.MatchString(s.Category) || s.Priority < 0 || s.Priority > 100 || s.MaxRecipients > 1<<53-1 || s.DedupePolicy != defaultDedupe(s.ScheduleType) {
		return ErrInvalidCampaign
	}
	if s.ScheduleType != inboxmail.ScheduleTypeEvent && s.Trigger != nil {
		return ErrInvalidCampaign
	}
	switch s.ScheduleType {
	case inboxmail.ScheduleTypeEvent:
		if s.ScheduledAt != nil || !validTriggerSpec(s.Trigger) {
			return ErrInvalidCampaign
		}
	case inboxmail.ScheduleTypeImmediate:
		if s.ScheduledAt != nil {
			return ErrInvalidCampaign
		}
	case inboxmail.ScheduleTypeScheduled:
		if s.ScheduledAt == nil || !s.ScheduledAt.After(now) {
			return ErrInvalidCampaign
		}
	default:
		return ErrInvalidCampaign
	}
	due := s.due(now)
	if (s.EndsAt != nil && !s.EndsAt.After(due)) || (s.ExpiresAt != nil && !s.ExpiresAt.After(due)) {
		return ErrInvalidCampaign
	}
	p := s.Presentation
	if len(p.Payload) != 0 || p.PopupDelaySeconds < 0 || p.PopupDelaySeconds > 86400 || p.DailyLimit < 0 || p.DailyLimit > 2 || p.MaxImpressions < 0 || p.MaxImpressions > 3 ||
		(p.SnoozeDays != 0 && p.SnoozeDays != 1 && p.SnoozeDays != 7) ||
		(!p.PopupEnabled && (p.PopupDelaySeconds != 0 || p.DailyLimit != 0 || p.MaxImpressions != 0 || p.SnoozeDays != 0)) {
		return ErrInvalidCampaign
	}
	if err := validateContent(s.Message.Content()); err != nil {
		return err
	}
	if _, err := CompileAudience(s.Audience, now); err != nil {
		return err
	}
	return s.validateAttachments(due)
}

func (s CampaignSpec) validateAttachments(due time.Time) error {
	if len(s.Attachments) > 64 {
		return ErrInvalidCampaign
	}
	keys := make(map[string]bool, len(s.Attachments))
	for _, a := range s.Attachments {
		if keys[a.Key] || !referenceKey.MatchString(a.Key) || strings.TrimSpace(a.Name) == "" || utf8.RuneCountInString(a.Name) > 128 || utf8.RuneCountInString(a.Description) > 500 {
			return ErrInvalidCampaign
		}
		handler, err := rewardHandler(a.Handler)
		if err != nil {
			return err
		}
		if err := handler.Validate(a.Payload); err != nil {
			return err
		}
		if a.ExpiresAt != nil && !a.ExpiresAt.After(due) {
			return ErrInvalidCampaign
		}
		keys[a.Key] = true
	}
	for _, block := range s.Message.Blocks {
		if block.Type != "reward_bundle" {
			continue
		}
		var refs []string
		if json.Unmarshal(payloadFields(block.Payload)["attachmentKeys"], &refs) != nil {
			return ErrInvalidCampaign
		}
		for _, key := range refs {
			if !keys[key] {
				return ErrInvalidCampaign
			}
		}
	}
	return nil
}
