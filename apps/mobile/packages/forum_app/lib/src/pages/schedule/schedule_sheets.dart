import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../schedule/schedule_store.dart';
import '../../server_messages.dart';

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

/// 教学班列表 sheet（点选即上表；stay-open 可连续加同课时段）。
class ScheduleClassListSheet extends ConsumerWidget {
  const ScheduleClassListSheet({
    super.key,
    required this.briefs,
    required this.courseName,
    this.expectedEpoch,
    this.expectedCalendar,
  });

  final int? expectedEpoch;
  final int? expectedCalendar;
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
        <String>[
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
class ScheduleCellPickerSheet extends ConsumerStatefulWidget {
  const ScheduleCellPickerSheet({
    super.key,
    required this.day,
    required this.section,
    required this.result,
  });

  final int day;
  final int section;
  final PkCoursesByTimeResult result;

  @override
  ConsumerState<ScheduleCellPickerSheet> createState() => _SlotState();
}

class _SlotState extends ConsumerState<ScheduleCellPickerSheet> {
  final nature = <String>{};
  final campus = <String>{};
  final scope = <String>{};
  Set<String> planned = {};
  int get day => widget.day;
  int get section => widget.section;
  PkCoursesByTimeResult get result => widget.result;

  @override
  void initState() {
    super.initState();
    _loadPlan();
  }

  Future<void> _loadPlan() async {
    final major = ref.read(scheduleStoreProvider).majorSelected;
    if (major.major == null ||
        major.grade == null ||
        major.calendarId == null) {
      return;
    }
    try {
      final rows = await ref
          .read(pkRepositoryProvider)
          .coursesByMajor(
            grade: major.grade!,
            code: major.major!,
            calendarId: major.calendarId!,
          );
      if (mounted) {
        setState(() => planned = rows.map((e) => e.courseCode).toSet());
      }
    } catch (_) {
      // Unavailable plan data must not mark every course as outside the plan.
    }
  }

  Widget _filter(String title, Set<String> selected, Iterable<String> values) {
    final options = values.where((v) => v.isNotEmpty).toSet();
    final l = AppLocalizations.of(context);
    return ActionChip(
      side: BorderSide.none,
      backgroundColor: selected.isEmpty
          ? null
          : Theme.of(context).colorScheme.primaryContainer,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GfText(
            selected.isEmpty
                ? title
                : selected.length == 1
                ? selected.first
                : '$title · ${selected.length}',
          ),
          if (options.isNotEmpty) const GfSymbol('chevron-down', size: 15),
        ],
      ),
      onPressed: options.isEmpty
          ? null
          : () {
              showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                isScrollControlled: true,
                builder: (sheet) => StatefulBuilder(
                  builder: (context, refresh) {
                    void update(VoidCallback change) {
                      if (!mounted) return;
                      setState(change);
                      refresh(() {});
                    }

                    return SafeArea(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(context).height * .65,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              title: GfText(title),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () => update(selected.clear),
                                    child: GfText(l.scheduleSlotReset),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(sheet),
                                    child: GfText(l.commonConfirm),
                                  ),
                                ],
                              ),
                            ),
                            Flexible(
                              child: ListView(
                                shrinkWrap: true,
                                children: [
                                  for (final option in options)
                                    CheckboxListTile(
                                      value: selected.contains(option),
                                      title: GfText(option),
                                      onChanged: (checked) => update(() {
                                        if (checked == true) {
                                          selected.add(option);
                                        } else {
                                          selected.remove(option);
                                        }
                                      }),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final courses = result.courses
        .where(
          (c) =>
              (nature.isEmpty || c.courseNature.any(nature.contains)) &&
              (campus.isEmpty || c.campus.any(campus.contains)) &&
              (scope.isEmpty ||
                  scope.contains(
                    planned.contains(c.courseCode)
                        ? l.scheduleSlotIn
                        : l.scheduleSlotOut,
                  )),
        )
        .toList();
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _filter(
                  l.scheduleSlotNature,
                  nature,
                  result.courses.expand((c) => c.courseNature),
                ),
                const SizedBox(width: 6),
                _filter(
                  l.scheduleSlotSite,
                  campus,
                  result.courses.expand((c) => c.campus),
                ),
                const SizedBox(width: 6),
                _filter(
                  planned.isEmpty ? l.scheduleSlotNoPlan : l.scheduleSlotPlan,
                  scope,
                  planned.isEmpty
                      ? const <String>[]
                      : [l.scheduleSlotIn, l.scheduleSlotOut],
                ),
                TextButton(
                  onPressed: () => setState(() {
                    nature.clear();
                    campus.clear();
                    scope.clear();
                  }),
                  child: GfText(l.scheduleSlotReset),
                ),
              ],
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
                if (courses.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: GfText(
                        l10n.commonEmpty,
                        style: TextStyle(fontSize: 13, color: colors.iconMuted),
                      ),
                    ),
                  ),
                for (final PkSearchCourseItem course in courses)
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
      if (hit &&
          (campus.isEmpty || brief.campus.split('、').any(campus.contains))) {
        target = brief;
        break;
      }
    }
    if (target == null) {
      showGfToast(context, AppLocalizations.of(context).commonEmpty);
      return;
    }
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
            bottom: BorderSide(color: colors.line.withValues(alpha: 0.7)),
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

/// 课程详情 sheet（紧凑/竖屏态课表课程点击；含 P13 课评摘要 + 冲突详情 + 退课）。
class ScheduleCourseDetailSheet extends ConsumerWidget {
  const ScheduleCourseDetailSheet({super.key, required this.course});

  final PkCourseOnTable course;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final ScheduleStoreNotifier notifier = ref.read(
      scheduleStoreProvider.notifier,
    );
    final String teacher = teacherNameOf(course);
    final String room = course.occupyRoom ?? '';
    final List<PkConflictItem> conflicts =
        state.grid.conflicts[getCourseBaseCode(course.code)] ??
        const <PkConflictItem>[];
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
            if (conflicts.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              ScheduleConflictCallout(conflicts: conflicts),
            ],
            const SizedBox(height: 12),
            ScheduleReviewBriefPanel(course: course, popBeforeNavigate: true),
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

/// Reusable PK conflict callout used in both the compact bottom sheet and the
/// Duo Landscape persistent course inspector pane.
class ScheduleConflictCallout extends StatelessWidget {
  const ScheduleConflictCallout({super.key, required this.conflicts});

  final List<PkConflictItem> conflicts;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(GfRadius.sm),
        border: Border.all(color: colors.error.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          for (final PkConflictItem conflict in conflicts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  GfSymbol('circle-alert', size: 14, color: colors.error),
                  const SizedBox(width: 6),
                  Expanded(
                    child: GfText(
                      l10n.scheduleConflictWith(
                        conflict.courseName.isNotEmpty
                            ? conflict.courseName
                            : conflict.code,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// P13 课评摘要（异步加载；courseId==0 → scheduleNoReviewData）。
///
/// Reused in both compact [ScheduleCourseDetailSheet] and the persistent Duo
/// Landscape right-hand inspector pane; automatically reloads when [course]
/// changes.
class ScheduleReviewBriefPanel extends ConsumerStatefulWidget {
  const ScheduleReviewBriefPanel({
    super.key,
    required this.course,
    this.popBeforeNavigate = false,
  });

  final PkCourseOnTable course;
  final bool popBeforeNavigate;

  @override
  ConsumerState<ScheduleReviewBriefPanel> createState() =>
      _ScheduleReviewBriefPanelState();
}

class _ScheduleReviewBriefPanelState
    extends ConsumerState<ScheduleReviewBriefPanel> {
  bool _loading = true;
  PkReviewBrief? _brief;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ScheduleReviewBriefPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.course.code != widget.course.code ||
        oldWidget.course.teacherAndCode != widget.course.teacherAndCode) {
      _load();
    }
  }

  Future<void> _load() async {
    final int generation = ++_generation;
    setState(() {
      _loading = true;
      _brief = null;
    });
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
      if (!mounted || generation != _generation) return;
      setState(() {
        _brief = brief;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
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
        color: colors.base200,
        borderRadius: BorderRadius.circular(GfRadius.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          GfText(
            text,
            style: TextStyle(fontSize: 12, color: colors.textSecondary),
          ),
          if (brief != null && brief.courseId > 0)
            TextButton(
              key: const Key('planner-course-details-link'),
              onPressed: () {
                final Iterable<PkReviewBriefClass> matches = brief.classes
                    .where(
                      (PkReviewBriefClass c) =>
                          c.classCode == widget.course.code,
                    );
                final int? offering = matches.isEmpty
                    ? null
                    : matches.first.offeringId;
                final GoRouter router = GoRouter.of(context);
                if (widget.popBeforeNavigate) {
                  Navigator.of(context).pop();
                }
                router.push(
                  '/courses/${brief.courseId}${offering != null && offering > 0 ? '?offeringId=$offering' : ''}',
                );
              },
              child: GfText(l10n.coursesTitle),
            ),
        ],
      ),
    );
  }
}

/// 自定义占位事件 sheet：星期 / 节次 / 周次 多选。
class ScheduleCustomEventSheet extends ConsumerStatefulWidget {
  const ScheduleCustomEventSheet({super.key});

  @override
  ConsumerState<ScheduleCustomEventSheet> createState() =>
      _ScheduleCustomEventSheetState();
}

class _ScheduleCustomEventSheetState
    extends ConsumerState<ScheduleCustomEventSheet> {
  int _day = 1;
  final Set<int> _sections = <int>{};
  final Set<int> _weeks = <int>{1};

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final type = GfTheme.typographyOf(context);
    final labelStyle = type.small.copyWith(
      fontWeight: FontWeight.w600,
      color: colors.textSecondary,
    );
    final store = ref.watch(scheduleStoreProvider.notifier);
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
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    GfText(l10n.scheduleAddCustomEvent, style: type.title3),
                    const SizedBox(height: 12),
                    GfText(l10n.timetableBlockDays, style: labelStyle),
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
                    GfText(l10n.schedulePeriods, style: labelStyle),
                    const SizedBox(height: 6),
                    _NumberChoices(
                      count: 12,
                      selected: _sections,
                      onTap: (value) => setState(() {
                        if (!_sections.remove(value)) _sections.add(value);
                      }),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: GfSpace.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        GfText(l10n.scheduleWeeksLabel, style: labelStyle),
                        if (_weeks.isNotEmpty)
                          GfText(
                            _weeks.length == 1
                                ? l10n.scheduleWeekN(_weeks.single)
                                : l10n.timetableWeeksRange(
                                    formatWeeksText(_weeks.toList()),
                                  ),
                            style: type.subhead.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _NumberChoices(
                      count: kMaxWeek,
                      selected: _weeks,
                      onTap: (value) => setState(() {
                        if (!_weeks.remove(value)) _weeks.add(value);
                      }),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: GfButton(
                      label: l10n.commonCancel,
                      variant: GfButtonVariant.ghost,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ValueListenableBuilder<bool>(
                      valueListenable: store.configurationSaving,
                      builder: (context, saving, _) => GfButton(
                        label: l10n.commonSave,
                        onPressed: saving || _sections.isEmpty || _weeks.isEmpty
                            ? null
                            : () {
                                final event = store.addCustomEvent(
                                  label: l10n.scheduleCustomEventLabel,
                                  day: _day,
                                  sections: _sections.toList(),
                                  weeks: _weeks.toList(),
                                );
                                if (event != null) Navigator.of(context).pop();
                              },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Balance period and week rows without shrinking the touch targets. Wrap
/// still lets larger type take more space than a nominal cell.
class _NumberChoices extends StatelessWidget {
  const _NumberChoices({
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final int count;
  final Set<int> selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 6.0;
        final available = constraints.maxWidth + gap;
        final capacity = (available ~/ (44 + gap)).clamp(1, count);
        final rows = (count / capacity).ceil();
        final columns = (count / rows).ceil();
        final width = (available / columns).floorToDouble() - gap;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var value = 1; value <= count; value++)
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: width),
                child: _ChoiceChip(
                  label: '$value',
                  selected: selected.contains(value),
                  onTap: () => onTap(value),
                ),
              ),
          ],
        );
      },
    );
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
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(GfRadius.sm),
        child: Container(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: selected ? colors.primary : colors.base100,
            borderRadius: BorderRadius.circular(GfRadius.sm),
            border: Border.all(color: selected ? colors.primary : colors.line),
          ),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: GfText(
              label,
              style: GfTheme.typographyOf(context).subhead.copyWith(
                fontWeight: FontWeight.w600,
                color: selected ? colors.primaryContent : colors.baseContent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
