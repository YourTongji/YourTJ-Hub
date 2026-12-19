// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'user.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
  'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models',
);

UserCardPayload _$UserCardPayloadFromJson(Map<String, dynamic> json) {
  return _UserCardPayload.fromJson(json);
}

/// @nodoc
mixin _$UserCardPayload {
  @JsonKey(fromJson: UserDecoration.parse)
  UserDecoration? get decoration => throw _privateConstructorUsedError;
  int get userId => throw _privateConstructorUsedError;
  String get username => throw _privateConstructorUsedError;
  String get nickname => throw _privateConstructorUsedError;
  String get avatarUrl => throw _privateConstructorUsedError;
  String get profileCoverUrl => throw _privateConstructorUsedError;
  String get bio => throw _privateConstructorUsedError;
  String get signature => throw _privateConstructorUsedError;
  String get websiteName => throw _privateConstructorUsedError;
  String get website => throw _privateConstructorUsedError;
  int get prestige => throw _privateConstructorUsedError;
  int? get level => throw _privateConstructorUsedError;
  Map<String, ExternalLinkPayload> get externalInformation =>
      throw _privateConstructorUsedError;
  bool get isAdmin => throw _privateConstructorUsedError;
  int get topicCount => throw _privateConstructorUsedError;
  int get replyCount => throw _privateConstructorUsedError;
  int get likeReceivedCount => throw _privateConstructorUsedError;
  int get likeGivenCount => throw _privateConstructorUsedError;
  int get followerCount => throw _privateConstructorUsedError;
  int get followingCount => throw _privateConstructorUsedError;
  int get collectionCount => throw _privateConstructorUsedError;
  bool get isOnline => throw _privateConstructorUsedError;
  bool get isFollowing =>
      throw _privateConstructorUsedError; // viewer 视角：当前登录者与对方双向关注（issue #1320）。旧后端缺键时按 false。
  bool get isMutualFollowing => throw _privateConstructorUsedError;
  bool get isSelf => throw _privateConstructorUsedError;
  bool get isAccountClosed =>
      throw _privateConstructorUsedError; // 容错：旧后端（< 2026-09-06 修复）对无徽章用户序列化 badges 为 null
  // （违反 TS 契约），defaultValue 对显式 null 与缺键均生效。
  List<UserBadgePayload>? get displayBadges =>
      throw _privateConstructorUsedError;
  @JsonKey(defaultValue: [])
  List<UserBadgePayload> get badges => throw _privateConstructorUsedError;
  UserBadgePayload? get wornBadge => throw _privateConstructorUsedError;
  String get lastActiveTime => throw _privateConstructorUsedError;
  String get createdAt => throw _privateConstructorUsedError;

  /// Serializes this UserCardPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserCardPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserCardPayloadCopyWith<UserCardPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserCardPayloadCopyWith<$Res> {
  factory $UserCardPayloadCopyWith(
    UserCardPayload value,
    $Res Function(UserCardPayload) then,
  ) = _$UserCardPayloadCopyWithImpl<$Res, UserCardPayload>;
  @useResult
  $Res call({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    int userId,
    String username,
    String nickname,
    String avatarUrl,
    String profileCoverUrl,
    String bio,
    String signature,
    String websiteName,
    String website,
    int prestige,
    int? level,
    Map<String, ExternalLinkPayload> externalInformation,
    bool isAdmin,
    int topicCount,
    int replyCount,
    int likeReceivedCount,
    int likeGivenCount,
    int followerCount,
    int followingCount,
    int collectionCount,
    bool isOnline,
    bool isFollowing,
    bool isMutualFollowing,
    bool isSelf,
    bool isAccountClosed,
    List<UserBadgePayload>? displayBadges,
    @JsonKey(defaultValue: []) List<UserBadgePayload> badges,
    UserBadgePayload? wornBadge,
    String lastActiveTime,
    String createdAt,
  });

  $UserBadgePayloadCopyWith<$Res>? get wornBadge;
}

/// @nodoc
class _$UserCardPayloadCopyWithImpl<$Res, $Val extends UserCardPayload>
    implements $UserCardPayloadCopyWith<$Res> {
  _$UserCardPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserCardPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? decoration = freezed,
    Object? userId = null,
    Object? username = null,
    Object? nickname = null,
    Object? avatarUrl = null,
    Object? profileCoverUrl = null,
    Object? bio = null,
    Object? signature = null,
    Object? websiteName = null,
    Object? website = null,
    Object? prestige = null,
    Object? level = freezed,
    Object? externalInformation = null,
    Object? isAdmin = null,
    Object? topicCount = null,
    Object? replyCount = null,
    Object? likeReceivedCount = null,
    Object? likeGivenCount = null,
    Object? followerCount = null,
    Object? followingCount = null,
    Object? collectionCount = null,
    Object? isOnline = null,
    Object? isFollowing = null,
    Object? isMutualFollowing = null,
    Object? isSelf = null,
    Object? isAccountClosed = null,
    Object? displayBadges = freezed,
    Object? badges = null,
    Object? wornBadge = freezed,
    Object? lastActiveTime = null,
    Object? createdAt = null,
  }) {
    return _then(
      _value.copyWith(
            decoration: freezed == decoration
                ? _value.decoration
                : decoration // ignore: cast_nullable_to_non_nullable
                      as UserDecoration?,
            userId: null == userId
                ? _value.userId
                : userId // ignore: cast_nullable_to_non_nullable
                      as int,
            username: null == username
                ? _value.username
                : username // ignore: cast_nullable_to_non_nullable
                      as String,
            nickname: null == nickname
                ? _value.nickname
                : nickname // ignore: cast_nullable_to_non_nullable
                      as String,
            avatarUrl: null == avatarUrl
                ? _value.avatarUrl
                : avatarUrl // ignore: cast_nullable_to_non_nullable
                      as String,
            profileCoverUrl: null == profileCoverUrl
                ? _value.profileCoverUrl
                : profileCoverUrl // ignore: cast_nullable_to_non_nullable
                      as String,
            bio: null == bio
                ? _value.bio
                : bio // ignore: cast_nullable_to_non_nullable
                      as String,
            signature: null == signature
                ? _value.signature
                : signature // ignore: cast_nullable_to_non_nullable
                      as String,
            websiteName: null == websiteName
                ? _value.websiteName
                : websiteName // ignore: cast_nullable_to_non_nullable
                      as String,
            website: null == website
                ? _value.website
                : website // ignore: cast_nullable_to_non_nullable
                      as String,
            prestige: null == prestige
                ? _value.prestige
                : prestige // ignore: cast_nullable_to_non_nullable
                      as int,
            level: freezed == level
                ? _value.level
                : level // ignore: cast_nullable_to_non_nullable
                      as int?,
            externalInformation: null == externalInformation
                ? _value.externalInformation
                : externalInformation // ignore: cast_nullable_to_non_nullable
                      as Map<String, ExternalLinkPayload>,
            isAdmin: null == isAdmin
                ? _value.isAdmin
                : isAdmin // ignore: cast_nullable_to_non_nullable
                      as bool,
            topicCount: null == topicCount
                ? _value.topicCount
                : topicCount // ignore: cast_nullable_to_non_nullable
                      as int,
            replyCount: null == replyCount
                ? _value.replyCount
                : replyCount // ignore: cast_nullable_to_non_nullable
                      as int,
            likeReceivedCount: null == likeReceivedCount
                ? _value.likeReceivedCount
                : likeReceivedCount // ignore: cast_nullable_to_non_nullable
                      as int,
            likeGivenCount: null == likeGivenCount
                ? _value.likeGivenCount
                : likeGivenCount // ignore: cast_nullable_to_non_nullable
                      as int,
            followerCount: null == followerCount
                ? _value.followerCount
                : followerCount // ignore: cast_nullable_to_non_nullable
                      as int,
            followingCount: null == followingCount
                ? _value.followingCount
                : followingCount // ignore: cast_nullable_to_non_nullable
                      as int,
            collectionCount: null == collectionCount
                ? _value.collectionCount
                : collectionCount // ignore: cast_nullable_to_non_nullable
                      as int,
            isOnline: null == isOnline
                ? _value.isOnline
                : isOnline // ignore: cast_nullable_to_non_nullable
                      as bool,
            isFollowing: null == isFollowing
                ? _value.isFollowing
                : isFollowing // ignore: cast_nullable_to_non_nullable
                      as bool,
            isMutualFollowing: null == isMutualFollowing
                ? _value.isMutualFollowing
                : isMutualFollowing // ignore: cast_nullable_to_non_nullable
                      as bool,
            isSelf: null == isSelf
                ? _value.isSelf
                : isSelf // ignore: cast_nullable_to_non_nullable
                      as bool,
            isAccountClosed: null == isAccountClosed
                ? _value.isAccountClosed
                : isAccountClosed // ignore: cast_nullable_to_non_nullable
                      as bool,
            displayBadges: freezed == displayBadges
                ? _value.displayBadges
                : displayBadges // ignore: cast_nullable_to_non_nullable
                      as List<UserBadgePayload>?,
            badges: null == badges
                ? _value.badges
                : badges // ignore: cast_nullable_to_non_nullable
                      as List<UserBadgePayload>,
            wornBadge: freezed == wornBadge
                ? _value.wornBadge
                : wornBadge // ignore: cast_nullable_to_non_nullable
                      as UserBadgePayload?,
            lastActiveTime: null == lastActiveTime
                ? _value.lastActiveTime
                : lastActiveTime // ignore: cast_nullable_to_non_nullable
                      as String,
            createdAt: null == createdAt
                ? _value.createdAt
                : createdAt // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }

  /// Create a copy of UserCardPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserBadgePayloadCopyWith<$Res>? get wornBadge {
    if (_value.wornBadge == null) {
      return null;
    }

    return $UserBadgePayloadCopyWith<$Res>(_value.wornBadge!, (value) {
      return _then(_value.copyWith(wornBadge: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$UserCardPayloadImplCopyWith<$Res>
    implements $UserCardPayloadCopyWith<$Res> {
  factory _$$UserCardPayloadImplCopyWith(
    _$UserCardPayloadImpl value,
    $Res Function(_$UserCardPayloadImpl) then,
  ) = __$$UserCardPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    int userId,
    String username,
    String nickname,
    String avatarUrl,
    String profileCoverUrl,
    String bio,
    String signature,
    String websiteName,
    String website,
    int prestige,
    int? level,
    Map<String, ExternalLinkPayload> externalInformation,
    bool isAdmin,
    int topicCount,
    int replyCount,
    int likeReceivedCount,
    int likeGivenCount,
    int followerCount,
    int followingCount,
    int collectionCount,
    bool isOnline,
    bool isFollowing,
    bool isMutualFollowing,
    bool isSelf,
    bool isAccountClosed,
    List<UserBadgePayload>? displayBadges,
    @JsonKey(defaultValue: []) List<UserBadgePayload> badges,
    UserBadgePayload? wornBadge,
    String lastActiveTime,
    String createdAt,
  });

  @override
  $UserBadgePayloadCopyWith<$Res>? get wornBadge;
}

/// @nodoc
class __$$UserCardPayloadImplCopyWithImpl<$Res>
    extends _$UserCardPayloadCopyWithImpl<$Res, _$UserCardPayloadImpl>
    implements _$$UserCardPayloadImplCopyWith<$Res> {
  __$$UserCardPayloadImplCopyWithImpl(
    _$UserCardPayloadImpl _value,
    $Res Function(_$UserCardPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserCardPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? decoration = freezed,
    Object? userId = null,
    Object? username = null,
    Object? nickname = null,
    Object? avatarUrl = null,
    Object? profileCoverUrl = null,
    Object? bio = null,
    Object? signature = null,
    Object? websiteName = null,
    Object? website = null,
    Object? prestige = null,
    Object? level = freezed,
    Object? externalInformation = null,
    Object? isAdmin = null,
    Object? topicCount = null,
    Object? replyCount = null,
    Object? likeReceivedCount = null,
    Object? likeGivenCount = null,
    Object? followerCount = null,
    Object? followingCount = null,
    Object? collectionCount = null,
    Object? isOnline = null,
    Object? isFollowing = null,
    Object? isMutualFollowing = null,
    Object? isSelf = null,
    Object? isAccountClosed = null,
    Object? displayBadges = freezed,
    Object? badges = null,
    Object? wornBadge = freezed,
    Object? lastActiveTime = null,
    Object? createdAt = null,
  }) {
    return _then(
      _$UserCardPayloadImpl(
        decoration: freezed == decoration
            ? _value.decoration
            : decoration // ignore: cast_nullable_to_non_nullable
                  as UserDecoration?,
        userId: null == userId
            ? _value.userId
            : userId // ignore: cast_nullable_to_non_nullable
                  as int,
        username: null == username
            ? _value.username
            : username // ignore: cast_nullable_to_non_nullable
                  as String,
        nickname: null == nickname
            ? _value.nickname
            : nickname // ignore: cast_nullable_to_non_nullable
                  as String,
        avatarUrl: null == avatarUrl
            ? _value.avatarUrl
            : avatarUrl // ignore: cast_nullable_to_non_nullable
                  as String,
        profileCoverUrl: null == profileCoverUrl
            ? _value.profileCoverUrl
            : profileCoverUrl // ignore: cast_nullable_to_non_nullable
                  as String,
        bio: null == bio
            ? _value.bio
            : bio // ignore: cast_nullable_to_non_nullable
                  as String,
        signature: null == signature
            ? _value.signature
            : signature // ignore: cast_nullable_to_non_nullable
                  as String,
        websiteName: null == websiteName
            ? _value.websiteName
            : websiteName // ignore: cast_nullable_to_non_nullable
                  as String,
        website: null == website
            ? _value.website
            : website // ignore: cast_nullable_to_non_nullable
                  as String,
        prestige: null == prestige
            ? _value.prestige
            : prestige // ignore: cast_nullable_to_non_nullable
                  as int,
        level: freezed == level
            ? _value.level
            : level // ignore: cast_nullable_to_non_nullable
                  as int?,
        externalInformation: null == externalInformation
            ? _value._externalInformation
            : externalInformation // ignore: cast_nullable_to_non_nullable
                  as Map<String, ExternalLinkPayload>,
        isAdmin: null == isAdmin
            ? _value.isAdmin
            : isAdmin // ignore: cast_nullable_to_non_nullable
                  as bool,
        topicCount: null == topicCount
            ? _value.topicCount
            : topicCount // ignore: cast_nullable_to_non_nullable
                  as int,
        replyCount: null == replyCount
            ? _value.replyCount
            : replyCount // ignore: cast_nullable_to_non_nullable
                  as int,
        likeReceivedCount: null == likeReceivedCount
            ? _value.likeReceivedCount
            : likeReceivedCount // ignore: cast_nullable_to_non_nullable
                  as int,
        likeGivenCount: null == likeGivenCount
            ? _value.likeGivenCount
            : likeGivenCount // ignore: cast_nullable_to_non_nullable
                  as int,
        followerCount: null == followerCount
            ? _value.followerCount
            : followerCount // ignore: cast_nullable_to_non_nullable
                  as int,
        followingCount: null == followingCount
            ? _value.followingCount
            : followingCount // ignore: cast_nullable_to_non_nullable
                  as int,
        collectionCount: null == collectionCount
            ? _value.collectionCount
            : collectionCount // ignore: cast_nullable_to_non_nullable
                  as int,
        isOnline: null == isOnline
            ? _value.isOnline
            : isOnline // ignore: cast_nullable_to_non_nullable
                  as bool,
        isFollowing: null == isFollowing
            ? _value.isFollowing
            : isFollowing // ignore: cast_nullable_to_non_nullable
                  as bool,
        isMutualFollowing: null == isMutualFollowing
            ? _value.isMutualFollowing
            : isMutualFollowing // ignore: cast_nullable_to_non_nullable
                  as bool,
        isSelf: null == isSelf
            ? _value.isSelf
            : isSelf // ignore: cast_nullable_to_non_nullable
                  as bool,
        isAccountClosed: null == isAccountClosed
            ? _value.isAccountClosed
            : isAccountClosed // ignore: cast_nullable_to_non_nullable
                  as bool,
        displayBadges: freezed == displayBadges
            ? _value._displayBadges
            : displayBadges // ignore: cast_nullable_to_non_nullable
                  as List<UserBadgePayload>?,
        badges: null == badges
            ? _value._badges
            : badges // ignore: cast_nullable_to_non_nullable
                  as List<UserBadgePayload>,
        wornBadge: freezed == wornBadge
            ? _value.wornBadge
            : wornBadge // ignore: cast_nullable_to_non_nullable
                  as UserBadgePayload?,
        lastActiveTime: null == lastActiveTime
            ? _value.lastActiveTime
            : lastActiveTime // ignore: cast_nullable_to_non_nullable
                  as String,
        createdAt: null == createdAt
            ? _value.createdAt
            : createdAt // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$UserCardPayloadImpl implements _UserCardPayload {
  const _$UserCardPayloadImpl({
    @JsonKey(fromJson: UserDecoration.parse) this.decoration,
    required this.userId,
    required this.username,
    required this.nickname,
    required this.avatarUrl,
    required this.profileCoverUrl,
    required this.bio,
    required this.signature,
    required this.websiteName,
    required this.website,
    required this.prestige,
    this.level,
    required final Map<String, ExternalLinkPayload> externalInformation,
    required this.isAdmin,
    required this.topicCount,
    required this.replyCount,
    required this.likeReceivedCount,
    required this.likeGivenCount,
    required this.followerCount,
    required this.followingCount,
    required this.collectionCount,
    required this.isOnline,
    required this.isFollowing,
    this.isMutualFollowing = false,
    required this.isSelf,
    this.isAccountClosed = false,
    final List<UserBadgePayload>? displayBadges,
    @JsonKey(defaultValue: []) required final List<UserBadgePayload> badges,
    this.wornBadge,
    required this.lastActiveTime,
    required this.createdAt,
  }) : _externalInformation = externalInformation,
       _displayBadges = displayBadges,
       _badges = badges;

  factory _$UserCardPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserCardPayloadImplFromJson(json);

  @override
  @JsonKey(fromJson: UserDecoration.parse)
  final UserDecoration? decoration;
  @override
  final int userId;
  @override
  final String username;
  @override
  final String nickname;
  @override
  final String avatarUrl;
  @override
  final String profileCoverUrl;
  @override
  final String bio;
  @override
  final String signature;
  @override
  final String websiteName;
  @override
  final String website;
  @override
  final int prestige;
  @override
  final int? level;
  final Map<String, ExternalLinkPayload> _externalInformation;
  @override
  Map<String, ExternalLinkPayload> get externalInformation {
    if (_externalInformation is EqualUnmodifiableMapView)
      return _externalInformation;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableMapView(_externalInformation);
  }

  @override
  final bool isAdmin;
  @override
  final int topicCount;
  @override
  final int replyCount;
  @override
  final int likeReceivedCount;
  @override
  final int likeGivenCount;
  @override
  final int followerCount;
  @override
  final int followingCount;
  @override
  final int collectionCount;
  @override
  final bool isOnline;
  @override
  final bool isFollowing;
  // viewer 视角：当前登录者与对方双向关注（issue #1320）。旧后端缺键时按 false。
  @override
  @JsonKey()
  final bool isMutualFollowing;
  @override
  final bool isSelf;
  @override
  @JsonKey()
  final bool isAccountClosed;
  // 容错：旧后端（< 2026-09-06 修复）对无徽章用户序列化 badges 为 null
  // （违反 TS 契约），defaultValue 对显式 null 与缺键均生效。
  final List<UserBadgePayload>? _displayBadges;
  // 容错：旧后端（< 2026-09-06 修复）对无徽章用户序列化 badges 为 null
  // （违反 TS 契约），defaultValue 对显式 null 与缺键均生效。
  @override
  List<UserBadgePayload>? get displayBadges {
    final value = _displayBadges;
    if (value == null) return null;
    if (_displayBadges is EqualUnmodifiableListView) return _displayBadges;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  final List<UserBadgePayload> _badges;
  @override
  @JsonKey(defaultValue: [])
  List<UserBadgePayload> get badges {
    if (_badges is EqualUnmodifiableListView) return _badges;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_badges);
  }

  @override
  final UserBadgePayload? wornBadge;
  @override
  final String lastActiveTime;
  @override
  final String createdAt;

  @override
  String toString() {
    return 'UserCardPayload(decoration: $decoration, userId: $userId, username: $username, nickname: $nickname, avatarUrl: $avatarUrl, profileCoverUrl: $profileCoverUrl, bio: $bio, signature: $signature, websiteName: $websiteName, website: $website, prestige: $prestige, level: $level, externalInformation: $externalInformation, isAdmin: $isAdmin, topicCount: $topicCount, replyCount: $replyCount, likeReceivedCount: $likeReceivedCount, likeGivenCount: $likeGivenCount, followerCount: $followerCount, followingCount: $followingCount, collectionCount: $collectionCount, isOnline: $isOnline, isFollowing: $isFollowing, isMutualFollowing: $isMutualFollowing, isSelf: $isSelf, isAccountClosed: $isAccountClosed, displayBadges: $displayBadges, badges: $badges, wornBadge: $wornBadge, lastActiveTime: $lastActiveTime, createdAt: $createdAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserCardPayloadImpl &&
            (identical(other.decoration, decoration) ||
                other.decoration == decoration) &&
            (identical(other.userId, userId) || other.userId == userId) &&
            (identical(other.username, username) ||
                other.username == username) &&
            (identical(other.nickname, nickname) ||
                other.nickname == nickname) &&
            (identical(other.avatarUrl, avatarUrl) ||
                other.avatarUrl == avatarUrl) &&
            (identical(other.profileCoverUrl, profileCoverUrl) ||
                other.profileCoverUrl == profileCoverUrl) &&
            (identical(other.bio, bio) || other.bio == bio) &&
            (identical(other.signature, signature) ||
                other.signature == signature) &&
            (identical(other.websiteName, websiteName) ||
                other.websiteName == websiteName) &&
            (identical(other.website, website) || other.website == website) &&
            (identical(other.prestige, prestige) ||
                other.prestige == prestige) &&
            (identical(other.level, level) || other.level == level) &&
            const DeepCollectionEquality().equals(
              other._externalInformation,
              _externalInformation,
            ) &&
            (identical(other.isAdmin, isAdmin) || other.isAdmin == isAdmin) &&
            (identical(other.topicCount, topicCount) ||
                other.topicCount == topicCount) &&
            (identical(other.replyCount, replyCount) ||
                other.replyCount == replyCount) &&
            (identical(other.likeReceivedCount, likeReceivedCount) ||
                other.likeReceivedCount == likeReceivedCount) &&
            (identical(other.likeGivenCount, likeGivenCount) ||
                other.likeGivenCount == likeGivenCount) &&
            (identical(other.followerCount, followerCount) ||
                other.followerCount == followerCount) &&
            (identical(other.followingCount, followingCount) ||
                other.followingCount == followingCount) &&
            (identical(other.collectionCount, collectionCount) ||
                other.collectionCount == collectionCount) &&
            (identical(other.isOnline, isOnline) ||
                other.isOnline == isOnline) &&
            (identical(other.isFollowing, isFollowing) ||
                other.isFollowing == isFollowing) &&
            (identical(other.isMutualFollowing, isMutualFollowing) ||
                other.isMutualFollowing == isMutualFollowing) &&
            (identical(other.isSelf, isSelf) || other.isSelf == isSelf) &&
            (identical(other.isAccountClosed, isAccountClosed) ||
                other.isAccountClosed == isAccountClosed) &&
            const DeepCollectionEquality().equals(
              other._displayBadges,
              _displayBadges,
            ) &&
            const DeepCollectionEquality().equals(other._badges, _badges) &&
            (identical(other.wornBadge, wornBadge) ||
                other.wornBadge == wornBadge) &&
            (identical(other.lastActiveTime, lastActiveTime) ||
                other.lastActiveTime == lastActiveTime) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hashAll([
    runtimeType,
    decoration,
    userId,
    username,
    nickname,
    avatarUrl,
    profileCoverUrl,
    bio,
    signature,
    websiteName,
    website,
    prestige,
    level,
    const DeepCollectionEquality().hash(_externalInformation),
    isAdmin,
    topicCount,
    replyCount,
    likeReceivedCount,
    likeGivenCount,
    followerCount,
    followingCount,
    collectionCount,
    isOnline,
    isFollowing,
    isMutualFollowing,
    isSelf,
    isAccountClosed,
    const DeepCollectionEquality().hash(_displayBadges),
    const DeepCollectionEquality().hash(_badges),
    wornBadge,
    lastActiveTime,
    createdAt,
  ]);

  /// Create a copy of UserCardPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserCardPayloadImplCopyWith<_$UserCardPayloadImpl> get copyWith =>
      __$$UserCardPayloadImplCopyWithImpl<_$UserCardPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$UserCardPayloadImplToJson(this);
  }
}

abstract class _UserCardPayload implements UserCardPayload {
  const factory _UserCardPayload({
    @JsonKey(fromJson: UserDecoration.parse) final UserDecoration? decoration,
    required final int userId,
    required final String username,
    required final String nickname,
    required final String avatarUrl,
    required final String profileCoverUrl,
    required final String bio,
    required final String signature,
    required final String websiteName,
    required final String website,
    required final int prestige,
    final int? level,
    required final Map<String, ExternalLinkPayload> externalInformation,
    required final bool isAdmin,
    required final int topicCount,
    required final int replyCount,
    required final int likeReceivedCount,
    required final int likeGivenCount,
    required final int followerCount,
    required final int followingCount,
    required final int collectionCount,
    required final bool isOnline,
    required final bool isFollowing,
    final bool isMutualFollowing,
    required final bool isSelf,
    final bool isAccountClosed,
    final List<UserBadgePayload>? displayBadges,
    @JsonKey(defaultValue: []) required final List<UserBadgePayload> badges,
    final UserBadgePayload? wornBadge,
    required final String lastActiveTime,
    required final String createdAt,
  }) = _$UserCardPayloadImpl;

  factory _UserCardPayload.fromJson(Map<String, dynamic> json) =
      _$UserCardPayloadImpl.fromJson;

  @override
  @JsonKey(fromJson: UserDecoration.parse)
  UserDecoration? get decoration;
  @override
  int get userId;
  @override
  String get username;
  @override
  String get nickname;
  @override
  String get avatarUrl;
  @override
  String get profileCoverUrl;
  @override
  String get bio;
  @override
  String get signature;
  @override
  String get websiteName;
  @override
  String get website;
  @override
  int get prestige;
  @override
  int? get level;
  @override
  Map<String, ExternalLinkPayload> get externalInformation;
  @override
  bool get isAdmin;
  @override
  int get topicCount;
  @override
  int get replyCount;
  @override
  int get likeReceivedCount;
  @override
  int get likeGivenCount;
  @override
  int get followerCount;
  @override
  int get followingCount;
  @override
  int get collectionCount;
  @override
  bool get isOnline;
  @override
  bool get isFollowing; // viewer 视角：当前登录者与对方双向关注（issue #1320）。旧后端缺键时按 false。
  @override
  bool get isMutualFollowing;
  @override
  bool get isSelf;
  @override
  bool get isAccountClosed; // 容错：旧后端（< 2026-09-06 修复）对无徽章用户序列化 badges 为 null
  // （违反 TS 契约），defaultValue 对显式 null 与缺键均生效。
  @override
  List<UserBadgePayload>? get displayBadges;
  @override
  @JsonKey(defaultValue: [])
  List<UserBadgePayload> get badges;
  @override
  UserBadgePayload? get wornBadge;
  @override
  String get lastActiveTime;
  @override
  String get createdAt;

  /// Create a copy of UserCardPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserCardPayloadImplCopyWith<_$UserCardPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

ExternalLinkPayload _$ExternalLinkPayloadFromJson(Map<String, dynamic> json) {
  return _ExternalLinkPayload.fromJson(json);
}

/// @nodoc
mixin _$ExternalLinkPayload {
  String? get link => throw _privateConstructorUsedError;

  /// Serializes this ExternalLinkPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of ExternalLinkPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $ExternalLinkPayloadCopyWith<ExternalLinkPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $ExternalLinkPayloadCopyWith<$Res> {
  factory $ExternalLinkPayloadCopyWith(
    ExternalLinkPayload value,
    $Res Function(ExternalLinkPayload) then,
  ) = _$ExternalLinkPayloadCopyWithImpl<$Res, ExternalLinkPayload>;
  @useResult
  $Res call({String? link});
}

/// @nodoc
class _$ExternalLinkPayloadCopyWithImpl<$Res, $Val extends ExternalLinkPayload>
    implements $ExternalLinkPayloadCopyWith<$Res> {
  _$ExternalLinkPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of ExternalLinkPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({Object? link = freezed}) {
    return _then(
      _value.copyWith(
            link: freezed == link
                ? _value.link
                : link // ignore: cast_nullable_to_non_nullable
                      as String?,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$ExternalLinkPayloadImplCopyWith<$Res>
    implements $ExternalLinkPayloadCopyWith<$Res> {
  factory _$$ExternalLinkPayloadImplCopyWith(
    _$ExternalLinkPayloadImpl value,
    $Res Function(_$ExternalLinkPayloadImpl) then,
  ) = __$$ExternalLinkPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({String? link});
}

/// @nodoc
class __$$ExternalLinkPayloadImplCopyWithImpl<$Res>
    extends _$ExternalLinkPayloadCopyWithImpl<$Res, _$ExternalLinkPayloadImpl>
    implements _$$ExternalLinkPayloadImplCopyWith<$Res> {
  __$$ExternalLinkPayloadImplCopyWithImpl(
    _$ExternalLinkPayloadImpl _value,
    $Res Function(_$ExternalLinkPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of ExternalLinkPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({Object? link = freezed}) {
    return _then(
      _$ExternalLinkPayloadImpl(
        link: freezed == link
            ? _value.link
            : link // ignore: cast_nullable_to_non_nullable
                  as String?,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$ExternalLinkPayloadImpl implements _ExternalLinkPayload {
  const _$ExternalLinkPayloadImpl({this.link});

  factory _$ExternalLinkPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$ExternalLinkPayloadImplFromJson(json);

  @override
  final String? link;

  @override
  String toString() {
    return 'ExternalLinkPayload(link: $link)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$ExternalLinkPayloadImpl &&
            (identical(other.link, link) || other.link == link));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, link);

  /// Create a copy of ExternalLinkPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$ExternalLinkPayloadImplCopyWith<_$ExternalLinkPayloadImpl> get copyWith =>
      __$$ExternalLinkPayloadImplCopyWithImpl<_$ExternalLinkPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$ExternalLinkPayloadImplToJson(this);
  }
}

abstract class _ExternalLinkPayload implements ExternalLinkPayload {
  const factory _ExternalLinkPayload({final String? link}) =
      _$ExternalLinkPayloadImpl;

  factory _ExternalLinkPayload.fromJson(Map<String, dynamic> json) =
      _$ExternalLinkPayloadImpl.fromJson;

  @override
  String? get link;

  /// Create a copy of ExternalLinkPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$ExternalLinkPayloadImplCopyWith<_$ExternalLinkPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

UserActivityPayload _$UserActivityPayloadFromJson(Map<String, dynamic> json) {
  return _UserActivityPayload.fromJson(json);
}

/// @nodoc
mixin _$UserActivityPayload {
  bool? get liked => throw _privateConstructorUsedError;
  bool? get bookmarked => throw _privateConstructorUsedError;
  int? get likeCount => throw _privateConstructorUsedError;
  int get id => throw _privateConstructorUsedError;
  int get action => throw _privateConstructorUsedError;
  String get subjectType => throw _privateConstructorUsedError;
  int get subjectId => throw _privateConstructorUsedError;
  String get contentPreview => throw _privateConstructorUsedError;
  String get url => throw _privateConstructorUsedError;
  String get label => throw _privateConstructorUsedError;
  String get createdAt => throw _privateConstructorUsedError;

  /// Serializes this UserActivityPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserActivityPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserActivityPayloadCopyWith<UserActivityPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserActivityPayloadCopyWith<$Res> {
  factory $UserActivityPayloadCopyWith(
    UserActivityPayload value,
    $Res Function(UserActivityPayload) then,
  ) = _$UserActivityPayloadCopyWithImpl<$Res, UserActivityPayload>;
  @useResult
  $Res call({
    bool? liked,
    bool? bookmarked,
    int? likeCount,
    int id,
    int action,
    String subjectType,
    int subjectId,
    String contentPreview,
    String url,
    String label,
    String createdAt,
  });
}

/// @nodoc
class _$UserActivityPayloadCopyWithImpl<$Res, $Val extends UserActivityPayload>
    implements $UserActivityPayloadCopyWith<$Res> {
  _$UserActivityPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserActivityPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? liked = freezed,
    Object? bookmarked = freezed,
    Object? likeCount = freezed,
    Object? id = null,
    Object? action = null,
    Object? subjectType = null,
    Object? subjectId = null,
    Object? contentPreview = null,
    Object? url = null,
    Object? label = null,
    Object? createdAt = null,
  }) {
    return _then(
      _value.copyWith(
            liked: freezed == liked
                ? _value.liked
                : liked // ignore: cast_nullable_to_non_nullable
                      as bool?,
            bookmarked: freezed == bookmarked
                ? _value.bookmarked
                : bookmarked // ignore: cast_nullable_to_non_nullable
                      as bool?,
            likeCount: freezed == likeCount
                ? _value.likeCount
                : likeCount // ignore: cast_nullable_to_non_nullable
                      as int?,
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            action: null == action
                ? _value.action
                : action // ignore: cast_nullable_to_non_nullable
                      as int,
            subjectType: null == subjectType
                ? _value.subjectType
                : subjectType // ignore: cast_nullable_to_non_nullable
                      as String,
            subjectId: null == subjectId
                ? _value.subjectId
                : subjectId // ignore: cast_nullable_to_non_nullable
                      as int,
            contentPreview: null == contentPreview
                ? _value.contentPreview
                : contentPreview // ignore: cast_nullable_to_non_nullable
                      as String,
            url: null == url
                ? _value.url
                : url // ignore: cast_nullable_to_non_nullable
                      as String,
            label: null == label
                ? _value.label
                : label // ignore: cast_nullable_to_non_nullable
                      as String,
            createdAt: null == createdAt
                ? _value.createdAt
                : createdAt // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$UserActivityPayloadImplCopyWith<$Res>
    implements $UserActivityPayloadCopyWith<$Res> {
  factory _$$UserActivityPayloadImplCopyWith(
    _$UserActivityPayloadImpl value,
    $Res Function(_$UserActivityPayloadImpl) then,
  ) = __$$UserActivityPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    bool? liked,
    bool? bookmarked,
    int? likeCount,
    int id,
    int action,
    String subjectType,
    int subjectId,
    String contentPreview,
    String url,
    String label,
    String createdAt,
  });
}

/// @nodoc
class __$$UserActivityPayloadImplCopyWithImpl<$Res>
    extends _$UserActivityPayloadCopyWithImpl<$Res, _$UserActivityPayloadImpl>
    implements _$$UserActivityPayloadImplCopyWith<$Res> {
  __$$UserActivityPayloadImplCopyWithImpl(
    _$UserActivityPayloadImpl _value,
    $Res Function(_$UserActivityPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserActivityPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? liked = freezed,
    Object? bookmarked = freezed,
    Object? likeCount = freezed,
    Object? id = null,
    Object? action = null,
    Object? subjectType = null,
    Object? subjectId = null,
    Object? contentPreview = null,
    Object? url = null,
    Object? label = null,
    Object? createdAt = null,
  }) {
    return _then(
      _$UserActivityPayloadImpl(
        liked: freezed == liked
            ? _value.liked
            : liked // ignore: cast_nullable_to_non_nullable
                  as bool?,
        bookmarked: freezed == bookmarked
            ? _value.bookmarked
            : bookmarked // ignore: cast_nullable_to_non_nullable
                  as bool?,
        likeCount: freezed == likeCount
            ? _value.likeCount
            : likeCount // ignore: cast_nullable_to_non_nullable
                  as int?,
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        action: null == action
            ? _value.action
            : action // ignore: cast_nullable_to_non_nullable
                  as int,
        subjectType: null == subjectType
            ? _value.subjectType
            : subjectType // ignore: cast_nullable_to_non_nullable
                  as String,
        subjectId: null == subjectId
            ? _value.subjectId
            : subjectId // ignore: cast_nullable_to_non_nullable
                  as int,
        contentPreview: null == contentPreview
            ? _value.contentPreview
            : contentPreview // ignore: cast_nullable_to_non_nullable
                  as String,
        url: null == url
            ? _value.url
            : url // ignore: cast_nullable_to_non_nullable
                  as String,
        label: null == label
            ? _value.label
            : label // ignore: cast_nullable_to_non_nullable
                  as String,
        createdAt: null == createdAt
            ? _value.createdAt
            : createdAt // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$UserActivityPayloadImpl implements _UserActivityPayload {
  const _$UserActivityPayloadImpl({
    this.liked,
    this.bookmarked,
    this.likeCount,
    required this.id,
    required this.action,
    required this.subjectType,
    required this.subjectId,
    required this.contentPreview,
    required this.url,
    required this.label,
    required this.createdAt,
  });

  factory _$UserActivityPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserActivityPayloadImplFromJson(json);

  @override
  final bool? liked;
  @override
  final bool? bookmarked;
  @override
  final int? likeCount;
  @override
  final int id;
  @override
  final int action;
  @override
  final String subjectType;
  @override
  final int subjectId;
  @override
  final String contentPreview;
  @override
  final String url;
  @override
  final String label;
  @override
  final String createdAt;

  @override
  String toString() {
    return 'UserActivityPayload(liked: $liked, bookmarked: $bookmarked, likeCount: $likeCount, id: $id, action: $action, subjectType: $subjectType, subjectId: $subjectId, contentPreview: $contentPreview, url: $url, label: $label, createdAt: $createdAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserActivityPayloadImpl &&
            (identical(other.liked, liked) || other.liked == liked) &&
            (identical(other.bookmarked, bookmarked) ||
                other.bookmarked == bookmarked) &&
            (identical(other.likeCount, likeCount) ||
                other.likeCount == likeCount) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.action, action) || other.action == action) &&
            (identical(other.subjectType, subjectType) ||
                other.subjectType == subjectType) &&
            (identical(other.subjectId, subjectId) ||
                other.subjectId == subjectId) &&
            (identical(other.contentPreview, contentPreview) ||
                other.contentPreview == contentPreview) &&
            (identical(other.url, url) || other.url == url) &&
            (identical(other.label, label) || other.label == label) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    liked,
    bookmarked,
    likeCount,
    id,
    action,
    subjectType,
    subjectId,
    contentPreview,
    url,
    label,
    createdAt,
  );

  /// Create a copy of UserActivityPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserActivityPayloadImplCopyWith<_$UserActivityPayloadImpl> get copyWith =>
      __$$UserActivityPayloadImplCopyWithImpl<_$UserActivityPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$UserActivityPayloadImplToJson(this);
  }
}

abstract class _UserActivityPayload implements UserActivityPayload {
  const factory _UserActivityPayload({
    final bool? liked,
    final bool? bookmarked,
    final int? likeCount,
    required final int id,
    required final int action,
    required final String subjectType,
    required final int subjectId,
    required final String contentPreview,
    required final String url,
    required final String label,
    required final String createdAt,
  }) = _$UserActivityPayloadImpl;

  factory _UserActivityPayload.fromJson(Map<String, dynamic> json) =
      _$UserActivityPayloadImpl.fromJson;

  @override
  bool? get liked;
  @override
  bool? get bookmarked;
  @override
  int? get likeCount;
  @override
  int get id;
  @override
  int get action;
  @override
  String get subjectType;
  @override
  int get subjectId;
  @override
  String get contentPreview;
  @override
  String get url;
  @override
  String get label;
  @override
  String get createdAt;

  /// Create a copy of UserActivityPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserActivityPayloadImplCopyWith<_$UserActivityPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

UserReplyPayload _$UserReplyPayloadFromJson(Map<String, dynamic> json) {
  return _UserReplyPayload.fromJson(json);
}

/// @nodoc
mixin _$UserReplyPayload {
  bool? get liked => throw _privateConstructorUsedError;
  bool? get bookmarked => throw _privateConstructorUsedError;
  int? get likeCount => throw _privateConstructorUsedError;
  int get id => throw _privateConstructorUsedError;
  int get topicId => throw _privateConstructorUsedError;
  int get postNo => throw _privateConstructorUsedError;
  String get url => throw _privateConstructorUsedError;
  String get excerpt => throw _privateConstructorUsedError;
  String get createdAt => throw _privateConstructorUsedError;
  String get topicTitle => throw _privateConstructorUsedError;
  UserBriefPayload? get parentAuthor => throw _privateConstructorUsedError;
  String get parentExcerpt => throw _privateConstructorUsedError;
  String get parentCreatedAt => throw _privateConstructorUsedError;
  int? get parentPostNo => throw _privateConstructorUsedError;
  int get topicReplyCount => throw _privateConstructorUsedError;
  int get topicViewCount => throw _privateConstructorUsedError;

  /// Serializes this UserReplyPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserReplyPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserReplyPayloadCopyWith<UserReplyPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserReplyPayloadCopyWith<$Res> {
  factory $UserReplyPayloadCopyWith(
    UserReplyPayload value,
    $Res Function(UserReplyPayload) then,
  ) = _$UserReplyPayloadCopyWithImpl<$Res, UserReplyPayload>;
  @useResult
  $Res call({
    bool? liked,
    bool? bookmarked,
    int? likeCount,
    int id,
    int topicId,
    int postNo,
    String url,
    String excerpt,
    String createdAt,
    String topicTitle,
    UserBriefPayload? parentAuthor,
    String parentExcerpt,
    String parentCreatedAt,
    int? parentPostNo,
    int topicReplyCount,
    int topicViewCount,
  });

  $UserBriefPayloadCopyWith<$Res>? get parentAuthor;
}

/// @nodoc
class _$UserReplyPayloadCopyWithImpl<$Res, $Val extends UserReplyPayload>
    implements $UserReplyPayloadCopyWith<$Res> {
  _$UserReplyPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserReplyPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? liked = freezed,
    Object? bookmarked = freezed,
    Object? likeCount = freezed,
    Object? id = null,
    Object? topicId = null,
    Object? postNo = null,
    Object? url = null,
    Object? excerpt = null,
    Object? createdAt = null,
    Object? topicTitle = null,
    Object? parentAuthor = freezed,
    Object? parentExcerpt = null,
    Object? parentCreatedAt = null,
    Object? parentPostNo = freezed,
    Object? topicReplyCount = null,
    Object? topicViewCount = null,
  }) {
    return _then(
      _value.copyWith(
            liked: freezed == liked
                ? _value.liked
                : liked // ignore: cast_nullable_to_non_nullable
                      as bool?,
            bookmarked: freezed == bookmarked
                ? _value.bookmarked
                : bookmarked // ignore: cast_nullable_to_non_nullable
                      as bool?,
            likeCount: freezed == likeCount
                ? _value.likeCount
                : likeCount // ignore: cast_nullable_to_non_nullable
                      as int?,
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            topicId: null == topicId
                ? _value.topicId
                : topicId // ignore: cast_nullable_to_non_nullable
                      as int,
            postNo: null == postNo
                ? _value.postNo
                : postNo // ignore: cast_nullable_to_non_nullable
                      as int,
            url: null == url
                ? _value.url
                : url // ignore: cast_nullable_to_non_nullable
                      as String,
            excerpt: null == excerpt
                ? _value.excerpt
                : excerpt // ignore: cast_nullable_to_non_nullable
                      as String,
            createdAt: null == createdAt
                ? _value.createdAt
                : createdAt // ignore: cast_nullable_to_non_nullable
                      as String,
            topicTitle: null == topicTitle
                ? _value.topicTitle
                : topicTitle // ignore: cast_nullable_to_non_nullable
                      as String,
            parentAuthor: freezed == parentAuthor
                ? _value.parentAuthor
                : parentAuthor // ignore: cast_nullable_to_non_nullable
                      as UserBriefPayload?,
            parentExcerpt: null == parentExcerpt
                ? _value.parentExcerpt
                : parentExcerpt // ignore: cast_nullable_to_non_nullable
                      as String,
            parentCreatedAt: null == parentCreatedAt
                ? _value.parentCreatedAt
                : parentCreatedAt // ignore: cast_nullable_to_non_nullable
                      as String,
            parentPostNo: freezed == parentPostNo
                ? _value.parentPostNo
                : parentPostNo // ignore: cast_nullable_to_non_nullable
                      as int?,
            topicReplyCount: null == topicReplyCount
                ? _value.topicReplyCount
                : topicReplyCount // ignore: cast_nullable_to_non_nullable
                      as int,
            topicViewCount: null == topicViewCount
                ? _value.topicViewCount
                : topicViewCount // ignore: cast_nullable_to_non_nullable
                      as int,
          )
          as $Val,
    );
  }

  /// Create a copy of UserReplyPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserBriefPayloadCopyWith<$Res>? get parentAuthor {
    if (_value.parentAuthor == null) {
      return null;
    }

    return $UserBriefPayloadCopyWith<$Res>(_value.parentAuthor!, (value) {
      return _then(_value.copyWith(parentAuthor: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$UserReplyPayloadImplCopyWith<$Res>
    implements $UserReplyPayloadCopyWith<$Res> {
  factory _$$UserReplyPayloadImplCopyWith(
    _$UserReplyPayloadImpl value,
    $Res Function(_$UserReplyPayloadImpl) then,
  ) = __$$UserReplyPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    bool? liked,
    bool? bookmarked,
    int? likeCount,
    int id,
    int topicId,
    int postNo,
    String url,
    String excerpt,
    String createdAt,
    String topicTitle,
    UserBriefPayload? parentAuthor,
    String parentExcerpt,
    String parentCreatedAt,
    int? parentPostNo,
    int topicReplyCount,
    int topicViewCount,
  });

  @override
  $UserBriefPayloadCopyWith<$Res>? get parentAuthor;
}

/// @nodoc
class __$$UserReplyPayloadImplCopyWithImpl<$Res>
    extends _$UserReplyPayloadCopyWithImpl<$Res, _$UserReplyPayloadImpl>
    implements _$$UserReplyPayloadImplCopyWith<$Res> {
  __$$UserReplyPayloadImplCopyWithImpl(
    _$UserReplyPayloadImpl _value,
    $Res Function(_$UserReplyPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserReplyPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? liked = freezed,
    Object? bookmarked = freezed,
    Object? likeCount = freezed,
    Object? id = null,
    Object? topicId = null,
    Object? postNo = null,
    Object? url = null,
    Object? excerpt = null,
    Object? createdAt = null,
    Object? topicTitle = null,
    Object? parentAuthor = freezed,
    Object? parentExcerpt = null,
    Object? parentCreatedAt = null,
    Object? parentPostNo = freezed,
    Object? topicReplyCount = null,
    Object? topicViewCount = null,
  }) {
    return _then(
      _$UserReplyPayloadImpl(
        liked: freezed == liked
            ? _value.liked
            : liked // ignore: cast_nullable_to_non_nullable
                  as bool?,
        bookmarked: freezed == bookmarked
            ? _value.bookmarked
            : bookmarked // ignore: cast_nullable_to_non_nullable
                  as bool?,
        likeCount: freezed == likeCount
            ? _value.likeCount
            : likeCount // ignore: cast_nullable_to_non_nullable
                  as int?,
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        topicId: null == topicId
            ? _value.topicId
            : topicId // ignore: cast_nullable_to_non_nullable
                  as int,
        postNo: null == postNo
            ? _value.postNo
            : postNo // ignore: cast_nullable_to_non_nullable
                  as int,
        url: null == url
            ? _value.url
            : url // ignore: cast_nullable_to_non_nullable
                  as String,
        excerpt: null == excerpt
            ? _value.excerpt
            : excerpt // ignore: cast_nullable_to_non_nullable
                  as String,
        createdAt: null == createdAt
            ? _value.createdAt
            : createdAt // ignore: cast_nullable_to_non_nullable
                  as String,
        topicTitle: null == topicTitle
            ? _value.topicTitle
            : topicTitle // ignore: cast_nullable_to_non_nullable
                  as String,
        parentAuthor: freezed == parentAuthor
            ? _value.parentAuthor
            : parentAuthor // ignore: cast_nullable_to_non_nullable
                  as UserBriefPayload?,
        parentExcerpt: null == parentExcerpt
            ? _value.parentExcerpt
            : parentExcerpt // ignore: cast_nullable_to_non_nullable
                  as String,
        parentCreatedAt: null == parentCreatedAt
            ? _value.parentCreatedAt
            : parentCreatedAt // ignore: cast_nullable_to_non_nullable
                  as String,
        parentPostNo: freezed == parentPostNo
            ? _value.parentPostNo
            : parentPostNo // ignore: cast_nullable_to_non_nullable
                  as int?,
        topicReplyCount: null == topicReplyCount
            ? _value.topicReplyCount
            : topicReplyCount // ignore: cast_nullable_to_non_nullable
                  as int,
        topicViewCount: null == topicViewCount
            ? _value.topicViewCount
            : topicViewCount // ignore: cast_nullable_to_non_nullable
                  as int,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$UserReplyPayloadImpl implements _UserReplyPayload {
  const _$UserReplyPayloadImpl({
    this.liked,
    this.bookmarked,
    this.likeCount,
    required this.id,
    required this.topicId,
    required this.postNo,
    required this.url,
    required this.excerpt,
    required this.createdAt,
    required this.topicTitle,
    this.parentAuthor,
    this.parentExcerpt = '',
    this.parentCreatedAt = '',
    this.parentPostNo,
    this.topicReplyCount = 0,
    this.topicViewCount = 0,
  });

  factory _$UserReplyPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserReplyPayloadImplFromJson(json);

  @override
  final bool? liked;
  @override
  final bool? bookmarked;
  @override
  final int? likeCount;
  @override
  final int id;
  @override
  final int topicId;
  @override
  final int postNo;
  @override
  final String url;
  @override
  final String excerpt;
  @override
  final String createdAt;
  @override
  final String topicTitle;
  @override
  final UserBriefPayload? parentAuthor;
  @override
  @JsonKey()
  final String parentExcerpt;
  @override
  @JsonKey()
  final String parentCreatedAt;
  @override
  final int? parentPostNo;
  @override
  @JsonKey()
  final int topicReplyCount;
  @override
  @JsonKey()
  final int topicViewCount;

  @override
  String toString() {
    return 'UserReplyPayload(liked: $liked, bookmarked: $bookmarked, likeCount: $likeCount, id: $id, topicId: $topicId, postNo: $postNo, url: $url, excerpt: $excerpt, createdAt: $createdAt, topicTitle: $topicTitle, parentAuthor: $parentAuthor, parentExcerpt: $parentExcerpt, parentCreatedAt: $parentCreatedAt, parentPostNo: $parentPostNo, topicReplyCount: $topicReplyCount, topicViewCount: $topicViewCount)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserReplyPayloadImpl &&
            (identical(other.liked, liked) || other.liked == liked) &&
            (identical(other.bookmarked, bookmarked) ||
                other.bookmarked == bookmarked) &&
            (identical(other.likeCount, likeCount) ||
                other.likeCount == likeCount) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.topicId, topicId) || other.topicId == topicId) &&
            (identical(other.postNo, postNo) || other.postNo == postNo) &&
            (identical(other.url, url) || other.url == url) &&
            (identical(other.excerpt, excerpt) || other.excerpt == excerpt) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt) &&
            (identical(other.topicTitle, topicTitle) ||
                other.topicTitle == topicTitle) &&
            (identical(other.parentAuthor, parentAuthor) ||
                other.parentAuthor == parentAuthor) &&
            (identical(other.parentExcerpt, parentExcerpt) ||
                other.parentExcerpt == parentExcerpt) &&
            (identical(other.parentCreatedAt, parentCreatedAt) ||
                other.parentCreatedAt == parentCreatedAt) &&
            (identical(other.parentPostNo, parentPostNo) ||
                other.parentPostNo == parentPostNo) &&
            (identical(other.topicReplyCount, topicReplyCount) ||
                other.topicReplyCount == topicReplyCount) &&
            (identical(other.topicViewCount, topicViewCount) ||
                other.topicViewCount == topicViewCount));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    liked,
    bookmarked,
    likeCount,
    id,
    topicId,
    postNo,
    url,
    excerpt,
    createdAt,
    topicTitle,
    parentAuthor,
    parentExcerpt,
    parentCreatedAt,
    parentPostNo,
    topicReplyCount,
    topicViewCount,
  );

  /// Create a copy of UserReplyPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserReplyPayloadImplCopyWith<_$UserReplyPayloadImpl> get copyWith =>
      __$$UserReplyPayloadImplCopyWithImpl<_$UserReplyPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$UserReplyPayloadImplToJson(this);
  }
}

abstract class _UserReplyPayload implements UserReplyPayload {
  const factory _UserReplyPayload({
    final bool? liked,
    final bool? bookmarked,
    final int? likeCount,
    required final int id,
    required final int topicId,
    required final int postNo,
    required final String url,
    required final String excerpt,
    required final String createdAt,
    required final String topicTitle,
    final UserBriefPayload? parentAuthor,
    final String parentExcerpt,
    final String parentCreatedAt,
    final int? parentPostNo,
    final int topicReplyCount,
    final int topicViewCount,
  }) = _$UserReplyPayloadImpl;

  factory _UserReplyPayload.fromJson(Map<String, dynamic> json) =
      _$UserReplyPayloadImpl.fromJson;

  @override
  bool? get liked;
  @override
  bool? get bookmarked;
  @override
  int? get likeCount;
  @override
  int get id;
  @override
  int get topicId;
  @override
  int get postNo;
  @override
  String get url;
  @override
  String get excerpt;
  @override
  String get createdAt;
  @override
  String get topicTitle;
  @override
  UserBriefPayload? get parentAuthor;
  @override
  String get parentExcerpt;
  @override
  String get parentCreatedAt;
  @override
  int? get parentPostNo;
  @override
  int get topicReplyCount;
  @override
  int get topicViewCount;

  /// Create a copy of UserReplyPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserReplyPayloadImplCopyWith<_$UserReplyPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

UserLikePayload _$UserLikePayloadFromJson(Map<String, dynamic> json) {
  return _UserLikePayload.fromJson(json);
}

/// @nodoc
mixin _$UserLikePayload {
  UserBriefPayload? get author => throw _privateConstructorUsedError;
  String? get excerpt => throw _privateConstructorUsedError;
  String? get thumbnailUrl => throw _privateConstructorUsedError;
  int get id => throw _privateConstructorUsedError;
  int get topicId => throw _privateConstructorUsedError;
  String get title => throw _privateConstructorUsedError;
  String get url => throw _privateConstructorUsedError;
  String get likedAt => throw _privateConstructorUsedError;

  /// Serializes this UserLikePayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserLikePayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserLikePayloadCopyWith<UserLikePayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserLikePayloadCopyWith<$Res> {
  factory $UserLikePayloadCopyWith(
    UserLikePayload value,
    $Res Function(UserLikePayload) then,
  ) = _$UserLikePayloadCopyWithImpl<$Res, UserLikePayload>;
  @useResult
  $Res call({
    UserBriefPayload? author,
    String? excerpt,
    String? thumbnailUrl,
    int id,
    int topicId,
    String title,
    String url,
    String likedAt,
  });

  $UserBriefPayloadCopyWith<$Res>? get author;
}

/// @nodoc
class _$UserLikePayloadCopyWithImpl<$Res, $Val extends UserLikePayload>
    implements $UserLikePayloadCopyWith<$Res> {
  _$UserLikePayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserLikePayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? author = freezed,
    Object? excerpt = freezed,
    Object? thumbnailUrl = freezed,
    Object? id = null,
    Object? topicId = null,
    Object? title = null,
    Object? url = null,
    Object? likedAt = null,
  }) {
    return _then(
      _value.copyWith(
            author: freezed == author
                ? _value.author
                : author // ignore: cast_nullable_to_non_nullable
                      as UserBriefPayload?,
            excerpt: freezed == excerpt
                ? _value.excerpt
                : excerpt // ignore: cast_nullable_to_non_nullable
                      as String?,
            thumbnailUrl: freezed == thumbnailUrl
                ? _value.thumbnailUrl
                : thumbnailUrl // ignore: cast_nullable_to_non_nullable
                      as String?,
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            topicId: null == topicId
                ? _value.topicId
                : topicId // ignore: cast_nullable_to_non_nullable
                      as int,
            title: null == title
                ? _value.title
                : title // ignore: cast_nullable_to_non_nullable
                      as String,
            url: null == url
                ? _value.url
                : url // ignore: cast_nullable_to_non_nullable
                      as String,
            likedAt: null == likedAt
                ? _value.likedAt
                : likedAt // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }

  /// Create a copy of UserLikePayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserBriefPayloadCopyWith<$Res>? get author {
    if (_value.author == null) {
      return null;
    }

    return $UserBriefPayloadCopyWith<$Res>(_value.author!, (value) {
      return _then(_value.copyWith(author: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$UserLikePayloadImplCopyWith<$Res>
    implements $UserLikePayloadCopyWith<$Res> {
  factory _$$UserLikePayloadImplCopyWith(
    _$UserLikePayloadImpl value,
    $Res Function(_$UserLikePayloadImpl) then,
  ) = __$$UserLikePayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    UserBriefPayload? author,
    String? excerpt,
    String? thumbnailUrl,
    int id,
    int topicId,
    String title,
    String url,
    String likedAt,
  });

  @override
  $UserBriefPayloadCopyWith<$Res>? get author;
}

/// @nodoc
class __$$UserLikePayloadImplCopyWithImpl<$Res>
    extends _$UserLikePayloadCopyWithImpl<$Res, _$UserLikePayloadImpl>
    implements _$$UserLikePayloadImplCopyWith<$Res> {
  __$$UserLikePayloadImplCopyWithImpl(
    _$UserLikePayloadImpl _value,
    $Res Function(_$UserLikePayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserLikePayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? author = freezed,
    Object? excerpt = freezed,
    Object? thumbnailUrl = freezed,
    Object? id = null,
    Object? topicId = null,
    Object? title = null,
    Object? url = null,
    Object? likedAt = null,
  }) {
    return _then(
      _$UserLikePayloadImpl(
        author: freezed == author
            ? _value.author
            : author // ignore: cast_nullable_to_non_nullable
                  as UserBriefPayload?,
        excerpt: freezed == excerpt
            ? _value.excerpt
            : excerpt // ignore: cast_nullable_to_non_nullable
                  as String?,
        thumbnailUrl: freezed == thumbnailUrl
            ? _value.thumbnailUrl
            : thumbnailUrl // ignore: cast_nullable_to_non_nullable
                  as String?,
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        topicId: null == topicId
            ? _value.topicId
            : topicId // ignore: cast_nullable_to_non_nullable
                  as int,
        title: null == title
            ? _value.title
            : title // ignore: cast_nullable_to_non_nullable
                  as String,
        url: null == url
            ? _value.url
            : url // ignore: cast_nullable_to_non_nullable
                  as String,
        likedAt: null == likedAt
            ? _value.likedAt
            : likedAt // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$UserLikePayloadImpl implements _UserLikePayload {
  const _$UserLikePayloadImpl({
    this.author,
    this.excerpt,
    this.thumbnailUrl,
    required this.id,
    required this.topicId,
    required this.title,
    required this.url,
    required this.likedAt,
  });

  factory _$UserLikePayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserLikePayloadImplFromJson(json);

  @override
  final UserBriefPayload? author;
  @override
  final String? excerpt;
  @override
  final String? thumbnailUrl;
  @override
  final int id;
  @override
  final int topicId;
  @override
  final String title;
  @override
  final String url;
  @override
  final String likedAt;

  @override
  String toString() {
    return 'UserLikePayload(author: $author, excerpt: $excerpt, thumbnailUrl: $thumbnailUrl, id: $id, topicId: $topicId, title: $title, url: $url, likedAt: $likedAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserLikePayloadImpl &&
            (identical(other.author, author) || other.author == author) &&
            (identical(other.excerpt, excerpt) || other.excerpt == excerpt) &&
            (identical(other.thumbnailUrl, thumbnailUrl) ||
                other.thumbnailUrl == thumbnailUrl) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.topicId, topicId) || other.topicId == topicId) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.url, url) || other.url == url) &&
            (identical(other.likedAt, likedAt) || other.likedAt == likedAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    author,
    excerpt,
    thumbnailUrl,
    id,
    topicId,
    title,
    url,
    likedAt,
  );

  /// Create a copy of UserLikePayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserLikePayloadImplCopyWith<_$UserLikePayloadImpl> get copyWith =>
      __$$UserLikePayloadImplCopyWithImpl<_$UserLikePayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$UserLikePayloadImplToJson(this);
  }
}

abstract class _UserLikePayload implements UserLikePayload {
  const factory _UserLikePayload({
    final UserBriefPayload? author,
    final String? excerpt,
    final String? thumbnailUrl,
    required final int id,
    required final int topicId,
    required final String title,
    required final String url,
    required final String likedAt,
  }) = _$UserLikePayloadImpl;

  factory _UserLikePayload.fromJson(Map<String, dynamic> json) =
      _$UserLikePayloadImpl.fromJson;

  @override
  UserBriefPayload? get author;
  @override
  String? get excerpt;
  @override
  String? get thumbnailUrl;
  @override
  int get id;
  @override
  int get topicId;
  @override
  String get title;
  @override
  String get url;
  @override
  String get likedAt;

  /// Create a copy of UserLikePayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserLikePayloadImplCopyWith<_$UserLikePayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

UserBookmarkPayload _$UserBookmarkPayloadFromJson(Map<String, dynamic> json) {
  return _UserBookmarkPayload.fromJson(json);
}

/// @nodoc
mixin _$UserBookmarkPayload {
  UserBriefPayload? get author => throw _privateConstructorUsedError;
  String? get thumbnailUrl => throw _privateConstructorUsedError;
  int get id => throw _privateConstructorUsedError;
  String get type => throw _privateConstructorUsedError;
  int get topicId => throw _privateConstructorUsedError;
  int? get postId => throw _privateConstructorUsedError;
  int? get postNo => throw _privateConstructorUsedError;
  String get title => throw _privateConstructorUsedError;
  String? get excerpt => throw _privateConstructorUsedError;
  String get url => throw _privateConstructorUsedError;
  String get bookmarkedAt => throw _privateConstructorUsedError;

  /// Serializes this UserBookmarkPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserBookmarkPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserBookmarkPayloadCopyWith<UserBookmarkPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserBookmarkPayloadCopyWith<$Res> {
  factory $UserBookmarkPayloadCopyWith(
    UserBookmarkPayload value,
    $Res Function(UserBookmarkPayload) then,
  ) = _$UserBookmarkPayloadCopyWithImpl<$Res, UserBookmarkPayload>;
  @useResult
  $Res call({
    UserBriefPayload? author,
    String? thumbnailUrl,
    int id,
    String type,
    int topicId,
    int? postId,
    int? postNo,
    String title,
    String? excerpt,
    String url,
    String bookmarkedAt,
  });

  $UserBriefPayloadCopyWith<$Res>? get author;
}

/// @nodoc
class _$UserBookmarkPayloadCopyWithImpl<$Res, $Val extends UserBookmarkPayload>
    implements $UserBookmarkPayloadCopyWith<$Res> {
  _$UserBookmarkPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserBookmarkPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? author = freezed,
    Object? thumbnailUrl = freezed,
    Object? id = null,
    Object? type = null,
    Object? topicId = null,
    Object? postId = freezed,
    Object? postNo = freezed,
    Object? title = null,
    Object? excerpt = freezed,
    Object? url = null,
    Object? bookmarkedAt = null,
  }) {
    return _then(
      _value.copyWith(
            author: freezed == author
                ? _value.author
                : author // ignore: cast_nullable_to_non_nullable
                      as UserBriefPayload?,
            thumbnailUrl: freezed == thumbnailUrl
                ? _value.thumbnailUrl
                : thumbnailUrl // ignore: cast_nullable_to_non_nullable
                      as String?,
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            type: null == type
                ? _value.type
                : type // ignore: cast_nullable_to_non_nullable
                      as String,
            topicId: null == topicId
                ? _value.topicId
                : topicId // ignore: cast_nullable_to_non_nullable
                      as int,
            postId: freezed == postId
                ? _value.postId
                : postId // ignore: cast_nullable_to_non_nullable
                      as int?,
            postNo: freezed == postNo
                ? _value.postNo
                : postNo // ignore: cast_nullable_to_non_nullable
                      as int?,
            title: null == title
                ? _value.title
                : title // ignore: cast_nullable_to_non_nullable
                      as String,
            excerpt: freezed == excerpt
                ? _value.excerpt
                : excerpt // ignore: cast_nullable_to_non_nullable
                      as String?,
            url: null == url
                ? _value.url
                : url // ignore: cast_nullable_to_non_nullable
                      as String,
            bookmarkedAt: null == bookmarkedAt
                ? _value.bookmarkedAt
                : bookmarkedAt // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }

  /// Create a copy of UserBookmarkPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserBriefPayloadCopyWith<$Res>? get author {
    if (_value.author == null) {
      return null;
    }

    return $UserBriefPayloadCopyWith<$Res>(_value.author!, (value) {
      return _then(_value.copyWith(author: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$UserBookmarkPayloadImplCopyWith<$Res>
    implements $UserBookmarkPayloadCopyWith<$Res> {
  factory _$$UserBookmarkPayloadImplCopyWith(
    _$UserBookmarkPayloadImpl value,
    $Res Function(_$UserBookmarkPayloadImpl) then,
  ) = __$$UserBookmarkPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    UserBriefPayload? author,
    String? thumbnailUrl,
    int id,
    String type,
    int topicId,
    int? postId,
    int? postNo,
    String title,
    String? excerpt,
    String url,
    String bookmarkedAt,
  });

  @override
  $UserBriefPayloadCopyWith<$Res>? get author;
}

/// @nodoc
class __$$UserBookmarkPayloadImplCopyWithImpl<$Res>
    extends _$UserBookmarkPayloadCopyWithImpl<$Res, _$UserBookmarkPayloadImpl>
    implements _$$UserBookmarkPayloadImplCopyWith<$Res> {
  __$$UserBookmarkPayloadImplCopyWithImpl(
    _$UserBookmarkPayloadImpl _value,
    $Res Function(_$UserBookmarkPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserBookmarkPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? author = freezed,
    Object? thumbnailUrl = freezed,
    Object? id = null,
    Object? type = null,
    Object? topicId = null,
    Object? postId = freezed,
    Object? postNo = freezed,
    Object? title = null,
    Object? excerpt = freezed,
    Object? url = null,
    Object? bookmarkedAt = null,
  }) {
    return _then(
      _$UserBookmarkPayloadImpl(
        author: freezed == author
            ? _value.author
            : author // ignore: cast_nullable_to_non_nullable
                  as UserBriefPayload?,
        thumbnailUrl: freezed == thumbnailUrl
            ? _value.thumbnailUrl
            : thumbnailUrl // ignore: cast_nullable_to_non_nullable
                  as String?,
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        type: null == type
            ? _value.type
            : type // ignore: cast_nullable_to_non_nullable
                  as String,
        topicId: null == topicId
            ? _value.topicId
            : topicId // ignore: cast_nullable_to_non_nullable
                  as int,
        postId: freezed == postId
            ? _value.postId
            : postId // ignore: cast_nullable_to_non_nullable
                  as int?,
        postNo: freezed == postNo
            ? _value.postNo
            : postNo // ignore: cast_nullable_to_non_nullable
                  as int?,
        title: null == title
            ? _value.title
            : title // ignore: cast_nullable_to_non_nullable
                  as String,
        excerpt: freezed == excerpt
            ? _value.excerpt
            : excerpt // ignore: cast_nullable_to_non_nullable
                  as String?,
        url: null == url
            ? _value.url
            : url // ignore: cast_nullable_to_non_nullable
                  as String,
        bookmarkedAt: null == bookmarkedAt
            ? _value.bookmarkedAt
            : bookmarkedAt // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$UserBookmarkPayloadImpl implements _UserBookmarkPayload {
  const _$UserBookmarkPayloadImpl({
    this.author,
    this.thumbnailUrl,
    required this.id,
    required this.type,
    required this.topicId,
    this.postId,
    this.postNo,
    required this.title,
    this.excerpt,
    required this.url,
    required this.bookmarkedAt,
  });

  factory _$UserBookmarkPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserBookmarkPayloadImplFromJson(json);

  @override
  final UserBriefPayload? author;
  @override
  final String? thumbnailUrl;
  @override
  final int id;
  @override
  final String type;
  @override
  final int topicId;
  @override
  final int? postId;
  @override
  final int? postNo;
  @override
  final String title;
  @override
  final String? excerpt;
  @override
  final String url;
  @override
  final String bookmarkedAt;

  @override
  String toString() {
    return 'UserBookmarkPayload(author: $author, thumbnailUrl: $thumbnailUrl, id: $id, type: $type, topicId: $topicId, postId: $postId, postNo: $postNo, title: $title, excerpt: $excerpt, url: $url, bookmarkedAt: $bookmarkedAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserBookmarkPayloadImpl &&
            (identical(other.author, author) || other.author == author) &&
            (identical(other.thumbnailUrl, thumbnailUrl) ||
                other.thumbnailUrl == thumbnailUrl) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.type, type) || other.type == type) &&
            (identical(other.topicId, topicId) || other.topicId == topicId) &&
            (identical(other.postId, postId) || other.postId == postId) &&
            (identical(other.postNo, postNo) || other.postNo == postNo) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.excerpt, excerpt) || other.excerpt == excerpt) &&
            (identical(other.url, url) || other.url == url) &&
            (identical(other.bookmarkedAt, bookmarkedAt) ||
                other.bookmarkedAt == bookmarkedAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    author,
    thumbnailUrl,
    id,
    type,
    topicId,
    postId,
    postNo,
    title,
    excerpt,
    url,
    bookmarkedAt,
  );

  /// Create a copy of UserBookmarkPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserBookmarkPayloadImplCopyWith<_$UserBookmarkPayloadImpl> get copyWith =>
      __$$UserBookmarkPayloadImplCopyWithImpl<_$UserBookmarkPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$UserBookmarkPayloadImplToJson(this);
  }
}

abstract class _UserBookmarkPayload implements UserBookmarkPayload {
  const factory _UserBookmarkPayload({
    final UserBriefPayload? author,
    final String? thumbnailUrl,
    required final int id,
    required final String type,
    required final int topicId,
    final int? postId,
    final int? postNo,
    required final String title,
    final String? excerpt,
    required final String url,
    required final String bookmarkedAt,
  }) = _$UserBookmarkPayloadImpl;

  factory _UserBookmarkPayload.fromJson(Map<String, dynamic> json) =
      _$UserBookmarkPayloadImpl.fromJson;

  @override
  UserBriefPayload? get author;
  @override
  String? get thumbnailUrl;
  @override
  int get id;
  @override
  String get type;
  @override
  int get topicId;
  @override
  int? get postId;
  @override
  int? get postNo;
  @override
  String get title;
  @override
  String? get excerpt;
  @override
  String get url;
  @override
  String get bookmarkedAt;

  /// Create a copy of UserBookmarkPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserBookmarkPayloadImplCopyWith<_$UserBookmarkPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

UserConnectionPayload _$UserConnectionPayloadFromJson(
  Map<String, dynamic> json,
) {
  return _UserConnectionPayload.fromJson(json);
}

/// @nodoc
mixin _$UserConnectionPayload {
  @JsonKey(fromJson: UserDecoration.parse)
  UserDecoration? get decoration => throw _privateConstructorUsedError;
  int get id => throw _privateConstructorUsedError;
  String get username => throw _privateConstructorUsedError;
  String get nickname => throw _privateConstructorUsedError;
  String get avatarUrl => throw _privateConstructorUsedError;
  String get bio => throw _privateConstructorUsedError;
  String get url => throw _privateConstructorUsedError;
  bool? get isFollowing =>
      throw _privateConstructorUsedError; // viewer 视角：双向关注（issue #1320）。
  bool? get isMutualFollowing => throw _privateConstructorUsedError;
  bool get isSelf => throw _privateConstructorUsedError;

  /// Serializes this UserConnectionPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserConnectionPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserConnectionPayloadCopyWith<UserConnectionPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserConnectionPayloadCopyWith<$Res> {
  factory $UserConnectionPayloadCopyWith(
    UserConnectionPayload value,
    $Res Function(UserConnectionPayload) then,
  ) = _$UserConnectionPayloadCopyWithImpl<$Res, UserConnectionPayload>;
  @useResult
  $Res call({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    int id,
    String username,
    String nickname,
    String avatarUrl,
    String bio,
    String url,
    bool? isFollowing,
    bool? isMutualFollowing,
    bool isSelf,
  });
}

/// @nodoc
class _$UserConnectionPayloadCopyWithImpl<
  $Res,
  $Val extends UserConnectionPayload
>
    implements $UserConnectionPayloadCopyWith<$Res> {
  _$UserConnectionPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserConnectionPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? decoration = freezed,
    Object? id = null,
    Object? username = null,
    Object? nickname = null,
    Object? avatarUrl = null,
    Object? bio = null,
    Object? url = null,
    Object? isFollowing = freezed,
    Object? isMutualFollowing = freezed,
    Object? isSelf = null,
  }) {
    return _then(
      _value.copyWith(
            decoration: freezed == decoration
                ? _value.decoration
                : decoration // ignore: cast_nullable_to_non_nullable
                      as UserDecoration?,
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            username: null == username
                ? _value.username
                : username // ignore: cast_nullable_to_non_nullable
                      as String,
            nickname: null == nickname
                ? _value.nickname
                : nickname // ignore: cast_nullable_to_non_nullable
                      as String,
            avatarUrl: null == avatarUrl
                ? _value.avatarUrl
                : avatarUrl // ignore: cast_nullable_to_non_nullable
                      as String,
            bio: null == bio
                ? _value.bio
                : bio // ignore: cast_nullable_to_non_nullable
                      as String,
            url: null == url
                ? _value.url
                : url // ignore: cast_nullable_to_non_nullable
                      as String,
            isFollowing: freezed == isFollowing
                ? _value.isFollowing
                : isFollowing // ignore: cast_nullable_to_non_nullable
                      as bool?,
            isMutualFollowing: freezed == isMutualFollowing
                ? _value.isMutualFollowing
                : isMutualFollowing // ignore: cast_nullable_to_non_nullable
                      as bool?,
            isSelf: null == isSelf
                ? _value.isSelf
                : isSelf // ignore: cast_nullable_to_non_nullable
                      as bool,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$UserConnectionPayloadImplCopyWith<$Res>
    implements $UserConnectionPayloadCopyWith<$Res> {
  factory _$$UserConnectionPayloadImplCopyWith(
    _$UserConnectionPayloadImpl value,
    $Res Function(_$UserConnectionPayloadImpl) then,
  ) = __$$UserConnectionPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    int id,
    String username,
    String nickname,
    String avatarUrl,
    String bio,
    String url,
    bool? isFollowing,
    bool? isMutualFollowing,
    bool isSelf,
  });
}

/// @nodoc
class __$$UserConnectionPayloadImplCopyWithImpl<$Res>
    extends
        _$UserConnectionPayloadCopyWithImpl<$Res, _$UserConnectionPayloadImpl>
    implements _$$UserConnectionPayloadImplCopyWith<$Res> {
  __$$UserConnectionPayloadImplCopyWithImpl(
    _$UserConnectionPayloadImpl _value,
    $Res Function(_$UserConnectionPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserConnectionPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? decoration = freezed,
    Object? id = null,
    Object? username = null,
    Object? nickname = null,
    Object? avatarUrl = null,
    Object? bio = null,
    Object? url = null,
    Object? isFollowing = freezed,
    Object? isMutualFollowing = freezed,
    Object? isSelf = null,
  }) {
    return _then(
      _$UserConnectionPayloadImpl(
        decoration: freezed == decoration
            ? _value.decoration
            : decoration // ignore: cast_nullable_to_non_nullable
                  as UserDecoration?,
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        username: null == username
            ? _value.username
            : username // ignore: cast_nullable_to_non_nullable
                  as String,
        nickname: null == nickname
            ? _value.nickname
            : nickname // ignore: cast_nullable_to_non_nullable
                  as String,
        avatarUrl: null == avatarUrl
            ? _value.avatarUrl
            : avatarUrl // ignore: cast_nullable_to_non_nullable
                  as String,
        bio: null == bio
            ? _value.bio
            : bio // ignore: cast_nullable_to_non_nullable
                  as String,
        url: null == url
            ? _value.url
            : url // ignore: cast_nullable_to_non_nullable
                  as String,
        isFollowing: freezed == isFollowing
            ? _value.isFollowing
            : isFollowing // ignore: cast_nullable_to_non_nullable
                  as bool?,
        isMutualFollowing: freezed == isMutualFollowing
            ? _value.isMutualFollowing
            : isMutualFollowing // ignore: cast_nullable_to_non_nullable
                  as bool?,
        isSelf: null == isSelf
            ? _value.isSelf
            : isSelf // ignore: cast_nullable_to_non_nullable
                  as bool,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$UserConnectionPayloadImpl implements _UserConnectionPayload {
  const _$UserConnectionPayloadImpl({
    @JsonKey(fromJson: UserDecoration.parse) this.decoration,
    required this.id,
    required this.username,
    required this.nickname,
    required this.avatarUrl,
    required this.bio,
    required this.url,
    this.isFollowing,
    this.isMutualFollowing,
    this.isSelf = false,
  });

  factory _$UserConnectionPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserConnectionPayloadImplFromJson(json);

  @override
  @JsonKey(fromJson: UserDecoration.parse)
  final UserDecoration? decoration;
  @override
  final int id;
  @override
  final String username;
  @override
  final String nickname;
  @override
  final String avatarUrl;
  @override
  final String bio;
  @override
  final String url;
  @override
  final bool? isFollowing;
  // viewer 视角：双向关注（issue #1320）。
  @override
  final bool? isMutualFollowing;
  @override
  @JsonKey()
  final bool isSelf;

  @override
  String toString() {
    return 'UserConnectionPayload(decoration: $decoration, id: $id, username: $username, nickname: $nickname, avatarUrl: $avatarUrl, bio: $bio, url: $url, isFollowing: $isFollowing, isMutualFollowing: $isMutualFollowing, isSelf: $isSelf)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserConnectionPayloadImpl &&
            (identical(other.decoration, decoration) ||
                other.decoration == decoration) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.username, username) ||
                other.username == username) &&
            (identical(other.nickname, nickname) ||
                other.nickname == nickname) &&
            (identical(other.avatarUrl, avatarUrl) ||
                other.avatarUrl == avatarUrl) &&
            (identical(other.bio, bio) || other.bio == bio) &&
            (identical(other.url, url) || other.url == url) &&
            (identical(other.isFollowing, isFollowing) ||
                other.isFollowing == isFollowing) &&
            (identical(other.isMutualFollowing, isMutualFollowing) ||
                other.isMutualFollowing == isMutualFollowing) &&
            (identical(other.isSelf, isSelf) || other.isSelf == isSelf));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    decoration,
    id,
    username,
    nickname,
    avatarUrl,
    bio,
    url,
    isFollowing,
    isMutualFollowing,
    isSelf,
  );

  /// Create a copy of UserConnectionPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserConnectionPayloadImplCopyWith<_$UserConnectionPayloadImpl>
  get copyWith =>
      __$$UserConnectionPayloadImplCopyWithImpl<_$UserConnectionPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$UserConnectionPayloadImplToJson(this);
  }
}

abstract class _UserConnectionPayload implements UserConnectionPayload {
  const factory _UserConnectionPayload({
    @JsonKey(fromJson: UserDecoration.parse) final UserDecoration? decoration,
    required final int id,
    required final String username,
    required final String nickname,
    required final String avatarUrl,
    required final String bio,
    required final String url,
    final bool? isFollowing,
    final bool? isMutualFollowing,
    final bool isSelf,
  }) = _$UserConnectionPayloadImpl;

  factory _UserConnectionPayload.fromJson(Map<String, dynamic> json) =
      _$UserConnectionPayloadImpl.fromJson;

  @override
  @JsonKey(fromJson: UserDecoration.parse)
  UserDecoration? get decoration;
  @override
  int get id;
  @override
  String get username;
  @override
  String get nickname;
  @override
  String get avatarUrl;
  @override
  String get bio;
  @override
  String get url;
  @override
  bool? get isFollowing; // viewer 视角：双向关注（issue #1320）。
  @override
  bool? get isMutualFollowing;
  @override
  bool get isSelf;

  /// Create a copy of UserConnectionPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserConnectionPayloadImplCopyWith<_$UserConnectionPayloadImpl>
  get copyWith => throw _privateConstructorUsedError;
}

UserRepostPayload _$UserRepostPayloadFromJson(Map<String, dynamic> json) {
  return _UserRepostPayload.fromJson(json);
}

/// @nodoc
mixin _$UserRepostPayload {
  int get id => throw _privateConstructorUsedError;
  TopicPayload get topic => throw _privateConstructorUsedError;
  String get repostedAt => throw _privateConstructorUsedError;

  /// Serializes this UserRepostPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserRepostPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserRepostPayloadCopyWith<UserRepostPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserRepostPayloadCopyWith<$Res> {
  factory $UserRepostPayloadCopyWith(
    UserRepostPayload value,
    $Res Function(UserRepostPayload) then,
  ) = _$UserRepostPayloadCopyWithImpl<$Res, UserRepostPayload>;
  @useResult
  $Res call({int id, TopicPayload topic, String repostedAt});

  $TopicPayloadCopyWith<$Res> get topic;
}

/// @nodoc
class _$UserRepostPayloadCopyWithImpl<$Res, $Val extends UserRepostPayload>
    implements $UserRepostPayloadCopyWith<$Res> {
  _$UserRepostPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserRepostPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? topic = null,
    Object? repostedAt = null,
  }) {
    return _then(
      _value.copyWith(
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            topic: null == topic
                ? _value.topic
                : topic // ignore: cast_nullable_to_non_nullable
                      as TopicPayload,
            repostedAt: null == repostedAt
                ? _value.repostedAt
                : repostedAt // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }

  /// Create a copy of UserRepostPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $TopicPayloadCopyWith<$Res> get topic {
    return $TopicPayloadCopyWith<$Res>(_value.topic, (value) {
      return _then(_value.copyWith(topic: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$UserRepostPayloadImplCopyWith<$Res>
    implements $UserRepostPayloadCopyWith<$Res> {
  factory _$$UserRepostPayloadImplCopyWith(
    _$UserRepostPayloadImpl value,
    $Res Function(_$UserRepostPayloadImpl) then,
  ) = __$$UserRepostPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({int id, TopicPayload topic, String repostedAt});

  @override
  $TopicPayloadCopyWith<$Res> get topic;
}

/// @nodoc
class __$$UserRepostPayloadImplCopyWithImpl<$Res>
    extends _$UserRepostPayloadCopyWithImpl<$Res, _$UserRepostPayloadImpl>
    implements _$$UserRepostPayloadImplCopyWith<$Res> {
  __$$UserRepostPayloadImplCopyWithImpl(
    _$UserRepostPayloadImpl _value,
    $Res Function(_$UserRepostPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserRepostPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? topic = null,
    Object? repostedAt = null,
  }) {
    return _then(
      _$UserRepostPayloadImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        topic: null == topic
            ? _value.topic
            : topic // ignore: cast_nullable_to_non_nullable
                  as TopicPayload,
        repostedAt: null == repostedAt
            ? _value.repostedAt
            : repostedAt // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$UserRepostPayloadImpl implements _UserRepostPayload {
  const _$UserRepostPayloadImpl({
    required this.id,
    required this.topic,
    required this.repostedAt,
  });

  factory _$UserRepostPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserRepostPayloadImplFromJson(json);

  @override
  final int id;
  @override
  final TopicPayload topic;
  @override
  final String repostedAt;

  @override
  String toString() {
    return 'UserRepostPayload(id: $id, topic: $topic, repostedAt: $repostedAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserRepostPayloadImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.topic, topic) || other.topic == topic) &&
            (identical(other.repostedAt, repostedAt) ||
                other.repostedAt == repostedAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, id, topic, repostedAt);

  /// Create a copy of UserRepostPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserRepostPayloadImplCopyWith<_$UserRepostPayloadImpl> get copyWith =>
      __$$UserRepostPayloadImplCopyWithImpl<_$UserRepostPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$UserRepostPayloadImplToJson(this);
  }
}

abstract class _UserRepostPayload implements UserRepostPayload {
  const factory _UserRepostPayload({
    required final int id,
    required final TopicPayload topic,
    required final String repostedAt,
  }) = _$UserRepostPayloadImpl;

  factory _UserRepostPayload.fromJson(Map<String, dynamic> json) =
      _$UserRepostPayloadImpl.fromJson;

  @override
  int get id;
  @override
  TopicPayload get topic;
  @override
  String get repostedAt;

  /// Create a copy of UserRepostPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserRepostPayloadImplCopyWith<_$UserRepostPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

UserProfileProps _$UserProfilePropsFromJson(Map<String, dynamic> json) {
  return _UserProfileProps.fromJson(json);
}

/// @nodoc
mixin _$UserProfileProps {
  UserCardPayload get user => throw _privateConstructorUsedError;
  String get section => throw _privateConstructorUsedError;
  String get activityTab => throw _privateConstructorUsedError;
  List<TabItemPayload> get tabs =>
      throw _privateConstructorUsedError; // 容错：旧后端（< 2026-09-06 修复）在 summary 等非 activity 区块把
  // activityTabs 序列化为 null（违反 TS 契约），defaultValue 对显式 null
  // 与缺键均生效；后端源头修复见 payload.go buildUserProfileActivityTabs。
  @JsonKey(defaultValue: [])
  List<TabItemPayload> get activityTabs => throw _privateConstructorUsedError;
  PaginationPayload get pagination => throw _privateConstructorUsedError;
  @JsonKey(defaultValue: [])
  List<UserBadgePayload> get badges => throw _privateConstructorUsedError;
  List<TopicPayload> get topics => throw _privateConstructorUsedError;
  @JsonKey(defaultValue: [])
  List<UserRepostPayload> get reposts => throw _privateConstructorUsedError;
  List<UserActivityPayload> get activities =>
      throw _privateConstructorUsedError;
  @JsonKey(defaultValue: [])
  List<UserReplyPayload> get replies => throw _privateConstructorUsedError;
  List<UserLikePayload> get likes => throw _privateConstructorUsedError;
  List<UserBookmarkPayload> get bookmarks => throw _privateConstructorUsedError;
  List<UserConnectionPayload> get following =>
      throw _privateConstructorUsedError;
  List<UserConnectionPayload> get followers =>
      throw _privateConstructorUsedError;
  bool get isOwnProfile => throw _privateConstructorUsedError;
  bool get canManageAgent => throw _privateConstructorUsedError;
  bool get canMessage => throw _privateConstructorUsedError;
  bool get canFollow => throw _privateConstructorUsedError;
  String get messageUrl => throw _privateConstructorUsedError;
  String get settingsUrl => throw _privateConstructorUsedError;

  /// issue #1124: server-resolved section visibility. Servers without
  /// profile privacy omit it, and every section is then public.
  UserProfileVisibilityPayload get visibility =>
      throw _privateConstructorUsedError;

  /// Serializes this UserProfileProps to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserProfileProps
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserProfilePropsCopyWith<UserProfileProps> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserProfilePropsCopyWith<$Res> {
  factory $UserProfilePropsCopyWith(
    UserProfileProps value,
    $Res Function(UserProfileProps) then,
  ) = _$UserProfilePropsCopyWithImpl<$Res, UserProfileProps>;
  @useResult
  $Res call({
    UserCardPayload user,
    String section,
    String activityTab,
    List<TabItemPayload> tabs,
    @JsonKey(defaultValue: []) List<TabItemPayload> activityTabs,
    PaginationPayload pagination,
    @JsonKey(defaultValue: []) List<UserBadgePayload> badges,
    List<TopicPayload> topics,
    @JsonKey(defaultValue: []) List<UserRepostPayload> reposts,
    List<UserActivityPayload> activities,
    @JsonKey(defaultValue: []) List<UserReplyPayload> replies,
    List<UserLikePayload> likes,
    List<UserBookmarkPayload> bookmarks,
    List<UserConnectionPayload> following,
    List<UserConnectionPayload> followers,
    bool isOwnProfile,
    bool canManageAgent,
    bool canMessage,
    bool canFollow,
    String messageUrl,
    String settingsUrl,
    UserProfileVisibilityPayload visibility,
  });

  $UserCardPayloadCopyWith<$Res> get user;
  $PaginationPayloadCopyWith<$Res> get pagination;
}

/// @nodoc
class _$UserProfilePropsCopyWithImpl<$Res, $Val extends UserProfileProps>
    implements $UserProfilePropsCopyWith<$Res> {
  _$UserProfilePropsCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserProfileProps
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? user = null,
    Object? section = null,
    Object? activityTab = null,
    Object? tabs = null,
    Object? activityTabs = null,
    Object? pagination = null,
    Object? badges = null,
    Object? topics = null,
    Object? reposts = null,
    Object? activities = null,
    Object? replies = null,
    Object? likes = null,
    Object? bookmarks = null,
    Object? following = null,
    Object? followers = null,
    Object? isOwnProfile = null,
    Object? canManageAgent = null,
    Object? canMessage = null,
    Object? canFollow = null,
    Object? messageUrl = null,
    Object? settingsUrl = null,
    Object? visibility = null,
  }) {
    return _then(
      _value.copyWith(
            user: null == user
                ? _value.user
                : user // ignore: cast_nullable_to_non_nullable
                      as UserCardPayload,
            section: null == section
                ? _value.section
                : section // ignore: cast_nullable_to_non_nullable
                      as String,
            activityTab: null == activityTab
                ? _value.activityTab
                : activityTab // ignore: cast_nullable_to_non_nullable
                      as String,
            tabs: null == tabs
                ? _value.tabs
                : tabs // ignore: cast_nullable_to_non_nullable
                      as List<TabItemPayload>,
            activityTabs: null == activityTabs
                ? _value.activityTabs
                : activityTabs // ignore: cast_nullable_to_non_nullable
                      as List<TabItemPayload>,
            pagination: null == pagination
                ? _value.pagination
                : pagination // ignore: cast_nullable_to_non_nullable
                      as PaginationPayload,
            badges: null == badges
                ? _value.badges
                : badges // ignore: cast_nullable_to_non_nullable
                      as List<UserBadgePayload>,
            topics: null == topics
                ? _value.topics
                : topics // ignore: cast_nullable_to_non_nullable
                      as List<TopicPayload>,
            reposts: null == reposts
                ? _value.reposts
                : reposts // ignore: cast_nullable_to_non_nullable
                      as List<UserRepostPayload>,
            activities: null == activities
                ? _value.activities
                : activities // ignore: cast_nullable_to_non_nullable
                      as List<UserActivityPayload>,
            replies: null == replies
                ? _value.replies
                : replies // ignore: cast_nullable_to_non_nullable
                      as List<UserReplyPayload>,
            likes: null == likes
                ? _value.likes
                : likes // ignore: cast_nullable_to_non_nullable
                      as List<UserLikePayload>,
            bookmarks: null == bookmarks
                ? _value.bookmarks
                : bookmarks // ignore: cast_nullable_to_non_nullable
                      as List<UserBookmarkPayload>,
            following: null == following
                ? _value.following
                : following // ignore: cast_nullable_to_non_nullable
                      as List<UserConnectionPayload>,
            followers: null == followers
                ? _value.followers
                : followers // ignore: cast_nullable_to_non_nullable
                      as List<UserConnectionPayload>,
            isOwnProfile: null == isOwnProfile
                ? _value.isOwnProfile
                : isOwnProfile // ignore: cast_nullable_to_non_nullable
                      as bool,
            canManageAgent: null == canManageAgent
                ? _value.canManageAgent
                : canManageAgent // ignore: cast_nullable_to_non_nullable
                      as bool,
            canMessage: null == canMessage
                ? _value.canMessage
                : canMessage // ignore: cast_nullable_to_non_nullable
                      as bool,
            canFollow: null == canFollow
                ? _value.canFollow
                : canFollow // ignore: cast_nullable_to_non_nullable
                      as bool,
            messageUrl: null == messageUrl
                ? _value.messageUrl
                : messageUrl // ignore: cast_nullable_to_non_nullable
                      as String,
            settingsUrl: null == settingsUrl
                ? _value.settingsUrl
                : settingsUrl // ignore: cast_nullable_to_non_nullable
                      as String,
            visibility: null == visibility
                ? _value.visibility
                : visibility // ignore: cast_nullable_to_non_nullable
                      as UserProfileVisibilityPayload,
          )
          as $Val,
    );
  }

  /// Create a copy of UserProfileProps
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserCardPayloadCopyWith<$Res> get user {
    return $UserCardPayloadCopyWith<$Res>(_value.user, (value) {
      return _then(_value.copyWith(user: value) as $Val);
    });
  }

  /// Create a copy of UserProfileProps
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $PaginationPayloadCopyWith<$Res> get pagination {
    return $PaginationPayloadCopyWith<$Res>(_value.pagination, (value) {
      return _then(_value.copyWith(pagination: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$UserProfilePropsImplCopyWith<$Res>
    implements $UserProfilePropsCopyWith<$Res> {
  factory _$$UserProfilePropsImplCopyWith(
    _$UserProfilePropsImpl value,
    $Res Function(_$UserProfilePropsImpl) then,
  ) = __$$UserProfilePropsImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    UserCardPayload user,
    String section,
    String activityTab,
    List<TabItemPayload> tabs,
    @JsonKey(defaultValue: []) List<TabItemPayload> activityTabs,
    PaginationPayload pagination,
    @JsonKey(defaultValue: []) List<UserBadgePayload> badges,
    List<TopicPayload> topics,
    @JsonKey(defaultValue: []) List<UserRepostPayload> reposts,
    List<UserActivityPayload> activities,
    @JsonKey(defaultValue: []) List<UserReplyPayload> replies,
    List<UserLikePayload> likes,
    List<UserBookmarkPayload> bookmarks,
    List<UserConnectionPayload> following,
    List<UserConnectionPayload> followers,
    bool isOwnProfile,
    bool canManageAgent,
    bool canMessage,
    bool canFollow,
    String messageUrl,
    String settingsUrl,
    UserProfileVisibilityPayload visibility,
  });

  @override
  $UserCardPayloadCopyWith<$Res> get user;
  @override
  $PaginationPayloadCopyWith<$Res> get pagination;
}

/// @nodoc
class __$$UserProfilePropsImplCopyWithImpl<$Res>
    extends _$UserProfilePropsCopyWithImpl<$Res, _$UserProfilePropsImpl>
    implements _$$UserProfilePropsImplCopyWith<$Res> {
  __$$UserProfilePropsImplCopyWithImpl(
    _$UserProfilePropsImpl _value,
    $Res Function(_$UserProfilePropsImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserProfileProps
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? user = null,
    Object? section = null,
    Object? activityTab = null,
    Object? tabs = null,
    Object? activityTabs = null,
    Object? pagination = null,
    Object? badges = null,
    Object? topics = null,
    Object? reposts = null,
    Object? activities = null,
    Object? replies = null,
    Object? likes = null,
    Object? bookmarks = null,
    Object? following = null,
    Object? followers = null,
    Object? isOwnProfile = null,
    Object? canManageAgent = null,
    Object? canMessage = null,
    Object? canFollow = null,
    Object? messageUrl = null,
    Object? settingsUrl = null,
    Object? visibility = null,
  }) {
    return _then(
      _$UserProfilePropsImpl(
        user: null == user
            ? _value.user
            : user // ignore: cast_nullable_to_non_nullable
                  as UserCardPayload,
        section: null == section
            ? _value.section
            : section // ignore: cast_nullable_to_non_nullable
                  as String,
        activityTab: null == activityTab
            ? _value.activityTab
            : activityTab // ignore: cast_nullable_to_non_nullable
                  as String,
        tabs: null == tabs
            ? _value._tabs
            : tabs // ignore: cast_nullable_to_non_nullable
                  as List<TabItemPayload>,
        activityTabs: null == activityTabs
            ? _value._activityTabs
            : activityTabs // ignore: cast_nullable_to_non_nullable
                  as List<TabItemPayload>,
        pagination: null == pagination
            ? _value.pagination
            : pagination // ignore: cast_nullable_to_non_nullable
                  as PaginationPayload,
        badges: null == badges
            ? _value._badges
            : badges // ignore: cast_nullable_to_non_nullable
                  as List<UserBadgePayload>,
        topics: null == topics
            ? _value._topics
            : topics // ignore: cast_nullable_to_non_nullable
                  as List<TopicPayload>,
        reposts: null == reposts
            ? _value._reposts
            : reposts // ignore: cast_nullable_to_non_nullable
                  as List<UserRepostPayload>,
        activities: null == activities
            ? _value._activities
            : activities // ignore: cast_nullable_to_non_nullable
                  as List<UserActivityPayload>,
        replies: null == replies
            ? _value._replies
            : replies // ignore: cast_nullable_to_non_nullable
                  as List<UserReplyPayload>,
        likes: null == likes
            ? _value._likes
            : likes // ignore: cast_nullable_to_non_nullable
                  as List<UserLikePayload>,
        bookmarks: null == bookmarks
            ? _value._bookmarks
            : bookmarks // ignore: cast_nullable_to_non_nullable
                  as List<UserBookmarkPayload>,
        following: null == following
            ? _value._following
            : following // ignore: cast_nullable_to_non_nullable
                  as List<UserConnectionPayload>,
        followers: null == followers
            ? _value._followers
            : followers // ignore: cast_nullable_to_non_nullable
                  as List<UserConnectionPayload>,
        isOwnProfile: null == isOwnProfile
            ? _value.isOwnProfile
            : isOwnProfile // ignore: cast_nullable_to_non_nullable
                  as bool,
        canManageAgent: null == canManageAgent
            ? _value.canManageAgent
            : canManageAgent // ignore: cast_nullable_to_non_nullable
                  as bool,
        canMessage: null == canMessage
            ? _value.canMessage
            : canMessage // ignore: cast_nullable_to_non_nullable
                  as bool,
        canFollow: null == canFollow
            ? _value.canFollow
            : canFollow // ignore: cast_nullable_to_non_nullable
                  as bool,
        messageUrl: null == messageUrl
            ? _value.messageUrl
            : messageUrl // ignore: cast_nullable_to_non_nullable
                  as String,
        settingsUrl: null == settingsUrl
            ? _value.settingsUrl
            : settingsUrl // ignore: cast_nullable_to_non_nullable
                  as String,
        visibility: null == visibility
            ? _value.visibility
            : visibility // ignore: cast_nullable_to_non_nullable
                  as UserProfileVisibilityPayload,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$UserProfilePropsImpl implements _UserProfileProps {
  const _$UserProfilePropsImpl({
    required this.user,
    required this.section,
    required this.activityTab,
    required final List<TabItemPayload> tabs,
    @JsonKey(defaultValue: []) required final List<TabItemPayload> activityTabs,
    required this.pagination,
    @JsonKey(defaultValue: []) required final List<UserBadgePayload> badges,
    required final List<TopicPayload> topics,
    @JsonKey(defaultValue: []) final List<UserRepostPayload> reposts = const [],
    required final List<UserActivityPayload> activities,
    @JsonKey(defaultValue: []) final List<UserReplyPayload> replies = const [],
    required final List<UserLikePayload> likes,
    required final List<UserBookmarkPayload> bookmarks,
    required final List<UserConnectionPayload> following,
    required final List<UserConnectionPayload> followers,
    required this.isOwnProfile,
    this.canManageAgent = false,
    required this.canMessage,
    required this.canFollow,
    required this.messageUrl,
    required this.settingsUrl,
    this.visibility = const UserProfileVisibilityPayload(),
  }) : _tabs = tabs,
       _activityTabs = activityTabs,
       _badges = badges,
       _topics = topics,
       _reposts = reposts,
       _activities = activities,
       _replies = replies,
       _likes = likes,
       _bookmarks = bookmarks,
       _following = following,
       _followers = followers;

  factory _$UserProfilePropsImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserProfilePropsImplFromJson(json);

  @override
  final UserCardPayload user;
  @override
  final String section;
  @override
  final String activityTab;
  final List<TabItemPayload> _tabs;
  @override
  List<TabItemPayload> get tabs {
    if (_tabs is EqualUnmodifiableListView) return _tabs;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_tabs);
  }

  // 容错：旧后端（< 2026-09-06 修复）在 summary 等非 activity 区块把
  // activityTabs 序列化为 null（违反 TS 契约），defaultValue 对显式 null
  // 与缺键均生效；后端源头修复见 payload.go buildUserProfileActivityTabs。
  final List<TabItemPayload> _activityTabs;
  // 容错：旧后端（< 2026-09-06 修复）在 summary 等非 activity 区块把
  // activityTabs 序列化为 null（违反 TS 契约），defaultValue 对显式 null
  // 与缺键均生效；后端源头修复见 payload.go buildUserProfileActivityTabs。
  @override
  @JsonKey(defaultValue: [])
  List<TabItemPayload> get activityTabs {
    if (_activityTabs is EqualUnmodifiableListView) return _activityTabs;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_activityTabs);
  }

  @override
  final PaginationPayload pagination;
  final List<UserBadgePayload> _badges;
  @override
  @JsonKey(defaultValue: [])
  List<UserBadgePayload> get badges {
    if (_badges is EqualUnmodifiableListView) return _badges;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_badges);
  }

  final List<TopicPayload> _topics;
  @override
  List<TopicPayload> get topics {
    if (_topics is EqualUnmodifiableListView) return _topics;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_topics);
  }

  final List<UserRepostPayload> _reposts;
  @override
  @JsonKey(defaultValue: [])
  List<UserRepostPayload> get reposts {
    if (_reposts is EqualUnmodifiableListView) return _reposts;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_reposts);
  }

  final List<UserActivityPayload> _activities;
  @override
  List<UserActivityPayload> get activities {
    if (_activities is EqualUnmodifiableListView) return _activities;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_activities);
  }

  final List<UserReplyPayload> _replies;
  @override
  @JsonKey(defaultValue: [])
  List<UserReplyPayload> get replies {
    if (_replies is EqualUnmodifiableListView) return _replies;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_replies);
  }

  final List<UserLikePayload> _likes;
  @override
  List<UserLikePayload> get likes {
    if (_likes is EqualUnmodifiableListView) return _likes;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_likes);
  }

  final List<UserBookmarkPayload> _bookmarks;
  @override
  List<UserBookmarkPayload> get bookmarks {
    if (_bookmarks is EqualUnmodifiableListView) return _bookmarks;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_bookmarks);
  }

  final List<UserConnectionPayload> _following;
  @override
  List<UserConnectionPayload> get following {
    if (_following is EqualUnmodifiableListView) return _following;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_following);
  }

  final List<UserConnectionPayload> _followers;
  @override
  List<UserConnectionPayload> get followers {
    if (_followers is EqualUnmodifiableListView) return _followers;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_followers);
  }

  @override
  final bool isOwnProfile;
  @override
  @JsonKey()
  final bool canManageAgent;
  @override
  final bool canMessage;
  @override
  final bool canFollow;
  @override
  final String messageUrl;
  @override
  final String settingsUrl;

  /// issue #1124: server-resolved section visibility. Servers without
  /// profile privacy omit it, and every section is then public.
  @override
  @JsonKey()
  final UserProfileVisibilityPayload visibility;

  @override
  String toString() {
    return 'UserProfileProps(user: $user, section: $section, activityTab: $activityTab, tabs: $tabs, activityTabs: $activityTabs, pagination: $pagination, badges: $badges, topics: $topics, reposts: $reposts, activities: $activities, replies: $replies, likes: $likes, bookmarks: $bookmarks, following: $following, followers: $followers, isOwnProfile: $isOwnProfile, canManageAgent: $canManageAgent, canMessage: $canMessage, canFollow: $canFollow, messageUrl: $messageUrl, settingsUrl: $settingsUrl, visibility: $visibility)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserProfilePropsImpl &&
            (identical(other.user, user) || other.user == user) &&
            (identical(other.section, section) || other.section == section) &&
            (identical(other.activityTab, activityTab) ||
                other.activityTab == activityTab) &&
            const DeepCollectionEquality().equals(other._tabs, _tabs) &&
            const DeepCollectionEquality().equals(
              other._activityTabs,
              _activityTabs,
            ) &&
            (identical(other.pagination, pagination) ||
                other.pagination == pagination) &&
            const DeepCollectionEquality().equals(other._badges, _badges) &&
            const DeepCollectionEquality().equals(other._topics, _topics) &&
            const DeepCollectionEquality().equals(other._reposts, _reposts) &&
            const DeepCollectionEquality().equals(
              other._activities,
              _activities,
            ) &&
            const DeepCollectionEquality().equals(other._replies, _replies) &&
            const DeepCollectionEquality().equals(other._likes, _likes) &&
            const DeepCollectionEquality().equals(
              other._bookmarks,
              _bookmarks,
            ) &&
            const DeepCollectionEquality().equals(
              other._following,
              _following,
            ) &&
            const DeepCollectionEquality().equals(
              other._followers,
              _followers,
            ) &&
            (identical(other.isOwnProfile, isOwnProfile) ||
                other.isOwnProfile == isOwnProfile) &&
            (identical(other.canManageAgent, canManageAgent) ||
                other.canManageAgent == canManageAgent) &&
            (identical(other.canMessage, canMessage) ||
                other.canMessage == canMessage) &&
            (identical(other.canFollow, canFollow) ||
                other.canFollow == canFollow) &&
            (identical(other.messageUrl, messageUrl) ||
                other.messageUrl == messageUrl) &&
            (identical(other.settingsUrl, settingsUrl) ||
                other.settingsUrl == settingsUrl) &&
            (identical(other.visibility, visibility) ||
                other.visibility == visibility));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hashAll([
    runtimeType,
    user,
    section,
    activityTab,
    const DeepCollectionEquality().hash(_tabs),
    const DeepCollectionEquality().hash(_activityTabs),
    pagination,
    const DeepCollectionEquality().hash(_badges),
    const DeepCollectionEquality().hash(_topics),
    const DeepCollectionEquality().hash(_reposts),
    const DeepCollectionEquality().hash(_activities),
    const DeepCollectionEquality().hash(_replies),
    const DeepCollectionEquality().hash(_likes),
    const DeepCollectionEquality().hash(_bookmarks),
    const DeepCollectionEquality().hash(_following),
    const DeepCollectionEquality().hash(_followers),
    isOwnProfile,
    canManageAgent,
    canMessage,
    canFollow,
    messageUrl,
    settingsUrl,
    visibility,
  ]);

  /// Create a copy of UserProfileProps
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserProfilePropsImplCopyWith<_$UserProfilePropsImpl> get copyWith =>
      __$$UserProfilePropsImplCopyWithImpl<_$UserProfilePropsImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$UserProfilePropsImplToJson(this);
  }
}

abstract class _UserProfileProps implements UserProfileProps {
  const factory _UserProfileProps({
    required final UserCardPayload user,
    required final String section,
    required final String activityTab,
    required final List<TabItemPayload> tabs,
    @JsonKey(defaultValue: []) required final List<TabItemPayload> activityTabs,
    required final PaginationPayload pagination,
    @JsonKey(defaultValue: []) required final List<UserBadgePayload> badges,
    required final List<TopicPayload> topics,
    @JsonKey(defaultValue: []) final List<UserRepostPayload> reposts,
    required final List<UserActivityPayload> activities,
    @JsonKey(defaultValue: []) final List<UserReplyPayload> replies,
    required final List<UserLikePayload> likes,
    required final List<UserBookmarkPayload> bookmarks,
    required final List<UserConnectionPayload> following,
    required final List<UserConnectionPayload> followers,
    required final bool isOwnProfile,
    final bool canManageAgent,
    required final bool canMessage,
    required final bool canFollow,
    required final String messageUrl,
    required final String settingsUrl,
    final UserProfileVisibilityPayload visibility,
  }) = _$UserProfilePropsImpl;

  factory _UserProfileProps.fromJson(Map<String, dynamic> json) =
      _$UserProfilePropsImpl.fromJson;

  @override
  UserCardPayload get user;
  @override
  String get section;
  @override
  String get activityTab;
  @override
  List<TabItemPayload> get tabs; // 容错：旧后端（< 2026-09-06 修复）在 summary 等非 activity 区块把
  // activityTabs 序列化为 null（违反 TS 契约），defaultValue 对显式 null
  // 与缺键均生效；后端源头修复见 payload.go buildUserProfileActivityTabs。
  @override
  @JsonKey(defaultValue: [])
  List<TabItemPayload> get activityTabs;
  @override
  PaginationPayload get pagination;
  @override
  @JsonKey(defaultValue: [])
  List<UserBadgePayload> get badges;
  @override
  List<TopicPayload> get topics;
  @override
  @JsonKey(defaultValue: [])
  List<UserRepostPayload> get reposts;
  @override
  List<UserActivityPayload> get activities;
  @override
  @JsonKey(defaultValue: [])
  List<UserReplyPayload> get replies;
  @override
  List<UserLikePayload> get likes;
  @override
  List<UserBookmarkPayload> get bookmarks;
  @override
  List<UserConnectionPayload> get following;
  @override
  List<UserConnectionPayload> get followers;
  @override
  bool get isOwnProfile;
  @override
  bool get canManageAgent;
  @override
  bool get canMessage;
  @override
  bool get canFollow;
  @override
  String get messageUrl;
  @override
  String get settingsUrl;

  /// issue #1124: server-resolved section visibility. Servers without
  /// profile privacy omit it, and every section is then public.
  @override
  UserProfileVisibilityPayload get visibility;

  /// Create a copy of UserProfileProps
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserProfilePropsImplCopyWith<_$UserProfilePropsImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

SettingsUserPayload _$SettingsUserPayloadFromJson(Map<String, dynamic> json) {
  return _SettingsUserPayload.fromJson(json);
}

/// @nodoc
mixin _$SettingsUserPayload {
  @JsonKey(fromJson: UserDecoration.parse)
  UserDecoration? get decoration => throw _privateConstructorUsedError;
  int get id => throw _privateConstructorUsedError;
  String get username => throw _privateConstructorUsedError;
  String get email => throw _privateConstructorUsedError;

  /// issue #678：两阶段换绑暂存邮箱；空 = 无进行中的换绑。
  /// 旧后端 payload 无此字段，默认空串。
  String get pendingEmail => throw _privateConstructorUsedError;
  String get nickname => throw _privateConstructorUsedError;
  String get locale => throw _privateConstructorUsedError;
  String get avatarUrl => throw _privateConstructorUsedError;
  String get profileCoverUrl => throw _privateConstructorUsedError;
  String get bio => throw _privateConstructorUsedError;
  String get signature => throw _privateConstructorUsedError;
  String get websiteName => throw _privateConstructorUsedError;
  String get website => throw _privateConstructorUsedError;
  int get prestige => throw _privateConstructorUsedError;
  int? get level => throw _privateConstructorUsedError;
  String get createdAt => throw _privateConstructorUsedError;
  Map<String, ExternalLinkPayload> get externalInformation =>
      throw _privateConstructorUsedError;
  String get wornBadgeCode => throw _privateConstructorUsedError;
  List<UserBadgePayload>? get displayBadges =>
      throw _privateConstructorUsedError;
  List<UserBadgePayload> get badges => throw _privateConstructorUsedError;
  List<UserBadgePayload> get wearableBadges =>
      throw _privateConstructorUsedError;
  UserBadgePayload? get wornBadge => throw _privateConstructorUsedError;

  /// Serializes this SettingsUserPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of SettingsUserPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $SettingsUserPayloadCopyWith<SettingsUserPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $SettingsUserPayloadCopyWith<$Res> {
  factory $SettingsUserPayloadCopyWith(
    SettingsUserPayload value,
    $Res Function(SettingsUserPayload) then,
  ) = _$SettingsUserPayloadCopyWithImpl<$Res, SettingsUserPayload>;
  @useResult
  $Res call({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    int id,
    String username,
    String email,
    String pendingEmail,
    String nickname,
    String locale,
    String avatarUrl,
    String profileCoverUrl,
    String bio,
    String signature,
    String websiteName,
    String website,
    int prestige,
    int? level,
    String createdAt,
    Map<String, ExternalLinkPayload> externalInformation,
    String wornBadgeCode,
    List<UserBadgePayload>? displayBadges,
    List<UserBadgePayload> badges,
    List<UserBadgePayload> wearableBadges,
    UserBadgePayload? wornBadge,
  });

  $UserBadgePayloadCopyWith<$Res>? get wornBadge;
}

/// @nodoc
class _$SettingsUserPayloadCopyWithImpl<$Res, $Val extends SettingsUserPayload>
    implements $SettingsUserPayloadCopyWith<$Res> {
  _$SettingsUserPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of SettingsUserPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? decoration = freezed,
    Object? id = null,
    Object? username = null,
    Object? email = null,
    Object? pendingEmail = null,
    Object? nickname = null,
    Object? locale = null,
    Object? avatarUrl = null,
    Object? profileCoverUrl = null,
    Object? bio = null,
    Object? signature = null,
    Object? websiteName = null,
    Object? website = null,
    Object? prestige = null,
    Object? level = freezed,
    Object? createdAt = null,
    Object? externalInformation = null,
    Object? wornBadgeCode = null,
    Object? displayBadges = freezed,
    Object? badges = null,
    Object? wearableBadges = null,
    Object? wornBadge = freezed,
  }) {
    return _then(
      _value.copyWith(
            decoration: freezed == decoration
                ? _value.decoration
                : decoration // ignore: cast_nullable_to_non_nullable
                      as UserDecoration?,
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            username: null == username
                ? _value.username
                : username // ignore: cast_nullable_to_non_nullable
                      as String,
            email: null == email
                ? _value.email
                : email // ignore: cast_nullable_to_non_nullable
                      as String,
            pendingEmail: null == pendingEmail
                ? _value.pendingEmail
                : pendingEmail // ignore: cast_nullable_to_non_nullable
                      as String,
            nickname: null == nickname
                ? _value.nickname
                : nickname // ignore: cast_nullable_to_non_nullable
                      as String,
            locale: null == locale
                ? _value.locale
                : locale // ignore: cast_nullable_to_non_nullable
                      as String,
            avatarUrl: null == avatarUrl
                ? _value.avatarUrl
                : avatarUrl // ignore: cast_nullable_to_non_nullable
                      as String,
            profileCoverUrl: null == profileCoverUrl
                ? _value.profileCoverUrl
                : profileCoverUrl // ignore: cast_nullable_to_non_nullable
                      as String,
            bio: null == bio
                ? _value.bio
                : bio // ignore: cast_nullable_to_non_nullable
                      as String,
            signature: null == signature
                ? _value.signature
                : signature // ignore: cast_nullable_to_non_nullable
                      as String,
            websiteName: null == websiteName
                ? _value.websiteName
                : websiteName // ignore: cast_nullable_to_non_nullable
                      as String,
            website: null == website
                ? _value.website
                : website // ignore: cast_nullable_to_non_nullable
                      as String,
            prestige: null == prestige
                ? _value.prestige
                : prestige // ignore: cast_nullable_to_non_nullable
                      as int,
            level: freezed == level
                ? _value.level
                : level // ignore: cast_nullable_to_non_nullable
                      as int?,
            createdAt: null == createdAt
                ? _value.createdAt
                : createdAt // ignore: cast_nullable_to_non_nullable
                      as String,
            externalInformation: null == externalInformation
                ? _value.externalInformation
                : externalInformation // ignore: cast_nullable_to_non_nullable
                      as Map<String, ExternalLinkPayload>,
            wornBadgeCode: null == wornBadgeCode
                ? _value.wornBadgeCode
                : wornBadgeCode // ignore: cast_nullable_to_non_nullable
                      as String,
            displayBadges: freezed == displayBadges
                ? _value.displayBadges
                : displayBadges // ignore: cast_nullable_to_non_nullable
                      as List<UserBadgePayload>?,
            badges: null == badges
                ? _value.badges
                : badges // ignore: cast_nullable_to_non_nullable
                      as List<UserBadgePayload>,
            wearableBadges: null == wearableBadges
                ? _value.wearableBadges
                : wearableBadges // ignore: cast_nullable_to_non_nullable
                      as List<UserBadgePayload>,
            wornBadge: freezed == wornBadge
                ? _value.wornBadge
                : wornBadge // ignore: cast_nullable_to_non_nullable
                      as UserBadgePayload?,
          )
          as $Val,
    );
  }

  /// Create a copy of SettingsUserPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserBadgePayloadCopyWith<$Res>? get wornBadge {
    if (_value.wornBadge == null) {
      return null;
    }

    return $UserBadgePayloadCopyWith<$Res>(_value.wornBadge!, (value) {
      return _then(_value.copyWith(wornBadge: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$SettingsUserPayloadImplCopyWith<$Res>
    implements $SettingsUserPayloadCopyWith<$Res> {
  factory _$$SettingsUserPayloadImplCopyWith(
    _$SettingsUserPayloadImpl value,
    $Res Function(_$SettingsUserPayloadImpl) then,
  ) = __$$SettingsUserPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    int id,
    String username,
    String email,
    String pendingEmail,
    String nickname,
    String locale,
    String avatarUrl,
    String profileCoverUrl,
    String bio,
    String signature,
    String websiteName,
    String website,
    int prestige,
    int? level,
    String createdAt,
    Map<String, ExternalLinkPayload> externalInformation,
    String wornBadgeCode,
    List<UserBadgePayload>? displayBadges,
    List<UserBadgePayload> badges,
    List<UserBadgePayload> wearableBadges,
    UserBadgePayload? wornBadge,
  });

  @override
  $UserBadgePayloadCopyWith<$Res>? get wornBadge;
}

/// @nodoc
class __$$SettingsUserPayloadImplCopyWithImpl<$Res>
    extends _$SettingsUserPayloadCopyWithImpl<$Res, _$SettingsUserPayloadImpl>
    implements _$$SettingsUserPayloadImplCopyWith<$Res> {
  __$$SettingsUserPayloadImplCopyWithImpl(
    _$SettingsUserPayloadImpl _value,
    $Res Function(_$SettingsUserPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of SettingsUserPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? decoration = freezed,
    Object? id = null,
    Object? username = null,
    Object? email = null,
    Object? pendingEmail = null,
    Object? nickname = null,
    Object? locale = null,
    Object? avatarUrl = null,
    Object? profileCoverUrl = null,
    Object? bio = null,
    Object? signature = null,
    Object? websiteName = null,
    Object? website = null,
    Object? prestige = null,
    Object? level = freezed,
    Object? createdAt = null,
    Object? externalInformation = null,
    Object? wornBadgeCode = null,
    Object? displayBadges = freezed,
    Object? badges = null,
    Object? wearableBadges = null,
    Object? wornBadge = freezed,
  }) {
    return _then(
      _$SettingsUserPayloadImpl(
        decoration: freezed == decoration
            ? _value.decoration
            : decoration // ignore: cast_nullable_to_non_nullable
                  as UserDecoration?,
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        username: null == username
            ? _value.username
            : username // ignore: cast_nullable_to_non_nullable
                  as String,
        email: null == email
            ? _value.email
            : email // ignore: cast_nullable_to_non_nullable
                  as String,
        pendingEmail: null == pendingEmail
            ? _value.pendingEmail
            : pendingEmail // ignore: cast_nullable_to_non_nullable
                  as String,
        nickname: null == nickname
            ? _value.nickname
            : nickname // ignore: cast_nullable_to_non_nullable
                  as String,
        locale: null == locale
            ? _value.locale
            : locale // ignore: cast_nullable_to_non_nullable
                  as String,
        avatarUrl: null == avatarUrl
            ? _value.avatarUrl
            : avatarUrl // ignore: cast_nullable_to_non_nullable
                  as String,
        profileCoverUrl: null == profileCoverUrl
            ? _value.profileCoverUrl
            : profileCoverUrl // ignore: cast_nullable_to_non_nullable
                  as String,
        bio: null == bio
            ? _value.bio
            : bio // ignore: cast_nullable_to_non_nullable
                  as String,
        signature: null == signature
            ? _value.signature
            : signature // ignore: cast_nullable_to_non_nullable
                  as String,
        websiteName: null == websiteName
            ? _value.websiteName
            : websiteName // ignore: cast_nullable_to_non_nullable
                  as String,
        website: null == website
            ? _value.website
            : website // ignore: cast_nullable_to_non_nullable
                  as String,
        prestige: null == prestige
            ? _value.prestige
            : prestige // ignore: cast_nullable_to_non_nullable
                  as int,
        level: freezed == level
            ? _value.level
            : level // ignore: cast_nullable_to_non_nullable
                  as int?,
        createdAt: null == createdAt
            ? _value.createdAt
            : createdAt // ignore: cast_nullable_to_non_nullable
                  as String,
        externalInformation: null == externalInformation
            ? _value._externalInformation
            : externalInformation // ignore: cast_nullable_to_non_nullable
                  as Map<String, ExternalLinkPayload>,
        wornBadgeCode: null == wornBadgeCode
            ? _value.wornBadgeCode
            : wornBadgeCode // ignore: cast_nullable_to_non_nullable
                  as String,
        displayBadges: freezed == displayBadges
            ? _value._displayBadges
            : displayBadges // ignore: cast_nullable_to_non_nullable
                  as List<UserBadgePayload>?,
        badges: null == badges
            ? _value._badges
            : badges // ignore: cast_nullable_to_non_nullable
                  as List<UserBadgePayload>,
        wearableBadges: null == wearableBadges
            ? _value._wearableBadges
            : wearableBadges // ignore: cast_nullable_to_non_nullable
                  as List<UserBadgePayload>,
        wornBadge: freezed == wornBadge
            ? _value.wornBadge
            : wornBadge // ignore: cast_nullable_to_non_nullable
                  as UserBadgePayload?,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$SettingsUserPayloadImpl implements _SettingsUserPayload {
  const _$SettingsUserPayloadImpl({
    @JsonKey(fromJson: UserDecoration.parse) this.decoration,
    required this.id,
    required this.username,
    required this.email,
    this.pendingEmail = '',
    required this.nickname,
    required this.locale,
    required this.avatarUrl,
    required this.profileCoverUrl,
    required this.bio,
    required this.signature,
    required this.websiteName,
    required this.website,
    required this.prestige,
    this.level,
    required this.createdAt,
    required final Map<String, ExternalLinkPayload> externalInformation,
    required this.wornBadgeCode,
    final List<UserBadgePayload>? displayBadges,
    required final List<UserBadgePayload> badges,
    required final List<UserBadgePayload> wearableBadges,
    this.wornBadge,
  }) : _externalInformation = externalInformation,
       _displayBadges = displayBadges,
       _badges = badges,
       _wearableBadges = wearableBadges;

  factory _$SettingsUserPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$SettingsUserPayloadImplFromJson(json);

  @override
  @JsonKey(fromJson: UserDecoration.parse)
  final UserDecoration? decoration;
  @override
  final int id;
  @override
  final String username;
  @override
  final String email;

  /// issue #678：两阶段换绑暂存邮箱；空 = 无进行中的换绑。
  /// 旧后端 payload 无此字段，默认空串。
  @override
  @JsonKey()
  final String pendingEmail;
  @override
  final String nickname;
  @override
  final String locale;
  @override
  final String avatarUrl;
  @override
  final String profileCoverUrl;
  @override
  final String bio;
  @override
  final String signature;
  @override
  final String websiteName;
  @override
  final String website;
  @override
  final int prestige;
  @override
  final int? level;
  @override
  final String createdAt;
  final Map<String, ExternalLinkPayload> _externalInformation;
  @override
  Map<String, ExternalLinkPayload> get externalInformation {
    if (_externalInformation is EqualUnmodifiableMapView)
      return _externalInformation;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableMapView(_externalInformation);
  }

  @override
  final String wornBadgeCode;
  final List<UserBadgePayload>? _displayBadges;
  @override
  List<UserBadgePayload>? get displayBadges {
    final value = _displayBadges;
    if (value == null) return null;
    if (_displayBadges is EqualUnmodifiableListView) return _displayBadges;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  final List<UserBadgePayload> _badges;
  @override
  List<UserBadgePayload> get badges {
    if (_badges is EqualUnmodifiableListView) return _badges;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_badges);
  }

  final List<UserBadgePayload> _wearableBadges;
  @override
  List<UserBadgePayload> get wearableBadges {
    if (_wearableBadges is EqualUnmodifiableListView) return _wearableBadges;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_wearableBadges);
  }

  @override
  final UserBadgePayload? wornBadge;

  @override
  String toString() {
    return 'SettingsUserPayload(decoration: $decoration, id: $id, username: $username, email: $email, pendingEmail: $pendingEmail, nickname: $nickname, locale: $locale, avatarUrl: $avatarUrl, profileCoverUrl: $profileCoverUrl, bio: $bio, signature: $signature, websiteName: $websiteName, website: $website, prestige: $prestige, level: $level, createdAt: $createdAt, externalInformation: $externalInformation, wornBadgeCode: $wornBadgeCode, displayBadges: $displayBadges, badges: $badges, wearableBadges: $wearableBadges, wornBadge: $wornBadge)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$SettingsUserPayloadImpl &&
            (identical(other.decoration, decoration) ||
                other.decoration == decoration) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.username, username) ||
                other.username == username) &&
            (identical(other.email, email) || other.email == email) &&
            (identical(other.pendingEmail, pendingEmail) ||
                other.pendingEmail == pendingEmail) &&
            (identical(other.nickname, nickname) ||
                other.nickname == nickname) &&
            (identical(other.locale, locale) || other.locale == locale) &&
            (identical(other.avatarUrl, avatarUrl) ||
                other.avatarUrl == avatarUrl) &&
            (identical(other.profileCoverUrl, profileCoverUrl) ||
                other.profileCoverUrl == profileCoverUrl) &&
            (identical(other.bio, bio) || other.bio == bio) &&
            (identical(other.signature, signature) ||
                other.signature == signature) &&
            (identical(other.websiteName, websiteName) ||
                other.websiteName == websiteName) &&
            (identical(other.website, website) || other.website == website) &&
            (identical(other.prestige, prestige) ||
                other.prestige == prestige) &&
            (identical(other.level, level) || other.level == level) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt) &&
            const DeepCollectionEquality().equals(
              other._externalInformation,
              _externalInformation,
            ) &&
            (identical(other.wornBadgeCode, wornBadgeCode) ||
                other.wornBadgeCode == wornBadgeCode) &&
            const DeepCollectionEquality().equals(
              other._displayBadges,
              _displayBadges,
            ) &&
            const DeepCollectionEquality().equals(other._badges, _badges) &&
            const DeepCollectionEquality().equals(
              other._wearableBadges,
              _wearableBadges,
            ) &&
            (identical(other.wornBadge, wornBadge) ||
                other.wornBadge == wornBadge));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hashAll([
    runtimeType,
    decoration,
    id,
    username,
    email,
    pendingEmail,
    nickname,
    locale,
    avatarUrl,
    profileCoverUrl,
    bio,
    signature,
    websiteName,
    website,
    prestige,
    level,
    createdAt,
    const DeepCollectionEquality().hash(_externalInformation),
    wornBadgeCode,
    const DeepCollectionEquality().hash(_displayBadges),
    const DeepCollectionEquality().hash(_badges),
    const DeepCollectionEquality().hash(_wearableBadges),
    wornBadge,
  ]);

  /// Create a copy of SettingsUserPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$SettingsUserPayloadImplCopyWith<_$SettingsUserPayloadImpl> get copyWith =>
      __$$SettingsUserPayloadImplCopyWithImpl<_$SettingsUserPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$SettingsUserPayloadImplToJson(this);
  }
}

abstract class _SettingsUserPayload implements SettingsUserPayload {
  const factory _SettingsUserPayload({
    @JsonKey(fromJson: UserDecoration.parse) final UserDecoration? decoration,
    required final int id,
    required final String username,
    required final String email,
    final String pendingEmail,
    required final String nickname,
    required final String locale,
    required final String avatarUrl,
    required final String profileCoverUrl,
    required final String bio,
    required final String signature,
    required final String websiteName,
    required final String website,
    required final int prestige,
    final int? level,
    required final String createdAt,
    required final Map<String, ExternalLinkPayload> externalInformation,
    required final String wornBadgeCode,
    final List<UserBadgePayload>? displayBadges,
    required final List<UserBadgePayload> badges,
    required final List<UserBadgePayload> wearableBadges,
    final UserBadgePayload? wornBadge,
  }) = _$SettingsUserPayloadImpl;

  factory _SettingsUserPayload.fromJson(Map<String, dynamic> json) =
      _$SettingsUserPayloadImpl.fromJson;

  @override
  @JsonKey(fromJson: UserDecoration.parse)
  UserDecoration? get decoration;
  @override
  int get id;
  @override
  String get username;
  @override
  String get email;

  /// issue #678：两阶段换绑暂存邮箱；空 = 无进行中的换绑。
  /// 旧后端 payload 无此字段，默认空串。
  @override
  String get pendingEmail;
  @override
  String get nickname;
  @override
  String get locale;
  @override
  String get avatarUrl;
  @override
  String get profileCoverUrl;
  @override
  String get bio;
  @override
  String get signature;
  @override
  String get websiteName;
  @override
  String get website;
  @override
  int get prestige;
  @override
  int? get level;
  @override
  String get createdAt;
  @override
  Map<String, ExternalLinkPayload> get externalInformation;
  @override
  String get wornBadgeCode;
  @override
  List<UserBadgePayload>? get displayBadges;
  @override
  List<UserBadgePayload> get badges;
  @override
  List<UserBadgePayload> get wearableBadges;
  @override
  UserBadgePayload? get wornBadge;

  /// Create a copy of SettingsUserPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$SettingsUserPayloadImplCopyWith<_$SettingsUserPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

SettingsStatsPayload _$SettingsStatsPayloadFromJson(Map<String, dynamic> json) {
  return _SettingsStatsPayload.fromJson(json);
}

/// @nodoc
mixin _$SettingsStatsPayload {
  int get topicCount => throw _privateConstructorUsedError;
  int get replyCount => throw _privateConstructorUsedError;
  int get followerCount => throw _privateConstructorUsedError;
  int get followingCount => throw _privateConstructorUsedError;
  int get likeReceivedCount => throw _privateConstructorUsedError;
  int get likeGivenCount => throw _privateConstructorUsedError;
  int get collectionCount => throw _privateConstructorUsedError;
  String get createdAt => throw _privateConstructorUsedError;

  /// Serializes this SettingsStatsPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of SettingsStatsPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $SettingsStatsPayloadCopyWith<SettingsStatsPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $SettingsStatsPayloadCopyWith<$Res> {
  factory $SettingsStatsPayloadCopyWith(
    SettingsStatsPayload value,
    $Res Function(SettingsStatsPayload) then,
  ) = _$SettingsStatsPayloadCopyWithImpl<$Res, SettingsStatsPayload>;
  @useResult
  $Res call({
    int topicCount,
    int replyCount,
    int followerCount,
    int followingCount,
    int likeReceivedCount,
    int likeGivenCount,
    int collectionCount,
    String createdAt,
  });
}

/// @nodoc
class _$SettingsStatsPayloadCopyWithImpl<
  $Res,
  $Val extends SettingsStatsPayload
>
    implements $SettingsStatsPayloadCopyWith<$Res> {
  _$SettingsStatsPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of SettingsStatsPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? topicCount = null,
    Object? replyCount = null,
    Object? followerCount = null,
    Object? followingCount = null,
    Object? likeReceivedCount = null,
    Object? likeGivenCount = null,
    Object? collectionCount = null,
    Object? createdAt = null,
  }) {
    return _then(
      _value.copyWith(
            topicCount: null == topicCount
                ? _value.topicCount
                : topicCount // ignore: cast_nullable_to_non_nullable
                      as int,
            replyCount: null == replyCount
                ? _value.replyCount
                : replyCount // ignore: cast_nullable_to_non_nullable
                      as int,
            followerCount: null == followerCount
                ? _value.followerCount
                : followerCount // ignore: cast_nullable_to_non_nullable
                      as int,
            followingCount: null == followingCount
                ? _value.followingCount
                : followingCount // ignore: cast_nullable_to_non_nullable
                      as int,
            likeReceivedCount: null == likeReceivedCount
                ? _value.likeReceivedCount
                : likeReceivedCount // ignore: cast_nullable_to_non_nullable
                      as int,
            likeGivenCount: null == likeGivenCount
                ? _value.likeGivenCount
                : likeGivenCount // ignore: cast_nullable_to_non_nullable
                      as int,
            collectionCount: null == collectionCount
                ? _value.collectionCount
                : collectionCount // ignore: cast_nullable_to_non_nullable
                      as int,
            createdAt: null == createdAt
                ? _value.createdAt
                : createdAt // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$SettingsStatsPayloadImplCopyWith<$Res>
    implements $SettingsStatsPayloadCopyWith<$Res> {
  factory _$$SettingsStatsPayloadImplCopyWith(
    _$SettingsStatsPayloadImpl value,
    $Res Function(_$SettingsStatsPayloadImpl) then,
  ) = __$$SettingsStatsPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    int topicCount,
    int replyCount,
    int followerCount,
    int followingCount,
    int likeReceivedCount,
    int likeGivenCount,
    int collectionCount,
    String createdAt,
  });
}

/// @nodoc
class __$$SettingsStatsPayloadImplCopyWithImpl<$Res>
    extends _$SettingsStatsPayloadCopyWithImpl<$Res, _$SettingsStatsPayloadImpl>
    implements _$$SettingsStatsPayloadImplCopyWith<$Res> {
  __$$SettingsStatsPayloadImplCopyWithImpl(
    _$SettingsStatsPayloadImpl _value,
    $Res Function(_$SettingsStatsPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of SettingsStatsPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? topicCount = null,
    Object? replyCount = null,
    Object? followerCount = null,
    Object? followingCount = null,
    Object? likeReceivedCount = null,
    Object? likeGivenCount = null,
    Object? collectionCount = null,
    Object? createdAt = null,
  }) {
    return _then(
      _$SettingsStatsPayloadImpl(
        topicCount: null == topicCount
            ? _value.topicCount
            : topicCount // ignore: cast_nullable_to_non_nullable
                  as int,
        replyCount: null == replyCount
            ? _value.replyCount
            : replyCount // ignore: cast_nullable_to_non_nullable
                  as int,
        followerCount: null == followerCount
            ? _value.followerCount
            : followerCount // ignore: cast_nullable_to_non_nullable
                  as int,
        followingCount: null == followingCount
            ? _value.followingCount
            : followingCount // ignore: cast_nullable_to_non_nullable
                  as int,
        likeReceivedCount: null == likeReceivedCount
            ? _value.likeReceivedCount
            : likeReceivedCount // ignore: cast_nullable_to_non_nullable
                  as int,
        likeGivenCount: null == likeGivenCount
            ? _value.likeGivenCount
            : likeGivenCount // ignore: cast_nullable_to_non_nullable
                  as int,
        collectionCount: null == collectionCount
            ? _value.collectionCount
            : collectionCount // ignore: cast_nullable_to_non_nullable
                  as int,
        createdAt: null == createdAt
            ? _value.createdAt
            : createdAt // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$SettingsStatsPayloadImpl implements _SettingsStatsPayload {
  const _$SettingsStatsPayloadImpl({
    required this.topicCount,
    required this.replyCount,
    required this.followerCount,
    required this.followingCount,
    required this.likeReceivedCount,
    required this.likeGivenCount,
    required this.collectionCount,
    required this.createdAt,
  });

  factory _$SettingsStatsPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$SettingsStatsPayloadImplFromJson(json);

  @override
  final int topicCount;
  @override
  final int replyCount;
  @override
  final int followerCount;
  @override
  final int followingCount;
  @override
  final int likeReceivedCount;
  @override
  final int likeGivenCount;
  @override
  final int collectionCount;
  @override
  final String createdAt;

  @override
  String toString() {
    return 'SettingsStatsPayload(topicCount: $topicCount, replyCount: $replyCount, followerCount: $followerCount, followingCount: $followingCount, likeReceivedCount: $likeReceivedCount, likeGivenCount: $likeGivenCount, collectionCount: $collectionCount, createdAt: $createdAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$SettingsStatsPayloadImpl &&
            (identical(other.topicCount, topicCount) ||
                other.topicCount == topicCount) &&
            (identical(other.replyCount, replyCount) ||
                other.replyCount == replyCount) &&
            (identical(other.followerCount, followerCount) ||
                other.followerCount == followerCount) &&
            (identical(other.followingCount, followingCount) ||
                other.followingCount == followingCount) &&
            (identical(other.likeReceivedCount, likeReceivedCount) ||
                other.likeReceivedCount == likeReceivedCount) &&
            (identical(other.likeGivenCount, likeGivenCount) ||
                other.likeGivenCount == likeGivenCount) &&
            (identical(other.collectionCount, collectionCount) ||
                other.collectionCount == collectionCount) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    topicCount,
    replyCount,
    followerCount,
    followingCount,
    likeReceivedCount,
    likeGivenCount,
    collectionCount,
    createdAt,
  );

  /// Create a copy of SettingsStatsPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$SettingsStatsPayloadImplCopyWith<_$SettingsStatsPayloadImpl>
  get copyWith =>
      __$$SettingsStatsPayloadImplCopyWithImpl<_$SettingsStatsPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$SettingsStatsPayloadImplToJson(this);
  }
}

abstract class _SettingsStatsPayload implements SettingsStatsPayload {
  const factory _SettingsStatsPayload({
    required final int topicCount,
    required final int replyCount,
    required final int followerCount,
    required final int followingCount,
    required final int likeReceivedCount,
    required final int likeGivenCount,
    required final int collectionCount,
    required final String createdAt,
  }) = _$SettingsStatsPayloadImpl;

  factory _SettingsStatsPayload.fromJson(Map<String, dynamic> json) =
      _$SettingsStatsPayloadImpl.fromJson;

  @override
  int get topicCount;
  @override
  int get replyCount;
  @override
  int get followerCount;
  @override
  int get followingCount;
  @override
  int get likeReceivedCount;
  @override
  int get likeGivenCount;
  @override
  int get collectionCount;
  @override
  String get createdAt;

  /// Create a copy of SettingsStatsPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$SettingsStatsPayloadImplCopyWith<_$SettingsStatsPayloadImpl>
  get copyWith => throw _privateConstructorUsedError;
}

SettingsPageProps _$SettingsPagePropsFromJson(Map<String, dynamic> json) {
  return _SettingsPageProps.fromJson(json);
}

/// @nodoc
mixin _$SettingsPageProps {
  SettingsUserPayload get user => throw _privateConstructorUsedError;
  bool get googleOAuthReady => throw _privateConstructorUsedError;
  bool get appleOAuthReady => throw _privateConstructorUsedError;

  /// issue #530：无邮箱 OAuth 绑定账号可走 set-password 首次设密（服务端门禁）。
  bool get canSetPassword => throw _privateConstructorUsedError;
  SettingsStatsPayload get stats => throw _privateConstructorUsedError;
  List<TabItemPayload> get tabs => throw _privateConstructorUsedError;

  /// Serializes this SettingsPageProps to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of SettingsPageProps
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $SettingsPagePropsCopyWith<SettingsPageProps> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $SettingsPagePropsCopyWith<$Res> {
  factory $SettingsPagePropsCopyWith(
    SettingsPageProps value,
    $Res Function(SettingsPageProps) then,
  ) = _$SettingsPagePropsCopyWithImpl<$Res, SettingsPageProps>;
  @useResult
  $Res call({
    SettingsUserPayload user,
    bool googleOAuthReady,
    bool appleOAuthReady,
    bool canSetPassword,
    SettingsStatsPayload stats,
    List<TabItemPayload> tabs,
  });

  $SettingsUserPayloadCopyWith<$Res> get user;
  $SettingsStatsPayloadCopyWith<$Res> get stats;
}

/// @nodoc
class _$SettingsPagePropsCopyWithImpl<$Res, $Val extends SettingsPageProps>
    implements $SettingsPagePropsCopyWith<$Res> {
  _$SettingsPagePropsCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of SettingsPageProps
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? user = null,
    Object? googleOAuthReady = null,
    Object? appleOAuthReady = null,
    Object? canSetPassword = null,
    Object? stats = null,
    Object? tabs = null,
  }) {
    return _then(
      _value.copyWith(
            user: null == user
                ? _value.user
                : user // ignore: cast_nullable_to_non_nullable
                      as SettingsUserPayload,
            googleOAuthReady: null == googleOAuthReady
                ? _value.googleOAuthReady
                : googleOAuthReady // ignore: cast_nullable_to_non_nullable
                      as bool,
            appleOAuthReady: null == appleOAuthReady
                ? _value.appleOAuthReady
                : appleOAuthReady // ignore: cast_nullable_to_non_nullable
                      as bool,
            canSetPassword: null == canSetPassword
                ? _value.canSetPassword
                : canSetPassword // ignore: cast_nullable_to_non_nullable
                      as bool,
            stats: null == stats
                ? _value.stats
                : stats // ignore: cast_nullable_to_non_nullable
                      as SettingsStatsPayload,
            tabs: null == tabs
                ? _value.tabs
                : tabs // ignore: cast_nullable_to_non_nullable
                      as List<TabItemPayload>,
          )
          as $Val,
    );
  }

  /// Create a copy of SettingsPageProps
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $SettingsUserPayloadCopyWith<$Res> get user {
    return $SettingsUserPayloadCopyWith<$Res>(_value.user, (value) {
      return _then(_value.copyWith(user: value) as $Val);
    });
  }

  /// Create a copy of SettingsPageProps
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $SettingsStatsPayloadCopyWith<$Res> get stats {
    return $SettingsStatsPayloadCopyWith<$Res>(_value.stats, (value) {
      return _then(_value.copyWith(stats: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$SettingsPagePropsImplCopyWith<$Res>
    implements $SettingsPagePropsCopyWith<$Res> {
  factory _$$SettingsPagePropsImplCopyWith(
    _$SettingsPagePropsImpl value,
    $Res Function(_$SettingsPagePropsImpl) then,
  ) = __$$SettingsPagePropsImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    SettingsUserPayload user,
    bool googleOAuthReady,
    bool appleOAuthReady,
    bool canSetPassword,
    SettingsStatsPayload stats,
    List<TabItemPayload> tabs,
  });

  @override
  $SettingsUserPayloadCopyWith<$Res> get user;
  @override
  $SettingsStatsPayloadCopyWith<$Res> get stats;
}

/// @nodoc
class __$$SettingsPagePropsImplCopyWithImpl<$Res>
    extends _$SettingsPagePropsCopyWithImpl<$Res, _$SettingsPagePropsImpl>
    implements _$$SettingsPagePropsImplCopyWith<$Res> {
  __$$SettingsPagePropsImplCopyWithImpl(
    _$SettingsPagePropsImpl _value,
    $Res Function(_$SettingsPagePropsImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of SettingsPageProps
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? user = null,
    Object? googleOAuthReady = null,
    Object? appleOAuthReady = null,
    Object? canSetPassword = null,
    Object? stats = null,
    Object? tabs = null,
  }) {
    return _then(
      _$SettingsPagePropsImpl(
        user: null == user
            ? _value.user
            : user // ignore: cast_nullable_to_non_nullable
                  as SettingsUserPayload,
        googleOAuthReady: null == googleOAuthReady
            ? _value.googleOAuthReady
            : googleOAuthReady // ignore: cast_nullable_to_non_nullable
                  as bool,
        appleOAuthReady: null == appleOAuthReady
            ? _value.appleOAuthReady
            : appleOAuthReady // ignore: cast_nullable_to_non_nullable
                  as bool,
        canSetPassword: null == canSetPassword
            ? _value.canSetPassword
            : canSetPassword // ignore: cast_nullable_to_non_nullable
                  as bool,
        stats: null == stats
            ? _value.stats
            : stats // ignore: cast_nullable_to_non_nullable
                  as SettingsStatsPayload,
        tabs: null == tabs
            ? _value._tabs
            : tabs // ignore: cast_nullable_to_non_nullable
                  as List<TabItemPayload>,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$SettingsPagePropsImpl implements _SettingsPageProps {
  const _$SettingsPagePropsImpl({
    required this.user,
    this.googleOAuthReady = false,
    this.appleOAuthReady = false,
    this.canSetPassword = false,
    required this.stats,
    required final List<TabItemPayload> tabs,
  }) : _tabs = tabs;

  factory _$SettingsPagePropsImpl.fromJson(Map<String, dynamic> json) =>
      _$$SettingsPagePropsImplFromJson(json);

  @override
  final SettingsUserPayload user;
  @override
  @JsonKey()
  final bool googleOAuthReady;
  @override
  @JsonKey()
  final bool appleOAuthReady;

  /// issue #530：无邮箱 OAuth 绑定账号可走 set-password 首次设密（服务端门禁）。
  @override
  @JsonKey()
  final bool canSetPassword;
  @override
  final SettingsStatsPayload stats;
  final List<TabItemPayload> _tabs;
  @override
  List<TabItemPayload> get tabs {
    if (_tabs is EqualUnmodifiableListView) return _tabs;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_tabs);
  }

  @override
  String toString() {
    return 'SettingsPageProps(user: $user, googleOAuthReady: $googleOAuthReady, appleOAuthReady: $appleOAuthReady, canSetPassword: $canSetPassword, stats: $stats, tabs: $tabs)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$SettingsPagePropsImpl &&
            (identical(other.user, user) || other.user == user) &&
            (identical(other.googleOAuthReady, googleOAuthReady) ||
                other.googleOAuthReady == googleOAuthReady) &&
            (identical(other.appleOAuthReady, appleOAuthReady) ||
                other.appleOAuthReady == appleOAuthReady) &&
            (identical(other.canSetPassword, canSetPassword) ||
                other.canSetPassword == canSetPassword) &&
            (identical(other.stats, stats) || other.stats == stats) &&
            const DeepCollectionEquality().equals(other._tabs, _tabs));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    user,
    googleOAuthReady,
    appleOAuthReady,
    canSetPassword,
    stats,
    const DeepCollectionEquality().hash(_tabs),
  );

  /// Create a copy of SettingsPageProps
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$SettingsPagePropsImplCopyWith<_$SettingsPagePropsImpl> get copyWith =>
      __$$SettingsPagePropsImplCopyWithImpl<_$SettingsPagePropsImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$SettingsPagePropsImplToJson(this);
  }
}

abstract class _SettingsPageProps implements SettingsPageProps {
  const factory _SettingsPageProps({
    required final SettingsUserPayload user,
    final bool googleOAuthReady,
    final bool appleOAuthReady,
    final bool canSetPassword,
    required final SettingsStatsPayload stats,
    required final List<TabItemPayload> tabs,
  }) = _$SettingsPagePropsImpl;

  factory _SettingsPageProps.fromJson(Map<String, dynamic> json) =
      _$SettingsPagePropsImpl.fromJson;

  @override
  SettingsUserPayload get user;
  @override
  bool get googleOAuthReady;
  @override
  bool get appleOAuthReady;

  /// issue #530：无邮箱 OAuth 绑定账号可走 set-password 首次设密（服务端门禁）。
  @override
  bool get canSetPassword;
  @override
  SettingsStatsPayload get stats;
  @override
  List<TabItemPayload> get tabs;

  /// Create a copy of SettingsPageProps
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$SettingsPagePropsImplCopyWith<_$SettingsPagePropsImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

PrivateNotePayload _$PrivateNotePayloadFromJson(Map<String, dynamic> json) {
  return _PrivateNotePayload.fromJson(json);
}

/// @nodoc
mixin _$PrivateNotePayload {
  int get targetUserId => throw _privateConstructorUsedError;
  String get username => throw _privateConstructorUsedError;
  String get note => throw _privateConstructorUsedError;

  /// Serializes this PrivateNotePayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of PrivateNotePayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $PrivateNotePayloadCopyWith<PrivateNotePayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $PrivateNotePayloadCopyWith<$Res> {
  factory $PrivateNotePayloadCopyWith(
    PrivateNotePayload value,
    $Res Function(PrivateNotePayload) then,
  ) = _$PrivateNotePayloadCopyWithImpl<$Res, PrivateNotePayload>;
  @useResult
  $Res call({int targetUserId, String username, String note});
}

/// @nodoc
class _$PrivateNotePayloadCopyWithImpl<$Res, $Val extends PrivateNotePayload>
    implements $PrivateNotePayloadCopyWith<$Res> {
  _$PrivateNotePayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of PrivateNotePayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? targetUserId = null,
    Object? username = null,
    Object? note = null,
  }) {
    return _then(
      _value.copyWith(
            targetUserId: null == targetUserId
                ? _value.targetUserId
                : targetUserId // ignore: cast_nullable_to_non_nullable
                      as int,
            username: null == username
                ? _value.username
                : username // ignore: cast_nullable_to_non_nullable
                      as String,
            note: null == note
                ? _value.note
                : note // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$PrivateNotePayloadImplCopyWith<$Res>
    implements $PrivateNotePayloadCopyWith<$Res> {
  factory _$$PrivateNotePayloadImplCopyWith(
    _$PrivateNotePayloadImpl value,
    $Res Function(_$PrivateNotePayloadImpl) then,
  ) = __$$PrivateNotePayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({int targetUserId, String username, String note});
}

/// @nodoc
class __$$PrivateNotePayloadImplCopyWithImpl<$Res>
    extends _$PrivateNotePayloadCopyWithImpl<$Res, _$PrivateNotePayloadImpl>
    implements _$$PrivateNotePayloadImplCopyWith<$Res> {
  __$$PrivateNotePayloadImplCopyWithImpl(
    _$PrivateNotePayloadImpl _value,
    $Res Function(_$PrivateNotePayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of PrivateNotePayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? targetUserId = null,
    Object? username = null,
    Object? note = null,
  }) {
    return _then(
      _$PrivateNotePayloadImpl(
        targetUserId: null == targetUserId
            ? _value.targetUserId
            : targetUserId // ignore: cast_nullable_to_non_nullable
                  as int,
        username: null == username
            ? _value.username
            : username // ignore: cast_nullable_to_non_nullable
                  as String,
        note: null == note
            ? _value.note
            : note // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$PrivateNotePayloadImpl implements _PrivateNotePayload {
  const _$PrivateNotePayloadImpl({
    required this.targetUserId,
    required this.username,
    required this.note,
  });

  factory _$PrivateNotePayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$PrivateNotePayloadImplFromJson(json);

  @override
  final int targetUserId;
  @override
  final String username;
  @override
  final String note;

  @override
  String toString() {
    return 'PrivateNotePayload(targetUserId: $targetUserId, username: $username, note: $note)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$PrivateNotePayloadImpl &&
            (identical(other.targetUserId, targetUserId) ||
                other.targetUserId == targetUserId) &&
            (identical(other.username, username) ||
                other.username == username) &&
            (identical(other.note, note) || other.note == note));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, targetUserId, username, note);

  /// Create a copy of PrivateNotePayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$PrivateNotePayloadImplCopyWith<_$PrivateNotePayloadImpl> get copyWith =>
      __$$PrivateNotePayloadImplCopyWithImpl<_$PrivateNotePayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$PrivateNotePayloadImplToJson(this);
  }
}

abstract class _PrivateNotePayload implements PrivateNotePayload {
  const factory _PrivateNotePayload({
    required final int targetUserId,
    required final String username,
    required final String note,
  }) = _$PrivateNotePayloadImpl;

  factory _PrivateNotePayload.fromJson(Map<String, dynamic> json) =
      _$PrivateNotePayloadImpl.fromJson;

  @override
  int get targetUserId;
  @override
  String get username;
  @override
  String get note;

  /// Create a copy of PrivateNotePayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$PrivateNotePayloadImplCopyWith<_$PrivateNotePayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

PrivateNotesPayload _$PrivateNotesPayloadFromJson(Map<String, dynamic> json) {
  return _PrivateNotesPayload.fromJson(json);
}

/// @nodoc
mixin _$PrivateNotesPayload {
  int get ownerId => throw _privateConstructorUsedError;
  List<PrivateNotePayload> get notes => throw _privateConstructorUsedError;

  /// Serializes this PrivateNotesPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of PrivateNotesPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $PrivateNotesPayloadCopyWith<PrivateNotesPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $PrivateNotesPayloadCopyWith<$Res> {
  factory $PrivateNotesPayloadCopyWith(
    PrivateNotesPayload value,
    $Res Function(PrivateNotesPayload) then,
  ) = _$PrivateNotesPayloadCopyWithImpl<$Res, PrivateNotesPayload>;
  @useResult
  $Res call({int ownerId, List<PrivateNotePayload> notes});
}

/// @nodoc
class _$PrivateNotesPayloadCopyWithImpl<$Res, $Val extends PrivateNotesPayload>
    implements $PrivateNotesPayloadCopyWith<$Res> {
  _$PrivateNotesPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of PrivateNotesPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({Object? ownerId = null, Object? notes = null}) {
    return _then(
      _value.copyWith(
            ownerId: null == ownerId
                ? _value.ownerId
                : ownerId // ignore: cast_nullable_to_non_nullable
                      as int,
            notes: null == notes
                ? _value.notes
                : notes // ignore: cast_nullable_to_non_nullable
                      as List<PrivateNotePayload>,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$PrivateNotesPayloadImplCopyWith<$Res>
    implements $PrivateNotesPayloadCopyWith<$Res> {
  factory _$$PrivateNotesPayloadImplCopyWith(
    _$PrivateNotesPayloadImpl value,
    $Res Function(_$PrivateNotesPayloadImpl) then,
  ) = __$$PrivateNotesPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({int ownerId, List<PrivateNotePayload> notes});
}

/// @nodoc
class __$$PrivateNotesPayloadImplCopyWithImpl<$Res>
    extends _$PrivateNotesPayloadCopyWithImpl<$Res, _$PrivateNotesPayloadImpl>
    implements _$$PrivateNotesPayloadImplCopyWith<$Res> {
  __$$PrivateNotesPayloadImplCopyWithImpl(
    _$PrivateNotesPayloadImpl _value,
    $Res Function(_$PrivateNotesPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of PrivateNotesPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({Object? ownerId = null, Object? notes = null}) {
    return _then(
      _$PrivateNotesPayloadImpl(
        ownerId: null == ownerId
            ? _value.ownerId
            : ownerId // ignore: cast_nullable_to_non_nullable
                  as int,
        notes: null == notes
            ? _value._notes
            : notes // ignore: cast_nullable_to_non_nullable
                  as List<PrivateNotePayload>,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$PrivateNotesPayloadImpl implements _PrivateNotesPayload {
  const _$PrivateNotesPayloadImpl({
    required this.ownerId,
    required final List<PrivateNotePayload> notes,
  }) : _notes = notes;

  factory _$PrivateNotesPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$PrivateNotesPayloadImplFromJson(json);

  @override
  final int ownerId;
  final List<PrivateNotePayload> _notes;
  @override
  List<PrivateNotePayload> get notes {
    if (_notes is EqualUnmodifiableListView) return _notes;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_notes);
  }

  @override
  String toString() {
    return 'PrivateNotesPayload(ownerId: $ownerId, notes: $notes)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$PrivateNotesPayloadImpl &&
            (identical(other.ownerId, ownerId) || other.ownerId == ownerId) &&
            const DeepCollectionEquality().equals(other._notes, _notes));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    ownerId,
    const DeepCollectionEquality().hash(_notes),
  );

  /// Create a copy of PrivateNotesPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$PrivateNotesPayloadImplCopyWith<_$PrivateNotesPayloadImpl> get copyWith =>
      __$$PrivateNotesPayloadImplCopyWithImpl<_$PrivateNotesPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$PrivateNotesPayloadImplToJson(this);
  }
}

abstract class _PrivateNotesPayload implements PrivateNotesPayload {
  const factory _PrivateNotesPayload({
    required final int ownerId,
    required final List<PrivateNotePayload> notes,
  }) = _$PrivateNotesPayloadImpl;

  factory _PrivateNotesPayload.fromJson(Map<String, dynamic> json) =
      _$PrivateNotesPayloadImpl.fromJson;

  @override
  int get ownerId;
  @override
  List<PrivateNotePayload> get notes;

  /// Create a copy of PrivateNotesPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$PrivateNotesPayloadImplCopyWith<_$PrivateNotesPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
