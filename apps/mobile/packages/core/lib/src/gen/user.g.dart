// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$UserCardPayloadImpl _$$UserCardPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$UserCardPayloadImpl(
  decoration: UserDecoration.parse(json['decoration']),
  userId: (json['userId'] as num).toInt(),
  username: json['username'] as String,
  nickname: json['nickname'] as String,
  avatarUrl: json['avatarUrl'] as String,
  profileCoverUrl: json['profileCoverUrl'] as String,
  bio: json['bio'] as String,
  signature: json['signature'] as String,
  websiteName: json['websiteName'] as String,
  website: json['website'] as String,
  prestige: (json['prestige'] as num).toInt(),
  level: (json['level'] as num?)?.toInt(),
  externalInformation: (json['externalInformation'] as Map<String, dynamic>)
      .map(
        (k, e) => MapEntry(
          k,
          ExternalLinkPayload.fromJson(e as Map<String, dynamic>),
        ),
      ),
  isAdmin: json['isAdmin'] as bool,
  topicCount: (json['topicCount'] as num).toInt(),
  replyCount: (json['replyCount'] as num).toInt(),
  likeReceivedCount: (json['likeReceivedCount'] as num).toInt(),
  likeGivenCount: (json['likeGivenCount'] as num).toInt(),
  followerCount: (json['followerCount'] as num).toInt(),
  followingCount: (json['followingCount'] as num).toInt(),
  collectionCount: (json['collectionCount'] as num).toInt(),
  isOnline: json['isOnline'] as bool,
  isFollowing: json['isFollowing'] as bool,
  isMutualFollowing: json['isMutualFollowing'] as bool? ?? false,
  isSelf: json['isSelf'] as bool,
  isAccountClosed: json['isAccountClosed'] as bool? ?? false,
  displayBadges: (json['displayBadges'] as List<dynamic>?)
      ?.map((e) => UserBadgePayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  badges:
      (json['badges'] as List<dynamic>?)
          ?.map((e) => UserBadgePayload.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  wornBadge: json['wornBadge'] == null
      ? null
      : UserBadgePayload.fromJson(json['wornBadge'] as Map<String, dynamic>),
  lastActiveTime: json['lastActiveTime'] as String,
  createdAt: json['createdAt'] as String,
);

Map<String, dynamic> _$$UserCardPayloadImplToJson(
  _$UserCardPayloadImpl instance,
) => <String, dynamic>{
  'decoration': instance.decoration,
  'userId': instance.userId,
  'username': instance.username,
  'nickname': instance.nickname,
  'avatarUrl': instance.avatarUrl,
  'profileCoverUrl': instance.profileCoverUrl,
  'bio': instance.bio,
  'signature': instance.signature,
  'websiteName': instance.websiteName,
  'website': instance.website,
  'prestige': instance.prestige,
  'level': instance.level,
  'externalInformation': instance.externalInformation,
  'isAdmin': instance.isAdmin,
  'topicCount': instance.topicCount,
  'replyCount': instance.replyCount,
  'likeReceivedCount': instance.likeReceivedCount,
  'likeGivenCount': instance.likeGivenCount,
  'followerCount': instance.followerCount,
  'followingCount': instance.followingCount,
  'collectionCount': instance.collectionCount,
  'isOnline': instance.isOnline,
  'isFollowing': instance.isFollowing,
  'isMutualFollowing': instance.isMutualFollowing,
  'isSelf': instance.isSelf,
  'isAccountClosed': instance.isAccountClosed,
  'displayBadges': instance.displayBadges,
  'badges': instance.badges,
  'wornBadge': instance.wornBadge,
  'lastActiveTime': instance.lastActiveTime,
  'createdAt': instance.createdAt,
};

_$ExternalLinkPayloadImpl _$$ExternalLinkPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$ExternalLinkPayloadImpl(link: json['link'] as String?);

Map<String, dynamic> _$$ExternalLinkPayloadImplToJson(
  _$ExternalLinkPayloadImpl instance,
) => <String, dynamic>{'link': instance.link};

_$UserActivityPayloadImpl _$$UserActivityPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$UserActivityPayloadImpl(
  liked: json['liked'] as bool?,
  bookmarked: json['bookmarked'] as bool?,
  likeCount: (json['likeCount'] as num?)?.toInt(),
  id: (json['id'] as num).toInt(),
  action: (json['action'] as num).toInt(),
  subjectType: json['subjectType'] as String,
  subjectId: (json['subjectId'] as num).toInt(),
  contentPreview: json['contentPreview'] as String,
  url: json['url'] as String,
  label: json['label'] as String,
  createdAt: json['createdAt'] as String,
);

Map<String, dynamic> _$$UserActivityPayloadImplToJson(
  _$UserActivityPayloadImpl instance,
) => <String, dynamic>{
  'liked': instance.liked,
  'bookmarked': instance.bookmarked,
  'likeCount': instance.likeCount,
  'id': instance.id,
  'action': instance.action,
  'subjectType': instance.subjectType,
  'subjectId': instance.subjectId,
  'contentPreview': instance.contentPreview,
  'url': instance.url,
  'label': instance.label,
  'createdAt': instance.createdAt,
};

_$UserReplyPayloadImpl _$$UserReplyPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$UserReplyPayloadImpl(
  liked: json['liked'] as bool?,
  bookmarked: json['bookmarked'] as bool?,
  likeCount: (json['likeCount'] as num?)?.toInt(),
  id: (json['id'] as num).toInt(),
  topicId: (json['topicId'] as num).toInt(),
  postNo: (json['postNo'] as num).toInt(),
  url: json['url'] as String,
  excerpt: json['excerpt'] as String,
  createdAt: json['createdAt'] as String,
  topicTitle: json['topicTitle'] as String,
  parentAuthor: json['parentAuthor'] == null
      ? null
      : UserBriefPayload.fromJson(json['parentAuthor'] as Map<String, dynamic>),
  parentExcerpt: json['parentExcerpt'] as String? ?? '',
  parentCreatedAt: json['parentCreatedAt'] as String? ?? '',
  parentPostNo: (json['parentPostNo'] as num?)?.toInt(),
  topicReplyCount: (json['topicReplyCount'] as num?)?.toInt() ?? 0,
  topicViewCount: (json['topicViewCount'] as num?)?.toInt() ?? 0,
);

Map<String, dynamic> _$$UserReplyPayloadImplToJson(
  _$UserReplyPayloadImpl instance,
) => <String, dynamic>{
  'liked': instance.liked,
  'bookmarked': instance.bookmarked,
  'likeCount': instance.likeCount,
  'id': instance.id,
  'topicId': instance.topicId,
  'postNo': instance.postNo,
  'url': instance.url,
  'excerpt': instance.excerpt,
  'createdAt': instance.createdAt,
  'topicTitle': instance.topicTitle,
  'parentAuthor': instance.parentAuthor,
  'parentExcerpt': instance.parentExcerpt,
  'parentCreatedAt': instance.parentCreatedAt,
  'parentPostNo': instance.parentPostNo,
  'topicReplyCount': instance.topicReplyCount,
  'topicViewCount': instance.topicViewCount,
};

_$UserLikePayloadImpl _$$UserLikePayloadImplFromJson(
  Map<String, dynamic> json,
) => _$UserLikePayloadImpl(
  author: json['author'] == null
      ? null
      : UserBriefPayload.fromJson(json['author'] as Map<String, dynamic>),
  excerpt: json['excerpt'] as String?,
  thumbnailUrl: json['thumbnailUrl'] as String?,
  id: (json['id'] as num).toInt(),
  topicId: (json['topicId'] as num).toInt(),
  title: json['title'] as String,
  url: json['url'] as String,
  likedAt: json['likedAt'] as String,
);

Map<String, dynamic> _$$UserLikePayloadImplToJson(
  _$UserLikePayloadImpl instance,
) => <String, dynamic>{
  'author': instance.author,
  'excerpt': instance.excerpt,
  'thumbnailUrl': instance.thumbnailUrl,
  'id': instance.id,
  'topicId': instance.topicId,
  'title': instance.title,
  'url': instance.url,
  'likedAt': instance.likedAt,
};

_$UserBookmarkPayloadImpl _$$UserBookmarkPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$UserBookmarkPayloadImpl(
  author: json['author'] == null
      ? null
      : UserBriefPayload.fromJson(json['author'] as Map<String, dynamic>),
  thumbnailUrl: json['thumbnailUrl'] as String?,
  id: (json['id'] as num).toInt(),
  type: json['type'] as String,
  topicId: (json['topicId'] as num).toInt(),
  postId: (json['postId'] as num?)?.toInt(),
  postNo: (json['postNo'] as num?)?.toInt(),
  title: json['title'] as String,
  excerpt: json['excerpt'] as String?,
  url: json['url'] as String,
  bookmarkedAt: json['bookmarkedAt'] as String,
);

Map<String, dynamic> _$$UserBookmarkPayloadImplToJson(
  _$UserBookmarkPayloadImpl instance,
) => <String, dynamic>{
  'author': instance.author,
  'thumbnailUrl': instance.thumbnailUrl,
  'id': instance.id,
  'type': instance.type,
  'topicId': instance.topicId,
  'postId': instance.postId,
  'postNo': instance.postNo,
  'title': instance.title,
  'excerpt': instance.excerpt,
  'url': instance.url,
  'bookmarkedAt': instance.bookmarkedAt,
};

_$UserConnectionPayloadImpl _$$UserConnectionPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$UserConnectionPayloadImpl(
  decoration: UserDecoration.parse(json['decoration']),
  id: (json['id'] as num).toInt(),
  username: json['username'] as String,
  nickname: json['nickname'] as String,
  avatarUrl: json['avatarUrl'] as String,
  bio: json['bio'] as String,
  url: json['url'] as String,
  isFollowing: json['isFollowing'] as bool?,
  isMutualFollowing: json['isMutualFollowing'] as bool?,
  isSelf: json['isSelf'] as bool? ?? false,
);

Map<String, dynamic> _$$UserConnectionPayloadImplToJson(
  _$UserConnectionPayloadImpl instance,
) => <String, dynamic>{
  'decoration': instance.decoration,
  'id': instance.id,
  'username': instance.username,
  'nickname': instance.nickname,
  'avatarUrl': instance.avatarUrl,
  'bio': instance.bio,
  'url': instance.url,
  'isFollowing': instance.isFollowing,
  'isMutualFollowing': instance.isMutualFollowing,
  'isSelf': instance.isSelf,
};

_$UserRepostPayloadImpl _$$UserRepostPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$UserRepostPayloadImpl(
  id: (json['id'] as num).toInt(),
  topic: TopicPayload.fromJson(json['topic'] as Map<String, dynamic>),
  repostedAt: json['repostedAt'] as String,
);

Map<String, dynamic> _$$UserRepostPayloadImplToJson(
  _$UserRepostPayloadImpl instance,
) => <String, dynamic>{
  'id': instance.id,
  'topic': instance.topic,
  'repostedAt': instance.repostedAt,
};

_$UserProfilePropsImpl _$$UserProfilePropsImplFromJson(
  Map<String, dynamic> json,
) => _$UserProfilePropsImpl(
  user: UserCardPayload.fromJson(json['user'] as Map<String, dynamic>),
  section: json['section'] as String,
  activityTab: json['activityTab'] as String,
  tabs: (json['tabs'] as List<dynamic>)
      .map((e) => TabItemPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  activityTabs:
      (json['activityTabs'] as List<dynamic>?)
          ?.map((e) => TabItemPayload.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  pagination: PaginationPayload.fromJson(
    json['pagination'] as Map<String, dynamic>,
  ),
  badges:
      (json['badges'] as List<dynamic>?)
          ?.map((e) => UserBadgePayload.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  topics: (json['topics'] as List<dynamic>)
      .map((e) => TopicPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  reposts:
      (json['reposts'] as List<dynamic>?)
          ?.map((e) => UserRepostPayload.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  activities: (json['activities'] as List<dynamic>)
      .map((e) => UserActivityPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  replies:
      (json['replies'] as List<dynamic>?)
          ?.map((e) => UserReplyPayload.fromJson(e as Map<String, dynamic>))
          .toList() ??
      [],
  likes: (json['likes'] as List<dynamic>)
      .map((e) => UserLikePayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  bookmarks: (json['bookmarks'] as List<dynamic>)
      .map((e) => UserBookmarkPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  following: (json['following'] as List<dynamic>)
      .map((e) => UserConnectionPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  followers: (json['followers'] as List<dynamic>)
      .map((e) => UserConnectionPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  isOwnProfile: json['isOwnProfile'] as bool,
  canManageAgent: json['canManageAgent'] as bool? ?? false,
  canMessage: json['canMessage'] as bool,
  canFollow: json['canFollow'] as bool,
  messageUrl: json['messageUrl'] as String,
  settingsUrl: json['settingsUrl'] as String,
  visibility: json['visibility'] == null
      ? const UserProfileVisibilityPayload()
      : UserProfileVisibilityPayload.fromJson(
          json['visibility'] as Map<String, dynamic>,
        ),
);

Map<String, dynamic> _$$UserProfilePropsImplToJson(
  _$UserProfilePropsImpl instance,
) => <String, dynamic>{
  'user': instance.user,
  'section': instance.section,
  'activityTab': instance.activityTab,
  'tabs': instance.tabs,
  'activityTabs': instance.activityTabs,
  'pagination': instance.pagination,
  'badges': instance.badges,
  'topics': instance.topics,
  'reposts': instance.reposts,
  'activities': instance.activities,
  'replies': instance.replies,
  'likes': instance.likes,
  'bookmarks': instance.bookmarks,
  'following': instance.following,
  'followers': instance.followers,
  'isOwnProfile': instance.isOwnProfile,
  'canManageAgent': instance.canManageAgent,
  'canMessage': instance.canMessage,
  'canFollow': instance.canFollow,
  'messageUrl': instance.messageUrl,
  'settingsUrl': instance.settingsUrl,
  'visibility': instance.visibility,
};

_$SettingsUserPayloadImpl _$$SettingsUserPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$SettingsUserPayloadImpl(
  decoration: UserDecoration.parse(json['decoration']),
  id: (json['id'] as num).toInt(),
  username: json['username'] as String,
  email: json['email'] as String,
  pendingEmail: json['pendingEmail'] as String? ?? '',
  nickname: json['nickname'] as String,
  locale: json['locale'] as String,
  avatarUrl: json['avatarUrl'] as String,
  profileCoverUrl: json['profileCoverUrl'] as String,
  bio: json['bio'] as String,
  signature: json['signature'] as String,
  websiteName: json['websiteName'] as String,
  website: json['website'] as String,
  prestige: (json['prestige'] as num).toInt(),
  level: (json['level'] as num?)?.toInt(),
  createdAt: json['createdAt'] as String,
  externalInformation: (json['externalInformation'] as Map<String, dynamic>)
      .map(
        (k, e) => MapEntry(
          k,
          ExternalLinkPayload.fromJson(e as Map<String, dynamic>),
        ),
      ),
  wornBadgeCode: json['wornBadgeCode'] as String,
  displayBadges: (json['displayBadges'] as List<dynamic>?)
      ?.map((e) => UserBadgePayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  badges: (json['badges'] as List<dynamic>)
      .map((e) => UserBadgePayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  wearableBadges: (json['wearableBadges'] as List<dynamic>)
      .map((e) => UserBadgePayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  wornBadge: json['wornBadge'] == null
      ? null
      : UserBadgePayload.fromJson(json['wornBadge'] as Map<String, dynamic>),
);

Map<String, dynamic> _$$SettingsUserPayloadImplToJson(
  _$SettingsUserPayloadImpl instance,
) => <String, dynamic>{
  'decoration': instance.decoration,
  'id': instance.id,
  'username': instance.username,
  'email': instance.email,
  'pendingEmail': instance.pendingEmail,
  'nickname': instance.nickname,
  'locale': instance.locale,
  'avatarUrl': instance.avatarUrl,
  'profileCoverUrl': instance.profileCoverUrl,
  'bio': instance.bio,
  'signature': instance.signature,
  'websiteName': instance.websiteName,
  'website': instance.website,
  'prestige': instance.prestige,
  'level': instance.level,
  'createdAt': instance.createdAt,
  'externalInformation': instance.externalInformation,
  'wornBadgeCode': instance.wornBadgeCode,
  'displayBadges': instance.displayBadges,
  'badges': instance.badges,
  'wearableBadges': instance.wearableBadges,
  'wornBadge': instance.wornBadge,
};

_$SettingsStatsPayloadImpl _$$SettingsStatsPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$SettingsStatsPayloadImpl(
  topicCount: (json['topicCount'] as num).toInt(),
  replyCount: (json['replyCount'] as num).toInt(),
  followerCount: (json['followerCount'] as num).toInt(),
  followingCount: (json['followingCount'] as num).toInt(),
  likeReceivedCount: (json['likeReceivedCount'] as num).toInt(),
  likeGivenCount: (json['likeGivenCount'] as num).toInt(),
  collectionCount: (json['collectionCount'] as num).toInt(),
  createdAt: json['createdAt'] as String,
);

Map<String, dynamic> _$$SettingsStatsPayloadImplToJson(
  _$SettingsStatsPayloadImpl instance,
) => <String, dynamic>{
  'topicCount': instance.topicCount,
  'replyCount': instance.replyCount,
  'followerCount': instance.followerCount,
  'followingCount': instance.followingCount,
  'likeReceivedCount': instance.likeReceivedCount,
  'likeGivenCount': instance.likeGivenCount,
  'collectionCount': instance.collectionCount,
  'createdAt': instance.createdAt,
};

_$SettingsPagePropsImpl _$$SettingsPagePropsImplFromJson(
  Map<String, dynamic> json,
) => _$SettingsPagePropsImpl(
  user: SettingsUserPayload.fromJson(json['user'] as Map<String, dynamic>),
  googleOAuthReady: json['googleOAuthReady'] as bool? ?? false,
  appleOAuthReady: json['appleOAuthReady'] as bool? ?? false,
  canSetPassword: json['canSetPassword'] as bool? ?? false,
  stats: SettingsStatsPayload.fromJson(json['stats'] as Map<String, dynamic>),
  tabs: (json['tabs'] as List<dynamic>)
      .map((e) => TabItemPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$$SettingsPagePropsImplToJson(
  _$SettingsPagePropsImpl instance,
) => <String, dynamic>{
  'user': instance.user,
  'googleOAuthReady': instance.googleOAuthReady,
  'appleOAuthReady': instance.appleOAuthReady,
  'canSetPassword': instance.canSetPassword,
  'stats': instance.stats,
  'tabs': instance.tabs,
};

_$PrivateNotePayloadImpl _$$PrivateNotePayloadImplFromJson(
  Map<String, dynamic> json,
) => _$PrivateNotePayloadImpl(
  targetUserId: (json['targetUserId'] as num).toInt(),
  username: json['username'] as String,
  note: json['note'] as String,
);

Map<String, dynamic> _$$PrivateNotePayloadImplToJson(
  _$PrivateNotePayloadImpl instance,
) => <String, dynamic>{
  'targetUserId': instance.targetUserId,
  'username': instance.username,
  'note': instance.note,
};

_$PrivateNotesPayloadImpl _$$PrivateNotesPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$PrivateNotesPayloadImpl(
  ownerId: (json['ownerId'] as num).toInt(),
  notes: (json['notes'] as List<dynamic>)
      .map((e) => PrivateNotePayload.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$$PrivateNotesPayloadImplToJson(
  _$PrivateNotesPayloadImpl instance,
) => <String, dynamic>{'ownerId': instance.ownerId, 'notes': instance.notes};
