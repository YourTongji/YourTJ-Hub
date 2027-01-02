package moderationservice

import (
	"slices"
	"sync"
	"sync/atomic"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/cacheconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"gorm.io/gorm"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/moderators"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/userservice"
)

const snapshotTTL = time.Minute

type Grant struct {
	UserID    uint64
	ScopeType string
	ScopeID   uint64
}

type Snapshot struct {
	Grants    []Grant
	ExpiresAt time.Time
}

var (
	snapshotValue atomic.Value
	refreshMu     sync.Mutex
)

func IsAdmin(userID uint64) bool {
	if userID == 0 {
		return false
	}
	roleID, ok := userservice.GetUserRoleId(userID)
	return ok && permission.CheckRole(roleID, permission.Admin)
}

func CanAccessModeration(userID uint64) bool {
	return IsAdmin(userID) || IsModerator(userID)
}

func IsModerator(userID uint64) bool {
	if userID == 0 {
		return false
	}
	for _, grant := range snapshot().Grants {
		if grant.UserID == userID {
			return true
		}
	}
	return false
}

func CanModerateAnyCategory(userID uint64, categoryIDs []uint64) bool {
	if IsAdmin(userID) {
		return true
	}
	if userID == 0 {
		return false
	}
	grants := snapshot().Grants
	for _, grant := range grants {
		if grant.UserID != userID {
			continue
		}
		if grant.ScopeType == moderators.ScopeGlobal {
			return true
		}
		if grant.ScopeType != moderators.ScopeCategory {
			continue
		}
		if slices.Contains(categoryIDs, grant.ScopeID) {
			return true
		}
	}
	return false
}

func ScopeForUser(userID uint64) (bool, []uint64) {
	if IsAdmin(userID) {
		return true, nil
	}
	categoryIDs := make([]uint64, 0)
	global := false
	for _, grant := range snapshot().Grants {
		if grant.UserID != userID {
			continue
		}
		if grant.ScopeType == moderators.ScopeGlobal {
			global = true
			continue
		}
		if grant.ScopeType == moderators.ScopeCategory {
			categoryIDs = append(categoryIDs, grant.ScopeID)
		}
	}
	return global, uniqueUint64(categoryIDs)
}

func Invalidate() {
	snapshotValue.Store(Snapshot{})
}

func snapshot() Snapshot {
	if cacheconfig.SharedState() {
		return loadSnapshot()
	}
	if value, ok := snapshotValue.Load().(Snapshot); ok && time.Now().Before(value.ExpiresAt) {
		return value
	}
	refreshMu.Lock()
	defer refreshMu.Unlock()
	if value, ok := snapshotValue.Load().(Snapshot); ok && time.Now().Before(value.ExpiresAt) {
		return value
	}
	next := loadSnapshot()
	snapshotValue.Store(next)
	return next
}

func loadSnapshot() Snapshot {
	rows := moderators.AllEnabled()
	grants := make([]Grant, 0, len(rows))
	for _, row := range rows {
		if row == nil || row.UserId == 0 {
			continue
		}
		grants = append(grants, Grant{
			UserID:    row.UserId,
			ScopeType: row.ScopeType,
			ScopeID:   row.ScopeId,
		})
	}
	return Snapshot{
		Grants:    grants,
		ExpiresAt: time.Now().Add(snapshotTTL),
	}
}

func uniqueUint64(values []uint64) []uint64 {
	res := make([]uint64, 0, len(values))
	seen := make(map[uint64]struct{}, len(values))
	for _, value := range values {
		if _, ok := seen[value]; ok {
			continue
		}
		seen[value] = struct{}{}
		res = append(res, value)
	}
	return res
}

// ScopeForUserTx avoids cached grants when authorizing retained candidates or publication.
func ScopeForUserTx(tx *gorm.DB, userID uint64) (bool, []uint64, error) {
	var user users.EntityComplete
	if err := tx.First(&user, userID).Error; err != nil {
		return false, nil, err
	}
	if user.IsFrozen == users.StatusFrozen {
		return false, nil, nil
	}
	var n int64
	if err := tx.Model(&rolePermissionRs.Entity{}).Where("role_id = ? AND permission_id = ?", user.RoleId, permission.Admin.Id()).Count(&n).Error; err != nil {
		return false, nil, err
	}
	if n > 0 {
		return true, nil, nil
	}
	var grants []moderators.Entity
	if err := tx.Where("user_id = ? AND status = ?", userID, moderators.StatusEnabled).Find(&grants).Error; err != nil {
		return false, nil, err
	}
	ids := []uint64{}
	for _, grant := range grants {
		if grant.ScopeType == moderators.ScopeGlobal {
			return true, nil, nil
		}
		if grant.ScopeType == moderators.ScopeCategory {
			ids = append(ids, grant.ScopeId)
		}
	}
	return false, ids, nil
}
