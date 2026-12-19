package topicpolicyservice

import (
	"context"

	db "github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/bundles/connect/dbconnect"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/posts"
	"github.com/YourTongji/YourTJ-Hub/apps/gooseforum/app/models/forum/topics"
	"gorm.io/gorm"
)

// The private account ID remains the authority even when the topic is rendered
// under a persona. No owner ID or qualifying reply ID is added to page data.
func ownsQuestion(actorID uint64, topic *topics.Entity, first *posts.Entity) bool {
	return actorID != 0 && topic != nil && first != nil && actorID == topic.UserId &&
		topic.TopicType == topics.TopicTypeForum && topic.Status == 1 &&
		topic.ProcessStatus == topics.ProcessStatusNormal && !topic.DeletedAt.Valid &&
		topic.VisibilityStatus == topics.VisibilityActive && topic.RetentionStatus != topics.RetentionPurged &&
		first.Id == topic.FirstPostId && first.TopicId == topic.Id && first.PostNo == 1 &&
		first.ContentType == posts.ContentTypeQuestion && !first.DeletedAt.Valid &&
		first.ProcessStatus == posts.ProcessStatusNormal && first.VisibilityStatus == posts.VisibilityActive &&
		first.RetentionStatus != posts.RetentionPurged
}

// CanSetSolved is a viewer-only hint. Only a question owner needs an extra
// lookup, and it must cover replies outside the loaded post window.
func CanSetSolved(ctx context.Context, actorID uint64, topic *topics.Entity, first *posts.Entity) bool {
	if !ownsQuestion(actorID, topic, first) {
		return false
	}
	if topic.Solved {
		return true
	}
	ok, err := posts.HasPublicPeerReplyTx(db.ConnectContext(ctx), topic.Id, actorID)
	return err == nil && ok
}

// SetSolved sets the requested state rather than toggling it. A retry does
// not undo a successful write. A later deletion cannot prevent reopening.
func SetSolved(ctx context.Context, topicID, actorID uint64, solved bool) (topic topics.Entity, err error) {
	err = db.ConnectContext(ctx).Transaction(func(tx *gorm.DB) error {
		var readErr error
		topic, readErr = topics.GetForUpdateTx(tx, topicID)
		if readErr != nil {
			return readErr
		}
		if actorID == 0 || topic.UserId != actorID {
			return ErrSettingDenied
		}
		first, err := posts.GetCurrentTx(tx, topic.FirstPostId)
		if err != nil {
			return err
		}
		if !ownsQuestion(actorID, &topic, &first) {
			return ErrSettingDenied
		}
		if topic.Solved == solved {
			return nil
		}
		if solved {
			ok, err := posts.HasPublicPeerReplyTx(tx, topic.Id, actorID)
			if err != nil {
				return err
			}
			if !ok {
				return ErrSettingDenied
			}
		}
		if err := topics.SetSolvedTx(tx, topic.Id, solved); err != nil {
			return err
		}
		topic.Solved = solved
		return nil
	})
	return
}
