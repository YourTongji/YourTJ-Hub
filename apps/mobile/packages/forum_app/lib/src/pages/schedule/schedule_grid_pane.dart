import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../schedule/schedule_store.dart';
import '../../server_messages.dart';
import '../../widgets/schedule_time_grid.dart';
import 'schedule_config_bar.dart';
import 'schedule_sheets.dart';

/// Timetable grid pane shared by the compact timetable tab and the 56% left
/// workspace pane on `DuoInnerLandscape` / `LargeTablet`.
class ScheduleGridPane extends ConsumerWidget {
  const ScheduleGridPane({
    super.key,
    required this.boundaryKey,
    required this.sectionOverrides,
    required this.onInspectCourse,
    this.selectedCourseCode,
    this.splitMode = false,
    this.calendars = const <PkCalendarItem>[],
    this.outdated = false,
    this.syncing = false,
    this.onSyncLatest,
    this.onOpenFilters,
    this.handoffCard,
    this.statusSummary,
  });

  static const Key duoHeaderBlurKey = ValueKey<String>(
    'schedule-duo-grid-header-blur',
  );

  final GlobalKey boundaryKey;
  final List<SectionTime> sectionOverrides;

  /// Called when the user taps a non-custom course card on the timetable.
  /// In compact/portrait layouts, callers open [ScheduleCourseDetailSheet] via
  /// `showGfBottomSheet`; in Duo Landscape / LargeTablet, callers update the
  /// persistent right-hand inspector pane directly.
  final ValueChanged<PkCourseOnTable> onInspectCourse;

  /// Highlighted class code currently inspected in the Duo right pane.
  final String? selectedCourseCode;

  /// When `true` (Duo Landscape / LargeTablet left 56% pane), renders a
  /// pinned hard-edge header bar above a full-height sticky-weekday 7-day grid.
  final bool splitMode;

  final List<PkCalendarItem> calendars;
  final bool outdated;
  final bool syncing;
  final VoidCallback? onSyncLatest;
  final VoidCallback? onOpenFilters;
  final Widget? handoffCard;
  final Widget? statusSummary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScheduleState state = ref.watch(scheduleStoreProvider);
    final ScheduleStoreNotifier notifier = ref.read(
      scheduleStoreProvider.notifier,
    );
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final ScheduleGridData grid = state.grid;
    final int maxRows = maxRowsForCalendar(state.majorSelected.calendarId);
    final List<SectionTime> times = sectionTimesFor(
      maxRows,
      sectionOverrides.isEmpty ? null : sectionOverrides,
    );

    final Widget repaintedGrid = RepaintBoundary(
      key: boundaryKey,
      child: ScheduleTimeGrid(
        emptyLabel: state.stats.courseCount == 0 ? l10n.commonEmpty : null,
        grid: grid,
        times: times,
        selectedCourseCode: selectedCourseCode,
        stickyWeekdayHeader: splitMode,
        onTapEmptyCell: notifier.isMajorSelected
            ? (int day, int section) =>
                  _openCellPicker(context, ref, day, section)
            : null,
        onTapCourse: (PkCourseOnTable course) {
          if (course.code.startsWith(kCustomEventCodePrefix)) return;
          onInspectCourse(course);
        },
      ),
    );

    if (!splitMode) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ScheduleWeekFilter(
              week: state.weekView.week,
              onChanged: (int? week) => notifier.setWeekView(
                PkWeekView(week: week, useCurrent: false),
              ),
            ),
          ),
          repaintedGrid,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GfScrollEdgeBlur(
          key: duoHeaderBlurKey,
          edge: GfScrollEdgePosition.top,
          style: GfScrollEdgeStyle.hard,
          baseColor: colors.base100,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SchedulePlanBar(
                  notifier: notifier,
                  state: state,
                  compact: true,
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    SizedBox(
                      width: 156,
                      child: ScheduleWeekFilter(
                        week: state.weekView.week,
                        onChanged: (int? week) => notifier.setWeekView(
                          PkWeekView(week: week, useCurrent: false),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: ScheduleStatsFooter(state: state)),
                  ],
                ),
                if (outdated && onSyncLatest != null) ...<Widget>[
                  const SizedBox(height: 6),
                  ScheduleDataOutdatedBanner(
                    loading: syncing,
                    onTap: onSyncLatest!,
                  ),
                ],
                if (handoffCard != null) ...<Widget>[
                  const SizedBox(height: 6),
                  handoffCard!,
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: repaintedGrid,
          ),
        ),
        if (statusSummary != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: statusSummary!,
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
            // P10 groups period 10 with 11–12.
            section: section == 10
                ? 6
                : getRowSection(section, state.majorSelected.calendarId!),
            includeAll: true,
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
          ScheduleCellPickerSheet(day: day, section: section, result: result),
    );
  }
}

/// 周次过滤控件（保持 ≥ 48dp 可触控高度）。
class ScheduleWeekFilter extends StatelessWidget {
  const ScheduleWeekFilter({
    super.key,
    required this.week,
    required this.onChanged,
  });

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
        color: colors.base100,
        borderRadius: BorderRadius.circular(GfTheme.radiiOf(context).field),
        border: Border.all(color: colors.line),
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
