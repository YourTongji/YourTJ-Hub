package permission

import (
	"fmt"
	"slices"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/i18n"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/localcache"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/cacheconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/datastruct"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/samber/lo"
	"gorm.io/gorm"
)

var rolePermissionCache = localcache.Cache[[]Enum]{MaxEntries: cacheconfig.Current().RolePermission}

type Enum int

// i18nKey returns the stable translation key for the permission label.
func (receiver Enum) i18nKey() string {
	switch receiver {
	case Admin:
		return "permission.admin"
	case UserManager:
		return "permission.userManager"
	case TopicsManager:
		return "permission.topicsManager"
	case PageManager:
		return "permission.pageManager"
	case RoleManager:
		return "permission.roleManager"
	case SiteManager:
		return "permission.siteManager"
	case CourseManager:
		return "permission.courseManager"
	case RevealAnonymousIdentity:
		return "permission.revealAnonymousIdentity"
	}
	return ""
}

// Name returns the permission label in the fallback locale (zh). Prefer
// LocalizedName when a request locale is available.
func (receiver Enum) Name() string {
	return receiver.LocalizedName(i18n.Fallback)
}

// LocalizedName returns the permission label translated into lang.
func (receiver Enum) LocalizedName(lang string) string {
	key := receiver.i18nKey()
	if key == "" {
		return ""
	}
	return i18n.T(lang, key)
}

func (receiver Enum) Id() uint64 {
	return uint64(receiver)
}

const (
	Admin Enum = iota
	UserManager
	TopicsManager
	PageManager
	RoleManager
	SiteManager
	CourseManager
	RevealAnonymousIdentity // anonymous.identity.reveal requires an explicit grant.
)

func BuildOptions(lang string) []datastruct.Option[string, Enum] {
	return lo.Map(lo.RangeFrom(int(Admin), int(RevealAnonymousIdentity-Admin+1)), func(i int, _ int) datastruct.Option[string, Enum] {
		item := Enum(i)
		name := item.LocalizedName(lang)
		return datastruct.Option[string, Enum]{Name: name, Label: name, Value: item}
	})
}

func All() []Enum {
	return lo.Map(lo.RangeFrom(int(Admin), int(RevealAnonymousIdentity-Admin+1)), func(i int, _ int) Enum {
		return Enum(i)
	})
}

// GetPermissionByRoleId always reads current grants on shared Web and worker
// processes. A node must not keep a revoked grant for the standalone cache TTL.
func GetPermissionByRoleId(roleId uint64) []Enum {
	load := func() []Enum {
		ids := rolePermissionRs.GetPermissionIdsByRoleIds([]uint64{roleId})
		return lo.Map(ids, func(id uint64, _ int) Enum { return Enum(id) })
	}
	if cacheconfig.SharedState() {
		return load()
	}
	key := fmt.Sprintf("role_permission:%d", roleId)
	return rolePermissionCache.GetOrLoad(key, func() ([]Enum, error) {
		return load(), nil
	}, 10*time.Minute)
}

func InvalidateRole(roleId uint64) {
	rolePermissionCache.Delete(fmt.Sprintf("role_permission:%d", roleId))
}

// CheckRole 检查某人是否有某权限
func CheckRole(roleId uint64, permission Enum) bool {
	pList := GetPermissionByRoleId(roleId)
	if len(pList) == 0 {
		return false
	}
	return slices.Contains(pList, permission) || (permission != RevealAnonymousIdentity && slices.Contains(pList, Admin))
}

func CheckAnyRole(roleId uint64) bool {
	all := All()
	for _, item := range GetPermissionByRoleId(roleId) {
		if slices.Contains(all, item) {
			return true
		}
	}
	return false
}

// CheckRoleTx reads permission grants using the caller's transaction without the role cache.
func CheckRoleTx(tx *gorm.DB, roleID uint64, requested Enum) bool {
	var grants []rolePermissionRs.Entity
	if err := tx.Where("role_id = ?", roleID).Find(&grants).Error; err != nil {
		return false
	}
	for _, grant := range grants {
		if grant.PermissionId == requested.Id() || (requested != RevealAnonymousIdentity && grant.PermissionId == Admin.Id()) {
			return true
		}
	}
	return false
}
