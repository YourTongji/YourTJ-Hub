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
// DuoCover rotated 90° (678×466) and the same viewports below the 44pt
// preview notice (422 high in landscape, 634 high in portrait).
const Size duoCoverLandscapeSize = Size(678, 466);
const Size duoCoverLandscapeNoticeSize = Size(678, 422);
const Size duoCoverNoticeSize = Size(466, 634);
// DuoInnerLandscape below the 44pt preview notice (669-44).
const Size duoLandscapeNoticeSize = Size(951, 625);
// Duo postures reduced by the 84pt HUD/status pocket and/or the 44pt preview notice.
const Size duoLandscapeHudSize = Size(867, 669);
const Size duoLandscapeHudNoticeSize = Size(867, 625);
const Size duoCoverHudNoticeSize = Size(382, 634);
const Size duoCoverLandscapeHudNoticeSize = Size(594, 422);
// One half of a 951pt Duo display (50/50 split pane) below the 44pt notice.
const Size duoHalfPaneNoticeSize = Size(455, 625);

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
    safeArea: window.safeArea,
    nativeWindow: window,
    textScale: textScale,
  );
}
