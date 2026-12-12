package inboxmailservice

import (
	"encoding/json"
	"errors"
	"strconv"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

const (
	TriggerSignup    = "user.signup"
	TriggerLevelUp   = "user.level_up"
	DedupeOccurrence = "event_occurrence_user"
)

var ErrInvalidTrigger = errors.New("inboxmail: invalid trigger")

// Trigger payloads are internal, exact schemas. A registry entry defines all
// required typed fields and the subset allowed as equality filters.
type triggerRule struct {
	version    int
	fields     map[string]func(int64) bool
	occurrence func(map[string]int64) string
}

func positiveID(v int64) bool { return v > 0 }
func level(v int64) bool      { return v >= 1 && v <= 6 }

var triggerRegistry = map[string]triggerRule{
	TriggerSignup: {
		version: 1,
		fields:  map[string]func(int64) bool{"userId": positiveID},
		// One immutable registration fact per user. The numeric ID is a separate
		// component of the dedupe key and must not be repeated in the event ID.
		occurrence: func(map[string]int64) string { return "first" },
	},
	// Schema example for an eventual trusted level-up producer. There is no
	// public emit endpoint, XP mutation or level calculation in this package.
	TriggerLevelUp: {
		version: 1,
		fields:  map[string]func(int64) bool{"userId": positiveID, "fromLevel": func(v int64) bool { return level(v) && v < 6 }, "toLevel": func(v int64) bool { return level(v) && v > 1 }},
		occurrence: func(values map[string]int64) string {
			if values["toLevel"] <= values["fromLevel"] {
				return ""
			}
			return "level-" + strconv.FormatInt(values["toLevel"], 10)
		},
	},
}

func defaultDedupe(schedule string) string {
	if schedule == inboxmail.ScheduleTypeEvent {
		return DedupeOccurrence
	}
	return DedupeOnce
}

func validTriggerSpec(spec *inboxmail.TriggerSpec) bool {
	if spec == nil {
		return false
	}
	rule, ok := triggerRegistry[spec.Event]
	if !ok || rule.version != spec.SchemaVersion {
		return false
	}
	for name, value := range spec.Filter {
		if check := rule.fields[name]; check == nil || !check(value) {
			return false
		}
	}
	if a, b := spec.Filter["fromLevel"], spec.Filter["toLevel"]; a > 0 && b > 0 && b <= a {
		return false
	}
	return true
}

type triggerEvent struct {
	name       string
	version    int
	userID     uint64
	occurrence string
	values     map[string]int64
}

func parseTrigger(name string, version int, raw json.RawMessage) (triggerEvent, error) {
	rule, registered := triggerRegistry[name]
	if !registered || version != rule.version || len(raw) > 4096 {
		return triggerEvent{}, ErrInvalidTrigger
	}
	fields := payloadFields(raw)
	if len(fields) != len(rule.fields) {
		return triggerEvent{}, ErrInvalidTrigger
	}
	values := make(map[string]int64, len(fields))
	for field, check := range rule.fields {
		var n int64
		if !readScalar(fields[field], &n) || !check(n) {
			return triggerEvent{}, ErrInvalidTrigger
		}
		values[field] = n
	}
	occurrence := rule.occurrence(values)
	if occurrence == "" {
		return triggerEvent{}, ErrInvalidTrigger
	}
	return triggerEvent{name: name, version: version, userID: uint64(values["userId"]), occurrence: occurrence, values: values}, nil
}

func (e triggerEvent) matches(s *inboxmail.TriggerSpec) bool {
	if !validTriggerSpec(s) || s.Event != e.name || s.SchemaVersion != e.version {
		return false
	}
	for field, value := range s.Filter {
		if e.values[field] != value {
			return false
		}
	}
	return true
}
