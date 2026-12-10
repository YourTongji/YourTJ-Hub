import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/gf_theme.dart';
import 'gf_glass_group.dart';
import 'gf_glass_surface.dart';

/// Visual edge transition style for [GfScrollEdgeBlur].
enum GfScrollEdgeStyle {
  /// Smooth alpha-masked progressive blur & fade (feeds, topics, chat, wiki),
  /// eliminating hard opaque navbar borders.
  soft,

  /// Crisp translucent edge with a hairline structural divider (PK timetable
  /// headers and high-density tabular views).
  hard,
}

/// Which viewport edge [GfScrollEdgeBlur] anchors to.
enum GfScrollEdgePosition { top, bottom }

/// Progressive scroll-edge fade/blur overlay mirroring iOS 26/27
/// `UIScrollEdgeEffect`.
///
/// - Never animates blur `sigma`: callers vary [intensity] (`0.0..1.0`) as
///   scroll offset moves past `0`, fading opacity smoothly over a fixed kernel.
/// - In Tier C / Reduce Transparency / High Contrast / `GfGlassClarity.off`,
///   skips `BackdropFilter` entirely and paints a clean solid/gradient fade.
class GfScrollEdgeBlur extends StatelessWidget {
  const GfScrollEdgeBlur({
    super.key,
    this.edge = GfScrollEdgePosition.top,
    this.style = GfScrollEdgeStyle.soft,
    this.extent,
    this.intensity = 1.0,
    this.baseColor,
    this.clarity,
    this.tier,
    this.backdropKey,
    this.child,
  }) : assert(intensity >= 0.0 && intensity <= 1.0);

  final GfScrollEdgePosition edge;
  final GfScrollEdgeStyle style;

  /// Vertical height of the edge band. Defaults to `64` for [GfScrollEdgeStyle.soft]
  /// and `48` for [GfScrollEdgeStyle.hard] when [child] is omitted.
  final double? extent;

  /// Opacity multiplier (`0.0` transparent at scroll top, `1.0` full active).
  final double intensity;

  /// Base canvas tint blended along the edge (defaults to
  /// [GfGlassThemeExtension.scrollEdgeFadeColor]).
  final Color? baseColor;

  /// Optional clarity override.
  final GfGlassClarity? clarity;

  /// Optional optical tier override.
  final GfOpticalTier? tier;

  /// Optional explicit [BackdropKey].
  final BackdropKey? backdropKey;

  /// Optional floating header/footer content rendered above the edge protection.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfGlassThemeExtension glassTheme = GfTheme.glassOf(context);
    final GfGlassGroupScope? scope = GfGlassGroupScope.maybeOf(context);
    final bool highContrast = MediaQuery.highContrastOf(context);
    final GfGlassClarity effectiveClarity = GfGlassSurface.resolveClarity(
      context,
      clarity: clarity,
    );
    final bool usesBlur = GfGlassSurface.usesOpticalBlur(
      context,
      clarity: effectiveClarity,
      tier: tier,
    );
    final Color tint = baseColor ?? glassTheme.scrollEdgeFadeColor;
    final double t = intensity.clamp(0.0, 1.0);
    final double? resolvedHeight = child == null
        ? (extent ?? (style == GfScrollEdgeStyle.soft ? 64.0 : 48.0))
        : extent;

    final Alignment begin = edge == GfScrollEdgePosition.top
        ? Alignment.topCenter
        : Alignment.bottomCenter;
    final Alignment end = edge == GfScrollEdgePosition.top
        ? Alignment.bottomCenter
        : Alignment.topCenter;

    Widget background;
    if (t <= 0.001) {
      background = const SizedBox.shrink();
    } else if (style == GfScrollEdgeStyle.hard) {
      background = _buildHardEdge(
        context: context,
        colors: colors,
        glassTheme: glassTheme,
        scope: scope,
        usesBlur: usesBlur,
        highContrast: highContrast,
        tint: tint,
        t: t,
      );
    } else {
      background = _buildSoftEdge(
        glassTheme: glassTheme,
        scope: scope,
        usesBlur: usesBlur,
        tint: tint,
        t: t,
        begin: begin,
        end: end,
      );
    }

    if (child == null) {
      return IgnorePointer(
        child: SizedBox(
          width: double.infinity,
          height: resolvedHeight,
          child: background,
        ),
      );
    }

    final Widget stack = Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        Positioned.fill(child: IgnorePointer(child: background)),
        child!,
      ],
    );
    if (resolvedHeight != null) {
      return SizedBox(height: resolvedHeight, child: stack);
    }
    return stack;
  }

  Widget _buildSoftEdge({
    required GfGlassThemeExtension glassTheme,
    required GfGlassGroupScope? scope,
    required bool usesBlur,
    required Color tint,
    required double t,
    required Alignment begin,
    required Alignment end,
  }) {
    final Widget fadeGradient = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: begin,
          end: end,
          stops: const <double>[0.0, 0.52, 1.0],
          colors: usesBlur
              ? <Color>[
                  tint.withValues(alpha: 0.90 * t),
                  tint.withValues(alpha: 0.46 * t),
                  tint.withValues(alpha: 0.0),
                ]
              : <Color>[
                  tint.withValues(alpha: 1.0 * t),
                  tint.withValues(alpha: 0.86 * t),
                  tint.withValues(alpha: 0.0),
                ],
        ),
      ),
    );

    if (!usesBlur) {
      return fadeGradient;
    }

    // Fixed sigma (never animated!) masked with a smooth alpha ShaderMask so
    // the edge dissolves naturally without a visible rectangular blur seam.
    final double sigma = glassTheme.blurSigmaClear;
    final ui.ImageFilter filter = ui.ImageFilter.blur(
      sigmaX: sigma,
      sigmaY: sigma,
    );
    final bool useGroup = backdropKey == null && scope?.backdropKey != null;
    final Widget blurLayer = ClipRect(
      child: useGroup
          ? BackdropFilter.grouped(filter: filter, child: fadeGradient)
          : BackdropFilter(
              backdropGroupKey: backdropKey,
              filter: filter,
              child: fadeGradient,
            ),
    );

    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) => LinearGradient(
        begin: begin,
        end: end,
        stops: const <double>[0.0, 0.65, 1.0],
        colors: const <Color>[
          Colors.white,
          Color(0xD9FFFFFF),
          Colors.transparent,
        ],
      ).createShader(bounds),
      child: blurLayer,
    );
  }

  Widget _buildHardEdge({
    required BuildContext context,
    required GfColors colors,
    required GfGlassThemeExtension glassTheme,
    required GfGlassGroupScope? scope,
    required bool usesBlur,
    required bool highContrast,
    required Color tint,
    required double t,
  }) {
    final BorderSide divider = BorderSide(
      color: (highContrast ? colors.outline : colors.separator).withValues(
        alpha: ((highContrast ? colors.outline.a : colors.separator.a) * t)
            .clamp(0.0, 1.0),
      ),
      width: highContrast ? 1.5 : gfHairline(context),
    );
    final Border border = edge == GfScrollEdgePosition.top
        ? Border(bottom: divider)
        : Border(top: divider);

    final Widget fillBox = DecoratedBox(
      decoration: BoxDecoration(
        color: tint.withValues(alpha: (usesBlur ? 0.88 : 1.0) * t),
        border: border,
      ),
    );

    if (!usesBlur) {
      return fillBox;
    }

    final double sigma = glassTheme.blurSigmaBar;
    final ui.ImageFilter filter = ui.ImageFilter.blur(
      sigmaX: sigma,
      sigmaY: sigma,
    );
    final bool useGroup = backdropKey == null && scope?.backdropKey != null;
    return ClipRect(
      child: useGroup
          ? BackdropFilter.grouped(filter: filter, child: fillBox)
          : BackdropFilter(
              backdropGroupKey: backdropKey,
              filter: filter,
              child: fillBox,
            ),
    );
  }
}
