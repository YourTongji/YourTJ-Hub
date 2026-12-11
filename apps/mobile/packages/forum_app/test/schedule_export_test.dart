import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/schedule/schedule_export_service.dart';
import 'package:forum_app/src/schedule/schedule_grid.dart';
import 'package:ui_kit/ui_kit.dart';

void main() {
  testWidgets('PNG export includes the full grid from a short viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 320);
    addTearDown(tester.view.reset);

    late BuildContext pageContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            pageContext = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );

    final grid = buildScheduleGridData(const [], const [], maxRows: 11);
    final bytes = (await tester.runAsync(() async {
      final capture = captureSchedulePng(
        pageContext,
        grid,
        sectionTimesFor(11, null),
      );
      await tester.pump();
      return capture;
    }))!;
    final header = ByteData.sublistView(bytes);
    expect(header.getUint32(16), greaterThan(480 * 3));
    expect(header.getUint32(20), greaterThan(320 * 3));
  });
}
