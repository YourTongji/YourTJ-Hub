package reports

import (
	"fmt"
	"testing"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
)

func TestRewardRequiresConfirmedReportAndCommitsWithDecision(t *testing.T) {
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	conn := db.Connect()
	if err := conn.AutoMigrate(&Entity{}, &rewardevent.Fact{}); err != nil {
		t.Fatal(err)
	}
	const reporter = 793101
	t.Cleanup(func() {
		conn.Where("reporter_id=?", reporter).Delete(&Entity{})
		conn.Where("user_id=?", reporter).Delete(&rewardevent.Fact{})
	})
	for i, decision := range []struct {
		status, resolution string
		actor              uint64
	}{
		{StatusRejected, ResolutionIgnored, 8},
		{StatusResolved, ResolutionBanned, reporter},
		{StatusResolved, ResolutionBanned, 8},
	} {
		report, ok, err := CreateOpen(Entity{TargetType: TargetTopic, TargetId: uint64(3308 + i), ReporterId: reporter, Reason: ReasonSpam})
		if err != nil || !ok {
			t.Fatal(ok, err)
		}
		tx := conn.Begin()
		changed, err := UpdateStatusIfOpenTx(tx, report.Id, decision.status, decision.resolution, decision.actor)
		if rollback := tx.Rollback().Error; err != nil || rollback != nil || !changed {
			t.Fatal(changed, err, rollback)
		}
		var n int64
		if err := conn.Model(&rewardevent.Fact{}).Where("user_id=?", reporter).Count(&n).Error; err != nil || n != 0 {
			t.Fatal(err, n)
		}
		changed, err = UpdateStatusIfOpen(report.Id, decision.status, decision.resolution, decision.actor)
		if err != nil || !changed {
			t.Fatal(changed, err)
		}
		if done, err := UpdateStatusIfOpen(report.Id, StatusResolved, ResolutionBanned, 9); err != nil || done {
			t.Fatal(done, err)
		}
		var facts []rewardevent.Fact
		if err := conn.Where("user_id=?", reporter).Find(&facts).Error; err != nil {
			t.Fatal(err)
		}
		if i < 2 && len(facts) != 0 || i == 2 && (len(facts) != 1 || facts[0].Source != fmt.Sprintf("%s:%d", s.Report, report.Id)) {
			t.Fatal(facts)
		}
	}
}
