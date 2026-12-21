// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'topic.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
  'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models',
);

UserBriefPayload _$UserBriefPayloadFromJson(Map<String, dynamic> json) {
  return _UserBriefPayload.fromJson(json);
}

/// @nodoc
mixin _$UserBriefPayload {
  @JsonKey(fromJson: UserDecoration.parse)
  UserDecoration? get decoration => throw _privateConstructorUsedError;
  int get id => throw _privateConstructorUsedError;
  String? get kind => throw _privateConstructorUsedError;
  String? get publicUid => throw _privateConstructorUsedError;
  String? get profileUrl => throw _privateConstructorUsedError;
  String get username => throw _privateConstructorUsedError;
  String? get nickname => throw _privateConstructorUsedError;
  String get avatarUrl => throw _privateConstructorUsedError;
  UserBadgePayload? get wornBadge => throw _privateConstructorUsedError;

  /// Serializes this UserBriefPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserBriefPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserBriefPayloadCopyWith<UserBriefPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserBriefPayloadCopyWith<$Res> {
  factory $UserBriefPayloadCopyWith(
    UserBriefPayload value,
    $Res Function(UserBriefPayload) then,
  ) = _$UserBriefPayloadCopyWithImpl<$Res, UserBriefPayload>;
  @useResult
  $Res call({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    int id,
    String? kind,
    String? publicUid,
    String? profileUrl,
    String username,
    String? nickname,
    String avatarUrl,
    UserBadgePayload? wornBadge,
  });

  $UserBadgePayloadCopyWith<$Res>? get wornBadge;
}

/// @nodoc
class _$UserBriefPayloadCopyWithImpl<$Res, $Val extends UserBriefPayload>
    implements $UserBriefPayloadCopyWith<$Res> {
  _$UserBriefPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserBriefPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? decoration = freezed,
    Object? id = null,
    Object? kind = freezed,
    Object? publicUid = freezed,
    Object? profileUrl = freezed,
    Object? username = null,
    Object? nickname = freezed,
    Object? avatarUrl = null,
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
            kind: freezed == kind
                ? _value.kind
                : kind // ignore: cast_nullable_to_non_nullable
                      as String?,
            publicUid: freezed == publicUid
                ? _value.publicUid
                : publicUid // ignore: cast_nullable_to_non_nullable
                      as String?,
            profileUrl: freezed == profileUrl
                ? _value.profileUrl
                : profileUrl // ignore: cast_nullable_to_non_nullable
                      as String?,
            username: null == username
                ? _value.username
                : username // ignore: cast_nullable_to_non_nullable
                      as String,
            nickname: freezed == nickname
                ? _value.nickname
                : nickname // ignore: cast_nullable_to_non_nullable
                      as String?,
            avatarUrl: null == avatarUrl
                ? _value.avatarUrl
                : avatarUrl // ignore: cast_nullable_to_non_nullable
                      as String,
            wornBadge: freezed == wornBadge
                ? _value.wornBadge
                : wornBadge // ignore: cast_nullable_to_non_nullable
                      as UserBadgePayload?,
          )
          as $Val,
    );
  }

  /// Create a copy of UserBriefPayload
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
abstract class _$$UserBriefPayloadImplCopyWith<$Res>
    implements $UserBriefPayloadCopyWith<$Res> {
  factory _$$UserBriefPayloadImplCopyWith(
    _$UserBriefPayloadImpl value,
    $Res Function(_$UserBriefPayloadImpl) then,
  ) = __$$UserBriefPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    @JsonKey(fromJson: UserDecoration.parse) UserDecoration? decoration,
    int id,
    String? kind,
    String? publicUid,
    String? profileUrl,
    String username,
    String? nickname,
    String avatarUrl,
    UserBadgePayload? wornBadge,
  });

  @override
  $UserBadgePayloadCopyWith<$Res>? get wornBadge;
}

/// @nodoc
class __$$UserBriefPayloadImplCopyWithImpl<$Res>
    extends _$UserBriefPayloadCopyWithImpl<$Res, _$UserBriefPayloadImpl>
    implements _$$UserBriefPayloadImplCopyWith<$Res> {
  __$$UserBriefPayloadImplCopyWithImpl(
    _$UserBriefPayloadImpl _value,
    $Res Function(_$UserBriefPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserBriefPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? decoration = freezed,
    Object? id = null,
    Object? kind = freezed,
    Object? publicUid = freezed,
    Object? profileUrl = freezed,
    Object? username = null,
    Object? nickname = freezed,
    Object? avatarUrl = null,
    Object? wornBadge = freezed,
  }) {
    return _then(
      _$UserBriefPayloadImpl(
        decoration: freezed == decoration
            ? _value.decoration
            : decoration // ignore: cast_nullable_to_non_nullable
                  as UserDecoration?,
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        kind: freezed == kind
            ? _value.kind
            : kind // ignore: cast_nullable_to_non_nullable
                  as String?,
        publicUid: freezed == publicUid
            ? _value.publicUid
            : publicUid // ignore: cast_nullable_to_non_nullable
                  as String?,
        profileUrl: freezed == profileUrl
            ? _value.profileUrl
            : profileUrl // ignore: cast_nullable_to_non_nullable
                  as String?,
        username: null == username
            ? _value.username
            : username // ignore: cast_nullable_to_non_nullable
                  as String,
        nickname: freezed == nickname
            ? _value.nickname
            : nickname // ignore: cast_nullable_to_non_nullable
                  as String?,
        avatarUrl: null == avatarUrl
            ? _value.avatarUrl
            : avatarUrl // ignore: cast_nullable_to_non_nullable
                  as String,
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
class _$UserBriefPayloadImpl implements _UserBriefPayload {
  const _$UserBriefPayloadImpl({
    @JsonKey(fromJson: UserDecoration.parse) this.decoration,
    required this.id,
    this.kind,
    this.publicUid,
    this.profileUrl,
    required this.username,
    this.nickname,
    required this.avatarUrl,
    this.wornBadge,
  });

  factory _$UserBriefPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserBriefPayloadImplFromJson(json);

  @override
  @JsonKey(fromJson: UserDecoration.parse)
  final UserDecoration? decoration;
  @override
  final int id;
  @override
  final String? kind;
  @override
  final String? publicUid;
  @override
  final String? profileUrl;
  @override
  final String username;
  @override
  final String? nickname;
  @override
  final String avatarUrl;
  @override
  final UserBadgePayload? wornBadge;

  @override
  String toString() {
    return 'UserBriefPayload(decoration: $decoration, id: $id, kind: $kind, publicUid: $publicUid, profileUrl: $profileUrl, username: $username, nickname: $nickname, avatarUrl: $avatarUrl, wornBadge: $wornBadge)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserBriefPayloadImpl &&
            (identical(other.decoration, decoration) ||
                other.decoration == decoration) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.kind, kind) || other.kind == kind) &&
            (identical(other.publicUid, publicUid) ||
                other.publicUid == publicUid) &&
            (identical(other.profileUrl, profileUrl) ||
                other.profileUrl == profileUrl) &&
            (identical(other.username, username) ||
                other.username == username) &&
            (identical(other.nickname, nickname) ||
                other.nickname == nickname) &&
            (identical(other.avatarUrl, avatarUrl) ||
                other.avatarUrl == avatarUrl) &&
            (identical(other.wornBadge, wornBadge) ||
                other.wornBadge == wornBadge));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    decoration,
    id,
    kind,
    publicUid,
    profileUrl,
    username,
    nickname,
    avatarUrl,
    wornBadge,
  );

  /// Create a copy of UserBriefPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserBriefPayloadImplCopyWith<_$UserBriefPayloadImpl> get copyWith =>
      __$$UserBriefPayloadImplCopyWithImpl<_$UserBriefPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$UserBriefPayloadImplToJson(this);
  }
}

abstract class _UserBriefPayload implements UserBriefPayload {
  const factory _UserBriefPayload({
    @JsonKey(fromJson: UserDecoration.parse) final UserDecoration? decoration,
    required final int id,
    final String? kind,
    final String? publicUid,
    final String? profileUrl,
    required final String username,
    final String? nickname,
    required final String avatarUrl,
    final UserBadgePayload? wornBadge,
  }) = _$UserBriefPayloadImpl;

  factory _UserBriefPayload.fromJson(Map<String, dynamic> json) =
      _$UserBriefPayloadImpl.fromJson;

  @override
  @JsonKey(fromJson: UserDecoration.parse)
  UserDecoration? get decoration;
  @override
  int get id;
  @override
  String? get kind;
  @override
  String? get publicUid;
  @override
  String? get profileUrl;
  @override
  String get username;
  @override
  String? get nickname;
  @override
  String get avatarUrl;
  @override
  UserBadgePayload? get wornBadge;

  /// Create a copy of UserBriefPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserBriefPayloadImplCopyWith<_$UserBriefPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

BadgePayload _$BadgePayloadFromJson(Map<String, dynamic> json) {
  return _BadgePayload.fromJson(json);
}

/// @nodoc
mixin _$BadgePayload {
  String get code => throw _privateConstructorUsedError;
  String get type => throw _privateConstructorUsedError;
  String get grantMode => throw _privateConstructorUsedError;
  String get name => throw _privateConstructorUsedError;
  String get description => throw _privateConstructorUsedError;
  String get iconType => throw _privateConstructorUsedError;
  String get iconKey => throw _privateConstructorUsedError;
  String get iconUrl => throw _privateConstructorUsedError;
  String get color => throw _privateConstructorUsedError;
  String get level => throw _privateConstructorUsedError;
  bool get isEnabled => throw _privateConstructorUsedError;
  bool get isWearable => throw _privateConstructorUsedError;
  int get sortOrder => throw _privateConstructorUsedError;

  /// Serializes this BadgePayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of BadgePayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $BadgePayloadCopyWith<BadgePayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $BadgePayloadCopyWith<$Res> {
  factory $BadgePayloadCopyWith(
    BadgePayload value,
    $Res Function(BadgePayload) then,
  ) = _$BadgePayloadCopyWithImpl<$Res, BadgePayload>;
  @useResult
  $Res call({
    String code,
    String type,
    String grantMode,
    String name,
    String description,
    String iconType,
    String iconKey,
    String iconUrl,
    String color,
    String level,
    bool isEnabled,
    bool isWearable,
    int sortOrder,
  });
}

/// @nodoc
class _$BadgePayloadCopyWithImpl<$Res, $Val extends BadgePayload>
    implements $BadgePayloadCopyWith<$Res> {
  _$BadgePayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of BadgePayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? code = null,
    Object? type = null,
    Object? grantMode = null,
    Object? name = null,
    Object? description = null,
    Object? iconType = null,
    Object? iconKey = null,
    Object? iconUrl = null,
    Object? color = null,
    Object? level = null,
    Object? isEnabled = null,
    Object? isWearable = null,
    Object? sortOrder = null,
  }) {
    return _then(
      _value.copyWith(
            code: null == code
                ? _value.code
                : code // ignore: cast_nullable_to_non_nullable
                      as String,
            type: null == type
                ? _value.type
                : type // ignore: cast_nullable_to_non_nullable
                      as String,
            grantMode: null == grantMode
                ? _value.grantMode
                : grantMode // ignore: cast_nullable_to_non_nullable
                      as String,
            name: null == name
                ? _value.name
                : name // ignore: cast_nullable_to_non_nullable
                      as String,
            description: null == description
                ? _value.description
                : description // ignore: cast_nullable_to_non_nullable
                      as String,
            iconType: null == iconType
                ? _value.iconType
                : iconType // ignore: cast_nullable_to_non_nullable
                      as String,
            iconKey: null == iconKey
                ? _value.iconKey
                : iconKey // ignore: cast_nullable_to_non_nullable
                      as String,
            iconUrl: null == iconUrl
                ? _value.iconUrl
                : iconUrl // ignore: cast_nullable_to_non_nullable
                      as String,
            color: null == color
                ? _value.color
                : color // ignore: cast_nullable_to_non_nullable
                      as String,
            level: null == level
                ? _value.level
                : level // ignore: cast_nullable_to_non_nullable
                      as String,
            isEnabled: null == isEnabled
                ? _value.isEnabled
                : isEnabled // ignore: cast_nullable_to_non_nullable
                      as bool,
            isWearable: null == isWearable
                ? _value.isWearable
                : isWearable // ignore: cast_nullable_to_non_nullable
                      as bool,
            sortOrder: null == sortOrder
                ? _value.sortOrder
                : sortOrder // ignore: cast_nullable_to_non_nullable
                      as int,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$BadgePayloadImplCopyWith<$Res>
    implements $BadgePayloadCopyWith<$Res> {
  factory _$$BadgePayloadImplCopyWith(
    _$BadgePayloadImpl value,
    $Res Function(_$BadgePayloadImpl) then,
  ) = __$$BadgePayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    String code,
    String type,
    String grantMode,
    String name,
    String description,
    String iconType,
    String iconKey,
    String iconUrl,
    String color,
    String level,
    bool isEnabled,
    bool isWearable,
    int sortOrder,
  });
}

/// @nodoc
class __$$BadgePayloadImplCopyWithImpl<$Res>
    extends _$BadgePayloadCopyWithImpl<$Res, _$BadgePayloadImpl>
    implements _$$BadgePayloadImplCopyWith<$Res> {
  __$$BadgePayloadImplCopyWithImpl(
    _$BadgePayloadImpl _value,
    $Res Function(_$BadgePayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of BadgePayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? code = null,
    Object? type = null,
    Object? grantMode = null,
    Object? name = null,
    Object? description = null,
    Object? iconType = null,
    Object? iconKey = null,
    Object? iconUrl = null,
    Object? color = null,
    Object? level = null,
    Object? isEnabled = null,
    Object? isWearable = null,
    Object? sortOrder = null,
  }) {
    return _then(
      _$BadgePayloadImpl(
        code: null == code
            ? _value.code
            : code // ignore: cast_nullable_to_non_nullable
                  as String,
        type: null == type
            ? _value.type
            : type // ignore: cast_nullable_to_non_nullable
                  as String,
        grantMode: null == grantMode
            ? _value.grantMode
            : grantMode // ignore: cast_nullable_to_non_nullable
                  as String,
        name: null == name
            ? _value.name
            : name // ignore: cast_nullable_to_non_nullable
                  as String,
        description: null == description
            ? _value.description
            : description // ignore: cast_nullable_to_non_nullable
                  as String,
        iconType: null == iconType
            ? _value.iconType
            : iconType // ignore: cast_nullable_to_non_nullable
                  as String,
        iconKey: null == iconKey
            ? _value.iconKey
            : iconKey // ignore: cast_nullable_to_non_nullable
                  as String,
        iconUrl: null == iconUrl
            ? _value.iconUrl
            : iconUrl // ignore: cast_nullable_to_non_nullable
                  as String,
        color: null == color
            ? _value.color
            : color // ignore: cast_nullable_to_non_nullable
                  as String,
        level: null == level
            ? _value.level
            : level // ignore: cast_nullable_to_non_nullable
                  as String,
        isEnabled: null == isEnabled
            ? _value.isEnabled
            : isEnabled // ignore: cast_nullable_to_non_nullable
                  as bool,
        isWearable: null == isWearable
            ? _value.isWearable
            : isWearable // ignore: cast_nullable_to_non_nullable
                  as bool,
        sortOrder: null == sortOrder
            ? _value.sortOrder
            : sortOrder // ignore: cast_nullable_to_non_nullable
                  as int,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$BadgePayloadImpl implements _BadgePayload {
  const _$BadgePayloadImpl({
    required this.code,
    required this.type,
    required this.grantMode,
    required this.name,
    required this.description,
    required this.iconType,
    required this.iconKey,
    required this.iconUrl,
    required this.color,
    required this.level,
    required this.isEnabled,
    required this.isWearable,
    required this.sortOrder,
  });

  factory _$BadgePayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$BadgePayloadImplFromJson(json);

  @override
  final String code;
  @override
  final String type;
  @override
  final String grantMode;
  @override
  final String name;
  @override
  final String description;
  @override
  final String iconType;
  @override
  final String iconKey;
  @override
  final String iconUrl;
  @override
  final String color;
  @override
  final String level;
  @override
  final bool isEnabled;
  @override
  final bool isWearable;
  @override
  final int sortOrder;

  @override
  String toString() {
    return 'BadgePayload(code: $code, type: $type, grantMode: $grantMode, name: $name, description: $description, iconType: $iconType, iconKey: $iconKey, iconUrl: $iconUrl, color: $color, level: $level, isEnabled: $isEnabled, isWearable: $isWearable, sortOrder: $sortOrder)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$BadgePayloadImpl &&
            (identical(other.code, code) || other.code == code) &&
            (identical(other.type, type) || other.type == type) &&
            (identical(other.grantMode, grantMode) ||
                other.grantMode == grantMode) &&
            (identical(other.name, name) || other.name == name) &&
            (identical(other.description, description) ||
                other.description == description) &&
            (identical(other.iconType, iconType) ||
                other.iconType == iconType) &&
            (identical(other.iconKey, iconKey) || other.iconKey == iconKey) &&
            (identical(other.iconUrl, iconUrl) || other.iconUrl == iconUrl) &&
            (identical(other.color, color) || other.color == color) &&
            (identical(other.level, level) || other.level == level) &&
            (identical(other.isEnabled, isEnabled) ||
                other.isEnabled == isEnabled) &&
            (identical(other.isWearable, isWearable) ||
                other.isWearable == isWearable) &&
            (identical(other.sortOrder, sortOrder) ||
                other.sortOrder == sortOrder));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    code,
    type,
    grantMode,
    name,
    description,
    iconType,
    iconKey,
    iconUrl,
    color,
    level,
    isEnabled,
    isWearable,
    sortOrder,
  );

  /// Create a copy of BadgePayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$BadgePayloadImplCopyWith<_$BadgePayloadImpl> get copyWith =>
      __$$BadgePayloadImplCopyWithImpl<_$BadgePayloadImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$BadgePayloadImplToJson(this);
  }
}

abstract class _BadgePayload implements BadgePayload {
  const factory _BadgePayload({
    required final String code,
    required final String type,
    required final String grantMode,
    required final String name,
    required final String description,
    required final String iconType,
    required final String iconKey,
    required final String iconUrl,
    required final String color,
    required final String level,
    required final bool isEnabled,
    required final bool isWearable,
    required final int sortOrder,
  }) = _$BadgePayloadImpl;

  factory _BadgePayload.fromJson(Map<String, dynamic> json) =
      _$BadgePayloadImpl.fromJson;

  @override
  String get code;
  @override
  String get type;
  @override
  String get grantMode;
  @override
  String get name;
  @override
  String get description;
  @override
  String get iconType;
  @override
  String get iconKey;
  @override
  String get iconUrl;
  @override
  String get color;
  @override
  String get level;
  @override
  bool get isEnabled;
  @override
  bool get isWearable;
  @override
  int get sortOrder;

  /// Create a copy of BadgePayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$BadgePayloadImplCopyWith<_$BadgePayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

UserBadgePayload _$UserBadgePayloadFromJson(Map<String, dynamic> json) {
  return _UserBadgePayload.fromJson(json);
}

/// @nodoc
mixin _$UserBadgePayload {
  String get code => throw _privateConstructorUsedError;
  String get type => throw _privateConstructorUsedError;
  String get grantMode => throw _privateConstructorUsedError;
  String get name => throw _privateConstructorUsedError;
  String get description => throw _privateConstructorUsedError;
  String get iconType => throw _privateConstructorUsedError;
  String get iconKey => throw _privateConstructorUsedError;
  String get iconUrl => throw _privateConstructorUsedError;
  String get color => throw _privateConstructorUsedError;
  String get level => throw _privateConstructorUsedError;
  bool get isEnabled => throw _privateConstructorUsedError;
  bool get isWearable => throw _privateConstructorUsedError;
  int get sortOrder => throw _privateConstructorUsedError;
  String get source => throw _privateConstructorUsedError;
  String get reason => throw _privateConstructorUsedError;
  String get grantedAt => throw _privateConstructorUsedError;

  /// Serializes this UserBadgePayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of UserBadgePayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $UserBadgePayloadCopyWith<UserBadgePayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $UserBadgePayloadCopyWith<$Res> {
  factory $UserBadgePayloadCopyWith(
    UserBadgePayload value,
    $Res Function(UserBadgePayload) then,
  ) = _$UserBadgePayloadCopyWithImpl<$Res, UserBadgePayload>;
  @useResult
  $Res call({
    String code,
    String type,
    String grantMode,
    String name,
    String description,
    String iconType,
    String iconKey,
    String iconUrl,
    String color,
    String level,
    bool isEnabled,
    bool isWearable,
    int sortOrder,
    String source,
    String reason,
    String grantedAt,
  });
}

/// @nodoc
class _$UserBadgePayloadCopyWithImpl<$Res, $Val extends UserBadgePayload>
    implements $UserBadgePayloadCopyWith<$Res> {
  _$UserBadgePayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of UserBadgePayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? code = null,
    Object? type = null,
    Object? grantMode = null,
    Object? name = null,
    Object? description = null,
    Object? iconType = null,
    Object? iconKey = null,
    Object? iconUrl = null,
    Object? color = null,
    Object? level = null,
    Object? isEnabled = null,
    Object? isWearable = null,
    Object? sortOrder = null,
    Object? source = null,
    Object? reason = null,
    Object? grantedAt = null,
  }) {
    return _then(
      _value.copyWith(
            code: null == code
                ? _value.code
                : code // ignore: cast_nullable_to_non_nullable
                      as String,
            type: null == type
                ? _value.type
                : type // ignore: cast_nullable_to_non_nullable
                      as String,
            grantMode: null == grantMode
                ? _value.grantMode
                : grantMode // ignore: cast_nullable_to_non_nullable
                      as String,
            name: null == name
                ? _value.name
                : name // ignore: cast_nullable_to_non_nullable
                      as String,
            description: null == description
                ? _value.description
                : description // ignore: cast_nullable_to_non_nullable
                      as String,
            iconType: null == iconType
                ? _value.iconType
                : iconType // ignore: cast_nullable_to_non_nullable
                      as String,
            iconKey: null == iconKey
                ? _value.iconKey
                : iconKey // ignore: cast_nullable_to_non_nullable
                      as String,
            iconUrl: null == iconUrl
                ? _value.iconUrl
                : iconUrl // ignore: cast_nullable_to_non_nullable
                      as String,
            color: null == color
                ? _value.color
                : color // ignore: cast_nullable_to_non_nullable
                      as String,
            level: null == level
                ? _value.level
                : level // ignore: cast_nullable_to_non_nullable
                      as String,
            isEnabled: null == isEnabled
                ? _value.isEnabled
                : isEnabled // ignore: cast_nullable_to_non_nullable
                      as bool,
            isWearable: null == isWearable
                ? _value.isWearable
                : isWearable // ignore: cast_nullable_to_non_nullable
                      as bool,
            sortOrder: null == sortOrder
                ? _value.sortOrder
                : sortOrder // ignore: cast_nullable_to_non_nullable
                      as int,
            source: null == source
                ? _value.source
                : source // ignore: cast_nullable_to_non_nullable
                      as String,
            reason: null == reason
                ? _value.reason
                : reason // ignore: cast_nullable_to_non_nullable
                      as String,
            grantedAt: null == grantedAt
                ? _value.grantedAt
                : grantedAt // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$UserBadgePayloadImplCopyWith<$Res>
    implements $UserBadgePayloadCopyWith<$Res> {
  factory _$$UserBadgePayloadImplCopyWith(
    _$UserBadgePayloadImpl value,
    $Res Function(_$UserBadgePayloadImpl) then,
  ) = __$$UserBadgePayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    String code,
    String type,
    String grantMode,
    String name,
    String description,
    String iconType,
    String iconKey,
    String iconUrl,
    String color,
    String level,
    bool isEnabled,
    bool isWearable,
    int sortOrder,
    String source,
    String reason,
    String grantedAt,
  });
}

/// @nodoc
class __$$UserBadgePayloadImplCopyWithImpl<$Res>
    extends _$UserBadgePayloadCopyWithImpl<$Res, _$UserBadgePayloadImpl>
    implements _$$UserBadgePayloadImplCopyWith<$Res> {
  __$$UserBadgePayloadImplCopyWithImpl(
    _$UserBadgePayloadImpl _value,
    $Res Function(_$UserBadgePayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of UserBadgePayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? code = null,
    Object? type = null,
    Object? grantMode = null,
    Object? name = null,
    Object? description = null,
    Object? iconType = null,
    Object? iconKey = null,
    Object? iconUrl = null,
    Object? color = null,
    Object? level = null,
    Object? isEnabled = null,
    Object? isWearable = null,
    Object? sortOrder = null,
    Object? source = null,
    Object? reason = null,
    Object? grantedAt = null,
  }) {
    return _then(
      _$UserBadgePayloadImpl(
        code: null == code
            ? _value.code
            : code // ignore: cast_nullable_to_non_nullable
                  as String,
        type: null == type
            ? _value.type
            : type // ignore: cast_nullable_to_non_nullable
                  as String,
        grantMode: null == grantMode
            ? _value.grantMode
            : grantMode // ignore: cast_nullable_to_non_nullable
                  as String,
        name: null == name
            ? _value.name
            : name // ignore: cast_nullable_to_non_nullable
                  as String,
        description: null == description
            ? _value.description
            : description // ignore: cast_nullable_to_non_nullable
                  as String,
        iconType: null == iconType
            ? _value.iconType
            : iconType // ignore: cast_nullable_to_non_nullable
                  as String,
        iconKey: null == iconKey
            ? _value.iconKey
            : iconKey // ignore: cast_nullable_to_non_nullable
                  as String,
        iconUrl: null == iconUrl
            ? _value.iconUrl
            : iconUrl // ignore: cast_nullable_to_non_nullable
                  as String,
        color: null == color
            ? _value.color
            : color // ignore: cast_nullable_to_non_nullable
                  as String,
        level: null == level
            ? _value.level
            : level // ignore: cast_nullable_to_non_nullable
                  as String,
        isEnabled: null == isEnabled
            ? _value.isEnabled
            : isEnabled // ignore: cast_nullable_to_non_nullable
                  as bool,
        isWearable: null == isWearable
            ? _value.isWearable
            : isWearable // ignore: cast_nullable_to_non_nullable
                  as bool,
        sortOrder: null == sortOrder
            ? _value.sortOrder
            : sortOrder // ignore: cast_nullable_to_non_nullable
                  as int,
        source: null == source
            ? _value.source
            : source // ignore: cast_nullable_to_non_nullable
                  as String,
        reason: null == reason
            ? _value.reason
            : reason // ignore: cast_nullable_to_non_nullable
                  as String,
        grantedAt: null == grantedAt
            ? _value.grantedAt
            : grantedAt // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$UserBadgePayloadImpl implements _UserBadgePayload {
  const _$UserBadgePayloadImpl({
    required this.code,
    required this.type,
    required this.grantMode,
    required this.name,
    required this.description,
    required this.iconType,
    required this.iconKey,
    required this.iconUrl,
    required this.color,
    required this.level,
    required this.isEnabled,
    required this.isWearable,
    required this.sortOrder,
    required this.source,
    required this.reason,
    required this.grantedAt,
  });

  factory _$UserBadgePayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$UserBadgePayloadImplFromJson(json);

  @override
  final String code;
  @override
  final String type;
  @override
  final String grantMode;
  @override
  final String name;
  @override
  final String description;
  @override
  final String iconType;
  @override
  final String iconKey;
  @override
  final String iconUrl;
  @override
  final String color;
  @override
  final String level;
  @override
  final bool isEnabled;
  @override
  final bool isWearable;
  @override
  final int sortOrder;
  @override
  final String source;
  @override
  final String reason;
  @override
  final String grantedAt;

  @override
  String toString() {
    return 'UserBadgePayload(code: $code, type: $type, grantMode: $grantMode, name: $name, description: $description, iconType: $iconType, iconKey: $iconKey, iconUrl: $iconUrl, color: $color, level: $level, isEnabled: $isEnabled, isWearable: $isWearable, sortOrder: $sortOrder, source: $source, reason: $reason, grantedAt: $grantedAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$UserBadgePayloadImpl &&
            (identical(other.code, code) || other.code == code) &&
            (identical(other.type, type) || other.type == type) &&
            (identical(other.grantMode, grantMode) ||
                other.grantMode == grantMode) &&
            (identical(other.name, name) || other.name == name) &&
            (identical(other.description, description) ||
                other.description == description) &&
            (identical(other.iconType, iconType) ||
                other.iconType == iconType) &&
            (identical(other.iconKey, iconKey) || other.iconKey == iconKey) &&
            (identical(other.iconUrl, iconUrl) || other.iconUrl == iconUrl) &&
            (identical(other.color, color) || other.color == color) &&
            (identical(other.level, level) || other.level == level) &&
            (identical(other.isEnabled, isEnabled) ||
                other.isEnabled == isEnabled) &&
            (identical(other.isWearable, isWearable) ||
                other.isWearable == isWearable) &&
            (identical(other.sortOrder, sortOrder) ||
                other.sortOrder == sortOrder) &&
            (identical(other.source, source) || other.source == source) &&
            (identical(other.reason, reason) || other.reason == reason) &&
            (identical(other.grantedAt, grantedAt) ||
                other.grantedAt == grantedAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    code,
    type,
    grantMode,
    name,
    description,
    iconType,
    iconKey,
    iconUrl,
    color,
    level,
    isEnabled,
    isWearable,
    sortOrder,
    source,
    reason,
    grantedAt,
  );

  /// Create a copy of UserBadgePayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$UserBadgePayloadImplCopyWith<_$UserBadgePayloadImpl> get copyWith =>
      __$$UserBadgePayloadImplCopyWithImpl<_$UserBadgePayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$UserBadgePayloadImplToJson(this);
  }
}

abstract class _UserBadgePayload implements UserBadgePayload {
  const factory _UserBadgePayload({
    required final String code,
    required final String type,
    required final String grantMode,
    required final String name,
    required final String description,
    required final String iconType,
    required final String iconKey,
    required final String iconUrl,
    required final String color,
    required final String level,
    required final bool isEnabled,
    required final bool isWearable,
    required final int sortOrder,
    required final String source,
    required final String reason,
    required final String grantedAt,
  }) = _$UserBadgePayloadImpl;

  factory _UserBadgePayload.fromJson(Map<String, dynamic> json) =
      _$UserBadgePayloadImpl.fromJson;

  @override
  String get code;
  @override
  String get type;
  @override
  String get grantMode;
  @override
  String get name;
  @override
  String get description;
  @override
  String get iconType;
  @override
  String get iconKey;
  @override
  String get iconUrl;
  @override
  String get color;
  @override
  String get level;
  @override
  bool get isEnabled;
  @override
  bool get isWearable;
  @override
  int get sortOrder;
  @override
  String get source;
  @override
  String get reason;
  @override
  String get grantedAt;

  /// Create a copy of UserBadgePayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$UserBadgePayloadImplCopyWith<_$UserBadgePayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

CategoryBriefPayload _$CategoryBriefPayloadFromJson(Map<String, dynamic> json) {
  return _CategoryBriefPayload.fromJson(json);
}

/// @nodoc
mixin _$CategoryBriefPayload {
  int get id => throw _privateConstructorUsedError;
  String get name => throw _privateConstructorUsedError;
  String get url => throw _privateConstructorUsedError;
  String get color => throw _privateConstructorUsedError;

  /// Serializes this CategoryBriefPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of CategoryBriefPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $CategoryBriefPayloadCopyWith<CategoryBriefPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $CategoryBriefPayloadCopyWith<$Res> {
  factory $CategoryBriefPayloadCopyWith(
    CategoryBriefPayload value,
    $Res Function(CategoryBriefPayload) then,
  ) = _$CategoryBriefPayloadCopyWithImpl<$Res, CategoryBriefPayload>;
  @useResult
  $Res call({int id, String name, String url, String color});
}

/// @nodoc
class _$CategoryBriefPayloadCopyWithImpl<
  $Res,
  $Val extends CategoryBriefPayload
>
    implements $CategoryBriefPayloadCopyWith<$Res> {
  _$CategoryBriefPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of CategoryBriefPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? name = null,
    Object? url = null,
    Object? color = null,
  }) {
    return _then(
      _value.copyWith(
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            name: null == name
                ? _value.name
                : name // ignore: cast_nullable_to_non_nullable
                      as String,
            url: null == url
                ? _value.url
                : url // ignore: cast_nullable_to_non_nullable
                      as String,
            color: null == color
                ? _value.color
                : color // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$CategoryBriefPayloadImplCopyWith<$Res>
    implements $CategoryBriefPayloadCopyWith<$Res> {
  factory _$$CategoryBriefPayloadImplCopyWith(
    _$CategoryBriefPayloadImpl value,
    $Res Function(_$CategoryBriefPayloadImpl) then,
  ) = __$$CategoryBriefPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({int id, String name, String url, String color});
}

/// @nodoc
class __$$CategoryBriefPayloadImplCopyWithImpl<$Res>
    extends _$CategoryBriefPayloadCopyWithImpl<$Res, _$CategoryBriefPayloadImpl>
    implements _$$CategoryBriefPayloadImplCopyWith<$Res> {
  __$$CategoryBriefPayloadImplCopyWithImpl(
    _$CategoryBriefPayloadImpl _value,
    $Res Function(_$CategoryBriefPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of CategoryBriefPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? name = null,
    Object? url = null,
    Object? color = null,
  }) {
    return _then(
      _$CategoryBriefPayloadImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        name: null == name
            ? _value.name
            : name // ignore: cast_nullable_to_non_nullable
                  as String,
        url: null == url
            ? _value.url
            : url // ignore: cast_nullable_to_non_nullable
                  as String,
        color: null == color
            ? _value.color
            : color // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$CategoryBriefPayloadImpl implements _CategoryBriefPayload {
  const _$CategoryBriefPayloadImpl({
    required this.id,
    required this.name,
    required this.url,
    required this.color,
  });

  factory _$CategoryBriefPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$CategoryBriefPayloadImplFromJson(json);

  @override
  final int id;
  @override
  final String name;
  @override
  final String url;
  @override
  final String color;

  @override
  String toString() {
    return 'CategoryBriefPayload(id: $id, name: $name, url: $url, color: $color)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$CategoryBriefPayloadImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.name, name) || other.name == name) &&
            (identical(other.url, url) || other.url == url) &&
            (identical(other.color, color) || other.color == color));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, id, name, url, color);

  /// Create a copy of CategoryBriefPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$CategoryBriefPayloadImplCopyWith<_$CategoryBriefPayloadImpl>
  get copyWith =>
      __$$CategoryBriefPayloadImplCopyWithImpl<_$CategoryBriefPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$CategoryBriefPayloadImplToJson(this);
  }
}

abstract class _CategoryBriefPayload implements CategoryBriefPayload {
  const factory _CategoryBriefPayload({
    required final int id,
    required final String name,
    required final String url,
    required final String color,
  }) = _$CategoryBriefPayloadImpl;

  factory _CategoryBriefPayload.fromJson(Map<String, dynamic> json) =
      _$CategoryBriefPayloadImpl.fromJson;

  @override
  int get id;
  @override
  String get name;
  @override
  String get url;
  @override
  String get color;

  /// Create a copy of CategoryBriefPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$CategoryBriefPayloadImplCopyWith<_$CategoryBriefPayloadImpl>
  get copyWith => throw _privateConstructorUsedError;
}

QuotedTopicPayload _$QuotedTopicPayloadFromJson(Map<String, dynamic> json) {
  return _QuotedTopicPayload.fromJson(json);
}

/// @nodoc
mixin _$QuotedTopicPayload {
  int get id => throw _privateConstructorUsedError;
  String? get title => throw _privateConstructorUsedError;
  String? get description => throw _privateConstructorUsedError;
  String? get url => throw _privateConstructorUsedError;
  UserBriefPayload? get author => throw _privateConstructorUsedError;
  List<String>? get images => throw _privateConstructorUsedError;
  String? get createdAt => throw _privateConstructorUsedError;
  int? get contentType => throw _privateConstructorUsedError;
  bool get solved => throw _privateConstructorUsedError;
  bool get unavailable => throw _privateConstructorUsedError;

  /// Serializes this QuotedTopicPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of QuotedTopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $QuotedTopicPayloadCopyWith<QuotedTopicPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $QuotedTopicPayloadCopyWith<$Res> {
  factory $QuotedTopicPayloadCopyWith(
    QuotedTopicPayload value,
    $Res Function(QuotedTopicPayload) then,
  ) = _$QuotedTopicPayloadCopyWithImpl<$Res, QuotedTopicPayload>;
  @useResult
  $Res call({
    int id,
    String? title,
    String? description,
    String? url,
    UserBriefPayload? author,
    List<String>? images,
    String? createdAt,
    int? contentType,
    bool solved,
    bool unavailable,
  });

  $UserBriefPayloadCopyWith<$Res>? get author;
}

/// @nodoc
class _$QuotedTopicPayloadCopyWithImpl<$Res, $Val extends QuotedTopicPayload>
    implements $QuotedTopicPayloadCopyWith<$Res> {
  _$QuotedTopicPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of QuotedTopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? title = freezed,
    Object? description = freezed,
    Object? url = freezed,
    Object? author = freezed,
    Object? images = freezed,
    Object? createdAt = freezed,
    Object? contentType = freezed,
    Object? solved = null,
    Object? unavailable = null,
  }) {
    return _then(
      _value.copyWith(
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            title: freezed == title
                ? _value.title
                : title // ignore: cast_nullable_to_non_nullable
                      as String?,
            description: freezed == description
                ? _value.description
                : description // ignore: cast_nullable_to_non_nullable
                      as String?,
            url: freezed == url
                ? _value.url
                : url // ignore: cast_nullable_to_non_nullable
                      as String?,
            author: freezed == author
                ? _value.author
                : author // ignore: cast_nullable_to_non_nullable
                      as UserBriefPayload?,
            images: freezed == images
                ? _value.images
                : images // ignore: cast_nullable_to_non_nullable
                      as List<String>?,
            createdAt: freezed == createdAt
                ? _value.createdAt
                : createdAt // ignore: cast_nullable_to_non_nullable
                      as String?,
            contentType: freezed == contentType
                ? _value.contentType
                : contentType // ignore: cast_nullable_to_non_nullable
                      as int?,
            solved: null == solved
                ? _value.solved
                : solved // ignore: cast_nullable_to_non_nullable
                      as bool,
            unavailable: null == unavailable
                ? _value.unavailable
                : unavailable // ignore: cast_nullable_to_non_nullable
                      as bool,
          )
          as $Val,
    );
  }

  /// Create a copy of QuotedTopicPayload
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
abstract class _$$QuotedTopicPayloadImplCopyWith<$Res>
    implements $QuotedTopicPayloadCopyWith<$Res> {
  factory _$$QuotedTopicPayloadImplCopyWith(
    _$QuotedTopicPayloadImpl value,
    $Res Function(_$QuotedTopicPayloadImpl) then,
  ) = __$$QuotedTopicPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    int id,
    String? title,
    String? description,
    String? url,
    UserBriefPayload? author,
    List<String>? images,
    String? createdAt,
    int? contentType,
    bool solved,
    bool unavailable,
  });

  @override
  $UserBriefPayloadCopyWith<$Res>? get author;
}

/// @nodoc
class __$$QuotedTopicPayloadImplCopyWithImpl<$Res>
    extends _$QuotedTopicPayloadCopyWithImpl<$Res, _$QuotedTopicPayloadImpl>
    implements _$$QuotedTopicPayloadImplCopyWith<$Res> {
  __$$QuotedTopicPayloadImplCopyWithImpl(
    _$QuotedTopicPayloadImpl _value,
    $Res Function(_$QuotedTopicPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of QuotedTopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? title = freezed,
    Object? description = freezed,
    Object? url = freezed,
    Object? author = freezed,
    Object? images = freezed,
    Object? createdAt = freezed,
    Object? contentType = freezed,
    Object? solved = null,
    Object? unavailable = null,
  }) {
    return _then(
      _$QuotedTopicPayloadImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        title: freezed == title
            ? _value.title
            : title // ignore: cast_nullable_to_non_nullable
                  as String?,
        description: freezed == description
            ? _value.description
            : description // ignore: cast_nullable_to_non_nullable
                  as String?,
        url: freezed == url
            ? _value.url
            : url // ignore: cast_nullable_to_non_nullable
                  as String?,
        author: freezed == author
            ? _value.author
            : author // ignore: cast_nullable_to_non_nullable
                  as UserBriefPayload?,
        images: freezed == images
            ? _value._images
            : images // ignore: cast_nullable_to_non_nullable
                  as List<String>?,
        createdAt: freezed == createdAt
            ? _value.createdAt
            : createdAt // ignore: cast_nullable_to_non_nullable
                  as String?,
        contentType: freezed == contentType
            ? _value.contentType
            : contentType // ignore: cast_nullable_to_non_nullable
                  as int?,
        solved: null == solved
            ? _value.solved
            : solved // ignore: cast_nullable_to_non_nullable
                  as bool,
        unavailable: null == unavailable
            ? _value.unavailable
            : unavailable // ignore: cast_nullable_to_non_nullable
                  as bool,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$QuotedTopicPayloadImpl implements _QuotedTopicPayload {
  const _$QuotedTopicPayloadImpl({
    required this.id,
    this.title,
    this.description,
    this.url,
    this.author,
    final List<String>? images,
    this.createdAt,
    this.contentType,
    this.solved = false,
    this.unavailable = false,
  }) : _images = images;

  factory _$QuotedTopicPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$QuotedTopicPayloadImplFromJson(json);

  @override
  final int id;
  @override
  final String? title;
  @override
  final String? description;
  @override
  final String? url;
  @override
  final UserBriefPayload? author;
  final List<String>? _images;
  @override
  List<String>? get images {
    final value = _images;
    if (value == null) return null;
    if (_images is EqualUnmodifiableListView) return _images;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  @override
  final String? createdAt;
  @override
  final int? contentType;
  @override
  @JsonKey()
  final bool solved;
  @override
  @JsonKey()
  final bool unavailable;

  @override
  String toString() {
    return 'QuotedTopicPayload(id: $id, title: $title, description: $description, url: $url, author: $author, images: $images, createdAt: $createdAt, contentType: $contentType, solved: $solved, unavailable: $unavailable)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$QuotedTopicPayloadImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.description, description) ||
                other.description == description) &&
            (identical(other.url, url) || other.url == url) &&
            (identical(other.author, author) || other.author == author) &&
            const DeepCollectionEquality().equals(other._images, _images) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt) &&
            (identical(other.contentType, contentType) ||
                other.contentType == contentType) &&
            (identical(other.solved, solved) || other.solved == solved) &&
            (identical(other.unavailable, unavailable) ||
                other.unavailable == unavailable));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    id,
    title,
    description,
    url,
    author,
    const DeepCollectionEquality().hash(_images),
    createdAt,
    contentType,
    solved,
    unavailable,
  );

  /// Create a copy of QuotedTopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$QuotedTopicPayloadImplCopyWith<_$QuotedTopicPayloadImpl> get copyWith =>
      __$$QuotedTopicPayloadImplCopyWithImpl<_$QuotedTopicPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$QuotedTopicPayloadImplToJson(this);
  }
}

abstract class _QuotedTopicPayload implements QuotedTopicPayload {
  const factory _QuotedTopicPayload({
    required final int id,
    final String? title,
    final String? description,
    final String? url,
    final UserBriefPayload? author,
    final List<String>? images,
    final String? createdAt,
    final int? contentType,
    final bool solved,
    final bool unavailable,
  }) = _$QuotedTopicPayloadImpl;

  factory _QuotedTopicPayload.fromJson(Map<String, dynamic> json) =
      _$QuotedTopicPayloadImpl.fromJson;

  @override
  int get id;
  @override
  String? get title;
  @override
  String? get description;
  @override
  String? get url;
  @override
  UserBriefPayload? get author;
  @override
  List<String>? get images;
  @override
  String? get createdAt;
  @override
  int? get contentType;
  @override
  bool get solved;
  @override
  bool get unavailable;

  /// Create a copy of QuotedTopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$QuotedTopicPayloadImplCopyWith<_$QuotedTopicPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

TopicPayload _$TopicPayloadFromJson(Map<String, dynamic> json) {
  return _TopicPayload.fromJson(json);
}

/// @nodoc
mixin _$TopicPayload {
  String? get feedTrace => throw _privateConstructorUsedError;
  int? get feedPosition => throw _privateConstructorUsedError;
  String? get feedReason => throw _privateConstructorUsedError;
  int get id => throw _privateConstructorUsedError;
  String get title => throw _privateConstructorUsedError;
  String get description => throw _privateConstructorUsedError;
  int get contentType => throw _privateConstructorUsedError;
  bool get solved => throw _privateConstructorUsedError;
  String? get firstImageUrl => throw _privateConstructorUsedError;
  List<String>? get images => throw _privateConstructorUsedError;
  List<TopicImageMetadataPayload>? get imageMetadata =>
      throw _privateConstructorUsedError;
  String get url => throw _privateConstructorUsedError;
  UserBriefPayload get author => throw _privateConstructorUsedError;
  List<UserBriefPayload> get participants => throw _privateConstructorUsedError;
  List<CategoryBriefPayload> get categories =>
      throw _privateConstructorUsedError;
  int get replyCount => throw _privateConstructorUsedError;
  int get viewCount => throw _privateConstructorUsedError;
  int get likeCount => throw _privateConstructorUsedError;
  int get repostCount => throw _privateConstructorUsedError;
  int get pinWeight => throw _privateConstructorUsedError;
  int get processStatus => throw _privateConstructorUsedError;
  String get activityText => throw _privateConstructorUsedError;
  String get lastUpdateTime => throw _privateConstructorUsedError;
  bool? get unseen =>
      throw _privateConstructorUsedError; // Absent when the server cannot provide authenticated interaction state.
  bool? get liked => throw _privateConstructorUsedError;
  bool? get bookmarked => throw _privateConstructorUsedError;
  bool? get reposted => throw _privateConstructorUsedError;
  QuotedTopicPayload? get quotedTopic => throw _privateConstructorUsedError;

  /// Serializes this TopicPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of TopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $TopicPayloadCopyWith<TopicPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $TopicPayloadCopyWith<$Res> {
  factory $TopicPayloadCopyWith(
    TopicPayload value,
    $Res Function(TopicPayload) then,
  ) = _$TopicPayloadCopyWithImpl<$Res, TopicPayload>;
  @useResult
  $Res call({
    String? feedTrace,
    int? feedPosition,
    String? feedReason,
    int id,
    String title,
    String description,
    int contentType,
    bool solved,
    String? firstImageUrl,
    List<String>? images,
    List<TopicImageMetadataPayload>? imageMetadata,
    String url,
    UserBriefPayload author,
    List<UserBriefPayload> participants,
    List<CategoryBriefPayload> categories,
    int replyCount,
    int viewCount,
    int likeCount,
    int repostCount,
    int pinWeight,
    int processStatus,
    String activityText,
    String lastUpdateTime,
    bool? unseen,
    bool? liked,
    bool? bookmarked,
    bool? reposted,
    QuotedTopicPayload? quotedTopic,
  });

  $UserBriefPayloadCopyWith<$Res> get author;
  $QuotedTopicPayloadCopyWith<$Res>? get quotedTopic;
}

/// @nodoc
class _$TopicPayloadCopyWithImpl<$Res, $Val extends TopicPayload>
    implements $TopicPayloadCopyWith<$Res> {
  _$TopicPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of TopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? feedTrace = freezed,
    Object? feedPosition = freezed,
    Object? feedReason = freezed,
    Object? id = null,
    Object? title = null,
    Object? description = null,
    Object? contentType = null,
    Object? solved = null,
    Object? firstImageUrl = freezed,
    Object? images = freezed,
    Object? imageMetadata = freezed,
    Object? url = null,
    Object? author = null,
    Object? participants = null,
    Object? categories = null,
    Object? replyCount = null,
    Object? viewCount = null,
    Object? likeCount = null,
    Object? repostCount = null,
    Object? pinWeight = null,
    Object? processStatus = null,
    Object? activityText = null,
    Object? lastUpdateTime = null,
    Object? unseen = freezed,
    Object? liked = freezed,
    Object? bookmarked = freezed,
    Object? reposted = freezed,
    Object? quotedTopic = freezed,
  }) {
    return _then(
      _value.copyWith(
            feedTrace: freezed == feedTrace
                ? _value.feedTrace
                : feedTrace // ignore: cast_nullable_to_non_nullable
                      as String?,
            feedPosition: freezed == feedPosition
                ? _value.feedPosition
                : feedPosition // ignore: cast_nullable_to_non_nullable
                      as int?,
            feedReason: freezed == feedReason
                ? _value.feedReason
                : feedReason // ignore: cast_nullable_to_non_nullable
                      as String?,
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            title: null == title
                ? _value.title
                : title // ignore: cast_nullable_to_non_nullable
                      as String,
            description: null == description
                ? _value.description
                : description // ignore: cast_nullable_to_non_nullable
                      as String,
            contentType: null == contentType
                ? _value.contentType
                : contentType // ignore: cast_nullable_to_non_nullable
                      as int,
            solved: null == solved
                ? _value.solved
                : solved // ignore: cast_nullable_to_non_nullable
                      as bool,
            firstImageUrl: freezed == firstImageUrl
                ? _value.firstImageUrl
                : firstImageUrl // ignore: cast_nullable_to_non_nullable
                      as String?,
            images: freezed == images
                ? _value.images
                : images // ignore: cast_nullable_to_non_nullable
                      as List<String>?,
            imageMetadata: freezed == imageMetadata
                ? _value.imageMetadata
                : imageMetadata // ignore: cast_nullable_to_non_nullable
                      as List<TopicImageMetadataPayload>?,
            url: null == url
                ? _value.url
                : url // ignore: cast_nullable_to_non_nullable
                      as String,
            author: null == author
                ? _value.author
                : author // ignore: cast_nullable_to_non_nullable
                      as UserBriefPayload,
            participants: null == participants
                ? _value.participants
                : participants // ignore: cast_nullable_to_non_nullable
                      as List<UserBriefPayload>,
            categories: null == categories
                ? _value.categories
                : categories // ignore: cast_nullable_to_non_nullable
                      as List<CategoryBriefPayload>,
            replyCount: null == replyCount
                ? _value.replyCount
                : replyCount // ignore: cast_nullable_to_non_nullable
                      as int,
            viewCount: null == viewCount
                ? _value.viewCount
                : viewCount // ignore: cast_nullable_to_non_nullable
                      as int,
            likeCount: null == likeCount
                ? _value.likeCount
                : likeCount // ignore: cast_nullable_to_non_nullable
                      as int,
            repostCount: null == repostCount
                ? _value.repostCount
                : repostCount // ignore: cast_nullable_to_non_nullable
                      as int,
            pinWeight: null == pinWeight
                ? _value.pinWeight
                : pinWeight // ignore: cast_nullable_to_non_nullable
                      as int,
            processStatus: null == processStatus
                ? _value.processStatus
                : processStatus // ignore: cast_nullable_to_non_nullable
                      as int,
            activityText: null == activityText
                ? _value.activityText
                : activityText // ignore: cast_nullable_to_non_nullable
                      as String,
            lastUpdateTime: null == lastUpdateTime
                ? _value.lastUpdateTime
                : lastUpdateTime // ignore: cast_nullable_to_non_nullable
                      as String,
            unseen: freezed == unseen
                ? _value.unseen
                : unseen // ignore: cast_nullable_to_non_nullable
                      as bool?,
            liked: freezed == liked
                ? _value.liked
                : liked // ignore: cast_nullable_to_non_nullable
                      as bool?,
            bookmarked: freezed == bookmarked
                ? _value.bookmarked
                : bookmarked // ignore: cast_nullable_to_non_nullable
                      as bool?,
            reposted: freezed == reposted
                ? _value.reposted
                : reposted // ignore: cast_nullable_to_non_nullable
                      as bool?,
            quotedTopic: freezed == quotedTopic
                ? _value.quotedTopic
                : quotedTopic // ignore: cast_nullable_to_non_nullable
                      as QuotedTopicPayload?,
          )
          as $Val,
    );
  }

  /// Create a copy of TopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserBriefPayloadCopyWith<$Res> get author {
    return $UserBriefPayloadCopyWith<$Res>(_value.author, (value) {
      return _then(_value.copyWith(author: value) as $Val);
    });
  }

  /// Create a copy of TopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $QuotedTopicPayloadCopyWith<$Res>? get quotedTopic {
    if (_value.quotedTopic == null) {
      return null;
    }

    return $QuotedTopicPayloadCopyWith<$Res>(_value.quotedTopic!, (value) {
      return _then(_value.copyWith(quotedTopic: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$TopicPayloadImplCopyWith<$Res>
    implements $TopicPayloadCopyWith<$Res> {
  factory _$$TopicPayloadImplCopyWith(
    _$TopicPayloadImpl value,
    $Res Function(_$TopicPayloadImpl) then,
  ) = __$$TopicPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    String? feedTrace,
    int? feedPosition,
    String? feedReason,
    int id,
    String title,
    String description,
    int contentType,
    bool solved,
    String? firstImageUrl,
    List<String>? images,
    List<TopicImageMetadataPayload>? imageMetadata,
    String url,
    UserBriefPayload author,
    List<UserBriefPayload> participants,
    List<CategoryBriefPayload> categories,
    int replyCount,
    int viewCount,
    int likeCount,
    int repostCount,
    int pinWeight,
    int processStatus,
    String activityText,
    String lastUpdateTime,
    bool? unseen,
    bool? liked,
    bool? bookmarked,
    bool? reposted,
    QuotedTopicPayload? quotedTopic,
  });

  @override
  $UserBriefPayloadCopyWith<$Res> get author;
  @override
  $QuotedTopicPayloadCopyWith<$Res>? get quotedTopic;
}

/// @nodoc
class __$$TopicPayloadImplCopyWithImpl<$Res>
    extends _$TopicPayloadCopyWithImpl<$Res, _$TopicPayloadImpl>
    implements _$$TopicPayloadImplCopyWith<$Res> {
  __$$TopicPayloadImplCopyWithImpl(
    _$TopicPayloadImpl _value,
    $Res Function(_$TopicPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of TopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? feedTrace = freezed,
    Object? feedPosition = freezed,
    Object? feedReason = freezed,
    Object? id = null,
    Object? title = null,
    Object? description = null,
    Object? contentType = null,
    Object? solved = null,
    Object? firstImageUrl = freezed,
    Object? images = freezed,
    Object? imageMetadata = freezed,
    Object? url = null,
    Object? author = null,
    Object? participants = null,
    Object? categories = null,
    Object? replyCount = null,
    Object? viewCount = null,
    Object? likeCount = null,
    Object? repostCount = null,
    Object? pinWeight = null,
    Object? processStatus = null,
    Object? activityText = null,
    Object? lastUpdateTime = null,
    Object? unseen = freezed,
    Object? liked = freezed,
    Object? bookmarked = freezed,
    Object? reposted = freezed,
    Object? quotedTopic = freezed,
  }) {
    return _then(
      _$TopicPayloadImpl(
        feedTrace: freezed == feedTrace
            ? _value.feedTrace
            : feedTrace // ignore: cast_nullable_to_non_nullable
                  as String?,
        feedPosition: freezed == feedPosition
            ? _value.feedPosition
            : feedPosition // ignore: cast_nullable_to_non_nullable
                  as int?,
        feedReason: freezed == feedReason
            ? _value.feedReason
            : feedReason // ignore: cast_nullable_to_non_nullable
                  as String?,
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        title: null == title
            ? _value.title
            : title // ignore: cast_nullable_to_non_nullable
                  as String,
        description: null == description
            ? _value.description
            : description // ignore: cast_nullable_to_non_nullable
                  as String,
        contentType: null == contentType
            ? _value.contentType
            : contentType // ignore: cast_nullable_to_non_nullable
                  as int,
        solved: null == solved
            ? _value.solved
            : solved // ignore: cast_nullable_to_non_nullable
                  as bool,
        firstImageUrl: freezed == firstImageUrl
            ? _value.firstImageUrl
            : firstImageUrl // ignore: cast_nullable_to_non_nullable
                  as String?,
        images: freezed == images
            ? _value._images
            : images // ignore: cast_nullable_to_non_nullable
                  as List<String>?,
        imageMetadata: freezed == imageMetadata
            ? _value._imageMetadata
            : imageMetadata // ignore: cast_nullable_to_non_nullable
                  as List<TopicImageMetadataPayload>?,
        url: null == url
            ? _value.url
            : url // ignore: cast_nullable_to_non_nullable
                  as String,
        author: null == author
            ? _value.author
            : author // ignore: cast_nullable_to_non_nullable
                  as UserBriefPayload,
        participants: null == participants
            ? _value._participants
            : participants // ignore: cast_nullable_to_non_nullable
                  as List<UserBriefPayload>,
        categories: null == categories
            ? _value._categories
            : categories // ignore: cast_nullable_to_non_nullable
                  as List<CategoryBriefPayload>,
        replyCount: null == replyCount
            ? _value.replyCount
            : replyCount // ignore: cast_nullable_to_non_nullable
                  as int,
        viewCount: null == viewCount
            ? _value.viewCount
            : viewCount // ignore: cast_nullable_to_non_nullable
                  as int,
        likeCount: null == likeCount
            ? _value.likeCount
            : likeCount // ignore: cast_nullable_to_non_nullable
                  as int,
        repostCount: null == repostCount
            ? _value.repostCount
            : repostCount // ignore: cast_nullable_to_non_nullable
                  as int,
        pinWeight: null == pinWeight
            ? _value.pinWeight
            : pinWeight // ignore: cast_nullable_to_non_nullable
                  as int,
        processStatus: null == processStatus
            ? _value.processStatus
            : processStatus // ignore: cast_nullable_to_non_nullable
                  as int,
        activityText: null == activityText
            ? _value.activityText
            : activityText // ignore: cast_nullable_to_non_nullable
                  as String,
        lastUpdateTime: null == lastUpdateTime
            ? _value.lastUpdateTime
            : lastUpdateTime // ignore: cast_nullable_to_non_nullable
                  as String,
        unseen: freezed == unseen
            ? _value.unseen
            : unseen // ignore: cast_nullable_to_non_nullable
                  as bool?,
        liked: freezed == liked
            ? _value.liked
            : liked // ignore: cast_nullable_to_non_nullable
                  as bool?,
        bookmarked: freezed == bookmarked
            ? _value.bookmarked
            : bookmarked // ignore: cast_nullable_to_non_nullable
                  as bool?,
        reposted: freezed == reposted
            ? _value.reposted
            : reposted // ignore: cast_nullable_to_non_nullable
                  as bool?,
        quotedTopic: freezed == quotedTopic
            ? _value.quotedTopic
            : quotedTopic // ignore: cast_nullable_to_non_nullable
                  as QuotedTopicPayload?,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$TopicPayloadImpl implements _TopicPayload {
  const _$TopicPayloadImpl({
    this.feedTrace,
    this.feedPosition,
    this.feedReason,
    required this.id,
    required this.title,
    required this.description,
    this.contentType = 3,
    this.solved = false,
    this.firstImageUrl,
    final List<String>? images,
    final List<TopicImageMetadataPayload>? imageMetadata,
    required this.url,
    required this.author,
    required final List<UserBriefPayload> participants,
    required final List<CategoryBriefPayload> categories,
    required this.replyCount,
    required this.viewCount,
    this.likeCount = 0,
    this.repostCount = 0,
    required this.pinWeight,
    required this.processStatus,
    required this.activityText,
    required this.lastUpdateTime,
    this.unseen,
    this.liked,
    this.bookmarked,
    this.reposted,
    this.quotedTopic,
  }) : _images = images,
       _imageMetadata = imageMetadata,
       _participants = participants,
       _categories = categories;

  factory _$TopicPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$TopicPayloadImplFromJson(json);

  @override
  final String? feedTrace;
  @override
  final int? feedPosition;
  @override
  final String? feedReason;
  @override
  final int id;
  @override
  final String title;
  @override
  final String description;
  @override
  @JsonKey()
  final int contentType;
  @override
  @JsonKey()
  final bool solved;
  @override
  final String? firstImageUrl;
  final List<String>? _images;
  @override
  List<String>? get images {
    final value = _images;
    if (value == null) return null;
    if (_images is EqualUnmodifiableListView) return _images;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  final List<TopicImageMetadataPayload>? _imageMetadata;
  @override
  List<TopicImageMetadataPayload>? get imageMetadata {
    final value = _imageMetadata;
    if (value == null) return null;
    if (_imageMetadata is EqualUnmodifiableListView) return _imageMetadata;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  @override
  final String url;
  @override
  final UserBriefPayload author;
  final List<UserBriefPayload> _participants;
  @override
  List<UserBriefPayload> get participants {
    if (_participants is EqualUnmodifiableListView) return _participants;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_participants);
  }

  final List<CategoryBriefPayload> _categories;
  @override
  List<CategoryBriefPayload> get categories {
    if (_categories is EqualUnmodifiableListView) return _categories;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_categories);
  }

  @override
  final int replyCount;
  @override
  final int viewCount;
  @override
  @JsonKey()
  final int likeCount;
  @override
  @JsonKey()
  final int repostCount;
  @override
  final int pinWeight;
  @override
  final int processStatus;
  @override
  final String activityText;
  @override
  final String lastUpdateTime;
  @override
  final bool? unseen;
  // Absent when the server cannot provide authenticated interaction state.
  @override
  final bool? liked;
  @override
  final bool? bookmarked;
  @override
  final bool? reposted;
  @override
  final QuotedTopicPayload? quotedTopic;

  @override
  String toString() {
    return 'TopicPayload(feedTrace: $feedTrace, feedPosition: $feedPosition, feedReason: $feedReason, id: $id, title: $title, description: $description, contentType: $contentType, solved: $solved, firstImageUrl: $firstImageUrl, images: $images, imageMetadata: $imageMetadata, url: $url, author: $author, participants: $participants, categories: $categories, replyCount: $replyCount, viewCount: $viewCount, likeCount: $likeCount, repostCount: $repostCount, pinWeight: $pinWeight, processStatus: $processStatus, activityText: $activityText, lastUpdateTime: $lastUpdateTime, unseen: $unseen, liked: $liked, bookmarked: $bookmarked, reposted: $reposted, quotedTopic: $quotedTopic)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$TopicPayloadImpl &&
            (identical(other.feedTrace, feedTrace) ||
                other.feedTrace == feedTrace) &&
            (identical(other.feedPosition, feedPosition) ||
                other.feedPosition == feedPosition) &&
            (identical(other.feedReason, feedReason) ||
                other.feedReason == feedReason) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.description, description) ||
                other.description == description) &&
            (identical(other.contentType, contentType) ||
                other.contentType == contentType) &&
            (identical(other.solved, solved) || other.solved == solved) &&
            (identical(other.firstImageUrl, firstImageUrl) ||
                other.firstImageUrl == firstImageUrl) &&
            const DeepCollectionEquality().equals(other._images, _images) &&
            const DeepCollectionEquality().equals(
              other._imageMetadata,
              _imageMetadata,
            ) &&
            (identical(other.url, url) || other.url == url) &&
            (identical(other.author, author) || other.author == author) &&
            const DeepCollectionEquality().equals(
              other._participants,
              _participants,
            ) &&
            const DeepCollectionEquality().equals(
              other._categories,
              _categories,
            ) &&
            (identical(other.replyCount, replyCount) ||
                other.replyCount == replyCount) &&
            (identical(other.viewCount, viewCount) ||
                other.viewCount == viewCount) &&
            (identical(other.likeCount, likeCount) ||
                other.likeCount == likeCount) &&
            (identical(other.repostCount, repostCount) ||
                other.repostCount == repostCount) &&
            (identical(other.pinWeight, pinWeight) ||
                other.pinWeight == pinWeight) &&
            (identical(other.processStatus, processStatus) ||
                other.processStatus == processStatus) &&
            (identical(other.activityText, activityText) ||
                other.activityText == activityText) &&
            (identical(other.lastUpdateTime, lastUpdateTime) ||
                other.lastUpdateTime == lastUpdateTime) &&
            (identical(other.unseen, unseen) || other.unseen == unseen) &&
            (identical(other.liked, liked) || other.liked == liked) &&
            (identical(other.bookmarked, bookmarked) ||
                other.bookmarked == bookmarked) &&
            (identical(other.reposted, reposted) ||
                other.reposted == reposted) &&
            (identical(other.quotedTopic, quotedTopic) ||
                other.quotedTopic == quotedTopic));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hashAll([
    runtimeType,
    feedTrace,
    feedPosition,
    feedReason,
    id,
    title,
    description,
    contentType,
    solved,
    firstImageUrl,
    const DeepCollectionEquality().hash(_images),
    const DeepCollectionEquality().hash(_imageMetadata),
    url,
    author,
    const DeepCollectionEquality().hash(_participants),
    const DeepCollectionEquality().hash(_categories),
    replyCount,
    viewCount,
    likeCount,
    repostCount,
    pinWeight,
    processStatus,
    activityText,
    lastUpdateTime,
    unseen,
    liked,
    bookmarked,
    reposted,
    quotedTopic,
  ]);

  /// Create a copy of TopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$TopicPayloadImplCopyWith<_$TopicPayloadImpl> get copyWith =>
      __$$TopicPayloadImplCopyWithImpl<_$TopicPayloadImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$TopicPayloadImplToJson(this);
  }
}

abstract class _TopicPayload implements TopicPayload {
  const factory _TopicPayload({
    final String? feedTrace,
    final int? feedPosition,
    final String? feedReason,
    required final int id,
    required final String title,
    required final String description,
    final int contentType,
    final bool solved,
    final String? firstImageUrl,
    final List<String>? images,
    final List<TopicImageMetadataPayload>? imageMetadata,
    required final String url,
    required final UserBriefPayload author,
    required final List<UserBriefPayload> participants,
    required final List<CategoryBriefPayload> categories,
    required final int replyCount,
    required final int viewCount,
    final int likeCount,
    final int repostCount,
    required final int pinWeight,
    required final int processStatus,
    required final String activityText,
    required final String lastUpdateTime,
    final bool? unseen,
    final bool? liked,
    final bool? bookmarked,
    final bool? reposted,
    final QuotedTopicPayload? quotedTopic,
  }) = _$TopicPayloadImpl;

  factory _TopicPayload.fromJson(Map<String, dynamic> json) =
      _$TopicPayloadImpl.fromJson;

  @override
  String? get feedTrace;
  @override
  int? get feedPosition;
  @override
  String? get feedReason;
  @override
  int get id;
  @override
  String get title;
  @override
  String get description;
  @override
  int get contentType;
  @override
  bool get solved;
  @override
  String? get firstImageUrl;
  @override
  List<String>? get images;
  @override
  List<TopicImageMetadataPayload>? get imageMetadata;
  @override
  String get url;
  @override
  UserBriefPayload get author;
  @override
  List<UserBriefPayload> get participants;
  @override
  List<CategoryBriefPayload> get categories;
  @override
  int get replyCount;
  @override
  int get viewCount;
  @override
  int get likeCount;
  @override
  int get repostCount;
  @override
  int get pinWeight;
  @override
  int get processStatus;
  @override
  String get activityText;
  @override
  String get lastUpdateTime;
  @override
  bool? get unseen; // Absent when the server cannot provide authenticated interaction state.
  @override
  bool? get liked;
  @override
  bool? get bookmarked;
  @override
  bool? get reposted;
  @override
  QuotedTopicPayload? get quotedTopic;

  /// Create a copy of TopicPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$TopicPayloadImplCopyWith<_$TopicPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

TopicDetailPayload _$TopicDetailPayloadFromJson(Map<String, dynamic> json) {
  return _TopicDetailPayload.fromJson(json);
}

/// @nodoc
mixin _$TopicDetailPayload {
  bool get agentRepliesDisabled => throw _privateConstructorUsedError;
  int get id => throw _privateConstructorUsedError;
  String get title => throw _privateConstructorUsedError;
  String get description => throw _privateConstructorUsedError;
  int get contentType => throw _privateConstructorUsedError;
  bool get solved => throw _privateConstructorUsedError;
  String? get firstImageUrl => throw _privateConstructorUsedError;
  List<String>? get images => throw _privateConstructorUsedError;
  String get url => throw _privateConstructorUsedError;
  int get topicStatus => throw _privateConstructorUsedError;
  int get processStatus => throw _privateConstructorUsedError;
  bool get authorDeleted => throw _privateConstructorUsedError;
  bool get moderatorRemoved => throw _privateConstructorUsedError;
  UserBriefPayload get author => throw _privateConstructorUsedError;
  List<UserBriefPayload> get participants => throw _privateConstructorUsedError;
  List<CategoryBriefPayload> get categories =>
      throw _privateConstructorUsedError;
  int get replyCount => throw _privateConstructorUsedError;
  int get maxPostNo => throw _privateConstructorUsedError;
  int get viewCount => throw _privateConstructorUsedError;
  int get likeCount => throw _privateConstructorUsedError;
  int get repostCount => throw _privateConstructorUsedError;
  bool get isLiked => throw _privateConstructorUsedError;
  bool get isBookmarked => throw _privateConstructorUsedError;
  bool get isWatched => throw _privateConstructorUsedError;
  bool get isReposted => throw _privateConstructorUsedError;
  QuotedTopicPayload? get quotedTopic => throw _privateConstructorUsedError;
  String get createdAt => throw _privateConstructorUsedError;
  String get updatedAt => throw _privateConstructorUsedError;

  /// Serializes this TopicDetailPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of TopicDetailPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $TopicDetailPayloadCopyWith<TopicDetailPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $TopicDetailPayloadCopyWith<$Res> {
  factory $TopicDetailPayloadCopyWith(
    TopicDetailPayload value,
    $Res Function(TopicDetailPayload) then,
  ) = _$TopicDetailPayloadCopyWithImpl<$Res, TopicDetailPayload>;
  @useResult
  $Res call({
    bool agentRepliesDisabled,
    int id,
    String title,
    String description,
    int contentType,
    bool solved,
    String? firstImageUrl,
    List<String>? images,
    String url,
    int topicStatus,
    int processStatus,
    bool authorDeleted,
    bool moderatorRemoved,
    UserBriefPayload author,
    List<UserBriefPayload> participants,
    List<CategoryBriefPayload> categories,
    int replyCount,
    int maxPostNo,
    int viewCount,
    int likeCount,
    int repostCount,
    bool isLiked,
    bool isBookmarked,
    bool isWatched,
    bool isReposted,
    QuotedTopicPayload? quotedTopic,
    String createdAt,
    String updatedAt,
  });

  $UserBriefPayloadCopyWith<$Res> get author;
  $QuotedTopicPayloadCopyWith<$Res>? get quotedTopic;
}

/// @nodoc
class _$TopicDetailPayloadCopyWithImpl<$Res, $Val extends TopicDetailPayload>
    implements $TopicDetailPayloadCopyWith<$Res> {
  _$TopicDetailPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of TopicDetailPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? agentRepliesDisabled = null,
    Object? id = null,
    Object? title = null,
    Object? description = null,
    Object? contentType = null,
    Object? solved = null,
    Object? firstImageUrl = freezed,
    Object? images = freezed,
    Object? url = null,
    Object? topicStatus = null,
    Object? processStatus = null,
    Object? authorDeleted = null,
    Object? moderatorRemoved = null,
    Object? author = null,
    Object? participants = null,
    Object? categories = null,
    Object? replyCount = null,
    Object? maxPostNo = null,
    Object? viewCount = null,
    Object? likeCount = null,
    Object? repostCount = null,
    Object? isLiked = null,
    Object? isBookmarked = null,
    Object? isWatched = null,
    Object? isReposted = null,
    Object? quotedTopic = freezed,
    Object? createdAt = null,
    Object? updatedAt = null,
  }) {
    return _then(
      _value.copyWith(
            agentRepliesDisabled: null == agentRepliesDisabled
                ? _value.agentRepliesDisabled
                : agentRepliesDisabled // ignore: cast_nullable_to_non_nullable
                      as bool,
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            title: null == title
                ? _value.title
                : title // ignore: cast_nullable_to_non_nullable
                      as String,
            description: null == description
                ? _value.description
                : description // ignore: cast_nullable_to_non_nullable
                      as String,
            contentType: null == contentType
                ? _value.contentType
                : contentType // ignore: cast_nullable_to_non_nullable
                      as int,
            solved: null == solved
                ? _value.solved
                : solved // ignore: cast_nullable_to_non_nullable
                      as bool,
            firstImageUrl: freezed == firstImageUrl
                ? _value.firstImageUrl
                : firstImageUrl // ignore: cast_nullable_to_non_nullable
                      as String?,
            images: freezed == images
                ? _value.images
                : images // ignore: cast_nullable_to_non_nullable
                      as List<String>?,
            url: null == url
                ? _value.url
                : url // ignore: cast_nullable_to_non_nullable
                      as String,
            topicStatus: null == topicStatus
                ? _value.topicStatus
                : topicStatus // ignore: cast_nullable_to_non_nullable
                      as int,
            processStatus: null == processStatus
                ? _value.processStatus
                : processStatus // ignore: cast_nullable_to_non_nullable
                      as int,
            authorDeleted: null == authorDeleted
                ? _value.authorDeleted
                : authorDeleted // ignore: cast_nullable_to_non_nullable
                      as bool,
            moderatorRemoved: null == moderatorRemoved
                ? _value.moderatorRemoved
                : moderatorRemoved // ignore: cast_nullable_to_non_nullable
                      as bool,
            author: null == author
                ? _value.author
                : author // ignore: cast_nullable_to_non_nullable
                      as UserBriefPayload,
            participants: null == participants
                ? _value.participants
                : participants // ignore: cast_nullable_to_non_nullable
                      as List<UserBriefPayload>,
            categories: null == categories
                ? _value.categories
                : categories // ignore: cast_nullable_to_non_nullable
                      as List<CategoryBriefPayload>,
            replyCount: null == replyCount
                ? _value.replyCount
                : replyCount // ignore: cast_nullable_to_non_nullable
                      as int,
            maxPostNo: null == maxPostNo
                ? _value.maxPostNo
                : maxPostNo // ignore: cast_nullable_to_non_nullable
                      as int,
            viewCount: null == viewCount
                ? _value.viewCount
                : viewCount // ignore: cast_nullable_to_non_nullable
                      as int,
            likeCount: null == likeCount
                ? _value.likeCount
                : likeCount // ignore: cast_nullable_to_non_nullable
                      as int,
            repostCount: null == repostCount
                ? _value.repostCount
                : repostCount // ignore: cast_nullable_to_non_nullable
                      as int,
            isLiked: null == isLiked
                ? _value.isLiked
                : isLiked // ignore: cast_nullable_to_non_nullable
                      as bool,
            isBookmarked: null == isBookmarked
                ? _value.isBookmarked
                : isBookmarked // ignore: cast_nullable_to_non_nullable
                      as bool,
            isWatched: null == isWatched
                ? _value.isWatched
                : isWatched // ignore: cast_nullable_to_non_nullable
                      as bool,
            isReposted: null == isReposted
                ? _value.isReposted
                : isReposted // ignore: cast_nullable_to_non_nullable
                      as bool,
            quotedTopic: freezed == quotedTopic
                ? _value.quotedTopic
                : quotedTopic // ignore: cast_nullable_to_non_nullable
                      as QuotedTopicPayload?,
            createdAt: null == createdAt
                ? _value.createdAt
                : createdAt // ignore: cast_nullable_to_non_nullable
                      as String,
            updatedAt: null == updatedAt
                ? _value.updatedAt
                : updatedAt // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }

  /// Create a copy of TopicDetailPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserBriefPayloadCopyWith<$Res> get author {
    return $UserBriefPayloadCopyWith<$Res>(_value.author, (value) {
      return _then(_value.copyWith(author: value) as $Val);
    });
  }

  /// Create a copy of TopicDetailPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $QuotedTopicPayloadCopyWith<$Res>? get quotedTopic {
    if (_value.quotedTopic == null) {
      return null;
    }

    return $QuotedTopicPayloadCopyWith<$Res>(_value.quotedTopic!, (value) {
      return _then(_value.copyWith(quotedTopic: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$TopicDetailPayloadImplCopyWith<$Res>
    implements $TopicDetailPayloadCopyWith<$Res> {
  factory _$$TopicDetailPayloadImplCopyWith(
    _$TopicDetailPayloadImpl value,
    $Res Function(_$TopicDetailPayloadImpl) then,
  ) = __$$TopicDetailPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    bool agentRepliesDisabled,
    int id,
    String title,
    String description,
    int contentType,
    bool solved,
    String? firstImageUrl,
    List<String>? images,
    String url,
    int topicStatus,
    int processStatus,
    bool authorDeleted,
    bool moderatorRemoved,
    UserBriefPayload author,
    List<UserBriefPayload> participants,
    List<CategoryBriefPayload> categories,
    int replyCount,
    int maxPostNo,
    int viewCount,
    int likeCount,
    int repostCount,
    bool isLiked,
    bool isBookmarked,
    bool isWatched,
    bool isReposted,
    QuotedTopicPayload? quotedTopic,
    String createdAt,
    String updatedAt,
  });

  @override
  $UserBriefPayloadCopyWith<$Res> get author;
  @override
  $QuotedTopicPayloadCopyWith<$Res>? get quotedTopic;
}

/// @nodoc
class __$$TopicDetailPayloadImplCopyWithImpl<$Res>
    extends _$TopicDetailPayloadCopyWithImpl<$Res, _$TopicDetailPayloadImpl>
    implements _$$TopicDetailPayloadImplCopyWith<$Res> {
  __$$TopicDetailPayloadImplCopyWithImpl(
    _$TopicDetailPayloadImpl _value,
    $Res Function(_$TopicDetailPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of TopicDetailPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? agentRepliesDisabled = null,
    Object? id = null,
    Object? title = null,
    Object? description = null,
    Object? contentType = null,
    Object? solved = null,
    Object? firstImageUrl = freezed,
    Object? images = freezed,
    Object? url = null,
    Object? topicStatus = null,
    Object? processStatus = null,
    Object? authorDeleted = null,
    Object? moderatorRemoved = null,
    Object? author = null,
    Object? participants = null,
    Object? categories = null,
    Object? replyCount = null,
    Object? maxPostNo = null,
    Object? viewCount = null,
    Object? likeCount = null,
    Object? repostCount = null,
    Object? isLiked = null,
    Object? isBookmarked = null,
    Object? isWatched = null,
    Object? isReposted = null,
    Object? quotedTopic = freezed,
    Object? createdAt = null,
    Object? updatedAt = null,
  }) {
    return _then(
      _$TopicDetailPayloadImpl(
        agentRepliesDisabled: null == agentRepliesDisabled
            ? _value.agentRepliesDisabled
            : agentRepliesDisabled // ignore: cast_nullable_to_non_nullable
                  as bool,
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        title: null == title
            ? _value.title
            : title // ignore: cast_nullable_to_non_nullable
                  as String,
        description: null == description
            ? _value.description
            : description // ignore: cast_nullable_to_non_nullable
                  as String,
        contentType: null == contentType
            ? _value.contentType
            : contentType // ignore: cast_nullable_to_non_nullable
                  as int,
        solved: null == solved
            ? _value.solved
            : solved // ignore: cast_nullable_to_non_nullable
                  as bool,
        firstImageUrl: freezed == firstImageUrl
            ? _value.firstImageUrl
            : firstImageUrl // ignore: cast_nullable_to_non_nullable
                  as String?,
        images: freezed == images
            ? _value._images
            : images // ignore: cast_nullable_to_non_nullable
                  as List<String>?,
        url: null == url
            ? _value.url
            : url // ignore: cast_nullable_to_non_nullable
                  as String,
        topicStatus: null == topicStatus
            ? _value.topicStatus
            : topicStatus // ignore: cast_nullable_to_non_nullable
                  as int,
        processStatus: null == processStatus
            ? _value.processStatus
            : processStatus // ignore: cast_nullable_to_non_nullable
                  as int,
        authorDeleted: null == authorDeleted
            ? _value.authorDeleted
            : authorDeleted // ignore: cast_nullable_to_non_nullable
                  as bool,
        moderatorRemoved: null == moderatorRemoved
            ? _value.moderatorRemoved
            : moderatorRemoved // ignore: cast_nullable_to_non_nullable
                  as bool,
        author: null == author
            ? _value.author
            : author // ignore: cast_nullable_to_non_nullable
                  as UserBriefPayload,
        participants: null == participants
            ? _value._participants
            : participants // ignore: cast_nullable_to_non_nullable
                  as List<UserBriefPayload>,
        categories: null == categories
            ? _value._categories
            : categories // ignore: cast_nullable_to_non_nullable
                  as List<CategoryBriefPayload>,
        replyCount: null == replyCount
            ? _value.replyCount
            : replyCount // ignore: cast_nullable_to_non_nullable
                  as int,
        maxPostNo: null == maxPostNo
            ? _value.maxPostNo
            : maxPostNo // ignore: cast_nullable_to_non_nullable
                  as int,
        viewCount: null == viewCount
            ? _value.viewCount
            : viewCount // ignore: cast_nullable_to_non_nullable
                  as int,
        likeCount: null == likeCount
            ? _value.likeCount
            : likeCount // ignore: cast_nullable_to_non_nullable
                  as int,
        repostCount: null == repostCount
            ? _value.repostCount
            : repostCount // ignore: cast_nullable_to_non_nullable
                  as int,
        isLiked: null == isLiked
            ? _value.isLiked
            : isLiked // ignore: cast_nullable_to_non_nullable
                  as bool,
        isBookmarked: null == isBookmarked
            ? _value.isBookmarked
            : isBookmarked // ignore: cast_nullable_to_non_nullable
                  as bool,
        isWatched: null == isWatched
            ? _value.isWatched
            : isWatched // ignore: cast_nullable_to_non_nullable
                  as bool,
        isReposted: null == isReposted
            ? _value.isReposted
            : isReposted // ignore: cast_nullable_to_non_nullable
                  as bool,
        quotedTopic: freezed == quotedTopic
            ? _value.quotedTopic
            : quotedTopic // ignore: cast_nullable_to_non_nullable
                  as QuotedTopicPayload?,
        createdAt: null == createdAt
            ? _value.createdAt
            : createdAt // ignore: cast_nullable_to_non_nullable
                  as String,
        updatedAt: null == updatedAt
            ? _value.updatedAt
            : updatedAt // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$TopicDetailPayloadImpl implements _TopicDetailPayload {
  const _$TopicDetailPayloadImpl({
    this.agentRepliesDisabled = false,
    required this.id,
    required this.title,
    required this.description,
    this.contentType = 3,
    this.solved = false,
    this.firstImageUrl,
    final List<String>? images,
    required this.url,
    required this.topicStatus,
    required this.processStatus,
    this.authorDeleted = false,
    this.moderatorRemoved = false,
    required this.author,
    required final List<UserBriefPayload> participants,
    required final List<CategoryBriefPayload> categories,
    required this.replyCount,
    required this.maxPostNo,
    required this.viewCount,
    required this.likeCount,
    this.repostCount = 0,
    required this.isLiked,
    required this.isBookmarked,
    required this.isWatched,
    this.isReposted = false,
    this.quotedTopic,
    required this.createdAt,
    required this.updatedAt,
  }) : _images = images,
       _participants = participants,
       _categories = categories;

  factory _$TopicDetailPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$TopicDetailPayloadImplFromJson(json);

  @override
  @JsonKey()
  final bool agentRepliesDisabled;
  @override
  final int id;
  @override
  final String title;
  @override
  final String description;
  @override
  @JsonKey()
  final int contentType;
  @override
  @JsonKey()
  final bool solved;
  @override
  final String? firstImageUrl;
  final List<String>? _images;
  @override
  List<String>? get images {
    final value = _images;
    if (value == null) return null;
    if (_images is EqualUnmodifiableListView) return _images;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  @override
  final String url;
  @override
  final int topicStatus;
  @override
  final int processStatus;
  @override
  @JsonKey()
  final bool authorDeleted;
  @override
  @JsonKey()
  final bool moderatorRemoved;
  @override
  final UserBriefPayload author;
  final List<UserBriefPayload> _participants;
  @override
  List<UserBriefPayload> get participants {
    if (_participants is EqualUnmodifiableListView) return _participants;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_participants);
  }

  final List<CategoryBriefPayload> _categories;
  @override
  List<CategoryBriefPayload> get categories {
    if (_categories is EqualUnmodifiableListView) return _categories;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_categories);
  }

  @override
  final int replyCount;
  @override
  final int maxPostNo;
  @override
  final int viewCount;
  @override
  final int likeCount;
  @override
  @JsonKey()
  final int repostCount;
  @override
  final bool isLiked;
  @override
  final bool isBookmarked;
  @override
  final bool isWatched;
  @override
  @JsonKey()
  final bool isReposted;
  @override
  final QuotedTopicPayload? quotedTopic;
  @override
  final String createdAt;
  @override
  final String updatedAt;

  @override
  String toString() {
    return 'TopicDetailPayload(agentRepliesDisabled: $agentRepliesDisabled, id: $id, title: $title, description: $description, contentType: $contentType, solved: $solved, firstImageUrl: $firstImageUrl, images: $images, url: $url, topicStatus: $topicStatus, processStatus: $processStatus, authorDeleted: $authorDeleted, moderatorRemoved: $moderatorRemoved, author: $author, participants: $participants, categories: $categories, replyCount: $replyCount, maxPostNo: $maxPostNo, viewCount: $viewCount, likeCount: $likeCount, repostCount: $repostCount, isLiked: $isLiked, isBookmarked: $isBookmarked, isWatched: $isWatched, isReposted: $isReposted, quotedTopic: $quotedTopic, createdAt: $createdAt, updatedAt: $updatedAt)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$TopicDetailPayloadImpl &&
            (identical(other.agentRepliesDisabled, agentRepliesDisabled) ||
                other.agentRepliesDisabled == agentRepliesDisabled) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.description, description) ||
                other.description == description) &&
            (identical(other.contentType, contentType) ||
                other.contentType == contentType) &&
            (identical(other.solved, solved) || other.solved == solved) &&
            (identical(other.firstImageUrl, firstImageUrl) ||
                other.firstImageUrl == firstImageUrl) &&
            const DeepCollectionEquality().equals(other._images, _images) &&
            (identical(other.url, url) || other.url == url) &&
            (identical(other.topicStatus, topicStatus) ||
                other.topicStatus == topicStatus) &&
            (identical(other.processStatus, processStatus) ||
                other.processStatus == processStatus) &&
            (identical(other.authorDeleted, authorDeleted) ||
                other.authorDeleted == authorDeleted) &&
            (identical(other.moderatorRemoved, moderatorRemoved) ||
                other.moderatorRemoved == moderatorRemoved) &&
            (identical(other.author, author) || other.author == author) &&
            const DeepCollectionEquality().equals(
              other._participants,
              _participants,
            ) &&
            const DeepCollectionEquality().equals(
              other._categories,
              _categories,
            ) &&
            (identical(other.replyCount, replyCount) ||
                other.replyCount == replyCount) &&
            (identical(other.maxPostNo, maxPostNo) ||
                other.maxPostNo == maxPostNo) &&
            (identical(other.viewCount, viewCount) ||
                other.viewCount == viewCount) &&
            (identical(other.likeCount, likeCount) ||
                other.likeCount == likeCount) &&
            (identical(other.repostCount, repostCount) ||
                other.repostCount == repostCount) &&
            (identical(other.isLiked, isLiked) || other.isLiked == isLiked) &&
            (identical(other.isBookmarked, isBookmarked) ||
                other.isBookmarked == isBookmarked) &&
            (identical(other.isWatched, isWatched) ||
                other.isWatched == isWatched) &&
            (identical(other.isReposted, isReposted) ||
                other.isReposted == isReposted) &&
            (identical(other.quotedTopic, quotedTopic) ||
                other.quotedTopic == quotedTopic) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt) &&
            (identical(other.updatedAt, updatedAt) ||
                other.updatedAt == updatedAt));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hashAll([
    runtimeType,
    agentRepliesDisabled,
    id,
    title,
    description,
    contentType,
    solved,
    firstImageUrl,
    const DeepCollectionEquality().hash(_images),
    url,
    topicStatus,
    processStatus,
    authorDeleted,
    moderatorRemoved,
    author,
    const DeepCollectionEquality().hash(_participants),
    const DeepCollectionEquality().hash(_categories),
    replyCount,
    maxPostNo,
    viewCount,
    likeCount,
    repostCount,
    isLiked,
    isBookmarked,
    isWatched,
    isReposted,
    quotedTopic,
    createdAt,
    updatedAt,
  ]);

  /// Create a copy of TopicDetailPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$TopicDetailPayloadImplCopyWith<_$TopicDetailPayloadImpl> get copyWith =>
      __$$TopicDetailPayloadImplCopyWithImpl<_$TopicDetailPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$TopicDetailPayloadImplToJson(this);
  }
}

abstract class _TopicDetailPayload implements TopicDetailPayload {
  const factory _TopicDetailPayload({
    final bool agentRepliesDisabled,
    required final int id,
    required final String title,
    required final String description,
    final int contentType,
    final bool solved,
    final String? firstImageUrl,
    final List<String>? images,
    required final String url,
    required final int topicStatus,
    required final int processStatus,
    final bool authorDeleted,
    final bool moderatorRemoved,
    required final UserBriefPayload author,
    required final List<UserBriefPayload> participants,
    required final List<CategoryBriefPayload> categories,
    required final int replyCount,
    required final int maxPostNo,
    required final int viewCount,
    required final int likeCount,
    final int repostCount,
    required final bool isLiked,
    required final bool isBookmarked,
    required final bool isWatched,
    final bool isReposted,
    final QuotedTopicPayload? quotedTopic,
    required final String createdAt,
    required final String updatedAt,
  }) = _$TopicDetailPayloadImpl;

  factory _TopicDetailPayload.fromJson(Map<String, dynamic> json) =
      _$TopicDetailPayloadImpl.fromJson;

  @override
  bool get agentRepliesDisabled;
  @override
  int get id;
  @override
  String get title;
  @override
  String get description;
  @override
  int get contentType;
  @override
  bool get solved;
  @override
  String? get firstImageUrl;
  @override
  List<String>? get images;
  @override
  String get url;
  @override
  int get topicStatus;
  @override
  int get processStatus;
  @override
  bool get authorDeleted;
  @override
  bool get moderatorRemoved;
  @override
  UserBriefPayload get author;
  @override
  List<UserBriefPayload> get participants;
  @override
  List<CategoryBriefPayload> get categories;
  @override
  int get replyCount;
  @override
  int get maxPostNo;
  @override
  int get viewCount;
  @override
  int get likeCount;
  @override
  int get repostCount;
  @override
  bool get isLiked;
  @override
  bool get isBookmarked;
  @override
  bool get isWatched;
  @override
  bool get isReposted;
  @override
  QuotedTopicPayload? get quotedTopic;
  @override
  String get createdAt;
  @override
  String get updatedAt;

  /// Create a copy of TopicDetailPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$TopicDetailPayloadImplCopyWith<_$TopicDetailPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

PostPayload _$PostPayloadFromJson(Map<String, dynamic> json) {
  return _PostPayload.fromJson(json);
}

/// @nodoc
mixin _$PostPayload {
  List<PostMention> get mentions => throw _privateConstructorUsedError;
  int get id => throw _privateConstructorUsedError;
  int get topicId => throw _privateConstructorUsedError;
  int get postNo => throw _privateConstructorUsedError;
  String get content => throw _privateConstructorUsedError;
  String get renderedContent => throw _privateConstructorUsedError;
  int get processStatus => throw _privateConstructorUsedError;
  bool get isHidden => throw _privateConstructorUsedError;
  bool get isAuthorDeleted => throw _privateConstructorUsedError;
  bool get isModeratorRemoved => throw _privateConstructorUsedError;
  bool get canModerate => throw _privateConstructorUsedError;
  UserBriefPayload get author => throw _privateConstructorUsedError;
  bool get isAnonymous => throw _privateConstructorUsedError;
  String get createdAt => throw _privateConstructorUsedError;
  int? get replyToPostId => throw _privateConstructorUsedError;
  int? get replyToUserId => throw _privateConstructorUsedError;
  String? get replyToUsername => throw _privateConstructorUsedError;
  bool get isOwnPost => throw _privateConstructorUsedError;
  String? get updatedAt => throw _privateConstructorUsedError;
  UserBriefPayload? get lastEditor => throw _privateConstructorUsedError;
  String? get lastEditedAt => throw _privateConstructorUsedError;
  int? get revisionCount => throw _privateConstructorUsedError;
  int get likeCount => throw _privateConstructorUsedError;
  bool get isLiked => throw _privateConstructorUsedError;
  bool get isBookmarked => throw _privateConstructorUsedError;

  /// True when the question owner marked this reply floor as a solution.
  bool get isSolution => throw _privateConstructorUsedError;

  /// True only for the question owner on a public reply by another account.
  bool get canMarkSolution => throw _privateConstructorUsedError;

  /// Topic gallery, only on the visible first post (issue #1228).
  List<String>? get images => throw _privateConstructorUsedError;

  /// Serializes this PostPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of PostPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $PostPayloadCopyWith<PostPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $PostPayloadCopyWith<$Res> {
  factory $PostPayloadCopyWith(
    PostPayload value,
    $Res Function(PostPayload) then,
  ) = _$PostPayloadCopyWithImpl<$Res, PostPayload>;
  @useResult
  $Res call({
    List<PostMention> mentions,
    int id,
    int topicId,
    int postNo,
    String content,
    String renderedContent,
    int processStatus,
    bool isHidden,
    bool isAuthorDeleted,
    bool isModeratorRemoved,
    bool canModerate,
    UserBriefPayload author,
    bool isAnonymous,
    String createdAt,
    int? replyToPostId,
    int? replyToUserId,
    String? replyToUsername,
    bool isOwnPost,
    String? updatedAt,
    UserBriefPayload? lastEditor,
    String? lastEditedAt,
    int? revisionCount,
    int likeCount,
    bool isLiked,
    bool isBookmarked,
    bool isSolution,
    bool canMarkSolution,
    List<String>? images,
  });

  $UserBriefPayloadCopyWith<$Res> get author;
  $UserBriefPayloadCopyWith<$Res>? get lastEditor;
}

/// @nodoc
class _$PostPayloadCopyWithImpl<$Res, $Val extends PostPayload>
    implements $PostPayloadCopyWith<$Res> {
  _$PostPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of PostPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? mentions = null,
    Object? id = null,
    Object? topicId = null,
    Object? postNo = null,
    Object? content = null,
    Object? renderedContent = null,
    Object? processStatus = null,
    Object? isHidden = null,
    Object? isAuthorDeleted = null,
    Object? isModeratorRemoved = null,
    Object? canModerate = null,
    Object? author = null,
    Object? isAnonymous = null,
    Object? createdAt = null,
    Object? replyToPostId = freezed,
    Object? replyToUserId = freezed,
    Object? replyToUsername = freezed,
    Object? isOwnPost = null,
    Object? updatedAt = freezed,
    Object? lastEditor = freezed,
    Object? lastEditedAt = freezed,
    Object? revisionCount = freezed,
    Object? likeCount = null,
    Object? isLiked = null,
    Object? isBookmarked = null,
    Object? isSolution = null,
    Object? canMarkSolution = null,
    Object? images = freezed,
  }) {
    return _then(
      _value.copyWith(
            mentions: null == mentions
                ? _value.mentions
                : mentions // ignore: cast_nullable_to_non_nullable
                      as List<PostMention>,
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
            content: null == content
                ? _value.content
                : content // ignore: cast_nullable_to_non_nullable
                      as String,
            renderedContent: null == renderedContent
                ? _value.renderedContent
                : renderedContent // ignore: cast_nullable_to_non_nullable
                      as String,
            processStatus: null == processStatus
                ? _value.processStatus
                : processStatus // ignore: cast_nullable_to_non_nullable
                      as int,
            isHidden: null == isHidden
                ? _value.isHidden
                : isHidden // ignore: cast_nullable_to_non_nullable
                      as bool,
            isAuthorDeleted: null == isAuthorDeleted
                ? _value.isAuthorDeleted
                : isAuthorDeleted // ignore: cast_nullable_to_non_nullable
                      as bool,
            isModeratorRemoved: null == isModeratorRemoved
                ? _value.isModeratorRemoved
                : isModeratorRemoved // ignore: cast_nullable_to_non_nullable
                      as bool,
            canModerate: null == canModerate
                ? _value.canModerate
                : canModerate // ignore: cast_nullable_to_non_nullable
                      as bool,
            author: null == author
                ? _value.author
                : author // ignore: cast_nullable_to_non_nullable
                      as UserBriefPayload,
            isAnonymous: null == isAnonymous
                ? _value.isAnonymous
                : isAnonymous // ignore: cast_nullable_to_non_nullable
                      as bool,
            createdAt: null == createdAt
                ? _value.createdAt
                : createdAt // ignore: cast_nullable_to_non_nullable
                      as String,
            replyToPostId: freezed == replyToPostId
                ? _value.replyToPostId
                : replyToPostId // ignore: cast_nullable_to_non_nullable
                      as int?,
            replyToUserId: freezed == replyToUserId
                ? _value.replyToUserId
                : replyToUserId // ignore: cast_nullable_to_non_nullable
                      as int?,
            replyToUsername: freezed == replyToUsername
                ? _value.replyToUsername
                : replyToUsername // ignore: cast_nullable_to_non_nullable
                      as String?,
            isOwnPost: null == isOwnPost
                ? _value.isOwnPost
                : isOwnPost // ignore: cast_nullable_to_non_nullable
                      as bool,
            updatedAt: freezed == updatedAt
                ? _value.updatedAt
                : updatedAt // ignore: cast_nullable_to_non_nullable
                      as String?,
            lastEditor: freezed == lastEditor
                ? _value.lastEditor
                : lastEditor // ignore: cast_nullable_to_non_nullable
                      as UserBriefPayload?,
            lastEditedAt: freezed == lastEditedAt
                ? _value.lastEditedAt
                : lastEditedAt // ignore: cast_nullable_to_non_nullable
                      as String?,
            revisionCount: freezed == revisionCount
                ? _value.revisionCount
                : revisionCount // ignore: cast_nullable_to_non_nullable
                      as int?,
            likeCount: null == likeCount
                ? _value.likeCount
                : likeCount // ignore: cast_nullable_to_non_nullable
                      as int,
            isLiked: null == isLiked
                ? _value.isLiked
                : isLiked // ignore: cast_nullable_to_non_nullable
                      as bool,
            isBookmarked: null == isBookmarked
                ? _value.isBookmarked
                : isBookmarked // ignore: cast_nullable_to_non_nullable
                      as bool,
            isSolution: null == isSolution
                ? _value.isSolution
                : isSolution // ignore: cast_nullable_to_non_nullable
                      as bool,
            canMarkSolution: null == canMarkSolution
                ? _value.canMarkSolution
                : canMarkSolution // ignore: cast_nullable_to_non_nullable
                      as bool,
            images: freezed == images
                ? _value.images
                : images // ignore: cast_nullable_to_non_nullable
                      as List<String>?,
          )
          as $Val,
    );
  }

  /// Create a copy of PostPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserBriefPayloadCopyWith<$Res> get author {
    return $UserBriefPayloadCopyWith<$Res>(_value.author, (value) {
      return _then(_value.copyWith(author: value) as $Val);
    });
  }

  /// Create a copy of PostPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserBriefPayloadCopyWith<$Res>? get lastEditor {
    if (_value.lastEditor == null) {
      return null;
    }

    return $UserBriefPayloadCopyWith<$Res>(_value.lastEditor!, (value) {
      return _then(_value.copyWith(lastEditor: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$PostPayloadImplCopyWith<$Res>
    implements $PostPayloadCopyWith<$Res> {
  factory _$$PostPayloadImplCopyWith(
    _$PostPayloadImpl value,
    $Res Function(_$PostPayloadImpl) then,
  ) = __$$PostPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    List<PostMention> mentions,
    int id,
    int topicId,
    int postNo,
    String content,
    String renderedContent,
    int processStatus,
    bool isHidden,
    bool isAuthorDeleted,
    bool isModeratorRemoved,
    bool canModerate,
    UserBriefPayload author,
    bool isAnonymous,
    String createdAt,
    int? replyToPostId,
    int? replyToUserId,
    String? replyToUsername,
    bool isOwnPost,
    String? updatedAt,
    UserBriefPayload? lastEditor,
    String? lastEditedAt,
    int? revisionCount,
    int likeCount,
    bool isLiked,
    bool isBookmarked,
    bool isSolution,
    bool canMarkSolution,
    List<String>? images,
  });

  @override
  $UserBriefPayloadCopyWith<$Res> get author;
  @override
  $UserBriefPayloadCopyWith<$Res>? get lastEditor;
}

/// @nodoc
class __$$PostPayloadImplCopyWithImpl<$Res>
    extends _$PostPayloadCopyWithImpl<$Res, _$PostPayloadImpl>
    implements _$$PostPayloadImplCopyWith<$Res> {
  __$$PostPayloadImplCopyWithImpl(
    _$PostPayloadImpl _value,
    $Res Function(_$PostPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of PostPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? mentions = null,
    Object? id = null,
    Object? topicId = null,
    Object? postNo = null,
    Object? content = null,
    Object? renderedContent = null,
    Object? processStatus = null,
    Object? isHidden = null,
    Object? isAuthorDeleted = null,
    Object? isModeratorRemoved = null,
    Object? canModerate = null,
    Object? author = null,
    Object? isAnonymous = null,
    Object? createdAt = null,
    Object? replyToPostId = freezed,
    Object? replyToUserId = freezed,
    Object? replyToUsername = freezed,
    Object? isOwnPost = null,
    Object? updatedAt = freezed,
    Object? lastEditor = freezed,
    Object? lastEditedAt = freezed,
    Object? revisionCount = freezed,
    Object? likeCount = null,
    Object? isLiked = null,
    Object? isBookmarked = null,
    Object? isSolution = null,
    Object? canMarkSolution = null,
    Object? images = freezed,
  }) {
    return _then(
      _$PostPayloadImpl(
        mentions: null == mentions
            ? _value._mentions
            : mentions // ignore: cast_nullable_to_non_nullable
                  as List<PostMention>,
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
        content: null == content
            ? _value.content
            : content // ignore: cast_nullable_to_non_nullable
                  as String,
        renderedContent: null == renderedContent
            ? _value.renderedContent
            : renderedContent // ignore: cast_nullable_to_non_nullable
                  as String,
        processStatus: null == processStatus
            ? _value.processStatus
            : processStatus // ignore: cast_nullable_to_non_nullable
                  as int,
        isHidden: null == isHidden
            ? _value.isHidden
            : isHidden // ignore: cast_nullable_to_non_nullable
                  as bool,
        isAuthorDeleted: null == isAuthorDeleted
            ? _value.isAuthorDeleted
            : isAuthorDeleted // ignore: cast_nullable_to_non_nullable
                  as bool,
        isModeratorRemoved: null == isModeratorRemoved
            ? _value.isModeratorRemoved
            : isModeratorRemoved // ignore: cast_nullable_to_non_nullable
                  as bool,
        canModerate: null == canModerate
            ? _value.canModerate
            : canModerate // ignore: cast_nullable_to_non_nullable
                  as bool,
        author: null == author
            ? _value.author
            : author // ignore: cast_nullable_to_non_nullable
                  as UserBriefPayload,
        isAnonymous: null == isAnonymous
            ? _value.isAnonymous
            : isAnonymous // ignore: cast_nullable_to_non_nullable
                  as bool,
        createdAt: null == createdAt
            ? _value.createdAt
            : createdAt // ignore: cast_nullable_to_non_nullable
                  as String,
        replyToPostId: freezed == replyToPostId
            ? _value.replyToPostId
            : replyToPostId // ignore: cast_nullable_to_non_nullable
                  as int?,
        replyToUserId: freezed == replyToUserId
            ? _value.replyToUserId
            : replyToUserId // ignore: cast_nullable_to_non_nullable
                  as int?,
        replyToUsername: freezed == replyToUsername
            ? _value.replyToUsername
            : replyToUsername // ignore: cast_nullable_to_non_nullable
                  as String?,
        isOwnPost: null == isOwnPost
            ? _value.isOwnPost
            : isOwnPost // ignore: cast_nullable_to_non_nullable
                  as bool,
        updatedAt: freezed == updatedAt
            ? _value.updatedAt
            : updatedAt // ignore: cast_nullable_to_non_nullable
                  as String?,
        lastEditor: freezed == lastEditor
            ? _value.lastEditor
            : lastEditor // ignore: cast_nullable_to_non_nullable
                  as UserBriefPayload?,
        lastEditedAt: freezed == lastEditedAt
            ? _value.lastEditedAt
            : lastEditedAt // ignore: cast_nullable_to_non_nullable
                  as String?,
        revisionCount: freezed == revisionCount
            ? _value.revisionCount
            : revisionCount // ignore: cast_nullable_to_non_nullable
                  as int?,
        likeCount: null == likeCount
            ? _value.likeCount
            : likeCount // ignore: cast_nullable_to_non_nullable
                  as int,
        isLiked: null == isLiked
            ? _value.isLiked
            : isLiked // ignore: cast_nullable_to_non_nullable
                  as bool,
        isBookmarked: null == isBookmarked
            ? _value.isBookmarked
            : isBookmarked // ignore: cast_nullable_to_non_nullable
                  as bool,
        isSolution: null == isSolution
            ? _value.isSolution
            : isSolution // ignore: cast_nullable_to_non_nullable
                  as bool,
        canMarkSolution: null == canMarkSolution
            ? _value.canMarkSolution
            : canMarkSolution // ignore: cast_nullable_to_non_nullable
                  as bool,
        images: freezed == images
            ? _value._images
            : images // ignore: cast_nullable_to_non_nullable
                  as List<String>?,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$PostPayloadImpl implements _PostPayload {
  const _$PostPayloadImpl({
    final List<PostMention> mentions = const <PostMention>[],
    required this.id,
    required this.topicId,
    required this.postNo,
    required this.content,
    required this.renderedContent,
    required this.processStatus,
    required this.isHidden,
    this.isAuthorDeleted = false,
    this.isModeratorRemoved = false,
    required this.canModerate,
    required this.author,
    this.isAnonymous = false,
    required this.createdAt,
    this.replyToPostId,
    this.replyToUserId,
    this.replyToUsername,
    required this.isOwnPost,
    this.updatedAt,
    this.lastEditor,
    this.lastEditedAt,
    this.revisionCount,
    required this.likeCount,
    required this.isLiked,
    required this.isBookmarked,
    this.isSolution = false,
    this.canMarkSolution = false,
    final List<String>? images,
  }) : _mentions = mentions,
       _images = images;

  factory _$PostPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$PostPayloadImplFromJson(json);

  final List<PostMention> _mentions;
  @override
  @JsonKey()
  List<PostMention> get mentions {
    if (_mentions is EqualUnmodifiableListView) return _mentions;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_mentions);
  }

  @override
  final int id;
  @override
  final int topicId;
  @override
  final int postNo;
  @override
  final String content;
  @override
  final String renderedContent;
  @override
  final int processStatus;
  @override
  final bool isHidden;
  @override
  @JsonKey()
  final bool isAuthorDeleted;
  @override
  @JsonKey()
  final bool isModeratorRemoved;
  @override
  final bool canModerate;
  @override
  final UserBriefPayload author;
  @override
  @JsonKey()
  final bool isAnonymous;
  @override
  final String createdAt;
  @override
  final int? replyToPostId;
  @override
  final int? replyToUserId;
  @override
  final String? replyToUsername;
  @override
  final bool isOwnPost;
  @override
  final String? updatedAt;
  @override
  final UserBriefPayload? lastEditor;
  @override
  final String? lastEditedAt;
  @override
  final int? revisionCount;
  @override
  final int likeCount;
  @override
  final bool isLiked;
  @override
  final bool isBookmarked;

  /// True when the question owner marked this reply floor as a solution.
  @override
  @JsonKey()
  final bool isSolution;

  /// True only for the question owner on a public reply by another account.
  @override
  @JsonKey()
  final bool canMarkSolution;

  /// Topic gallery, only on the visible first post (issue #1228).
  final List<String>? _images;

  /// Topic gallery, only on the visible first post (issue #1228).
  @override
  List<String>? get images {
    final value = _images;
    if (value == null) return null;
    if (_images is EqualUnmodifiableListView) return _images;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(value);
  }

  @override
  String toString() {
    return 'PostPayload(mentions: $mentions, id: $id, topicId: $topicId, postNo: $postNo, content: $content, renderedContent: $renderedContent, processStatus: $processStatus, isHidden: $isHidden, isAuthorDeleted: $isAuthorDeleted, isModeratorRemoved: $isModeratorRemoved, canModerate: $canModerate, author: $author, isAnonymous: $isAnonymous, createdAt: $createdAt, replyToPostId: $replyToPostId, replyToUserId: $replyToUserId, replyToUsername: $replyToUsername, isOwnPost: $isOwnPost, updatedAt: $updatedAt, lastEditor: $lastEditor, lastEditedAt: $lastEditedAt, revisionCount: $revisionCount, likeCount: $likeCount, isLiked: $isLiked, isBookmarked: $isBookmarked, isSolution: $isSolution, canMarkSolution: $canMarkSolution, images: $images)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$PostPayloadImpl &&
            const DeepCollectionEquality().equals(other._mentions, _mentions) &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.topicId, topicId) || other.topicId == topicId) &&
            (identical(other.postNo, postNo) || other.postNo == postNo) &&
            (identical(other.content, content) || other.content == content) &&
            (identical(other.renderedContent, renderedContent) ||
                other.renderedContent == renderedContent) &&
            (identical(other.processStatus, processStatus) ||
                other.processStatus == processStatus) &&
            (identical(other.isHidden, isHidden) ||
                other.isHidden == isHidden) &&
            (identical(other.isAuthorDeleted, isAuthorDeleted) ||
                other.isAuthorDeleted == isAuthorDeleted) &&
            (identical(other.isModeratorRemoved, isModeratorRemoved) ||
                other.isModeratorRemoved == isModeratorRemoved) &&
            (identical(other.canModerate, canModerate) ||
                other.canModerate == canModerate) &&
            (identical(other.author, author) || other.author == author) &&
            (identical(other.isAnonymous, isAnonymous) ||
                other.isAnonymous == isAnonymous) &&
            (identical(other.createdAt, createdAt) ||
                other.createdAt == createdAt) &&
            (identical(other.replyToPostId, replyToPostId) ||
                other.replyToPostId == replyToPostId) &&
            (identical(other.replyToUserId, replyToUserId) ||
                other.replyToUserId == replyToUserId) &&
            (identical(other.replyToUsername, replyToUsername) ||
                other.replyToUsername == replyToUsername) &&
            (identical(other.isOwnPost, isOwnPost) ||
                other.isOwnPost == isOwnPost) &&
            (identical(other.updatedAt, updatedAt) ||
                other.updatedAt == updatedAt) &&
            (identical(other.lastEditor, lastEditor) ||
                other.lastEditor == lastEditor) &&
            (identical(other.lastEditedAt, lastEditedAt) ||
                other.lastEditedAt == lastEditedAt) &&
            (identical(other.revisionCount, revisionCount) ||
                other.revisionCount == revisionCount) &&
            (identical(other.likeCount, likeCount) ||
                other.likeCount == likeCount) &&
            (identical(other.isLiked, isLiked) || other.isLiked == isLiked) &&
            (identical(other.isBookmarked, isBookmarked) ||
                other.isBookmarked == isBookmarked) &&
            (identical(other.isSolution, isSolution) ||
                other.isSolution == isSolution) &&
            (identical(other.canMarkSolution, canMarkSolution) ||
                other.canMarkSolution == canMarkSolution) &&
            const DeepCollectionEquality().equals(other._images, _images));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hashAll([
    runtimeType,
    const DeepCollectionEquality().hash(_mentions),
    id,
    topicId,
    postNo,
    content,
    renderedContent,
    processStatus,
    isHidden,
    isAuthorDeleted,
    isModeratorRemoved,
    canModerate,
    author,
    isAnonymous,
    createdAt,
    replyToPostId,
    replyToUserId,
    replyToUsername,
    isOwnPost,
    updatedAt,
    lastEditor,
    lastEditedAt,
    revisionCount,
    likeCount,
    isLiked,
    isBookmarked,
    isSolution,
    canMarkSolution,
    const DeepCollectionEquality().hash(_images),
  ]);

  /// Create a copy of PostPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$PostPayloadImplCopyWith<_$PostPayloadImpl> get copyWith =>
      __$$PostPayloadImplCopyWithImpl<_$PostPayloadImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$PostPayloadImplToJson(this);
  }
}

abstract class _PostPayload implements PostPayload {
  const factory _PostPayload({
    final List<PostMention> mentions,
    required final int id,
    required final int topicId,
    required final int postNo,
    required final String content,
    required final String renderedContent,
    required final int processStatus,
    required final bool isHidden,
    final bool isAuthorDeleted,
    final bool isModeratorRemoved,
    required final bool canModerate,
    required final UserBriefPayload author,
    final bool isAnonymous,
    required final String createdAt,
    final int? replyToPostId,
    final int? replyToUserId,
    final String? replyToUsername,
    required final bool isOwnPost,
    final String? updatedAt,
    final UserBriefPayload? lastEditor,
    final String? lastEditedAt,
    final int? revisionCount,
    required final int likeCount,
    required final bool isLiked,
    required final bool isBookmarked,
    final bool isSolution,
    final bool canMarkSolution,
    final List<String>? images,
  }) = _$PostPayloadImpl;

  factory _PostPayload.fromJson(Map<String, dynamic> json) =
      _$PostPayloadImpl.fromJson;

  @override
  List<PostMention> get mentions;
  @override
  int get id;
  @override
  int get topicId;
  @override
  int get postNo;
  @override
  String get content;
  @override
  String get renderedContent;
  @override
  int get processStatus;
  @override
  bool get isHidden;
  @override
  bool get isAuthorDeleted;
  @override
  bool get isModeratorRemoved;
  @override
  bool get canModerate;
  @override
  UserBriefPayload get author;
  @override
  bool get isAnonymous;
  @override
  String get createdAt;
  @override
  int? get replyToPostId;
  @override
  int? get replyToUserId;
  @override
  String? get replyToUsername;
  @override
  bool get isOwnPost;
  @override
  String? get updatedAt;
  @override
  UserBriefPayload? get lastEditor;
  @override
  String? get lastEditedAt;
  @override
  int? get revisionCount;
  @override
  int get likeCount;
  @override
  bool get isLiked;
  @override
  bool get isBookmarked;

  /// True when the question owner marked this reply floor as a solution.
  @override
  bool get isSolution;

  /// True only for the question owner on a public reply by another account.
  @override
  bool get canMarkSolution;

  /// Topic gallery, only on the visible first post (issue #1228).
  @override
  List<String>? get images;

  /// Create a copy of PostPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$PostPayloadImplCopyWith<_$PostPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

ReplyTargetPayload _$ReplyTargetPayloadFromJson(Map<String, dynamic> json) {
  return _ReplyTargetPayload.fromJson(json);
}

/// @nodoc
mixin _$ReplyTargetPayload {
  int get id => throw _privateConstructorUsedError;
  int? get postNo => throw _privateConstructorUsedError;
  UserBriefPayload get author => throw _privateConstructorUsedError;
  bool get isAnonymous => throw _privateConstructorUsedError;
  String? get renderedContent => throw _privateConstructorUsedError;
  bool? get unavailable => throw _privateConstructorUsedError;

  /// Serializes this ReplyTargetPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of ReplyTargetPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $ReplyTargetPayloadCopyWith<ReplyTargetPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $ReplyTargetPayloadCopyWith<$Res> {
  factory $ReplyTargetPayloadCopyWith(
    ReplyTargetPayload value,
    $Res Function(ReplyTargetPayload) then,
  ) = _$ReplyTargetPayloadCopyWithImpl<$Res, ReplyTargetPayload>;
  @useResult
  $Res call({
    int id,
    int? postNo,
    UserBriefPayload author,
    bool isAnonymous,
    String? renderedContent,
    bool? unavailable,
  });

  $UserBriefPayloadCopyWith<$Res> get author;
}

/// @nodoc
class _$ReplyTargetPayloadCopyWithImpl<$Res, $Val extends ReplyTargetPayload>
    implements $ReplyTargetPayloadCopyWith<$Res> {
  _$ReplyTargetPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of ReplyTargetPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? postNo = freezed,
    Object? author = null,
    Object? isAnonymous = null,
    Object? renderedContent = freezed,
    Object? unavailable = freezed,
  }) {
    return _then(
      _value.copyWith(
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            postNo: freezed == postNo
                ? _value.postNo
                : postNo // ignore: cast_nullable_to_non_nullable
                      as int?,
            author: null == author
                ? _value.author
                : author // ignore: cast_nullable_to_non_nullable
                      as UserBriefPayload,
            isAnonymous: null == isAnonymous
                ? _value.isAnonymous
                : isAnonymous // ignore: cast_nullable_to_non_nullable
                      as bool,
            renderedContent: freezed == renderedContent
                ? _value.renderedContent
                : renderedContent // ignore: cast_nullable_to_non_nullable
                      as String?,
            unavailable: freezed == unavailable
                ? _value.unavailable
                : unavailable // ignore: cast_nullable_to_non_nullable
                      as bool?,
          )
          as $Val,
    );
  }

  /// Create a copy of ReplyTargetPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $UserBriefPayloadCopyWith<$Res> get author {
    return $UserBriefPayloadCopyWith<$Res>(_value.author, (value) {
      return _then(_value.copyWith(author: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$ReplyTargetPayloadImplCopyWith<$Res>
    implements $ReplyTargetPayloadCopyWith<$Res> {
  factory _$$ReplyTargetPayloadImplCopyWith(
    _$ReplyTargetPayloadImpl value,
    $Res Function(_$ReplyTargetPayloadImpl) then,
  ) = __$$ReplyTargetPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    int id,
    int? postNo,
    UserBriefPayload author,
    bool isAnonymous,
    String? renderedContent,
    bool? unavailable,
  });

  @override
  $UserBriefPayloadCopyWith<$Res> get author;
}

/// @nodoc
class __$$ReplyTargetPayloadImplCopyWithImpl<$Res>
    extends _$ReplyTargetPayloadCopyWithImpl<$Res, _$ReplyTargetPayloadImpl>
    implements _$$ReplyTargetPayloadImplCopyWith<$Res> {
  __$$ReplyTargetPayloadImplCopyWithImpl(
    _$ReplyTargetPayloadImpl _value,
    $Res Function(_$ReplyTargetPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of ReplyTargetPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? postNo = freezed,
    Object? author = null,
    Object? isAnonymous = null,
    Object? renderedContent = freezed,
    Object? unavailable = freezed,
  }) {
    return _then(
      _$ReplyTargetPayloadImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        postNo: freezed == postNo
            ? _value.postNo
            : postNo // ignore: cast_nullable_to_non_nullable
                  as int?,
        author: null == author
            ? _value.author
            : author // ignore: cast_nullable_to_non_nullable
                  as UserBriefPayload,
        isAnonymous: null == isAnonymous
            ? _value.isAnonymous
            : isAnonymous // ignore: cast_nullable_to_non_nullable
                  as bool,
        renderedContent: freezed == renderedContent
            ? _value.renderedContent
            : renderedContent // ignore: cast_nullable_to_non_nullable
                  as String?,
        unavailable: freezed == unavailable
            ? _value.unavailable
            : unavailable // ignore: cast_nullable_to_non_nullable
                  as bool?,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$ReplyTargetPayloadImpl implements _ReplyTargetPayload {
  const _$ReplyTargetPayloadImpl({
    required this.id,
    this.postNo,
    required this.author,
    this.isAnonymous = false,
    this.renderedContent,
    this.unavailable,
  });

  factory _$ReplyTargetPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$ReplyTargetPayloadImplFromJson(json);

  @override
  final int id;
  @override
  final int? postNo;
  @override
  final UserBriefPayload author;
  @override
  @JsonKey()
  final bool isAnonymous;
  @override
  final String? renderedContent;
  @override
  final bool? unavailable;

  @override
  String toString() {
    return 'ReplyTargetPayload(id: $id, postNo: $postNo, author: $author, isAnonymous: $isAnonymous, renderedContent: $renderedContent, unavailable: $unavailable)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$ReplyTargetPayloadImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.postNo, postNo) || other.postNo == postNo) &&
            (identical(other.author, author) || other.author == author) &&
            (identical(other.isAnonymous, isAnonymous) ||
                other.isAnonymous == isAnonymous) &&
            (identical(other.renderedContent, renderedContent) ||
                other.renderedContent == renderedContent) &&
            (identical(other.unavailable, unavailable) ||
                other.unavailable == unavailable));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    id,
    postNo,
    author,
    isAnonymous,
    renderedContent,
    unavailable,
  );

  /// Create a copy of ReplyTargetPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$ReplyTargetPayloadImplCopyWith<_$ReplyTargetPayloadImpl> get copyWith =>
      __$$ReplyTargetPayloadImplCopyWithImpl<_$ReplyTargetPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$ReplyTargetPayloadImplToJson(this);
  }
}

abstract class _ReplyTargetPayload implements ReplyTargetPayload {
  const factory _ReplyTargetPayload({
    required final int id,
    final int? postNo,
    required final UserBriefPayload author,
    final bool isAnonymous,
    final String? renderedContent,
    final bool? unavailable,
  }) = _$ReplyTargetPayloadImpl;

  factory _ReplyTargetPayload.fromJson(Map<String, dynamic> json) =
      _$ReplyTargetPayloadImpl.fromJson;

  @override
  int get id;
  @override
  int? get postNo;
  @override
  UserBriefPayload get author;
  @override
  bool get isAnonymous;
  @override
  String? get renderedContent;
  @override
  bool? get unavailable;

  /// Create a copy of ReplyTargetPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$ReplyTargetPayloadImplCopyWith<_$ReplyTargetPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

PostWindowPayload _$PostWindowPayloadFromJson(Map<String, dynamic> json) {
  return _PostWindowPayload.fromJson(json);
}

/// @nodoc
mixin _$PostWindowPayload {
  List<PostPayload> get posts => throw _privateConstructorUsedError;
  List<ReplyTargetPayload> get replyTargets =>
      throw _privateConstructorUsedError;
  int? get anchorPostId => throw _privateConstructorUsedError;
  int? get beforePostNo => throw _privateConstructorUsedError;
  int? get afterPostNo => throw _privateConstructorUsedError;
  bool get hasBefore => throw _privateConstructorUsedError;
  bool get hasAfter => throw _privateConstructorUsedError;
  int get total => throw _privateConstructorUsedError;
  int get maxPostNo => throw _privateConstructorUsedError;

  /// Serializes this PostWindowPayload to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of PostWindowPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $PostWindowPayloadCopyWith<PostWindowPayload> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $PostWindowPayloadCopyWith<$Res> {
  factory $PostWindowPayloadCopyWith(
    PostWindowPayload value,
    $Res Function(PostWindowPayload) then,
  ) = _$PostWindowPayloadCopyWithImpl<$Res, PostWindowPayload>;
  @useResult
  $Res call({
    List<PostPayload> posts,
    List<ReplyTargetPayload> replyTargets,
    int? anchorPostId,
    int? beforePostNo,
    int? afterPostNo,
    bool hasBefore,
    bool hasAfter,
    int total,
    int maxPostNo,
  });
}

/// @nodoc
class _$PostWindowPayloadCopyWithImpl<$Res, $Val extends PostWindowPayload>
    implements $PostWindowPayloadCopyWith<$Res> {
  _$PostWindowPayloadCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of PostWindowPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? posts = null,
    Object? replyTargets = null,
    Object? anchorPostId = freezed,
    Object? beforePostNo = freezed,
    Object? afterPostNo = freezed,
    Object? hasBefore = null,
    Object? hasAfter = null,
    Object? total = null,
    Object? maxPostNo = null,
  }) {
    return _then(
      _value.copyWith(
            posts: null == posts
                ? _value.posts
                : posts // ignore: cast_nullable_to_non_nullable
                      as List<PostPayload>,
            replyTargets: null == replyTargets
                ? _value.replyTargets
                : replyTargets // ignore: cast_nullable_to_non_nullable
                      as List<ReplyTargetPayload>,
            anchorPostId: freezed == anchorPostId
                ? _value.anchorPostId
                : anchorPostId // ignore: cast_nullable_to_non_nullable
                      as int?,
            beforePostNo: freezed == beforePostNo
                ? _value.beforePostNo
                : beforePostNo // ignore: cast_nullable_to_non_nullable
                      as int?,
            afterPostNo: freezed == afterPostNo
                ? _value.afterPostNo
                : afterPostNo // ignore: cast_nullable_to_non_nullable
                      as int?,
            hasBefore: null == hasBefore
                ? _value.hasBefore
                : hasBefore // ignore: cast_nullable_to_non_nullable
                      as bool,
            hasAfter: null == hasAfter
                ? _value.hasAfter
                : hasAfter // ignore: cast_nullable_to_non_nullable
                      as bool,
            total: null == total
                ? _value.total
                : total // ignore: cast_nullable_to_non_nullable
                      as int,
            maxPostNo: null == maxPostNo
                ? _value.maxPostNo
                : maxPostNo // ignore: cast_nullable_to_non_nullable
                      as int,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$PostWindowPayloadImplCopyWith<$Res>
    implements $PostWindowPayloadCopyWith<$Res> {
  factory _$$PostWindowPayloadImplCopyWith(
    _$PostWindowPayloadImpl value,
    $Res Function(_$PostWindowPayloadImpl) then,
  ) = __$$PostWindowPayloadImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    List<PostPayload> posts,
    List<ReplyTargetPayload> replyTargets,
    int? anchorPostId,
    int? beforePostNo,
    int? afterPostNo,
    bool hasBefore,
    bool hasAfter,
    int total,
    int maxPostNo,
  });
}

/// @nodoc
class __$$PostWindowPayloadImplCopyWithImpl<$Res>
    extends _$PostWindowPayloadCopyWithImpl<$Res, _$PostWindowPayloadImpl>
    implements _$$PostWindowPayloadImplCopyWith<$Res> {
  __$$PostWindowPayloadImplCopyWithImpl(
    _$PostWindowPayloadImpl _value,
    $Res Function(_$PostWindowPayloadImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of PostWindowPayload
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? posts = null,
    Object? replyTargets = null,
    Object? anchorPostId = freezed,
    Object? beforePostNo = freezed,
    Object? afterPostNo = freezed,
    Object? hasBefore = null,
    Object? hasAfter = null,
    Object? total = null,
    Object? maxPostNo = null,
  }) {
    return _then(
      _$PostWindowPayloadImpl(
        posts: null == posts
            ? _value._posts
            : posts // ignore: cast_nullable_to_non_nullable
                  as List<PostPayload>,
        replyTargets: null == replyTargets
            ? _value._replyTargets
            : replyTargets // ignore: cast_nullable_to_non_nullable
                  as List<ReplyTargetPayload>,
        anchorPostId: freezed == anchorPostId
            ? _value.anchorPostId
            : anchorPostId // ignore: cast_nullable_to_non_nullable
                  as int?,
        beforePostNo: freezed == beforePostNo
            ? _value.beforePostNo
            : beforePostNo // ignore: cast_nullable_to_non_nullable
                  as int?,
        afterPostNo: freezed == afterPostNo
            ? _value.afterPostNo
            : afterPostNo // ignore: cast_nullable_to_non_nullable
                  as int?,
        hasBefore: null == hasBefore
            ? _value.hasBefore
            : hasBefore // ignore: cast_nullable_to_non_nullable
                  as bool,
        hasAfter: null == hasAfter
            ? _value.hasAfter
            : hasAfter // ignore: cast_nullable_to_non_nullable
                  as bool,
        total: null == total
            ? _value.total
            : total // ignore: cast_nullable_to_non_nullable
                  as int,
        maxPostNo: null == maxPostNo
            ? _value.maxPostNo
            : maxPostNo // ignore: cast_nullable_to_non_nullable
                  as int,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$PostWindowPayloadImpl implements _PostWindowPayload {
  const _$PostWindowPayloadImpl({
    required final List<PostPayload> posts,
    required final List<ReplyTargetPayload> replyTargets,
    this.anchorPostId,
    this.beforePostNo,
    this.afterPostNo,
    required this.hasBefore,
    required this.hasAfter,
    required this.total,
    required this.maxPostNo,
  }) : _posts = posts,
       _replyTargets = replyTargets;

  factory _$PostWindowPayloadImpl.fromJson(Map<String, dynamic> json) =>
      _$$PostWindowPayloadImplFromJson(json);

  final List<PostPayload> _posts;
  @override
  List<PostPayload> get posts {
    if (_posts is EqualUnmodifiableListView) return _posts;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_posts);
  }

  final List<ReplyTargetPayload> _replyTargets;
  @override
  List<ReplyTargetPayload> get replyTargets {
    if (_replyTargets is EqualUnmodifiableListView) return _replyTargets;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_replyTargets);
  }

  @override
  final int? anchorPostId;
  @override
  final int? beforePostNo;
  @override
  final int? afterPostNo;
  @override
  final bool hasBefore;
  @override
  final bool hasAfter;
  @override
  final int total;
  @override
  final int maxPostNo;

  @override
  String toString() {
    return 'PostWindowPayload(posts: $posts, replyTargets: $replyTargets, anchorPostId: $anchorPostId, beforePostNo: $beforePostNo, afterPostNo: $afterPostNo, hasBefore: $hasBefore, hasAfter: $hasAfter, total: $total, maxPostNo: $maxPostNo)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$PostWindowPayloadImpl &&
            const DeepCollectionEquality().equals(other._posts, _posts) &&
            const DeepCollectionEquality().equals(
              other._replyTargets,
              _replyTargets,
            ) &&
            (identical(other.anchorPostId, anchorPostId) ||
                other.anchorPostId == anchorPostId) &&
            (identical(other.beforePostNo, beforePostNo) ||
                other.beforePostNo == beforePostNo) &&
            (identical(other.afterPostNo, afterPostNo) ||
                other.afterPostNo == afterPostNo) &&
            (identical(other.hasBefore, hasBefore) ||
                other.hasBefore == hasBefore) &&
            (identical(other.hasAfter, hasAfter) ||
                other.hasAfter == hasAfter) &&
            (identical(other.total, total) || other.total == total) &&
            (identical(other.maxPostNo, maxPostNo) ||
                other.maxPostNo == maxPostNo));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    const DeepCollectionEquality().hash(_posts),
    const DeepCollectionEquality().hash(_replyTargets),
    anchorPostId,
    beforePostNo,
    afterPostNo,
    hasBefore,
    hasAfter,
    total,
    maxPostNo,
  );

  /// Create a copy of PostWindowPayload
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$PostWindowPayloadImplCopyWith<_$PostWindowPayloadImpl> get copyWith =>
      __$$PostWindowPayloadImplCopyWithImpl<_$PostWindowPayloadImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$PostWindowPayloadImplToJson(this);
  }
}

abstract class _PostWindowPayload implements PostWindowPayload {
  const factory _PostWindowPayload({
    required final List<PostPayload> posts,
    required final List<ReplyTargetPayload> replyTargets,
    final int? anchorPostId,
    final int? beforePostNo,
    final int? afterPostNo,
    required final bool hasBefore,
    required final bool hasAfter,
    required final int total,
    required final int maxPostNo,
  }) = _$PostWindowPayloadImpl;

  factory _PostWindowPayload.fromJson(Map<String, dynamic> json) =
      _$PostWindowPayloadImpl.fromJson;

  @override
  List<PostPayload> get posts;
  @override
  List<ReplyTargetPayload> get replyTargets;
  @override
  int? get anchorPostId;
  @override
  int? get beforePostNo;
  @override
  int? get afterPostNo;
  @override
  bool get hasBefore;
  @override
  bool get hasAfter;
  @override
  int get total;
  @override
  int get maxPostNo;

  /// Create a copy of PostWindowPayload
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$PostWindowPayloadImplCopyWith<_$PostWindowPayloadImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

TopicDetailProps _$TopicDetailPropsFromJson(Map<String, dynamic> json) {
  return _TopicDetailProps.fromJson(json);
}

/// @nodoc
mixin _$TopicDetailProps {
  TopicDetailPayload get topic => throw _privateConstructorUsedError;
  PostWindowPayload get postStream => throw _privateConstructorUsedError;
  List<TopicPayload> get hotTopics => throw _privateConstructorUsedError;
  TopicDetailPermissions get permissions => throw _privateConstructorUsedError;

  /// Serializes this TopicDetailProps to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of TopicDetailProps
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $TopicDetailPropsCopyWith<TopicDetailProps> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $TopicDetailPropsCopyWith<$Res> {
  factory $TopicDetailPropsCopyWith(
    TopicDetailProps value,
    $Res Function(TopicDetailProps) then,
  ) = _$TopicDetailPropsCopyWithImpl<$Res, TopicDetailProps>;
  @useResult
  $Res call({
    TopicDetailPayload topic,
    PostWindowPayload postStream,
    List<TopicPayload> hotTopics,
    TopicDetailPermissions permissions,
  });

  $TopicDetailPayloadCopyWith<$Res> get topic;
  $PostWindowPayloadCopyWith<$Res> get postStream;
  $TopicDetailPermissionsCopyWith<$Res> get permissions;
}

/// @nodoc
class _$TopicDetailPropsCopyWithImpl<$Res, $Val extends TopicDetailProps>
    implements $TopicDetailPropsCopyWith<$Res> {
  _$TopicDetailPropsCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of TopicDetailProps
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? topic = null,
    Object? postStream = null,
    Object? hotTopics = null,
    Object? permissions = null,
  }) {
    return _then(
      _value.copyWith(
            topic: null == topic
                ? _value.topic
                : topic // ignore: cast_nullable_to_non_nullable
                      as TopicDetailPayload,
            postStream: null == postStream
                ? _value.postStream
                : postStream // ignore: cast_nullable_to_non_nullable
                      as PostWindowPayload,
            hotTopics: null == hotTopics
                ? _value.hotTopics
                : hotTopics // ignore: cast_nullable_to_non_nullable
                      as List<TopicPayload>,
            permissions: null == permissions
                ? _value.permissions
                : permissions // ignore: cast_nullable_to_non_nullable
                      as TopicDetailPermissions,
          )
          as $Val,
    );
  }

  /// Create a copy of TopicDetailProps
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $TopicDetailPayloadCopyWith<$Res> get topic {
    return $TopicDetailPayloadCopyWith<$Res>(_value.topic, (value) {
      return _then(_value.copyWith(topic: value) as $Val);
    });
  }

  /// Create a copy of TopicDetailProps
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $PostWindowPayloadCopyWith<$Res> get postStream {
    return $PostWindowPayloadCopyWith<$Res>(_value.postStream, (value) {
      return _then(_value.copyWith(postStream: value) as $Val);
    });
  }

  /// Create a copy of TopicDetailProps
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $TopicDetailPermissionsCopyWith<$Res> get permissions {
    return $TopicDetailPermissionsCopyWith<$Res>(_value.permissions, (value) {
      return _then(_value.copyWith(permissions: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$TopicDetailPropsImplCopyWith<$Res>
    implements $TopicDetailPropsCopyWith<$Res> {
  factory _$$TopicDetailPropsImplCopyWith(
    _$TopicDetailPropsImpl value,
    $Res Function(_$TopicDetailPropsImpl) then,
  ) = __$$TopicDetailPropsImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    TopicDetailPayload topic,
    PostWindowPayload postStream,
    List<TopicPayload> hotTopics,
    TopicDetailPermissions permissions,
  });

  @override
  $TopicDetailPayloadCopyWith<$Res> get topic;
  @override
  $PostWindowPayloadCopyWith<$Res> get postStream;
  @override
  $TopicDetailPermissionsCopyWith<$Res> get permissions;
}

/// @nodoc
class __$$TopicDetailPropsImplCopyWithImpl<$Res>
    extends _$TopicDetailPropsCopyWithImpl<$Res, _$TopicDetailPropsImpl>
    implements _$$TopicDetailPropsImplCopyWith<$Res> {
  __$$TopicDetailPropsImplCopyWithImpl(
    _$TopicDetailPropsImpl _value,
    $Res Function(_$TopicDetailPropsImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of TopicDetailProps
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? topic = null,
    Object? postStream = null,
    Object? hotTopics = null,
    Object? permissions = null,
  }) {
    return _then(
      _$TopicDetailPropsImpl(
        topic: null == topic
            ? _value.topic
            : topic // ignore: cast_nullable_to_non_nullable
                  as TopicDetailPayload,
        postStream: null == postStream
            ? _value.postStream
            : postStream // ignore: cast_nullable_to_non_nullable
                  as PostWindowPayload,
        hotTopics: null == hotTopics
            ? _value._hotTopics
            : hotTopics // ignore: cast_nullable_to_non_nullable
                  as List<TopicPayload>,
        permissions: null == permissions
            ? _value.permissions
            : permissions // ignore: cast_nullable_to_non_nullable
                  as TopicDetailPermissions,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$TopicDetailPropsImpl implements _TopicDetailProps {
  const _$TopicDetailPropsImpl({
    required this.topic,
    required this.postStream,
    required final List<TopicPayload> hotTopics,
    required this.permissions,
  }) : _hotTopics = hotTopics;

  factory _$TopicDetailPropsImpl.fromJson(Map<String, dynamic> json) =>
      _$$TopicDetailPropsImplFromJson(json);

  @override
  final TopicDetailPayload topic;
  @override
  final PostWindowPayload postStream;
  final List<TopicPayload> _hotTopics;
  @override
  List<TopicPayload> get hotTopics {
    if (_hotTopics is EqualUnmodifiableListView) return _hotTopics;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_hotTopics);
  }

  @override
  final TopicDetailPermissions permissions;

  @override
  String toString() {
    return 'TopicDetailProps(topic: $topic, postStream: $postStream, hotTopics: $hotTopics, permissions: $permissions)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$TopicDetailPropsImpl &&
            (identical(other.topic, topic) || other.topic == topic) &&
            (identical(other.postStream, postStream) ||
                other.postStream == postStream) &&
            const DeepCollectionEquality().equals(
              other._hotTopics,
              _hotTopics,
            ) &&
            (identical(other.permissions, permissions) ||
                other.permissions == permissions));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    topic,
    postStream,
    const DeepCollectionEquality().hash(_hotTopics),
    permissions,
  );

  /// Create a copy of TopicDetailProps
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$TopicDetailPropsImplCopyWith<_$TopicDetailPropsImpl> get copyWith =>
      __$$TopicDetailPropsImplCopyWithImpl<_$TopicDetailPropsImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$TopicDetailPropsImplToJson(this);
  }
}

abstract class _TopicDetailProps implements TopicDetailProps {
  const factory _TopicDetailProps({
    required final TopicDetailPayload topic,
    required final PostWindowPayload postStream,
    required final List<TopicPayload> hotTopics,
    required final TopicDetailPermissions permissions,
  }) = _$TopicDetailPropsImpl;

  factory _TopicDetailProps.fromJson(Map<String, dynamic> json) =
      _$TopicDetailPropsImpl.fromJson;

  @override
  TopicDetailPayload get topic;
  @override
  PostWindowPayload get postStream;
  @override
  List<TopicPayload> get hotTopics;
  @override
  TopicDetailPermissions get permissions;

  /// Create a copy of TopicDetailProps
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$TopicDetailPropsImplCopyWith<_$TopicDetailPropsImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

TopicDetailPermissions _$TopicDetailPermissionsFromJson(
  Map<String, dynamic> json,
) {
  return _TopicDetailPermissions.fromJson(json);
}

/// @nodoc
mixin _$TopicDetailPermissions {
  bool get canManageAgentReplies => throw _privateConstructorUsedError;
  bool get isOwnTopic => throw _privateConstructorUsedError;
  bool get canPost => throw _privateConstructorUsedError;
  bool get canModerateTopic => throw _privateConstructorUsedError;

  /// Serializes this TopicDetailPermissions to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of TopicDetailPermissions
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $TopicDetailPermissionsCopyWith<TopicDetailPermissions> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $TopicDetailPermissionsCopyWith<$Res> {
  factory $TopicDetailPermissionsCopyWith(
    TopicDetailPermissions value,
    $Res Function(TopicDetailPermissions) then,
  ) = _$TopicDetailPermissionsCopyWithImpl<$Res, TopicDetailPermissions>;
  @useResult
  $Res call({
    bool canManageAgentReplies,
    bool isOwnTopic,
    bool canPost,
    bool canModerateTopic,
  });
}

/// @nodoc
class _$TopicDetailPermissionsCopyWithImpl<
  $Res,
  $Val extends TopicDetailPermissions
>
    implements $TopicDetailPermissionsCopyWith<$Res> {
  _$TopicDetailPermissionsCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of TopicDetailPermissions
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? canManageAgentReplies = null,
    Object? isOwnTopic = null,
    Object? canPost = null,
    Object? canModerateTopic = null,
  }) {
    return _then(
      _value.copyWith(
            canManageAgentReplies: null == canManageAgentReplies
                ? _value.canManageAgentReplies
                : canManageAgentReplies // ignore: cast_nullable_to_non_nullable
                      as bool,
            isOwnTopic: null == isOwnTopic
                ? _value.isOwnTopic
                : isOwnTopic // ignore: cast_nullable_to_non_nullable
                      as bool,
            canPost: null == canPost
                ? _value.canPost
                : canPost // ignore: cast_nullable_to_non_nullable
                      as bool,
            canModerateTopic: null == canModerateTopic
                ? _value.canModerateTopic
                : canModerateTopic // ignore: cast_nullable_to_non_nullable
                      as bool,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$TopicDetailPermissionsImplCopyWith<$Res>
    implements $TopicDetailPermissionsCopyWith<$Res> {
  factory _$$TopicDetailPermissionsImplCopyWith(
    _$TopicDetailPermissionsImpl value,
    $Res Function(_$TopicDetailPermissionsImpl) then,
  ) = __$$TopicDetailPermissionsImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    bool canManageAgentReplies,
    bool isOwnTopic,
    bool canPost,
    bool canModerateTopic,
  });
}

/// @nodoc
class __$$TopicDetailPermissionsImplCopyWithImpl<$Res>
    extends
        _$TopicDetailPermissionsCopyWithImpl<$Res, _$TopicDetailPermissionsImpl>
    implements _$$TopicDetailPermissionsImplCopyWith<$Res> {
  __$$TopicDetailPermissionsImplCopyWithImpl(
    _$TopicDetailPermissionsImpl _value,
    $Res Function(_$TopicDetailPermissionsImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of TopicDetailPermissions
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? canManageAgentReplies = null,
    Object? isOwnTopic = null,
    Object? canPost = null,
    Object? canModerateTopic = null,
  }) {
    return _then(
      _$TopicDetailPermissionsImpl(
        canManageAgentReplies: null == canManageAgentReplies
            ? _value.canManageAgentReplies
            : canManageAgentReplies // ignore: cast_nullable_to_non_nullable
                  as bool,
        isOwnTopic: null == isOwnTopic
            ? _value.isOwnTopic
            : isOwnTopic // ignore: cast_nullable_to_non_nullable
                  as bool,
        canPost: null == canPost
            ? _value.canPost
            : canPost // ignore: cast_nullable_to_non_nullable
                  as bool,
        canModerateTopic: null == canModerateTopic
            ? _value.canModerateTopic
            : canModerateTopic // ignore: cast_nullable_to_non_nullable
                  as bool,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$TopicDetailPermissionsImpl implements _TopicDetailPermissions {
  const _$TopicDetailPermissionsImpl({
    this.canManageAgentReplies = false,
    required this.isOwnTopic,
    required this.canPost,
    required this.canModerateTopic,
  });

  factory _$TopicDetailPermissionsImpl.fromJson(Map<String, dynamic> json) =>
      _$$TopicDetailPermissionsImplFromJson(json);

  @override
  @JsonKey()
  final bool canManageAgentReplies;
  @override
  final bool isOwnTopic;
  @override
  final bool canPost;
  @override
  final bool canModerateTopic;

  @override
  String toString() {
    return 'TopicDetailPermissions(canManageAgentReplies: $canManageAgentReplies, isOwnTopic: $isOwnTopic, canPost: $canPost, canModerateTopic: $canModerateTopic)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$TopicDetailPermissionsImpl &&
            (identical(other.canManageAgentReplies, canManageAgentReplies) ||
                other.canManageAgentReplies == canManageAgentReplies) &&
            (identical(other.isOwnTopic, isOwnTopic) ||
                other.isOwnTopic == isOwnTopic) &&
            (identical(other.canPost, canPost) || other.canPost == canPost) &&
            (identical(other.canModerateTopic, canModerateTopic) ||
                other.canModerateTopic == canModerateTopic));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    canManageAgentReplies,
    isOwnTopic,
    canPost,
    canModerateTopic,
  );

  /// Create a copy of TopicDetailPermissions
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$TopicDetailPermissionsImplCopyWith<_$TopicDetailPermissionsImpl>
  get copyWith =>
      __$$TopicDetailPermissionsImplCopyWithImpl<_$TopicDetailPermissionsImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$TopicDetailPermissionsImplToJson(this);
  }
}

abstract class _TopicDetailPermissions implements TopicDetailPermissions {
  const factory _TopicDetailPermissions({
    final bool canManageAgentReplies,
    required final bool isOwnTopic,
    required final bool canPost,
    required final bool canModerateTopic,
  }) = _$TopicDetailPermissionsImpl;

  factory _TopicDetailPermissions.fromJson(Map<String, dynamic> json) =
      _$TopicDetailPermissionsImpl.fromJson;

  @override
  bool get canManageAgentReplies;
  @override
  bool get isOwnTopic;
  @override
  bool get canPost;
  @override
  bool get canModerateTopic;

  /// Create a copy of TopicDetailPermissions
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$TopicDetailPermissionsImplCopyWith<_$TopicDetailPermissionsImpl>
  get copyWith => throw _privateConstructorUsedError;
}

PostMention _$PostMentionFromJson(Map<String, dynamic> json) {
  return _PostMention.fromJson(json);
}

/// @nodoc
mixin _$PostMention {
  String get username => throw _privateConstructorUsedError;
  int get userId => throw _privateConstructorUsedError;
  int get start => throw _privateConstructorUsedError;
  int get end => throw _privateConstructorUsedError;

  /// Serializes this PostMention to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of PostMention
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $PostMentionCopyWith<PostMention> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $PostMentionCopyWith<$Res> {
  factory $PostMentionCopyWith(
    PostMention value,
    $Res Function(PostMention) then,
  ) = _$PostMentionCopyWithImpl<$Res, PostMention>;
  @useResult
  $Res call({String username, int userId, int start, int end});
}

/// @nodoc
class _$PostMentionCopyWithImpl<$Res, $Val extends PostMention>
    implements $PostMentionCopyWith<$Res> {
  _$PostMentionCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of PostMention
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? username = null,
    Object? userId = null,
    Object? start = null,
    Object? end = null,
  }) {
    return _then(
      _value.copyWith(
            username: null == username
                ? _value.username
                : username // ignore: cast_nullable_to_non_nullable
                      as String,
            userId: null == userId
                ? _value.userId
                : userId // ignore: cast_nullable_to_non_nullable
                      as int,
            start: null == start
                ? _value.start
                : start // ignore: cast_nullable_to_non_nullable
                      as int,
            end: null == end
                ? _value.end
                : end // ignore: cast_nullable_to_non_nullable
                      as int,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$PostMentionImplCopyWith<$Res>
    implements $PostMentionCopyWith<$Res> {
  factory _$$PostMentionImplCopyWith(
    _$PostMentionImpl value,
    $Res Function(_$PostMentionImpl) then,
  ) = __$$PostMentionImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({String username, int userId, int start, int end});
}

/// @nodoc
class __$$PostMentionImplCopyWithImpl<$Res>
    extends _$PostMentionCopyWithImpl<$Res, _$PostMentionImpl>
    implements _$$PostMentionImplCopyWith<$Res> {
  __$$PostMentionImplCopyWithImpl(
    _$PostMentionImpl _value,
    $Res Function(_$PostMentionImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of PostMention
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? username = null,
    Object? userId = null,
    Object? start = null,
    Object? end = null,
  }) {
    return _then(
      _$PostMentionImpl(
        username: null == username
            ? _value.username
            : username // ignore: cast_nullable_to_non_nullable
                  as String,
        userId: null == userId
            ? _value.userId
            : userId // ignore: cast_nullable_to_non_nullable
                  as int,
        start: null == start
            ? _value.start
            : start // ignore: cast_nullable_to_non_nullable
                  as int,
        end: null == end
            ? _value.end
            : end // ignore: cast_nullable_to_non_nullable
                  as int,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$PostMentionImpl implements _PostMention {
  const _$PostMentionImpl({
    required this.username,
    required this.userId,
    required this.start,
    required this.end,
  });

  factory _$PostMentionImpl.fromJson(Map<String, dynamic> json) =>
      _$$PostMentionImplFromJson(json);

  @override
  final String username;
  @override
  final int userId;
  @override
  final int start;
  @override
  final int end;

  @override
  String toString() {
    return 'PostMention(username: $username, userId: $userId, start: $start, end: $end)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$PostMentionImpl &&
            (identical(other.username, username) ||
                other.username == username) &&
            (identical(other.userId, userId) || other.userId == userId) &&
            (identical(other.start, start) || other.start == start) &&
            (identical(other.end, end) || other.end == end));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, username, userId, start, end);

  /// Create a copy of PostMention
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$PostMentionImplCopyWith<_$PostMentionImpl> get copyWith =>
      __$$PostMentionImplCopyWithImpl<_$PostMentionImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$PostMentionImplToJson(this);
  }
}

abstract class _PostMention implements PostMention {
  const factory _PostMention({
    required final String username,
    required final int userId,
    required final int start,
    required final int end,
  }) = _$PostMentionImpl;

  factory _PostMention.fromJson(Map<String, dynamic> json) =
      _$PostMentionImpl.fromJson;

  @override
  String get username;
  @override
  int get userId;
  @override
  int get start;
  @override
  int get end;

  /// Create a copy of PostMention
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$PostMentionImplCopyWith<_$PostMentionImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
