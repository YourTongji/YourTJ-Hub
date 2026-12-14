// 排课器主页面（/schedule 路由目标）：
// - 紧凑/竖屏态（CompactSlab / DuoCover / DuoInnerPortrait）：单栏任务流
//   （筛选 / 候选 / 已选 / 方案预览）+ 底部悬浮液态玻璃状态/操作条 + 点击课程卡弹
//   统一 Liquid Glass showGfBottomSheet 详情检查器。
// - 展开横屏与大平板态（DuoInnerLandscape / LargeTablet）：Fantastical 风格
//   56% / 34.5% / 9.5%（~60/40 内容区）指挥中心 —— 左 56% 高密度 7 日课表（硬滚边
//   GfScrollEdgeBlur(hard) 吸顶星期栏）+ 右 34.5% 常驻实时课程详情/评教/冲突检查器
//   + 右缘 9.5% 液态玻璃操作球列。
//
// 严格保留两项关键生产修复：
// - issue #537：退后台与离页自动冲刷本地未上行变更。
// - issue #1109：恢复前台强制弄脏课表导出 RepaintBoundary 防止 Android 灰框。
import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../schedule/schedule_store.dart';
import '../../schedule/schedule_sync.dart';
import '../../server_messages.dart';
import 'planner_term.dart';
import 'schedule_config_bar.dart';
import 'schedule_export_service.dart';
import 'schedule_grid_pane.dart';
import 'schedule_inspector_pane.dart';
import 'schedule_sheets.dart';
import 'schedule_side_actions.dart';
import 'schedule_status_summary.dart';
import 'schedule_storage_panel.dart';

export 'schedule_sheets.dart' show detailFromBrief;

/// 主页面：排课器。
class SchedulePage extends ConsumerStatefulWidget {
  const SchedulePage({
    super.key,
    this.courseCode,
    this.classCode,
    this.termCode,
    this.courseName,
  });

  static const Key duoSplitKey = ValueKey<String>('schedule-duo-split-view');

  final String? courseCode;
  final String? classCode;
  final String? termCode;
  final String? courseName;

  @override
  ConsumerState<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends ConsumerState<SchedulePage>
    with WidgetsBindingObserver {
  bool _ready = false;
  ScheduleTask _task = ScheduleTask.candidates;
  ScheduleInspectorSection _inspectorSection = ScheduleInspectorSection.detail;
  PkCourseOnTable? _inspectedCourse;
  bool _syncing = false;
  bool _openingOffering = false;

  List<PkCalendarItem> _calendars = const <PkCalendarItem>[];
  List<SectionTime> _sectionOverrides = const <SectionTime>[];
  bool _loadingSessionMeta = false;
  final GlobalKey _gridBoundaryKey = GlobalKey();
  final GlobalKey _configurationKey = GlobalKey();
  final ScrollController _pageScrollController = ScrollController();

  /// PNG 导出边界（紧凑态不在课表 tab 时为 null；Duo 横屏常驻可见）。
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
        if (!_notifier.isMajorSelected) {
          _task = ScheduleTask.filters;
        }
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
    final PkRepository repository = ref.read(pkRepositoryProvider);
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
      results = await Future.wait<Object?>(<Future<Object?>>[
        attemptCalendars(),
        attemptSectionTimes(),
        attemptLatestUpdate(),
      ]);
    } finally {
      _loadingSessionMeta = false;
    }
    if (!mounted) return;
    final List<PkCalendarItem>? calendars = results[0] as List<PkCalendarItem>?;
    final SectionTimesPayload? sectionTimes =
        results[1] as SectionTimesPayload?;
    final String? latest = results[2] as String?;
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

  Future<void> _configureScope({bool inSplit = false}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    _notifier.setConfigCollapsed(false);
    setState(() {
      _task = ScheduleTask.filters;
      if (inSplit) _inspectorSection = ScheduleInspectorSection.filters;
    });
    if (inSplit) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_pageScrollController.hasClients) return;
    // The configuration may be outside ListView's lazy cache on a small screen.
    if (_configurationKey.currentContext == null) {
      _pageScrollController.jumpTo(0);
      await WidgetsBinding.instance.endOfFrame;
    }
    final BuildContext? target = _configurationKey.currentContext;
    if (!mounted || target == null || !target.mounted) return;
    await Scrollable.ensureVisible(
      target,
      duration: GfMotion.duration(target, GfMotion.layout),
    );
  }

  Future<void> _openOffering() async {
    if (_openingOffering || !_notifier.isMajorSelected) return;
    final int epoch = ref.read(offlineCacheEpochProvider);
    final int configurationRevision = _notifier.configurationRevision;
    final int? calendar = _state.majorSelected.calendarId;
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
    final Iterable<PkCalendarItem> current = _calendars.where(
      (PkCalendarItem c) => c.calendarId == calendar,
    );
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
      final List<PkCourseDetailBrief> briefs = await ref
          .read(pkRepositoryProvider)
          .courseDetails(calendarId: calendar!, courseCode: widget.courseCode!);
      if (!mounted ||
          epoch != ref.read(offlineCacheEpochProvider) ||
          calendar != _state.majorSelected.calendarId ||
          configurationRevision != _notifier.configurationRevision ||
          _notifier.isChangingConfiguration) {
        return;
      }
      final List<PkCourseDetailBrief> exact = briefs
          .where((PkCourseDetailBrief b) => b.code == widget.classCode)
          .toList();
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
        builder: (_) => ScheduleClassListSheet(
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

  Future<void> _openCustomEventSheet() async {
    await showGfBottomSheet<void>(
      context,
      builder: (BuildContext sheetContext) => const ScheduleCustomEventSheet(),
    );
  }

  void _handleExportAction(ScheduleExportAction action) {
    if (action == ScheduleExportAction.png) {
      if (_gridBoundary == null) {
        showGfToast(
          context,
          AppLocalizations.of(context).commonEmpty,
          error: true,
        );
        return;
      }
      final state = _state;
      unawaited(
        exportSchedulePng(
          context: context,
          grid: state.grid,
          times: sectionTimesFor(
            maxRowsForCalendar(state.majorSelected.calendarId),
            _sectionOverrides.isEmpty ? null : _sectionOverrides,
          ),
        ),
      );
    } else {
      unawaited(
        exportScheduleCsv(context: context, plan: _notifier.activePlan),
      );
    }
  }

  Future<void> _openCompactCourseSheet(PkCourseOnTable course) async {
    if (course.code.startsWith(kCustomEventCodePrefix)) return;
    setState(() => _inspectedCourse = course);
    await showGfBottomSheet<void>(
      context,
      builder: (BuildContext sheetContext) =>
          ScheduleCourseDetailSheet(course: course),
    );
  }

  void _inspectCourseInSplit(PkCourseOnTable course) {
    if (course.code.startsWith(kCustomEventCodePrefix)) return;
    setState(() {
      _inspectedCourse = course;
      _inspectorSection = ScheduleInspectorSection.detail;
    });
  }

  Future<void> _syncLatest() async {
    if (_syncing) return;
    _syncing = true;
    setState(() {});
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScheduleState state = _state;
    final int epoch = ref.read(offlineCacheEpochProvider);
    final int configurationRevision = _notifier.configurationRevision;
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
            (PkCourseDetail detail) => detail.isExclusive == true,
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
            MapEntry<String, List<PkCourseDetail>>(
              code,
              list.map(detailFromBrief).toList(),
            ),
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

  Widget? _buildHandoffCard(AppLocalizations l10n) {
    if (widget.courseCode?.isNotEmpty != true ||
        widget.classCode?.isNotEmpty != true) {
      return null;
    }
    return GfCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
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
            onPressed: _notifier.isMajorSelected ? _openOffering : null,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    _syncController = ref.watch(scheduleSyncControllerProvider);
    ref.listen(scheduleSyncControllerProvider, (
      ScheduleSyncController? previous,
      ScheduleSyncController next,
    ) {
      _syncController = next;
      unawaited(next.syncOnEnter());
    });
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final GfColors colors = GfTheme.colorsOf(context);
    final bool outdated = _notifier.isDataOutdated;
    final metrics = FoldableLayoutMetrics.of(context);
    // A phone on its side can reach the split width, but the pinned grid
    // header and status panels would leave less than one usable lesson row.
    final size = MediaQuery.sizeOf(context);
    final shallow = size.height < 500;
    final canSplit =
        metrics.supportsSplitView && !shallow && metrics.textScale <= 1.5;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 20;
    final native = metrics.nativeWindow;
    final fold = metrics.hingeRect;
    final tabletop =
        !canSplit &&
        !keyboardOpen &&
        metrics.hasHorizontalHinge &&
        native != null &&
        native.size == size &&
        native.divisionRects.contains(fold);
    // On a shallow, wide viewport the header has space for the actions.
    // A bottom bar there would cut through the first filter's candidate button.
    final shortWindow =
        shallow && size.width - MediaQuery.paddingOf(context).horizontal >= 480;
    final ready = _ready && _notifier.storageReady;
    final hasWorkspaceActions =
        ready &&
        (canSplit ? metrics.usesSideThumbRail : !keyboardOpen && !shortWindow);
    void showConflicts() => setState(() => _task = ScheduleTask.selected);

    final page = ValueListenableBuilder<bool>(
      valueListenable: _notifier.configurationSaving,
      builder: (BuildContext context, bool saving, Widget? child) => PopScope(
        canPop: !saving,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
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
                        children: <Widget>[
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
        // In tabletop mode measure from the window bottom. SafeArea below
        // consumes the exact height Scaffold reserves for the action row.
        extendBody: tabletop,
        backgroundColor: colors.base100,
        appBar: GfAppBar(
          style: GfAppBarStyle.hardEdge,
          title: GfText(l10n.scheduleTitle),
          actions: hasWorkspaceActions ? const [] : <Widget>[
            if (ready && shortWindow && state.stats.conflictCount > 0) ...[
              GfGlassIconButton.regular(
                symbol: 'circle-alert',
                size: 40,
                tooltip:
                    '${l10n.scheduleConflictBadge} · ${state.stats.conflictCount}',
                onPressed: showConflicts,
              ),
              const SizedBox(width: 6),
            ],
            GfGlassIconButton.regular(
              symbol: 'plus',
              size: 40,
              tooltip: l10n.scheduleAddCustomEvent,
              onPressed: _openCustomEventSheet,
            ),
            const SizedBox(width: 6),
            Builder(
              builder: (BuildContext anchorContext) =>
                  GfGlassIconButton.regular(
                    symbol: 'share-2',
                    size: 40,
                    tooltip: l10n.scheduleExportPng,
                    onPressed: () => showScheduleExportPopover(
                      context: context,
                      anchorContext: anchorContext,
                      onExportAction: _handleExportAction,
                    ),
                  ),
            ),
            const SizedBox(width: 8),
          ],
        ),
        // Give the floating controls their measured height. Trailing list
        // padding alone lets in-flight rows and filter controls pass beneath
        // the buttons, especially on a short landscape cover.
        bottomNavigationBar: hasWorkspaceActions && !canSplit
            ? SafeArea(
                top: false,
                bottom: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 8),
                    ScheduleFloatingStatusBar(
                      conflictCount: state.stats.conflictCount,
                      onTapConflicts: showConflicts,
                      onAddCustomEvent: _openCustomEventSheet,
                      onExportAction: _handleExportAction,
                    ),
                  ],
                ),
              )
            : null,
        body: !_ready
            ? const GfScheduleSkeleton()
            : !_notifier.storageReady
            ? const ScheduleStoragePanel()
            : LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  if (canSplit) {
                    return GfAdaptiveSplitView(
                      key: SchedulePage.duoSplitKey,
                      preset: GfSplitPreset.schedule,
                      metrics: metrics,
                      master: ScheduleGridPane(
                        boundaryKey: _gridBoundaryKey,
                        sectionOverrides: _sectionOverrides,
                        selectedCourseCode: _inspectedCourse?.code,
                        splitMode: true,
                        calendars: _calendars,
                        outdated: outdated,
                        syncing: _syncing,
                        onSyncLatest: _syncLatest,
                        onOpenFilters: () => setState(
                          () => _inspectorSection =
                              ScheduleInspectorSection.filters,
                        ),
                        onInspectCourse: _inspectCourseInSplit,
                        handoffCard: _buildHandoffCard(l10n),
                        statusSummary: const ScheduleStatusSummary(),
                      ),
                      detail: ScheduleInspectorPane(
                        section: _inspectorSection,
                        onSectionChanged: (ScheduleInspectorSection next) =>
                            setState(() => _inspectorSection = next),
                        inspectedCourse: _inspectedCourse,
                        onInspectCourse: _inspectCourseInSplit,
                        onClearInspectedCourse: () =>
                            setState(() => _inspectedCourse = null),
                        calendars: _calendars,
                        calendarLabel: _calendarName(
                          state.majorSelected.calendarId,
                        ),
                        onConfigure: () => _configureScope(inSplit: true),
                        configurationKey: _configurationKey,
                      ),
                      railSlot: ScheduleSideActions(
                        onAddCustomEvent: _openCustomEventSheet,
                        onExportAction: _handleExportAction,
                        outdated: outdated,
                        onSyncLatest: _syncLatest,
                      ),
                    );
                  }

                  final top = shortWindow ? 0.0 : 16.0;
                  // Let the controls grow past this minimum at larger text
                  // sizes. Keep both panels in one scrollable document.
                  final headerHeight = tabletop
                      ? (constraints.maxHeight -
                                (size.height - fold!.bottom) -
                                top)
                            .clamp(0.0, constraints.maxHeight)
                      : 0.0;
                  final Widget? handoffCard = _buildHandoffCard(l10n);
                  return SafeArea(
                    top: false,
                    bottom: tabletop || !hasWorkspaceActions,
                    child: ListView(
                      controller: _pageScrollController,
                      // The first expansion tile already pads its title.
                      padding: EdgeInsets.fromLTRB(16, top, 16, 16),
                      children: <Widget>[
                        ConstrainedBox(
                          constraints: BoxConstraints(minHeight: headerHeight),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              const ScheduleStatusSummary(),
                              ?handoffCard,
                              SchedulePlanBar(
                                notifier: _notifier,
                                state: state,
                              ),
                              const SizedBox(height: 8),
                              ScheduleTaskTabs(
                                task: _task,
                                onSelected: (ScheduleTask task) {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  setState(() => _task = task);
                                },
                              ),
                              const SizedBox(height: 8),
                              if (_task == ScheduleTask.filters)
                                KeyedSubtree(
                                  key: _configurationKey,
                                  child: ScheduleConfigRow(
                                    calendars: _calendars,
                                    state: state,
                                    notifier: _notifier,
                                  ),
                                )
                              else
                                ScheduleCollapsedConfigRow(
                                  calendarName: _calendarName(
                                    state.majorSelected.calendarId,
                                  ),
                                  state: state,
                                  onTap: () => setState(
                                    () => _task = ScheduleTask.filters,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (_task == ScheduleTask.filters) ...<Widget>[
                          const SizedBox(height: 8),
                          GfButton(
                            label: l10n.scheduleCandidates,
                            onPressed: _notifier.isMajorSelected
                                ? () => setState(
                                    () => _task = ScheduleTask.candidates,
                                  )
                                : null,
                          ),
                        ],
                        const SizedBox(height: 8),
                        if (outdated)
                          ScheduleDataOutdatedBanner(
                            loading: _syncing,
                            onTap: _syncLatest,
                          ),
                        if (outdated) const SizedBox(height: 8),
                        ScheduleStatsFooter(state: state),
                        const SizedBox(height: 8),
                        if (_task == ScheduleTask.timetable) ...<Widget>[
                          GfText(
                            l10n.schedulerPlanDisclaimer,
                            style: GfTheme.typographyOf(context).caption,
                          ),
                          const SizedBox(height: 12),
                          ScheduleGridPane(
                            boundaryKey: _gridBoundaryKey,
                            sectionOverrides: _sectionOverrides,
                            selectedCourseCode: _inspectedCourse?.code,
                            onInspectCourse: _openCompactCourseSheet,
                          ),
                        ],
                        if (_task == ScheduleTask.selected)
                          const ScheduleSelectedListPane(),
                        // Keep the query and result state across task switches.
                        Visibility(
                          key: const ValueKey<String>('schedule-candidates'),
                          visible: _task == ScheduleTask.candidates,
                          maintainState: true,
                          child: SchedulePickCandidatesPane(
                            calendarLabel: _calendarName(
                              state.majorSelected.calendarId,
                            ),
                            onConfigure: () => _configureScope(inSplit: false),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
    return ColoredBox(
      color: colors.base100,
      child: GfFoldSafeArea(
        metrics: metrics,
        enabled: !canSplit,
        child: page,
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
