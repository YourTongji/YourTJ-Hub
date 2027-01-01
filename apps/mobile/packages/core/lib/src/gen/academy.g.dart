// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'academy.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_$AcademyPersonImpl _$$AcademyPersonImplFromJson(Map<String, dynamic> json) =>
    _$AcademyPersonImpl(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String,
    );

Map<String, dynamic> _$$AcademyPersonImplToJson(_$AcademyPersonImpl instance) =>
    <String, dynamic>{'id': instance.id, 'name': instance.name};

_$AcademyStatsImpl _$$AcademyStatsImplFromJson(Map<String, dynamic> json) =>
    _$AcademyStatsImpl(
      reviews: (json['reviews'] as num).toInt(),
      ratings: (json['ratings'] as num).toInt(),
      sum: (json['sum'] as num).toInt(),
    );

Map<String, dynamic> _$$AcademyStatsImplToJson(_$AcademyStatsImpl instance) =>
    <String, dynamic>{
      'reviews': instance.reviews,
      'ratings': instance.ratings,
      'sum': instance.sum,
    };

_$AcademyIdentityImpl _$$AcademyIdentityImplFromJson(
  Map<String, dynamic> json,
) => _$AcademyIdentityImpl(
  id: (json['id'] as num).toInt(),
  title: json['title'] as String,
  creditX10: (json['creditX10'] as num?)?.toInt(),
  audience: json['audience'] as String,
);

Map<String, dynamic> _$$AcademyIdentityImplToJson(
  _$AcademyIdentityImpl instance,
) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'creditX10': instance.creditX10,
  'audience': instance.audience,
};

_$AcademyClassImpl _$$AcademyClassImplFromJson(Map<String, dynamic> json) =>
    _$AcademyClassImpl(
      sectionId: (json['sectionId'] as num).toInt(),
      batchId: (json['batchId'] as num).toInt(),
      calendarId: (json['calendarId'] as num).toInt(),
      teachingClassId: (json['teachingClassId'] as num).toInt(),
      offeringId: (json['offeringId'] as num).toInt(),
      cardId: (json['cardId'] as num).toInt(),
      code: json['code'] as String,
      newCode: json['newCode'] as String,
      classCode: json['classCode'] as String,
      displayCode: json['displayCode'] as String,
      campus: json['campus'] as String,
      faculty: json['faculty'] as String,
      term: json['term'] as String,
      assessment: json['assessment'] as String,
      language: json['language'] as String,
      schedule: json['schedule'] as String,
      teachers: (json['teachers'] as List<dynamic>)
          .map((e) => AcademyPerson.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$$AcademyClassImplToJson(_$AcademyClassImpl instance) =>
    <String, dynamic>{
      'sectionId': instance.sectionId,
      'batchId': instance.batchId,
      'calendarId': instance.calendarId,
      'teachingClassId': instance.teachingClassId,
      'offeringId': instance.offeringId,
      'cardId': instance.cardId,
      'code': instance.code,
      'newCode': instance.newCode,
      'classCode': instance.classCode,
      'displayCode': instance.displayCode,
      'campus': instance.campus,
      'faculty': instance.faculty,
      'term': instance.term,
      'assessment': instance.assessment,
      'language': instance.language,
      'schedule': instance.schedule,
      'teachers': instance.teachers,
    };

_$AcademyOptionImpl _$$AcademyOptionImplFromJson(Map<String, dynamic> json) =>
    _$AcademyOptionImpl(
      scope: json['scope'] as String,
      members: (json['members'] as List<dynamic>)
          .map((e) => AcademyPerson.fromJson(e as Map<String, dynamic>))
          .toList(),
      stats: AcademyStats.fromJson(json['stats'] as Map<String, dynamic>),
      classCount: (json['classCount'] as num).toInt(),
      classes: (json['classes'] as List<dynamic>)
          .map((e) => AcademyClass.fromJson(e as Map<String, dynamic>))
          .toList(),
      historical: json['historical'] as bool,
    );

Map<String, dynamic> _$$AcademyOptionImplToJson(_$AcademyOptionImpl instance) =>
    <String, dynamic>{
      'scope': instance.scope,
      'members': instance.members,
      'stats': instance.stats,
      'classCount': instance.classCount,
      'classes': instance.classes,
      'historical': instance.historical,
    };

_$AcademyResultImpl _$$AcademyResultImplFromJson(Map<String, dynamic> json) =>
    _$AcademyResultImpl(
      id: (json['id'] as num).toInt(),
      title: json['title'] as String,
      creditX10: (json['creditX10'] as num?)?.toInt(),
      audience: json['audience'] as String,
      stats: AcademyStats.fromJson(json['stats'] as Map<String, dynamic>),
      options: (json['options'] as List<dynamic>)
          .map((e) => AcademyOption.fromJson(e as Map<String, dynamic>))
          .toList(),
      related: (json['related'] as List<dynamic>)
          .map((e) => AcademyIdentity.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$$AcademyResultImplToJson(_$AcademyResultImpl instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'creditX10': instance.creditX10,
      'audience': instance.audience,
      'stats': instance.stats,
      'options': instance.options,
      'related': instance.related,
    };

_$AcademyPageImpl _$$AcademyPageImplFromJson(Map<String, dynamic> json) =>
    _$AcademyPageImpl(
      version: (json['version'] as num).toInt(),
      calendarId: (json['calendarId'] as num).toInt(),
      total: (json['total'] as num).toInt(),
      items: (json['items'] as List<dynamic>)
          .map((e) => AcademyResult.fromJson(e as Map<String, dynamic>))
          .toList(),
    );

Map<String, dynamic> _$$AcademyPageImplToJson(_$AcademyPageImpl instance) =>
    <String, dynamic>{
      'version': instance.version,
      'calendarId': instance.calendarId,
      'total': instance.total,
      'items': instance.items,
    };

_$AcademySelectionImpl _$$AcademySelectionImplFromJson(
  Map<String, dynamic> json,
) => _$AcademySelectionImpl(
  sectionId: (json['sectionId'] as num).toInt(),
  batchId: (json['batchId'] as num).toInt(),
  scope: json['scope'] as String,
  teacherId: (json['teacherId'] as num?)?.toInt(),
);

Map<String, dynamic> _$$AcademySelectionImplToJson(
  _$AcademySelectionImpl instance,
) => <String, dynamic>{
  'sectionId': instance.sectionId,
  'batchId': instance.batchId,
  'scope': instance.scope,
  'teacherId': instance.teacherId,
};
