import 'package:freezed_annotation/freezed_annotation.dart';

part 'academy.freezed.dart';
part 'academy.g.dart';

@freezed
abstract class AcademyPerson with _$AcademyPerson {
  const factory AcademyPerson({required int id, required String name}) =
      _AcademyPerson;

  factory AcademyPerson.fromJson(Map<String, dynamic> json) =>
      _$AcademyPersonFromJson(json);
}

@freezed
abstract class AcademyStats with _$AcademyStats {
  const factory AcademyStats({
    required int reviews,
    required int ratings,
    required int sum,
  }) = _AcademyStats;

  factory AcademyStats.fromJson(Map<String, dynamic> json) =>
      _$AcademyStatsFromJson(json);
}

@freezed
abstract class AcademyIdentity with _$AcademyIdentity {
  const factory AcademyIdentity({
    required int id,
    required String title,
    int? creditX10,
    required String audience,
  }) = _AcademyIdentity;

  factory AcademyIdentity.fromJson(Map<String, dynamic> json) =>
      _$AcademyIdentityFromJson(json);
}

@freezed
abstract class AcademyClass with _$AcademyClass {
  const factory AcademyClass({
    required int sectionId,
    required int batchId,
    required int calendarId,
    required int teachingClassId,
    required int offeringId,
    required int cardId,
    required String code,
    required String newCode,
    required String classCode,
    required String displayCode,
    required String campus,
    required String faculty,
    required String term,
    required String assessment,
    required String language,
    required String schedule,
    required List<AcademyPerson> teachers,
  }) = _AcademyClass;

  factory AcademyClass.fromJson(Map<String, dynamic> json) =>
      _$AcademyClassFromJson(json);
}

@freezed
abstract class AcademyOption with _$AcademyOption {
  const factory AcademyOption({
    required String scope,
    required List<AcademyPerson> members,
    required AcademyStats stats,
    required int classCount,
    required List<AcademyClass> classes,
    required bool historical,
  }) = _AcademyOption;

  factory AcademyOption.fromJson(Map<String, dynamic> json) =>
      _$AcademyOptionFromJson(json);
}

@freezed
abstract class AcademyResult with _$AcademyResult {
  const factory AcademyResult({
    required int id,
    required String title,
    int? creditX10,
    required String audience,
    required AcademyStats stats,
    required List<AcademyOption> options,
    required List<AcademyIdentity> related,
  }) = _AcademyResult;

  factory AcademyResult.fromJson(Map<String, dynamic> json) =>
      _$AcademyResultFromJson(json);
}

@freezed
abstract class AcademyPage with _$AcademyPage {
  const factory AcademyPage({
    required int version,
    required int calendarId,
    required int total,
    required List<AcademyResult> items,
  }) = _AcademyPage;

  factory AcademyPage.fromJson(Map<String, dynamic> json) =>
      _$AcademyPageFromJson(json);
}

@Freezed(toJson: false)
abstract class AcademySelection with _$AcademySelection {
  const AcademySelection._();

  const factory AcademySelection({
    required int sectionId,
    required int batchId,
    required String scope,
    int? teacherId,
  }) = _AcademySelection;

  // The API accepts an absent teacherId for team/course, never a null one.
  Map<String, dynamic> toJson() => {
    'sectionId': sectionId,
    'batchId': batchId,
    'scope': scope,
    'teacherId': ?teacherId,
  };

  factory AcademySelection.fromJson(Map<String, dynamic> json) =>
      _$AcademySelectionFromJson(json);
}
