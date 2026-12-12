package inboxmailservice

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"regexp"
	"strings"
	"unicode"
	"unicode/utf8"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/urlutil"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
)

// ErrInvalidContent indicates a rejected version, without echoing author input.
var ErrInvalidContent = errors.New("inboxmail: invalid message content")

// Schema 1 is closed: adding a block requires an explicit payload validator.
// References are display data. They never authorize a reward or a navigation.
var blockValidators = map[string]func(fields) bool{
	"badge_card":    validBadge,
	"reward_bundle": validBundle,
	"action_card":   validAction,
}

type fields map[string]json.RawMessage

var referenceKey = regexp.MustCompile(`^[A-Za-z0-9_.:-]{1,64}$`)

func validateContent(content inboxmail.VersionContent) error {
	if content.SchemaVersion != 0 && content.SchemaVersion != inboxmail.DefaultContentSchemaVersion {
		return fmt.Errorf("%w: schemaVersion", ErrInvalidContent)
	}
	if strings.TrimSpace(content.Title) == "" || utf8.RuneCountInString(content.Title) > 255 || utf8.RuneCountInString(content.Summary) > 500 {
		return fmt.Errorf("%w: title or summary", ErrInvalidContent)
	}
	if len(content.Blocks) > 64 {
		return fmt.Errorf("%w: too many blocks", ErrInvalidContent)
	}
	for i, b := range content.Blocks {
		if !validBlock(b) {
			return fmt.Errorf("%w: blocks[%d]", ErrInvalidContent, i)
		}
	}
	return nil
}

func validBlock(b inboxmail.Block) bool {
	check, ok := blockValidators[b.Type]
	return ok && check(payloadFields(b.Payload))
}

// Decode keys explicitly. Standard struct decoding accepts case variants and
// duplicate keys, which different clients can interpret differently.
func payloadFields(raw json.RawMessage) fields {
	if !utf8.Valid(raw) || !json.Valid(raw) {
		return nil
	}
	d := json.NewDecoder(bytes.NewReader(raw))
	if open, err := d.Token(); err != nil || open != json.Delim('{') {
		return nil
	}
	out := fields{}
	for d.More() {
		token, err := d.Token()
		key, ok := token.(string)
		if err != nil || !ok || out[key] != nil {
			return nil
		}
		var value json.RawMessage
		if d.Decode(&value) != nil {
			return nil
		}
		out[key] = value
	}
	return out
}

func validBadge(f fields) bool {
	var code string
	return len(f) == 1 && json.Unmarshal(f["badgeCode"], &code) == nil && referenceKey.MatchString(code)
}

func validBundle(f fields) bool {
	var keys []string
	if len(f) != 1 || json.Unmarshal(f["attachmentKeys"], &keys) != nil || len(keys) == 0 || len(keys) > 64 {
		return false
	}
	seen := make(map[string]bool, len(keys))
	for _, key := range keys {
		if !referenceKey.MatchString(key) || seen[key] {
			return false
		}
		seen[key] = true
	}
	return true
}

func validAction(f fields) bool {
	var label, link string
	if len(f) != 2 || json.Unmarshal(f["label"], &label) != nil || json.Unmarshal(f["url"], &link) != nil {
		return false
	}
	if strings.TrimSpace(label) == "" || utf8.RuneCountInString(label) > 128 || strings.ContainsAny(label, "<>") || strings.IndexFunc(label, unicode.IsControl) >= 0 {
		return false
	}
	// Restrict v1 actions to site paths shared by Web and App.
	if !strings.HasPrefix(link, "/") || strings.TrimSpace(link) != link || strings.ContainsAny(link, "<>") {
		return false
	}
	target := urlutil.ClassifyLink(link)
	return target.Kind == urlutil.LinkRelativeInternal && !strings.HasPrefix(target.URL.Path, "//") && !strings.Contains(target.URL.Path, "\\")
}
