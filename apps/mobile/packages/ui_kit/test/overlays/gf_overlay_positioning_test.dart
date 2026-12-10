import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/components/surfaces/gf_overlay_positioning.dart';

void main() {
  group('GfOverlayAnchorGeometry.solvePopoverRect', () {
    test('flips across all 4 quadrants and never overflows safe viewport', () {
      const Size viewport = Size(390, 844);
      const EdgeInsets safe = EdgeInsets.only(top: 59, bottom: 34);
      const Size menu = Size(220, 180);

      // Top-left trigger -> below trigger, clamped inside left safe margin.
      final GfPopoverPlacement tl = GfOverlayAnchorGeometry.solvePopoverRect(
        viewportSize: viewport,
        safeArea: safe,
        anchorRect: const Rect.fromLTWH(16, 70, 44, 44),
        menuSize: menu,
      );
      expect(tl.placedAbove, isFalse);
      expect(tl.rect.left, greaterThanOrEqualTo(12));
      expect(tl.rect.top, greaterThanOrEqualTo(114));
      expect(tl.rect.right, lessThanOrEqualTo(390 - 12));
      expect(tl.rect.bottom, lessThanOrEqualTo(844 - 34 - 12));

      // Top-right trigger -> below trigger, clamped inside right safe margin.
      final GfPopoverPlacement tr = GfOverlayAnchorGeometry.solvePopoverRect(
        viewportSize: viewport,
        safeArea: safe,
        anchorRect: const Rect.fromLTWH(330, 70, 44, 44),
        menuSize: menu,
      );
      expect(tr.placedAbove, isFalse);
      expect(tr.rect.right, lessThanOrEqualTo(390 - 12));
      expect(tr.transformOrigin.x, greaterThan(0.5));

      // Bottom-left trigger -> flips ABOVE trigger.
      final GfPopoverPlacement bl = GfOverlayAnchorGeometry.solvePopoverRect(
        viewportSize: viewport,
        safeArea: safe,
        anchorRect: const Rect.fromLTWH(20, 740, 44, 44),
        menuSize: menu,
      );
      expect(bl.placedAbove, isTrue);
      expect(bl.rect.bottom, lessThanOrEqualTo(740));
      expect(bl.transformOrigin.y, 1.0);

      // Bottom-right trigger -> flips ABOVE and stays inside right edge.
      final GfPopoverPlacement br = GfOverlayAnchorGeometry.solvePopoverRect(
        viewportSize: viewport,
        safeArea: safe,
        anchorRect: const Rect.fromLTWH(330, 740, 44, 44),
        menuSize: menu,
      );
      expect(br.placedAbove, isTrue);
      expect(br.rect.bottom, lessThanOrEqualTo(740));
      expect(br.rect.right, lessThanOrEqualTo(390 - 12));
    });

    test('never straddles an active vertical Duo/Book hinge', () {
      const Size viewport = Size(951, 669);
      const Rect verticalHinge = Rect.fromLTWH(470, 0, 12, 669);
      const Size menu = Size(240, 200);

      // Anchor near left edge of hinge -> menu stays strictly in left half-pane.
      final GfPopoverPlacement leftSide =
          GfOverlayAnchorGeometry.solvePopoverRect(
            viewportSize: viewport,
            anchorRect: const Rect.fromLTWH(410, 120, 44, 44),
            menuSize: menu,
            hingeRect: verticalHinge,
          );
      expect(leftSide.rect.right, lessThanOrEqualTo(verticalHinge.left));
      expect(leftSide.rect.overlaps(verticalHinge), isFalse);

      // Anchor near right edge of hinge -> menu stays strictly in right half-pane.
      final GfPopoverPlacement rightSide =
          GfOverlayAnchorGeometry.solvePopoverRect(
            viewportSize: viewport,
            anchorRect: const Rect.fromLTWH(500, 120, 44, 44),
            menuSize: menu,
            hingeRect: verticalHinge,
          );
      expect(rightSide.rect.left, greaterThanOrEqualTo(verticalHinge.right));
      expect(rightSide.rect.overlaps(verticalHinge), isFalse);
    });

    test('never straddles an active horizontal Tabletop hinge', () {
      const Size viewport = Size(951, 669);
      const Rect horizontalHinge = Rect.fromLTWH(0, 328, 951, 14);
      const Size menu = Size(240, 180);

      final GfPopoverPlacement upper = GfOverlayAnchorGeometry.solvePopoverRect(
        viewportSize: viewport,
        anchorRect: const Rect.fromLTWH(420, 260, 44, 44),
        menuSize: menu,
        hingeRect: horizontalHinge,
      );
      expect(upper.rect.bottom, lessThanOrEqualTo(horizontalHinge.top));
      expect(upper.rect.overlaps(horizontalHinge), isFalse);

      final GfPopoverPlacement lower = GfOverlayAnchorGeometry.solvePopoverRect(
        viewportSize: viewport,
        anchorRect: const Rect.fromLTWH(420, 360, 44, 44),
        menuSize: menu,
        hingeRect: horizontalHinge,
      );
      expect(lower.rect.top, greaterThanOrEqualTo(horizontalHinge.bottom));
      expect(lower.rect.overlaps(horizontalHinge), isFalse);
    });

    test('clears Duo top-right radial HUD inset and occlusions', () {
      const Size viewport = Size(669, 951);
      const Size menu = Size(220, 160);
      final GfPopoverPlacement placement =
          GfOverlayAnchorGeometry.solvePopoverRect(
            viewportSize: viewport,
            safeArea: const EdgeInsets.only(top: 16),
            anchorRect: const Rect.fromLTWH(480, 24, 44, 44),
            menuSize: menu,
            radialHudTopRightInset: 150,
            occlusionRects: const <Rect>[Rect.fromLTWH(519, 10, 150, 44)],
          );
      expect(placement.rect.right, lessThanOrEqualTo(viewport.width - 150));
    });
  });

  group('GfOverlayAnchorGeometry.solveModalSafeRect', () {
    test('confines modal to one side of vertical hinge per placement/origin', () {
      const Size viewport = Size(951, 669);
      const Rect hinge = Rect.fromLTWH(470, 0, 12, 669);

      final Rect leading = GfOverlayAnchorGeometry.solveModalSafeRect(
        viewportSize: viewport,
        hingeRect: hinge,
        placement: GfOverlayPlacement.leading,
      );
      expect(leading.right, lessThanOrEqualTo(hinge.left));

      final Rect trailing = GfOverlayAnchorGeometry.solveModalSafeRect(
        viewportSize: viewport,
        hingeRect: hinge,
        placement: GfOverlayPlacement.trailing,
      );
      expect(trailing.left, greaterThanOrEqualTo(hinge.right));

      final Rect fromLeftOrigin = GfOverlayAnchorGeometry.solveModalSafeRect(
        viewportSize: viewport,
        hingeRect: hinge,
        preferredOrigin: const Offset(200, 300),
      );
      expect(fromLeftOrigin.right, lessThanOrEqualTo(hinge.left));
    });

    test('confines Tabletop modal to lower interactive pane by default', () {
      const Size viewport = Size(951, 669);
      const Rect hinge = Rect.fromLTWH(0, 328, 951, 14);

      final Rect safe = GfOverlayAnchorGeometry.solveModalSafeRect(
        viewportSize: viewport,
        hingeRect: hinge,
      );
      expect(safe.top, greaterThanOrEqualTo(hinge.bottom));
      expect(safe.overlaps(hinge), isFalse);
    });
  });
}
