// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'academy.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

T _$identity<T>(T value) => value;

final _privateConstructorUsedError = UnsupportedError(
  'It seems like you constructed your class using `MyClass._()`. This constructor is only meant to be used by freezed and you are not supposed to need it nor use it.\nPlease check the documentation here for more information: https://github.com/rrousselGit/freezed#adding-getters-and-methods-to-our-models',
);

AcademyPerson _$AcademyPersonFromJson(Map<String, dynamic> json) {
  return _AcademyPerson.fromJson(json);
}

/// @nodoc
mixin _$AcademyPerson {
  int get id => throw _privateConstructorUsedError;
  String get name => throw _privateConstructorUsedError;

  /// Serializes this AcademyPerson to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AcademyPerson
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AcademyPersonCopyWith<AcademyPerson> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AcademyPersonCopyWith<$Res> {
  factory $AcademyPersonCopyWith(
    AcademyPerson value,
    $Res Function(AcademyPerson) then,
  ) = _$AcademyPersonCopyWithImpl<$Res, AcademyPerson>;
  @useResult
  $Res call({int id, String name});
}

/// @nodoc
class _$AcademyPersonCopyWithImpl<$Res, $Val extends AcademyPerson>
    implements $AcademyPersonCopyWith<$Res> {
  _$AcademyPersonCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AcademyPerson
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({Object? id = null, Object? name = null}) {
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
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$AcademyPersonImplCopyWith<$Res>
    implements $AcademyPersonCopyWith<$Res> {
  factory _$$AcademyPersonImplCopyWith(
    _$AcademyPersonImpl value,
    $Res Function(_$AcademyPersonImpl) then,
  ) = __$$AcademyPersonImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({int id, String name});
}

/// @nodoc
class __$$AcademyPersonImplCopyWithImpl<$Res>
    extends _$AcademyPersonCopyWithImpl<$Res, _$AcademyPersonImpl>
    implements _$$AcademyPersonImplCopyWith<$Res> {
  __$$AcademyPersonImplCopyWithImpl(
    _$AcademyPersonImpl _value,
    $Res Function(_$AcademyPersonImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of AcademyPerson
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({Object? id = null, Object? name = null}) {
    return _then(
      _$AcademyPersonImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        name: null == name
            ? _value.name
            : name // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$AcademyPersonImpl implements _AcademyPerson {
  const _$AcademyPersonImpl({required this.id, required this.name});

  factory _$AcademyPersonImpl.fromJson(Map<String, dynamic> json) =>
      _$$AcademyPersonImplFromJson(json);

  @override
  final int id;
  @override
  final String name;

  @override
  String toString() {
    return 'AcademyPerson(id: $id, name: $name)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AcademyPersonImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.name, name) || other.name == name));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, id, name);

  /// Create a copy of AcademyPerson
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AcademyPersonImplCopyWith<_$AcademyPersonImpl> get copyWith =>
      __$$AcademyPersonImplCopyWithImpl<_$AcademyPersonImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$AcademyPersonImplToJson(this);
  }
}

abstract class _AcademyPerson implements AcademyPerson {
  const factory _AcademyPerson({
    required final int id,
    required final String name,
  }) = _$AcademyPersonImpl;

  factory _AcademyPerson.fromJson(Map<String, dynamic> json) =
      _$AcademyPersonImpl.fromJson;

  @override
  int get id;
  @override
  String get name;

  /// Create a copy of AcademyPerson
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AcademyPersonImplCopyWith<_$AcademyPersonImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

AcademyStats _$AcademyStatsFromJson(Map<String, dynamic> json) {
  return _AcademyStats.fromJson(json);
}

/// @nodoc
mixin _$AcademyStats {
  int get reviews => throw _privateConstructorUsedError;
  int get ratings => throw _privateConstructorUsedError;
  int get sum => throw _privateConstructorUsedError;

  /// Serializes this AcademyStats to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AcademyStats
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AcademyStatsCopyWith<AcademyStats> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AcademyStatsCopyWith<$Res> {
  factory $AcademyStatsCopyWith(
    AcademyStats value,
    $Res Function(AcademyStats) then,
  ) = _$AcademyStatsCopyWithImpl<$Res, AcademyStats>;
  @useResult
  $Res call({int reviews, int ratings, int sum});
}

/// @nodoc
class _$AcademyStatsCopyWithImpl<$Res, $Val extends AcademyStats>
    implements $AcademyStatsCopyWith<$Res> {
  _$AcademyStatsCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AcademyStats
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? reviews = null,
    Object? ratings = null,
    Object? sum = null,
  }) {
    return _then(
      _value.copyWith(
            reviews: null == reviews
                ? _value.reviews
                : reviews // ignore: cast_nullable_to_non_nullable
                      as int,
            ratings: null == ratings
                ? _value.ratings
                : ratings // ignore: cast_nullable_to_non_nullable
                      as int,
            sum: null == sum
                ? _value.sum
                : sum // ignore: cast_nullable_to_non_nullable
                      as int,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$AcademyStatsImplCopyWith<$Res>
    implements $AcademyStatsCopyWith<$Res> {
  factory _$$AcademyStatsImplCopyWith(
    _$AcademyStatsImpl value,
    $Res Function(_$AcademyStatsImpl) then,
  ) = __$$AcademyStatsImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({int reviews, int ratings, int sum});
}

/// @nodoc
class __$$AcademyStatsImplCopyWithImpl<$Res>
    extends _$AcademyStatsCopyWithImpl<$Res, _$AcademyStatsImpl>
    implements _$$AcademyStatsImplCopyWith<$Res> {
  __$$AcademyStatsImplCopyWithImpl(
    _$AcademyStatsImpl _value,
    $Res Function(_$AcademyStatsImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of AcademyStats
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? reviews = null,
    Object? ratings = null,
    Object? sum = null,
  }) {
    return _then(
      _$AcademyStatsImpl(
        reviews: null == reviews
            ? _value.reviews
            : reviews // ignore: cast_nullable_to_non_nullable
                  as int,
        ratings: null == ratings
            ? _value.ratings
            : ratings // ignore: cast_nullable_to_non_nullable
                  as int,
        sum: null == sum
            ? _value.sum
            : sum // ignore: cast_nullable_to_non_nullable
                  as int,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$AcademyStatsImpl implements _AcademyStats {
  const _$AcademyStatsImpl({
    required this.reviews,
    required this.ratings,
    required this.sum,
  });

  factory _$AcademyStatsImpl.fromJson(Map<String, dynamic> json) =>
      _$$AcademyStatsImplFromJson(json);

  @override
  final int reviews;
  @override
  final int ratings;
  @override
  final int sum;

  @override
  String toString() {
    return 'AcademyStats(reviews: $reviews, ratings: $ratings, sum: $sum)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AcademyStatsImpl &&
            (identical(other.reviews, reviews) || other.reviews == reviews) &&
            (identical(other.ratings, ratings) || other.ratings == ratings) &&
            (identical(other.sum, sum) || other.sum == sum));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, reviews, ratings, sum);

  /// Create a copy of AcademyStats
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AcademyStatsImplCopyWith<_$AcademyStatsImpl> get copyWith =>
      __$$AcademyStatsImplCopyWithImpl<_$AcademyStatsImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$AcademyStatsImplToJson(this);
  }
}

abstract class _AcademyStats implements AcademyStats {
  const factory _AcademyStats({
    required final int reviews,
    required final int ratings,
    required final int sum,
  }) = _$AcademyStatsImpl;

  factory _AcademyStats.fromJson(Map<String, dynamic> json) =
      _$AcademyStatsImpl.fromJson;

  @override
  int get reviews;
  @override
  int get ratings;
  @override
  int get sum;

  /// Create a copy of AcademyStats
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AcademyStatsImplCopyWith<_$AcademyStatsImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

AcademyIdentity _$AcademyIdentityFromJson(Map<String, dynamic> json) {
  return _AcademyIdentity.fromJson(json);
}

/// @nodoc
mixin _$AcademyIdentity {
  int get id => throw _privateConstructorUsedError;
  String get title => throw _privateConstructorUsedError;
  int? get creditX10 => throw _privateConstructorUsedError;
  String get audience => throw _privateConstructorUsedError;

  /// Serializes this AcademyIdentity to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AcademyIdentity
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AcademyIdentityCopyWith<AcademyIdentity> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AcademyIdentityCopyWith<$Res> {
  factory $AcademyIdentityCopyWith(
    AcademyIdentity value,
    $Res Function(AcademyIdentity) then,
  ) = _$AcademyIdentityCopyWithImpl<$Res, AcademyIdentity>;
  @useResult
  $Res call({int id, String title, int? creditX10, String audience});
}

/// @nodoc
class _$AcademyIdentityCopyWithImpl<$Res, $Val extends AcademyIdentity>
    implements $AcademyIdentityCopyWith<$Res> {
  _$AcademyIdentityCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AcademyIdentity
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? title = null,
    Object? creditX10 = freezed,
    Object? audience = null,
  }) {
    return _then(
      _value.copyWith(
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            title: null == title
                ? _value.title
                : title // ignore: cast_nullable_to_non_nullable
                      as String,
            creditX10: freezed == creditX10
                ? _value.creditX10
                : creditX10 // ignore: cast_nullable_to_non_nullable
                      as int?,
            audience: null == audience
                ? _value.audience
                : audience // ignore: cast_nullable_to_non_nullable
                      as String,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$AcademyIdentityImplCopyWith<$Res>
    implements $AcademyIdentityCopyWith<$Res> {
  factory _$$AcademyIdentityImplCopyWith(
    _$AcademyIdentityImpl value,
    $Res Function(_$AcademyIdentityImpl) then,
  ) = __$$AcademyIdentityImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({int id, String title, int? creditX10, String audience});
}

/// @nodoc
class __$$AcademyIdentityImplCopyWithImpl<$Res>
    extends _$AcademyIdentityCopyWithImpl<$Res, _$AcademyIdentityImpl>
    implements _$$AcademyIdentityImplCopyWith<$Res> {
  __$$AcademyIdentityImplCopyWithImpl(
    _$AcademyIdentityImpl _value,
    $Res Function(_$AcademyIdentityImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of AcademyIdentity
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? title = null,
    Object? creditX10 = freezed,
    Object? audience = null,
  }) {
    return _then(
      _$AcademyIdentityImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        title: null == title
            ? _value.title
            : title // ignore: cast_nullable_to_non_nullable
                  as String,
        creditX10: freezed == creditX10
            ? _value.creditX10
            : creditX10 // ignore: cast_nullable_to_non_nullable
                  as int?,
        audience: null == audience
            ? _value.audience
            : audience // ignore: cast_nullable_to_non_nullable
                  as String,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$AcademyIdentityImpl implements _AcademyIdentity {
  const _$AcademyIdentityImpl({
    required this.id,
    required this.title,
    this.creditX10,
    required this.audience,
  });

  factory _$AcademyIdentityImpl.fromJson(Map<String, dynamic> json) =>
      _$$AcademyIdentityImplFromJson(json);

  @override
  final int id;
  @override
  final String title;
  @override
  final int? creditX10;
  @override
  final String audience;

  @override
  String toString() {
    return 'AcademyIdentity(id: $id, title: $title, creditX10: $creditX10, audience: $audience)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AcademyIdentityImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.creditX10, creditX10) ||
                other.creditX10 == creditX10) &&
            (identical(other.audience, audience) ||
                other.audience == audience));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(runtimeType, id, title, creditX10, audience);

  /// Create a copy of AcademyIdentity
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AcademyIdentityImplCopyWith<_$AcademyIdentityImpl> get copyWith =>
      __$$AcademyIdentityImplCopyWithImpl<_$AcademyIdentityImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$AcademyIdentityImplToJson(this);
  }
}

abstract class _AcademyIdentity implements AcademyIdentity {
  const factory _AcademyIdentity({
    required final int id,
    required final String title,
    final int? creditX10,
    required final String audience,
  }) = _$AcademyIdentityImpl;

  factory _AcademyIdentity.fromJson(Map<String, dynamic> json) =
      _$AcademyIdentityImpl.fromJson;

  @override
  int get id;
  @override
  String get title;
  @override
  int? get creditX10;
  @override
  String get audience;

  /// Create a copy of AcademyIdentity
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AcademyIdentityImplCopyWith<_$AcademyIdentityImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

AcademyClass _$AcademyClassFromJson(Map<String, dynamic> json) {
  return _AcademyClass.fromJson(json);
}

/// @nodoc
mixin _$AcademyClass {
  int get sectionId => throw _privateConstructorUsedError;
  int get batchId => throw _privateConstructorUsedError;
  int get calendarId => throw _privateConstructorUsedError;
  int get teachingClassId => throw _privateConstructorUsedError;
  int get offeringId => throw _privateConstructorUsedError;
  int get cardId => throw _privateConstructorUsedError;
  String get code => throw _privateConstructorUsedError;
  String get newCode => throw _privateConstructorUsedError;
  String get classCode => throw _privateConstructorUsedError;
  String get displayCode => throw _privateConstructorUsedError;
  String get campus => throw _privateConstructorUsedError;
  String get faculty => throw _privateConstructorUsedError;
  String get term => throw _privateConstructorUsedError;
  String get assessment => throw _privateConstructorUsedError;
  String get language => throw _privateConstructorUsedError;
  String get schedule => throw _privateConstructorUsedError;
  List<AcademyPerson> get teachers => throw _privateConstructorUsedError;

  /// Serializes this AcademyClass to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AcademyClass
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AcademyClassCopyWith<AcademyClass> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AcademyClassCopyWith<$Res> {
  factory $AcademyClassCopyWith(
    AcademyClass value,
    $Res Function(AcademyClass) then,
  ) = _$AcademyClassCopyWithImpl<$Res, AcademyClass>;
  @useResult
  $Res call({
    int sectionId,
    int batchId,
    int calendarId,
    int teachingClassId,
    int offeringId,
    int cardId,
    String code,
    String newCode,
    String classCode,
    String displayCode,
    String campus,
    String faculty,
    String term,
    String assessment,
    String language,
    String schedule,
    List<AcademyPerson> teachers,
  });
}

/// @nodoc
class _$AcademyClassCopyWithImpl<$Res, $Val extends AcademyClass>
    implements $AcademyClassCopyWith<$Res> {
  _$AcademyClassCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AcademyClass
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? sectionId = null,
    Object? batchId = null,
    Object? calendarId = null,
    Object? teachingClassId = null,
    Object? offeringId = null,
    Object? cardId = null,
    Object? code = null,
    Object? newCode = null,
    Object? classCode = null,
    Object? displayCode = null,
    Object? campus = null,
    Object? faculty = null,
    Object? term = null,
    Object? assessment = null,
    Object? language = null,
    Object? schedule = null,
    Object? teachers = null,
  }) {
    return _then(
      _value.copyWith(
            sectionId: null == sectionId
                ? _value.sectionId
                : sectionId // ignore: cast_nullable_to_non_nullable
                      as int,
            batchId: null == batchId
                ? _value.batchId
                : batchId // ignore: cast_nullable_to_non_nullable
                      as int,
            calendarId: null == calendarId
                ? _value.calendarId
                : calendarId // ignore: cast_nullable_to_non_nullable
                      as int,
            teachingClassId: null == teachingClassId
                ? _value.teachingClassId
                : teachingClassId // ignore: cast_nullable_to_non_nullable
                      as int,
            offeringId: null == offeringId
                ? _value.offeringId
                : offeringId // ignore: cast_nullable_to_non_nullable
                      as int,
            cardId: null == cardId
                ? _value.cardId
                : cardId // ignore: cast_nullable_to_non_nullable
                      as int,
            code: null == code
                ? _value.code
                : code // ignore: cast_nullable_to_non_nullable
                      as String,
            newCode: null == newCode
                ? _value.newCode
                : newCode // ignore: cast_nullable_to_non_nullable
                      as String,
            classCode: null == classCode
                ? _value.classCode
                : classCode // ignore: cast_nullable_to_non_nullable
                      as String,
            displayCode: null == displayCode
                ? _value.displayCode
                : displayCode // ignore: cast_nullable_to_non_nullable
                      as String,
            campus: null == campus
                ? _value.campus
                : campus // ignore: cast_nullable_to_non_nullable
                      as String,
            faculty: null == faculty
                ? _value.faculty
                : faculty // ignore: cast_nullable_to_non_nullable
                      as String,
            term: null == term
                ? _value.term
                : term // ignore: cast_nullable_to_non_nullable
                      as String,
            assessment: null == assessment
                ? _value.assessment
                : assessment // ignore: cast_nullable_to_non_nullable
                      as String,
            language: null == language
                ? _value.language
                : language // ignore: cast_nullable_to_non_nullable
                      as String,
            schedule: null == schedule
                ? _value.schedule
                : schedule // ignore: cast_nullable_to_non_nullable
                      as String,
            teachers: null == teachers
                ? _value.teachers
                : teachers // ignore: cast_nullable_to_non_nullable
                      as List<AcademyPerson>,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$AcademyClassImplCopyWith<$Res>
    implements $AcademyClassCopyWith<$Res> {
  factory _$$AcademyClassImplCopyWith(
    _$AcademyClassImpl value,
    $Res Function(_$AcademyClassImpl) then,
  ) = __$$AcademyClassImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    int sectionId,
    int batchId,
    int calendarId,
    int teachingClassId,
    int offeringId,
    int cardId,
    String code,
    String newCode,
    String classCode,
    String displayCode,
    String campus,
    String faculty,
    String term,
    String assessment,
    String language,
    String schedule,
    List<AcademyPerson> teachers,
  });
}

/// @nodoc
class __$$AcademyClassImplCopyWithImpl<$Res>
    extends _$AcademyClassCopyWithImpl<$Res, _$AcademyClassImpl>
    implements _$$AcademyClassImplCopyWith<$Res> {
  __$$AcademyClassImplCopyWithImpl(
    _$AcademyClassImpl _value,
    $Res Function(_$AcademyClassImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of AcademyClass
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? sectionId = null,
    Object? batchId = null,
    Object? calendarId = null,
    Object? teachingClassId = null,
    Object? offeringId = null,
    Object? cardId = null,
    Object? code = null,
    Object? newCode = null,
    Object? classCode = null,
    Object? displayCode = null,
    Object? campus = null,
    Object? faculty = null,
    Object? term = null,
    Object? assessment = null,
    Object? language = null,
    Object? schedule = null,
    Object? teachers = null,
  }) {
    return _then(
      _$AcademyClassImpl(
        sectionId: null == sectionId
            ? _value.sectionId
            : sectionId // ignore: cast_nullable_to_non_nullable
                  as int,
        batchId: null == batchId
            ? _value.batchId
            : batchId // ignore: cast_nullable_to_non_nullable
                  as int,
        calendarId: null == calendarId
            ? _value.calendarId
            : calendarId // ignore: cast_nullable_to_non_nullable
                  as int,
        teachingClassId: null == teachingClassId
            ? _value.teachingClassId
            : teachingClassId // ignore: cast_nullable_to_non_nullable
                  as int,
        offeringId: null == offeringId
            ? _value.offeringId
            : offeringId // ignore: cast_nullable_to_non_nullable
                  as int,
        cardId: null == cardId
            ? _value.cardId
            : cardId // ignore: cast_nullable_to_non_nullable
                  as int,
        code: null == code
            ? _value.code
            : code // ignore: cast_nullable_to_non_nullable
                  as String,
        newCode: null == newCode
            ? _value.newCode
            : newCode // ignore: cast_nullable_to_non_nullable
                  as String,
        classCode: null == classCode
            ? _value.classCode
            : classCode // ignore: cast_nullable_to_non_nullable
                  as String,
        displayCode: null == displayCode
            ? _value.displayCode
            : displayCode // ignore: cast_nullable_to_non_nullable
                  as String,
        campus: null == campus
            ? _value.campus
            : campus // ignore: cast_nullable_to_non_nullable
                  as String,
        faculty: null == faculty
            ? _value.faculty
            : faculty // ignore: cast_nullable_to_non_nullable
                  as String,
        term: null == term
            ? _value.term
            : term // ignore: cast_nullable_to_non_nullable
                  as String,
        assessment: null == assessment
            ? _value.assessment
            : assessment // ignore: cast_nullable_to_non_nullable
                  as String,
        language: null == language
            ? _value.language
            : language // ignore: cast_nullable_to_non_nullable
                  as String,
        schedule: null == schedule
            ? _value.schedule
            : schedule // ignore: cast_nullable_to_non_nullable
                  as String,
        teachers: null == teachers
            ? _value._teachers
            : teachers // ignore: cast_nullable_to_non_nullable
                  as List<AcademyPerson>,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$AcademyClassImpl implements _AcademyClass {
  const _$AcademyClassImpl({
    required this.sectionId,
    required this.batchId,
    required this.calendarId,
    required this.teachingClassId,
    required this.offeringId,
    required this.cardId,
    required this.code,
    required this.newCode,
    required this.classCode,
    required this.displayCode,
    required this.campus,
    required this.faculty,
    required this.term,
    required this.assessment,
    required this.language,
    required this.schedule,
    required final List<AcademyPerson> teachers,
  }) : _teachers = teachers;

  factory _$AcademyClassImpl.fromJson(Map<String, dynamic> json) =>
      _$$AcademyClassImplFromJson(json);

  @override
  final int sectionId;
  @override
  final int batchId;
  @override
  final int calendarId;
  @override
  final int teachingClassId;
  @override
  final int offeringId;
  @override
  final int cardId;
  @override
  final String code;
  @override
  final String newCode;
  @override
  final String classCode;
  @override
  final String displayCode;
  @override
  final String campus;
  @override
  final String faculty;
  @override
  final String term;
  @override
  final String assessment;
  @override
  final String language;
  @override
  final String schedule;
  final List<AcademyPerson> _teachers;
  @override
  List<AcademyPerson> get teachers {
    if (_teachers is EqualUnmodifiableListView) return _teachers;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_teachers);
  }

  @override
  String toString() {
    return 'AcademyClass(sectionId: $sectionId, batchId: $batchId, calendarId: $calendarId, teachingClassId: $teachingClassId, offeringId: $offeringId, cardId: $cardId, code: $code, newCode: $newCode, classCode: $classCode, displayCode: $displayCode, campus: $campus, faculty: $faculty, term: $term, assessment: $assessment, language: $language, schedule: $schedule, teachers: $teachers)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AcademyClassImpl &&
            (identical(other.sectionId, sectionId) ||
                other.sectionId == sectionId) &&
            (identical(other.batchId, batchId) || other.batchId == batchId) &&
            (identical(other.calendarId, calendarId) ||
                other.calendarId == calendarId) &&
            (identical(other.teachingClassId, teachingClassId) ||
                other.teachingClassId == teachingClassId) &&
            (identical(other.offeringId, offeringId) ||
                other.offeringId == offeringId) &&
            (identical(other.cardId, cardId) || other.cardId == cardId) &&
            (identical(other.code, code) || other.code == code) &&
            (identical(other.newCode, newCode) || other.newCode == newCode) &&
            (identical(other.classCode, classCode) ||
                other.classCode == classCode) &&
            (identical(other.displayCode, displayCode) ||
                other.displayCode == displayCode) &&
            (identical(other.campus, campus) || other.campus == campus) &&
            (identical(other.faculty, faculty) || other.faculty == faculty) &&
            (identical(other.term, term) || other.term == term) &&
            (identical(other.assessment, assessment) ||
                other.assessment == assessment) &&
            (identical(other.language, language) ||
                other.language == language) &&
            (identical(other.schedule, schedule) ||
                other.schedule == schedule) &&
            const DeepCollectionEquality().equals(other._teachers, _teachers));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    sectionId,
    batchId,
    calendarId,
    teachingClassId,
    offeringId,
    cardId,
    code,
    newCode,
    classCode,
    displayCode,
    campus,
    faculty,
    term,
    assessment,
    language,
    schedule,
    const DeepCollectionEquality().hash(_teachers),
  );

  /// Create a copy of AcademyClass
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AcademyClassImplCopyWith<_$AcademyClassImpl> get copyWith =>
      __$$AcademyClassImplCopyWithImpl<_$AcademyClassImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$AcademyClassImplToJson(this);
  }
}

abstract class _AcademyClass implements AcademyClass {
  const factory _AcademyClass({
    required final int sectionId,
    required final int batchId,
    required final int calendarId,
    required final int teachingClassId,
    required final int offeringId,
    required final int cardId,
    required final String code,
    required final String newCode,
    required final String classCode,
    required final String displayCode,
    required final String campus,
    required final String faculty,
    required final String term,
    required final String assessment,
    required final String language,
    required final String schedule,
    required final List<AcademyPerson> teachers,
  }) = _$AcademyClassImpl;

  factory _AcademyClass.fromJson(Map<String, dynamic> json) =
      _$AcademyClassImpl.fromJson;

  @override
  int get sectionId;
  @override
  int get batchId;
  @override
  int get calendarId;
  @override
  int get teachingClassId;
  @override
  int get offeringId;
  @override
  int get cardId;
  @override
  String get code;
  @override
  String get newCode;
  @override
  String get classCode;
  @override
  String get displayCode;
  @override
  String get campus;
  @override
  String get faculty;
  @override
  String get term;
  @override
  String get assessment;
  @override
  String get language;
  @override
  String get schedule;
  @override
  List<AcademyPerson> get teachers;

  /// Create a copy of AcademyClass
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AcademyClassImplCopyWith<_$AcademyClassImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

AcademyOption _$AcademyOptionFromJson(Map<String, dynamic> json) {
  return _AcademyOption.fromJson(json);
}

/// @nodoc
mixin _$AcademyOption {
  String get scope => throw _privateConstructorUsedError;
  List<AcademyPerson> get members => throw _privateConstructorUsedError;
  AcademyStats get stats => throw _privateConstructorUsedError;
  int get classCount => throw _privateConstructorUsedError;
  List<AcademyClass> get classes => throw _privateConstructorUsedError;
  bool get historical => throw _privateConstructorUsedError;

  /// Serializes this AcademyOption to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AcademyOption
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AcademyOptionCopyWith<AcademyOption> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AcademyOptionCopyWith<$Res> {
  factory $AcademyOptionCopyWith(
    AcademyOption value,
    $Res Function(AcademyOption) then,
  ) = _$AcademyOptionCopyWithImpl<$Res, AcademyOption>;
  @useResult
  $Res call({
    String scope,
    List<AcademyPerson> members,
    AcademyStats stats,
    int classCount,
    List<AcademyClass> classes,
    bool historical,
  });

  $AcademyStatsCopyWith<$Res> get stats;
}

/// @nodoc
class _$AcademyOptionCopyWithImpl<$Res, $Val extends AcademyOption>
    implements $AcademyOptionCopyWith<$Res> {
  _$AcademyOptionCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AcademyOption
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? scope = null,
    Object? members = null,
    Object? stats = null,
    Object? classCount = null,
    Object? classes = null,
    Object? historical = null,
  }) {
    return _then(
      _value.copyWith(
            scope: null == scope
                ? _value.scope
                : scope // ignore: cast_nullable_to_non_nullable
                      as String,
            members: null == members
                ? _value.members
                : members // ignore: cast_nullable_to_non_nullable
                      as List<AcademyPerson>,
            stats: null == stats
                ? _value.stats
                : stats // ignore: cast_nullable_to_non_nullable
                      as AcademyStats,
            classCount: null == classCount
                ? _value.classCount
                : classCount // ignore: cast_nullable_to_non_nullable
                      as int,
            classes: null == classes
                ? _value.classes
                : classes // ignore: cast_nullable_to_non_nullable
                      as List<AcademyClass>,
            historical: null == historical
                ? _value.historical
                : historical // ignore: cast_nullable_to_non_nullable
                      as bool,
          )
          as $Val,
    );
  }

  /// Create a copy of AcademyOption
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $AcademyStatsCopyWith<$Res> get stats {
    return $AcademyStatsCopyWith<$Res>(_value.stats, (value) {
      return _then(_value.copyWith(stats: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$AcademyOptionImplCopyWith<$Res>
    implements $AcademyOptionCopyWith<$Res> {
  factory _$$AcademyOptionImplCopyWith(
    _$AcademyOptionImpl value,
    $Res Function(_$AcademyOptionImpl) then,
  ) = __$$AcademyOptionImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    String scope,
    List<AcademyPerson> members,
    AcademyStats stats,
    int classCount,
    List<AcademyClass> classes,
    bool historical,
  });

  @override
  $AcademyStatsCopyWith<$Res> get stats;
}

/// @nodoc
class __$$AcademyOptionImplCopyWithImpl<$Res>
    extends _$AcademyOptionCopyWithImpl<$Res, _$AcademyOptionImpl>
    implements _$$AcademyOptionImplCopyWith<$Res> {
  __$$AcademyOptionImplCopyWithImpl(
    _$AcademyOptionImpl _value,
    $Res Function(_$AcademyOptionImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of AcademyOption
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? scope = null,
    Object? members = null,
    Object? stats = null,
    Object? classCount = null,
    Object? classes = null,
    Object? historical = null,
  }) {
    return _then(
      _$AcademyOptionImpl(
        scope: null == scope
            ? _value.scope
            : scope // ignore: cast_nullable_to_non_nullable
                  as String,
        members: null == members
            ? _value._members
            : members // ignore: cast_nullable_to_non_nullable
                  as List<AcademyPerson>,
        stats: null == stats
            ? _value.stats
            : stats // ignore: cast_nullable_to_non_nullable
                  as AcademyStats,
        classCount: null == classCount
            ? _value.classCount
            : classCount // ignore: cast_nullable_to_non_nullable
                  as int,
        classes: null == classes
            ? _value._classes
            : classes // ignore: cast_nullable_to_non_nullable
                  as List<AcademyClass>,
        historical: null == historical
            ? _value.historical
            : historical // ignore: cast_nullable_to_non_nullable
                  as bool,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$AcademyOptionImpl implements _AcademyOption {
  const _$AcademyOptionImpl({
    required this.scope,
    required final List<AcademyPerson> members,
    required this.stats,
    required this.classCount,
    required final List<AcademyClass> classes,
    required this.historical,
  }) : _members = members,
       _classes = classes;

  factory _$AcademyOptionImpl.fromJson(Map<String, dynamic> json) =>
      _$$AcademyOptionImplFromJson(json);

  @override
  final String scope;
  final List<AcademyPerson> _members;
  @override
  List<AcademyPerson> get members {
    if (_members is EqualUnmodifiableListView) return _members;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_members);
  }

  @override
  final AcademyStats stats;
  @override
  final int classCount;
  final List<AcademyClass> _classes;
  @override
  List<AcademyClass> get classes {
    if (_classes is EqualUnmodifiableListView) return _classes;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_classes);
  }

  @override
  final bool historical;

  @override
  String toString() {
    return 'AcademyOption(scope: $scope, members: $members, stats: $stats, classCount: $classCount, classes: $classes, historical: $historical)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AcademyOptionImpl &&
            (identical(other.scope, scope) || other.scope == scope) &&
            const DeepCollectionEquality().equals(other._members, _members) &&
            (identical(other.stats, stats) || other.stats == stats) &&
            (identical(other.classCount, classCount) ||
                other.classCount == classCount) &&
            const DeepCollectionEquality().equals(other._classes, _classes) &&
            (identical(other.historical, historical) ||
                other.historical == historical));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    scope,
    const DeepCollectionEquality().hash(_members),
    stats,
    classCount,
    const DeepCollectionEquality().hash(_classes),
    historical,
  );

  /// Create a copy of AcademyOption
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AcademyOptionImplCopyWith<_$AcademyOptionImpl> get copyWith =>
      __$$AcademyOptionImplCopyWithImpl<_$AcademyOptionImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$AcademyOptionImplToJson(this);
  }
}

abstract class _AcademyOption implements AcademyOption {
  const factory _AcademyOption({
    required final String scope,
    required final List<AcademyPerson> members,
    required final AcademyStats stats,
    required final int classCount,
    required final List<AcademyClass> classes,
    required final bool historical,
  }) = _$AcademyOptionImpl;

  factory _AcademyOption.fromJson(Map<String, dynamic> json) =
      _$AcademyOptionImpl.fromJson;

  @override
  String get scope;
  @override
  List<AcademyPerson> get members;
  @override
  AcademyStats get stats;
  @override
  int get classCount;
  @override
  List<AcademyClass> get classes;
  @override
  bool get historical;

  /// Create a copy of AcademyOption
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AcademyOptionImplCopyWith<_$AcademyOptionImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

AcademyResult _$AcademyResultFromJson(Map<String, dynamic> json) {
  return _AcademyResult.fromJson(json);
}

/// @nodoc
mixin _$AcademyResult {
  int get id => throw _privateConstructorUsedError;
  String get title => throw _privateConstructorUsedError;
  int? get creditX10 => throw _privateConstructorUsedError;
  String get audience => throw _privateConstructorUsedError;
  AcademyStats get stats => throw _privateConstructorUsedError;
  List<AcademyOption> get options => throw _privateConstructorUsedError;
  List<AcademyIdentity> get related => throw _privateConstructorUsedError;

  /// Serializes this AcademyResult to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AcademyResult
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AcademyResultCopyWith<AcademyResult> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AcademyResultCopyWith<$Res> {
  factory $AcademyResultCopyWith(
    AcademyResult value,
    $Res Function(AcademyResult) then,
  ) = _$AcademyResultCopyWithImpl<$Res, AcademyResult>;
  @useResult
  $Res call({
    int id,
    String title,
    int? creditX10,
    String audience,
    AcademyStats stats,
    List<AcademyOption> options,
    List<AcademyIdentity> related,
  });

  $AcademyStatsCopyWith<$Res> get stats;
}

/// @nodoc
class _$AcademyResultCopyWithImpl<$Res, $Val extends AcademyResult>
    implements $AcademyResultCopyWith<$Res> {
  _$AcademyResultCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AcademyResult
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? title = null,
    Object? creditX10 = freezed,
    Object? audience = null,
    Object? stats = null,
    Object? options = null,
    Object? related = null,
  }) {
    return _then(
      _value.copyWith(
            id: null == id
                ? _value.id
                : id // ignore: cast_nullable_to_non_nullable
                      as int,
            title: null == title
                ? _value.title
                : title // ignore: cast_nullable_to_non_nullable
                      as String,
            creditX10: freezed == creditX10
                ? _value.creditX10
                : creditX10 // ignore: cast_nullable_to_non_nullable
                      as int?,
            audience: null == audience
                ? _value.audience
                : audience // ignore: cast_nullable_to_non_nullable
                      as String,
            stats: null == stats
                ? _value.stats
                : stats // ignore: cast_nullable_to_non_nullable
                      as AcademyStats,
            options: null == options
                ? _value.options
                : options // ignore: cast_nullable_to_non_nullable
                      as List<AcademyOption>,
            related: null == related
                ? _value.related
                : related // ignore: cast_nullable_to_non_nullable
                      as List<AcademyIdentity>,
          )
          as $Val,
    );
  }

  /// Create a copy of AcademyResult
  /// with the given fields replaced by the non-null parameter values.
  @override
  @pragma('vm:prefer-inline')
  $AcademyStatsCopyWith<$Res> get stats {
    return $AcademyStatsCopyWith<$Res>(_value.stats, (value) {
      return _then(_value.copyWith(stats: value) as $Val);
    });
  }
}

/// @nodoc
abstract class _$$AcademyResultImplCopyWith<$Res>
    implements $AcademyResultCopyWith<$Res> {
  factory _$$AcademyResultImplCopyWith(
    _$AcademyResultImpl value,
    $Res Function(_$AcademyResultImpl) then,
  ) = __$$AcademyResultImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    int id,
    String title,
    int? creditX10,
    String audience,
    AcademyStats stats,
    List<AcademyOption> options,
    List<AcademyIdentity> related,
  });

  @override
  $AcademyStatsCopyWith<$Res> get stats;
}

/// @nodoc
class __$$AcademyResultImplCopyWithImpl<$Res>
    extends _$AcademyResultCopyWithImpl<$Res, _$AcademyResultImpl>
    implements _$$AcademyResultImplCopyWith<$Res> {
  __$$AcademyResultImplCopyWithImpl(
    _$AcademyResultImpl _value,
    $Res Function(_$AcademyResultImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of AcademyResult
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? id = null,
    Object? title = null,
    Object? creditX10 = freezed,
    Object? audience = null,
    Object? stats = null,
    Object? options = null,
    Object? related = null,
  }) {
    return _then(
      _$AcademyResultImpl(
        id: null == id
            ? _value.id
            : id // ignore: cast_nullable_to_non_nullable
                  as int,
        title: null == title
            ? _value.title
            : title // ignore: cast_nullable_to_non_nullable
                  as String,
        creditX10: freezed == creditX10
            ? _value.creditX10
            : creditX10 // ignore: cast_nullable_to_non_nullable
                  as int?,
        audience: null == audience
            ? _value.audience
            : audience // ignore: cast_nullable_to_non_nullable
                  as String,
        stats: null == stats
            ? _value.stats
            : stats // ignore: cast_nullable_to_non_nullable
                  as AcademyStats,
        options: null == options
            ? _value._options
            : options // ignore: cast_nullable_to_non_nullable
                  as List<AcademyOption>,
        related: null == related
            ? _value._related
            : related // ignore: cast_nullable_to_non_nullable
                  as List<AcademyIdentity>,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$AcademyResultImpl implements _AcademyResult {
  const _$AcademyResultImpl({
    required this.id,
    required this.title,
    this.creditX10,
    required this.audience,
    required this.stats,
    required final List<AcademyOption> options,
    required final List<AcademyIdentity> related,
  }) : _options = options,
       _related = related;

  factory _$AcademyResultImpl.fromJson(Map<String, dynamic> json) =>
      _$$AcademyResultImplFromJson(json);

  @override
  final int id;
  @override
  final String title;
  @override
  final int? creditX10;
  @override
  final String audience;
  @override
  final AcademyStats stats;
  final List<AcademyOption> _options;
  @override
  List<AcademyOption> get options {
    if (_options is EqualUnmodifiableListView) return _options;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_options);
  }

  final List<AcademyIdentity> _related;
  @override
  List<AcademyIdentity> get related {
    if (_related is EqualUnmodifiableListView) return _related;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_related);
  }

  @override
  String toString() {
    return 'AcademyResult(id: $id, title: $title, creditX10: $creditX10, audience: $audience, stats: $stats, options: $options, related: $related)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AcademyResultImpl &&
            (identical(other.id, id) || other.id == id) &&
            (identical(other.title, title) || other.title == title) &&
            (identical(other.creditX10, creditX10) ||
                other.creditX10 == creditX10) &&
            (identical(other.audience, audience) ||
                other.audience == audience) &&
            (identical(other.stats, stats) || other.stats == stats) &&
            const DeepCollectionEquality().equals(other._options, _options) &&
            const DeepCollectionEquality().equals(other._related, _related));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    id,
    title,
    creditX10,
    audience,
    stats,
    const DeepCollectionEquality().hash(_options),
    const DeepCollectionEquality().hash(_related),
  );

  /// Create a copy of AcademyResult
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AcademyResultImplCopyWith<_$AcademyResultImpl> get copyWith =>
      __$$AcademyResultImplCopyWithImpl<_$AcademyResultImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$AcademyResultImplToJson(this);
  }
}

abstract class _AcademyResult implements AcademyResult {
  const factory _AcademyResult({
    required final int id,
    required final String title,
    final int? creditX10,
    required final String audience,
    required final AcademyStats stats,
    required final List<AcademyOption> options,
    required final List<AcademyIdentity> related,
  }) = _$AcademyResultImpl;

  factory _AcademyResult.fromJson(Map<String, dynamic> json) =
      _$AcademyResultImpl.fromJson;

  @override
  int get id;
  @override
  String get title;
  @override
  int? get creditX10;
  @override
  String get audience;
  @override
  AcademyStats get stats;
  @override
  List<AcademyOption> get options;
  @override
  List<AcademyIdentity> get related;

  /// Create a copy of AcademyResult
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AcademyResultImplCopyWith<_$AcademyResultImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

AcademyPage _$AcademyPageFromJson(Map<String, dynamic> json) {
  return _AcademyPage.fromJson(json);
}

/// @nodoc
mixin _$AcademyPage {
  int get version => throw _privateConstructorUsedError;
  int get calendarId => throw _privateConstructorUsedError;
  int get total => throw _privateConstructorUsedError;
  List<AcademyResult> get items => throw _privateConstructorUsedError;

  /// Serializes this AcademyPage to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AcademyPage
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AcademyPageCopyWith<AcademyPage> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AcademyPageCopyWith<$Res> {
  factory $AcademyPageCopyWith(
    AcademyPage value,
    $Res Function(AcademyPage) then,
  ) = _$AcademyPageCopyWithImpl<$Res, AcademyPage>;
  @useResult
  $Res call({
    int version,
    int calendarId,
    int total,
    List<AcademyResult> items,
  });
}

/// @nodoc
class _$AcademyPageCopyWithImpl<$Res, $Val extends AcademyPage>
    implements $AcademyPageCopyWith<$Res> {
  _$AcademyPageCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AcademyPage
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? version = null,
    Object? calendarId = null,
    Object? total = null,
    Object? items = null,
  }) {
    return _then(
      _value.copyWith(
            version: null == version
                ? _value.version
                : version // ignore: cast_nullable_to_non_nullable
                      as int,
            calendarId: null == calendarId
                ? _value.calendarId
                : calendarId // ignore: cast_nullable_to_non_nullable
                      as int,
            total: null == total
                ? _value.total
                : total // ignore: cast_nullable_to_non_nullable
                      as int,
            items: null == items
                ? _value.items
                : items // ignore: cast_nullable_to_non_nullable
                      as List<AcademyResult>,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$AcademyPageImplCopyWith<$Res>
    implements $AcademyPageCopyWith<$Res> {
  factory _$$AcademyPageImplCopyWith(
    _$AcademyPageImpl value,
    $Res Function(_$AcademyPageImpl) then,
  ) = __$$AcademyPageImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({
    int version,
    int calendarId,
    int total,
    List<AcademyResult> items,
  });
}

/// @nodoc
class __$$AcademyPageImplCopyWithImpl<$Res>
    extends _$AcademyPageCopyWithImpl<$Res, _$AcademyPageImpl>
    implements _$$AcademyPageImplCopyWith<$Res> {
  __$$AcademyPageImplCopyWithImpl(
    _$AcademyPageImpl _value,
    $Res Function(_$AcademyPageImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of AcademyPage
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? version = null,
    Object? calendarId = null,
    Object? total = null,
    Object? items = null,
  }) {
    return _then(
      _$AcademyPageImpl(
        version: null == version
            ? _value.version
            : version // ignore: cast_nullable_to_non_nullable
                  as int,
        calendarId: null == calendarId
            ? _value.calendarId
            : calendarId // ignore: cast_nullable_to_non_nullable
                  as int,
        total: null == total
            ? _value.total
            : total // ignore: cast_nullable_to_non_nullable
                  as int,
        items: null == items
            ? _value._items
            : items // ignore: cast_nullable_to_non_nullable
                  as List<AcademyResult>,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$AcademyPageImpl implements _AcademyPage {
  const _$AcademyPageImpl({
    required this.version,
    required this.calendarId,
    required this.total,
    required final List<AcademyResult> items,
  }) : _items = items;

  factory _$AcademyPageImpl.fromJson(Map<String, dynamic> json) =>
      _$$AcademyPageImplFromJson(json);

  @override
  final int version;
  @override
  final int calendarId;
  @override
  final int total;
  final List<AcademyResult> _items;
  @override
  List<AcademyResult> get items {
    if (_items is EqualUnmodifiableListView) return _items;
    // ignore: implicit_dynamic_type
    return EqualUnmodifiableListView(_items);
  }

  @override
  String toString() {
    return 'AcademyPage(version: $version, calendarId: $calendarId, total: $total, items: $items)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AcademyPageImpl &&
            (identical(other.version, version) || other.version == version) &&
            (identical(other.calendarId, calendarId) ||
                other.calendarId == calendarId) &&
            (identical(other.total, total) || other.total == total) &&
            const DeepCollectionEquality().equals(other._items, _items));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode => Object.hash(
    runtimeType,
    version,
    calendarId,
    total,
    const DeepCollectionEquality().hash(_items),
  );

  /// Create a copy of AcademyPage
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AcademyPageImplCopyWith<_$AcademyPageImpl> get copyWith =>
      __$$AcademyPageImplCopyWithImpl<_$AcademyPageImpl>(this, _$identity);

  @override
  Map<String, dynamic> toJson() {
    return _$$AcademyPageImplToJson(this);
  }
}

abstract class _AcademyPage implements AcademyPage {
  const factory _AcademyPage({
    required final int version,
    required final int calendarId,
    required final int total,
    required final List<AcademyResult> items,
  }) = _$AcademyPageImpl;

  factory _AcademyPage.fromJson(Map<String, dynamic> json) =
      _$AcademyPageImpl.fromJson;

  @override
  int get version;
  @override
  int get calendarId;
  @override
  int get total;
  @override
  List<AcademyResult> get items;

  /// Create a copy of AcademyPage
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AcademyPageImplCopyWith<_$AcademyPageImpl> get copyWith =>
      throw _privateConstructorUsedError;
}

AcademySelection _$AcademySelectionFromJson(Map<String, dynamic> json) {
  return _AcademySelection.fromJson(json);
}

/// @nodoc
mixin _$AcademySelection {
  int get sectionId => throw _privateConstructorUsedError;
  int get batchId => throw _privateConstructorUsedError;
  String get scope => throw _privateConstructorUsedError;
  int? get teacherId => throw _privateConstructorUsedError;

  /// Serializes this AcademySelection to a JSON map.
  Map<String, dynamic> toJson() => throw _privateConstructorUsedError;

  /// Create a copy of AcademySelection
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  $AcademySelectionCopyWith<AcademySelection> get copyWith =>
      throw _privateConstructorUsedError;
}

/// @nodoc
abstract class $AcademySelectionCopyWith<$Res> {
  factory $AcademySelectionCopyWith(
    AcademySelection value,
    $Res Function(AcademySelection) then,
  ) = _$AcademySelectionCopyWithImpl<$Res, AcademySelection>;
  @useResult
  $Res call({int sectionId, int batchId, String scope, int? teacherId});
}

/// @nodoc
class _$AcademySelectionCopyWithImpl<$Res, $Val extends AcademySelection>
    implements $AcademySelectionCopyWith<$Res> {
  _$AcademySelectionCopyWithImpl(this._value, this._then);

  // ignore: unused_field
  final $Val _value;
  // ignore: unused_field
  final $Res Function($Val) _then;

  /// Create a copy of AcademySelection
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? sectionId = null,
    Object? batchId = null,
    Object? scope = null,
    Object? teacherId = freezed,
  }) {
    return _then(
      _value.copyWith(
            sectionId: null == sectionId
                ? _value.sectionId
                : sectionId // ignore: cast_nullable_to_non_nullable
                      as int,
            batchId: null == batchId
                ? _value.batchId
                : batchId // ignore: cast_nullable_to_non_nullable
                      as int,
            scope: null == scope
                ? _value.scope
                : scope // ignore: cast_nullable_to_non_nullable
                      as String,
            teacherId: freezed == teacherId
                ? _value.teacherId
                : teacherId // ignore: cast_nullable_to_non_nullable
                      as int?,
          )
          as $Val,
    );
  }
}

/// @nodoc
abstract class _$$AcademySelectionImplCopyWith<$Res>
    implements $AcademySelectionCopyWith<$Res> {
  factory _$$AcademySelectionImplCopyWith(
    _$AcademySelectionImpl value,
    $Res Function(_$AcademySelectionImpl) then,
  ) = __$$AcademySelectionImplCopyWithImpl<$Res>;
  @override
  @useResult
  $Res call({int sectionId, int batchId, String scope, int? teacherId});
}

/// @nodoc
class __$$AcademySelectionImplCopyWithImpl<$Res>
    extends _$AcademySelectionCopyWithImpl<$Res, _$AcademySelectionImpl>
    implements _$$AcademySelectionImplCopyWith<$Res> {
  __$$AcademySelectionImplCopyWithImpl(
    _$AcademySelectionImpl _value,
    $Res Function(_$AcademySelectionImpl) _then,
  ) : super(_value, _then);

  /// Create a copy of AcademySelection
  /// with the given fields replaced by the non-null parameter values.
  @pragma('vm:prefer-inline')
  @override
  $Res call({
    Object? sectionId = null,
    Object? batchId = null,
    Object? scope = null,
    Object? teacherId = freezed,
  }) {
    return _then(
      _$AcademySelectionImpl(
        sectionId: null == sectionId
            ? _value.sectionId
            : sectionId // ignore: cast_nullable_to_non_nullable
                  as int,
        batchId: null == batchId
            ? _value.batchId
            : batchId // ignore: cast_nullable_to_non_nullable
                  as int,
        scope: null == scope
            ? _value.scope
            : scope // ignore: cast_nullable_to_non_nullable
                  as String,
        teacherId: freezed == teacherId
            ? _value.teacherId
            : teacherId // ignore: cast_nullable_to_non_nullable
                  as int?,
      ),
    );
  }
}

/// @nodoc
@JsonSerializable()
class _$AcademySelectionImpl implements _AcademySelection {
  const _$AcademySelectionImpl({
    required this.sectionId,
    required this.batchId,
    required this.scope,
    this.teacherId,
  });

  factory _$AcademySelectionImpl.fromJson(Map<String, dynamic> json) =>
      _$$AcademySelectionImplFromJson(json);

  @override
  final int sectionId;
  @override
  final int batchId;
  @override
  final String scope;
  @override
  final int? teacherId;

  @override
  String toString() {
    return 'AcademySelection(sectionId: $sectionId, batchId: $batchId, scope: $scope, teacherId: $teacherId)';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other.runtimeType == runtimeType &&
            other is _$AcademySelectionImpl &&
            (identical(other.sectionId, sectionId) ||
                other.sectionId == sectionId) &&
            (identical(other.batchId, batchId) || other.batchId == batchId) &&
            (identical(other.scope, scope) || other.scope == scope) &&
            (identical(other.teacherId, teacherId) ||
                other.teacherId == teacherId));
  }

  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  int get hashCode =>
      Object.hash(runtimeType, sectionId, batchId, scope, teacherId);

  /// Create a copy of AcademySelection
  /// with the given fields replaced by the non-null parameter values.
  @JsonKey(includeFromJson: false, includeToJson: false)
  @override
  @pragma('vm:prefer-inline')
  _$$AcademySelectionImplCopyWith<_$AcademySelectionImpl> get copyWith =>
      __$$AcademySelectionImplCopyWithImpl<_$AcademySelectionImpl>(
        this,
        _$identity,
      );

  @override
  Map<String, dynamic> toJson() {
    return _$$AcademySelectionImplToJson(this);
  }
}

abstract class _AcademySelection implements AcademySelection {
  const factory _AcademySelection({
    required final int sectionId,
    required final int batchId,
    required final String scope,
    final int? teacherId,
  }) = _$AcademySelectionImpl;

  factory _AcademySelection.fromJson(Map<String, dynamic> json) =
      _$AcademySelectionImpl.fromJson;

  @override
  int get sectionId;
  @override
  int get batchId;
  @override
  String get scope;
  @override
  int? get teacherId;

  /// Create a copy of AcademySelection
  /// with the given fields replaced by the non-null parameter values.
  @override
  @JsonKey(includeFromJson: false, includeToJson: false)
  _$$AcademySelectionImplCopyWith<_$AcademySelectionImpl> get copyWith =>
      throw _privateConstructorUsedError;
}
