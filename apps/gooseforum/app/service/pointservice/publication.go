package pointservice

import (
	"errors"
	"fmt"
	"time"

	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/economyconfig"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/rewardevent"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	s "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/internal/settlement"
	"gorm.io/gorm"
)

// RewardPublicationTx commits a local reward with the content becoming public.
// The caller owns the publication transaction and its content locks. Reading
// through tx observes approval/status changes made earlier in that transaction.
// Existing source keys make a repeated approval or an old event harmless.
func RewardPublicationTx(tx *gorm.DB, topicID, postID uint64) error {
	var post posts.Entity
	if err := tx.Where("id = ? AND topic_id = ?", postID, topicID).Take(&post).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return nil
		}
		return err
	}
	var topic topics.Entity
	if err := tx.Take(&topic, topicID).Error; err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			return nil
		}
		return err
	}
	if topic.Status != 1 || topic.ProcessStatus != topics.ProcessStatusNormal ||
		topic.VisibilityStatus != topics.VisibilityActive || post.ProcessStatus != posts.ProcessStatusNormal ||
		post.VisibilityStatus != posts.VisibilityActive {
		return nil
	}
	if economyconfig.Enabled() {
		return recordPublicationTx(tx, topic, post)
	}
	if post.PostNo == 1 {
		if topic.TopicType == topics.TopicTypeWiki {
			return nil
		}
		return applyPointsTx(tx, topic.UserId, TopicPublishedReward, PointsActionTopicPublished,
			fmt.Sprintf("topic:%d", topicID), "")
	}
	return applyPointsTx(tx, post.UserId, PostCreatedReward, PointsActionPostCreated,
		fmt.Sprintf("post:%d", postID), "")
}

// Replaying a publication from the snapshot must not create a new reward,
// including for posts that were not that day's backfill source.
func recordPublicationTx(tx *gorm.DB, topic topics.Entity, post posts.Entity) error {
	if post.FirstPublicEstimated || post.PostNo < 1 {
		return nil
	}
	f := rewardevent.Fact{Kind: s.Reply, Source: fmt.Sprint(post.Id), TopicID: topic.Id, PostID: post.Id, UserID: post.UserId, OccurredAt: time.Now()}
	if post.PostNo == 1 {
		if topic.TopicType != topics.TopicTypeForum || topic.FirstPostId != post.Id || topic.UserId != post.UserId {
			return nil
		}
		f.Kind, f.Source, f.PostID = s.Topic, fmt.Sprint(topic.Id), 0
	} else {
		var visible int64
		if err := tx.Table("topics AS t").Where("t.id=?", topic.Id).Where(topics.FirstPostVisiblePredicate("t")).Count(&visible).Error; err != nil {
			return err
		}
		if visible == 0 {
			return nil
		}
	}
	// Legacy first approvals have no first_public_at. Their caller has
	// already checked for a published revision or prior public activity.
	if post.FirstPublicAt != nil {
		f.OccurredAt = *post.FirstPublicAt
	}
	var batch rewardevent.Batch
	if err := tx.Select("cutoff").Where("id=1 AND ready=? AND policy=?", true, s.PolicyVersion).Take(&batch).Error; err != nil {
		return err
	}
	if f.OccurredAt.Before(batch.Cutoff) {
		return nil
	}
	return rewardevent.RecordTx(tx, f, false)
}
