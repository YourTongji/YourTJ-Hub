import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../schedule/schedule_grid.dart';
import '../../schedule/schedule_store.dart';
import '../../widgets/schedule_time_grid.dart';

/// Export actions offered in the PK schedule command bar & Duo side actions.
enum ScheduleExportAction { png, csv }

/// Exports all rows and weekdays using a separate, unscrolled grid.
Future<void> exportSchedulePng({
  required BuildContext context,
  required ScheduleGridData grid,
  required List<SectionTime> times,
}) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  try {
    final Uint8List bytes = await captureSchedulePng(context, grid, times);
    if (!context.mounted) return;
    final Directory dir = Directory.systemTemp;
    final File file = File('${dir.path}/yourtj-schedule.png');
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[XFile(file.path, mimeType: 'image/png')],
        subject: l10n.scheduleExportPng,
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    showGfToast(context, '$e', error: true);
  }
}

@visibleForTesting
Future<Uint8List> captureSchedulePng(
  BuildContext context,
  ScheduleGridData grid,
  List<SectionTime> times,
) async {
  final boundaryKey = GlobalKey();
  final width = ScheduleTimeGrid.exportWidthOf(context);
  final exportGrid = InheritedTheme.captureAll(
    context,
    RepaintBoundary(
      key: boundaryKey,
      child: ScheduleTimeGrid(
        grid: grid,
        times: times,
        onTapCourse: (_) {},
      ),
    ),
  );
  // A painted off-screen layer can be captured without covering the current
  // screen or imposing the height of the interactive scrolling viewport.
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      top: 0,
      left: 0,
      width: width,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Transform.translate(
            offset: Offset(-width, 0),
            child: exportGrid,
          ),
        ),
      ),
    ),
  );
  Overlay.of(context).insert(entry);
  try {
    await WidgetsBinding.instance.endOfFrame;
    final boundary = boundaryKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.hasSize) {
      throw StateError('Timetable export did not finish layout');
    }
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    try {
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (bytes == null) throw StateError('PNG encode failed');
      return bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes);
    } finally {
      image.dispose();
    }
  } finally {
    entry.remove();
    entry.dispose();
  }
}

/// Exports the active [plan] as a UTF-8 BOM CSV file (Excel-compatible in
/// Chinese locales) and shares it via the system share sheet.
Future<void> exportScheduleCsv({
  required BuildContext context,
  required PkPlan plan,
}) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final String csv = buildScheduleCsv(plan);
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
    if (!context.mounted) return;
    showGfToast(context, '$e', error: true);
  }
}

/// CSV 行：课程名,星期,开始节,结束节,教师,教室,周次（一个时间段一行）。
String buildScheduleCsv(PkPlan plan) {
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

String _csvCell(String value) {
  if (value.contains(',') || value.contains('"') || value.contains('\n')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

String _stripTeacherCode(String teacherAndCode) {
  final List<String> names = teacherAndCode
      .split(RegExp(r'[,，、]'))
      .map((String part) => part.replaceAll(RegExp(r'\([^)]*\)$'), '').trim())
      .where((String part) => part.isNotEmpty)
      .toList();
  return names.join('、');
}

String _weeksText(List<int> weeks) {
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
