package topicpolicyservice

import (
	"context"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"gorm.io/gorm"
)

// IsMarkableQuestion reports whether the persisted public rows describe a live
// forum question. Payload builders use it to expose per-floor checkboxes from
// the published state, never from a pending first-post preview.
func IsMarkableQuestion(topic *topics.Entity, first *posts.Entity) bool {
	return topic != nil && first != nil &&
		topic.TopicType == topics.TopicTypeForum && topic.Status == 1 &&
		topic.ProcessStatus == topics.ProcessStatusNormal && !topic.DeletedAt.Valid &&
		topic.VisibilityStatus == topics.VisibilityActive && topic.RetentionStatus != topics.RetentionPurged &&
		first.Id == topic.FirstPostId && first.TopicId == topic.Id && first.PostNo == 1 &&
		first.ContentType == posts.ContentTypeQuestion && !first.DeletedAt.Valid &&
		first.ProcessStatus == posts.ProcessStatusNormal && first.VisibilityStatus == posts.VisibilityActive &&
		first.RetentionStatus != posts.RetentionPurged
}

// The private account ID remains the authority even when the topic is rendered
// under a persona. No owner ID or qualifying reply ID is added to page data.
func ownsQuestion(actorID uint64, topic *topics.Entity, first *posts.Entity) bool {
	return actorID != 0 && topic != nil && actorID == topic.UserId && IsMarkableQuestion(topic, first)
}

func postEligibleForSolution(ownerID uint64, post *posts.Entity) bool {
	return post != nil && post.PostNo > 1 && post.UserId > 0 && post.UserId != ownerID &&
		!post.DeletedAt.Valid && post.ProcessStatus == posts.ProcessStatusNormal &&
		post.VisibilityStatus == posts.VisibilityActive && post.RetentionStatus != posts.RetentionPurged
}

// CanMarkSolution is a viewer-only hint per floor: only the question owner can
// check or clear a public reply written by a different account.
func CanMarkSolution(actorID, ownerID uint64, post *posts.Entity) bool {
	return actorID != 0 && actorID == ownerID && postEligibleForSolution(ownerID, post)
}

// SetPostSolution marks or clears one reply floor as a solution. Several floors
// may be marked at once. The returned topic carries the recomputed solved flag:
// true while at least one visible solution floor remains. A retry of the
// current state succeeds without writing.
func SetPostSolution(ctx context.Context, postID, actorID uint64, solution bool) (topic topics.Entity, solved bool, err error) {
	err = db.ConnectContext(ctx).Transaction(func(tx *gorm.DB) error {
		var probe struct {
			Id      uint64
			TopicId uint64
		}
		if readErr := tx.Session(&gorm.Session{NewDB: true}).Table("posts").
			Select("id, topic_id").Where("id = ?", postID).Take(&probe).Error; readErr != nil {
			return readErr
		}
		var readErr error
		topic, readErr = topics.GetForUpdateTx(tx, probe.TopicId)
		if readErr != nil {
			return readErr
		}
		first, readErr := posts.GetCurrentTx(tx, topic.FirstPostId)
		if readErr != nil {
			return readErr
		}
		if !ownsQuestion(actorID, &topic, &first) {
			return ErrSettingDenied
		}
		post, readErr := posts.GetUnscopedTx(tx, postID)
		if readErr != nil {
			return readErr
		}
		if !postEligibleForSolution(actorID, &post) {
			return ErrSettingDenied
		}
		if post.IsSolution != solution {
			if err := posts.SetSolutionTx(tx, post.Id, solution); err != nil {
				return err
			}
		}
		solved, readErr = posts.TopicHasVisibleSolutionTx(tx, topic.Id)
		if readErr != nil {
			return readErr
		}
		if topic.Solved != solved {
			if err := topics.SetSolvedTx(tx, topic.Id, solved); err != nil {
				return err
			}
			topic.Solved = solved
		}
		return nil
	})
	return
}
