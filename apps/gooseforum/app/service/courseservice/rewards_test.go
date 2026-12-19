package courseservice

import (
	"fmt"
	"testing"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
)

func TestRewardPerOfferingSurvivesAnonymousReviewRecreation(t *testing.T) {
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	_, offering := setupReviewTest(t)
	conn := dbconnect.Connect()
	if err := conn.AutoMigrate(&rewardevent.Fact{}); err != nil {
		t.Fatal(err)
	}
	const actor = 1001
	t.Cleanup(func() { conn.Where("user_id=?", actor).Delete(&rewardevent.Fact{}) })
	input := CreateReviewInput{OfferingId: offering, Rating: 5, Content: "老师讲得很好", IsAnonymous: true}
	review, err := CreateReview(actor, input)
	if err != nil || review.Author.Kind != "anonymous" {
		t.Fatal(err, review.Author.Kind)
	}
	check := func(revoked bool) {
		t.Helper()
		var facts []rewardevent.Fact
		if err := conn.Where("user_id=?", actor).Find(&facts).Error; err != nil || len(facts) != 1 {
			t.Fatal(err, len(facts))
		}
		if f := facts[0]; f.Source != fmt.Sprintf("%s:%d:%d", s.Course, actor, offering) || (f.RevokedAt != nil) != revoked || revoked && f.Revision != 2 {
			t.Fatal(f)
		}
	}
	check(false)
	for _, hidden := range []bool{true, false} {
		if err := conn.Transaction(func(tx *gorm.DB) error { _, err := SetReviewVisibilityTx(tx, review.Id, hidden); return err }); err != nil {
			t.Fatal(err)
		}
		check(true)
	}
	if err := DeleteReview(actor, review.Id); err != nil {
		t.Fatal(err)
	}
	if _, err := CreateReview(actor, input); err != nil {
		t.Fatal(err)
	}
	check(true)
}
