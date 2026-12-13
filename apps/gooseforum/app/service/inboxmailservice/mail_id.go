package inboxmailservice

import (
	"strconv"
)

// MailID preserves existing safe integer responses. Larger database IDs are
// canonical decimal strings so JSON.parse cannot silently select another row.
type MailID uint64

const maxSafeID = 1<<53 - 1

func (id MailID) MarshalJSON() ([]byte, error) {
	if id > 1<<63-1 {
		return nil, ErrMailParams
	}
	s := strconv.FormatUint(uint64(id), 10)
	if id > maxSafeID {
		s = `"` + s + `"`
	}
	return []byte(s), nil
}

func (id *MailID) UnmarshalJSON(b []byte) error {
	quoted := len(b) >= 2 && b[0] == '"' && b[len(b)-1] == '"'
	if quoted {
		b = b[1 : len(b)-1]
	}
	if len(b) == 0 || len(b) > 19 || len(b) > 1 && b[0] == '0' {
		return ErrMailParams
	}
	n, err := strconv.ParseUint(string(b), 10, 63)
	if err != nil || (!quoted && n > maxSafeID) {
		return ErrMailParams
	}
	*id = MailID(n)
	return nil
}
