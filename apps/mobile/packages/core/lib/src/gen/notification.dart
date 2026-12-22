import 'decoration.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import 'common.dart';
import 'topic.dart';

part 'notification.freezed.dart';
part 'notification.g.dart';

/// Account-wide presentation only; unread facts and delivery stay independent.
enum UnreadBadgeStyle {
  number,
  dot;

  static UnreadBadgeStyle parse(Object? value) =>
      value == 'dot' ? UnreadBadgeStyle.dot : UnreadBadgeStyle.number;
}

const notificationBadgeCategories = [
  'replies',
  'mentions',
  'likes',
  'following',
  'system',
];

class NotificationPreferences {
  const NotificationPreferences({
    this.badgeStyle = UnreadBadgeStyle.number,
    this.badgeCategories = notificationBadgeCategories,
  });
  final List<String> badgeCategories;
  final UnreadBadgeStyle badgeStyle;
  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    final style = json['badgeStyle'];
    if (style != 'number' && style != 'dot') {
      throw const FormatException('Invalid unread badge style');
    }
    final categories = json['badgeCategories'];
    if (json.containsKey('badgeCategories') &&
        (categories is! List ||
            categories.any((v) => !notificationBadgeCategories.contains(v)))) {
      throw const FormatException('Invalid unread badge categories');
    }
    return NotificationPreferences(
      badgeStyle: UnreadBadgeStyle.parse(style),
      badgeCategories: categories == null
          ? notificationBadgeCategories
          : List<String>.unmodifiable(categories as List),
    );
  }
  Map<String, dynamic> toJson() => {
    'badgeStyle': badgeStyle.name,
    'badgeCategories': badgeCategories,
  };
}

// review_pending links to the author's candidate; review_approved is human-only.
// review_rejected opens content management, with a server-masked subject snapshot.
@freezed
abstract class NotificationPayload with _$NotificationPayload {
  const factory NotificationPayload({
    required int id,
    required String eventType,
    required bool isRead,
    @Default(false) bool contentUnavailable,
    required String createdAt,
    required String title,
    required String content,
    required NotificationActorPayload actor,
    NotificationTopicPayload? topic,
    required NotificationInnerPayload payload,
  }) = _NotificationPayload;

  factory NotificationPayload.fromJson(Map<String, dynamic> json) =>
      _$NotificationPayloadFromJson(json);
}

@freezed
abstract class NotificationActorPayload with _$NotificationActorPayload {
  const factory NotificationActorPayload({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    required int id,
    String? kind,
    String? publicUid,
    String? profileUrl,
    required String username,
    String? nickname,
    String? avatarUrl,
  }) = _NotificationActorPayload;

  factory NotificationActorPayload.fromJson(Map<String, dynamic> json) =>
      _$NotificationActorPayloadFromJson(json);
}

@freezed
abstract class NotificationTopicPayload with _$NotificationTopicPayload {
  const factory NotificationTopicPayload({
    required int id,
    required String title,
    required String url,
  }) = _NotificationTopicPayload;

  factory NotificationTopicPayload.fromJson(Map<String, dynamic> json) =>
      _$NotificationTopicPayloadFromJson(json);
}

@freezed
abstract class NotificationInnerPayload with _$NotificationInnerPayload {
  const factory NotificationInnerPayload({
    String? title,
    String? content,
    String? templateKey,
    NotificationTemplateParams? templateParams,
    required int actorId,
    String? actorName,
    String? actorPersonaUid,
    @Default(false) bool hasDirectMention,
    int? topicId,
    int? postId,
    int? postNo,
    String? topicTitle,
    NotificationMetadata? metadata,
  }) = _NotificationInnerPayload;

  factory NotificationInnerPayload.fromJson(Map<String, dynamic> json) =>
      _$NotificationInnerPayloadFromJson(json);
}

@freezed
abstract class NotificationTemplateParams with _$NotificationTemplateParams {
  const factory NotificationTemplateParams({String? preview}) =
      _NotificationTemplateParams;

  factory NotificationTemplateParams.fromJson(Map<String, dynamic> json) =>
      _$NotificationTemplateParamsFromJson(json);
}

@freezed
abstract class NotificationMetadata with _$NotificationMetadata {
  const factory NotificationMetadata({
    String? followerName,
    String? badgeCode,
    String? badgeName,
    String? badgeIconUrl,
    String? profileUrl,
  }) = _NotificationMetadata;

  factory NotificationMetadata.fromJson(Map<String, dynamic> json) =>
      _$NotificationMetadataFromJson(json);
}

@freezed
abstract class NotificationListResponse with _$NotificationListResponse {
  const factory NotificationListResponse({
    required List<NotificationPayload> items,
    required int nextCursor,
    required bool hasNext,
    required int unreadCount,
  }) = _NotificationListResponse;

  factory NotificationListResponse.fromJson(Map<String, dynamic> json) =>
      _$NotificationListResponseFromJson(json);
}

@freezed
abstract class NotificationsPageProps with _$NotificationsPageProps {
  const factory NotificationsPageProps({
    required int total,
    required int unreadCount,
    required List<NotificationPayload> notifications,
    required PaginationPayload pagination,
  }) = _NotificationsPageProps;

  factory NotificationsPageProps.fromJson(Map<String, dynamic> json) =>
      _$NotificationsPagePropsFromJson(json);
}

@freezed
abstract class DraftPayload with _$DraftPayload {
  const factory DraftPayload({
    required int id,
    required String title,
    required String description,
    required String editUrl,
    required int replyCount,
    required int viewCount,
    required int processStatus,
    required String updatedAt,
    required String createdAt,
    required List<CategoryBriefPayload> categories,
  }) = _DraftPayload;

  factory DraftPayload.fromJson(Map<String, dynamic> json) =>
      _$DraftPayloadFromJson(json);
}

@freezed
abstract class DraftsPageProps with _$DraftsPageProps {
  const factory DraftsPageProps({
    required int total,
    required List<DraftPayload> drafts,
    required PaginationPayload pagination,
  }) = _DraftsPageProps;

  factory DraftsPageProps.fromJson(Map<String, dynamic> json) =>
      _$DraftsPagePropsFromJson(json);
}
