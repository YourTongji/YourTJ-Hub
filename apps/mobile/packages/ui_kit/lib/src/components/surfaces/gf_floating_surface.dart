import 'package:flutter/material.dart';

import '../../theme/gf_theme.dart';
import 'gf_glass_surface.dart';

/// Floating glass surface used by topic floating controls, floor position
/// sliders, floating reply composers, and compact overlays.
///
/// Delegates cleanly to [GfGlassSurface] so outer shadows always paint outside
/// the clip boundary (fixing D-05), grouped backdrop capture is shared inside
/// [GfGlassGroup], and accessibility / Tier C fallbacks are consistently
/// honored.
class GfFloatingSurface extends StatelessWidget {
  const GfFloatingSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.radius,
    this.blur = true,
    this.variant = GfGlassVariant.regular,
    this.clarity,
    this.tier,
    this.backdropKey,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Corner radius; defaults to [GfRadius.lg] (`20`). Callers may pass
  /// `GfRadius.full` (`999`) for pill floating bars.
  final double? radius;

  /// Whether to apply Liquid Glass backdrop blur. Setting `false` forces
  /// [GfOpticalTier.tierC] (zero `BackdropFilter`, solid surface + outer
  /// shadow).
  final bool blur;

  /// Optical glass variant (defaults to [GfGlassVariant.regular]).
  final GfGlassVariant variant;

  /// Optional clarity override.
  final GfGlassClarity? clarity;

  /// Optional optical tier override (ignored when [blur] is `false`).
  final GfOpticalTier? tier;

  /// Optional explicit [BackdropKey].
  final BackdropKey? backdropKey;

  @override
  Widget build(BuildContext context) {
    final double corner = radius ?? GfRadius.lg;
    final bool isPill = corner >= GfRadius.full;

    return GfGlassSurface(
      variant: variant,
      shape: isPill ? GfGlassShape.capsule : GfGlassShape.superellipse,
      borderRadius: BorderRadius.circular(corner),
      padding: padding,
      elevation: true,
      clarity: clarity,
      tier: blur ? tier : GfOpticalTier.tierC,
      backdropKey: backdropKey,
      child: child,
    );
  }
}

/// Drawer surface, mirroring web `.gf-drawer-surface` (components.css):
/// base-100 background with the strong `gf-shadows.drawer` edge shadow
/// (light source on the left, so the shadow falls to the right).
class GfDrawerSurface extends StatelessWidget {
  const GfDrawerSurface({super.key, required this.child, this.width});

  final Widget child;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfShadows shadows = GfTheme.shadowsOf(context);

    return Container(
      width: width,
      decoration: BoxDecoration(
        color: colors.base100,
        boxShadow: shadows.drawer,
      ),
      child: child,
    );
  }
}
