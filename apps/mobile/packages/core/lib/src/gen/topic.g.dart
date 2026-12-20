// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'topic.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$UserBriefPayloadImpl _$$UserBriefPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$UserBriefPayloadImpl(
  decoration: UserDecoration.parse(json['decoration']),
  id: (json['id'] as num).toInt(),
  kind: json['kind'] as String?,
  publicUid: json['publicUid'] as String?,
  profileUrl: json['profileUrl'] as String?,
  username: json['username'] as String,
  nickname: json['nickname'] as String?,
  avatarUrl: json['avatarUrl'] as String,
  wornBadge: json['wornBadge'] == null
      ? null
      : UserBadgePayload.fromJson(json['wornBadge'] as Map<String, dynamic>),
);

Map<String, dynamic> _$$UserBriefPayloadImplToJson(
  _$UserBriefPayloadImpl instance,
) => <String, dynamic>{
  'decoration': instance.decoration,
  'id': instance.id,
  'kind': instance.kind,
  'publicUid': instance.publicUid,
  'profileUrl': instance.profileUrl,
  'username': instance.username,
  'nickname': instance.nickname,
  'avatarUrl': instance.avatarUrl,
  'wornBadge': instance.wornBadge,
};

_$BadgePayloadImpl _$$BadgePayloadImplFromJson(Map<String, dynamic> json) =>
    _$BadgePayloadImpl(
      code: json['code'] as String,
      type: json['type'] as String,
      grantMode: json['grantMode'] as String,
      name: json['name'] as String,
      description: json['description'] as String,
      iconType: json['iconType'] as String,
      iconKey: json['iconKey'] as String,
      iconUrl: json['iconUrl'] as String,
      color: json['color'] as String,
      level: json['level'] as String,
      isEnabled: json['isEnabled'] as bool,
      isWearable: json['isWearable'] as bool,
      sortOrder: (json['sortOrder'] as num).toInt(),
    );

Map<String, dynamic> _$$BadgePayloadImplToJson(_$BadgePayloadImpl instance) =>
    <String, dynamic>{
      'code': instance.code,
      'type': instance.type,
      'grantMode': instance.grantMode,
      'name': instance.name,
      'description': instance.description,
      'iconType': instance.iconType,
      'iconKey': instance.iconKey,
      'iconUrl': instance.iconUrl,
      'color': instance.color,
      'level': instance.level,
      'isEnabled': instance.isEnabled,
      'isWearable': instance.isWearable,
      'sortOrder': instance.sortOrder,
    };

_$UserBadgePayloadImpl _$$UserBadgePayloadImplFromJson(
  Map<String, dynamic> json,
) => _$UserBadgePayloadImpl(
  code: json['code'] as String,
  type: json['type'] as String,
  grantMode: json['grantMode'] as String,
  name: json['name'] as String,
  description: json['description'] as String,
  iconType: json['iconType'] as String,
  iconKey: json['iconKey'] as String,
  iconUrl: json['iconUrl'] as String,
  color: json['color'] as String,
  level: json['level'] as String,
  isEnabled: json['isEnabled'] as bool,
  isWearable: json['isWearable'] as bool,
  sortOrder: (json['sortOrder'] as num).toInt(),
  source: json['source'] as String,
  reason: json['reason'] as String,
  grantedAt: json['grantedAt'] as String,
);

Map<String, dynamic> _$$UserBadgePayloadImplToJson(
  _$UserBadgePayloadImpl instance,
) => <String, dynamic>{
  'code': instance.code,
  'type': instance.type,
  'grantMode': instance.grantMode,
  'name': instance.name,
  'description': instance.description,
  'iconType': instance.iconType,
  'iconKey': instance.iconKey,
  'iconUrl': instance.iconUrl,
  'color': instance.color,
  'level': instance.level,
  'isEnabled': instance.isEnabled,
  'isWearable': instance.isWearable,
  'sortOrder': instance.sortOrder,
  'source': instance.source,
  'reason': instance.reason,
  'grantedAt': instance.grantedAt,
};

_$CategoryBriefPayloadImpl _$$CategoryBriefPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$CategoryBriefPayloadImpl(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  url: json['url'] as String,
  color: json['color'] as String,
);

Map<String, dynamic> _$$CategoryBriefPayloadImplToJson(
  _$CategoryBriefPayloadImpl instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'url': instance.url,
  'color': instance.color,
};

_$QuotedTopicPayloadImpl _$$QuotedTopicPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$QuotedTopicPayloadImpl(
  id: (json['id'] as num).toInt(),
  title: json['title'] as String?,
  description: json['description'] as String?,
  url: json['url'] as String?,
  author: json['author'] == null
      ? null
      : UserBriefPayload.fromJson(json['author'] as Map<String, dynamic>),
  images: (json['images'] as List<dynamic>?)?.map((e) => e as String).toList(),
  createdAt: json['createdAt'] as String?,
  contentType: (json['contentType'] as num?)?.toInt(),
  solved: json['solved'] as bool? ?? false,
  unavailable: json['unavailable'] as bool? ?? false,
);

Map<String, dynamic> _$$QuotedTopicPayloadImplToJson(
  _$QuotedTopicPayloadImpl instance,
) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'description': instance.description,
  'url': instance.url,
  'author': instance.author,
  'images': instance.images,
  'createdAt': instance.createdAt,
  'contentType': instance.contentType,
  'solved': instance.solved,
  'unavailable': instance.unavailable,
};

_$TopicPayloadImpl _$$TopicPayloadImplFromJson(Map<String, dynamic> json) =>
    _$TopicPayloadImpl(
      feedTrace: json['feedTrace'] as String?,
      feedPosition: (json['feedPosition'] as num?)?.toInt(),
      feedReason: json['feedReason'] as String?,
      id: (json['id'] as num).toInt(),
      title: json['title'] as String,
      description: json['description'] as String,
      contentType: (json['contentType'] as num?)?.toInt() ?? 3,
      solved: json['solved'] as bool? ?? false,
      firstImageUrl: json['firstImageUrl'] as String?,
      images: (json['images'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList(),
      imageMetadata: (json['imageMetadata'] as List<dynamic>?)
          ?.map(
            (e) =>
                TopicImageMetadataPayload.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      url: json['url'] as String,
      author: UserBriefPayload.fromJson(json['author'] as Map<String, dynamic>),
      participants: (json['participants'] as List<dynamic>)
          .map((e) => UserBriefPayload.fromJson(e as Map<String, dynamic>))
          .toList(),
      categories: (json['categories'] as List<dynamic>)
          .map((e) => CategoryBriefPayload.fromJson(e as Map<String, dynamic>))
          .toList(),
      replyCount: (json['replyCount'] as num).toInt(),
      viewCount: (json['viewCount'] as num).toInt(),
      likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
      repostCount: (json['repostCount'] as num?)?.toInt() ?? 0,
      pinWeight: (json['pinWeight'] as num).toInt(),
      processStatus: (json['processStatus'] as num).toInt(),
      activityText: json['activityText'] as String,
      lastUpdateTime: json['lastUpdateTime'] as String,
      unseen: json['unseen'] as bool?,
      liked: json['liked'] as bool?,
      bookmarked: json['bookmarked'] as bool?,
      reposted: json['reposted'] as bool?,
      quotedTopic: json['quotedTopic'] == null
          ? null
          : QuotedTopicPayload.fromJson(
              json['quotedTopic'] as Map<String, dynamic>,
            ),
    );

Map<String, dynamic> _$$TopicPayloadImplToJson(_$TopicPayloadImpl instance) =>
    <String, dynamic>{
      'feedTrace': instance.feedTrace,
      'feedPosition': instance.feedPosition,
      'feedReason': instance.feedReason,
      'id': instance.id,
      'title': instance.title,
      'description': instance.description,
      'contentType': instance.contentType,
      'solved': instance.solved,
      'firstImageUrl': instance.firstImageUrl,
      'images': instance.images,
      'imageMetadata': instance.imageMetadata,
      'url': instance.url,
      'author': instance.author,
      'participants': instance.participants,
      'categories': instance.categories,
      'replyCount': instance.replyCount,
      'viewCount': instance.viewCount,
      'likeCount': instance.likeCount,
      'repostCount': instance.repostCount,
      'pinWeight': instance.pinWeight,
      'processStatus': instance.processStatus,
      'activityText': instance.activityText,
      'lastUpdateTime': instance.lastUpdateTime,
      'unseen': instance.unseen,
      'liked': instance.liked,
      'bookmarked': instance.bookmarked,
      'reposted': instance.reposted,
      'quotedTopic': instance.quotedTopic,
    };

_$TopicDetailPayloadImpl _$$TopicDetailPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$TopicDetailPayloadImpl(
  agentRepliesDisabled: json['agentRepliesDisabled'] as bool? ?? false,
  id: (json['id'] as num).toInt(),
  title: json['title'] as String,
  description: json['description'] as String,
  contentType: (json['contentType'] as num?)?.toInt() ?? 3,
  solved: json['solved'] as bool? ?? false,
  firstImageUrl: json['firstImageUrl'] as String?,
  images: (json['images'] as List<dynamic>?)?.map((e) => e as String).toList(),
  url: json['url'] as String,
  topicStatus: (json['topicStatus'] as num).toInt(),
  processStatus: (json['processStatus'] as num).toInt(),
  authorDeleted: json['authorDeleted'] as bool? ?? false,
  moderatorRemoved: json['moderatorRemoved'] as bool? ?? false,
  author: UserBriefPayload.fromJson(json['author'] as Map<String, dynamic>),
  participants: (json['participants'] as List<dynamic>)
      .map((e) => UserBriefPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  categories: (json['categories'] as List<dynamic>)
      .map((e) => CategoryBriefPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  replyCount: (json['replyCount'] as num).toInt(),
  maxPostNo: (json['maxPostNo'] as num).toInt(),
  viewCount: (json['viewCount'] as num).toInt(),
  likeCount: (json['likeCount'] as num).toInt(),
  repostCount: (json['repostCount'] as num?)?.toInt() ?? 0,
  isLiked: json['isLiked'] as bool,
  isBookmarked: json['isBookmarked'] as bool,
  isWatched: json['isWatched'] as bool,
  isReposted: json['isReposted'] as bool? ?? false,
  quotedTopic: json['quotedTopic'] == null
      ? null
      : QuotedTopicPayload.fromJson(
          json['quotedTopic'] as Map<String, dynamic>,
        ),
  createdAt: json['createdAt'] as String,
  updatedAt: json['updatedAt'] as String,
);

Map<String, dynamic> _$$TopicDetailPayloadImplToJson(
  _$TopicDetailPayloadImpl instance,
) => <String, dynamic>{
  'agentRepliesDisabled': instance.agentRepliesDisabled,
  'id': instance.id,
  'title': instance.title,
  'description': instance.description,
  'contentType': instance.contentType,
  'solved': instance.solved,
  'firstImageUrl': instance.firstImageUrl,
  'images': instance.images,
  'url': instance.url,
  'topicStatus': instance.topicStatus,
  'processStatus': instance.processStatus,
  'authorDeleted': instance.authorDeleted,
  'moderatorRemoved': instance.moderatorRemoved,
  'author': instance.author,
  'participants': instance.participants,
  'categories': instance.categories,
  'replyCount': instance.replyCount,
  'maxPostNo': instance.maxPostNo,
  'viewCount': instance.viewCount,
  'likeCount': instance.likeCount,
  'repostCount': instance.repostCount,
  'isLiked': instance.isLiked,
  'isBookmarked': instance.isBookmarked,
  'isWatched': instance.isWatched,
  'isReposted': instance.isReposted,
  'quotedTopic': instance.quotedTopic,
  'createdAt': instance.createdAt,
  'updatedAt': instance.updatedAt,
};

_$PostPayloadImpl _$$PostPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$PostPayloadImpl(
  mentions:
      (json['mentions'] as List<dynamic>?)
          ?.map((e) => PostMention.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <PostMention>[],
  id: (json['id'] as num).toInt(),
  topicId: (json['topicId'] as num).toInt(),
  postNo: (json['postNo'] as num).toInt(),
  content: json['content'] as String,
  renderedContent: json['renderedContent'] as String,
  processStatus: (json['processStatus'] as num).toInt(),
  isHidden: json['isHidden'] as bool,
  isAuthorDeleted: json['isAuthorDeleted'] as bool? ?? false,
  isModeratorRemoved: json['isModeratorRemoved'] as bool? ?? false,
  canModerate: json['canModerate'] as bool,
  author: UserBriefPayload.fromJson(json['author'] as Map<String, dynamic>),
  isAnonymous: json['isAnonymous'] as bool? ?? false,
  createdAt: json['createdAt'] as String,
  replyToPostId: (json['replyToPostId'] as num?)?.toInt(),
  replyToUserId: (json['replyToUserId'] as num?)?.toInt(),
  replyToUsername: json['replyToUsername'] as String?,
  isOwnPost: json['isOwnPost'] as bool,
  updatedAt: json['updatedAt'] as String?,
  lastEditor: json['lastEditor'] == null
      ? null
      : UserBriefPayload.fromJson(json['lastEditor'] as Map<String, dynamic>),
  lastEditedAt: json['lastEditedAt'] as String?,
  revisionCount: (json['revisionCount'] as num?)?.toInt(),
  likeCount: (json['likeCount'] as num).toInt(),
  isLiked: json['isLiked'] as bool,
  isBookmarked: json['isBookmarked'] as bool,
  isSolution: json['isSolution'] as bool? ?? false,
  canMarkSolution: json['canMarkSolution'] as bool? ?? false,
  images: (json['images'] as List<dynamic>?)?.map((e) => e as String).toList(),
);

Map<String, dynamic> _$$PostPayloadImplToJson(_$PostPayloadImpl instance) =>
    <String, dynamic>{
      'mentions': instance.mentions,
      'id': instance.id,
      'topicId': instance.topicId,
      'postNo': instance.postNo,
      'content': instance.content,
      'renderedContent': instance.renderedContent,
      'processStatus': instance.processStatus,
      'isHidden': instance.isHidden,
      'isAuthorDeleted': instance.isAuthorDeleted,
      'isModeratorRemoved': instance.isModeratorRemoved,
      'canModerate': instance.canModerate,
      'author': instance.author,
      'isAnonymous': instance.isAnonymous,
      'createdAt': instance.createdAt,
      'replyToPostId': instance.replyToPostId,
      'replyToUserId': instance.replyToUserId,
      'replyToUsername': instance.replyToUsername,
      'isOwnPost': instance.isOwnPost,
      'updatedAt': instance.updatedAt,
      'lastEditor': instance.lastEditor,
      'lastEditedAt': instance.lastEditedAt,
      'revisionCount': instance.revisionCount,
      'likeCount': instance.likeCount,
      'isLiked': instance.isLiked,
      'isBookmarked': instance.isBookmarked,
      'isSolution': instance.isSolution,
      'canMarkSolution': instance.canMarkSolution,
      'images': instance.images,
    };

_$ReplyTargetPayloadImpl _$$ReplyTargetPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$ReplyTargetPayloadImpl(
  id: (json['id'] as num).toInt(),
  postNo: (json['postNo'] as num?)?.toInt(),
  author: UserBriefPayload.fromJson(json['author'] as Map<String, dynamic>),
  isAnonymous: json['isAnonymous'] as bool? ?? false,
  renderedContent: json['renderedContent'] as String?,
  unavailable: json['unavailable'] as bool?,
);

Map<String, dynamic> _$$ReplyTargetPayloadImplToJson(
  _$ReplyTargetPayloadImpl instance,
) => <String, dynamic>{
  'id': instance.id,
  'postNo': instance.postNo,
  'author': instance.author,
  'isAnonymous': instance.isAnonymous,
  'renderedContent': instance.renderedContent,
  'unavailable': instance.unavailable,
};

_$PostWindowPayloadImpl _$$PostWindowPayloadImplFromJson(
  Map<String, dynamic> json,
) => _$PostWindowPayloadImpl(
  posts: (json['posts'] as List<dynamic>)
      .map((e) => PostPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  replyTargets: (json['replyTargets'] as List<dynamic>)
      .map((e) => ReplyTargetPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  anchorPostId: (json['anchorPostId'] as num?)?.toInt(),
  beforePostNo: (json['beforePostNo'] as num?)?.toInt(),
  afterPostNo: (json['afterPostNo'] as num?)?.toInt(),
  hasBefore: json['hasBefore'] as bool,
  hasAfter: json['hasAfter'] as bool,
  total: (json['total'] as num).toInt(),
  maxPostNo: (json['maxPostNo'] as num).toInt(),
);

Map<String, dynamic> _$$PostWindowPayloadImplToJson(
  _$PostWindowPayloadImpl instance,
) => <String, dynamic>{
  'posts': instance.posts,
  'replyTargets': instance.replyTargets,
  'anchorPostId': instance.anchorPostId,
  'beforePostNo': instance.beforePostNo,
  'afterPostNo': instance.afterPostNo,
  'hasBefore': instance.hasBefore,
  'hasAfter': instance.hasAfter,
  'total': instance.total,
  'maxPostNo': instance.maxPostNo,
};

_$TopicDetailPropsImpl _$$TopicDetailPropsImplFromJson(
  Map<String, dynamic> json,
) => _$TopicDetailPropsImpl(
  topic: TopicDetailPayload.fromJson(json['topic'] as Map<String, dynamic>),
  postStream: PostWindowPayload.fromJson(
    json['postStream'] as Map<String, dynamic>,
  ),
  hotTopics: (json['hotTopics'] as List<dynamic>)
      .map((e) => TopicPayload.fromJson(e as Map<String, dynamic>))
      .toList(),
  permissions: TopicDetailPermissions.fromJson(
    json['permissions'] as Map<String, dynamic>,
  ),
);

Map<String, dynamic> _$$TopicDetailPropsImplToJson(
  _$TopicDetailPropsImpl instance,
) => <String, dynamic>{
  'topic': instance.topic,
  'postStream': instance.postStream,
  'hotTopics': instance.hotTopics,
  'permissions': instance.permissions,
};

_$TopicDetailPermissionsImpl _$$TopicDetailPermissionsImplFromJson(
  Map<String, dynamic> json,
) => _$TopicDetailPermissionsImpl(
  canManageAgentReplies: json['canManageAgentReplies'] as bool? ?? false,
  isOwnTopic: json['isOwnTopic'] as bool,
  canPost: json['canPost'] as bool,
  canModerateTopic: json['canModerateTopic'] as bool,
);

Map<String, dynamic> _$$TopicDetailPermissionsImplToJson(
  _$TopicDetailPermissionsImpl instance,
) => <String, dynamic>{
  'canManageAgentReplies': instance.canManageAgentReplies,
  'isOwnTopic': instance.isOwnTopic,
  'canPost': instance.canPost,
  'canModerateTopic': instance.canModerateTopic,
};

_$PostMentionImpl _$$PostMentionImplFromJson(Map<String, dynamic> json) =>
    _$PostMentionImpl(
      username: json['username'] as String,
      userId: (json['userId'] as num).toInt(),
      start: (json['start'] as num).toInt(),
      end: (json['end'] as num).toInt(),
    );

Map<String, dynamic> _$$PostMentionImplToJson(_$PostMentionImpl instance) =>
    <String, dynamic>{
      'username': instance.username,
      'userId': instance.userId,
      'start': instance.start,
      'end': instance.end,
    };
