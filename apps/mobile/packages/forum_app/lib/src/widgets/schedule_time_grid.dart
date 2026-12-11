import 'dart:math' as math;
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../schedule/schedule_grid.dart';

/// Shared planner/official timetable. Only callers own editing or persistence.
class ScheduleTimeGrid extends StatefulWidget {
  // A full export has room for the time axis and every weekday at the
  // current text size, so the export never uses the horizontal viewport.
  static double exportWidthOf(BuildContext context) =>
      590 * _textScaleOf(context);

  static double _textScaleOf(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    // Small text can scale more than titles under nonlinear accessibility scaling.
    return [
      9.5,
      10.0,
      11.0,
      12.0,
    ].map((size) => scaler.scale(size) / size).fold(1.0, math.max);
  }

  const ScheduleTimeGrid({
    super.key,
    required this.grid,
    required this.times,
    required this.onTapCourse,
    this.onTapEmptyCell,
    this.emptyLabel,
    this.selectedCourseCode,
    this.stickyWeekdayHeader = false,
  });

  static const Key stickyWeekdayHeaderKey = ValueKey<String>(
    'schedule-sticky-weekday-header',
  );

  final String? emptyLabel;
  final ScheduleGridData grid;
  final List<SectionTime> times;
  final void Function(int day, int section)? onTapEmptyCell;
  final ValueChanged<PkCourseOnTable> onTapCourse;

  /// Optional class code currently inspected in the Duo right-hand pane;
  /// renders a crisp primary focus border around the matching course block(s).
  final String? selectedCourseCode;

  /// When `true` (bounded-height Duo Landscape / LargeTablet workspace pane),
  /// pins the time-axis + Mon–Sun weekday header above a vertically scrollable
  /// grid body using [GfScrollEdgeBlur] with [GfScrollEdgeStyle.hard].
  final bool stickyWeekdayHeader;

  @override
  State<ScheduleTimeGrid> createState() => _ScheduleTimeGridState();
}

class _ScheduleTimeGridState extends State<ScheduleTimeGrid> {
  final _horizontal = ScrollController();
  final _headerHorizontal = ScrollController();

  @override
  void initState() {
    super.initState();
    _horizontal.addListener(_syncHeaderHorizontal);
  }

  void _syncHeaderHorizontal() {
    if (!_headerHorizontal.hasClients || !_horizontal.hasClients) return;
    final double target = _horizontal.offset.clamp(
      _headerHorizontal.position.minScrollExtent,
      _headerHorizontal.position.maxScrollExtent,
    );
    if ((_headerHorizontal.offset - target).abs() > 0.5) {
      _headerHorizontal.jumpTo(target);
    }
  }

  @override
  void dispose() {
    _horizontal.removeListener(_syncHeaderHorizontal);
    _horizontal.dispose();
    _headerHorizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final l = AppLocalizations.of(context);
    final scale = ScheduleTimeGrid._textScaleOf(context);
    final minimumHeights = computeRowHeights(
      GridLayout(
        cellCourses: widget.grid.cellCourses,
        cellSpans: widget.grid.cellSpans,
        occupiedGrid: widget.grid.occupiedGrid,
      ),
      const RowMetrics(baseH: 64, padV: 4, multiCardH: 64),
    );
    final scaled = ScheduleGridData(
      cellCourses: widget.grid.cellCourses,
      cellSpans: widget.grid.cellSpans,
      occupiedGrid: widget.grid.occupiedGrid,
      rowHeights: [
        for (var row = 0; row < minimumHeights.length; row++)
          (math.max(minimumHeights[row], widget.grid.rowHeights[row]) * scale)
              .ceil(),
      ],
      conflicts: widget.grid.conflicts,
    );
    final bodyHeight = scaled.rowHeights.fold<double>(0, (sum, h) => sum + h);
    final headerHeight = 36 * scale;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 588 * scale;
        final timeWidth = math.min(
          (widget.stickyWeekdayHeader ? 50.0 : 56.0) * scale,
          width * .4,
        );
        final available = width - timeWidth - 2;
        final double minDayWidth = widget.stickyWeekdayHeader ? 62.0 : 76.0;
        final dayWidth = math.max(minDayWidth * scale, available / 7);
        final scrolls = dayWidth * 7 > available + 1;
        final bool useSticky =
            widget.stickyWeekdayHeader && constraints.hasBoundedHeight;

        if (useSticky) {
          final Widget stickyHeader = GfScrollEdgeBlur(
            key: ScheduleTimeGrid.stickyWeekdayHeaderKey,
            edge: GfScrollEdgePosition.top,
            style: GfScrollEdgeStyle.hard,
            extent: headerHeight,
            baseColor: colors.base100,
            child: Row(
              children: [
                SizedBox(
                  width: timeWidth,
                  child: _HeaderCell(
                    label: l.scheduleTimeAxis,
                    height: headerHeight,
                    transparentFill: true,
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _headerHorizontal,
                    scrollDirection: Axis.horizontal,
                    physics: const NeverScrollableScrollPhysics(),
                    child: SizedBox(
                      width: 7 * dayWidth,
                      child: Row(
                        children: [
                          for (final day in _weekdayLabels(l))
                            SizedBox(
                              width: dayWidth,
                              child: _HeaderCell(
                                label: day,
                                height: headerHeight,
                                transparentFill: true,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );

          final Widget gridBody = SingleChildScrollView(
            key: const PageStorageKey<String>('schedule-grid-vertical'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: timeWidth,
                      child: Column(
                        children: [
                          for (
                            var row = 0;
                            row < scaled.rowHeights.length;
                            row++
                          )
                            SizedBox(
                              height: scaled.rowHeights[row].toDouble(),
                              child: _TimeCell(row: row, times: widget.times),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Scrollbar(
                        controller: _horizontal,
                        child: SingleChildScrollView(
                          key: const PageStorageKey('schedule-grid-horizontal'),
                          controller: _horizontal,
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(
                            width: 7 * dayWidth,
                            height: bodyHeight,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var day = 0; day < 7; day++)
                                  SizedBox(
                                    width: dayWidth,
                                    child: _DayColumn(
                                      day: day,
                                      grid: scaled,
                                      conflicts: scaled.conflicts,
                                      selectedCourseCode:
                                          widget.selectedCourseCode,
                                      onTapEmptyCell:
                                          widget.onTapEmptyCell == null
                                          ? null
                                          : (section) => widget.onTapEmptyCell!(
                                              day + 1,
                                              section,
                                            ),
                                      onTapCourse: widget.onTapCourse,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (widget.emptyLabel != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: GfText(
                      widget.emptyLabel!,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.base100,
                    borderRadius: BorderRadius.circular(
                      GfTheme.radiiOf(context).box,
                    ),
                    border: Border.all(color: colors.line),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      stickyHeader,
                      Expanded(child: gridBody),
                    ],
                  ),
                ),
              ),
              if (scrolls)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: GfText(
                    l.scheduleGridScrollHint,
                    style: GfTheme.typographyOf(context).caption,
                  ),
                ),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                color: colors.base100,
                borderRadius: BorderRadius.circular(GfRadius.md),
                border: Border.all(
                  color: colors.separator,
                  width: gfHairline(context),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: timeWidth,
                    child: Column(
                      children: [
                        GfScrollEdgeBlur(
                          edge: GfScrollEdgePosition.top,
                          style: GfScrollEdgeStyle.hard,
                          extent: headerHeight,
                          baseColor: colors.base100,
                          child: _HeaderCell(
                            label: l.scheduleTimeAxis,
                            height: headerHeight,
                            transparentFill: true,
                          ),
                        ),
                        for (var row = 0; row < scaled.rowHeights.length; row++)
                          SizedBox(
                            height: scaled.rowHeights[row].toDouble(),
                            child: _TimeCell(row: row, times: widget.times),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Scrollbar(
                      controller: _horizontal,
                      child: SingleChildScrollView(
                        key: const PageStorageKey('schedule-grid-horizontal'),
                        controller: _horizontal,
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: 7 * dayWidth,
                          child: Column(
                            children: [
                              GfScrollEdgeBlur(
                                key: ScheduleTimeGrid.stickyWeekdayHeaderKey,
                                edge: GfScrollEdgePosition.top,
                                style: GfScrollEdgeStyle.hard,
                                extent: headerHeight,
                                baseColor: colors.base100,
                                child: Row(
                                  children: [
                                    for (final day in _weekdayLabels(l))
                                      SizedBox(
                                        width: dayWidth,
                                        child: _HeaderCell(
                                          label: day,
                                          height: headerHeight,
                                          transparentFill: true,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                height: bodyHeight,
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    for (var day = 0; day < 7; day++)
                                      SizedBox(
                                        width: dayWidth,
                                        child: _DayColumn(
                                          day: day,
                                          grid: scaled,
                                          conflicts: scaled.conflicts,
                                          selectedCourseCode:
                                              widget.selectedCourseCode,
                                          onTapEmptyCell:
                                              widget.onTapEmptyCell == null
                                              ? null
                                              : (section) =>
                                                    widget.onTapEmptyCell!(
                                                      day + 1,
                                                      section,
                                                    ),
                                          onTapCourse: widget.onTapCourse,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (scrolls)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: GfText(
                  l.scheduleGridScrollHint,
                  style: GfTheme.typographyOf(context).caption,
                ),
              ),
            if (widget.emptyLabel != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: GfText(widget.emptyLabel!, textAlign: TextAlign.center),
              ),
          ],
        );
      },
    );
  }
}

List<String> _weekdayLabels(AppLocalizations l) => [
  l.scheduleDayMon,
  l.scheduleDayTue,
  l.scheduleDayWed,
  l.scheduleDayThu,
  l.scheduleDayFri,
  l.scheduleDaySat,
  l.scheduleDaySun,
];

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({
    required this.label,
    required this.height,
    this.transparentFill = false,
  });
  final String label;
  final double height;
  final bool transparentFill;
  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final hairline = gfHairline(context);
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: transparentFill ? null : colors.base200.withValues(alpha: .7),
        border: Border(
          bottom: BorderSide(color: colors.separator, width: hairline),
          right: BorderSide(color: colors.separator, width: hairline),
        ),
      ),
      child: GfText(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: colors.baseContent,
        ),
      ),
    );
  }
}

class _TimeCell extends StatelessWidget {
  const _TimeCell({required this.row, required this.times});

  final int row;
  final List<SectionTime> times;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final SectionTime? time = row < times.length ? times[row] : null;
    final String? partKey = dayPartKeyForRow(row + 1, times);
    final String? partLabel = switch (partKey) {
      'morning' => l10n.scheduleMorning,
      'afternoon' => l10n.scheduleAfternoon,
      'evening' => l10n.scheduleEvening,
      _ => null,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(
            color: colors.separator,
            width: gfHairline(context),
          ),
          bottom: BorderSide(
            color: colors.separator,
            width: gfHairline(context),
          ),
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (partLabel != null)
              GfText(
                partLabel,
                style: TextStyle(
                  fontSize: 9.5,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: colors.primary.withValues(alpha: 0.8),
                ),
              ),
            GfText(
              '${row + 1}',
              style: TextStyle(
                fontSize: 12,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: colors.textSecondary,
              ),
            ),
            if (time != null)
              GfText(
                '${time.start}\n${time.end}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 9.5,
                  height: 1.1,
                  color: colors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 单天列：Stack 分层 —— 行发丝线底 + 空格点击层 + 课程卡（行高累计定位）。
class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.day,
    required this.grid,
    required this.conflicts,
    this.selectedCourseCode,
    required this.onTapEmptyCell,
    required this.onTapCourse,
  });

  final int day;
  final ScheduleGridData grid;
  final Map<String, List<PkConflictItem>> conflicts;
  final String? selectedCourseCode;
  final void Function(int section)? onTapEmptyCell;
  final void Function(PkCourseOnTable course) onTapCourse;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final int rows = grid.rowHeights.length;
    final List<Widget> children = <Widget>[];

    double yOf(int row) {
      double total = 0;
      for (int i = 0; i < row; i++) {
        total += grid.rowHeights[i].toDouble();
      }
      return total;
    }

    // 行背景（发丝线）。
    for (int row = 0; row < rows; row++) {
      children.add(
        Positioned(
          top: yOf(row),
          left: 0,
          right: 0,
          height: grid.rowHeights[row].toDouble(),
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  right: BorderSide(
                    color: colors.separator,
                    width: gfHairline(context),
                  ),
                  bottom: BorderSide(
                    color: colors.separator,
                    width: gfHairline(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // 单元格：课程卡 or 空格点击层（跨行簇只渲染锚点格）。
    for (int row = 0; row < rows; row++) {
      final List<PkCourseOnTable> courses = grid.cellCourses[row][day];
      final bool covered = grid.occupiedGrid[row][day];
      if (covered) continue;
      if (courses.isNotEmpty) {
        final int span = grid.cellSpans[row][day] < 1
            ? 1
            : grid.cellSpans[row][day];
        double height = 0;
        for (int i = 0; i < span && row + i < rows; i++) {
          height += grid.rowHeights[row + i].toDouble();
        }
        children.add(
          Positioned(
            top: yOf(row),
            left: 1,
            right: 1,
            height: height,
            child: _CourseCell(
              courses: courses,
              compact: courses.length > 1 || span == 1,
              conflicts: conflicts,
              selectedCourseCode: selectedCourseCode,
              onTapCourse: onTapCourse,
            ),
          ),
        );
      } else if (onTapEmptyCell != null) {
        children.add(
          Positioned(
            top: yOf(row),
            left: 0,
            right: 0,
            height: grid.rowHeights[row].toDouble(),
            child: Semantics(
              button: true,
              excludeSemantics: true,
              label: AppLocalizations.of(context).scheduleEmptyCell(
                _weekdayLabels(AppLocalizations.of(context))[day],
                row + 1,
              ),
              onTap: () => onTapEmptyCell!(row + 1),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  excludeFromSemantics: true,
                  onTap: () => onTapEmptyCell!(row + 1),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );
      }
    }

    return Stack(children: children);
  }
}

class _CourseCell extends StatelessWidget {
  const _CourseCell({
    required this.courses,
    required this.compact,
    required this.conflicts,
    this.selectedCourseCode,
    required this.onTapCourse,
  });

  final List<PkCourseOnTable> courses;
  final bool compact;
  final Map<String, List<PkConflictItem>> conflicts;
  final String? selectedCourseCode;
  final void Function(PkCourseOnTable course) onTapCourse;

  @override
  Widget build(BuildContext context) {
    if (courses.length == 1) {
      return _CourseCard(
        course: courses.first,
        compact: compact,
        conflicts: conflicts,
        selected:
            selectedCourseCode != null &&
            courses.first.code == selectedCourseCode,
        onTap: () => onTapCourse(courses.first),
      );
    }
    return Column(
      children: <Widget>[
        for (int i = 0; i < courses.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 1, bottom: 1),
              child: _CourseCard(
                course: courses[i],
                compact: compact,
                conflicts: conflicts,
                selected:
                    selectedCourseCode != null &&
                    courses[i].code == selectedCourseCode,
                onTap: () => onTapCourse(courses[i]),
              ),
            ),
          ),
      ],
    );
  }
}

/// 课程卡（课表格内）。
class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.compact,
    required this.conflicts,
    this.selected = false,
    required this.onTap,
  });

  final PkCourseOnTable course;
  final bool compact;
  final Map<String, List<PkConflictItem>> conflicts;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool custom = course.code.startsWith(kCustomEventCodePrefix);
    final bool conflicted = _isConflicted(course);
    final Color fill = custom ? colors.base200 : _slotColor(context, course);
    final String name = course.courseName.isNotEmpty
        ? course.courseName
        : course.code;
    final String teacher = compactTeacherName(teacherNameOf(course), 2);
    final String weeksText = formatDisplayWeeks(
      course.occupyWeek,
      (PkWeekParity parity) => parity == PkWeekParity.odd
          ? l10n.scheduleParityOdd
          : l10n.scheduleParityEven,
      (String range) => l10n.scheduleWeeksN(range),
    );
    final String room = course.occupyRoom ?? '';

    final accent = HSLColor.fromColor(
      fill,
    ).withLightness(colors.isDark ? .72 : .38).toColor();
    final parity = detectWeekParity(course.occupyWeek);
    final compactWeeks = switch (parity) {
      PkWeekParity.odd => l10n.scheduleParityOdd,
      PkWeekParity.even => l10n.scheduleParityEven,
      _ => weeksText,
    };
    final action = custom ? null : onTap;
    final label = [
      name,
      _weekdayLabels(l10n)[course.occupyDay - 1],
      l10n.scheduleSectionsN(formatWeeksText(course.occupyTime)),
      room,
      teacherNameOf(course),
      weeksText,
      if (conflicted) l10n.scheduleConflictBadge,
    ].where((part) => part.isNotEmpty).join(' · ');
    return Semantics(
      label: label,
      button: action != null,
      onTap: action,
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 1),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(GfRadius.sm),
          border: Border.all(
            color: selected
                ? colors.primary
                : (custom ? colors.line : accent.withValues(alpha: .22)),
            width: selected ? 2.0 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: action,
            excludeFromSemantics: true,
            focusColor: accent.withValues(alpha: .22),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (!custom)
                    Center(
                      child: Container(
                        width: 22,
                        height: 2,
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  GfText(
                    name,
                    maxLines: compact ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: colors.baseContent,
                    ),
                  ),
                  if (room.isNotEmpty)
                    GfText(
                      room,
                      maxLines: compact ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.15,
                        fontWeight: FontWeight.w500,
                        color: colors.baseContent,
                      ),
                    ),
                  if (!custom && teacher.isNotEmpty && !compact)
                    GfText(
                      teacher,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.15,
                        color: colors.textSecondary,
                      ),
                    ),
                  if (weeksText.isNotEmpty || conflicted)
                    Row(
                      children: [
                        Expanded(
                          child: GfText(
                            compact ? compactWeeks : weeksText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              height: 1.15,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                        if (conflicted)
                          GfSymbol(
                            'circle-alert',
                            size: 14,
                            color: colors.error,
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 冲突判定：deriveConflicts 以基础课号/custom 伪课号为键。
  bool _isConflicted(PkCourseOnTable course) {
    final String base = course.code.startsWith(kCustomEventCodePrefix)
        ? course.code
        : getCourseBaseCode(course.code);
    return (conflicts[base] ?? const <PkConflictItem>[]).isNotEmpty;
  }

  Color _slotColor(BuildContext context, PkCourseOnTable course) {
    final int slot = courseColorSlotFor(
      course.code.startsWith('campus:') || course.code.isEmpty
          ? course.courseName
          : course.code,
    );
    final bool dark = GfTheme.colorsOf(context).isDark;
    return (dark ? kCourseSlotColorsDark : kCourseSlotColorsLight)[(slot - 1) %
        8];
  }
}
