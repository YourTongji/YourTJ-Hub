package eventhandlers

import (
	"github.com/ThreeDotsLabs/watermill/components/cqrs"
)

// Handlers 返回所有事件处理器
func Handlers() []cqrs.EventHandler {
	return []cqrs.EventHandler{
		cqrs.NewEventHandler("CommentCreatedHandler", handleCommentCreated),
		cqrs.NewEventHandler("PostUpdatedHandler", handlePostUpdated),
		cqrs.NewEventHandler("TopicMentionPublishedHandler", handleTopicMentionPublished),
		cqrs.NewEventHandler("TopicQuotePublishedHandler", handleTopicQuotePublished),
		cqrs.NewEventHandler("EditedQuotePublishedHandler", handleEditedQuotePublished),
		cqrs.NewEventHandler("UserFollowedHandler", handleUserFollowed),
		cqrs.NewEventHandler("PostLikedHandler", handlePostLiked),
		cqrs.NewEventHandler("TopicRepostedHandler", handleTopicReposted),
		cqrs.NewEventHandler("TopicPublishedHandler", handleTopicPublished),
		cqrs.NewEventHandler("TopicUpdatedHandler", handleTopicUpdated),
		cqrs.NewEventHandler("TopicDeletedHandler", handleTopicDeleted),
		cqrs.NewEventHandler("ContentDeletedHandler", handleContentDeleted),
		cqrs.NewEventHandler("ContentRestoredHandler", handleContentRestored),
		cqrs.NewEventHandler("LLMSTopicPublishedHandler", handleLLMSTopicPublished),
		cqrs.NewEventHandler("LLMSTopicUpdatedHandler", handleLLMSTopicUpdated),
		cqrs.NewEventHandler("LLMSTopicDeletedHandler", handleLLMSTopicDeleted),
		cqrs.NewEventHandler("LLMSCommentCreatedHandler", handleLLMSCommentCreated),
		cqrs.NewEventHandler("LLMSCategoryUpdatedHandler", handleLLMSCategoryUpdated),
		cqrs.NewEventHandler("LLMSCategoryDeletedHandler", handleLLMSCategoryDeleted),
		cqrs.NewEventHandler("UserSearchIndexUpdatedHandler", handleUserSearchIndexUpdated),
		cqrs.NewEventHandler("UserSignUpSearchIndexHandler", handleUserSignUpSearchIndex),
		cqrs.NewEventHandler("InboxMailUserSignUpHandler", handleInboxMailSignUp),
		cqrs.NewEventHandler("CategorySearchIndexUpdatedHandler", handleCategorySearchIndexUpdated),
		cqrs.NewEventHandler("CategorySearchIndexDeletedHandler", handleCategorySearchIndexDeleted),
		cqrs.NewEventHandler("PointTopicPublishedHandler", handlePointTopicPublished),
		cqrs.NewEventHandler("PointCommentCreatedHandler", handlePointCommentCreated),
		cqrs.NewEventHandler("UserLastActiveUpdatedHandler", handleUserLastActiveUpdated),

		// 用户行为记录处理器
		cqrs.NewEventHandler("ActivitySignUpHandler", handleActivitySignUp),
		cqrs.NewEventHandler("ActivityPostHandler", handleActivityPost),
		cqrs.NewEventHandler("ActivityLikeHandler", handleActivityLike),
		cqrs.NewEventHandler("ActivityFollowHandler", handleActivityFollow),
		cqrs.NewEventHandler("ActivityReplyHandler", handleActivityReply),

		// 每日统计处理器
		cqrs.NewEventHandler("StatsSignUpHandler", handleStatsSignUp),
		cqrs.NewEventHandler("StatsPostHandler", handleStatsPost),
		cqrs.NewEventHandler("StatsReplyHandler", handleStatsReply),

		// 徽章自动授予处理器
		cqrs.NewEventHandler("BadgePostHandler", handleBadgePost),
		cqrs.NewEventHandler("BadgeCommentHandler", handleBadgeComment),
		cqrs.NewEventHandler("BadgeLikeHandler", handleBadgeLike),
		cqrs.NewEventHandler("BadgeFollowHandler", handleBadgeFollow),

		// HTTP 事件通知
		cqrs.NewEventHandler("HttpNotifyTopicPublishedHandler", handleHttpNotifyTopicPublished),
		cqrs.NewEventHandler("HttpNotifyTopicUpdatedHandler", handleHttpNotifyTopicUpdated),
		cqrs.NewEventHandler("HttpNotifyCommentCreatedHandler", handleHttpNotifyCommentCreated),
		cqrs.NewEventHandler("HttpNotifyUserSignUpHandler", handleHttpNotifyUserSignUp),
		cqrs.NewEventHandler("HttpNotifyReportCreatedHandler", handleHttpNotifyReportCreated),
		cqrs.NewEventHandler("HttpNotifyReviewRequestedHandler", handleHttpNotifyReviewRequested),
		cqrs.NewEventHandler("HttpNotifyAppealSubmittedHandler", handleHttpNotifyAppealSubmitted),
	}
}
