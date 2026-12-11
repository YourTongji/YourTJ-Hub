import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../theme/gf_theme.dart';
import 'gf_glass_surface.dart';

/// Interactive refractive active-tab / active-segment lens pill shared by
/// horizontal [GfBottomNavigation] / `GfFloatingTabDock`, vertical
/// `GfSideThumbRail` (iPhone Duo), and `GfGlassSegmentedControl`.
///
/// Renders zero nested `BackdropFilter`s (respects Zero Glass-on-Glass inside
/// its enclosing [GfGlassSurface]) and paints a concentric luminous pill with
/// directional Fresnel bevel highlight, gentle spring morphing, and optional
/// scale highlight when lifted/scrubbed.
class GfGlassLens extends StatefulWidget {
  const GfGlassLens({
    super.key,
    this.axis = Axis.horizontal,
    this.lifted = false,
    this.liftListenable,
    this.stretch = 0.0,
    this.borderRadius,
    this.clarity,
    this.tier,
    this.restingColor,
    this.liftedColor,
    this.magnifyScale = 1.08,
    this.child,
  });

  /// Orientation of the parent rail (horizontal dock/segmented vs vertical
  /// iPhone Duo side thumb rail).
  final Axis axis;

  /// Declarative lifted state used when [liftListenable] is not provided.
  final bool lifted;

  /// Optional high-frequency `0..1` lift notifier for zero-rebuild 120Hz drag
  /// scrubbing.
  final ValueListenable<double>? liftListenable;

  /// Optional velocity stretch ratio (`-0.26..0.26`) along [axis].
  final double stretch;

  /// Optional corner radius override; defaults to a full concentric capsule.
  final BorderRadius? borderRadius;

  /// Optional clarity override.
  final GfGlassClarity? clarity;

  /// Optional optical tier override.
  final GfOpticalTier? tier;

  /// Optional resting fill override (defaults to [GfGlassThemeExtension.lensRestingFill]).
  final Color? restingColor;

  /// Optional lifted specular fill override (defaults to [GfGlassThemeExtension.lensLiftedFill]).
  final Color? liftedColor;

  /// Target magnification scale at `lift == 1.0` when fluid motion is enabled.
  final double magnifyScale;

  /// Optional content carried inside the lens.
  final Widget? child;

  @override
  State<GfGlassLens> createState() => _GfGlassLensState();
}

class _GfGlassLensState extends State<GfGlassLens>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spring;

  @override
  void initState() {
    super.initState();
    _spring = AnimationController.unbounded(
      vsync: this,
      value: widget.lifted ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(GfGlassLens oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.liftListenable == null && oldWidget.lifted != widget.lifted) {
      _animateLift(widget.lifted ? 1.0 : 0.0);
    }
  }

  void _animateLift(double target) {
    if (!GfGlassSurface.usesFluidMotion(context)) {
      _spring.value = target;
      return;
    }
    _spring
        .animateWith(
          SpringSimulation(
            SpringDescription.withDampingRatio(
              mass: 1,
              stiffness: target > 0.5 ? 420 : 280,
              ratio: target > 0.5 ? 0.72 : 0.80,
            ),
            _spring.value,
            target,
            _spring.velocity,
          ),
        )
        .then((_) {
          if (mounted) _spring.value = target;
        });
  }

  @override
  void dispose() {
    _spring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfGlassThemeExtension glassTheme = GfTheme.glassOf(context);
    final GfGlassClarity clarity = GfGlassSurface.resolveClarity(
      context,
      clarity: widget.clarity,
    );
    final bool highContrast = MediaQuery.highContrastOf(context);
    final bool accessibleNav = MediaQuery.accessibleNavigationOf(context);
    final bool solidFallback =
        highContrast ||
        accessibleNav ||
        clarity == GfGlassClarity.off ||
        widget.tier == GfOpticalTier.tierC;
    final bool fluidMotion = GfGlassSurface.usesFluidMotion(context);
    final double rimStroke = highContrast ? 1.5 : gfPhysicalHairline(context);
    final ValueListenable<double> liftSource =
        widget.liftListenable ?? _spring;

    return AnimatedBuilder(
      animation: liftSource,
      builder: (BuildContext context, Widget? child) {
        final double t = liftSource.value.clamp(0.0, 1.0);
        final double scaleBoost = fluidMotion
            ? 1.0 + (widget.magnifyScale - 1.0) * t
            : 1.0;
        final double clampedStretch = fluidMotion
            ? widget.stretch.clamp(-0.26, 0.26).abs()
            : 0.0;
        final double sx = widget.axis == Axis.horizontal
            ? scaleBoost * (1.0 + clampedStretch)
            : scaleBoost * (1.0 - clampedStretch * 0.25);
        final double sy = widget.axis == Axis.vertical
            ? scaleBoost * (1.0 + clampedStretch)
            : scaleBoost * (1.0 - clampedStretch * 0.25);

        Widget painted = CustomPaint(
          painter: _GfGlassLensPainter(
            colors: colors,
            glassTheme: glassTheme,
            lift: t,
            solidFallback: solidFallback,
            highContrast: highContrast,
            rimStroke: rimStroke,
            axis: widget.axis,
            borderRadius: widget.borderRadius,
            restingColor: widget.restingColor ?? glassTheme.lensRestingFill,
            liftedColor: widget.liftedColor ?? glassTheme.lensLiftedFill,
          ),
          child: child,
        );

        if (sx != 1.0 || sy != 1.0) {
          painted = Transform.scale(
            scaleX: sx,
            scaleY: sy,
            transformHitTests: false,
            child: painted,
          );
        }
        return painted;
      },
      child: widget.child,
    );
  }
}

class _GfGlassLensPainter extends CustomPainter {
  const _GfGlassLensPainter({
    required this.colors,
    required this.glassTheme,
    required this.lift,
    required this.solidFallback,
    required this.highContrast,
    required this.rimStroke,
    required this.axis,
    required this.borderRadius,
    required this.restingColor,
    required this.liftedColor,
  });

  final GfColors colors;
  final GfGlassThemeExtension glassTheme;
  final double lift;
  final bool solidFallback;
  final bool highContrast;
  final double rimStroke;
  final Axis axis;
  final BorderRadius? borderRadius;
  final Color restingColor;
  final Color liftedColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final Rect bounds = Offset.zero & size;
    final RRect pill = borderRadius != null
        ? borderRadius!.toRRect(bounds).scaleRadii()
        : RRect.fromRectAndRadius(
            bounds,
            Radius.circular(size.shortestSide / 2),
          );

    if (solidFallback) {
      canvas.drawRRect(pill, Paint()..color = restingColor);
      if (highContrast) {
        canvas.drawRRect(
          pill.deflate(rimStroke / 2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = rimStroke
            ..color = colors.primary,
        );
      }
      return;
    }

    // Base fill transitions smoothly from resting primarySoft to lifted
    // luminous glass tint.
    final Color fill = Color.lerp(restingColor, liftedColor, lift)!;
    canvas.drawRRect(pill, Paint()..color = fill);

    // Subtle specular caustic sheen along the top / leading bevel.
    final Offset sheenStart = axis == Axis.horizontal
        ? bounds.topCenter
        : bounds.centerLeft;
    final Offset sheenEnd = axis == Axis.horizontal
        ? Offset(bounds.center.dx, bounds.top + bounds.height * 0.55)
        : Offset(bounds.left + bounds.width * 0.55, bounds.center.dy);
    final double sheenAlpha =
        glassTheme.innerSheen.a * (0.55 + 0.85 * lift);
    canvas.drawRRect(
      pill,
      Paint()
        ..shader = ui.Gradient.linear(sheenStart, sheenEnd, <Color>[
          Colors.white.withValues(alpha: sheenAlpha.clamp(0.0, 0.55)),
          Colors.white.withValues(alpha: 0.0),
        ]),
    );

    // Directional Fresnel specular bevel rim (intensifies during drag/scrub).
    final double rimAlphaScale = 0.45 + 0.55 * lift;
    final Color topLeft = glassTheme.rimTopLeft.withValues(
      alpha: (glassTheme.rimTopLeft.a * rimAlphaScale).clamp(0.0, 1.0),
    );
    final Color bottomRight = glassTheme.rimBottomRight.withValues(
      alpha: (glassTheme.rimBottomRight.a * rimAlphaScale).clamp(0.0, 1.0),
    );
    canvas.drawRRect(
      pill.deflate(rimStroke / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimStroke
        ..shader = ui.Gradient.linear(
          bounds.topLeft,
          bounds.bottomRight,
          <Color>[topLeft, bottomRight],
        ),
    );
  }

  @override
  bool shouldRepaint(_GfGlassLensPainter oldDelegate) =>
      oldDelegate.colors != colors ||
      oldDelegate.glassTheme != glassTheme ||
      oldDelegate.lift != lift ||
      oldDelegate.solidFallback != solidFallback ||
      oldDelegate.highContrast != highContrast ||
      oldDelegate.rimStroke != rimStroke ||
      oldDelegate.axis != axis ||
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.restingColor != restingColor ||
      oldDelegate.liftedColor != liftedColor;
}
