import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../layout/foldable_layout_metrics.dart';
import '../../theme/gf_theme.dart';
import '../gf_motion.dart';
import 'gf_glass_group.dart';
import 'gf_glass_surface.dart';
import 'gf_overlay_positioning.dart';

/// Bounded Liquid Glass modal content. [showGfModal] owns the single native
/// dialog route, hinge avoidance, keyboard avoidance, and focus restoration.
class GfModal extends StatelessWidget {
  const GfModal({
    super.key,
    required this.child,
    this.width,
    this.padding = const EdgeInsets.all(GfSpace.xxl),
    this.clarity,
    this.tier,
  });

  final Widget child;
  final double? width;
  final EdgeInsetsGeometry padding;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;

  @override
  Widget build(BuildContext context) {
    return GfGlassGroup(
      isolated: true,
      clarity: clarity,
      tier: tier,
      child: GfGlassSurface.regular(
        shape: GfGlassShape.superellipse,
        borderRadius: const BorderRadius.all(Radius.circular(GfRadius.xl)),
        useSheetBlur: true,
        elevation: true,
        clarity: clarity,
        tier: tier,
        child: Material(
          type: MaterialType.transparency,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width ?? 560),
            child: SingleChildScrollView(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Shows a Liquid Glass modal above shell navigation with hinge, safe-area,
/// and IME insets.
Future<T?> showGfModal<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  GfOverlayPlacement placement = GfOverlayPlacement.auto,
  Offset? anchorOrigin,
  GfGlassClarity? clarity,
  GfOpticalTier? tier,
}) {
  final GfColors callerColors = GfTheme.colorsOf(context);
  return showDialog<T>(
    context: context,
    animationStyle: GfMotion.dialogStyle(context),
    useRootNavigator: true,
    builder: (BuildContext dialogContext) {
      final MediaQueryData media = MediaQuery.of(dialogContext);
      final FoldableLayoutMetrics metrics = FoldableLayoutMetrics.of(
        dialogContext,
      );
      final Rect safeRect = GfOverlayAnchorGeometry.solveModalSafeRect(
        viewportSize: media.size,
        safeArea: media.viewPadding,
        hingeRect: metrics.hingeRect,
        placement: placement,
        preferredOrigin: anchorOrigin,
        margin: GfSpace.xxl,
      );
      final EdgeInsets insetPadding = EdgeInsets.fromLTRB(
        math.max(GfSpace.xxl, safeRect.left),
        math.max(GfSpace.xxl, safeRect.top),
        math.max(GfSpace.xxl, media.size.width - safeRect.right),
        math.max(GfSpace.xxl, media.size.height - safeRect.bottom),
      );

      return Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: insetPadding,
        child: GfModal(
          width: math.min(560.0, safeRect.width),
          clarity: clarity,
          tier: tier,
          child: Builder(builder: builder),
        ),
      );
    },
    barrierDismissible: barrierDismissible,
    barrierColor: GfOverlayAnchorGeometry.barrierScrim(callerColors),
  );
}
