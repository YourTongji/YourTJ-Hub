// 排课器（PK 课表）状态：v2 多方案 + 容忍式冲突（web useScheduleStore.ts 的
// 移动端移植）。持久化键与 web 完全一致（pk.plans / pk.activePlanId /
// pk.majorSelected / pk.weekView / pk.updateTime / goose:scheduleConfigCollapsed；
// 另有 pk.syncedAt 方案云同步时钟，issue #537），
// schema 与 web localStorage 可互相携带。派生数据（occupied / 网格 / 冲突 /
// 统计）一律不持久化，每次变更由纯函数重建。
//
// 冲突语义（容忍式，web 同款）：加课总是成功，冲突在入表后派生标注
// （课表 ⚠ / 统计计数），不再弹窗阻断。同基础课号换班 = 隐式替换，不报冲突。
// 移动端没有 web 的「保存课表」步骤：选班即 status=2 并立刻上表，刷新不丢。
import 'dart:async';
import 'schedule_grid.dart';
export 'schedule_grid.dart';
import 'dart:convert';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import '../providers.dart';
import '../local/writing_store.dart';
import '../storage/user_work_database.dart';

/// 配置区折叠记忆键（web CONFIG_COLLAPSED_STORAGE_KEY，原始 '1'/'0'）。
const String kScheduleConfigCollapsedKey = 'goose:scheduleConfigCollapsed';

/// 持久化键（web STORAGE_KEYS 同键）。
abstract final class ScheduleStorageKeys {
  static const String plans = 'pk.plans';
  static const String activePlanId = 'pk.activePlanId';
  static const String majorSelected = 'pk.majorSelected';
  static const String weekView = 'pk.weekView';
  static const String updateTime = 'pk.updateTime';

  /// 云端方案快照同步时钟（服务端 updatedAt 原文；issue #537）。
  static const String syncedAt = 'pk.syncedAt';
  static const String configCollapsed = kScheduleConfigCollapsedKey;
}

/// 课程班级状态（web COURSE_STATUS 同值；status 为前端持久化字段）。
abstract final class CourseStatus {
  static const int unselected = 0;
  static const int staged = 1;
  static const int selected = 2;

  static bool arranged(int status) => status == staged || status == selected;
}

/// 方案数量上限（web MAX_PLANS）。
const int kMaxPlans = 10;

/// 本地方案数据变更回调（模块级注入：schedule_sync 控制器在创建时绑定，
/// store 因此不直接依赖网络层，测试亦可替换）。
/// 仅本地写入路径触发；云端整包采用（applyingRemote 守卫）绝不触发。
void Function()? scheduleLocalPlansChanged;

/// 当前方案统计（web stats() 同口径）。
class ScheduleStats {
  const ScheduleStats({
    required this.courseCount,
    required this.totalCredit,
    required this.totalHours,
    required this.conflictCount,
  });

  final int courseCount;
  final double totalCredit;
  final int totalHours;
  final int conflictCount;
}

/// 加课结果（可编辑时容忍式 added=true；配置提交期间拒绝新修改；
/// conflicts 为入表前与已占课程的冲突，
/// 同基础课号换班不计）。
class StageCourseResult {
  const StageCourseResult({required this.added, required this.conflicts});

  final bool added;
  final List<PkConflictItem> conflicts;
}

/// 排课器整体状态。
class ScheduleState {
  const ScheduleState({
    required this.majorSelected,
    required this.plans,
    required this.activePlanId,
    required this.weekView,
    required this.isConfigCollapsed,
    required this.updateTime,
    required this.latestUpdateTime,
    required this.occupied,
    required this.grid,
    required this.stats,
  });

  final PkMajorSelection majorSelected;
  final List<PkPlan> plans;
  final String activePlanId;
  final PkWeekView weekView;
  final bool isConfigCollapsed;

  /// 最近一次成功同步到本地数据的日期（YYYY-MM-DD；持久化 pk.updateTime）。
  final String updateTime;

  /// P11 查询到的服务器最新同步日期（会话内，不持久化）。
  final String latestUpdateTime;

  /// occupied 12×7 占用表（含 custom: 伪课号；冲突派生/周次判断同源）。
  final List<List<List<PkOccupyCell>>> occupied;

  /// 课表网格（按 weekView 过滤后重建）。
  final ScheduleGridData grid;

  final ScheduleStats stats;

  ScheduleState copyWith({
    PkMajorSelection? majorSelected,
    List<PkPlan>? plans,
    String? activePlanId,
    PkWeekView? weekView,
    bool? isConfigCollapsed,
    String? updateTime,
    String? latestUpdateTime,
    List<List<List<PkOccupyCell>>>? occupied,
    ScheduleGridData? grid,
    ScheduleStats? stats,
  }) {
    return ScheduleState(
      majorSelected: majorSelected ?? this.majorSelected,
      plans: plans ?? this.plans,
      activePlanId: activePlanId ?? this.activePlanId,
      weekView: weekView ?? this.weekView,
      isConfigCollapsed: isConfigCollapsed ?? this.isConfigCollapsed,
      updateTime: updateTime ?? this.updateTime,
      latestUpdateTime: latestUpdateTime ?? this.latestUpdateTime,
      occupied: occupied ?? this.occupied,
      grid: grid ?? this.grid,
      stats: stats ?? this.stats,
    );
  }
}

/// 默认方案名回退（l10n 由页面注入前使用；与 zh ARB schedulePlanN 一致）。
String _fallbackPlanName(int index) => '方案 $index';

/// 排课器 Notifier。
///
/// 使用方先调用 [initialize]（绑定方案名文案并异步从事务数据库
/// 恢复），再 await [ready]；测试可在构造时注入 [planNameOf] 后直接 await
/// [ready]。持久化写入排入内部队列，[flush] 等待全部落盘（测试确定性用）。
class ScheduleStoreNotifier extends StateNotifier<ScheduleState> {
  int get planLimit => _limit?.call() ?? kMaxPlans;
  final int Function()? _limit;

  ScheduleStoreNotifier({
    int Function()? currentLimit,
    String Function(int index)? planNameOf,
    UserWorkDatabase? database,
    this.site = 'https://local.invalid',
  }) : _limit = currentLimit,
       _database = database ?? UserWorkDatabase.instance,
       _databaseGeneration = (database ?? UserWorkDatabase.instance).generation,
       _planNameOf = planNameOf ?? _fallbackPlanName,
       super(
         ScheduleState(
           majorSelected: PkMajorSelection(),
           plans: <PkPlan>[],
           activePlanId: '',
           weekView: PkWeekView(),
           isConfigCollapsed: false,
           updateTime: '',
           latestUpdateTime: '',
           occupied: createEmptyOccupied(),
           grid: _emptyGrid(),
           stats: const ScheduleStats(
             courseCount: 0,
             totalCredit: 0,
             totalHours: 0,
             conflictCount: 0,
           ),
         ),
       ) {
    _initial = _initialize();
  }

  String Function(int index) _planNameOf;
  SharedPreferences? _prefs;
  final UserWorkDatabase _database;
  final int _databaseGeneration;
  final String site;
  int _owner = 0;
  String get _scope => writingScope(site, _owner);
  Map<String, String> _values = {};
  bool _loaded = false;
  final persistenceError = ValueNotifier<Object?>(null);

  /// While changing the global configuration, plan commands and synchronization
  /// must wait: no old-context snapshot may follow the committed replacement.
  final configurationSaving = ValueNotifier<bool>(false);
  Completer<void>? _configurationCompletion;
  int _configurationRevision = 0;
  int get configurationRevision => _configurationRevision;
  bool get isChangingConfiguration => configurationSaving.value;
  Future<void> get configurationSettled =>
      _configurationCompletion?.future ?? Future.value();
  late final Future<void> _initial;
  Future<void>? _writeQueue;

  bool _applyingRemote = false;
  String _syncedAt = '';
  bool _syncDirty = false;
  int _syncSeq = 0;
  int _nowMs() => DateTime.now().millisecondsSinceEpoch;

  /// 初始化完成（恢复持久化状态后 resolve）。
  Future<void> get ready => _initial;

  /// 等待全部持久化写入完成（测试确定性）。
  Future<void> get flush => _writeQueue ?? Future.value();

  /// 更换方案默认名文案生成器（页面在首次渲染前绑定 l10n）。
  void setPlanNaming(String Function(int index) planNameOf) {
    _planNameOf = planNameOf;
  }

  Future<void> _initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _values = await _database.readDomain(_scope, 'schedule');
      _loaded = true;
    } catch (error) {
      // Keep durable data untouched when its store cannot be read.
      if (mounted) persistenceError.value = error;
    }
    _restoreValues();
  }

  void _restoreValues() {
    if (!mounted) return;
    _loadFrom({
      ..._values,
      if (_prefs?.getString(kScheduleConfigCollapsedKey)
          case final String value)
        kScheduleConfigCollapsedKey: value,
    });
    _syncedAt = _values[ScheduleStorageKeys.syncedAt] ?? '';
    _syncDirty = _values['pk.syncDirty'] == '1';
    _rebuild();
  }

  Map<String, String> _snapshotValues([
    ScheduleState? snapshot,
    Map<String, String>? base,
  ]) {
    final current = snapshot ?? state;
    return {
      ...(base ?? _values),
      ScheduleStorageKeys.plans: jsonEncode(
        current.plans.map((p) => p.toJson()).toList(),
      ),
      ScheduleStorageKeys.activePlanId: jsonEncode(current.activePlanId),
      ScheduleStorageKeys.majorSelected: jsonEncode(
        current.majorSelected.toJson(),
      ),
      ScheduleStorageKeys.weekView: jsonEncode({
        'week': current.weekView.week,
        'useCurrent': current.weekView.useCurrent,
      }),
      ScheduleStorageKeys.updateTime: jsonEncode(current.updateTime),
    };
  }

  Future<void> _enqueue(Future<void> Function() action) {
    final next =
        _writeQueue?.then((_) => action()) ?? Future<void>.sync(action);
    late final Future<void> completion;
    completion = next.whenComplete(() {
      if (identical(_writeQueue, completion)) _writeQueue = null;
    });
    _writeQueue = completion;
    return completion;
  }

  Future<bool> _saveValues(
    Map<String, String> values, {
    String? scope,
    bool Function()? canWrite,
    bool configurationCommit = false,
  }) {
    if (isChangingConfiguration && !configurationCommit) {
      return Future.value(false);
    }
    final target = scope ?? _scope;
    final copy = Map<String, String>.of(values);
    var saved = false;
    final pending = _enqueue(() async {
      try {
        if (!_loaded) throw StateError('Local work is unavailable');
        await _database.writeBatch(
          target,
          'schedule',
          copy,
          generation: _databaseGeneration,
          isCurrent: canWrite,
        );
        saved = true;
        if (mounted) persistenceError.value = null;
      } catch (error) {
        if (mounted) persistenceError.value = error;
      }
    });
    return pending.then((_) => saved);
  }

  void _persist(String key, String value) {
    if (isChangingConfiguration) {
      return;
    }
    if (key == kScheduleConfigCollapsedKey) {
      unawaited(
        _enqueue(() async {
          try {
            if (!await (_prefs?.setString(key, value) ?? Future.value(false))) {
              throw StateError('Preference could not be saved');
            }
          } catch (error) {
            if (mounted) persistenceError.value = error;
          }
        }),
      );
      return;
    }
    _values[key] = value;
    _values = _snapshotValues();
    unawaited(_saveValues(_values));
  }

  void _persistPlanData() {
    if (isChangingConfiguration) {
      return;
    }
    _values = _snapshotValues();
    unawaited(_saveValues(_values));
    if (!_applyingRemote) scheduleLocalPlansChanged?.call();
  }

  /// Switch only among origin/account namespaces. Legacy plans without an
  /// origin remain quarantined and require a separate explicit recovery flow.
  Future<bool> activateOwner(int owner, {bool Function()? canWrite}) async {
    await ready;
    await configurationSettled;
    await flush;
    if (canWrite != null && !canWrite()) return false;
    if (_owner == owner) return _loaded;
    try {
      final values = await _database.readDomain(
        writingScope(site, owner),
        'schedule',
      );
      if (canWrite != null && !canWrite()) return false;
      // A new account may explicitly adopt current site's guest work.
      if (values.isEmpty && _owner == 0) return _loaded;
      _owner = owner;
      _values = values;
      _loaded = true;
      _restoreValues();
      return true;
    } catch (error) {
      if (mounted) persistenceError.value = error;
      return false;
    }
  }

  Future<Map<String, String>> readRecoveryArchive({int? owner}) => _database
      .readDomain(writingScope(site, owner ?? _owner), 'schedule-recovery');

  Future<Map<String, String>> readUnassignedLegacyPlans() =>
      _database.readDomain('legacy-unassigned', 'schedule-legacy');

  bool get storageReady => _loaded;
  Future<void> retryPersistence() async {
    await configurationSettled;
    if (!_loaded) {
      await _initialize();
      return;
    }
    await _saveValues(_snapshotValues());
  }

  Future<bool> restoreUnassignedLegacyPlans({
    required int owner,
    bool Function()? canWrite,
  }) async {
    await ready;
    await configurationSettled;
    await flush;
    if (!_loaded || (canWrite != null && !canWrite())) return false;
    try {
      await _database.recoverLegacySchedule(
        writingScope(site, owner),
        owner,
        generation: _databaseGeneration,
        isCurrent: canWrite,
      );
      final values = await _database.readDomain(
        writingScope(site, owner),
        'schedule',
      );
      if (canWrite != null && !canWrite()) return false;
      _owner = owner;
      _values = values;
      _restoreValues();
      return true;
    } catch (error) {
      if (mounted) persistenceError.value = error;
      return false;
    }
  }

  @override
  void dispose() {
    if (!mounted) return;
    persistenceError.dispose();
    configurationSaving.dispose();
    super.dispose();
  }

  // ---- 加载 / 消毒 ----

  /// 从事务快照恢复；损坏数据按 web sanitize* 语义丢弃/回退。
  /// 旧偏好由 UserWorkDatabase 隔离迁移，经明确确认后才导入当前作用域。
  void _loadFrom(Map<String, String> prefs) {
    PkMajorSelection majorSelected = PkMajorSelection();
    final String? majorRaw = prefs[ScheduleStorageKeys.majorSelected];
    if (majorRaw != null) {
      final Object? decoded = _tryJsonDecode(majorRaw);
      if (decoded is Map<String, dynamic>) {
        majorSelected = _sanitizeMajorSelection(decoded);
      }
    }

    List<PkPlan> plans = <PkPlan>[];
    final String? plansRaw = prefs[ScheduleStorageKeys.plans];
    if (plansRaw != null) {
      final Object? decoded = _tryJsonDecode(plansRaw);
      if (decoded is List<dynamic>) {
        plans = decoded
            .map(_sanitizePlan)
            .where((plan) => plan != null)
            .cast<PkPlan>()
            .toList();
      }
    }
    if (plans.isEmpty) {
      plans = <PkPlan>[_createEmptyPlan(_planNameOf(1))];
    }

    String activePlanId = '';
    final String? activeRaw = prefs[ScheduleStorageKeys.activePlanId];
    if (activeRaw != null) {
      final Object? decoded = _tryJsonDecode(activeRaw);
      if (decoded is String && plans.any((p) => p.id == decoded)) {
        activePlanId = decoded;
      }
    }
    if (activePlanId.isEmpty) activePlanId = plans.first.id;

    PkWeekView weekView = PkWeekView();
    final String? weekRaw = prefs[ScheduleStorageKeys.weekView];
    if (weekRaw != null) {
      final Object? decoded = _tryJsonDecode(weekRaw);
      if (decoded is Map<String, dynamic>) {
        weekView = _sanitizeWeekView(decoded) ?? PkWeekView();
      }
    }

    bool isConfigCollapsed =
        majorSelected.calendarId != null &&
        majorSelected.grade != null &&
        majorSelected.major != null;
    final String? collapsedRaw = prefs[ScheduleStorageKeys.configCollapsed];
    if (collapsedRaw == '1') {
      isConfigCollapsed = true;
    } else if (collapsedRaw == '0') {
      isConfigCollapsed = false;
    }

    String updateTime = '';
    final String? updateRaw = prefs[ScheduleStorageKeys.updateTime];
    if (updateRaw != null) {
      final Object? decoded = _tryJsonDecode(updateRaw);
      if (decoded is String) updateTime = decoded;
    }

    state = state.copyWith(
      majorSelected: majorSelected,
      plans: plans,
      activePlanId: activePlanId,
      weekView: weekView,
      isConfigCollapsed: isConfigCollapsed,
      updateTime: updateTime,
    );
  }

  Object? _tryJsonDecode(String raw) {
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  PkMajorSelection _sanitizeMajorSelection(Map<String, dynamic> json) {
    return PkMajorSelection(
      calendarId: json['calendarId'] is num
          ? (json['calendarId'] as num).toInt()
          : null,
      grade: json['grade'] is num ? (json['grade'] as num).toInt() : null,
      major: json['major'] is String ? json['major'] as String : null,
      majorName: json['majorName'] is String
          ? json['majorName'] as String
          : null,
    );
  }

  PkPlan? _sanitizePlan(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final String id = raw['id'] is String ? raw['id'] as String : '';
    final String name = raw['name'] is String ? raw['name'] as String : '';
    final int createdAt = raw['createdAt'] is num
        ? (raw['createdAt'] as num).toInt()
        : 0;
    if (id.isEmpty) return null;
    return PkPlan(
      id: id,
      name: name.trim().isEmpty ? _planNameOf(1) : name.trim(),
      createdAt: createdAt != 0 ? createdAt : _nowMs(),
      stagedCourses: _asList(raw['stagedCourses'])
          .map(_sanitizeStagedCourse)
          .whereType<PkStagedCourse>()
          .where((course) => course.courseCode.isNotEmpty)
          .toList(),
      selectedCourses: _asList(
        raw['selectedCourses'],
      ).whereType<String>().where((code) => code.isNotEmpty).toList(),
      customEvents: _asList(raw['customEvents'])
          .map(_sanitizeCustomEvent)
          .whereType<PkCustomEvent>()
          .where((e) => e.day >= 1 && e.day <= 7 && e.sections.isNotEmpty)
          .toList(),
    );
  }

  PkStagedCourse? _sanitizeStagedCourse(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final String courseCode = raw['courseCode'] is String
        ? raw['courseCode'] as String
        : '';
    if (courseCode.isEmpty) return null;
    return PkStagedCourse(
      courseCode: courseCode,
      courseName: raw['courseName'] is String
          ? raw['courseName'] as String
          : '',
      courseNameReserved: raw['courseNameReserved'] is String
          ? raw['courseNameReserved'] as String
          : '',
      credit: _normalizeCredit(raw['credit']),
      courseType: raw['courseType'] is String
          ? raw['courseType'] as String
          : '',
      courseNature: _normalizeStringList(raw['courseNature']),
      teacher: _sanitizeTeachers(raw['teacher']),
      status: raw['status'] is num ? (raw['status'] as num).toInt() : 0,
      courseDetail: _asList(raw['courseDetail'])
          .map(_sanitizeCourseDetail)
          .whereType<PkCourseDetail>()
          .where((detail) => detail.code.isNotEmpty)
          .toList(),
    );
  }

  PkCourseDetail? _sanitizeCourseDetail(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final String code = raw['code'] is String ? raw['code'] as String : '';
    if (code.isEmpty) return null;
    // 消毒：非法占用安排（无有效星期 / 空节次）直接丢弃；周次夹到 1..16。
    final List<PkArrangement> arrangements = _asList(raw['arrangementInfo'])
        .map(_sanitizeArrangement)
        .whereType<PkArrangement>()
        .where(
          (a) =>
              a.occupyDay >= 1 && a.occupyDay <= 7 && a.occupyTime.isNotEmpty,
        )
        .toList();
    return PkCourseDetail(
      arrangementInfo: arrangements,
      campus: _normalizeStringList(raw['campus']).join('、'),
      code: code,
      teachingClassId: raw['teachingClassId'] is num
          ? (raw['teachingClassId'] as num).toInt()
          : null,
      isExclusive: raw['isExclusive'] is bool
          ? raw['isExclusive'] as bool
          : null,
      status: raw['status'] is num ? (raw['status'] as num).toInt() : 0,
      teachers: _sanitizeTeachers(raw['teachers']),
      teachingLanguage: raw['teachingLanguage'] is String
          ? raw['teachingLanguage'] as String
          : '',
    );
  }

  PkArrangement? _sanitizeArrangement(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    return PkArrangement(
      arrangementText: raw['arrangementText'] is String
          ? raw['arrangementText'] as String
          : '',
      occupyDay: raw['occupyDay'] is num
          ? (raw['occupyDay'] as num).toInt()
          : 0,
      occupyTime: _asList(raw['occupyTime'])
          .whereType<num>()
          .map((e) => e.toInt())
          .where((slot) => slot >= 1 && slot <= 12)
          .toList(),
      occupyWeek: _asList(raw['occupyWeek'])
          .whereType<num>()
          .map((e) => e.toInt())
          .map((week) => week < 1 ? 1 : (week > kMaxWeek ? kMaxWeek : week))
          .toList(),
      occupyRoom: raw['occupyRoom'] is String
          ? raw['occupyRoom'] as String
          : '',
      teacherAndCode: raw['teacherAndCode'] is String
          ? raw['teacherAndCode'] as String
          : '',
    );
  }

  PkCustomEvent? _sanitizeCustomEvent(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    return PkCustomEvent(
      id: raw['id'] is String && (raw['id'] as String).isNotEmpty
          ? raw['id'] as String
          : _genEventId(),
      label: raw['label'] is String ? raw['label'] as String : '',
      day: raw['day'] is num && (raw['day'] as num).toInt() >= 1
          ? (raw['day'] as num).toInt()
          : 0,
      sections: _sortedUnique(
        _asList(raw['sections'])
            .whereType<num>()
            .map((e) => e.toInt())
            .where((s) => s >= 1 && s <= 12),
      ),
      weeks: _sortedUnique(
        _asList(raw['weeks'])
            .whereType<num>()
            .map((e) => e.toInt())
            .map((w) => w < 1 ? 1 : (w > kMaxWeek ? kMaxWeek : w)),
      ),
    );
  }

  PkWeekView? _sanitizeWeekView(Map<String, dynamic> json) {
    final Object? rawWeek = json['week'];
    if (rawWeek is num) {
      final int week = rawWeek.toInt();
      return PkWeekView(
        week: (week >= 1 && week <= kMaxWeek) ? week : null,
        useCurrent: json['useCurrent'] == true,
      );
    }
    if (rawWeek == null) {
      return PkWeekView(week: null, useCurrent: json['useCurrent'] == true);
    }
    return null;
  }

  static List<dynamic> _asList(dynamic raw) =>
      raw is List<dynamic> ? raw : <dynamic>[];

  double _normalizeCredit(dynamic raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim()) ?? 0;
    return 0;
  }

  List<String> _normalizeStringList(dynamic raw) {
    if (raw is String) {
      final String trimmed = raw.trim();
      if (trimmed.isEmpty ||
          trimmed == '[]' ||
          trimmed == '[""]' ||
          trimmed == 'null') {
        return <String>[];
      }
      if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
        return _normalizeStringList(_tryJsonDecode(trimmed));
      }
      return trimmed
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    if (raw is List<dynamic>) {
      return raw
          .expand((item) => _normalizeStringList(item))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }
    return <String>[];
  }

  List<PkTeacher> _sanitizeTeachers(dynamic raw) {
    return _asList(raw)
        .map((item) {
          if (item is! Map<String, dynamic>) return null;
          return PkTeacher(
            teacherName: item['teacherName'] is String
                ? item['teacherName'] as String
                : '',
            teacherCode: item['teacherCode'] is String
                ? item['teacherCode'] as String
                : '',
          );
        })
        .whereType<PkTeacher>()
        .toList();
  }

  List<int> _sortedUnique(Iterable<int> values) =>
      values.toSet().toList()..sort();

  /// 「方案 N」默认名序号（自定义名/旧数据不匹配返回 0）。
  int _defaultNameIndexOf(String name) {
    for (int n = 1; n <= kMaxPlans * 2; n++) {
      if (name == _planNameOf(n)) return n;
    }
    return 0;
  }

  // ---- 方案/事件 id ----

  PkPlan _createEmptyPlan(String name) {
    return PkPlan(
      id: newScheduleId('plan'),
      name: name,
      createdAt: _nowMs(),
      stagedCourses: <PkStagedCourse>[],
      selectedCourses: <String>[],
      customEvents: <PkCustomEvent>[],
    );
  }

  String _genEventId() => newScheduleId('evt');

  String _nextDefaultPlanName(List<PkPlan> plans) {
    int max = 0;
    for (final plan in plans) {
      final int index = _defaultNameIndexOf(plan.name);
      if (index > max) max = index;
    }
    return _planNameOf(max + 1);
  }

  // ---- 查询 ----

  PkPlan? _findPlan(String id) {
    for (final plan in state.plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }

  /// 当前激活方案。
  PkPlan get activePlan => _findPlan(state.activePlanId) ?? state.plans.first;

  /// 学期/年级/专业是否已选齐（web isMajorSelected）。
  bool get isMajorSelected =>
      state.majorSelected.calendarId != null &&
      state.majorSelected.grade != null &&
      state.majorSelected.major != null &&
      state.majorSelected.major!.isNotEmpty;

  /// 派生课表最大行数：新 11 节 / 旧 12 节。
  int get maxRows => maxRowsForCalendar(state.majorSelected.calendarId);

  // ---- 公开操作 ----

  /// 学期/年级/专业选择变更：持久化三元组并清空全部方案的课程与占位
  /// （防跨学期污染，web 语义）。
  Future<bool> setMajorSelection(
    PkMajorSelection selection, {
    bool Function()? canWrite,
  }) async {
    await ready;
    if (!mounted ||
        !_loaded ||
        isChangingConfiguration ||
        (canWrite != null && !canWrite())) {
      return false;
    }
    final previous = state.majorSelected;
    if (previous.calendarId == selection.calendarId &&
        previous.grade == selection.grade &&
        previous.major == selection.major) {
      return true;
    }
    final completion = Completer<void>();
    _configurationCompletion = completion;
    _configurationRevision++;
    configurationSaving.value = true;
    final scope = _scope;
    bool current() =>
        mounted && _scope == scope && (canWrite == null || canWrite());
    var committed = false;
    try {
      await flush;
      if (!current()) {
        return false;
      }
      // Use the durable metadata after earlier writes, including sync ancestry;
      // a late completion of an old metadata write cannot replace this snapshot.
      final base = await _database.readDomain(scope, 'schedule');
      if (!current()) {
        return false;
      }
      final sanitized = PkMajorSelection(
        calendarId: selection.calendarId,
        grade: selection.grade,
        major: selection.major,
        majorName: selection.majorName,
      );
      final plans = state.plans
          .map(
            (plan) => PkPlan(
              id: plan.id,
              name: plan.name,
              createdAt: plan.createdAt,
              stagedCourses: const [],
              selectedCourses: const [],
              customEvents: const [],
            ),
          )
          .toList();
      final next = state.copyWith(
        majorSelected: sanitized,
        plans: plans,
        isConfigCollapsed:
            sanitized.calendarId != null &&
            sanitized.grade != null &&
            sanitized.major != null &&
            sanitized.major!.isNotEmpty,
      );
      final values = _snapshotValues(next, base);
      if (!await _saveValues(
            values,
            scope: scope,
            canWrite: current,
            configurationCommit: true,
          ) ||
          !current()) {
        return false;
      }
      _values = values;
      state = next;
      _rebuild();
      committed = true;
      return true;
    } catch (error) {
      if (current()) persistenceError.value = error;
      return false;
    } finally {
      if (mounted) configurationSaving.value = false;
      _configurationCompletion = null;
      completion.complete();
      if (committed && mounted && _scope == scope && !_applyingRemote) {
        scheduleLocalPlansChanged?.call();
      }
    }
  }

  void setConfigCollapsed(bool collapsed) {
    if (isChangingConfiguration) {
      return;
    }
    if (state.isConfigCollapsed == collapsed) return;
    state = state.copyWith(isConfigCollapsed: collapsed);
    _persist(ScheduleStorageKeys.configCollapsed, collapsed ? '1' : '0');
  }

  void setWeekView(PkWeekView view) {
    if (isChangingConfiguration) {
      return;
    }
    final PkWeekView sanitized =
        _sanitizeWeekView({'week': view.week, 'useCurrent': view.useCurrent}) ??
        PkWeekView();
    if (state.weekView.week == sanitized.week) return;
    state = state.copyWith(weekView: sanitized);
    _persist(
      ScheduleStorageKeys.weekView,
      jsonEncode({'week': sanitized.week, 'useCurrent': sanitized.useCurrent}),
    );
    // Device-local preference; does not advance any plan revision.
    _rebuild();
  }

  /// 记录本地同步日期（web setUpdateTime：首次进入无课程时也推进时间）。
  void setUpdateTime(String date) {
    if (isChangingConfiguration) {
      return;
    }
    if (state.updateTime == date) return;
    state = state.copyWith(updateTime: date);
    _persist(ScheduleStorageKeys.updateTime, jsonEncode(date));
  }

  void setLatestUpdateTime(String date) {
    if (isChangingConfiguration) {
      return;
    }
    state = state.copyWith(latestUpdateTime: date);
  }

  // ---- 云端方案同步（issue #537）----

  /// 本地方案是否为空壳（仅一个方案且无课程/已选/占位；云同步 localEmpty）。
  bool get isLocalEmpty {
    if (state.plans.length != 1) return false;
    final PkPlan plan = state.plans.first;
    return plan.stagedCourses.isEmpty &&
        plan.selectedCourses.isEmpty &&
        plan.customEvents.isEmpty;
  }

  Map<String, dynamic>? readPlanSyncCache(int owner) {
    try {
      final raw = _values['pk.planSync.v3.$owner'];
      return raw == null
          ? null
          : Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<bool> writePlanSyncCache(int owner, Map<String, dynamic> value) async {
    if (isChangingConfiguration) {
      return false;
    }
    if (_owner != owner) return false;
    final next = {
      ..._snapshotValues(),
      'pk.planSync.v3.$owner': jsonEncode(value),
    };
    // Later queued snapshots must include this ancestor/recovery update.
    _values['pk.planSync.v3.$owner'] = next['pk.planSync.v3.$owner']!;
    return _saveValues(next);
  }

  void applyPlanItems(List<PkPlan> plans) => applyRemoteSnapshot(
    PkPlansSnapshot(
      plans: plans,
      activePlanId: state.activePlanId,
      majorSelected: state.majorSelected,
      weekView: state.weekView,
      updatedAt: '',
    ),
  );

  /// 服务端同步时钟（PUT 成功 / 整包采用后推进；持久化 pk.syncedAt）。
  String get syncedAt => _syncedAt;

  bool get syncDirty => _syncDirty;
  int? get syncOwner => int.tryParse(_values['pk.syncOwner'] ?? '');

  Future<bool> setSyncOwner(int id, {bool Function()? canWrite}) async {
    await configurationSettled;
    await flush;
    if (!_loaded || (canWrite != null && !canWrite())) return false;
    if (_owner != 0 && _owner != id) return false;
    final next = {..._snapshotValues(), 'pk.syncOwner': '$id'};
    final previousScope = _scope;
    final target = writingScope(site, id);
    _owner = id;
    _values['pk.syncOwner'] = '$id';
    try {
      await _database.transferScope(
        previousScope,
        target,
        'schedule',
        next,
        generation: _databaseGeneration,
        isCurrent: canWrite,
      );
      return true;
    } catch (error) {
      if (mounted) persistenceError.value = error;
      return false;
    }
  }

  void markSyncDirty() {
    if (isChangingConfiguration) {
      return;
    }
    _syncDirty = true;
    _syncSeq++;
    _persist('pk.syncDirty', '1');
  }

  /// Persist a complete local snapshot before advancing its synchronization clock.
  Future<bool> markSyncedAt(String updatedAt) async {
    if (isChangingConfiguration) {
      return false;
    }
    final configurationRevision = _configurationRevision;
    final seq = _syncSeq;
    final next = {
      ..._snapshotValues(),
      ScheduleStorageKeys.syncedAt: updatedAt,
      'pk.syncDirty': '0',
    };
    final saved = await _saveValues(next, canWrite: () => seq == _syncSeq);
    if (!saved ||
        seq != _syncSeq ||
        configurationRevision != _configurationRevision) {
      return false;
    }
    _values = next;
    _syncedAt = updatedAt;
    _syncDirty = false;
    return true;
  }

  /// Snapshot upload with an optional observed server revision.
  PkPlanSnapshotPayload buildSnapshotPayload({String? baseUpdatedAt}) =>
      PkPlanSnapshotPayload(
        plans: state.plans,
        activePlanId: state.activePlanId,
        majorSelected: state.majorSelected,
        weekView: state.weekView,
        baseUpdatedAt: baseUpdatedAt,
      );

  /// 云端快照整包采用：applyingRemote 守卫下原子替换四字段并重建派生，
  /// 绝不触发本地变更钩子（防回灌），也不走 [setMajorSelection] 的
  /// 「换专业清空」语义。深度消毒与本地加载路径同源（_sanitize*）。
  void applyRemoteSnapshot(PkPlansSnapshot snapshot) {
    if (isChangingConfiguration) {
      throw StateError('Schedule configuration is being committed');
    }
    _applyingRemote = true;
    try {
      List<PkPlan> plans = snapshot.plans
          .map((plan) => _sanitizePlan(plan.toJson()))
          .whereType<PkPlan>()
          .toList();
      if (plans.isEmpty) {
        plans = <PkPlan>[_createEmptyPlan(_planNameOf(1))];
      }
      String activePlanId = snapshot.activePlanId;
      if (!plans.any((plan) => plan.id == activePlanId)) {
        activePlanId = plans.first.id;
      }
      final PkWeekView weekView =
          _sanitizeWeekView({
            'week': snapshot.weekView.week,
            'useCurrent': snapshot.weekView.useCurrent,
          }) ??
          PkWeekView();
      state = state.copyWith(
        majorSelected: snapshot.majorSelected,
        plans: plans,
        activePlanId: activePlanId,
        weekView: weekView,
      );
      _persistPlanData();
      _persist(
        ScheduleStorageKeys.majorSelected,
        jsonEncode(snapshot.majorSelected.toJson()),
      );
      _persist(
        ScheduleStorageKeys.weekView,
        jsonEncode({'week': weekView.week, 'useCurrent': weekView.useCurrent}),
      );

      _rebuild();
    } finally {
      _applyingRemote = false;
    }
  }

  /// 方案是否已过期（P11 > 本地 updateTime；页面据此展示陈旧横幅）。
  bool get isDataOutdated {
    final String latest = state.latestUpdateTime;
    if (latest.isEmpty || state.updateTime.isEmpty) return false;
    return latest != state.updateTime;
  }

  /// 同步最新（P12 结果应用，web applySyncToAllPlans）：各方案按课号命中
  /// 替换课程详情并保留每班排课状态；updateTime 推进到 [syncDate]。
  /// 返回同步后的状态（页面用于读取新 updateTime）。
  ScheduleState syncLatest(
    Map<String, List<PkCourseDetail>> detailsByCode, {
    String? syncDate,
  }) {
    if (isChangingConfiguration) {
      return state;
    }
    final List<PkPlan> plans = state.plans.map((plan) {
      return _applySyncToPlan(plan, detailsByCode);
    }).toList();
    final String effectiveSyncDate = syncDate ?? state.latestUpdateTime;
    final String nextUpdateTime = effectiveSyncDate.isNotEmpty
        ? effectiveSyncDate
        : state.updateTime;
    state = state.copyWith(
      plans: plans,
      updateTime: nextUpdateTime,
      latestUpdateTime: nextUpdateTime,
    );
    _persistPlanData();
    _persist(ScheduleStorageKeys.updateTime, jsonEncode(nextUpdateTime));
    _rebuild();
    return state;
  }

  PkPlan _applySyncToPlan(
    PkPlan plan,
    Map<String, List<PkCourseDetail>> detailsByCode,
  ) {
    bool changed = false;
    final List<PkStagedCourse> staged = plan.stagedCourses.map((course) {
      final List<PkCourseDetail>? fresh = detailsByCode[course.courseCode];
      if (fresh == null || fresh.isEmpty) return course;
      changed = true;
      final List<PkCourseDetail> merged = fresh.map((detail) {
        int? status;
        for (final old in course.courseDetail) {
          if (old.code == detail.code) {
            status = old.status;
            break;
          }
        }
        return _detailWithStatus(detail, status ?? CourseStatus.unselected);
      }).toList();
      return PkStagedCourse(
        courseCode: course.courseCode,
        courseName: course.courseName,
        courseNameReserved: course.courseNameReserved,
        credit: course.credit,
        courseType: course.courseType,
        courseNature: course.courseNature,
        teacher: course.teacher,
        status: course.status,
        courseDetail: merged,
      );
    }).toList();
    if (!changed) return plan;
    return PkPlan(
      id: plan.id,
      name: plan.name,
      createdAt: plan.createdAt,
      stagedCourses: staged,
      selectedCourses: plan.selectedCourses,
      customEvents: plan.customEvents,
    );
  }

  // ---- 方案 CRUD ----

  /// 新建方案并激活；达到上限返回 null（web 同款）。
  PkPlan? createPlan() {
    if (isChangingConfiguration) {
      return null;
    }
    if (state.plans.length >= planLimit) return null;
    final PkPlan plan = _createEmptyPlan(_nextDefaultPlanName(state.plans));
    state = state.copyWith(
      plans: <PkPlan>[...state.plans, plan],
      activePlanId: plan.id,
    );
    _persistPlanData();
    _rebuild();
    return plan;
  }

  void switchPlan(String planId) {
    if (isChangingConfiguration) {
      return;
    }
    if (state.activePlanId == planId) return;
    if (_findPlan(planId) == null) return;
    state = state.copyWith(activePlanId: planId);
    _persist(ScheduleStorageKeys.activePlanId, jsonEncode(planId));
    // Device-local preference; does not advance any plan revision.
    _rebuild();
  }

  void renamePlan(String planId, String name) {
    if (isChangingConfiguration) {
      return;
    }
    final String trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final PkPlan? target = _findPlan(planId);
    if (target == null || target.name == trimmed) return;
    state = state.copyWith(
      plans: state.plans
          .map(
            (plan) => plan.id == planId
                ? PkPlan(
                    id: plan.id,
                    name: trimmed,
                    createdAt: plan.createdAt,
                    stagedCourses: plan.stagedCourses,
                    selectedCourses: plan.selectedCourses,
                    customEvents: plan.customEvents,
                  )
                : plan,
          )
          .toList(),
    );
    _persistPlanData();
  }

  /// 删除方案；删除最后一个时自动新建空方案（名称回到「方案 1」）。
  void deletePlan(String planId) {
    if (isChangingConfiguration) {
      return;
    }
    final List<PkPlan> remaining = state.plans
        .where((p) => p.id != planId)
        .toList();
    if (remaining.isEmpty) {
      final PkPlan fresh = _createEmptyPlan(_planNameOf(1));
      state = state.copyWith(plans: <PkPlan>[fresh], activePlanId: fresh.id);
    } else {
      state = state.copyWith(
        plans: remaining,
        activePlanId: state.activePlanId == planId
            ? remaining.first.id
            : state.activePlanId,
      );
    }
    _persistPlanData();
    _rebuild();
  }

  /// 清空当前方案（保留方案壳）。
  void clearActivePlan() {
    if (isChangingConfiguration) {
      return;
    }
    _replaceActivePlan(
      staged: <PkStagedCourse>[],
      selected: <String>[],
      customEvents: <PkCustomEvent>[],
    );
  }

  /// 清空全部方案的课程与占位（学期/年级/专业变更时调用）。
  void clearPlansData() {
    if (isChangingConfiguration) {
      return;
    }
    final List<PkPlan> cleared = state.plans.map((plan) {
      return PkPlan(
        id: plan.id,
        name: plan.name,
        createdAt: plan.createdAt,
        stagedCourses: <PkStagedCourse>[],
        selectedCourses: <String>[],
        customEvents: <PkCustomEvent>[],
      );
    }).toList();
    state = state.copyWith(plans: cleared);
    _persistPlanData();
    _rebuild();
  }

  // ---- 课程操作 ----

  /// 退掉整门课（入参可为基础课号或班级课号；web removeCourseFromSchedule）。
  void removeCourse(String courseCodeOrClassCode) {
    if (isChangingConfiguration) {
      return;
    }
    final PkPlan active = activePlan;
    final String input = courseCodeOrClassCode.trim();
    final bool isBase = active.stagedCourses.any(
      (course) => course.courseCode == input,
    );
    final String base = isBase ? input : getCourseBaseCode(input);
    _replaceActivePlan(
      staged: active.stagedCourses
          .where((course) => course.courseCode != base)
          .toList(),
      selected: active.selectedCourses
          .where((code) => !isClassOfCourse(code, base))
          .toList(),
    );
  }

  /// 选班（移动端主入口）：容忍式加课，总是成功；同基础课号旧班先移除
  /// （换班不报冲突）。班级以 status=2 直接上表（移动端无「保存课表」步骤）。
  StageCourseResult selectClass(PkCourseDetail detail, String courseName) {
    return _insertClass(detail, courseName, CourseStatus.selected);
  }

  /// 备选加课（web appendToTimeTable 语义：status=1 仅入列表，不上表）。
  /// 保留给需要「先备选后统一上表」的流程；当前移动端 UI 用 [selectClass]。
  StageCourseResult stageClass(PkCourseDetail detail, String courseName) {
    return _insertClass(detail, courseName, CourseStatus.staged);
  }

  StageCourseResult _insertClass(
    PkCourseDetail detail,
    String courseName,
    int status,
  ) {
    if (isChangingConfiguration) {
      return const StageCourseResult(added: false, conflicts: []);
    }
    final PkPlan active = activePlan;
    final String base = getCourseBaseCode(detail.code);

    // 同基础课号旧班：换班 = 先把旧班从占用/已选中摘除，再判冲突。
    PkCourseDetail? oldSelected;
    for (final course in active.stagedCourses) {
      if (course.courseCode != base) continue;
      for (final old in course.courseDetail) {
        if (old.code == detail.code) continue;
        if (CourseStatus.arranged(old.status ?? CourseStatus.unselected)) {
          oldSelected = old;
          break;
        }
      }
    }

    final List<PkConflictItem> conflicts = oldSelected == null
        ? findConflicts(
            detail,
            state.occupied,
          ).where((c) => !isSameCourse(c.code, detail.code)).toList()
        : <PkConflictItem>[];

    List<String> selected = <String>[
      ...active.selectedCourses.where(
        (code) => !isSameCourse(code, detail.code),
      ),
    ];

    final List<PkStagedCourse> staged = <PkStagedCourse>[];
    PkStagedCourse? shell;
    for (final course in active.stagedCourses) {
      if (course.courseCode != base) {
        staged.add(course);
        continue;
      }
      final List<PkCourseDetail> details = <PkCourseDetail>[];
      for (final old in course.courseDetail) {
        if (isSameCourse(old.code, detail.code)) continue;
        if (oldSelected != null && old.code == oldSelected.code) {
          // 旧班被替换：已保存的移出已选列表，状态归零。
          if (old.status == CourseStatus.selected) {
            selected = selected.where((code) => code != old.code).toList();
          }
          details.add(_detailWithStatus(old, CourseStatus.unselected));
          continue;
        }
        details.add(old);
      }
      details.add(_detailWithStatus(detail, status));
      shell = PkStagedCourse(
        courseCode: course.courseCode,
        courseName: course.courseName,
        courseNameReserved: course.courseNameReserved,
        credit: course.credit,
        courseType: course.courseType,
        courseNature: course.courseNature,
        teacher: detail.teachers,
        status: _shellStatusOf(details),
        courseDetail: details,
      );
      staged.add(shell);
    }
    if (shell == null) {
      shell = PkStagedCourse(
        courseCode: base,
        courseName: courseName,
        courseNameReserved: courseName,
        credit: 0,
        courseType: '',
        courseNature: null,
        teacher: detail.teachers,
        status: status,
        courseDetail: <PkCourseDetail>[_detailWithStatus(detail, status)],
      );
      staged.add(shell);
    }

    if (status == CourseStatus.selected) {
      selected = <String>[...selected, detail.code];
    }

    _replaceActivePlan(staged: staged, selected: selected);
    return StageCourseResult(added: true, conflicts: conflicts);
  }

  /// 移除一个已选/备选班级（班级级反选；课程仍保留在备选池）。
  void deselectClass(String classCode) {
    if (isChangingConfiguration) {
      return;
    }
    final PkPlan active = activePlan;
    final String base = getCourseBaseCode(classCode);
    final List<PkStagedCourse> staged = active.stagedCourses.map((course) {
      if (course.courseCode != base) return course;
      final List<PkCourseDetail> details = course.courseDetail
          .where((detail) => detail.code != classCode)
          .map((detail) => detail)
          .toList();
      return PkStagedCourse(
        courseCode: course.courseCode,
        courseName: course.courseName,
        courseNameReserved: course.courseNameReserved,
        credit: course.credit,
        courseType: course.courseType,
        courseNature: course.courseNature,
        teacher: course.teacher,
        status: _shellStatusOf(details),
        courseDetail: details,
      );
    }).toList();
    _replaceActivePlan(
      staged: staged,
      selected: active.selectedCourses
          .where((code) => code != classCode)
          .toList(),
    );
  }

  /// 清空一门课的已选班级（web clearStagedCourseClass：所有 1/2 重置，课程保留）。
  void clearStagedCourseClass(String courseCode) {
    if (isChangingConfiguration) {
      return;
    }
    final PkPlan active = activePlan;
    final List<PkStagedCourse> staged = active.stagedCourses.map((course) {
      if (course.courseCode != courseCode) return course;
      final List<PkCourseDetail> details = course.courseDetail
          .map(
            (detail) =>
                CourseStatus.arranged(detail.status ?? CourseStatus.unselected)
                ? _detailWithStatus(detail, CourseStatus.unselected)
                : detail,
          )
          .toList();
      return PkStagedCourse(
        courseCode: course.courseCode,
        courseName: course.courseName,
        courseNameReserved: course.courseNameReserved,
        credit: course.credit,
        courseType: course.courseType,
        courseNature: course.courseNature,
        teacher: course.teacher,
        status: 0,
        courseDetail: details,
      );
    }).toList();
    _replaceActivePlan(
      staged: staged,
      selected: active.selectedCourses
          .where((code) => !isClassOfCourse(code, courseCode))
          .toList(),
    );
  }

  /// 壳课程状态推导：有已选(2) → 2；否则有待选(1) → 1；否则 0。
  static int _shellStatusOf(List<PkCourseDetail> details) {
    int status = CourseStatus.unselected;
    for (final detail in details) {
      if (detail.status == CourseStatus.selected) return CourseStatus.selected;
      if (detail.status == CourseStatus.staged &&
          status < CourseStatus.staged) {
        status = CourseStatus.staged;
      }
    }
    return status;
  }

  // ---- 自定义占位 ----

  /// 添加自定义占位事件；day/sections/weeks 非法返回 null。
  PkCustomEvent? addCustomEvent({
    required String label,
    required int day,
    required List<int> sections,
    required List<int> weeks,
  }) {
    if (isChangingConfiguration) {
      return null;
    }
    final PkCustomEvent event = PkCustomEvent(
      id: _genEventId(),
      label: label.trim().isEmpty ? '有事' : label.trim(),
      day: day,
      sections: _sortedUnique(sections.where((s) => s >= 1 && s <= 12)),
      weeks: _sortedUnique(weeks.where((w) => w >= 1 && w <= kMaxWeek)),
    );
    if (event.day < 1 ||
        event.day > 7 ||
        event.sections.isEmpty ||
        event.weeks.isEmpty) {
      return null;
    }
    final PkPlan active = activePlan;
    _replaceActivePlan(
      customEvents: <PkCustomEvent>[...active.customEvents, event],
    );
    return event;
  }

  void removeCustomEvent(String id) {
    if (isChangingConfiguration) {
      return;
    }
    final PkPlan active = activePlan;
    _replaceActivePlan(
      customEvents: active.customEvents
          .where((event) => event.id != id)
          .toList(),
    );
  }

  // ---- 内部 ----

  void _replaceActivePlan({
    List<PkStagedCourse>? staged,
    List<String>? selected,
    List<PkCustomEvent>? customEvents,
  }) {
    final PkPlan active = activePlan;
    state = state.copyWith(
      plans: state.plans
          .map(
            (plan) => plan.id == active.id
                ? PkPlan(
                    id: plan.id,
                    name: plan.name,
                    createdAt: plan.createdAt,
                    stagedCourses: staged ?? plan.stagedCourses,
                    selectedCourses: selected ?? plan.selectedCourses,
                    customEvents: customEvents ?? plan.customEvents,
                  )
                : plan,
          )
          .toList(),
    );
    _persistPlanData();
    _rebuild();
  }

  PkCourseDetail _detailWithStatus(PkCourseDetail detail, int status) {
    return PkCourseDetail(
      arrangementInfo: detail.arrangementInfo,
      campus: detail.campus,
      code: detail.code,
      teachingClassId: detail.teachingClassId,
      isExclusive: detail.isExclusive,
      status: status,
      teachers: detail.teachers,
      teachingLanguage: detail.teachingLanguage,
    );
  }

  /// 重建派生（occupied/grid/stats）。派生永不落盘。
  void _rebuild() {
    final PkPlan active = activePlan;
    final int rows = maxRows;
    final (List<PkCourseOnTable> rows2, List<List<List<PkOccupyCell>>> occ) =
        _deriveOccupiedAndRows(active);
    List<PkCourseOnTable> table = rows2;
    final List<List<List<PkOccupyCell>>> occupied = occ;

    // 周次过滤（网格按当前周次视图过滤，occupied 全量用于冲突派生）。
    final int? week = state.weekView.week;
    if (week != null) {
      table = table
          .where((course) => (course.occupyWeek ?? <int>[]).contains(week))
          .toList();
    }

    final ScheduleGridData grid = buildScheduleGridData(
      table,
      occupied,
      maxRows: rows,
    );

    final Map<String, List<PkConflictItem>> conflicts = deriveConflicts(
      occupied,
    );
    final ScheduleStats stats = computeScheduleStats(active, conflicts);

    state = state.copyWith(
      occupied: occupied,
      grid: ScheduleGridData(
        cellCourses: grid.cellCourses,
        cellSpans: grid.cellSpans,
        occupiedGrid: grid.occupiedGrid,
        rowHeights: grid.rowHeights,
        conflicts: conflicts,
      ),
      stats: stats,
    );
  }
}

/// 空网格（未初始化/空状态占位）。
ScheduleGridData _emptyGrid() {
  return ScheduleGridData(
    cellCourses: List.generate(
      12,
      (_) => List.generate(7, (_) => <PkCourseOnTable>[]),
    ),
    cellSpans: List.generate(12, (_) => List.filled(7, 1)),
    occupiedGrid: List.generate(12, (_) => List.filled(7, false)),
    rowHeights: List.filled(12, kInteractiveRowMetricsMobile.baseH),
    conflicts: <String, List<PkConflictItem>>{},
  );
}

/// 从方案派生 occupied + 平铺课表行：
/// 仅 status==2 的班级进课表（1 只显示在列表）；custom 事件逐节次成行，
/// 以 `custom:<id>` 伪课号入 occupied。
(List<PkCourseOnTable>, List<List<List<PkOccupyCell>>>) _deriveOccupiedAndRows(
  PkPlan plan,
) {
  List<List<List<PkOccupyCell>>> occupied = createEmptyOccupied();
  final List<PkCourseOnTable> rows = <PkCourseOnTable>[];

  for (final course in plan.stagedCourses) {
    final String displayName = course.courseNameReserved.isNotEmpty
        ? course.courseNameReserved
        : course.courseName;
    for (final detail in course.courseDetail) {
      if (detail.status != CourseStatus.selected) continue;
      for (final arrangement in detail.arrangementInfo) {
        rows.add(
          PkCourseOnTable(
            showText: [
              arrangement.teacherAndCode,
              '$displayName(${detail.code})',
              arrangement.arrangementText,
            ].where((s) => s.isNotEmpty).join(' '),
            courseName: displayName,
            code: detail.code,
            occupyTime: List<int>.from(arrangement.occupyTime),
            occupyDay: arrangement.occupyDay,
            occupyWeek: List<int>.from(arrangement.occupyWeek),
            teacherAndCode: arrangement.teacherAndCode,
            arrangementText: arrangement.arrangementText,
            occupyRoom: arrangement.occupyRoom,
          ),
        );
      }
      occupied = insertOccupied(
        occupied,
        detail.arrangementInfo,
        detail.code,
        displayName,
      );
    }
  }

  for (final event in plan.customEvents) {
    final String code = '$kCustomEventCodePrefix${event.id}';
    for (final section in event.sections) {
      rows.add(
        PkCourseOnTable(
          showText: event.label,
          courseName: event.label,
          code: code,
          occupyTime: <int>[section],
          occupyDay: event.day,
          occupyWeek: List<int>.from(event.weeks),
        ),
      );
    }
    occupied = insertOccupied(
      occupied,
      <PkArrangement>[
        PkArrangement(
          occupyDay: event.day,
          occupyTime: List<int>.from(event.sections),
          occupyWeek: List<int>.from(event.weeks),
        ),
      ],
      code,
      event.label,
    );
  }
  return (rows, occupied);
}

/// 统计（web stats() 同口径）：已排班级（1 或 2）计入门数与学分；
/// 学时 = Σ 节数×周数；冲突 = 非 custom 的冲突基础课号数。
ScheduleStats computeScheduleStats(
  PkPlan plan,
  Map<String, List<PkConflictItem>> conflicts,
) {
  int courseCount = 0;
  double totalCredit = 0;
  int totalHours = 0;
  for (final course in plan.stagedCourses) {
    final List<PkCourseDetail> arranged = course.courseDetail
        .where(
          (d) => CourseStatus.arranged(d.status ?? CourseStatus.unselected),
        )
        .toList();
    if (arranged.isEmpty) continue;
    courseCount += 1;
    totalCredit += course.credit;
    for (final detail in arranged) {
      for (final arrangement in detail.arrangementInfo) {
        totalHours +=
            arrangement.occupyTime.length * arrangement.occupyWeek.length;
      }
    }
  }
  final int conflictCount = conflicts.keys
      .where((key) => !key.startsWith(kCustomEventCodePrefix))
      .length;
  return ScheduleStats(
    courseCount: courseCount,
    totalCredit: totalCredit,
    totalHours: totalHours,
    conflictCount: conflictCount,
  );
}

/// 排课器 Notifier Provider（页面初始化时 await notifier.ready）。
final StateNotifierProvider<ScheduleStoreNotifier, ScheduleState>
scheduleStoreProvider =
    StateNotifierProvider<ScheduleStoreNotifier, ScheduleState>((ref) {
      ref.watch(offlineCacheEpochProvider);
      return ScheduleStoreNotifier(
        currentLimit: () =>
            ref.read(rewardAccessProvider)?.planLimit ?? kMaxPlans,
        database: ref.watch(userWorkDatabaseProvider),
        site: Uri.parse(ref.watch(apiClientProvider).baseUrl).origin,
      );
    });

/// 当前激活方案（跟随 [scheduleStoreProvider] 的派生 Provider）。
final Provider<PkPlan> activePlanProvider = Provider<PkPlan>((ref) {
  final ScheduleState state = ref.watch(scheduleStoreProvider);
  for (final plan in state.plans) {
    if (plan.id == state.activePlanId) return plan;
  }
  return state.plans.first;
});

String newScheduleId(String prefix) {
  final random = Random.secure();
  return '${prefix}_${List.generate(16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
}
