package agentservice

import (
	"errors"
	"strconv"
	"time"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/localcache"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/agents"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"gorm.io/gorm"
)

const managementAccessCacheTTL = 30 * time.Second

var managementAccessCache = localcache.Cache[bool]{ReplicaSensitive: true}

func managementAccessCacheKey(userID uint64) string {
	return strconv.FormatUint(userID, 10)
}

// InvalidateManagementAccessCache drops a user's cached agent-management eligibility.
func InvalidateManagementAccessCache(userID uint64) {
	if userID == 0 {
		return
	}
	managementAccessCache.Delete(managementAccessCacheKey(userID))
}

// ClearManagementAccessCache resets all cached agent-management eligibility entries.
func ClearManagementAccessCache() {
	managementAccessCache.Clear()
}

var ErrManagementDenied = errors.New("agent management denied")

func managementUser(tx *gorm.DB, userID uint64) (users.EntityComplete, bool) {
	var user users.EntityComplete
	err := tx.First(&user, userID).Error
	return user, err == nil && user.Id != 0 && user.ActorType == users.ActorTypeHuman && user.IsFrozen == users.StatusNormal && user.IsActivated == users.ActivationSuccess
}

// CanManage preserves bot login isolation: the human creator or station admin manages it.
func CanManage(userID, agentID uint64) bool {
	return CanManageTx(db.Connect(), userID, agentID)
}

// CanManageTx reads live ownership and account state in the caller's transaction.
func CanManageTx(tx *gorm.DB, userID, agentID uint64) bool {
	user, ok := managementUser(tx, userID)
	if !ok {
		return false
	}
	if user.RoleId == 1 || permission.CheckRoleTx(tx, user.RoleId, permission.Admin) {
		return true
	}
	agent := agents.GetByUserIDWithDB(tx, agentID)
	return agent != nil && agent.CreatedBy == userID
}

func CanAccessManagement(userID uint64) bool {
	if userID == 0 {
		return false
	}
	return managementAccessCache.GetOrLoad(managementAccessCacheKey(userID), func() (bool, error) {
		tx := db.Connect()
		user, ok := managementUser(tx, userID)
		if !ok {
			return false, nil
		}
		if user.RoleId == 1 || permission.CheckRoleTx(tx, user.RoleId, permission.Admin) {
			return true, nil
		}
		var count int64
		return tx.Model(&agents.Entity{}).Where("created_by = ?", userID).Count(&count).Error == nil && count > 0, nil
	}, managementAccessCacheTTL)
}
