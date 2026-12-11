import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/gf_theme.dart';
import 'gf_glass_group.dart';
import 'gf_glass_surface.dart';

/// How strongly a glass surface is tinted.
enum GfGlassTone {
  /// The dock, the rail and secondary floating controls: a translucent
  /// raised-surface tint.
  regular,

  /// The floating primary action: brand-tinted Liquid Glass dense enough to
  /// keep its glyph legible on any content while remaining genuinely
  /// translucent (or skipping blur cleanly in Tier C / opaque modes).
  prominent,
}

/// Shared floating-layer glass: the dock, the rail, the compose action and its
/// menu. Place in a bounded box behind controls.
///
/// Delegates to [GfGlassSurface] so all floating chrome shares the unified
/// Liquid Glass optical pipeline, grouped backdrop capture, OLED Fresnel rim,
/// and external shadow geometry.
class GfNavigationSurface extends StatelessWidget {
  const GfNavigationSurface({
    super.key,
    this.borderRadius = const BorderRadius.all(Radius.circular(GfRadius.full)),
    this.tone = GfGlassTone.regular,
    this.clarity,
    this.tier,
    this.backdropKey,
  });

  final BorderRadius borderRadius;
  final GfGlassTone tone;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final BackdropKey? backdropKey;

  /// Whether floating navigation glass is active in [context].
  ///
  /// Honors high contrast, accessible navigation, legacy reduced motion,
  /// ambient `reduceTransparency`, `GfGlassClarity.off`, `GfOpticalTier.tierC`,
  /// and Zero Glass-on-Glass nesting protection.
  static bool usesGlass(BuildContext context) => GfGlassSurface.usesOpticalBlur(
    context,
    respectLegacyReducedMotion: true,
  );

  @override
  Widget build(BuildContext context) {
    final bool isPill =
        borderRadius == const BorderRadius.all(Radius.circular(GfRadius.full));
    return GfGlassSurface(
      variant: tone == GfGlassTone.prominent
          ? GfGlassVariant.tinted
          : GfGlassVariant.regular,
      shape: isPill ? GfGlassShape.capsule : GfGlassShape.superellipse,
      borderRadius: borderRadius,
      clarity: clarity,
      tier: tier,
      backdropKey: backdropKey,
      elevation: true,
      respectLegacyReducedMotion: true,
      child: const SizedBox.expand(),
    );
  }
}

/// Edge-anchored glass for a full-width bar along the bottom of the screen.
///
/// Delegates to [GfGlassSurface] (`variant: GfGlassVariant.bar`).
class GfNavigationBarSurface extends StatelessWidget {
  const GfNavigationBarSurface({
    super.key,
    this.clarity,
    this.tier,
    this.backdropKey,
  });

  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final BackdropKey? backdropKey;

  @override
  Widget build(BuildContext context) {
    return GfGlassSurface(
      variant: GfGlassVariant.bar,
      shape: GfGlassShape.rectangle,
      borderRadius: BorderRadius.zero,
      elevation: false,
      clarity: clarity,
      tier: tier,
      backdropKey: backdropKey,
      respectLegacyReducedMotion: true,
      child: const SizedBox.expand(),
    );
  }
}

/// The single surface [GfBottomNavigation] paints while it changes style:
/// the dock's glass at [barness] 0, the bar's at 1, and one material in
/// between.
///
/// Interpolates tint, rim, sheen, and shadow directly in a single paint pass
/// with zero `canvas.saveLayer` allocations inside the [BackdropFilter] and a
/// fixed blur sigma throughout the morph.
class GfNavigationMorphSurface extends StatelessWidget {
  const GfNavigationMorphSurface({
    super.key,
    required this.barness,
    required this.radius,
    this.clarity,
    this.tier,
    this.backdropKey,
  });

  final double barness;
  final double radius;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final BackdropKey? backdropKey;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfGlassThemeExtension glassTheme = GfTheme.glassOf(context);
    final GfGlassGroupScope? scope = GfGlassGroupScope.maybeOf(context);
    final TargetPlatform platform = Theme.of(context).platform;
    final double hairline = gfHairline(context);
    final double rimStroke = gfPhysicalHairline(context);
    final double t = barness.clamp(0.0, 1.0);
    final BorderRadius borderRadius = BorderRadius.circular(radius);
    final GfGlassClarity effectiveClarity = GfGlassSurface.resolveClarity(
      context,
      clarity: clarity,
    );
    final bool glass = GfGlassSurface.usesOpticalBlur(
      context,
      clarity: effectiveClarity,
      tier: tier,
      respectLegacyReducedMotion: true,
    );

    if (!glass) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Color.lerp(colors.surfaceRaised, colors.canvas, t),
          borderRadius: borderRadius,
          border: Border.all(
            color: Color.lerp(colors.outline, colors.separator, t)!,
            width: hairline,
          ),
        ),
      );
    }

    final Color dockFill = glassTheme.resolveFill(
      GfGlassVariant.regular,
      effectiveClarity,
      platform: platform,
    );
    final Color barFill = glassTheme.resolveFill(
      GfGlassVariant.bar,
      effectiveClarity,
      platform: platform,
    );
    final List<BoxShadow> shadows = <BoxShadow>[
      for (final BoxShadow shadow in glassTheme.ambientShadows)
        shadow.copyWith(
          color: shadow.color.withValues(alpha: shadow.color.a * (1 - t)),
        ),
    ];

    final double sigma = glassTheme.blurSigmaRegular;
    final ui.ImageFilter filter = ui.ImageFilter.compose(
      outer: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      inner: ColorFilter.matrix(glassTheme.saturationMatrix),
    );

    final Widget overlay = CustomPaint(
      painter: _SinglePassMorphGlassPainter(
        colors: colors,
        glassTheme: glassTheme,
        dockFill: dockFill,
        barFill: barFill,
        hairline: hairline,
        rimStroke: rimStroke,
        radius: borderRadius,
        t: t,
      ),
      child: const SizedBox.expand(),
    );

    final bool useGroup = backdropKey == null && scope?.backdropKey != null;
    final Widget backdrop = useGroup
        ? BackdropFilter.grouped(filter: filter, child: overlay)
        : BackdropFilter(
            backdropGroupKey: backdropKey,
            filter: filter,
            child: overlay,
          );

    return CustomPaint(
      painter: GfExternalGlassShadowPainter(
        shadows: shadows,
        shape: GfGlassShape.superellipse,
        radius: borderRadius,
      ),
      child: ClipRSuperellipse(borderRadius: borderRadius, child: backdrop),
    );
  }
}

/// Zero-`saveLayer` morph painter blending dock Liquid Glass into classic bar
/// glass in a single pass.
class _SinglePassMorphGlassPainter extends CustomPainter {
  const _SinglePassMorphGlassPainter({
    required this.colors,
    required this.glassTheme,
    required this.dockFill,
    required this.barFill,
    required this.hairline,
    required this.rimStroke,
    required this.radius,
    required this.t,
  });

  final GfColors colors;
  final GfGlassThemeExtension glassTheme;
  final Color dockFill;
  final Color barFill;
  final double hairline;
  final double rimStroke;
  final BorderRadius radius;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final Rect bounds = Offset.zero & size;
    final RRect pill = radius.toRRect(bounds).scaleRadii();

    // 1. Blended tint fill.
    final Color fill = Color.lerp(dockFill, barFill, t)!;
    canvas.drawRRect(pill, Paint()..color = fill);

    // 2. Top inner sheen fading out as barness -> 1.
    final double dockAmount = 1.0 - t;
    if (dockAmount > 0.01) {
      final Color sheenTop = glassTheme.innerSheen.withValues(
        alpha: glassTheme.innerSheen.a * dockAmount,
      );
      canvas.drawRRect(
        pill,
        Paint()
          ..shader = ui.Gradient.linear(
            bounds.topCenter,
            Offset(bounds.center.dx, bounds.top + bounds.height * 0.44),
            <Color>[sheenTop, sheenTop.withValues(alpha: 0.0)],
          ),
      );

      // Directional 1-physical-px Fresnel rim fading out into bar edge.
      final Color tl = glassTheme.rimTopLeft.withValues(
        alpha: glassTheme.rimTopLeft.a * dockAmount,
      );
      final Color br = glassTheme.rimBottomRight.withValues(
        alpha: glassTheme.rimBottomRight.a * dockAmount,
      );
      canvas.drawRRect(
        pill.deflate(rimStroke / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = rimStroke
          ..shader = ui.Gradient.linear(
            bounds.topLeft,
            bounds.bottomRight,
            <Color>[tl, br],
          ),
      );
    }

    // 3. Top hairline edge fading in as barness -> 1.
    if (t > 0.01) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, hairline),
        Paint()..color = colors.separator.withValues(alpha: colors.separator.a * t),
      );
    }
  }

  @override
  bool shouldRepaint(_SinglePassMorphGlassPainter oldDelegate) =>
      oldDelegate.colors != colors ||
      oldDelegate.glassTheme != glassTheme ||
      oldDelegate.dockFill != dockFill ||
      oldDelegate.barFill != barFill ||
      oldDelegate.hairline != hairline ||
      oldDelegate.rimStroke != rimStroke ||
      oldDelegate.radius != radius ||
      oldDelegate.t != t;
}
