package economyservice

import (
	"strings"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/decoration"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userBadges"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userPoints"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/userStatistics"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/users"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/xp"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/service/xpservice"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
)

func TestMigrationPreview(t *testing.T)           { assertCutover(t, false) }
func TestPostgreSQLMigrationPreview(t *testing.T) { assertCutover(t, true) }

func cutoverFixture(t *testing.T, pg bool) *Service {
	t.Helper()
	svc := stores(t, pg)
	db := svc.DB
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	if err := db.AutoMigrate(append(xp.Models(), &posts.Entity{}, &topics.Entity{}, &userStatistics.Entity{}, &userBadges.Entity{}, &userPoints.Entity{}, &rewardevent.Batch{}, &rewardevent.Snapshot{}, &rewardevent.Fact{})...); err != nil {
		t.Fatal(err)
	}
	if err := xpservice.EnsureInitialRules(t.Context(), db); err != nil {
		t.Fatal(err)
	}
	return svc
}

func assertCutover(t *testing.T, pg bool) {
	ctx := t.Context()
	svc := cutoverFixture(t, pg)
	db := svc.DB
	at := time.Date(2026, 12, 16, 16, 0, 0, 0, time.UTC)
	prior := at.Add(-time.Hour)

	if err := db.Table("users").Where("id = ?", 7).UpdateColumns(map[string]any{"created_at": prior, "prestige": 360}).Error; err != nil {
		t.Fatal(err)
	}
	for _, row := range []any{
		&users.EntityComplete{Id: 8, Username: "bot", Email: "b@example.test", ActorType: users.ActorTypeBot, Prestige: 9000, CreatedAt: prior},
		&users.EntityComplete{Id: 9, Username: "inactive", Email: "i@example.test", CreatedAt: at.AddDate(-1, 0, 0)},
		&userStatistics.Entity{UserId: 7, LastActiveTime: prior},
		&userPoints.Entity{UserId: 7, CurrentPoints: 190},
		&userPoints.Entity{UserId: 9, CurrentPoints: -5},
		&userBadges.Entity{UserId: 7, BadgeCode: "sponsor", GrantedAt: prior},
		&topics.Entity{Id: 100, FirstPostId: 101, UserId: 7, FirstPublicAt: &prior, Status: 1},
		&posts.Entity{Id: 101, TopicId: 100, UserId: 7, PostNo: 1, FirstPublicAt: &prior, IsAnonymous: true},
		&posts.Entity{Id: 102, TopicId: 100, UserId: 7, PostNo: 2, FirstPublicAt: &prior},
		&posts.Entity{Id: 103, TopicId: 100, UserId: 7, PostNo: 3, FirstPublicAt: &prior},
		&posts.Entity{Id: 104, TopicId: 100, UserId: 7, PostNo: 4, FirstPublicAt: &prior, FirstPublicEstimated: true},
	} {
		if err := db.Create(row).Error; err != nil {
			t.Fatal(err)
		}
	}
	report, err := svc.Preview(ctx, at)
	if err != nil || report.AfterCutoff != 0 || report.Accounts != 2 || report.Bots != 1 || report.Negative != 1 || report.Sponsors != 1 || report.Initial != 360 || report.Compensation != 175 || report.SkippedDates != 1 || report.XP != 265 || report.Levels[2] != 1 || report.Levels[1] != 1 {
		t.Fatal(report, err)
	}
	var n int64
	if err := db.Model(&xp.Entry{}).Count(&n).Error; err != nil || n != 0 {
		t.Fatal("preview changed XP")
	}
	if err := svc.Stage(ctx, at, strings.Repeat("a", 64), 7); err == nil {
		t.Fatal("unreviewed snapshot accepted")
	}
	if err := db.Model(&rewardevent.Batch{}).Count(&n).Error; err != nil || n != 0 {
		t.Fatal(err, n)
	}
	for range 2 {
		if err := svc.Stage(ctx, at, report.Digest, 7); err != nil {
			t.Fatal(err)
		}
		if err := svc.Resume(ctx, report.Digest); err != nil {
			t.Fatal(err)
		}
	}
	check := func(want int64) {
		xpNow, err := xpservice.NewWithPolicy(db, svc.Security).CurrentBalance(ctx, 7)
		if err != nil || xpNow != want {
			t.Fatal(xpNow, err)
		}
		credit, err := svc.Credit(ctx, s.CreditRequest{Action: s.Statement, UserID: 7})
		if err != nil || credit.Balance != 360 {
			t.Fatal(credit, err)
		}
	}
	check(265)
	if err := db.Model(&decoration.Entitlement{}).Where("user_id = ? AND code = ?", 7, s.Supporter).Count(&n).Error; err != nil || n != 1 {
		t.Fatal(n, err)
	}
	if err := db.Model(&userBadges.Entity{}).Where("user_id = ? AND badge_code = ?", 7, "sponsor").Count(&n).Error; err != nil || n != 1 {
		t.Fatal("sponsor badge changed")
	}
	if err := rewardevent.WithdrawTopicTx(db, 100, 7); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.Drain(ctx, 20); err != nil {
		t.Fatal(err)
	}
	check(250)
	var baseline rewardevent.Fact
	if err := db.Where("source=?", "baseline:7").Take(&baseline).Error; err != nil {
		t.Fatal(err)
	}
	if err := rewardevent.WithdrawFactTx(db, baseline.ID); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.Drain(ctx, 20); err != nil {
		t.Fatal("correcting the XP baseline must never withdraw opening Credit", err)
	}
	check(0)
	if err := db.Model(&rewardevent.Fact{}).Where("user_id=? AND status=? AND credit_status=?", 7, rewardevent.Done, s.Opening).Count(&n).Error; err != nil || n != 3 {
		t.Fatal("opening facts", n, err)
	}
}

func TestBackfillUsesFirstAndLastActivity(t *testing.T)           { assertHistoryWindow(t, false) }
func TestPostgreSQLBackfillUsesFirstAndLastActivity(t *testing.T) { assertHistoryWindow(t, true) }

func assertHistoryWindow(t *testing.T, pg bool) {
	ctx := t.Context()
	svc := cutoverFixture(t, pg)
	db := svc.DB
	cutoff := time.Date(2026, 12, 16, 4, 0, 0, 0, time.UTC)
	boundary := cutoff.AddDate(0, 0, -90)
	topic := boundary.AddDate(0, 0, -1)
	// Same Shanghai day. The first reply is outside the activity window,
	// but the later one is inside. Their stored local times sort backwards.
	first := boundary.Add(-time.Hour).In(time.FixedZone("CST", 8*3600))
	last := boundary.Add(time.Hour)
	tie := first.UTC()

	if err := db.Table("users").Where("id = ?", 7).UpdateColumn("created_at", topic).Error; err != nil {
		t.Fatal(err)
	}
	for _, row := range []any{
		&topics.Entity{Id: 100, FirstPostId: 101, UserId: 7, FirstPublicAt: &topic, Status: 1},
		&posts.Entity{Id: 101, TopicId: 100, UserId: 7, PostNo: 1, FirstPublicAt: &topic},
		&posts.Entity{Id: 102, TopicId: 100, UserId: 7, PostNo: 2, FirstPublicAt: &last},
		&posts.Entity{Id: 103, TopicId: 100, UserId: 7, PostNo: 3, FirstPublicAt: &first},
		&posts.Entity{Id: 104, TopicId: 100, UserId: 7, PostNo: 4, FirstPublicAt: &tie},
	} {
		if err := db.Create(row).Error; err != nil {
			t.Fatal(err)
		}
	}
	report, err := svc.Preview(ctx, cutoff)
	if err != nil {
		t.Fatal(err)
	}
	if report.XP != 265 || report.Levels[2] != 1 {
		t.Errorf("expected one topic, one reply and active baseline, got %+v", report)
	}
	if err := svc.Stage(ctx, cutoff, report.Digest, 7); err != nil {
		t.Fatal(err)
	}
	var reply rewardevent.Fact
	if err := db.Where("kind = ?", s.Reply).Take(&reply).Error; err != nil || reply.Source != "reply:103" || !reply.OccurredAt.Equal(first) {
		t.Errorf("wrong first reply %q at %s: %v", reply.Source, reply.OccurredAt, err)
	}
	var snapshot rewardevent.Snapshot
	if err := db.Take(&snapshot, 7).Error; err != nil || snapshot.Activity == nil || !snapshot.Activity.Equal(last) {
		t.Errorf("last activity %v: %v", snapshot.Activity, err)
	}
	if err := svc.Resume(ctx, report.Digest); err != nil {
		t.Fatal(err)
	}
	engine := xpservice.NewWithPolicy(db, svc.Security)
	for _, tc := range []struct {
		id   uint64
		want int64
	}{{102, 265}, {104, 265}, {103, 260}, {103, 260}} {
		if err := rewardevent.WithdrawReplyTx(db, tc.id, 7); err != nil {
			t.Fatal(err)
		}
		if _, err := svc.Drain(ctx, 20); err != nil {
			t.Fatal(err)
		}
		if got, err := engine.CurrentBalance(ctx, 7); err != nil || got != tc.want {
			t.Fatalf("withdrawal of reply %d: got %d XP, want %d: %v", tc.id, got, tc.want, err)
		}
	}
}
