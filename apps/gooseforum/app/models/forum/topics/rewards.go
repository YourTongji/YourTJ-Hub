package topics

import (
	"fmt"
	"strings"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// RewardInteractionTx uses the numeric actor and target, never the public
// persona. Undo/redo cannot mint a second slot, even on a different day.
func RewardInteractionTx(tx *gorm.DB, uid, topicID, postID uint64, kind string, active bool) error {
	if !economyconfig.Enabled() {
		return nil
	}
	kind = strings.TrimPrefix(kind, "post_")
	if kind != s.Like && kind != s.Bookmark {
		return nil
	}
	if active {
		// Hold a shared lock on the topic, first post and target until the fact
		// commits. A concurrent hide must observe and retract that fact.
		q := tx.Table("topics AS t").Select("t.id").
			Joins("JOIN posts AS first_post ON first_post.id = t.first_post_id AND first_post.topic_id = t.id").
			Where("t.id = ?", topicID).Where(ExportScopePredicate("t")).
			Where("first_post.deleted_at IS NULL AND first_post.process_status = ? AND first_post.visibility_status = ?", ProcessStatusNormal, VisibilityActive)
		if postID != 0 {
			q = q.Joins("JOIN posts AS p ON p.topic_id = t.id").
				Where("p.id = ? AND p.deleted_at IS NULL AND p.process_status = ? AND p.visibility_status = ? AND p.user_id <> ?", postID, ProcessStatusNormal, VisibilityActive, uid)
		} else {
			q = q.Where("t.user_id <> ?", uid)
		}
		var topic struct{ ID uint64 }
		if err := q.Clauses(clause.Locking{Strength: "SHARE"}).Limit(1).Find(&topic).Error; err != nil {
			return err
		}
		if topic.ID == 0 {
			return nil
		}
	}
	return rewardevent.RecordTx(tx, rewardevent.Fact{UserID: uid, TopicID: topicID, PostID: postID, Kind: kind, Source: fmt.Sprintf("%d:%d:%d", uid, topicID, postID), OccurredAt: time.Now()}, !active)
}
