package campusservice

import (
	"crypto/sha256"
	"fmt"
	"reflect"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/cacheconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/kvstore"
)

// Each transition is atomic. No database connection or service lock is held
// during provider calls. Bind ciphertext to the purpose and ticket digest.
func flow[K comparable, T any](s *Service, kind string, m map[K]*T, k K, edit func(*T) (*T, error)) error {
	if !cacheconfig.SharedState() {
		s.mu.Lock()
		defer s.mu.Unlock()
		old := m[k]
		next, err := edit(old)
		if err != nil {
			return err
		}
		if next == nil {
			delete(m, k)
			return nil
		}
		if old == nil && len(m) >= 1000 {
			return ErrUpstream
		}
		m[k] = next
		if old != next {
			time.AfterFunc(10*time.Minute, func() {
				s.mu.Lock()
				defer s.mu.Unlock()
				if m[k] == next {
					delete(m, k)
				}
			})
		}
		return nil
	}
	key := fmt.Sprintf("campus:%s:%x", kind, sha256.Sum256([]byte(fmt.Sprint(k))))
	type envelope struct {
		Key   string
		Value *T
	}
	return kvstore.UpdateFlow(s.store.DB, kind, key, func(raw []byte, exists bool) (kvstore.UpdateAction, []byte, error) {
		var e envelope
		if exists {
			if err := s.config.open(0, string(raw), &e); err != nil || e.Key != key {
				return kvstore.UpdateKeep, nil, ErrFlow
			}
		}
		// Read-only status polls must not extend the lifetime of credentials.
		var before T
		if e.Value != nil {
			before = *e.Value
		}
		next, err := edit(e.Value)
		if err != nil {
			return kvstore.UpdateKeep, nil, err
		}
		if next == nil {
			if !exists {
				return kvstore.UpdateKeep, nil, nil
			}
			return kvstore.UpdateDelete, nil, nil
		}
		if e.Value == next && reflect.DeepEqual(before, *next) {
			return kvstore.UpdateKeep, nil, nil
		}
		sealed, err := s.config.seal(0, envelope{key, next})
		return kvstore.UpdateSet, []byte(sealed), err
	})
}
