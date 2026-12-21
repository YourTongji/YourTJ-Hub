import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// Canonical iPhone Duo posture sizes and hinge shared by layout tests.
const Size duoCoverSize = Size(466, 678);
const Size duoInnerPortraitSize = Size(669, 951);
const Size duoLandscapeSize = Size(951, 669);
const Size largeTabletSize = Size(1100, 800);
const Rect duoDivision = Rect.fromLTRB(455.5, 0, 495.5, 669);
const Rect duoPortraitDivision = Rect.fromLTRB(0, 455.5, 669, 495.5);

/// A partially open Duo with its status area on the right. Larger text
/// can collapse a directory without clearing the native division.
FoldableLayoutMetrics setUpFoldedDuo(
  WidgetTester tester, {
  double textScale = 1.6,
}) {
  const window = GfNativeWindowSnapshot(
    size: duoLandscapeSize,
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
