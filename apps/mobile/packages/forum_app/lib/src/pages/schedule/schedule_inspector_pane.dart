import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../schedule/schedule_store.dart';
import '../../server_messages.dart';
import '../../widgets/status_views.dart';
import 'schedule_config_bar.dart';
import 'schedule_sheets.dart';

/// Right-hand inspector tab selection on `DuoInnerLandscape` & `LargeTablet`.
enum ScheduleInspectorSection { detail, candidates, selected, filters }

/// Persistent right-hand (34.5%) Fantastical-style PK inspector pane on
/// `DuoInnerLandscape` & `LargeTablet`.
///
/// Hosts live course details, teacher ratings/reviews, slot details, PK
/// conflict diagnostics, plus quick segmented switching to candidates,
/// selected classes, and term/grade/major scope filters.
class ScheduleInspectorPane extends ConsumerWidget {
  const ScheduleInspectorPane({
    super.key,
    required this.section,
    required this.onSectionChanged,
    required this.inspectedCourse,
    required this.onInspectCourse,
    required this.onClearInspectedCourse,
    required this.calendars,
    required this.calendarLabel,
    required this.onConfigure,
    required this.configurationKey,
  });

  static const Key paneKey = ValueKey<String>('schedule-inspector-pane');
  static const Key emptyPromptKey = ValueKey<String>(
    'schedule-inspector-empty-prompt',
  );
  static const Key detailCardKey = ValueKey<String>(
    'schedule-inspector-detail-card',
  );

  final ScheduleInspectorSection section;
  final ValueChanged<ScheduleInspectorSection> onSectionChanged;
  final PkCourseOnTable? inspectedCourse;
  final ValueChanged<PkCourseOnTable> onInspectCourse;
  final VoidCallback onClearInspectedCourse;
  final List<PkCalendarItem> calendars;
  final String calendarLabel;
  final VoidCallback onConfigure;
  final GlobalKey configurationKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final ScheduleStoreNotifier notifier = ref.read(
      scheduleStoreProvider.notifier,
    );
    final GfColors colors = GfTheme.colorsOf(context);

    return Column(
      key: paneKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GfScrollEdgeBlur(
          edge: GfScrollEdgePosition.top,
          style: GfScrollEdgeStyle.soft,
          baseColor: colors.canvasGrouped,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: GfGlassSegmentedControl<ScheduleInspectorSection>(
              labelPadding: GfSpace.xs,
              selected: section,
              onSelected: (ScheduleInspectorSection next) {
                FocusManager.instance.primaryFocus?.unfocus();
                onSectionChanged(next);
              },
              segments: <GfGlassSegment<ScheduleInspectorSection>>[
                GfGlassSegment<ScheduleInspectorSection>(
                  value: ScheduleInspectorSection.detail,
                  label: l10n.courseDetailInfo,
                ),
                GfGlassSegment<ScheduleInspectorSection>(
                  value: ScheduleInspectorSection.candidates,
                  label: l10n.scheduleCandidates,
                ),
                GfGlassSegment<ScheduleInspectorSection>(
                  value: ScheduleInspectorSection.selected,
                  label: l10n.scheduleSelected,
                ),
                GfGlassSegment<ScheduleInspectorSection>(
                  value: ScheduleInspectorSection.filters,
                  label: l10n.scheduleFilters,
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
            children: <Widget>[
              if (section == ScheduleInspectorSection.detail)
                ScheduleCourseInspectorView(
                  course: inspectedCourse,
                  onBrowseCandidates: () =>
                      onSectionChanged(ScheduleInspectorSection.candidates),
                  onRemoved: onClearInspectedCourse,
                ),
              if (section == ScheduleInspectorSection.filters) ...<Widget>[
                KeyedSubtree(
                  key: configurationKey,
                  child: ScheduleConfigRow(
                    calendars: calendars,
                    state: state,
                    notifier: notifier,
                  ),
                ),
                const SizedBox(height: 10),
                GfButton(
                  label: l10n.scheduleCandidates,
                  onPressed: notifier.isMajorSelected
                      ? () =>
                            onSectionChanged(ScheduleInspectorSection.candidates)
                      : null,
                ),
              ],
              if (section == ScheduleInspectorSection.selected)
                ScheduleSelectedListPane(onInspectCourse: onInspectCourse),
              Visibility(
                key: const ValueKey<String>('schedule-candidates'),
                visible: section == ScheduleInspectorSection.candidates,
                maintainState: true,
                child: SchedulePickCandidatesPane(
                  calendarLabel: calendarLabel,
                  onConfigure: onConfigure,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Persistent live course detail, teacher ratings/reviews, slot details & PK
/// conflict inspector card rendered inside [ScheduleInspectorPane].
class ScheduleCourseInspectorView extends ConsumerWidget {
  const ScheduleCourseInspectorView({
    super.key,
    required this.course,
    required this.onBrowseCandidates,
    required this.onRemoved,
  });

  final PkCourseOnTable? course;
  final VoidCallback onBrowseCandidates;
  final VoidCallback onRemoved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final ScheduleStoreNotifier notifier = ref.read(
      scheduleStoreProvider.notifier,
    );
    final PkPlan activePlan = notifier.activePlan;

    final PkCourseOnTable? activeCourse = course;
    if (activeCourse == null ||
        !activePlan.selectedCourses.contains(activeCourse.code)) {
      return Padding(
        key: ScheduleInspectorPane.emptyPromptKey,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 8),
        child: GfEmpty(
          symbol: 'calendar-days',
          message: l10n.courseDetailInfo,
          description: l10n.schedulerPlanDisclaimer,
          action: GfGlassPillButton(
            variant: GfGlassVariant.tinted,
            tooltip: l10n.scheduleCandidates,
            onPressed: onBrowseCandidates,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const GfSymbol('search', size: GfIconSize.md),
                const SizedBox(width: GfSpace.xs),
                Flexible(
                  child: GfText(
                    l10n.scheduleCandidates,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    PkStagedCourse? stagedCourse;
    PkCourseDetail? matchedDetail;
    for (final PkStagedCourse staged in activePlan.stagedCourses) {
      for (final PkCourseDetail detail in staged.courseDetail) {
        if (detail.code == activeCourse.code) {
          stagedCourse = staged;
          matchedDetail = detail;
          break;
        }
      }
      if (matchedDetail != null) break;
    }

    final List<PkConflictItem> conflicts = matchedDetail != null
        ? findClassConflicts(matchedDetail, state.occupied)
        : (state.grid.conflicts[getCourseBaseCode(activeCourse.code)] ??
              const <PkConflictItem>[]);
    final String teacher = teacherNameOf(activeCourse);
    final String room = activeCourse.occupyRoom ?? '';
    final List<String> days = <String>[
      l10n.scheduleDayMon,
      l10n.scheduleDayTue,
      l10n.scheduleDayWed,
      l10n.scheduleDayThu,
      l10n.scheduleDayFri,
      l10n.scheduleDaySat,
      l10n.scheduleDaySun,
    ];

    return GfCard(
      key: ScheduleInspectorPane.detailCardKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    GfText(
                      activeCourse.courseName,
                      style: typography.title3,
                    ),
                    const SizedBox(height: 2),
                    GfText(
                      activeCourse.code,
                      style: typography.caption.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (stagedCourse != null && stagedCourse.credit > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primarySoft,
                    borderRadius: BorderRadius.circular(GfRadius.full),
                  ),
                  child: GfText(
                    '${stagedCourse.credit.toStringAsFixed(stagedCourse.credit % 1 == 0 ? 0 : 1)} ${l10n.scheduleStatsCredits}',
                    style: typography.meta.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (teacher.isNotEmpty || room.isNotEmpty)
            GfText(
              <String>[
                if (teacher.isNotEmpty) teacher,
                if (room.isNotEmpty) room,
              ].join(' · '),
              style: typography.small.copyWith(color: colors.textSecondary),
            ),
          if (matchedDetail != null &&
              matchedDetail.arrangementInfo.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            for (final PkArrangement arrangement
                in matchedDetail.arrangementInfo)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: GfText(
                  <String>[
                    if (arrangement.occupyDay >= 1 &&
                        arrangement.occupyDay <= 7)
                      days[arrangement.occupyDay - 1],
                    l10n.schedulePeriodRange(arrangement.occupyTime.join(', ')),
                    if (arrangement.occupyWeek.isNotEmpty)
                      l10n.scheduleWeeksN(
                        formatWeeksText(arrangement.occupyWeek),
                      ),
                    if (arrangement.occupyRoom.isNotEmpty)
                      arrangement.occupyRoom,
                  ].join(' · '),
                  style: typography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
          ] else if ((activeCourse.arrangementText ?? '').isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            GfText(
              activeCourse.arrangementText!,
              style: typography.caption.copyWith(color: colors.textSecondary),
            ),
          ],
          if (conflicts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            ScheduleConflictCallout(conflicts: conflicts),
          ],
          const SizedBox(height: 12),
          ScheduleReviewBriefPanel(
            key: ValueKey<String>('review-brief-${activeCourse.code}'),
            course: activeCourse,
          ),
          const SizedBox(height: 12),
          GfButton(
            label: l10n.scheduleRemoveCourse,
            variant: GfButtonVariant.outline,
            expanded: true,
            onPressed: () {
              notifier.deselectClass(activeCourse.code);
              onRemoved();
            },
          ),
        ],
      ),
    );
  }
}

/// Selected classes are independent of the currently displayed timetable week.
/// Render every arrangement without line limits, including unscheduled classes.
class ScheduleSelectedListPane extends ConsumerWidget {
  const ScheduleSelectedListPane({super.key, this.onInspectCourse});

  final ValueChanged<PkCourseOnTable>? onInspectCourse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final ScheduleStoreNotifier notifier = ref.read(
      scheduleStoreProvider.notifier,
    );
    final PkPlan plan = notifier.activePlan;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final List<(PkStagedCourse, PkCourseDetail)> selected =
        <(PkStagedCourse, PkCourseDetail)>[
          for (final PkStagedCourse course in plan.stagedCourses)
            for (final PkCourseDetail detail in course.courseDetail)
              if (plan.selectedCourses.contains(detail.code)) (course, detail),
        ];
    if (selected.isEmpty) return GfEmpty(message: l10n.commonEmpty);
    final List<String> days = <String>[
      l10n.scheduleDayMon,
      l10n.scheduleDayTue,
      l10n.scheduleDayWed,
      l10n.scheduleDayThu,
      l10n.scheduleDayFri,
      l10n.scheduleDaySat,
      l10n.scheduleDaySun,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final (PkStagedCourse course, PkCourseDetail detail) in selected)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GfCard(
              onTap: onInspectCourse == null
                  ? null
                  : () {
                      final PkArrangement? first =
                          detail.arrangementInfo.isEmpty
                          ? null
                          : detail.arrangementInfo.first;
                      onInspectCourse!(
                        PkCourseOnTable(
                          showText: course.courseName,
                          courseName: course.courseName,
                          code: detail.code,
                          occupyDay: first?.occupyDay ?? 1,
                          occupyTime: first?.occupyTime ?? const <int>[],
                          occupyWeek: first?.occupyWeek ?? const <int>[],
                          occupyRoom: first?.occupyRoom,
                          teacherAndCode:
                              first?.teacherAndCode ??
                              detail.teachers
                                  .map((PkTeacher t) => t.teacherName)
                                  .join('、'),
                          arrangementText: first?.arrangementText,
                        ),
                      );
                    },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  GfText(
                    course.courseName,
                    style: GfTheme.typographyOf(context).title3,
                  ),
                  GfText('${course.courseCode} · ${detail.code}'),
                  GfText(l10n.scheduleSelected),
                  if (detail.teachers.isNotEmpty)
                    GfText(
                      detail.teachers
                          .map((PkTeacher t) => t.teacherName)
                          .join(' · '),
                    ),
                  for (final PkArrangement arrangement
                      in detail.arrangementInfo) ...<Widget>[
                    GfText(
                      <String>[
                        if (arrangement.occupyDay >= 1 &&
                            arrangement.occupyDay <= 7)
                          days[arrangement.occupyDay - 1],
                        l10n.schedulePeriodRange(
                          arrangement.occupyTime.join(', '),
                        ),
                      ].join(' · '),
                    ),
                    GfText(
                      <String>[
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
                  for (final PkConflictItem conflict in findClassConflicts(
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

/// 选课候选面板：必修 / 选修 / 搜索（保留搜索词与防抖状态跨切页与折展切换）。
class SchedulePickCandidatesPane extends ConsumerStatefulWidget {
  const SchedulePickCandidatesPane({
    super.key,
    required this.calendarLabel,
    required this.onConfigure,
  });

  final String calendarLabel;
  final VoidCallback onConfigure;

  @override
  ConsumerState<SchedulePickCandidatesPane> createState() =>
      _SchedulePickCandidatesPaneState();
}

class _SchedulePickCandidatesPaneState
    extends ConsumerState<SchedulePickCandidatesPane>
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
        (ScheduleState state) => (
          state.majorSelected.calendarId,
          state.majorSelected.grade,
          state.majorSelected.major,
        ),
      ),
      (_, _) {
        _debounce?.cancel();
        final int generation = ++_generation;
        Future<void>.microtask(() {
          if (!mounted || generation != _generation) return;
          setState(() {
            _compulsory = <PkCourseByMajorItem>[];
            _optionalGroups = <PkCourseByNatureItem>[];
            _searchResults = <PkSearchCourseItem>[];
            _error = null;
            _loading = false;
          });
          unawaited(_loadCurrentSegment());
        });
      },
    );
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final String term = widget.calendarLabel.isNotEmpty
        ? widget.calendarLabel
        : '${l10n.scheduleTerm} ${state.majorSelected.calendarId ?? '—'}';
    final String scope = <String>[
      term,
      if (state.majorSelected.grade != null)
        l10n.scheduleGradeYear('${state.majorSelected.grade}'),
      state.majorSelected.majorName ?? state.majorSelected.major ?? '',
    ].where((String part) => part.isNotEmpty).join(' · ');
    final String missing = <String>[
      if (state.majorSelected.calendarId == null) l10n.scheduleTerm,
      if (state.majorSelected.grade == null) l10n.scheduleGrade,
      if (state.majorSelected.major?.isNotEmpty != true) l10n.scheduleMajor,
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GfTabBar(
          tabs: <GfTab>[
            GfTab(label: l10n.scheduleCompulsory, value: 0),
            GfTab(label: l10n.scheduleOptional, value: 1),
            GfTab(label: l10n.commonSearch, value: 2),
          ],
          selected: _segment,
          onSelected: (Object value) => _switchSegment(value as int),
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
                (PkCourseByNatureItem group) => group.courses.isNotEmpty,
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
          children: <Widget>[
            TextButton(
              key: const Key('schedule-configure-scope'),
              onPressed: widget.onConfigure,
              child: GfText(l.scheduleConfigureScope),
            ),
            TextButton(
              key: const Key('schedule-find-by-name'),
              onPressed: () {
                _switchSegment(2);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  final BuildContext? target = _searchAnchor.currentContext;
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
              child: GfText(l.scheduleSearchHint),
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
      builder: (BuildContext sheetContext) => ScheduleClassListSheet(
        briefs: briefs,
        courseName: courseName ?? courseCode,
      ),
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
      builder: (BuildContext sheetContext) => ScheduleClassListSheet(
        briefs: briefs,
        courseName: course.courseName,
      ),
    );
  }
}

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
            bottom: BorderSide(color: colors.line.withValues(alpha: 0.7)),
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
                children: <Widget>[
                  TextButton(
                    key: const Key('schedule-clear-query'),
                    onPressed: () {
                      controller.clear();
                      onSubmitted('');
                    },
                    child: GfText(l10n.courseCopyClearSearch),
                  ),
                  TextButton(
                    key: const Key('schedule-configure-scope'),
                    onPressed: onConfigure,
                    child: GfText(l10n.scheduleConfigureScope),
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
            bottom: BorderSide(color: colors.line.withValues(alpha: 0.7)),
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
