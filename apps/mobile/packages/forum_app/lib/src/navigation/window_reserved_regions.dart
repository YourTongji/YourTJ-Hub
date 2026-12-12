import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../theme/glass_preferences_provider.dart';

final windowReservedRegionsProvider = StreamProvider<WindowReservedRegions?>((
  ref,
) {
  // Both layouts derive their geometry from the same native EventChannel.
  final snapshot = ref.watch(nativeWindowSnapshotProvider);
  return Stream.value(WindowReservedRegions.fromSnapshot(snapshot));
});

/// Geometry supplied by the current iOS Flutter view, in logical pixels.
/// Only a matching snapshot can authorize controls outside its safe area.
@immutable
class WindowReservedRegions {
  // Four 48dp destinations, inner padding and an 8dp outer margin.
  static const navigationClearance = 224.0;
  const WindowReservedRegions({
    required this.size,
    required this.safeArea,
    required this.occlusions,
  });

  final Size size;
  final EdgeInsets safeArea;
  final List<Rect> occlusions;

  static WindowReservedRegions? fromMessage(Object? message) =>
      fromSnapshot(GfNativeWindowSnapshot.fromMessage(message));

  static WindowReservedRegions? fromSnapshot(GfNativeWindowSnapshot? snapshot) {
    if (snapshot == null) return null;
    return WindowReservedRegions(
      size: snapshot.size,
      safeArea: snapshot.safeArea,
      occlusions: snapshot.occlusionRects,
    );
  }

  /// Uses a clear vertical interval in an existing side inset; content never
  /// gives up more width. Geometry must agree with Flutter after each resize.
  /// [topInset] is the space occupied above a bottom-aligned root viewport,
  /// such as the preview notice. Returned coordinates are local to that viewport.
  Rect? navigationFrame(
    MediaQueryData media,
    Size layoutSize, {
    double topInset = 0,
  }) {
    bool near(double a, double b) => (a - b).abs() < .5;
    if (!topInset.isFinite ||
        topInset < 0 ||
        layoutSize.height <= 0 ||
        !near(size.width, layoutSize.width) ||
        !near(size.height, layoutSize.height + topInset) ||
        !near(size.width, media.size.width) ||
        !near(size.height, media.size.height) ||
        !near(safeArea.left, media.viewPadding.left) ||
        // A preview notice can consume the entire top safe area before
        // the route is laid out. All visible edges must still agree.
        !(near(safeArea.top, media.viewPadding.top) ||
            (media.viewPadding.top == 0 && topInset >= safeArea.top)) ||
        !near(safeArea.right, media.viewPadding.right) ||
        !near(safeArea.bottom, media.viewPadding.bottom)) {
      return null;
    }

    const minimumHeight = navigationClearance;
    const minimumWidth = 72.0;
    final bottom =
        size.height -
        (media.viewInsets.bottom > safeArea.bottom
            ? media.viewInsets.bottom
            : safeArea.bottom);
    final top = safeArea.top > topInset ? safeArea.top : topInset;
    // Prefer the right pocket; rotation/Split View can put it on the left.
    for (final strip in [
      Rect.fromLTRB(size.width - safeArea.right, top, size.width, bottom),
      Rect.fromLTRB(0, top, safeArea.left, bottom),
    ]) {
      if (strip.width < minimumWidth || strip.height < minimumHeight) continue;
      final blockers =
          occlusions
              .where((frame) => frame.overlaps(strip))
              .map((frame) => frame.intersect(strip))
              .toList()
            ..sort((a, b) => a.top.compareTo(b.top));
      var start = strip.top;
      final gaps = <Rect>[];
      for (final blocker in blockers) {
        if (blocker.top - start >= minimumHeight) {
          gaps.add(Rect.fromLTRB(strip.left, start, strip.right, blocker.top));
        }
        if (blocker.bottom > start) start = blocker.bottom;
      }
      if (strip.bottom - start >= minimumHeight) {
        gaps.add(Rect.fromLTRB(strip.left, start, strip.right, strip.bottom));
      }
      if (gaps.isNotEmpty) return gaps.last.shift(Offset(0, -topInset));
    }
    return null;
  }
}
