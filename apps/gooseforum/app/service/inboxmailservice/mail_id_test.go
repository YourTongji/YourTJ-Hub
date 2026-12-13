package inboxmailservice

import (
	"encoding/json"
	"testing"
)

func TestInboxMailID(t *testing.T) {
	for _, tc := range []struct {
		id   MailID
		wire string
	}{{0, "0"}, {1, "1"}, {maxSafeID, "9007199254740991"}, {maxSafeID + 1, `"9007199254740992"`}, {1<<63 - 1, `"9223372036854775807"`}} {
		b, err := json.Marshal(tc.id)
		var roundTrip MailID
		if err != nil || string(b) != tc.wire || json.Unmarshal(b, &roundTrip) != nil || roundTrip != tc.id {
			t.Fatalf("%d: %s %v", tc.id, b, err)
		}
	}
	if _, err := json.Marshal(MailID(1 << 63)); err == nil {
		t.Fatal("overflow accepted")
	}
	for _, bad := range []string{`null`, `""`, `"+4"`, `"042"`, `"9223372036854775808"`, `-5`, `1.5`, `42e0`, `9007199254740992`} {
		var id MailID
		if err := json.Unmarshal([]byte(bad), &id); err == nil {
			t.Fatalf("accepted %s", bad)
		}
	}
}
