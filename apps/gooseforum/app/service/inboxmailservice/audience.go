package inboxmailservice

import (
	"encoding/json"
	"errors"
	"slices"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
)

var ErrInvalidAudience = errors.New("inboxmail: invalid audience")

const (
	MaxAudienceDepth      = 3
	MaxAudienceConditions = 24
	MaxAudienceList       = 100
	MaxAudienceBatch      = 1000
	AudienceSampleSize    = 10
)

// AudienceField is safe to show in an admin field picker. Source is a logical
// source, never a physical column. Only a reviewed entry can generate SQL.
type AudienceField struct {
	Key       string   `json:"key"`
	Type      string   `json:"type"`
	Operators []string `json:"operators"`
	Source    string   `json:"source"`
	Privacy   string   `json:"privacy"`
}

type fieldRule struct {
	AudienceField
	expression string
}

func field(key, typ, ops, source, privacy, sql string) fieldRule {
	return fieldRule{AudienceField{key, typ, strings.Fields(ops), source, privacy}, sql}
}

var audienceFields = []fieldRule{
	field("user_id", "id", "eq in", "account", "identifier", "u.id"),
	field("account.actor_type", "actor", "eq", "account", "account", "u.actor_type"),
	field("account.frozen", "bool", "eq", "account", "account", "u.is_frozen"),
	field("account.activated", "bool", "eq", "account", "account", "u.is_activated"),
	field("auth.has_password", "bool", "eq", "authentication", "restricted", "CASE WHEN u.actor_type = 0 AND COALESCE(u.password, '') <> '' THEN 1 ELSE 0 END"),
	field("role", "role", "eq in", "account", "account", "u.role_id"),
	field("locale", "locale", "eq in", "account", "preference", "u.locale"),
	field("registered_at", "time", "gte lte within_days", "account", "account", "u.created_at"),
	field("last_active", "time", "gte lte within_days", "statistics", "activity", "s.last_active_time"),
	field("stats.topics", "count", "eq gte lte", "statistics", "activity", "COALESCE(s.topic_count,0)"),
	field("stats.replies", "count", "eq gte lte", "statistics", "activity", "COALESCE(s.reply_count,0)"),
	field("stats.following", "count", "eq gte lte", "statistics", "activity", "COALESCE(s.following_count,0)"),
	field("stats.followers", "count", "eq gte lte", "statistics", "activity", "COALESCE(s.follower_count,0)"),
	field("stats.likes_given", "count", "eq gte lte", "statistics", "activity", "COALESCE(s.like_given_count,0)"),
	field("stats.likes_received", "count", "eq gte lte", "statistics", "activity", "COALESCE(s.like_received_count,0)"),
	field("stats.collections", "count", "eq gte lte", "statistics", "activity", "COALESCE(s.collection_count,0)"),
	field("badge.has", "badge", "eq ne", "badges", "activity", ""),
	field("points.current", "integer", "eq gte lte", "points", "balance", "COALESCE(p.current_points,0)"),
	field("prestige", "integer", "eq gte lte", "account", "balance", "u.prestige"),
}

func AudienceFields() []AudienceField {
	out := make([]AudienceField, 0, len(audienceFields))
	for _, f := range audienceFields {
		if _, ok := audiencePrivacy(f); !ok || (economyconfig.Enabled() && f.Privacy == "balance") {
			continue
		}
		item := f.AudienceField
		item.Operators = slices.Clone(f.Operators)
		out = append(out, item)
	}
	return out
}

// AudiencePlan pins the time used for relative predicates and the registration
// cutoff. Mutable account state is read from the database on each batch.
type AudiencePlan struct {
	restricted             bool
	usesBalance            bool
	at                     time.Time
	includeBots            bool
	needStats, needPoints  bool
	predicate              string
	args                   []any
	conditions, listValues int
}

func CompileAudience(spec inboxmail.AudienceSpec, at time.Time) (*AudiencePlan, error) {
	plan, err := parseAudience(spec, at)
	if err != nil {
		return nil, err
	}
	if economyconfig.Enabled() && plan.usesBalance {
		return nil, ErrInvalidAudience
	}
	return plan, nil
}

// parseAudience also accepts historical fields for access checks. Live
// previews, publishing, targeting and delivery must use CompileAudience.
func parseAudience(spec inboxmail.AudienceSpec, at time.Time) (*AudiencePlan, error) {
	if at.IsZero() || len(spec.Payload) > 32<<10 {
		return nil, ErrInvalidAudience
	}
	plan := &AudiencePlan{at: at.UTC()}
	switch spec.Kind {
	case "all":
		if len(spec.Payload) != 0 {
			return nil, ErrInvalidAudience
		}
		plan.predicate = "1=1"
	case "filter":
		f := payloadFields(spec.Payload)
		if b, ok := f["includeBots"]; ok {
			if !readScalar(b, &plan.includeBots) {
				return nil, ErrInvalidAudience
			}
			delete(f, "includeBots")
		}
		if len(f) != 1 {
			return nil, ErrInvalidAudience
		}
		plan.predicate = plan.node(f["where"], 0)
		if plan.predicate == "" {
			return nil, ErrInvalidAudience
		}
	default:
		return nil, ErrInvalidAudience
	}
	return plan, nil
}

func readScalar(raw json.RawMessage, dst any) bool {
	return len(raw) > 0 && string(raw) != "null" && json.Unmarshal(raw, dst) == nil
}

func (p *AudiencePlan) node(raw json.RawMessage, depth int) string {
	if depth > MaxAudienceDepth {
		return ""
	}
	f := payloadFields(raw)
	if len(f) == 1 {
		for key, children := range f {
			if key != "all" && key != "any" {
				return ""
			}
			var parts []json.RawMessage
			if !readScalar(children, &parts) || len(parts) == 0 || len(parts) > MaxAudienceConditions {
				return ""
			}
			join := " AND "
			if key == "any" {
				join = " OR "
			}
			nodes := make([]string, 0, len(parts))
			for _, child := range parts {
				expression := p.node(child, depth+1)
				if expression == "" {
					return ""
				}
				nodes = append(nodes, expression)
			}
			return "(" + strings.Join(nodes, join) + ")"
		}
	}
	p.conditions++
	var key, op string
	if len(f) != 3 || p.conditions > MaxAudienceConditions || !readScalar(f["field"], &key) || !readScalar(f["op"], &op) {
		return ""
	}
	for _, r := range audienceFields {
		if r.Key == key && slices.Contains(r.Operators, op) {
			restricted, reviewed := audiencePrivacy(r)
			if !reviewed {
				return ""
			}
			p.restricted = p.restricted || restricted
			p.usesBalance = p.usesBalance || r.Privacy == "balance"
			p.needStats = p.needStats || r.Source == "statistics"
			p.needPoints = p.needPoints || r.Source == "points"
			return p.condition(r, op, f["value"])
		}
	}
	return ""
}

func (p *AudiencePlan) condition(r fieldRule, op string, raw json.RawMessage) string {
	if op == "in" {
		var items []json.RawMessage
		if !readScalar(raw, &items) || len(items) == 0 {
			return ""
		}
		p.listValues += len(items)
		if p.listValues > MaxAudienceList {
			return ""
		}
		values := make([]any, 0, len(items))
		for _, item := range items {
			value := audienceValue(r.Type, item)
			if value == nil {
				return ""
			}
			values = append(values, value)
		}
		p.args = append(p.args, values)
		return r.expression + " IN ?"
	}
	if op == "within_days" {
		var days int
		if !readScalar(raw, &days) || days < 1 || days > 3650 {
			return ""
		}
		p.args = append(p.args, p.at.AddDate(0, 0, -days), p.at)
		return r.expression + " BETWEEN ? AND ?"
	}
	value := audienceValue(r.Type, raw)
	if value == nil {
		return ""
	}
	if r.Type == "badge" {
		expr := "EXISTS (SELECT 1 FROM user_badges b WHERE b.user_id=u.id AND b.badge_code=? AND b.granted_at<=? AND (b.revoked_at IS NULL OR b.revoked_at>?))"
		if op == "ne" {
			expr = "NOT " + expr
		}
		p.args = append(p.args, value, p.at, p.at)
		return expr
	}
	cmp := map[string]string{"eq": " = ?", "gte": " >= ?", "lte": " <= ?"}[op]
	if cmp == "" {
		return ""
	}
	p.args = append(p.args, value)
	return r.expression + cmp
}

func audienceValue(kind string, raw json.RawMessage) any {
	switch kind {
	case "id", "role", "count", "integer":
		var n int64
		if !readScalar(raw, &n) || (n < 0 && kind != "integer") || (kind == "id" && n == 0) {
			return nil
		}
		return n
	case "bool":
		var b bool
		if !readScalar(raw, &b) {
			return nil
		}
		if b {
			return 1
		}
		return 0
	case "time":
		var at time.Time
		if !readScalar(raw, &at) || at.IsZero() {
			return nil
		}
		return at.UTC()
	case "actor", "locale", "badge":
		var text string
		if !readScalar(raw, &text) {
			return nil
		}
		switch kind {
		case "actor":
			switch text {
			case "human":
				return users.ActorTypeHuman
			case "bot":
				return users.ActorTypeBot
			}
		case "badge":
			if referenceKey.MatchString(text) {
				return text
			}
		case "locale":
			if len(text) <= 16 && referenceKey.MatchString(text) {
				return text
			}
		}
	}
	return nil
}
