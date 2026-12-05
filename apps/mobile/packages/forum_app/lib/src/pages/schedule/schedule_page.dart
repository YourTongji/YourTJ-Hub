import 'schedule_status_summary.dart';
import 'major_picker.dart';
import 'planner_term.dart';
import 'schedule_storage_panel.dart';
import '../../widgets/schedule_time_grid.dart';

// 排课器主页面（/schedule 路由目标）：移动端双 tab（课表 / 选课）+ 方案条 +
// 学期·年级·专业配置行 + 数据过期同步 + 自定义占位 + PNG/CSV 导出。
//
// 设计对齐 web SchedulePage.vue 的移动端形态，采用 Gf 设计语言：8px 圆角
// （gf-radius-*）、GfTheme.colorsOf(context) token 配色（primary 选中 /
// error 冲突 / line 网格发丝线），light/dark 由 ui_kit token 自动切换。
// 课表网格为自绘（非 Table）：行高由 core pk_grid computeRowHeights +
// kInteractiveRowMetricsMobile 计算，天列用 Stack 以行高累计定位课程卡
// （跨节簇 rowspan 自然成立）；课程卡 = 课名(2 行省略) + 教室/教师 +
// 单双周徽标（formatDisplayWeeks 短式），冲突课程带 ⚠ 角标。
//
// 与 web 的差异（有意适配移动端）：
// - 选班即上表（无 web「保存课表」确认步骤；status=2 立即持久化）。
// - 导出只做 PNG 截图分享与 CSV（UTF-8 BOM）；XLS/XLSX 不做。
// - PNG 为网格截图分享（无 web 海报的文字排版画布）。
import 'dart:async';
import 'package:go_router/go_router.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'package:core/core.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../schedule/schedule_store.dart';
import '../../schedule/schedule_sync.dart';
import '../../server_messages.dart';
import '../../widgets/status_views.dart';

/// 教学班简表 → 域课程详情（status 由调用方/store 决定）。
PkCourseDetail detailFromBrief(PkCourseDetailBrief brief) {
  return PkCourseDetail(
    arrangementInfo: brief.arrangementInfo
        .map(
          (PkArrangementInfo a) => PkArrangement(
            arrangementText: a.arrangementText,
            occupyDay: a.occupyDay ?? 0,
            occupyTime: a.occupyTime ?? const <int>[],
            occupyWeek: a.occupyWeek ?? const <int>[],
            occupyRoom: a.occupyRoom ?? '',
            teacherAndCode: a.teacherAndCode ?? '',
          ),
        )
        .where(
          (PkArrangement a) =>
              a.occupyDay >= 1 && a.occupyDay <= 7 && a.occupyTime.isNotEmpty,
        )
        .toList(),
    campus: brief.campus,
    code: brief.code,
    teachingClassId: brief.teachingClassId,
    isExclusive: brief.isExclusive,
    status: 0,
    teachers: brief.teachers
        .map(
          (PkTeacherRef t) =>
              PkTeacher(teacherName: t.teacherName, teacherCode: t.teacherCode),
        )
        .toList(),
    teachingLanguage: brief.teachingLanguage,
  );
}

/// 主页面：排课器。
class SchedulePage extends ConsumerStatefulWidget {
  const SchedulePage({
    super.key,
    this.courseCode,
    this.classCode,
    this.termCode,
    this.courseName,
  });
  final String? courseCode, classCode, termCode, courseName;

  @override
  ConsumerState<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends ConsumerState<SchedulePage>
    with WidgetsBindingObserver {
  bool _ready = false;
  _ScheduleTask _task = _ScheduleTask.candidates;
  bool _syncing = false;
  bool _openingOffering = false;

  List<PkCalendarItem> _calendars = const <PkCalendarItem>[];
  List<SectionTime> _sectionOverrides = const <SectionTime>[];
  bool _loadingSessionMeta = false;
  final GlobalKey _gridBoundaryKey = GlobalKey();
  final GlobalKey _configurationKey = GlobalKey();
  final ScrollController _pageScrollController = ScrollController();

  /// PNG 导出边界（课表 tab 不在树上时为 null）。
  RenderRepaintBoundary? get _gridBoundary =>
      _gridBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;

  // Capture the application controller; page exit flushes pending local edits.
  late ScheduleSyncController _syncController;

  ScheduleState get _state => ref.read(scheduleStoreProvider);

  ScheduleStoreNotifier get _notifier =>
      ref.read(scheduleStoreProvider.notifier);

  @override
  void initState() {
    super.initState();
    _syncController = ref.read(scheduleSyncControllerProvider);
    WidgetsBinding.instance.addObserver(this);
    ref.read(scheduleStoreProvider.notifier).ready.then((_) {
      if (!mounted) return;
      setState(() {
        _ready = true;
        if (!_notifier.isMajorSelected) _task = _ScheduleTask.filters;
      });
      _loadSessionMeta();
      _syncPlansOnEnter();
    });
  }

  @override
  void dispose() {
    unawaited(_syncController.flushPendingUpload());
    WidgetsBinding.instance.removeObserver(this);
    _pageScrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // paused 尽力冲刷未上行的本地方案（issue #537；best-effort）。
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncController.onResume());
      // 通知栏/分屏等覆盖后 Android 可能回收 surface；课表网格整棵被 PNG
      // 导出用的 RepaintBoundary 缓存，子树无变化时恢复前台不会重栅格化，
      // 呈现为灰框且只能重启恢复（issue #1109）。恢复前台时显式弄脏边界
      // 强制重绘（裸 setState 不会弄脏干净的 boundary 图层，无效）。
      _gridBoundary?.markNeedsPaint();
    }
    if (state == AppLifecycleState.paused) {
      unawaited(ref.read(scheduleSyncControllerProvider).flushPendingUpload());
    }
  }

  /// 进页方案云同步对账（issue #537）：未登录零请求；冲突时弹窗二选一。
  Future<void> _syncPlansOnEnter() async {
    await _syncController.syncOnEnter();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 绑定 l10n 方案名（store 持久化恢复使用同文案）。
    final AppLocalizations l10n = AppLocalizations.of(context);
    ref.read(scheduleStoreProvider.notifier).setPlanNaming(l10n.schedulePlanN);
  }

  String _calendarName(int? calendarId) {
    for (final PkCalendarItem calendar in _calendars) {
      if (calendar.calendarId == calendarId) return calendar.calendarName;
    }
    return '';
  }

  /// 会话级元数据：学期字典 + 节次作息 + P11 最新同步日期（不持久化）。
  Future<void> _loadSessionMeta() async {
    if (_loadingSessionMeta) return;
    _loadingSessionMeta = true;
    final repository = ref.read(pkRepositoryProvider);
    Future<Object?> attemptCalendars() async {
      try {
        return await repository.calendars();
      } catch (_) {
        return null;
      }
    }

    Future<Object?> attemptSectionTimes() async {
      try {
        return await repository.sectionTimes();
      } catch (_) {
        return null;
      }
    }

    Future<Object?> attemptLatestUpdate() async {
      try {
        return await repository.latestUpdate();
      } catch (_) {
        return null;
      }
    }

    final List<Object?> results;
    try {
      results = await Future.wait<Object?>([
        attemptCalendars(),
        attemptSectionTimes(),
        attemptLatestUpdate(),
      ]);
    } finally {
      _loadingSessionMeta = false;
    }
    if (!mounted) return;
    final calendars = results[0] as List<PkCalendarItem>?;
    final sectionTimes = results[1] as SectionTimesPayload?;
    final latest = results[2] as String?;
    if (calendars != null || sectionTimes != null) {
      setState(() {
        if (calendars != null) _calendars = calendars;
        if (sectionTimes != null) {
          _sectionOverrides = sectionTimes.sectionTimes
              .map(
                (SectionTimeSetting setting) => SectionTime(
                  section: setting.section,
                  start: setting.start,
                  end: setting.end,
                ),
              )
              .toList();
        }
      });
    }
    if (latest != null && latest.isNotEmpty) {
      _notifier.setLatestUpdateTime(latest);
    }
  }

  Future<void> _configureScope() async {
    FocusManager.instance.primaryFocus?.unfocus();
    _notifier.setConfigCollapsed(false);
    setState(() => _task = _ScheduleTask.filters);
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_pageScrollController.hasClients) return;
    // The configuration may be outside ListView's lazy cache on a small screen.
    if (_configurationKey.currentContext == null) {
      _pageScrollController.jumpTo(0);
      await WidgetsBinding.instance.endOfFrame;
    }
    final target = _configurationKey.currentContext;
    if (!mounted || target == null || !target.mounted) return;
    await Scrollable.ensureVisible(
      target,
      duration: GfMotion.duration(target, GfMotion.layout),
    );
  }

  Future<void> _openOffering() async {
    if (_openingOffering || !_notifier.isMajorSelected) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    final configurationRevision = _notifier.configurationRevision;
    final calendar = _state.majorSelected.calendarId;
    if (_calendars.isEmpty) {
      // 学期字典尚未加载或加载失败（离线时 attemptCalendars 恒返回 null），
      // 与「学期不匹配」区分提示，并在未在加载时触发一次重试。
      showGfToast(
        context,
        AppLocalizations.of(context).coursePlannerCalendarsFailed,
        error: true,
      );
      unawaited(_loadSessionMeta());
      return;
    }
    final current = _calendars.where((c) => c.calendarId == calendar);
    if (current.isEmpty ||
        canonicalPlannerTerm(current.first.calendarName) == null ||
        canonicalPlannerTerm(current.first.calendarName) !=
            canonicalPlannerTerm(widget.termCode ?? '')) {
      showGfToast(
        context,
        AppLocalizations.of(context).coursePlannerSelectTerm,
        error: true,
      );
      return;
    }
    setState(() => _openingOffering = true);
    try {
      final briefs = await ref
          .read(pkRepositoryProvider)
          .courseDetails(calendarId: calendar!, courseCode: widget.courseCode!);
      if (!mounted ||
          epoch != ref.read(offlineCacheEpochProvider) ||
          calendar != _state.majorSelected.calendarId ||
          configurationRevision != _notifier.configurationRevision ||
          _notifier.isChangingConfiguration) {
        return;
      }
      final exact = briefs.where((b) => b.code == widget.classCode).toList();
      if (exact.isEmpty) {
        showGfToast(
          context,
          AppLocalizations.of(context).coursePlannerUnavailable,
          error: true,
        );
        return;
      }
      setState(() => _openingOffering = false);
      await showGfBottomSheet<void>(
        context,
        builder: (_) => _ClassListSheet(
          briefs: exact,
          courseName: widget.courseName ?? widget.courseCode!,
          expectedEpoch: epoch,
          expectedCalendar: calendar,
        ),
      );
    } catch (error) {
      if (mounted &&
          epoch == ref.read(offlineCacheEpochProvider) &&
          configurationRevision == _notifier.configurationRevision &&
          !_notifier.isChangingConfiguration) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _openingOffering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    _syncController = ref.watch(scheduleSyncControllerProvider);
    ref.listen(scheduleSyncControllerProvider, (previous, next) {
      _syncController = next;
      unawaited(next.syncOnEnter());
    });
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final GfColors colors = GfTheme.colorsOf(context);
    final bool outdated = _notifier.isDataOutdated;

    return ValueListenableBuilder<bool>(
      valueListenable: _notifier.configurationSaving,
      builder: (context, saving, child) => PopScope(
        canPop: !saving,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              excluding: saving,
              child: ExcludeFocus(
                excluding: saving,
                child: AbsorbPointer(absorbing: saving, child: child),
              ),
            ),
            if (saving)
              Positioned.fill(
                child: Semantics(
                  liveRegion: true,
                  child: ColoredBox(
                    color: colors.base100.withValues(alpha: .94),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const GfLoadingIndicator(),
                          const SizedBox(height: 12),
                          GfText(l10n.draftLocalSaving),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      child: Scaffold(
        backgroundColor: colors.base100,
        appBar: GfAppBar(
          title: GfText(l10n.scheduleTitle),
          actions: <Widget>[
            GfIconButton(
              symbol: 'plus',
              size: 44,
              tooltip: l10n.scheduleAddCustomEvent,
              onPressed: _openCustomEventSheet,
            ),
            GfPopupMenuButton<_ExportAction>(
              tooltip: l10n.scheduleExportPng,
              icon: GfSymbol('share-2', size: 20, color: colors.iconMuted),
              color: colors.base100,
              onSelected: (_ExportAction action) {
                if (action == _ExportAction.png) {
                  _exportPng();
                } else {
                  _exportCsv();
                }
              },
              itemBuilder: (BuildContext menuContext) =>
                  <PopupMenuEntry<_ExportAction>>[
                    GfPopupMenuItem<_ExportAction>(
                      value: _ExportAction.png,
                      child: GfText(l10n.scheduleExportPng),
                    ),
                    GfPopupMenuItem<_ExportAction>(
                      value: _ExportAction.csv,
                      child: GfText(l10n.scheduleExportCsv),
                    ),
                  ],
            ),
          ],
        ),
        body: !_ready
            ? const GfScheduleSkeleton()
            : !_notifier.storageReady
            ? const ScheduleStoragePanel()
            : ListView(
                controller: _pageScrollController,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: <Widget>[
                  const ScheduleStatusSummary(),
                  if (widget.courseCode?.isNotEmpty == true &&
                      widget.classCode?.isNotEmpty == true)
                    GfCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          GfText(
                            // 手搓 deep link（course+class 无 term）时不渲染学期段。
                            <String?>[
                              widget.courseName ?? widget.courseCode,
                              widget.classCode,
                              widget.termCode,
                            ].nonNulls.join(' · '),
                          ),
                          GfText(l10n.coursePlannerSelectTerm),
                          GfButton(
                            label: l10n.courseAddToPlanner,
                            loading: _openingOffering,
                            onPressed: _notifier.isMajorSelected
                                ? _openOffering
                                : null,
                          ),
                        ],
                      ),
                    ),
                  _PlanBar(notifier: _notifier, state: state),
                  const SizedBox(height: 8),
                  _ScheduleTabs(
                    task: _task,
                    onSelected: (_ScheduleTask task) {
                      FocusManager.instance.primaryFocus?.unfocus();
                      setState(() => _task = task);
                    },
                  ),
                  const SizedBox(height: 8),
                  if (_task == _ScheduleTask.filters) ...[
                    KeyedSubtree(
                      key: _configurationKey,
                      child: _ConfigRow(
                        calendars: _calendars,
                        state: state,
                        notifier: _notifier,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GfButton(
                      label: l10n.scheduleCandidates,
                      onPressed: _notifier.isMajorSelected
                          ? () =>
                                setState(() => _task = _ScheduleTask.candidates)
                          : null,
                    ),
                  ] else
                    _CollapsedConfigRow(
                      calendarName: _calendarName(
                        state.majorSelected.calendarId,
                      ),
                      state: state,
                      onTap: () =>
                          setState(() => _task = _ScheduleTask.filters),
                    ),
                  const SizedBox(height: 8),
                  if (outdated)
                    _DataOutdatedBanner(loading: _syncing, onTap: _syncLatest),
                  if (outdated) const SizedBox(height: 8),
                  _StatsFooter(state: state),
                  const SizedBox(height: 8),
                  if (_task == _ScheduleTask.timetable) ...[
                    GfText(
                      l10n.schedulerPlanDisclaimer,
                      style: GfTheme.typographyOf(context).caption,
                    ),
                    const SizedBox(height: 12),
                    _TimetableTab(
                      boundaryKey: _gridBoundaryKey,
                      sectionOverrides: _sectionOverrides,
                    ),
                  ],
                  if (_task == _ScheduleTask.selected) const _SelectedTab(),
                  // Keep the query and result state across task switches. This
                  // subtree has a stable slot; it does not own plan persistence.
                  Visibility(
                    key: const ValueKey('schedule-candidates'),
                    visible: _task == _ScheduleTask.candidates,
                    maintainState: true,
                    child: _PickTab(
                      calendarLabel: _calendarName(
                        state.majorSelected.calendarId,
                      ),
                      onConfigure: _configureScope,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _openCustomEventSheet() async {
    await showGfBottomSheet<void>(
      context,
      builder: (BuildContext sheetContext) => const _CustomEventSheet(),
    );
  }

  // ---- 同步最新 ----

  Future<void> _syncLatest() async {
    if (_syncing) return;
    _syncing = true;
    setState(() {});
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScheduleState state = _state;
    final epoch = ref.read(offlineCacheEpochProvider);
    final configurationRevision = _notifier.configurationRevision;
    bool current() =>
        mounted &&
        epoch == ref.read(offlineCacheEpochProvider) &&
        configurationRevision == _notifier.configurationRevision &&
        !_notifier.isChangingConfiguration;
    try {
      final int calendarId = state.majorSelected.calendarId ?? 0;
      final List<String> majorCodes = <String>[];
      final List<String> otherCodes = <String>[];
      for (final PkPlan plan in state.plans) {
        for (final PkStagedCourse course in plan.stagedCourses) {
          final bool exclusive = course.courseDetail.any(
            (detail) => detail.isExclusive == true,
          );
          (exclusive ? majorCodes : otherCodes).add(course.courseCode);
        }
      }
      final int? grade = state.majorSelected.grade;
      final String? major = state.majorSelected.major;
      final (int, String)? majorInfo = grade != null && (major ?? '').isNotEmpty
          ? (grade, major!)
          : null;
      final Map<String, List<PkCourseDetailBrief>> briefs = await ref
          .read(pkRepositoryProvider)
          .courseInfoSync(
            calendarId: calendarId,
            majorCourseCodes: majorCodes,
            otherCourseCodes: otherCodes,
            majorInfo: majorInfo,
          );
      if (!current()) return;
      final Map<String, List<PkCourseDetail>> detailsByCode = briefs.map(
        (String code, List<PkCourseDetailBrief> list) =>
            MapEntry(code, list.map(detailFromBrief).toList()),
      );
      final ScheduleState synced = _notifier.syncLatest(
        detailsByCode,
        syncDate: _state.latestUpdateTime,
      );
      if (!mounted || !current()) return;
      showGfToast(context, l10n.scheduleSyncedTo(synced.updateTime));
    } catch (e) {
      if (!mounted || !current()) return;
      showGfToast(context, resolveErrorMessage(l10n, e), error: true);
    } finally {
      _syncing = false;
      if (mounted) setState(() {});
    }
  }

  // ---- 导出 ----

  Future<void> _exportPng() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final RenderRepaintBoundary? boundary = _gridBoundary;
    if (boundary == null) {
      showGfToast(context, l10n.commonEmpty, error: true);
      return;
    }
    try {
      final ui.Image image = await boundary.toImage(pixelRatio: 3);
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (bytes == null) throw StateError('PNG encode failed');
      final Directory dir = Directory.systemTemp;
      final File file = File('${dir.path}/yourtj-schedule.png');
      await file.writeAsBytes(bytes.buffer.asUint8List());
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'image/png')],
          subject: l10n.scheduleExportPng,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showGfToast(context, '$e', error: true);
    }
  }

  Future<void> _exportCsv() async {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String csv = _buildCsv();
    if (csv.trim().isEmpty) {
      showGfToast(context, l10n.commonEmpty, error: true);
      return;
    }
    try {
      final Directory dir = Directory.systemTemp;
      final File file = File('${dir.path}/yourtj-schedule.csv');
      // 中文 Excel 兼容：UTF-8 BOM。
      await file.writeAsBytes(utf8.encode('\uFEFF$csv'));
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'text/csv')],
          subject: l10n.scheduleExportCsv,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showGfToast(context, '$e', error: true);
    }
  }

  /// CSV 行：课程名,星期,开始节,结束节,教师,教室,周次（一个时间段一行）。
  String _buildCsv() {
    final PkPlan plan = _notifier.activePlan;
    final StringBuffer buffer = StringBuffer();
    for (final PkStagedCourse course in plan.stagedCourses) {
      for (final PkCourseDetail detail in course.courseDetail) {
        if (detail.status != CourseStatus.selected) continue;
        for (final PkArrangement arrangement in detail.arrangementInfo) {
          final List<int> times = arrangement.occupyTime;
          if (times.isEmpty ||
              arrangement.occupyDay < 1 ||
              arrangement.occupyDay > 7) {
            continue;
          }
          final int start = times.first;
          final int end = times.length == 1 ? start : times.last;
          buffer
            ..write(_csvCell(course.courseName))
            ..write(',')
            ..write('${arrangement.occupyDay}')
            ..write(',')
            ..write('$start')
            ..write(',')
            ..write('$end')
            ..write(',')
            ..write(_csvCell(_stripTeacherCode(arrangement.teacherAndCode)))
            ..write(',')
            ..write(_csvCell(arrangement.occupyRoom))
            ..write(',')
            ..write(_csvCell(_weeksText(arrangement.occupyWeek)))
            ..write('\n');
        }
      }
    }
    return buffer.toString();
  }

  static String _csvCell(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  static String _stripTeacherCode(String teacherAndCode) {
    final List<String> names = teacherAndCode
        .split(RegExp(r'[,，、]'))
        .map((part) => part.replaceAll(RegExp(r'\([^)]*\)$'), '').trim())
        .where((part) => part.isNotEmpty)
        .toList();
    return names.join('、');
  }

  static String _weeksText(List<int> weeks) {
    final List<int> sorted = weeks.toSet().toList()..sort();
    if (sorted.isEmpty) return '';
    final StringBuffer buffer = StringBuffer();
    int runStart = sorted.first;
    int prev = sorted.first;
    for (int i = 1; i <= sorted.length; i++) {
      final int? current = i < sorted.length ? sorted[i] : null;
      if (current != null && current == prev + 1) {
        prev = current;
        continue;
      }
      if (buffer.isNotEmpty) buffer.write(',');
      buffer.write(runStart == prev ? '$runStart' : '$runStart-$prev');
      if (current != null) {
        runStart = current;
        prev = current;
      }
    }
    return buffer.toString();
  }
}

enum _ExportAction { png, csv }

/// 方案条：横向 chips（方案 N）+ 新建。
class _PlanBar extends ConsumerWidget {
  const _PlanBar({required this.notifier, required this.state});

  final ScheduleStoreNotifier notifier;
  final ScheduleState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Row(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (final PkPlan plan in state.plans)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _PlanChip(
                      label: plan.name,
                      active: plan.id == state.activePlanId,
                      onTap: () => notifier.switchPlan(plan.id),
                      onLongPress: () =>
                          _showPlanMenu(context, notifier, state, plan),
                    ),
                  ),
              ],
            ),
          ),
        ),
        GfIconButton(
          symbol: 'plus',
          size: 40,
          iconSize: 22,
          tooltip: l10n.schedulePlanNew,
          onPressed: state.plans.length >= kMaxPlans
              ? null
              : notifier.createPlan,
        ),
      ],
    );
  }
}

class _PlanChip extends StatelessWidget {
  const _PlanChip({
    required this.label,
    required this.active,
    required this.onTap,
    required this.onLongPress,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    return Material(
      color: active ? colors.primary : colors.surfaceTonal,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: GfText(
            label,
            style: TextStyle(
              color: active ? colors.primaryContent : colors.baseContent,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _showPlanMenu(
  BuildContext context,
  ScheduleStoreNotifier notifier,
  ScheduleState state,
  PkPlan plan,
) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  await showGfBottomSheet<void>(
    context,
    builder: (BuildContext sheetContext) => SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: GfText(
              plan.name,
              style: GfTheme.typographyOf(sheetContext).title3,
            ),
          ),
          GfMenuItem(
            label: l10n.schedulePlanRename,
            symbol: 'square-pen',
            onTap: () {
              Navigator.of(sheetContext).pop();
              _promptRename(context, notifier, plan);
            },
          ),
          GfMenuItem(
            label: l10n.schedulePlanClear,
            symbol: 'trash-2',
            onTap: () {
              Navigator.of(sheetContext).pop();
              notifier.clearActivePlan();
            },
          ),
          GfMenuItem(
            label: l10n.schedulePlanDelete,
            symbol: 'trash-2',
            variant: GfMenuItemVariant.danger,
            onTap: () {
              Navigator.of(sheetContext).pop();
              _confirmDelete(context, notifier, plan);
            },
          ),
          const SizedBox(height: 4),
        ],
      ),
    ),
  );
}

Future<void> _promptRename(
  BuildContext context,
  ScheduleStoreNotifier notifier,
  PkPlan plan,
) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final TextEditingController controller = TextEditingController(
    text: plan.name,
  );
  await showGfBottomSheet<void>(
    context,
    keyboardAware: true,
    builder: (BuildContext sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            GfText(
              l10n.schedulePlanRename,
              style: GfTheme.typographyOf(sheetContext).heading,
            ),
            const SizedBox(height: 10),
            GfInput(
              controller: controller,
              autofocus: true,
              labelText: l10n.schedulePlanRename,
              textInputAction: TextInputAction.done,
              onSubmitted: (String value) {
                notifier.renamePlan(plan.id, value);
                Navigator.of(sheetContext).pop();
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                GfButton(
                  label: l10n.commonCancel,
                  variant: GfButtonVariant.ghost,
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
                GfButton(
                  label: l10n.commonSave,
                  onPressed: () {
                    notifier.renamePlan(plan.id, controller.text);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _confirmDelete(
  BuildContext context,
  ScheduleStoreNotifier notifier,
  PkPlan plan,
) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  await showGfAlertDialog<void>(
    context,
    builder: (sheetContext) => GfAlertDialog(
      title: GfText(l10n.schedulePlanDelete),
      content: GfText(plan.name),
      actions: [
        GfButton(
          label: l10n.commonCancel,
          variant: GfButtonVariant.ghost,
          onPressed: () => Navigator.pop(sheetContext),
        ),
        GfButton(
          label: l10n.schedulePlanDelete,
          variant: GfButtonVariant.danger,
          onPressed: () {
            notifier.deletePlan(plan.id);
            Navigator.pop(sheetContext);
          },
        ),
      ],
    ),
  );
}

/// 折叠态配置行：单行摘要，点击展开。
class _CollapsedConfigRow extends StatelessWidget {
  const _CollapsedConfigRow({
    required this.calendarName,
    required this.state,
    required this.onTap,
  });

  final String calendarName;
  final ScheduleState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final PkMajorSelection sel = state.majorSelected;
    final String major = (sel.majorName ?? '').isNotEmpty
        ? sel.majorName!
        : (sel.major ?? '');
    final List<String> parts = <String>[
      if (calendarName.isNotEmpty) calendarName,
      if (sel.grade != null) l10n.scheduleGradeYear('${sel.grade}'),
      if (major.isNotEmpty) major,
    ];
    final String summary = parts.isEmpty
        ? '${l10n.scheduleTerm} · ${l10n.scheduleGrade} · ${l10n.scheduleMajor}'
        : parts.join(' · ');
    return Material(
      color: colors.surfaceTonal,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GfRadius.md),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(GfRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: GfText(
                  summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              GfSymbol('chevron-down', size: 20, color: colors.iconMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// 展开态配置行：学期 / 年级 / 专业三个选择器（底部弹层）。
class _ConfigRow extends ConsumerWidget {
  const _ConfigRow({
    required this.calendars,
    required this.state,
    required this.notifier,
  });

  final List<PkCalendarItem> calendars;
  final ScheduleState state;
  final ScheduleStoreNotifier notifier;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final PkMajorSelection sel = state.majorSelected;
    return Container(
      decoration: BoxDecoration(
        color: GfTheme.colorsOf(context).base100,
        borderRadius: BorderRadius.circular(GfTheme.radiiOf(context).field),
        border: Border.all(color: GfTheme.colorsOf(context).line),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _ConfigSelector(
              label: l10n.scheduleTerm,
              value: _calendarName(sel.calendarId),
              placeholder: l10n.scheduleTerm,
              onTap: () => _pickTerm(context, ref, l10n, sel),
            ),
          ),
          _SelectorDivider(),
          Expanded(
            child: _ConfigSelector(
              label: l10n.scheduleGrade,
              value: sel.grade == null
                  ? ''
                  : l10n.scheduleGradeYear('${sel.grade}'),
              placeholder: l10n.scheduleGrade,
              onTap: sel.calendarId == null
                  ? null
                  : () => _pickGrade(context, ref, l10n, sel),
            ),
          ),
          _SelectorDivider(),
          Expanded(
            child: _ConfigSelector(
              label: l10n.scheduleMajor,
              value: (sel.majorName ?? '').isNotEmpty
                  ? sel.majorName!
                  : (sel.major ?? ''),
              placeholder: l10n.scheduleMajor,
              onTap: sel.calendarId == null || sel.grade == null
                  ? null
                  : () => _pickMajor(context, ref, l10n, sel),
            ),
          ),
        ],
      ),
    );
  }

  String _calendarName(int? calendarId) {
    for (final PkCalendarItem calendar in calendars) {
      if (calendar.calendarId == calendarId) return calendar.calendarName;
    }
    return '';
  }

  bool _sameSelection(PkMajorSelection a, PkMajorSelection b) =>
      a.calendarId == b.calendarId && a.grade == b.grade && a.major == b.major;

  bool _current(
    BuildContext context,
    WidgetRef ref,
    PkMajorSelection previous,
    int epoch,
  ) =>
      context.mounted &&
      ref.read(offlineCacheEpochProvider) == epoch &&
      _sameSelection(ref.read(scheduleStoreProvider).majorSelected, previous);

  Future<void> _applySelection(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    PkMajorSelection previous,
    PkMajorSelection next,
    int epoch,
    String targetLabel,
  ) async {
    if (!_current(context, ref, previous, epoch) ||
        _sameSelection(previous, next)) {
      return;
    }
    final plans = ref.read(scheduleStoreProvider).plans;
    final snapshot = jsonEncode(plans.map((p) => p.toJson()).toList());
    bool plansCurrent() =>
        snapshot ==
        jsonEncode(
          ref.read(scheduleStoreProvider).plans.map((p) => p.toJson()).toList(),
        );
    final affected = plans
        .where(
          (p) =>
              p.stagedCourses.isNotEmpty ||
              p.selectedCourses.isNotEmpty ||
              p.customEvents.isNotEmpty,
        )
        .toList();
    if (affected.isNotEmpty) {
      var decided = false;
      void decide(BuildContext dialogContext, bool confirmed) {
        if (decided) {
          return;
        }
        decided = true;
        Navigator.pop(dialogContext, confirmed);
      }

      final confirmed = await showGfAlertDialog<bool>(
        context,
        builder: (dialogContext) => GfAlertDialog(
          title: GfText(l10n.scheduleConfigChangeTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GfText(targetLabel),
                const SizedBox(height: 12),
                GfText(
                  l10n.scheduleConfigChangeBody(
                    affected.length,
                    affected.fold(0, (sum, p) => sum + p.stagedCourses.length),
                    affected.fold(0, (sum, p) => sum + p.customEvents.length),
                  ),
                ),
                const SizedBox(height: 12),
                for (final plan in plans)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: GfText(
                      l10n.scheduleConfigChangePlan(
                        plan.name,
                        plan.stagedCourses.length,
                        plan.customEvents.length,
                      ),
                    ),
                  ),
                GfText(l10n.scheduleConfigChangeSync),
              ],
            ),
          ),
          actions: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GfDialogAction(
                  onPressed: () => decide(dialogContext, false),
                  child: GfText(l10n.commonCancel),
                ),
                const SizedBox(height: 8),
                GfDialogAction(
                  destructive: true,
                  onPressed: () => decide(dialogContext, true),
                  child: GfText(l10n.scheduleConfigChangeConfirm),
                ),
              ],
            ),
          ],
        ),
      );
      if (!context.mounted ||
          confirmed != true ||
          !_current(context, ref, previous, epoch)) {
        return;
      }
      if (!plansCurrent()) {
        showGfToast(context, l10n.scheduleConfigChangeUpdated, error: true);
        return;
      }
    }
    final saved = await ref
        .read(scheduleStoreProvider.notifier)
        .setMajorSelection(
          next,
          canWrite: () =>
              _current(context, ref, previous, epoch) && plansCurrent(),
        );
    if (!context.mounted || ref.read(offlineCacheEpochProvider) != epoch) {
      return;
    }
    if (!saved) showGfToast(context, l10n.draftLocalSaveFailed, error: true);
  }

  Future<void> _pickTerm(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    PkMajorSelection sel,
  ) async {
    final epoch = ref.read(offlineCacheEpochProvider);
    final List<PkCalendarItem> options;
    try {
      options = calendars.isNotEmpty
          ? calendars
          : await ref.read(pkRepositoryProvider).calendars();
    } catch (error) {
      if (context.mounted && _current(context, ref, sel, epoch)) {
        showGfToast(context, resolveErrorMessage(l10n, error), error: true);
      }
      return;
    }
    if (!context.mounted ||
        options.isEmpty ||
        !_current(context, ref, sel, epoch)) {
      return;
    }
    final picked = await showGfBottomSheet<PkCalendarItem>(
      context,
      builder: (_) => _ListPickerSheet<PkCalendarItem>(
        title: l10n.scheduleTerm,
        items: options,
        labelOf: (item) => item.calendarName,
        selectedOf: (item) => item.calendarId == sel.calendarId,
      ),
    );
    if (!context.mounted ||
        picked == null ||
        picked.calendarId == sel.calendarId ||
        !_current(context, ref, sel, epoch)) {
      return;
    }
    await _applySelection(
      context,
      ref,
      l10n,
      sel,
      PkMajorSelection(calendarId: picked.calendarId),
      epoch,
      picked.calendarName,
    );
  }

  Future<void> _pickGrade(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    PkMajorSelection sel,
  ) async {
    final epoch = ref.read(offlineCacheEpochProvider);
    final PkGradeList grades;
    try {
      grades = await ref
          .read(pkRepositoryProvider)
          .grades(calendarId: sel.calendarId!);
    } catch (error) {
      if (context.mounted && _current(context, ref, sel, epoch)) {
        showGfToast(context, resolveErrorMessage(l10n, error), error: true);
      }
      return;
    }
    if (!context.mounted || !_current(context, ref, sel, epoch)) {
      return;
    }
    final picked = await showGfBottomSheet<int>(
      context,
      builder: (_) => _ListPickerSheet<int>(
        title: l10n.scheduleGrade,
        items: grades.gradeList,
        labelOf: (grade) => l10n.scheduleGradeYear('$grade'),
        selectedOf: (grade) => grade == sel.grade,
      ),
    );
    if (!context.mounted ||
        picked == null ||
        picked == sel.grade ||
        !_current(context, ref, sel, epoch)) {
      return;
    }
    await _applySelection(
      context,
      ref,
      l10n,
      sel,
      PkMajorSelection(calendarId: sel.calendarId, grade: picked),
      epoch,
      l10n.scheduleGradeYear('$picked'),
    );
  }

  Future<void> _pickMajor(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    PkMajorSelection sel,
  ) async {
    final epoch = ref.read(offlineCacheEpochProvider);
    final List<PkMajor> majors;
    try {
      majors = await ref
          .read(pkRepositoryProvider)
          .majors(grade: sel.grade!, calendarId: sel.calendarId!);
    } catch (error) {
      if (context.mounted && _current(context, ref, sel, epoch)) {
        showGfToast(context, resolveErrorMessage(l10n, error), error: true);
      }
      return;
    }
    if (!context.mounted || !_current(context, ref, sel, epoch)) {
      return;
    }
    final picked = await showGfBottomSheet<PkMajor>(
      context,
      keyboardAware: true,
      builder: (_) => ScheduleMajorPicker(
        items: majors,
        selectedCode: sel.major,
        contextLabel: [
          _calendarName(sel.calendarId),
          l10n.scheduleGradeYear('${sel.grade}'),
        ].where((value) => value.isNotEmpty).join(' · '),
      ),
    );
    if (!context.mounted ||
        picked == null ||
        picked.code == sel.major ||
        !_current(context, ref, sel, epoch)) {
      return;
    }
    await _applySelection(
      context,
      ref,
      l10n,
      sel,
      PkMajorSelection(
        calendarId: sel.calendarId,
        grade: sel.grade,
        major: picked.code,
        majorName: picked.name,
      ),
      epoch,
      picked.name,
    );
  }
}

class _SelectorDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: GfTheme.colorsOf(context).line,
    );
  }
}

class _ConfigSelector extends StatelessWidget {
  const _ConfigSelector({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
  });

  final String label;
  final String value;
  final String placeholder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final bool hasValue = value.isNotEmpty;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(GfRadius.xs),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  GfText(
                    label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: colors.iconMuted,
                    ),
                  ),
                  const SizedBox(height: 1),
                  GfText(
                    hasValue ? value : placeholder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: hasValue ? colors.baseContent : colors.iconMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 2),
            GfSymbol('chevron-down', size: 18, color: colors.iconMuted),
          ],
        ),
      ),
    );
  }
}

/// 通用单项选择 sheet。
class _ListPickerSheet<T> extends StatelessWidget {
  const _ListPickerSheet({
    required this.title,
    required this.items,
    required this.labelOf,
    required this.selectedOf,
  });

  final String title;
  final List<T> items;
  final String Function(T item) labelOf;
  final bool Function(T item) selectedOf;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          GfSheetHeader(title: title),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  GfDivider(inset: 16, color: colors.separator),
              itemBuilder: (context, index) {
                final T item = items[index];
                final bool isSelected = selectedOf(item);
                return GfSettingRow(
                  title: labelOf(item),
                  trailing: isSelected
                      ? GfSymbol('check', size: 18, color: colors.primary)
                      : const SizedBox.shrink(),
                  onTap: () => Navigator.of(context).pop(item),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// 过期横幅：教务数据已更新，点击同步。
class _DataOutdatedBanner extends StatelessWidget {
  const _DataOutdatedBanner({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final GfRadii radii = GfTheme.radiiOf(context);
    return Material(
      color: colors.warning.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radii.box),
        side: BorderSide(color: colors.warning.withValues(alpha: 0.35)),
      ),
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(radii.box),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              GfSymbol('circle-alert', size: 18, color: colors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: GfText(
                  l10n.scheduleDataOutdated,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (loading)
                const GfLoadingIndicator(small: true)
              else
                GfText(
                  l10n.scheduleSyncLatest,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ScheduleTask { filters, candidates, selected, timetable }

/// One page-local task track; every region uses the same schedule store.
class _ScheduleTabs extends StatelessWidget {
  const _ScheduleTabs({required this.task, required this.onSelected});
  final _ScheduleTask task;
  final ValueChanged<_ScheduleTask> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return GfTabBar(
      tabs: [
        GfTab(label: l10n.scheduleFilters, value: _ScheduleTask.filters),
        GfTab(label: l10n.scheduleCandidates, value: _ScheduleTask.candidates),
        GfTab(label: l10n.scheduleSelected, value: _ScheduleTask.selected),
        GfTab(label: l10n.scheduleTabTimetable, value: _ScheduleTask.timetable),
      ],
      selected: task,
      onSelected: (value) => onSelected(value as _ScheduleTask),
    );
  }
}

/// Selected classes are independent of the currently displayed timetable week.
/// Render every arrangement without line limits, including unscheduled classes.
class _SelectedTab extends ConsumerWidget {
  const _SelectedTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(scheduleStoreProvider);
    final notifier = ref.read(scheduleStoreProvider.notifier);
    final plan = notifier.activePlan;
    final l10n = AppLocalizations.of(context);
    final selected = [
      for (final course in plan.stagedCourses)
        for (final detail in course.courseDetail)
          if (plan.selectedCourses.contains(detail.code)) (course, detail),
    ];
    if (selected.isEmpty) return GfEmpty(message: l10n.commonEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (course, detail) in selected)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GfCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GfText(
                    course.courseName,
                    style: GfTheme.typographyOf(context).title3,
                  ),
                  GfText('${course.courseCode} · ${detail.code}'),
                  GfText(l10n.scheduleSelected),
                  if (detail.teachers.isNotEmpty)
                    GfText(
                      detail.teachers.map((t) => t.teacherName).join(' · '),
                    ),
                  for (final arrangement in detail.arrangementInfo) ...[
                    GfText(
                      [
                        if (arrangement.occupyDay >= 1 &&
                            arrangement.occupyDay <= 7)
                          [
                            l10n.scheduleDayMon,
                            l10n.scheduleDayTue,
                            l10n.scheduleDayWed,
                            l10n.scheduleDayThu,
                            l10n.scheduleDayFri,
                            l10n.scheduleDaySat,
                            l10n.scheduleDaySun,
                          ][arrangement.occupyDay - 1],
                        l10n.schedulePeriodRange(
                          arrangement.occupyTime.join(', '),
                        ),
                      ].join(' · '),
                    ),
                    GfText(
                      [
                        l10n.scheduleWeeksN(
                          formatWeeksText(arrangement.occupyWeek),
                        ),
                        if (arrangement.occupyRoom.isNotEmpty)
                          arrangement.occupyRoom,
                        if (arrangement.teacherAndCode.isNotEmpty)
                          arrangement.teacherAndCode,
                      ].join(' · '),
                    ),
                  ],
                  for (final conflict in findClassConflicts(
                    detail,
                    state.occupied,
                  ))
                    GfText(
                      l10n.scheduleConflictWith(
                        conflict.courseName.isNotEmpty
                            ? conflict.courseName
                            : conflict.code,
                      ),
                      style: TextStyle(color: GfTheme.colorsOf(context).error),
                    ),
                  const SizedBox(height: 8),
                  GfButton(
                    label: l10n.scheduleRemoveCourse,
                    variant: GfButtonVariant.outline,
                    expanded: true,
                    onPressed: () => notifier.deselectClass(detail.code),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// 课表 tab（周次过滤 + 自绘网格）。
class _TimetableTab extends ConsumerWidget {
  const _TimetableTab({
    required this.boundaryKey,
    required this.sectionOverrides,
  });

  final GlobalKey boundaryKey;
  final List<SectionTime> sectionOverrides;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final ScheduleGridData grid = state.grid;
    final int maxRows = maxRowsForCalendar(state.majorSelected.calendarId);
    final List<SectionTime> times = sectionTimesFor(
      maxRows,
      sectionOverrides.isEmpty ? null : sectionOverrides,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _WeekFilter(
            week: state.weekView.week,
            onChanged: (int? week) => ref
                .read(scheduleStoreProvider.notifier)
                .setWeekView(PkWeekView(week: week, useCurrent: false)),
          ),
        ),
        RepaintBoundary(
          key: boundaryKey,
          child: ScheduleTimeGrid(
            emptyLabel: state.stats.courseCount == 0
                ? AppLocalizations.of(context).commonEmpty
                : null,
            grid: grid,
            times: times,
            onTapEmptyCell:
                ref.read(scheduleStoreProvider.notifier).isMajorSelected
                ? (day, section) => _openCellPicker(context, ref, day, section)
                : null,
            onTapCourse: (course) => _openCourseDetail(context, ref, course),
          ),
        ),
      ],
    );
  }

  Future<void> _openCellPicker(
    BuildContext context,
    WidgetRef ref,
    int day,
    int section,
  ) async {
    final ScheduleStoreNotifier notifier = ref.read(
      scheduleStoreProvider.notifier,
    );
    final ScheduleState state = ref.read(scheduleStoreProvider);
    if (!notifier.isMajorSelected) return;
    final PkCoursesByTimeResult result;
    try {
      result = await ref
          .read(pkRepositoryProvider)
          .coursesByTime(
            calendarId: state.majorSelected.calendarId!,
            day: day,
            section: section,
          );
    } catch (e) {
      if (context.mounted) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), e),
          error: true,
        );
      }
      return;
    }
    if (!context.mounted) return;
    await showGfBottomSheet<void>(
      context,
      builder: (BuildContext sheetContext) =>
          _CellPickerSheet(day: day, section: section, result: result),
    );
  }

  Future<void> _openCourseDetail(
    BuildContext context,
    WidgetRef ref,
    PkCourseOnTable course,
  ) async {
    if (course.code.startsWith(kCustomEventCodePrefix)) return;
    await showGfBottomSheet<void>(
      context,
      builder: (BuildContext sheetContext) =>
          _CourseDetailSheet(course: course),
    );
  }
}

/// 周次过滤控件。
class _WeekFilter extends StatelessWidget {
  const _WeekFilter({required this.week, required this.onChanged});

  final int? week;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.only(left: 12, right: 4),
      decoration: BoxDecoration(
        color: colors.surfaceTonal,
        borderRadius: BorderRadius.circular(GfRadius.md),
      ),
      child: Row(
        children: <Widget>[
          GfSymbol('calendar-days', size: 16, color: colors.iconMuted),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: GfDropdownButton<int?>(
                value: week,
                isExpanded: true,
                isDense: false,
                dropdownColor: colors.base100,
                icon: const GfSymbol('chevron-down', size: 20),
                items: <DropdownMenuItem<int?>>[
                  DropdownMenuItem<int?>(
                    value: null,
                    child: GfText(
                      l10n.scheduleWeekAll,
                      style: TextStyle(fontSize: 13, color: colors.baseContent),
                    ),
                  ),
                  for (int w = 1; w <= kMaxWeek; w++)
                    DropdownMenuItem<int?>(
                      value: w,
                      child: GfText(
                        l10n.scheduleWeekN(w),
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.baseContent,
                        ),
                      ),
                    ),
                ],
                onChanged: (int? value) => onChanged(value),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 底部统计卡（当前方案）。
class _StatsFooter extends StatelessWidget {
  const _StatsFooter({required this.state});

  final ScheduleState state;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final ScheduleStats stats = state.stats;
    final String creditText = stats.totalCredit.toStringAsFixed(
      stats.totalCredit % 1 == 0 ? 0 : 1,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Wrap(
        spacing: 14,
        runSpacing: 6,
        children: [
          GfText(
            l10n.scheduleStatsCourses(stats.courseCount),
            style: TextStyle(
              color: colors.baseContent,
              fontWeight: FontWeight.w600,
            ),
          ),
          GfText(
            '$creditText ${l10n.scheduleStatsCredits}',
            style: TextStyle(color: colors.iconMuted),
          ),
          GfText(
            '${stats.totalHours} ${l10n.scheduleStatsHours}',
            style: TextStyle(color: colors.iconMuted),
          ),
          GfText(
            '${stats.conflictCount} ${l10n.scheduleStatsConflicts}',
            style: TextStyle(
              color: stats.conflictCount > 0 ? colors.error : colors.iconMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// 选课 tab：必修 / 选修 / 搜索。
class _PickTab extends ConsumerStatefulWidget {
  const _PickTab({required this.calendarLabel, required this.onConfigure});
  final String calendarLabel;
  final VoidCallback onConfigure;

  @override
  ConsumerState<_PickTab> createState() => _PickTabState();
}

class _PickTabState extends ConsumerState<_PickTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  int _segment = 0;
  final TextEditingController _searchController = TextEditingController();
  final GlobalKey _searchAnchor = GlobalKey();
  TextEditingValue _searchValue = TextEditingValue.empty;
  Timer? _debounce;
  int _generation = 0;
  bool _loading = false;
  String? _error;

  List<PkCourseByMajorItem> _compulsory = const <PkCourseByMajorItem>[];
  List<PkCourseByNatureItem> _optionalGroups = const <PkCourseByNatureItem>[];
  List<PkSearchCourseItem> _searchResults = const <PkSearchCourseItem>[];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    Future<void>.microtask(_loadCurrentSegment);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentSegment() async {
    if (!mounted) return;
    if (_segment == 2) {
      await _runSearch();
      return;
    }
    final ScheduleState state = ref.read(scheduleStoreProvider);
    if (!_hasMajorSelection(state)) {
      setState(() => _loading = false);
      return;
    }
    final int generation = ++_generation;
    final int segment = _segment;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (segment == 0) {
        final List<PkCourseByMajorItem> courses = await ref
            .read(pkRepositoryProvider)
            .coursesByMajor(
              grade: state.majorSelected.grade!,
              code: state.majorSelected.major!,
              calendarId: state.majorSelected.calendarId!,
            );
        if (!mounted || generation != _generation) return;
        setState(() {
          _compulsory = courses;
          _loading = false;
          _error = null;
        });
      } else if (segment == 1) {
        final List<PkOptionalType> types = await ref
            .read(pkRepositoryProvider)
            .optionalTypes(calendarId: state.majorSelected.calendarId!);
        if (!mounted || generation != _generation) return;
        final List<PkCourseByNatureItem> groups = await ref
            .read(pkRepositoryProvider)
            .coursesByNature(
              calendarId: state.majorSelected.calendarId!,
              ids: types.map((PkOptionalType t) => t.courseLabelId).toList(),
            );
        if (!mounted || generation != _generation) return;
        setState(() {
          _optionalGroups = groups;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = resolveErrorMessage(AppLocalizations.of(context), e);
      });
    }
  }

  bool _hasMajorSelection(ScheduleState state) {
    return state.majorSelected.calendarId != null &&
        state.majorSelected.grade != null &&
        state.majorSelected.major != null &&
        state.majorSelected.major!.isNotEmpty;
  }

  bool _isComposing(TextEditingValue value) =>
      value.composing.isValid && !value.composing.isCollapsed;

  void _onSearchChanged() {
    final TextEditingValue value = _searchController.value;
    final bool composing = _isComposing(value);
    if (value.text == _searchValue.text &&
        composing == _isComposing(_searchValue)) {
      return;
    }
    _searchValue = value;
    _debounce?.cancel();
    // Invalidate even during debounce/composition, before a newer request starts.
    _generation++;
    setState(() {
      _searchResults = const <PkSearchCourseItem>[];
      _loading = false;
      _error = null;
    });
    if (_segment != 2 || composing || value.text.trim().isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 350), _runSearch);
  }

  void _submitSearch(String _) {
    _debounce?.cancel();
    _runSearch();
  }

  Future<void> _runSearch() async {
    if (!mounted || _segment != 2 || _isComposing(_searchController.value)) {
      return;
    }
    final ScheduleState state = ref.read(scheduleStoreProvider);
    if (!_hasMajorSelection(state)) return;
    final String query = _searchController.text.trim();
    final int generation = ++_generation;
    if (query.isEmpty) {
      setState(() {
        _searchResults = const <PkSearchCourseItem>[];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final PkSearchResult result = await ref
          .read(pkRepositoryProvider)
          .searchCourses(
            calendarId: state.majorSelected.calendarId!,
            courseName: query,
          );
      if (!mounted || generation != _generation) return;
      setState(() {
        _searchResults = result.courses;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = resolveErrorMessage(AppLocalizations.of(context), e);
      });
    }
  }

  void _switchSegment(int segment) {
    if (_segment == segment) return;
    _debounce?.cancel();
    _generation++;
    setState(() {
      _segment = segment;
      _loading = false;
      _error = null;
    });
    _loadCurrentSegment();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    ref.listen(
      scheduleStoreProvider.select(
        (state) => (
          state.majorSelected.calendarId,
          state.majorSelected.grade,
          state.majorSelected.major,
        ),
      ),
      (_, _) {
        _debounce?.cancel();
        final generation = ++_generation;
        Future<void>.microtask(() {
          if (!mounted || generation != _generation) return;
          setState(() {
            _compulsory = [];
            _optionalGroups = [];
            _searchResults = [];
            _error = null;
            _loading = false;
          });
          unawaited(_loadCurrentSegment());
        });
      },
    );
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final term = widget.calendarLabel.isNotEmpty
        ? widget.calendarLabel
        : '${l10n.scheduleTerm} ${state.majorSelected.calendarId ?? '—'}';
    final scope = [
      term,
      if (state.majorSelected.grade != null)
        l10n.scheduleGradeYear('${state.majorSelected.grade}'),
      state.majorSelected.majorName ?? state.majorSelected.major ?? '',
    ].where((part) => part.isNotEmpty).join(' · ');
    final missing = [
      if (state.majorSelected.calendarId == null) l10n.scheduleTerm,
      if (state.majorSelected.grade == null) l10n.scheduleGrade,
      if (state.majorSelected.major?.isNotEmpty != true) l10n.scheduleMajor,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GfTabBar(
          tabs: [
            GfTab(label: l10n.scheduleCompulsory, value: 0),
            GfTab(label: l10n.scheduleOptional, value: 1),
            GfTab(label: l10n.commonSearch, value: 2),
          ],
          selected: _segment,
          onSelected: (value) => _switchSegment(value as int),
        ),
        const SizedBox(height: 6),
        if (!_hasMajorSelection(state))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: GfEmpty(
              message: l10n.scheduleSetupTitle,
              description: l10n.scheduleSetupMissing(missing),
              action: GfButton(
                key: const Key('schedule-configure-scope'),
                label: l10n.scheduleConfigureScope,
                onPressed: widget.onConfigure,
              ),
            ),
          )
        else if (_segment == 2)
          // Keep the field mounted while only its results load or fail.
          _SearchPane(
            key: _searchAnchor,
            term: term,
            onConfigure: widget.onConfigure,
            controller: _searchController,
            results: _searchResults,
            loading: _loading,
            error: _error,
            onSubmitted: _submitSearch,
            onRetry: _runSearch,
            onPick: (PkSearchCourseItem course) => _pickSearchCourse(course),
          )
        else if (_loading)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: GfLoadingIndicator()),
          )
        else if (_error != null)
          GfErrorRetry(message: _error!, onRetry: _loadCurrentSegment)
        else if (_segment == 0)
          _CourseList(
            emptyState: _emptyCourses(l10n, l10n.scheduleNoCompulsory, scope),
            children: <Widget>[
              for (final PkCourseByMajorItem course in _compulsory)
                _CourseRow(
                  key: ValueKey<String>('comp-${course.courseCode}'),
                  name: course.courseName,
                  code: course.courseCode,
                  credit: course.credit,
                  faculty: course.faculty,
                  teacherText: _majorTeacherText(course),
                  onTap: () => _openClasses(
                    context,
                    course.courseCode,
                    courseName: course.courseName,
                  ),
                ),
            ],
          )
        else if (_segment == 1)
          _CourseList(
            emptyState: _emptyCourses(l10n, l10n.scheduleNoOptional, term),
            children: <Widget>[
              for (final PkCourseByNatureItem group in _optionalGroups.where(
                (group) => group.courses.isNotEmpty,
              )) ...<Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: GfText(
                    group.courseLabelName,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: GfTheme.colorsOf(
                        context,
                      ).baseContent.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                for (final PkNatureCourseItem course in group.courses)
                  _CourseRow(
                    key: ValueKey<String>('opt-${course.courseCode}'),
                    name: course.courseName,
                    code: course.courseCode,
                    credit: course.credit,
                    faculty: course.faculty,
                    teacherText: '',
                    onTap: () => _openClasses(
                      context,
                      course.courseCode,
                      courseName: course.courseName,
                    ),
                  ),
              ],
            ],
          ),
      ],
    );
  }

  Widget _emptyCourses(AppLocalizations l, String title, String scope) =>
      GfEmpty(
        message: title,
        description:
            '${l.scheduleCourseScope(scope)}\n${l.scheduleEmptyCourseHint}',
        action: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GfButton(
              key: const Key('schedule-configure-scope'),
              label: l.scheduleConfigureScope,
              variant: GfButtonVariant.tonal,
              size: GfButtonSize.small,
              onPressed: widget.onConfigure,
            ),
            const SizedBox(height: 6),
            GfButton(
              key: const Key('schedule-find-by-name'),
              label: l.scheduleSearchHint,
              variant: GfButtonVariant.ghost,
              size: GfButtonSize.small,
              onPressed: () {
                _switchSegment(2);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  final target = _searchAnchor.currentContext;
                  if (mounted && target != null) {
                    unawaited(
                      Scrollable.ensureVisible(
                        target,
                        duration: GfMotion.duration(target, GfMotion.layout),
                      ),
                    );
                  }
                });
              },
            ),
          ],
        ),
      );

  String _majorTeacherText(PkCourseByMajorItem course) {
    final List<String> names = <String>[];
    for (final PkCourseClassItem item in course.courses) {
      for (final PkTeacherRef teacher in item.teachers) {
        if (teacher.teacherName.isNotEmpty) names.add(teacher.teacherName);
      }
    }
    return names.toSet().join('、');
  }

  Future<void> _openClasses(
    BuildContext context,
    String courseCode, {
    String? courseName,
  }) async {
    final ScheduleState state = ref.read(scheduleStoreProvider);
    final int calendarId = state.majorSelected.calendarId!;
    final List<PkCourseDetailBrief> briefs;
    try {
      briefs = await ref
          .read(pkRepositoryProvider)
          .courseDetails(calendarId: calendarId, courseCode: courseCode);
    } catch (e) {
      if (context.mounted) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), e),
          error: true,
        );
      }
      return;
    }
    if (!context.mounted) return;
    await showGfBottomSheet<void>(
      context,
      builder: (BuildContext sheetContext) =>
          _ClassListSheet(briefs: briefs, courseName: courseName ?? courseCode),
    );
  }

  Future<void> _pickSearchCourse(PkSearchCourseItem course) async {
    final ScheduleState state = ref.read(scheduleStoreProvider);
    final int calendarId = state.majorSelected.calendarId!;
    final List<PkCourseDetailBrief> briefs;
    try {
      briefs = await ref
          .read(pkRepositoryProvider)
          .courseDetails(calendarId: calendarId, courseCode: course.courseCode);
    } catch (e) {
      if (mounted) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), e),
          error: true,
        );
      }
      return;
    }
    if (!mounted || briefs.isEmpty) return;
    await showGfBottomSheet<void>(
      context,
      builder: (BuildContext sheetContext) =>
          _ClassListSheet(briefs: briefs, courseName: course.courseName),
    );
  }
}

/// 选课列表容器。
class _CourseList extends StatelessWidget {
  const _CourseList({required this.emptyState, required this.children});

  final Widget emptyState;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: emptyState,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

/// 课程行。
class _CourseRow extends StatelessWidget {
  const _CourseRow({
    super.key,
    required this.name,
    required this.code,
    required this.credit,
    required this.faculty,
    required this.teacherText,
    required this.onTap,
  });

  final String name;
  final String code;
  final double credit;
  final String faculty;
  final String teacherText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final String creditText = credit.toStringAsFixed(credit % 1 == 0 ? 0 : 1);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: colors.separator,
              width: gfHairline(context),
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  GfText(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colors.baseContent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  GfText(
                    <String>[
                      code,
                      '$creditText ${l10n.scheduleStatsCredits}',
                      if (faculty.isNotEmpty) faculty,
                      if (teacherText.isNotEmpty) teacherText,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: colors.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: GfSymbol(
                'chevron-right',
                size: 18,
                color: colors.iconMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 搜索面板。
class _SearchPane extends StatelessWidget {
  const _SearchPane({
    super.key,
    required this.term,
    required this.onConfigure,
    required this.controller,
    required this.results,
    required this.loading,
    required this.error,
    required this.onSubmitted,
    required this.onRetry,
    required this.onPick,
  });

  final String term;
  final VoidCallback onConfigure;
  final TextEditingController controller;
  final List<PkSearchCourseItem> results;
  final bool loading;
  final String? error;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onRetry;
  final void Function(PkSearchCourseItem course) onPick;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GfSearchField(
          key: const Key('schedule-course-search'),
          controller: controller,
          hintText: l10n.scheduleSearchHint,
          clearLabel: l10n.courseCopyClearSearch,
          onSubmitted: onSubmitted,
        ),
        const SizedBox(height: 6),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(28),
            child: Center(child: GfLoadingIndicator()),
          )
        else if (error != null)
          GfErrorRetry(message: error!, onRetry: onRetry)
        else if (results.isEmpty && controller.text.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: GfEmpty(
              key: const Key('schedule-search-no-match'),
              message: l10n.scheduleSearchNoMatch(controller.text.trim()),
              description: l10n.scheduleSearchScope(term),
              action: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GfButton(
                    key: const Key('schedule-clear-query'),
                    label: l10n.courseCopyClearSearch,
                    variant: GfButtonVariant.tonal,
                    size: GfButtonSize.small,
                    onPressed: () {
                      controller.clear();
                      onSubmitted('');
                    },
                  ),
                  const SizedBox(height: 6),
                  GfButton(
                    key: const Key('schedule-configure-scope'),
                    label: l10n.scheduleConfigureScope,
                    variant: GfButtonVariant.ghost,
                    size: GfButtonSize.small,
                    onPressed: onConfigure,
                  ),
                ],
              ),
            ),
          )
        else if (results.isEmpty)
          GfEmpty(
            message: l10n.scheduleSearchReady,
            description: l10n.scheduleSearchScope(term),
          )
        else
          for (final PkSearchCourseItem course in results)
            _SearchRow(course: course, onTap: () => onPick(course)),
      ],
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({required this.course, required this.onTap});

  final PkSearchCourseItem course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final String creditText = course.credit.toStringAsFixed(
      course.credit % 1 == 0 ? 0 : 1,
    );
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: colors.separator,
              width: gfHairline(context),
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            GfText(
              course.courseName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: colors.baseContent,
              ),
            ),
            const SizedBox(height: 2),
            GfText(
              <String>[
                course.courseCode,
                '$creditText ${l10n.scheduleStatsCredits}',
                if (course.faculty.isNotEmpty) course.faculty,
              ].join(' · '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: colors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// 教学班列表 sheet（点选即上表；stay-open 可连续加同课时段）。
class _ClassListSheet extends ConsumerWidget {
  const _ClassListSheet({
    required this.briefs,
    required this.courseName,
    this.expectedEpoch,
    this.expectedCalendar,
  });
  final int? expectedEpoch, expectedCalendar;

  final List<PkCourseDetailBrief> briefs;
  final String courseName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    if ((expectedEpoch != null &&
            ref.watch(offlineCacheEpochProvider) != expectedEpoch) ||
        (expectedCalendar != null &&
            state.majorSelected.calendarId != expectedCalendar)) {
      // 父页面状态已被围栏，重开由用户重新触发交接；点击关闭 sheet 避免死胡同。
      return InkWell(
        onTap: () => Navigator.of(context).maybePop(),
        child: GfEmpty(message: l10n.commonRetry),
      );
    }
    final PkPlan active = state.plans.firstWhere(
      (PkPlan plan) => plan.id == state.activePlanId,
      orElse: () => state.plans.first,
    );
    final ScheduleStoreNotifier notifier = ref.read(
      scheduleStoreProvider.notifier,
    );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: GfText(
              l10n.schedulePickClass,
              style: GfTheme.typographyOf(context).title3,
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: <Widget>[
                if (briefs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: GfText(
                        l10n.commonEmpty,
                        style: TextStyle(fontSize: 13, color: colors.iconMuted),
                      ),
                    ),
                  ),
                for (final PkCourseDetailBrief brief in briefs)
                  _ClassRow(
                    brief: brief,
                    selected: active.selectedCourses.contains(brief.code),
                    conflicts: findClassConflicts(
                      detailFromBrief(brief),
                      state.occupied,
                    ),
                    onTap: () {
                      final StageCourseResult result = notifier.selectClass(
                        detailFromBrief(brief),
                        courseName,
                      );
                      if (result.conflicts.isNotEmpty) {
                        showGfToast(context, l10n.scheduleConflictBadge);
                      } else {
                        showGfToast(context, l10n.scheduleSelected);
                      }
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _ClassRow extends StatelessWidget {
  const _ClassRow({
    required this.brief,
    required this.selected,
    required this.conflicts,
    required this.onTap,
  });

  final PkCourseDetailBrief brief;
  final bool selected;
  final List<PkConflictItem> conflicts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final bool hasConflict = !selected && conflicts.isNotEmpty;
    final List<String> teachers = brief.teachers
        .map((PkTeacherRef t) => t.teacherName)
        .where((String s) => s.isNotEmpty)
        .toList();
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: hasConflict ? colors.error.withValues(alpha: 0.04) : null,
          border: Border(
            left: hasConflict
                ? BorderSide(
                    color: colors.error.withValues(alpha: 0.8),
                    width: 3,
                  )
                : BorderSide.none,
            bottom: BorderSide(
              color: colors.separator,
              width: gfHairline(context),
            ),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: GfText(
                          brief.code,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colors.baseContent,
                          ),
                        ),
                      ),
                      if (selected) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(GfRadius.xs),
                          ),
                          child: GfText(
                            l10n.scheduleSelected,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: colors.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (hasConflict) ...<Widget>[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.error.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(GfRadius.xs),
                        border: Border.all(
                          color: colors.error.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          GfSymbol(
                            'circle-alert',
                            size: 13,
                            color: colors.error,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: GfText(
                              conflicts.length == 1
                                  ? l10n.scheduleConflictWith(
                                      conflicts.first.courseName.isNotEmpty
                                          ? conflicts.first.courseName
                                          : conflicts.first.code,
                                    )
                                  : l10n.scheduleConflictsWith(
                                      conflicts.first.courseName.isNotEmpty
                                          ? conflicts.first.courseName
                                          : conflicts.first.code,
                                      conflicts.length,
                                    ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: colors.error,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GfText(
                            l10n.scheduleConflictCanAdd,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: colors.error.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  GfText(
                    _timeSummary(context, brief),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.3,
                      color: hasConflict
                          ? colors.error.withValues(alpha: 0.85)
                          : colors.textSecondary,
                    ),
                  ),
                  if (teachers.isNotEmpty)
                    GfText(
                      teachers.join('、'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: colors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GfSymbol(
              selected ? 'circle-check' : 'plus',
              size: 20,
              color: selected
                  ? colors.primary
                  : (hasConflict ? colors.error : colors.primary),
            ),
          ],
        ),
      ),
    );
  }

  String _timeSummary(BuildContext context, PkCourseDetailBrief brief) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<String> days = <String>[
      l10n.scheduleDayMon,
      l10n.scheduleDayTue,
      l10n.scheduleDayWed,
      l10n.scheduleDayThu,
      l10n.scheduleDayFri,
      l10n.scheduleDaySat,
      l10n.scheduleDaySun,
    ];
    final List<String> parts = <String>[];
    for (final PkArrangementInfo a in brief.arrangementInfo) {
      final int? day = a.occupyDay;
      final List<int> times = a.occupyTime ?? const <int>[];
      if (day == null || day < 1 || day > 7 || times.isEmpty) continue;
      final String span = times.length == 1
          ? '${times.first}'
          : '${times.first}-${times.last}';
      final String weeks = formatWeeksText(a.occupyWeek);
      parts.add(
        [
          days[day - 1],
          l10n.schedulePeriodRange(span),
          if (weeks.isNotEmpty) l10n.scheduleWeeksN(weeks),
        ].join(' · '),
      );
    }
    return parts.take(3).join('; ');
  }
}

/// 空格选课 sheet（该时段全校课程）。
class _CellPickerSheet extends ConsumerWidget {
  const _CellPickerSheet({
    required this.day,
    required this.section,
    required this.result,
  });

  final int day;
  final int section;
  final PkCoursesByTimeResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final List<String> days = <String>[
      l10n.scheduleDayMon,
      l10n.scheduleDayTue,
      l10n.scheduleDayWed,
      l10n.scheduleDayThu,
      l10n.scheduleDayFri,
      l10n.scheduleDaySat,
      l10n.scheduleDaySun,
    ];
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final ScheduleStoreNotifier notifier = ref.read(
      scheduleStoreProvider.notifier,
    );
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: GfText(
              '${days[day - 1]} · ${l10n.schedulePeriodRange('$section')}',
              style: GfTheme.typographyOf(context).title3,
            ),
          ),
          if (!result.auxiliaryReady)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: GfStatusMessage(message: l10n.scheduleDegraded),
            ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: <Widget>[
                if (result.courses.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: GfText(
                        l10n.commonEmpty,
                        style: TextStyle(fontSize: 13, color: colors.iconMuted),
                      ),
                    ),
                  ),
                for (final PkSearchCourseItem course in result.courses)
                  _CellCourseRow(
                    course: course,
                    onTap: () => _pick(context, ref, state, notifier, course),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    ScheduleState state,
    ScheduleStoreNotifier notifier,
    PkSearchCourseItem course,
  ) async {
    final List<PkCourseDetailBrief> briefs;
    try {
      briefs = await ref
          .read(pkRepositoryProvider)
          .courseDetails(
            calendarId: state.majorSelected.calendarId!,
            courseCode: course.courseCode,
          );
    } catch (e) {
      if (context.mounted) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), e),
          error: true,
        );
      }
      return;
    }
    if (!context.mounted) return;
    // 命中该时段的班级优先。
    PkCourseDetailBrief? target;
    for (final PkCourseDetailBrief brief in briefs) {
      final bool hit = brief.arrangementInfo.any(
        (PkArrangementInfo a) =>
            a.occupyDay == day && (a.occupyTime ?? <int>[]).contains(section),
      );
      if (hit) {
        target = brief;
        break;
      }
    }
    target ??= briefs.isNotEmpty ? briefs.first : null;
    if (target == null) return;
    final StageCourseResult addResult = notifier.selectClass(
      detailFromBrief(target),
      course.courseName,
    );
    if (!context.mounted) return;
    final AppLocalizations l10n = AppLocalizations.of(context);
    if (addResult.conflicts.isNotEmpty) {
      showGfToast(context, l10n.scheduleConflictBadge);
    } else {
      showGfToast(context, l10n.scheduleSelected);
    }
    Navigator.of(context).pop();
  }
}

class _CellCourseRow extends StatelessWidget {
  const _CellCourseRow({required this.course, required this.onTap});

  final PkSearchCourseItem course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: colors.separator,
              width: gfHairline(context),
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  GfText(
                    course.courseName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: colors.baseContent,
                    ),
                  ),
                  GfText(
                    '${course.courseCode} · ${course.faculty}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: colors.textSecondary),
                  ),
                ],
              ),
            ),
            GfSymbol('plus', size: 20, color: colors.primary),
          ],
        ),
      ),
    );
  }
}

/// 课程详情 sheet（课表课程点击；含 P13 课评摘要 + 退课）。
class _CourseDetailSheet extends ConsumerWidget {
  const _CourseDetailSheet({required this.course});

  final PkCourseOnTable course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final ScheduleStoreNotifier notifier = ref.read(
      scheduleStoreProvider.notifier,
    );
    final String teacher = teacherNameOf(course);
    final String room = course.occupyRoom ?? '';
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      GfText(
                        course.courseName,
                        style: GfTheme.typographyOf(context).title3,
                      ),
                      GfText(
                        course.code,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                GfIconButton(
                  symbol: 'x',
                  size: 36,
                  iconSize: 18,
                  tooltip: l10n.commonClose,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            GfText(
              <String>[
                if (teacher.isNotEmpty) teacher,
                if (room.isNotEmpty) room,
              ].join(' · '),
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const SizedBox(height: 6),
            if ((course.arrangementText ?? '').isNotEmpty)
              GfText(
                course.arrangementText!,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: colors.textSecondary,
                ),
              ),
            const SizedBox(height: 12),
            _ReviewBriefPanel(course: course),
            const SizedBox(height: 12),
            GfButton(
              label: l10n.scheduleRemoveCourse,
              variant: GfButtonVariant.outline,
              expanded: true,
              onPressed: () {
                notifier.deselectClass(course.code);
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// P13 课评摘要（异步加载；courseId==0 → scheduleNoReviewData）。
class _ReviewBriefPanel extends ConsumerStatefulWidget {
  const _ReviewBriefPanel({required this.course});

  final PkCourseOnTable course;

  @override
  ConsumerState<_ReviewBriefPanel> createState() => _ReviewBriefPanelState();
}

class _ReviewBriefPanelState extends ConsumerState<_ReviewBriefPanel> {
  bool _loading = true;
  PkReviewBrief? _brief;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ScheduleState state = ref.read(scheduleStoreProvider);
    final PkPlan active = state.plans.firstWhere(
      (PkPlan plan) => plan.id == state.activePlanId,
      orElse: () => state.plans.first,
    );
    int? teachingClassId;
    for (final PkStagedCourse staged in active.stagedCourses) {
      if (staged.courseCode != getCourseBaseCode(widget.course.code)) continue;
      for (final PkCourseDetail detail in staged.courseDetail) {
        if (detail.code == widget.course.code) {
          teachingClassId = detail.teachingClassId;
          break;
        }
      }
    }
    try {
      final PkReviewBrief brief = await ref
          .read(pkRepositoryProvider)
          .courseReviewBrief(
            courseCode: getCourseBaseCode(widget.course.code),
            teacherName: teacherNameOf(widget.course),
            calendarId: state.majorSelected.calendarId,
            teachingClassId: teachingClassId,
          );
      if (!mounted) return;
      setState(() {
        _brief = brief;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final PkReviewBrief? brief = _brief;
    final String text;
    if (_loading) {
      text = l10n.scheduleNoReviewData;
    } else if (brief == null || brief.courseId == 0 || brief.reviewCount == 0) {
      text = l10n.scheduleNoReviewData;
    } else {
      final String avg = brief.ratingAvg == null
          ? ''
          : '${brief.ratingAvg!.toStringAsFixed(1)} ★';
      text = <String>[
        avg,
        l10n.coursesRatingCount(brief.reviewCount),
      ].where((String s) => s.isNotEmpty).join(' · ');
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceTonal,
        borderRadius: BorderRadius.circular(GfRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GfText(
            text,
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
          if (brief != null && brief.courseId > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: GfButton(
                  key: const Key('planner-course-details-link'),
                  label: l10n.coursesTitle,
                  variant: GfButtonVariant.ghost,
                  size: GfButtonSize.small,
                  onPressed: () {
                    final matches = brief.classes.where(
                      (c) => c.classCode == widget.course.code,
                    );
                    final offering = matches.isEmpty
                        ? null
                        : matches.first.offeringId;
                    final router = GoRouter.of(context);
                    Navigator.of(context).pop();
                    router.push(
                      '/courses/${brief.courseId}${offering != null && offering > 0 ? '?offeringId=$offering' : ''}',
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 自定义占位事件 sheet：星期 / 节次 / 周次 多选。
class _CustomEventSheet extends ConsumerStatefulWidget {
  const _CustomEventSheet();

  @override
  ConsumerState<_CustomEventSheet> createState() => _CustomEventSheetState();
}

class _CustomEventSheetState extends ConsumerState<_CustomEventSheet> {
  int _day = 1;
  final Set<int> _sections = <int>{};
  final Set<int> _weeks = <int>{1};

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final List<String> dayLabels = <String>[
      l10n.scheduleDayMon,
      l10n.scheduleDayTue,
      l10n.scheduleDayWed,
      l10n.scheduleDayThu,
      l10n.scheduleDayFri,
      l10n.scheduleDaySat,
      l10n.scheduleDaySun,
    ];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              GfText(
                l10n.scheduleAddCustomEvent,
                style: GfTheme.typographyOf(context).title3,
              ),
              const SizedBox(height: 12),
              GfText('${l10n.scheduleTerm}：', style: _groupLabelStyle(colors)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (int i = 0; i < 7; i++)
                    _ChoiceChip(
                      label: dayLabels[i],
                      selected: _day == i + 1,
                      onTap: () => setState(() => _day = i + 1),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              GfText(l10n.schedulePeriods, style: _groupLabelStyle(colors)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (int section = 1; section <= 12; section++)
                    _ChoiceChip(
                      label: '$section',
                      selected: _sections.contains(section),
                      onTap: () => setState(() {
                        if (!_sections.remove(section)) {
                          _sections.add(section);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  GfText(
                    l10n.scheduleWeeksLabel,
                    style: _groupLabelStyle(colors),
                  ),
                  const SizedBox(width: 8),
                  GfText(
                    _weeksTextPreview(),
                    style: TextStyle(fontSize: 11, color: colors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (int week = 1; week <= kMaxWeek; week++)
                    _ChoiceChip(
                      label: '$week',
                      selected: _weeks.contains(week),
                      onTap: () => setState(() {
                        if (!_weeks.remove(week)) {
                          _weeks.add(week);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GfButton(
                      label: l10n.commonCancel,
                      variant: GfButtonVariant.ghost,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GfButton(
                      label: l10n.commonSave,
                      onPressed: _sections.isEmpty
                          ? null
                          : () {
                              ref
                                  .read(scheduleStoreProvider.notifier)
                                  .addCustomEvent(
                                    label: l10n.scheduleCustomEventLabel,
                                    day: _day,
                                    sections: _sections.toList(),
                                    weeks: _weeks.toList(),
                                  );
                              Navigator.of(context).pop();
                            },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  TextStyle _groupLabelStyle(GfColors colors) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: colors.textSecondary,
  );

  String _weeksTextPreview() {
    if (_weeks.isEmpty) return '';
    final List<int> sorted = _weeks.toList()..sort();
    return AppLocalizations.of(
      context,
    ).scheduleWeeksN('${sorted.first}-${sorted.last}');
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(GfRadius.full),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surfaceTonal,
          borderRadius: BorderRadius.circular(GfRadius.full),
        ),
        child: GfText(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected ? colors.primaryContent : colors.baseContent,
          ),
        ),
      ),
    );
  }
}

/// 排课器加载骨架（等待 store 恢复持久化）。
class GfScheduleSkeleton extends StatelessWidget {
  const GfScheduleSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      children: const <Widget>[
        GfSkeleton(height: 40, radius: 8),
        SizedBox(height: 10),
        GfSkeleton(height: 34, radius: 8),
        SizedBox(height: 10),
        GfSkeleton(height: 220, radius: 8),
      ],
    );
  }
}
