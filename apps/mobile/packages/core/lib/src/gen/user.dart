import 'decoration.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import 'common.dart';
import 'topic.dart';

part 'user.freezed.dart';
part 'user.g.dart';

@freezed
abstract class UserCardPayload with _$UserCardPayload {
  const factory UserCardPayload({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    required int userId,
    required String username,
    required String nickname,
    required String avatarUrl,
    required String profileCoverUrl,
    required String bio,
    required String signature,
    required String websiteName,
    required String website,
    required int prestige,
    int? level,
    required Map<String, ExternalLinkPayload> externalInformation,
    required bool isAdmin,
    required int topicCount,
    required int replyCount,
    required int likeReceivedCount,
    required int likeGivenCount,
    required int followerCount,
    required int followingCount,
    required int collectionCount,
    required bool isOnline,
    required bool isFollowing,
    // viewer 视角：当前登录者与对方双向关注（issue #1320）。旧后端缺键时按 false。
    @Default(false) bool isMutualFollowing,
    required bool isSelf,
    @Default(false) bool isAccountClosed,
    // 容错：旧后端（< 2026-09-06 修复）对无徽章用户序列化 badges 为 null
    // （违反 TS 契约），defaultValue 对显式 null 与缺键均生效。
    List<UserBadgePayload>? displayBadges,
    @JsonKey(defaultValue: []) required List<UserBadgePayload> badges,
    UserBadgePayload? wornBadge,
    required String lastActiveTime,
    required String createdAt,
  }) = _UserCardPayload;

  factory UserCardPayload.fromJson(Map<String, dynamic> json) =>
      _$UserCardPayloadFromJson(json);
}

@freezed
abstract class ExternalLinkPayload with _$ExternalLinkPayload {
  const factory ExternalLinkPayload({String? link}) = _ExternalLinkPayload;

  factory ExternalLinkPayload.fromJson(Map<String, dynamic> json) =>
      _$ExternalLinkPayloadFromJson(json);
}

@freezed
abstract class UserActivityPayload with _$UserActivityPayload {
  const factory UserActivityPayload({
    bool? liked,
    bool? bookmarked,
    int? likeCount,
    required int id,
    required int action,
    required String subjectType,
    required int subjectId,
    required String contentPreview,
    required String url,
    required String label,
    required String createdAt,
  }) = _UserActivityPayload;

  factory UserActivityPayload.fromJson(Map<String, dynamic> json) =>
      _$UserActivityPayloadFromJson(json);
}

@freezed
abstract class UserReplyPayload with _$UserReplyPayload {
  const factory UserReplyPayload({
    bool? liked,
    bool? bookmarked,
    int? likeCount,
    required int id,
    required int topicId,
    required int postNo,
    required String url,
    required String excerpt,
    required String createdAt,
    required String topicTitle,
    UserBriefPayload? parentAuthor,
    @Default('') String parentExcerpt,
    @Default('') String parentCreatedAt,
    int? parentPostNo,
    @Default(0) int topicReplyCount,
    @Default(0) int topicViewCount,
  }) = _UserReplyPayload;

  factory UserReplyPayload.fromJson(Map<String, dynamic> json) =>
      _$UserReplyPayloadFromJson(json);
}

@freezed
abstract class UserLikePayload with _$UserLikePayload {
  const factory UserLikePayload({
    UserBriefPayload? author,
    String? excerpt,
    String? thumbnailUrl,
    required int id,
    required int topicId,
    required String title,
    required String url,
    required String likedAt,
  }) = _UserLikePayload;

  factory UserLikePayload.fromJson(Map<String, dynamic> json) =>
      _$UserLikePayloadFromJson(json);
}

@freezed
abstract class UserBookmarkPayload with _$UserBookmarkPayload {
  const factory UserBookmarkPayload({
    UserBriefPayload? author,
    String? thumbnailUrl,
    required int id,
    required String type,
    required int topicId,
    int? postId,
    int? postNo,
    required String title,
    String? excerpt,
    required String url,
    required String bookmarkedAt,
  }) = _UserBookmarkPayload;

  factory UserBookmarkPayload.fromJson(Map<String, dynamic> json) =>
      _$UserBookmarkPayloadFromJson(json);
}

@freezed
abstract class UserConnectionPayload with _$UserConnectionPayload {
  const factory UserConnectionPayload({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    required int id,
    required String username,
    required String nickname,
    required String avatarUrl,
    required String bio,
    required String url,
    bool? isFollowing,
    // viewer 视角：双向关注（issue #1320）。
    bool? isMutualFollowing,
    @Default(false) bool isSelf,
  }) = _UserConnectionPayload;

  factory UserConnectionPayload.fromJson(Map<String, dynamic> json) =>
      _$UserConnectionPayloadFromJson(json);
}

@freezed
abstract class UserRepostPayload with _$UserRepostPayload {
  const factory UserRepostPayload({
    required int id,
    required TopicPayload topic,
    required String repostedAt,
  }) = _UserRepostPayload;

  factory UserRepostPayload.fromJson(Map<String, dynamic> json) =>
      _$UserRepostPayloadFromJson(json);
}

@freezed
abstract class UserProfileProps with _$UserProfileProps {
  const factory UserProfileProps({
    required UserCardPayload user,
    required String section,
    required String activityTab,
    required List<TabItemPayload> tabs,
    // 容错：旧后端（< 2026-09-06 修复）在 summary 等非 activity 区块把
    // activityTabs 序列化为 null（违反 TS 契约），defaultValue 对显式 null
    // 与缺键均生效；后端源头修复见 payload.go buildUserProfileActivityTabs。
    @JsonKey(defaultValue: []) required List<TabItemPayload> activityTabs,
    required PaginationPayload pagination,
    @JsonKey(defaultValue: []) required List<UserBadgePayload> badges,
    required List<TopicPayload> topics,
    @JsonKey(defaultValue: []) @Default([]) List<UserRepostPayload> reposts,
    required List<UserActivityPayload> activities,
    @JsonKey(defaultValue: []) @Default([]) List<UserReplyPayload> replies,
    required List<UserLikePayload> likes,
    required List<UserBookmarkPayload> bookmarks,
    required List<UserConnectionPayload> following,
    required List<UserConnectionPayload> followers,
    required bool isOwnProfile,
    @Default(false) bool canManageAgent,
    required bool canMessage,
    required bool canFollow,
    required String messageUrl,
    required String settingsUrl,

    /// issue #1124: server-resolved section visibility. Servers without
    /// profile privacy omit it, and every section is then public.
    @Default(UserProfileVisibilityPayload())
    UserProfileVisibilityPayload visibility,
  }) = _UserProfileProps;

  factory UserProfileProps.fromJson(Map<String, dynamic> json) =>
      _$UserProfilePropsFromJson(json);
}

@freezed
abstract class SettingsUserPayload with _$SettingsUserPayload {
  const factory SettingsUserPayload({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    required int id,
    required String username,
    required String email,

    /// issue #678：两阶段换绑暂存邮箱；空 = 无进行中的换绑。
    /// 旧后端 payload 无此字段，默认空串。
    @Default('') String pendingEmail,
    required String nickname,
    required String locale,
    required String avatarUrl,
    required String profileCoverUrl,
    required String bio,
    required String signature,
    required String websiteName,
    required String website,
    required int prestige,
    int? level,
    required String createdAt,
    required Map<String, ExternalLinkPayload> externalInformation,
    required String wornBadgeCode,
    List<UserBadgePayload>? displayBadges,
    required List<UserBadgePayload> badges,
    required List<UserBadgePayload> wearableBadges,
    UserBadgePayload? wornBadge,
  }) = _SettingsUserPayload;

  factory SettingsUserPayload.fromJson(Map<String, dynamic> json) =>
      _$SettingsUserPayloadFromJson(json);
}

@freezed
abstract class SettingsStatsPayload with _$SettingsStatsPayload {
  const factory SettingsStatsPayload({
    required int topicCount,
    required int replyCount,
    required int followerCount,
    required int followingCount,
    required int likeReceivedCount,
    required int likeGivenCount,
    required int collectionCount,
    required String createdAt,
  }) = _SettingsStatsPayload;

  factory SettingsStatsPayload.fromJson(Map<String, dynamic> json) =>
      _$SettingsStatsPayloadFromJson(json);
}

@freezed
abstract class SettingsPageProps with _$SettingsPageProps {
  const factory SettingsPageProps({
    required SettingsUserPayload user,
    @Default(false) bool googleOAuthReady,
    @Default(false) bool appleOAuthReady,

    /// issue #530：无邮箱 OAuth 绑定账号可走 set-password 首次设密（服务端门禁）。
    @Default(false) bool canSetPassword,
    required SettingsStatsPayload stats,
    required List<TabItemPayload> tabs,
  }) = _SettingsPageProps;

  factory SettingsPageProps.fromJson(Map<String, dynamic> json) =>
      _$SettingsPagePropsFromJson(json);
}

@freezed
abstract class PrivateNotePayload with _$PrivateNotePayload {
  const factory PrivateNotePayload({
    required int targetUserId,
    required String username,
    required String note,
  }) = _PrivateNotePayload;
  factory PrivateNotePayload.fromJson(Map<String, dynamic> json) =>
      _$PrivateNotePayloadFromJson(json);
}

@freezed
abstract class PrivateNotesPayload with _$PrivateNotesPayload {
  const factory PrivateNotesPayload({
    required int ownerId,
    required List<PrivateNotePayload> notes,
  }) = _PrivateNotesPayload;
  factory PrivateNotesPayload.fromJson(Map<String, dynamic> json) =>
      _$PrivateNotesPayloadFromJson(json);
}

/// One profile section as the server resolved it for the current viewer
/// (issue #1124). Hidden sections arrive with empty lists and no cursor.
class ProfileSectionVisibilityPayload {
  const ProfileSectionVisibilityPayload({
    this.visible = true,
    this.reason,
    this.audience,
  });

  final bool visible;

  /// Why the section is hidden: `signin`, `followers`, `mutual` or `private`.
  final String? reason;

  /// Owner only: who else can see the section.
  final String? audience;

  factory ProfileSectionVisibilityPayload.fromJson(Map<String, dynamic> json) =>
      ProfileSectionVisibilityPayload(
        visible: json['visible'] as bool? ?? true,
        reason: json['reason'] as String?,
        audience: json['audience'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'visible': visible,
    if (reason != null) 'reason': reason,
    if (audience != null) 'audience': audience,
  };

  @override
  bool operator ==(Object other) =>
      other is ProfileSectionVisibilityPayload &&
      other.visible == visible &&
      other.reason == reason &&
      other.audience == audience;

  @override
  int get hashCode => Object.hash(visible, reason, audience);
}

class UserProfileVisibilityPayload {
  const UserProfileVisibilityPayload({
    this.profileTopics = const ProfileSectionVisibilityPayload(),
    this.profileActivity = const ProfileSectionVisibilityPayload(),
    this.profileLikes = const ProfileSectionVisibilityPayload(),
    this.followingList = const ProfileSectionVisibilityPayload(),
    this.followersList = const ProfileSectionVisibilityPayload(),
  });

  final ProfileSectionVisibilityPayload profileTopics;
  final ProfileSectionVisibilityPayload profileActivity;
  final ProfileSectionVisibilityPayload profileLikes;
  final ProfileSectionVisibilityPayload followingList;
  final ProfileSectionVisibilityPayload followersList;

  factory UserProfileVisibilityPayload.fromJson(Map<String, dynamic> json) {
    ProfileSectionVisibilityPayload section(String key) {
      final value = json[key];
      return value is Map<String, dynamic>
          ? ProfileSectionVisibilityPayload.fromJson(value)
          : const ProfileSectionVisibilityPayload();
    }

    return UserProfileVisibilityPayload(
      profileTopics: section('profileTopics'),
      profileActivity: section('profileActivity'),
      profileLikes: section('profileLikes'),
      followingList: section('followingList'),
      followersList: section('followersList'),
    );
  }

  Map<String, dynamic> toJson() => {
    'profileTopics': profileTopics.toJson(),
    'profileActivity': profileActivity.toJson(),
    'profileLikes': profileLikes.toJson(),
    'followingList': followingList.toJson(),
    'followersList': followersList.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is UserProfileVisibilityPayload &&
      other.profileTopics == profileTopics &&
      other.profileActivity == profileActivity &&
      other.profileLikes == profileLikes &&
      other.followingList == followingList &&
      other.followersList == followersList;

  @override
  int get hashCode => Object.hash(
    profileTopics,
    profileActivity,
    profileLikes,
    followingList,
    followersList,
  );
}

/// Who may see each profile section, keyed like the API fields. Mirrors
/// users.PrivacyAudiences on the server, which rejects anything else.
const Map<String, List<String>> profilePrivacyAudiences = {
  'profileTopics': ['everyone', 'members', 'followers', 'mutual', 'self'],
  'profileActivity': ['everyone', 'members', 'followers', 'mutual', 'self'],
  'profileLikes': ['everyone', 'followers', 'self'],
  'followingList': ['everyone', 'followers', 'mutual', 'self'],
  'followersList': ['everyone', 'followers', 'mutual', 'self'],
};

/// The owner's saved profile privacy settings (`/api/user/privacy-settings`).
class UserPrivacySettingsPayload {
  const UserPrivacySettingsPayload(
    this.audiences, {
    this.chatMessagePolicy = 'everyone',
  });

  final String chatMessagePolicy;

  /// Section key → audience, for every key in [profilePrivacyAudiences].
  final Map<String, String> audiences;

  factory UserPrivacySettingsPayload.fromJson(Map<String, dynamic> json) =>
      UserPrivacySettingsPayload({
        for (final key in profilePrivacyAudiences.keys)
          key: json[key] as String,
      }, chatMessagePolicy: json['chatMessagePolicy'] as String? ?? 'everyone');

  String audienceOf(String section) => audiences[section]!;
}

/// Owner-scoped block list. No reverse relationship is exposed.
class UserBlocksPayload {
  const UserBlocksPayload({required this.ownerId, required this.blocks});
  final int ownerId;
  final List<BlockedUserPayload> blocks;
  factory UserBlocksPayload.fromJson(Map<String, dynamic> json) =>
      UserBlocksPayload(
        ownerId: (json['ownerId'] as num).toInt(),
        blocks: (json['blocks'] as List)
            .map(
              (item) =>
                  BlockedUserPayload.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
      );
}

class BlockedUserPayload {
  const BlockedUserPayload({
    required this.targetUserId,
    required this.username,
  });
  final int targetUserId;
  final String username;
  factory BlockedUserPayload.fromJson(Map<String, dynamic> json) =>
      BlockedUserPayload(
        targetUserId: (json['targetUserId'] as num).toInt(),
        username: json['username'] as String,
      );
}
