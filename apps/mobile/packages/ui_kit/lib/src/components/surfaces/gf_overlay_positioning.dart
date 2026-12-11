import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../layout/foldable_layout_metrics.dart';
import '../../theme/gf_theme.dart';

/// Placement preference for wide/unfolded modal sheets and dialogs when
/// avoiding an active folding hinge.
enum GfOverlayPlacement {
  /// Automatically picks the best pane (trigger half-pane or wider half-pane
  /// when a hinge is active; centered when flat).
  auto,

  /// Centers within the safe viewport (or within the wider half-pane if a
  /// hinge crosses center).
  center,

  /// Prefers the leading (left in LTR) half-pane or side alignment.
  leading,

  /// Prefers the trailing (right in LTR) half-pane or side alignment.
  trailing,
}

/// Resolved popover/context-menu geometry returned by
/// [GfOverlayAnchorGeometry.solvePopoverRect].
@immutable
class GfPopoverPlacement {
  const GfPopoverPlacement({
    required this.rect,
    required this.transformOrigin,
    required this.placedAbove,
    required this.safePane,
  });

  /// Final bounding rectangle in overlay coordinates (guaranteed inside
  /// [safePane] and never straddling an active hinge).
  final Rect rect;

  /// Fractional alignment (`-1..1`) within [rect] pointing toward the anchor
  /// trigger so spring scale transitions bloom directly from the trigger.
  final Alignment transformOrigin;

  /// Whether the solver flipped the popover above the trigger because the
  /// lower quadrant lacked space.
  final bool placedAbove;

  /// Confined safe pane within which [rect] was positioned.
  final Rect safePane;
}

/// Shared 4-quadrant & folding-hinge positioning solver for all Liquid Glass
/// transient overlays ([GfPopoverMenu], [GfContextMenu], [GfBottomSheet],
/// [GfActionSheet], [GfAlertDialog], [GfToast]).
///
/// Resolves MADR 0100's wide-window left-edge anchor offset defect by centering
/// menus relative to their trigger and auto-flipping across quadrants while
/// keeping transient surfaces strictly clear of active physical hinges
/// (`FoldableLayoutMetrics.hingeRect`) and system occlusions.
abstract final class GfOverlayAnchorGeometry {
  /// Lightweight non-blurring modal barrier scrim per MADR 0136 (12% light /
  /// 38% dark) to avoid stacking a second full-screen `BackdropFilter`.
  static Color barrierScrim(GfColors colors) => colors.isDark
      ? const Color.fromRGBO(0, 0, 0, 0.38)
      : const Color.fromRGBO(15, 23, 42, 0.12);

  /// Computes a hinge-safe bounding rectangle for modal sheets and dialogs.
  ///
  /// - When no active [hingeRect] exists, returns the safe viewport rect.
  /// - When a vertical hinge (Book posture) exists, confines the modal strictly
  ///   to either the left or right half-pane based on [placement] /
  ///   [preferredOrigin], defaulting to the wider half-pane (or trailing half
  ///   on ties) so the modal never straddles the physical fold.
  /// - When a horizontal hinge (Tabletop posture) exists, prefers the lower
  ///   interactive half-pane unless [preferredOrigin] is in the upper half or
  ///   the lower half has insufficient height.
  static Rect solveModalSafeRect({
    required Size viewportSize,
    EdgeInsets safeArea = EdgeInsets.zero,
    EdgeInsets viewInsets = EdgeInsets.zero,
    Rect? hingeRect,
    GfOverlayPlacement placement = GfOverlayPlacement.auto,
    Offset? preferredOrigin,
    double margin = 16.0,
    double railInsetLeading = 0.0,
    double railInsetTrailing = 0.0,
  }) {
    final double left = safeArea.left + railInsetLeading + margin;
    final double top = safeArea.top + margin;
    final double right = math.max(
      left + 1,
      viewportSize.width - safeArea.right - railInsetTrailing - margin,
    );
    final double bottom = math.max(
      top + 1,
      viewportSize.height - math.max(safeArea.bottom, viewInsets.bottom) - margin,
    );
    final Rect fullSafe = Rect.fromLTRB(left, top, right, bottom);

    if (hingeRect == null || hingeRect.isEmpty) {
      return fullSafe;
    }

    final bool isVerticalHinge = hingeRect.height >= hingeRect.width;
    if (isVerticalHinge) {
      final double leftPaneRight = math.min(fullSafe.right, hingeRect.left - margin / 2);
      final double rightPaneLeft = math.max(fullSafe.left, hingeRect.right + margin / 2);
      final Rect leftPane = Rect.fromLTRB(
        fullSafe.left,
        fullSafe.top,
        math.max(fullSafe.left, leftPaneRight),
        fullSafe.bottom,
      );
      final Rect rightPane = Rect.fromLTRB(
        math.min(fullSafe.right, rightPaneLeft),
        fullSafe.top,
        fullSafe.right,
        fullSafe.bottom,
      );

      final bool leftUsable = leftPane.width >= 200;
      final bool rightUsable = rightPane.width >= 200;
      if (!leftUsable && !rightUsable) {
        return leftPane.width >= rightPane.width ? leftPane : rightPane;
      }
      if (!leftUsable) return rightPane;
      if (!rightUsable) return leftPane;

      if (placement == GfOverlayPlacement.leading) return leftPane;
      if (placement == GfOverlayPlacement.trailing) return rightPane;
      if (preferredOrigin != null) {
        return preferredOrigin.dx < hingeRect.center.dx ? leftPane : rightPane;
      }
      return rightPane.width >= leftPane.width ? rightPane : leftPane;
    }

    // Horizontal hinge (Tabletop posture): prefer lower interactive half-pane.
    final double topPaneBottom = math.min(fullSafe.bottom, hingeRect.top - margin / 2);
    final double bottomPaneTop = math.max(fullSafe.top, hingeRect.bottom + margin / 2);
    final Rect topPane = Rect.fromLTRB(
      fullSafe.left,
      fullSafe.top,
      fullSafe.right,
      math.max(fullSafe.top, topPaneBottom),
    );
    final Rect bottomPane = Rect.fromLTRB(
      fullSafe.left,
      math.min(fullSafe.bottom, bottomPaneTop),
      fullSafe.right,
      fullSafe.bottom,
    );

    final bool bottomUsable = bottomPane.height >= 160;
    final bool topUsable = topPane.height >= 160;
    if (preferredOrigin != null) {
      if (preferredOrigin.dy < hingeRect.center.dy && topUsable) {
        return topPane;
      }
      if (preferredOrigin.dy >= hingeRect.center.dy && bottomUsable) {
        return bottomPane;
      }
    }
    if (bottomUsable) return bottomPane;
    if (topUsable) return topPane;
    return bottomPane.height >= topPane.height ? bottomPane : topPane;
  }

  /// Solves the 4-quadrant, hinge-safe rectangle for an anchored popover or
  /// context menu.
  ///
  /// - Centers horizontally on [anchorRect.center.dx] and clamps inside the
  ///   trigger's confined safe pane (never straddling [hingeRect]).
  /// - Prefers placing below [anchorRect]; automatically flips above when the
  ///   lower space is insufficient and upper space is better.
  /// - Clears top-right radial status HUD occlusions on iPhone Duo.
  static GfPopoverPlacement solvePopoverRect({
    required Size viewportSize,
    required Rect anchorRect,
    required Size menuSize,
    EdgeInsets safeArea = EdgeInsets.zero,
    EdgeInsets viewInsets = EdgeInsets.zero,
    Rect? hingeRect,
    List<Rect> occlusionRects = const <Rect>[],
    double radialHudTopRightInset = 0.0,
    double margin = 12.0,
    double anchorGap = 8.0,
  }) {
    final Rect baseSafe = Rect.fromLTRB(
      safeArea.left + margin,
      safeArea.top + margin,
      math.max(safeArea.left + margin + 1, viewportSize.width - safeArea.right - margin),
      math.max(
        safeArea.top + margin + 1,
        viewportSize.height - math.max(safeArea.bottom, viewInsets.bottom) - margin,
      ),
    );

    // Confine to the anchor's side of any active folding hinge.
    Rect safePane = baseSafe;
    if (hingeRect != null && !hingeRect.isEmpty) {
      final bool isVerticalHinge = hingeRect.height >= hingeRect.width;
      if (isVerticalHinge) {
        final Rect leftHalf = Rect.fromLTRB(
          baseSafe.left,
          baseSafe.top,
          math.max(baseSafe.left, math.min(baseSafe.right, hingeRect.left - margin / 2)),
          baseSafe.bottom,
        );
        final Rect rightHalf = Rect.fromLTRB(
          math.min(baseSafe.right, math.max(baseSafe.left, hingeRect.right + margin / 2)),
          baseSafe.top,
          baseSafe.right,
          baseSafe.bottom,
        );
        final bool anchorOnLeft = anchorRect.center.dx < hingeRect.center.dx;
        final Rect preferred = anchorOnLeft ? leftHalf : rightHalf;
        final Rect alternate = anchorOnLeft ? rightHalf : leftHalf;
        if (preferred.width >= menuSize.width || preferred.width >= alternate.width) {
          safePane = preferred;
        } else {
          safePane = alternate;
        }
      } else {
        final Rect topHalf = Rect.fromLTRB(
          baseSafe.left,
          baseSafe.top,
          baseSafe.right,
          math.max(baseSafe.top, math.min(baseSafe.bottom, hingeRect.top - margin / 2)),
        );
        final Rect bottomHalf = Rect.fromLTRB(
          baseSafe.left,
          math.min(baseSafe.bottom, math.max(baseSafe.top, hingeRect.bottom + margin / 2)),
          baseSafe.right,
          baseSafe.bottom,
        );
        final bool anchorOnTop = anchorRect.center.dy < hingeRect.center.dy;
        final Rect preferred = anchorOnTop ? topHalf : bottomHalf;
        final Rect alternate = anchorOnTop ? bottomHalf : topHalf;
        if (preferred.height >= menuSize.height ||
            preferred.height >= alternate.height) {
          safePane = preferred;
        } else {
          safePane = alternate;
        }
      }
    }

    final double width = math.min(menuSize.width, math.max(1.0, safePane.width));
    final double height = math.min(menuSize.height, math.max(1.0, safePane.height));

    // Vertical quadrant selection: prefer below trigger; flip above if needed.
    final double belowTop = anchorRect.bottom + anchorGap;
    final double spaceBelow = safePane.bottom - belowTop;
    final double aboveBottom = anchorRect.top - anchorGap;
    final double spaceAbove = aboveBottom - safePane.top;

    final bool placeAbove = spaceBelow < height && spaceAbove > spaceBelow;
    final double rawTop = placeAbove ? (aboveBottom - height) : belowTop;
    final double clampedTop = rawTop.clamp(
      safePane.top,
      math.max(safePane.top, safePane.bottom - height),
    );

    // Horizontal positioning: center on anchor, clamp inside safePane, and
    // avoid top-right radial HUD when sitting in the top band.
    double effectiveRight = safePane.right;
    if (clampedTop < safeArea.top + 88.0 && radialHudTopRightInset > 0) {
      final double hudLeft = viewportSize.width - radialHudTopRightInset - margin;
      if (hudLeft - safePane.left >= width) {
        effectiveRight = math.min(effectiveRight, hudLeft);
      }
    }
    for (final Rect occ in occlusionRects) {
      if (occ.isEmpty) continue;
      final bool overlapsY =
          clampedTop < occ.bottom + 4 && (clampedTop + height) > occ.top - 4;
      if (!overlapsY) continue;
      if (occ.center.dx > safePane.center.dx && occ.left - margin - safePane.left >= width) {
        effectiveRight = math.min(effectiveRight, occ.left - margin);
      }
    }

    final double rawLeft = anchorRect.center.dx - width / 2;
    final double maxLeft = math.max(safePane.left, effectiveRight - width);
    final double clampedLeft = rawLeft.clamp(safePane.left, maxLeft);

    final Rect rect = Rect.fromLTWH(clampedLeft, clampedTop, width, height);

    // Transform origin aligned back to the trigger center for organic spring
    // growth from the anchor point.
    final double alignX = width <= 0
        ? 0.0
        : (((anchorRect.center.dx - rect.left) / width) * 2 - 1).clamp(-1.0, 1.0);
    final double alignY = placeAbove ? 1.0 : -1.0;

    return GfPopoverPlacement(
      rect: rect,
      transformOrigin: Alignment(alignX, alignY),
      placedAbove: placeAbove,
      safePane: safePane,
    );
  }

  /// Resolves the anchor rect of [anchorContext] in [overlay]'s coordinate
  /// space, falling back to the viewport center when unavailable.
  static Rect resolveAnchorRect({
    required BuildContext anchorContext,
    required RenderBox overlay,
  }) {
    final RenderObject? box = anchorContext.findRenderObject();
    if (box is RenderBox && box.attached && box.hasSize) {
      return box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
    }
    return Rect.fromCenter(
      center: overlay.size.center(Offset.zero),
      width: 0,
      height: 0,
    );
  }

  /// Convenience helper merging [FoldableLayoutMetrics] with optional caller
  /// overrides for overlay routes.
  static FoldableLayoutMetrics metricsFor(BuildContext context) =>
      FoldableLayoutMetrics.of(context);
}
