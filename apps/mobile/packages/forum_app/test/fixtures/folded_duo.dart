import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

const duoDivision = Rect.fromLTRB(455.5, 0, 495.5, 669);

/// A partially open Duo with its status area on the right. Larger text
/// can collapse a directory without clearing the native division.
FoldableLayoutMetrics setUpFoldedDuo(
  WidgetTester tester, {
  double textScale = 1.6,
}) {
  const window = GfNativeWindowSnapshot(
    size: Size(951, 669),
    safeArea: EdgeInsets.only(right: 84),
    divisionRects: [duoDivision],
    userInterfaceIdiom: GfUserInterfaceIdiom.phone,
  );
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = window.size
    ..padding = const FakeViewPadding(right: 84);
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  return FoldableLayoutMetrics.resolve(
    size: window.size,
    nativeWindow: window,
    textScale: textScale,
  );
}
