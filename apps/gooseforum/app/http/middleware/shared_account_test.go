package middleware

import (
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/cacheconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rolePermissionRs"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/permission"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/userservice"
)

func TestPostgreSQLSharedAccountAndPermissionChanges(t *testing.T) {
	db := dbconnect.Connect()
	if err := db.AutoMigrate(&users.EntityComplete{}, &rolePermissionRs.Entity{}); err != nil {
		t.Fatal(err)
	}
	const uid, rid = uint64(990921), uint64(990922)
	cacheconfig.SetSharedState(true)
	t.Cleanup(func() {
		cacheconfig.SetSharedState(false)
		userservice.InvalidateUserInfoCache(uid)
		permission.InvalidateRole(rid)
		db.Unscoped().Where("role_id = ?", rid).Delete(&rolePermissionRs.Entity{})
		db.Unscoped().Delete(&users.EntityComplete{}, uid)
	})
	u := users.EntityComplete{Id: uid, Username: "replica-member", RoleId: rid, TokenVersion: 1}
	grant := rolePermissionRs.Entity{RoleId: rid, PermissionId: permission.Admin.Id(), Effective: 1}
	if err := db.Create(&u).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&grant).Error; err != nil {
		t.Fatal(err)
	}
	read := func(role, version uint64, admin bool) {
		t.Helper()
		info, ok, err := userservice.LookupSessionUser(t.Context(), uid)
		if err != nil || !ok || info.TokenVersion != version || info.RoleId != role {
			t.Errorf("session version/role %d/%d, want %d/%d, err %v", info.TokenVersion, info.RoleId, version, role, err)
		}
		if got, ok := userservice.GetUserRoleId(uid); !ok || got != role {
			t.Errorf("role %d, want %d", got, role)
		}
		if permission.CheckRole(rid, permission.Admin) != admin {
			t.Errorf("grant did not follow committed change, want admin=%v", admin)
		}
	}
	read(rid, 1, true)
	// Simulate writes committed by a different process without local cache hints.
	if err := db.Delete(&grant).Error; err != nil {
		t.Fatal(err)
	}
	if err := db.Model(&u).Updates(map[string]any{"role_id": 0, "token_version": 2}).Error; err != nil {
		t.Fatal(err)
	}
	read(0, 2, false)
}
