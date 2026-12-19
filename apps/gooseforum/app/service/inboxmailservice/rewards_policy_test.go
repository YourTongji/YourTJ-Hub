package inboxmailservice

import (
	"errors"
	"fmt"
	"testing"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/inboxmail"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
)

func TestArchivedBalancesAllowAdminHistoryOnly(t *testing.T) {
	t.Setenv("YOURTJ_REWARDS_POLICY", s.PolicyVersion)
	admin := Operator{id: 7, level: InboxMailRewardPublisher}
	publisher := Operator{id: 9, level: InboxMailPublisher}
	for _, key := range []string{"prestige", "points.current"} {
		for _, f := range admin.Options().Fields {
			if f.Key == key {
				t.Fatal("archived filter offered", key)
			}
		}
		spec := filter(fmt.Sprintf(`{"all":[{"field":"%s","op":"gte","value":1}]}`, key))
		if _, err := CompileAudience(spec, time.Now()); !errors.Is(err, ErrInvalidAudience) {
			t.Fatal("live filter accepted", err)
		}
		c := inboxmail.CampaignEntity{CreatedBy: 7, Audience: spec}
		if err := admin.canRead(c); err != nil {
			t.Fatal("cannot inspect old campaign", err)
		}
		if err := publisher.canRead(c); err == nil {
			t.Fatal("unprivileged audience inspection")
		}
	}
	bad := inboxmail.CampaignEntity{Audience: filter(`{"field":"password","op":"eq","value":1}`)}
	if err := admin.canRead(bad); err == nil {
		t.Fatal("unknown sensitive filter accepted")
	}
}
