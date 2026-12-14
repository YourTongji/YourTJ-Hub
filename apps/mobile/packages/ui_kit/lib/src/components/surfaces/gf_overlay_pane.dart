import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../layout/foldable_layout_metrics.dart';
import 'gf_overlay_positioning.dart';

/// Confines controls in a full-screen route to one usable side of a native
/// fold. Use the full or bottom-aligned width inside the route's SafeArea.
/// Leave the barrier, background and continuous image canvas outside it.
///
/// DialogRoute already handles Flutter display features. Only apply a native
/// division when the safe window still spans the full width of this route.
class GfOverlayPane extends StatelessWidget {
  const GfOverlayPane({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final metrics = FoldableLayoutMetrics.of(context);
    final window = metrics.nativeWindow;
    final hinge = metrics.hingeRect;
    final size = MediaQuery.sizeOf(context);
    return LayoutBuilder(
      builder: (context, bounds) {
        var insets = EdgeInsets.zero;
        if (window != null &&
            window.size == size &&
            hinge != null &&
            window.divisionRects.contains(hinge) &&
            bounds.hasBoundedHeight &&
            (bounds.maxWidth + window.safeArea.horizontal - size.width).abs() <
                .5) {
          // A preview notice can consume extra space above the navigator.
          // Work up from the bottom so its height is counted exactly once.
          final origin = Offset(
            window.safeArea.left,
            math.max(
              0,
              size.height - window.safeArea.bottom - bounds.maxHeight,
            ),
          );
          final pane = GfOverlayAnchorGeometry.solveModalSafeRect(
            viewportSize: bounds.biggest,
            hingeRect: hinge.shift(-origin),
            margin: 0,
          );
          insets = EdgeInsets.fromLTRB(
            pane.left,
            pane.top,
            bounds.maxWidth - pane.right,
            bounds.maxHeight - pane.bottom,
          );
        }
        // Preserve the live preview, selection and any upload during a fold.
        return Padding(padding: insets, child: child);
      },
    );
  }
}
