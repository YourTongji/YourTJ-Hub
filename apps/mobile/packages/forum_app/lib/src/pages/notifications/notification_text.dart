import 'package:core/core.dart';
import '../../../l10n/app_localizations.dart';

/// Same template/event semantics as Web NotificationsPage. Protocol keys are
/// never user-facing fallback copy; older literal titles remain supported.
(String, String) notificationText(
  NotificationPayload item,
  AppLocalizations l10n, {
  String Function(int id, String username)? displayName,
}) {
  String literal(String? value) => (value ?? '').trim();
  // Only title fields can contain unresolved protocol keys. Content, actor
  // names, previews and badges are user data, even when they use this prefix.
  String heading(String? value) {
    final text = literal(value);
    return text.startsWith('notifications.') ? '' : text;
  }

  final actor = notificationActorName(item, l10n, displayName: displayName);
  final key = item.payload.templateKey ?? '';
  final event = notificationEvent(item);
  final badge = literal(item.payload.metadata?.badgeName);
  final topic = literal(item.topic?.title ?? item.payload.topicTitle);
  final legacyTitle = [
    item.title,
    item.payload.title,
  ].map(heading).firstWhere((s) => s.isNotEmpty, orElse: () => '');
  final title =
      key.isEmpty && legacyTitle.isNotEmpty && !item.payload.hasDirectMention
      ? legacyTitle
      : switch (event) {
          'comment' =>
            topic.isEmpty
                ? l10n.notificationComment(actor)
                : l10n.notificationCommentTopic(actor, topic),
          'mention' =>
            topic.isEmpty
                ? l10n.notificationMention(actor)
                : l10n.notificationMentionTopic(actor, topic),
          'post_reply' => l10n.notificationPostReply(actor),
          'topic_post' =>
            topic.isEmpty
                ? l10n.notificationTopicPost(actor)
                : l10n.notificationTopicPostTopic(actor, topic),
          'follow' => l10n.notificationFollow(actor),
          'like' => l10n.notificationLike(actor),
          'repost' =>
            topic.isEmpty
                ? l10n.notificationRepost(actor)
                : l10n.notificationRepostTopic(actor, topic),
          'quote' =>
            topic.isEmpty
                ? l10n.notificationQuote(actor)
                : l10n.notificationQuoteTopic(actor, topic),
          'wiki_updated' =>
            topic.isEmpty
                ? l10n.notificationWikiUpdated
                : l10n.notificationWikiTopic(topic),
          // 人工审核结果(issue #975):无触发者,标题即结论,副标题为内容标题。
          // 申诉结论(#1114)复用这三种事件,按模板换成各自的结论文案。
          'review_pending' => switch (notificationAppeal(item)) {
            'appealSubmitted' => l10n.notificationAppealSubmitted,
            _ => l10n.notificationReviewPending,
          },
          'review_approved' => switch (notificationAppeal(item)) {
            'appealApproved' => l10n.notificationAppealApproved,
            _ => l10n.notificationReviewApproved,
          },
          'review_rejected' => switch (notificationAppeal(item)) {
            'appealRejected' => l10n.notificationAppealRejected,
            'appealStale' => l10n.notificationAppealStale,
            _ => l10n.notificationReviewRejected,
          },
          'badge' =>
            badge.isEmpty
                ? l10n.notificationBadgeUnnamed
                : l10n.notificationBadge(badge),
          _ =>
            [item.title, item.payload.title]
                .map(heading)
                .firstWhere(
                  (s) => s.isNotEmpty,
                  orElse: () => l10n.notificationNew,
                ),
        };
  if (item.contentUnavailable) {
    return (title, l10n.notificationContentUnavailable);
  }
  final isReview =
      event == 'review_pending' ||
      event == 'review_approved' ||
      event == 'review_rejected';
  // The server preserves the reviewed snapshot and redacts rejected subjects.
  // Legacy previews/live topic titles must not replace that snapshot.
  final subtitle = isReview
      ? literal(item.payload.topicTitle)
      : [
              item.content,
              item.payload.content,
              item.payload.templateParams?.preview,
              item.topic?.title,
              item.payload.topicTitle,
            ]
            .map(literal)
            .firstWhere((s) => s.isNotEmpty && s != title, orElse: () => '');
  final detail = switch (notificationAppeal(item)) {
    'appealSubmitted' => l10n.notificationAppealSubmittedDetail,
    'appealApproved' => l10n.notificationAppealApprovedDetail,
    'appealRejected' => l10n.notificationAppealRejectedDetail,
    'appealStale' => l10n.notificationAppealStaleDetail,
    _ => switch (event) {
      'review_pending' => l10n.notificationReviewPendingDetail,
      'review_rejected' => l10n.notificationReviewRejectedDetail,
      _ => '',
    },
  };
  if (detail.isNotEmpty) {
    return (title, [subtitle, detail].where((s) => s.isNotEmpty).join('\n'));
  }
  if (!isReview &&
      subtitle.isEmpty &&
      topic.isEmpty &&
      (item.topic?.id ?? item.payload.topicId ?? 0) > 0 &&
      event != 'wiki_updated' &&
      event != 'system') {
    return (title, l10n.contentReviewView);
  }
  return (title, subtitle);
}

/// Appeal outcome carried by a review notification (#1114), or '' when the
/// notice is an ordinary review result. Same rule as Web `appealNotice`:
/// older receipts are `review_pending` linking to content management.
String notificationAppeal(NotificationPayload item) {
  final key = item.payload.templateKey ?? '';
  const prefix = 'notifications.templates.';
  const appeals = {
    'appealSubmitted',
    'appealApproved',
    'appealRejected',
    'appealStale',
  };
  if (key.startsWith(prefix) &&
      appeals.contains(key.substring(prefix.length))) {
    return key.substring(prefix.length);
  }
  if (item.eventType == 'review_pending' &&
      item.payload.metadata?.profileUrl == '/settings?tab=content') {
    return 'appealSubmitted';
  }
  return '';
}

// List titles and icons follow the recipient event. Push copy may prefer a direct mention.
String notificationEvent(NotificationPayload item) =>
    switch (item.payload.templateKey ?? '') {
      'notifications.templates.comment' => 'comment',
      'notifications.templates.mention' => 'mention',
      'notifications.templates.postReply' => 'post_reply',
      'notifications.templates.topicPost' => 'topic_post',
      'notifications.templates.follow' => 'follow',
      'notifications.templates.badge' => 'badge',
      'notifications.templates.like' => 'like',
      'notifications.templates.repost' => 'repost',
      'notifications.templates.quote' => 'quote',
      'notifications.templates.wikiUpdated' => 'wiki_updated',
      'notifications.templates.reviewPending' => 'review_pending',
      'notifications.templates.reviewApproved' => 'review_approved',
      'notifications.templates.reviewRejected' => 'review_rejected',
      _ => item.eventType,
    };

String notificationActorName(
  NotificationPayload item,
  AppLocalizations l10n, {
  String Function(int id, String username)? displayName,
}) {
  final storedName =
      [
            item.actor.username,
            item.payload.actorName,
            item.payload.metadata?.followerName,
          ]
          .map((value) => (value ?? '').trim())
          .firstWhere(
            (value) => value.isNotEmpty,
            orElse: () => l10n.notificationSomeone,
          );
  // 备注名按 note(display name) 展示：当前昵称优先，缺省回退存储的用户名。
  final nickname = (item.actor.nickname ?? '').trim();
  final name = nickname.isNotEmpty ? nickname : storedName;
  return displayName?.call(item.actor.id, name) ?? name;
}
