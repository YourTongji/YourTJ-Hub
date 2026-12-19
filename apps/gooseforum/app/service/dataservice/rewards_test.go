package dataservice

import (
	"slices"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
)

func TestArchivedPrestigeDoesNotImportIntoRewards(t *testing.T) {
	setupDataTestDB(t)
	db := dbconnect.Connect()
	if err := db.AutoMigrate(xp.Models()...); err != nil {
		t.Fatal(err)
	}
	if err := db.Create(&users.EntityComplete{Username: "original", Email: "original@example.test", Prestige: 3100, IsActivated: 1}).Error; err != nil {
		t.Fatal(err)
	}
	t.Setenv("YOURTJ_REWARDS_POLICY", "")
	legacy, err := fetchExportRows("users", 0, 5)
	if err != nil || len(legacy) != 1 || legacy[0].Fields["prestige"] != int64(3100) {
		t.Fatal(err, legacy)
	}
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	got, err := fetchExportRows("users", 0, 5)
	if err != nil || len(got) != 1 {
		t.Fatal(err, len(got))
	}
	fields := got[0].Fields
	if fields["prestige"] != nil || fields["legacyPrestige"] != int64(3100) || fields["level"] != xpservice.LevelGreenTea {
		t.Fatal(fields)
	}
	headers := columnsForExport("users")
	if slices.Contains(headers, "prestige") || !slices.Contains(headers, "level") || !slices.Contains(headers, "legacyPrestige") {
		t.Fatal(headers)
	}
	var report ImportReport
	importUsers(db, []map[string]any{{"username": "copy", "email": "copy@example.test", "prestige": float64(200), "legacyPrestige": float64(3100), "level": float64(6), "experience": float64(30000), "balance": float64(900)}}, &report)
	var copyUser users.EntityComplete
	if err := db.Where("username=?", "copy").Take(&copyUser).Error; err != nil || report.Success != 1 || copyUser.Prestige != 0 {
		t.Fatal(err, report, copyUser.Prestige)
	}
	var count int64
	if err := db.Model(&xp.Entry{}).Where("user_id=?", copyUser.Id).Count(&count).Error; err != nil || count != 0 {
		t.Fatal(count, err)
	}
}
