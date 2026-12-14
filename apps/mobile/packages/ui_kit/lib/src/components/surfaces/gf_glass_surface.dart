import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../theme/gf_theme.dart';
import 'gf_glass_group.dart';
import 'gf_glass_shader_cache.dart';

/// Geometric contour used by [GfGlassSurface].
enum GfGlassShape {
  /// Full pill / stadium contour (`Radius.circular(GfRadius.full)`).
  capsule,

  /// Circular orb (`ClipOval`).
  circle,

  /// Continuous-curvature superellipse (`ClipRSuperellipse`).
  superellipse,

  /// Full-bleed rectangular bar (`ClipRect`).
  rectangle,
}

/// Canonical unified Liquid Glass surface primitive for YourTJ Hub.
///
/// Replaces the 5 legacy fragmented `BackdropFilter` implementations with one
/// optical pipeline honoring:
/// - **Variants**: [GfGlassVariant.regular] (default), [GfGlassVariant.clear]
///   (media HUDs with protective contrast scrim), [GfGlassVariant.tinted]
///   (brand primary CTA), and [GfGlassVariant.bar] (edge-anchored bar).
/// - **Clarity**: [GfGlassClarity.clear] / `balanced` / `frosted` / `off`
///   (reads ambient [GfGlassGroupScope] or [GfGlassThemeExtension.defaultClarity]).
/// - **3-Tier Capability Ladder**:
///   - [GfOpticalTier.tierA]: Impeller GLSL bevel refraction + grouped backdrop.
///   - [GfOpticalTier.tierB]: Grouped fixed-sigma blur + saturation + 1-physical-px
///     directional Fresnel specular rim.
///   - [GfOpticalTier.tierC]: Zero `BackdropFilter`, high-contrast opaque/scrim
///     surface for Accessibility, Low-Power, HarmonyOS/Skia, or `off`.
/// - **External Shadow Discipline**: Outer ambient shadow is always painted
///   **outside** the clip boundary (difference-clipped so translucent glass
///   never shows shadow bleeding through its interior).
/// - **Zero Glass-on-Glass**: Nested [GfGlassSurface] widgets inside another
///   active glass surface automatically suppress redundant `BackdropFilter`s.
class GfGlassSurface extends StatefulWidget {
  const GfGlassSurface({
    super.key,
    required this.child,
    this.variant,
    this.shape,
    this.borderRadius,
    this.clarity,
    this.tier,
    this.backdropKey,
    this.padding = EdgeInsets.zero,
    this.elevation,
    this.refractionScale = 1.0,
    this.useSheetBlur = false,
    this.size,
    this.blurSigma,
    this.respectLegacyReducedMotion = false,
  }) : assert(size == null || (size > 0 && size < double.infinity)),
       assert(
         blurSigma == null || (blurSigma >= 0 && blurSigma < double.infinity),
       );

  /// Standard floating navigation / chrome / menu / sheet glass surface.
  const GfGlassSurface.regular({
    super.key,
    required this.child,
    this.shape = GfGlassShape.superellipse,
    this.borderRadius = const BorderRadius.all(Radius.circular(GfRadius.lg)),
    this.clarity,
    this.tier,
    this.backdropKey,
    this.padding = EdgeInsets.zero,
    this.elevation = true,
    this.refractionScale = 1.0,
    this.useSheetBlur = false,
  }) : variant = GfGlassVariant.regular,
       size = null,
       blurSigma = null,
       respectLegacyReducedMotion = false;

  /// Clear media-overlay circular glass orb with integrated protective scrim.
  const GfGlassSurface.clear({
    super.key,
    required this.child,
    this.size = 44,
    this.blurSigma,
    this.clarity,
    this.tier,
    this.backdropKey,
    this.padding = EdgeInsets.zero,
    this.elevation = false,
    this.refractionScale = 1.0,
  }) : variant = GfGlassVariant.clear,
       shape = GfGlassShape.circle,
       borderRadius = null,
       useSheetBlur = false,
       respectLegacyReducedMotion = false;

  /// Brand-tinted primary CTA glass pill/orb.
  const GfGlassSurface.tinted({
    super.key,
    required this.child,
    this.shape = GfGlassShape.capsule,
    this.borderRadius,
    this.clarity,
    this.tier,
    this.backdropKey,
    this.padding = EdgeInsets.zero,
    this.elevation = true,
    this.refractionScale = 1.0,
    this.size,
  }) : variant = GfGlassVariant.tinted,
       blurSigma = null,
       useSheetBlur = false,
       respectLegacyReducedMotion = false;

  /// Full-width edge-anchored translucent bar surface.
  const GfGlassSurface.bar({
    super.key,
    required this.child,
    this.clarity,
    this.tier,
    this.backdropKey,
    this.padding = EdgeInsets.zero,
  }) : variant = GfGlassVariant.bar,
       shape = GfGlassShape.rectangle,
       borderRadius = BorderRadius.zero,
       elevation = false,
       refractionScale = 0.0,
       useSheetBlur = false,
       size = null,
       blurSigma = null,
       respectLegacyReducedMotion = false;

  final Widget child;

  /// Optical variant. When omitted alongside legacy [size] or [blurSigma]
  /// (with no explicit [shape]/[borderRadius]), defaults to [GfGlassVariant.clear]
  /// circular orb for backward compatibility with existing cover-button callers;
  /// otherwise defaults to [GfGlassVariant.regular].
  final GfGlassVariant? variant;

  /// Geometric contour (`capsule`, `circle`, `superellipse`, or `rectangle`).
  final GfGlassShape? shape;

  /// Custom corner radius when [shape] is [GfGlassShape.superellipse] or
  /// [GfGlassShape.capsule].
  final BorderRadius? borderRadius;

  /// Explicit clarity override (`null` inherits from [GfGlassGroupScope] / theme).
  final GfGlassClarity? clarity;

  /// Explicit hardware tier override (`null` inherits from [GfGlassGroupScope] / theme).
  final GfOpticalTier? tier;

  /// Optional explicit [BackdropKey]; when omitted inside a [GfGlassGroup],
  /// automatically shares the group's hoisted backdrop capture.
  final BackdropKey? backdropKey;

  /// Inner padding applied around [child].
  final EdgeInsetsGeometry padding;

  /// Whether to paint outer ambient elevation outside the clip boundary.
  final bool? elevation;

  /// Multiplier for bevel refraction intensity (`0.0` disables refraction).
  final double refractionScale;

  /// Uses sheet-level fixed blur sigma (`22/24`) instead of regular (`18/20`).
  final bool useSheetBlur;

  /// Optional fixed square dimension (minimum 44dp touch target).
  final double? size;

  /// Optional fixed blur sigma override (never animate per frame).
  final double? blurSigma;

  /// When `true`, also degrades to Tier C under `MediaQuery.disableAnimations`
  /// to preserve legacy `GfNavigationSurface.usesGlass` contract.
  final bool respectLegacyReducedMotion;

  /// Resolves the active [GfGlassClarity] for [context].
  static GfGlassClarity resolveClarity(
    BuildContext context, {
    GfGlassClarity? clarity,
  }) {
    return clarity ??
        GfGlassGroupScope.maybeOf(context)?.clarity ??
        GfTheme.glassOf(context).defaultClarity;
  }

  /// Resolves the effective [GfOpticalTier] for [context], honoring
  /// accessibility (`highContrast`, `accessibleNavigation`, `reduceTransparency`),
  /// [clarity], and Zero Glass-on-Glass nesting protection.
  static GfOpticalTier resolveTier(
    BuildContext context, {
    GfGlassClarity? clarity,
    GfOpticalTier? tier,
    bool respectLegacyReducedMotion = false,
  }) {
    final GfGlassGroupScope? scope = GfGlassGroupScope.maybeOf(context);
    if (scope?.insideGlassSurface == true) {
      return GfOpticalTier.tierC;
    }
    final bool highContrast = MediaQuery.highContrastOf(context);
    final bool accessibleNav = MediaQuery.accessibleNavigationOf(context);
    final bool reduceTransparency = scope?.reduceTransparency == true;
    final bool legacyReducedMotion =
        respectLegacyReducedMotion && MediaQuery.disableAnimationsOf(context);
    if (highContrast ||
        accessibleNav ||
        reduceTransparency ||
        legacyReducedMotion) {
      return GfOpticalTier.tierC;
    }

    final GfGlassThemeExtension glassTheme = GfTheme.glassOf(context);
    final GfGlassClarity effectiveClarity = resolveClarity(
      context,
      clarity: clarity,
    );
    final GfOpticalTier requested =
        tier ?? scope?.tier ?? glassTheme.defaultTier;
    return glassTheme.resolveEffectiveTier(
      requested,
      effectiveClarity,
      reduceTransparency: reduceTransparency,
      highContrast: highContrast,
    );
  }

  /// Whether optical backdrop blur is active in [context].
  ///
  /// Orthogonal to [usesFluidMotion]: system Reduce Motion keeps static glass
  /// alive unless [respectLegacyReducedMotion] is explicitly requested.
  static bool usesOpticalBlur(
    BuildContext context, {
    GfGlassClarity? clarity,
    GfOpticalTier? tier,
    bool respectLegacyReducedMotion = false,
  }) {
    return resolveTier(
          context,
          clarity: clarity,
          tier: tier,
          respectLegacyReducedMotion: respectLegacyReducedMotion,
        ) !=
        GfOpticalTier.tierC;
  }

  /// Whether fluid spring/overshoot motion is active in [context].
  static bool usesFluidMotion(BuildContext context) {
    final bool? scopeOverride =
        GfGlassGroupScope.maybeOf(context)?.usesFluidMotion;
    if (scopeOverride == false) return false;
    return !MediaQuery.disableAnimationsOf(context);
  }

  @override
  State<GfGlassSurface> createState() => _GfGlassSurfaceState();
}

class _GfGlassSurfaceState extends State<GfGlassSurface> {
  final GfOpticalFilterCache<ui.FragmentShader> _filterCache =
      GfOpticalFilterCache<ui.FragmentShader>(
        disposeShader: (ui.FragmentShader shader) => shader.dispose(),
      );
  bool _listeningToCache = false;

  void _onShaderReady() {
    if (mounted) setState(() {});
  }

  void _syncShaderSubscription(bool wantsTierA) {
    if (wantsTierA && !GfGlassShaderCache.isReady) {
      GfGlassShaderCache.ensurePreloading();
      if (!_listeningToCache) {
        GfGlassShaderCache.readyListenable.addListener(_onShaderReady);
        _listeningToCache = true;
      }
    } else if (_listeningToCache) {
      GfGlassShaderCache.readyListenable.removeListener(_onShaderReady);
      _listeningToCache = false;
    }
  }

  @override
  void dispose() {
    if (_listeningToCache) {
      GfGlassShaderCache.readyListenable.removeListener(_onShaderReady);
      _listeningToCache = false;
    }
    _filterCache.dispose();
    super.dispose();
  }

  bool get _isLegacyCoverOrb =>
      widget.variant == null &&
      widget.shape == null &&
      widget.borderRadius == null &&
      (widget.size != null || widget.blurSigma != null);

  GfGlassVariant get _effectiveVariant {
    if (widget.variant != null) return widget.variant!;
    return _isLegacyCoverOrb ? GfGlassVariant.clear : GfGlassVariant.regular;
  }

  GfGlassShape get _effectiveShape {
    if (widget.shape != null) return widget.shape!;
    if (_isLegacyCoverOrb) return GfGlassShape.circle;
    if (_effectiveVariant == GfGlassVariant.bar) return GfGlassShape.rectangle;
    if (widget.borderRadius != null) return GfGlassShape.superellipse;
    return GfGlassShape.capsule;
  }

  BorderRadius get _resolvedRadius {
    switch (_effectiveShape) {
      case GfGlassShape.rectangle:
        return BorderRadius.zero;
      case GfGlassShape.circle:
        return const BorderRadius.all(Radius.circular(GfRadius.full));
      case GfGlassShape.capsule:
        return widget.borderRadius ??
            const BorderRadius.all(Radius.circular(GfRadius.full));
      case GfGlassShape.superellipse:
        return widget.borderRadius ??
            const BorderRadius.all(Radius.circular(GfRadius.lg));
    }
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfGlassThemeExtension glassTheme = GfTheme.glassOf(context);
    final GfGlassGroupScope? scope = GfGlassGroupScope.maybeOf(context);
    final TargetPlatform platform = Theme.of(context).platform;
    final bool highContrast = MediaQuery.highContrastOf(context);
    final double dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;

    final GfGlassVariant variant = _effectiveVariant;
    final GfGlassShape shape = _effectiveShape;
    final BorderRadius radius = _resolvedRadius;
    final GfGlassClarity clarity = GfGlassSurface.resolveClarity(
      context,
      clarity: widget.clarity,
    );
    final GfOpticalTier effectiveTier = GfGlassSurface.resolveTier(
      context,
      clarity: clarity,
      tier: widget.tier,
      respectLegacyReducedMotion: widget.respectLegacyReducedMotion,
    );

    final bool wantsElevation =
        widget.elevation ??
        (variant != GfGlassVariant.bar && variant != GfGlassVariant.clear);

    final Color fill = glassTheme.resolveFill(
      variant,
      clarity,
      platform: platform,
      highContrast: highContrast,
      forceOpaque: effectiveTier == GfOpticalTier.tierC,
    );

    // Never allocate a BackdropFilter if Tier C or fill is completely opaque
    // (guarantees D-02 zero wasted GPU readback!).
    final double fixedSigma =
        widget.blurSigma ??
        glassTheme.blurSigmaFor(variant, sheet: widget.useSheetBlur);
    final bool runBackdropBlur =
        effectiveTier != GfOpticalTier.tierC &&
        fill.a < 0.999 &&
        fixedSigma > 0;

    final bool wantsTierA =
        runBackdropBlur &&
        effectiveTier == GfOpticalTier.tierA &&
        variant != GfGlassVariant.bar &&
        widget.refractionScale > 0 &&
        glassTheme.refractionMultiplier(clarity) > 0;
    _syncShaderSubscription(wantsTierA);

    final double rimStroke = highContrast ? 1.5 : gfPhysicalHairline(context);
    final double dividerStroke = gfHairline(context);

    Widget content = widget.padding == EdgeInsets.zero
        ? widget.child
        : Padding(padding: widget.padding, child: widget.child);
    if (variant == GfGlassVariant.clear) {
      content = IconTheme.merge(
        data: const IconThemeData(color: Colors.white),
        child: content,
      );
    }
    content = GfGlassSurfaceNestingGuard(child: content);

    // Build interior surface decoration & rim.
    Widget surface;
    if (!runBackdropBlur) {
      _filterCache.clear();
      surface = _buildSolidSurface(
        colors: colors,
        glassTheme: glassTheme,
        variant: variant,
        shape: shape,
        radius: radius,
        fill: fill,
        highContrast: highContrast,
        rimStroke: rimStroke,
        dividerStroke: dividerStroke,
        child: content,
      );
    } else {
      final ui.ImageFilter filter = _buildOpticalFilter(
        glassTheme: glassTheme,
        variant: variant,
        clarity: clarity,
        radius: radius,
        fill: fill,
        sigma: fixedSigma,
        dpr: dpr,
        useShader: wantsTierA && GfGlassShaderCache.canUseShader,
      );
      final bool shaderComposited =
          wantsTierA &&
          GfGlassShaderCache.canUseShader &&
          _filterCache.hasActiveShader;

      final Widget overlayBody = _buildGlassOverlay(
        colors: colors,
        glassTheme: glassTheme,
        variant: variant,
        shape: shape,
        radius: radius,
        fill: fill,
        rimStroke: rimStroke,
        dividerStroke: dividerStroke,
        shaderComposited: shaderComposited,
        child: content,
      );

      final BackdropKey? explicitKey = widget.backdropKey;
      final bool useGroupKey = explicitKey == null && scope?.backdropKey != null;
      final Widget backdrop = useGroupKey
          ? BackdropFilter.grouped(filter: filter, child: overlayBody)
          : BackdropFilter(
              backdropGroupKey: explicitKey,
              filter: filter,
              child: overlayBody,
            );

      surface = _clipShape(shape: shape, radius: radius, child: backdrop);
    }

    // Paint external ambient shadows strictly OUTSIDE the clip boundary so
    // shadows are never clipped (D-05) and never bleed into translucent glass.
    if (wantsElevation && variant != GfGlassVariant.bar) {
      final List<BoxShadow> shadows = glassTheme.ambientShadows;
      if (shadows.isNotEmpty) {
        surface = CustomPaint(
          painter: GfExternalGlassShadowPainter(
            shadows: shadows,
            shape: shape,
            radius: radius,
          ),
          child: surface,
        );
      }
    }

    if (widget.size != null || _isLegacyCoverOrb) {
      final double dim = math.max(44.0, widget.size ?? 44.0);
      surface = SizedBox.square(dimension: dim, child: surface);
    }

    return surface;
  }

  ui.ImageFilter _buildOpticalFilter({
    required GfGlassThemeExtension glassTheme,
    required GfGlassVariant variant,
    required GfGlassClarity clarity,
    required BorderRadius radius,
    required Color fill,
    required double sigma,
    required double dpr,
    required bool useShader,
  }) {
    final GfOpticalFilterConfig config = GfOpticalFilterConfig(
      program: useShader ? GfGlassShaderCache.program : null,
      useShader: useShader,
      variant: variant,
      clarity: clarity,
      sigma: sigma,
      cornerRadiusDp: radius.topLeft.x,
      bevelWidthDp: glassTheme.bevelWidth,
      dpr: dpr,
      refractionScale: widget.refractionScale,
      refractionIor: glassTheme.refractionIor,
      chromaticDispersion: glassTheme.chromaticDispersion,
      fill: fill,
      rimTopLeftAlpha: glassTheme.rimTopLeft.a,
      rimBottomRightAlpha: glassTheme.rimBottomRight.a,
      innerSheenAlpha: glassTheme.innerSheen.a,
      isDark: glassTheme.isDark,
      saturationMatrix: glassTheme.saturationMatrix,
    );
    return _filterCache.resolve(
      config: config,
      buildBlurFilter: () {
        // Transparent samples beyond the screen let sharp content show through
        // the composed blur near an edge. Reflect the backdrop instead.
        final blur = ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: ui.TileMode.mirror,
        );
        if (variant == GfGlassVariant.clear) return blur;
        return ui.ImageFilter.compose(
          outer: blur,
          inner: ColorFilter.matrix(glassTheme.saturationMatrix),
        );
      },
      createShader: () => GfGlassShaderCache.createForTheme(
        glassTheme: glassTheme,
        clarity: clarity,
        // A group may reuse its backdrop across buttons with different tints.
        // Leave the primary color to the foreground painter, even on Impeller.
        tintColor: variant == GfGlassVariant.tinted ? Colors.transparent : fill,
        cornerRadiusDp: radius.topLeft.x,
        devicePixelRatio: dpr,
        refractionScale: widget.refractionScale,
      ),
      composeShaderFilter: (ui.FragmentShader shader, ui.ImageFilter blur) =>
          ui.ImageFilter.compose(
            outer: ui.ImageFilter.shader(shader),
            inner: blur,
          ),
    );
  }

  Widget _buildGlassOverlay({
    required GfColors colors,
    required GfGlassThemeExtension glassTheme,
    required GfGlassVariant variant,
    required GfGlassShape shape,
    required BorderRadius radius,
    required Color fill,
    required double rimStroke,
    required double dividerStroke,
    required bool shaderComposited,
    required Widget child,
  }) {
    // Clear circular orbs keep a BoxDecoration(shape: circle) so callers &
    // contrast checks observe the protective scrim & crisp rim directly.
    if (variant == GfGlassVariant.clear && shape == GfGlassShape.circle) {
      return DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: shaderComposited ? Colors.transparent : fill,
          border: Border.all(
            color: const Color(0x42FFFFFF),
            width: math.max(rimStroke, 0.5),
          ),
        ),
        child: child,
      );
    }

    return CustomPaint(
      painter: GfGlassRimPainter(
        glassTheme: glassTheme,
        colors: colors,
        variant: variant,
        shape: shape,
        radius: radius,
        fill: fill,
        rimStroke: rimStroke,
        dividerStroke: dividerStroke,
        paintFillAndRim: !shaderComposited,
      ),
      child: child,
    );
  }

  Widget _buildSolidSurface({
    required GfColors colors,
    required GfGlassThemeExtension glassTheme,
    required GfGlassVariant variant,
    required GfGlassShape shape,
    required BorderRadius radius,
    required Color fill,
    required bool highContrast,
    required double rimStroke,
    required double dividerStroke,
    required Widget child,
  }) {
    if (variant == GfGlassVariant.bar) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          border: Border(
            top: BorderSide(
              color: highContrast ? colors.outline : colors.separator,
              width: highContrast ? 1.5 : dividerStroke,
            ),
          ),
        ),
        child: child,
      );
    }

    if (shape == GfGlassShape.circle) {
      return ClipOval(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: fill,
            border: variant == GfGlassVariant.tinted && !highContrast
                ? null
                : Border.all(
                    color: variant == GfGlassVariant.clear
                        ? const Color(0x66FFFFFF)
                        : (highContrast ? colors.outline : colors.separator),
                    width: highContrast ? 1.5 : rimStroke,
                  ),
          ),
          child: child,
        ),
      );
    }

    final Border? border = variant == GfGlassVariant.tinted && !highContrast
        ? null
        : Border.all(
            color: highContrast ? colors.outline : colors.separator,
            width: highContrast ? 1.5 : math.max(rimStroke, dividerStroke),
          );

    return _clipShape(
      shape: shape,
      radius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: radius,
          border: border,
        ),
        child: child,
      ),
    );
  }

  Widget _clipShape({
    required GfGlassShape shape,
    required BorderRadius radius,
    required Widget child,
  }) {
    switch (shape) {
      case GfGlassShape.circle:
        return ClipOval(child: child);
      case GfGlassShape.rectangle:
        return ClipRect(child: child);
      case GfGlassShape.capsule:
      case GfGlassShape.superellipse:
        return ClipRSuperellipse(borderRadius: radius, child: child);
    }
  }
}

/// Value key describing every optical parameter that determines a cached
/// [ui.ImageFilter] and [ui.FragmentShader] in [GfOpticalFilterCache].
@immutable
@visibleForTesting
class GfOpticalFilterConfig {
  const GfOpticalFilterConfig({
    required this.program,
    required this.useShader,
    required this.variant,
    required this.clarity,
    required this.sigma,
    required this.cornerRadiusDp,
    required this.bevelWidthDp,
    required this.dpr,
    required this.refractionScale,
    required this.refractionIor,
    required this.chromaticDispersion,
    required this.fill,
    required this.rimTopLeftAlpha,
    required this.rimBottomRightAlpha,
    required this.innerSheenAlpha,
    required this.isDark,
    required this.saturationMatrix,
  });

  final ui.FragmentProgram? program;
  final bool useShader;
  final GfGlassVariant variant;
  final GfGlassClarity clarity;
  final double sigma;
  final double cornerRadiusDp;
  final double bevelWidthDp;
  final double dpr;
  final double refractionScale;
  final double refractionIor;
  final double chromaticDispersion;
  final Color fill;
  final double rimTopLeftAlpha;
  final double rimBottomRightAlpha;
  final double innerSheenAlpha;
  final bool isDark;
  final List<double> saturationMatrix;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GfOpticalFilterConfig &&
        identical(other.program, program) &&
        other.useShader == useShader &&
        other.variant == variant &&
        other.clarity == clarity &&
        other.sigma == sigma &&
        other.cornerRadiusDp == cornerRadiusDp &&
        other.bevelWidthDp == bevelWidthDp &&
        other.dpr == dpr &&
        other.refractionScale == refractionScale &&
        other.refractionIor == refractionIor &&
        other.chromaticDispersion == chromaticDispersion &&
        other.fill == fill &&
        other.rimTopLeftAlpha == rimTopLeftAlpha &&
        other.rimBottomRightAlpha == rimBottomRightAlpha &&
        other.innerSheenAlpha == innerSheenAlpha &&
        other.isDark == isDark &&
        listEquals(other.saturationMatrix, saturationMatrix);
  }

  @override
  int get hashCode => Object.hash(
    program,
    useShader,
    variant,
    clarity,
    sigma,
    cornerRadiusDp,
    bevelWidthDp,
    dpr,
    refractionScale,
    refractionIor,
    chromaticDispersion,
    fill,
    rimTopLeftAlpha,
    rimBottomRightAlpha,
    innerSheenAlpha,
    isDark,
    Object.hashAll(saturationMatrix),
  );
}

/// Caches the active [ui.ImageFilter] and shader handle across rebuilds with
/// identical uniforms, and defers disposing replaced shader handles until
/// post-frame so `RenderBackdropFilter` never compares or paints against an
/// already-disposed native shader.
@visibleForTesting
class GfOpticalFilterCache<S extends Object> {
  GfOpticalFilterCache({
    required this.disposeShader,
    this.schedulePostFrame,
  });

  final void Function(S shader) disposeShader;
  final void Function(VoidCallback callback)? schedulePostFrame;

  S? _activeShader;
  ui.ImageFilter? _cachedFilter;
  GfOpticalFilterConfig? _cachedConfig;
  final List<S> _retiredShaders = <S>[];
  bool _retirementScheduled = false;

  bool get hasActiveShader => _activeShader != null;

  @visibleForTesting
  int get pendingRetirementCount => _retiredShaders.length;

  ui.ImageFilter resolve({
    required GfOpticalFilterConfig config,
    required ui.ImageFilter Function() buildBlurFilter,
    required S? Function() createShader,
    required ui.ImageFilter Function(
      S shader,
      ui.ImageFilter blurFilter,
    )
    composeShaderFilter,
  }) {
    final ui.ImageFilter? cached = _cachedFilter;
    if (cached != null && _cachedConfig == config) {
      return cached;
    }

    final ui.ImageFilter blurFilter = buildBlurFilter();
    if (!config.useShader) {
      _retireActiveShader();
      _cachedFilter = blurFilter;
      _cachedConfig = config;
      return blurFilter;
    }

    final S? nextShader = createShader();
    _retireActiveShader();
    if (nextShader == null) {
      _cachedFilter = blurFilter;
      _cachedConfig = config;
      return blurFilter;
    }

    final ui.ImageFilter composed = composeShaderFilter(nextShader, blurFilter);
    _activeShader = nextShader;
    _cachedFilter = composed;
    _cachedConfig = config;
    return composed;
  }

  /// Drops the cached filter during build (e.g. switching to Tier C) while
  /// deferring native shader disposal until after the frame completes.
  void clear() {
    _cachedFilter = null;
    _cachedConfig = null;
    _retireActiveShader();
  }

  void _retireActiveShader() {
    final S? previous = _activeShader;
    if (previous == null) return;
    _activeShader = null;
    _retiredShaders.add(previous);
    if (_retirementScheduled) return;
    _retirementScheduled = true;
    final void Function(VoidCallback callback)? customScheduler =
        schedulePostFrame;
    if (customScheduler != null) {
      customScheduler(_flushRetiredShaders);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _flushRetiredShaders();
      });
    }
  }

  void _flushRetiredShaders() {
    _retirementScheduled = false;
    if (_retiredShaders.isEmpty) return;
    final List<S> toDispose = List<S>.of(_retiredShaders);
    _retiredShaders.clear();
    for (final S shader in toDispose) {
      disposeShader(shader);
    }
  }

  /// Immediately disposes the active shader and all queued retired shaders.
  void dispose() {
    _cachedFilter = null;
    _cachedConfig = null;
    final S? current = _activeShader;
    _activeShader = null;
    if (current != null) {
      disposeShader(current);
    }
    _flushRetiredShaders();
  }
}

/// Paints outer ambient elevation strictly outside the glass contour via
/// [PathOperation.difference] so shadows never bleed into translucent glass and
/// are never clipped off by the inner clip widget (fixing D-05).
class GfExternalGlassShadowPainter extends CustomPainter {
  const GfExternalGlassShadowPainter({
    required this.shadows,
    required this.shape,
    required this.radius,
  });

  final List<BoxShadow> shadows;
  final GfGlassShape shape;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (shadows.isEmpty || size.isEmpty) return;
    final Rect bounds = Offset.zero & size;
    final Path cutout = Path();
    if (shape == GfGlassShape.circle) {
      cutout.addOval(bounds);
    } else {
      final RRect pill = radius.toRRect(bounds).scaleRadii();
      cutout.addRRect(pill);
    }

    canvas
      ..save()
      ..clipPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(bounds.inflate(64)),
          cutout,
        ),
      );

    for (final BoxShadow shadow in shadows) {
      final Paint paint = shadow.toPaint();
      if (shape == GfGlassShape.circle) {
        canvas.drawOval(
          bounds.shift(shadow.offset).inflate(shadow.spreadRadius),
          paint,
        );
      } else {
        final RRect pill = radius.toRRect(bounds).scaleRadii();
        canvas.drawRRect(
          pill.shift(shadow.offset).inflate(shadow.spreadRadius),
          paint,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GfExternalGlassShadowPainter oldDelegate) =>
      !listEquals(oldDelegate.shadows, shadows) ||
      oldDelegate.shape != shape ||
      oldDelegate.radius != radius;
}

/// Paints the translucent tint fill, subtle top inner sheen, 1-physical-pixel
/// directional Fresnel specular rim (`rimTopLeft` → `rimBottomRight`), and
/// subtle outer contour for Tier B (and outer contour guard for Tier A).
class GfGlassRimPainter extends CustomPainter {
  const GfGlassRimPainter({
    required this.glassTheme,
    required this.colors,
    required this.variant,
    required this.shape,
    required this.radius,
    required this.fill,
    required this.rimStroke,
    required this.dividerStroke,
    this.paintFillAndRim = true,
  });

  final GfGlassThemeExtension glassTheme;
  final GfColors colors;
  final GfGlassVariant variant;
  final GfGlassShape shape;
  final BorderRadius radius;
  final Color fill;
  final double rimStroke;
  final double dividerStroke;

  /// When false, the shader handles rim and sheen. A primary button always
  /// paints its own tint so its contrast survives shared backdrop capture.
  final bool paintFillAndRim;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final Rect bounds = Offset.zero & size;

    if (variant == GfGlassVariant.bar) {
      if (paintFillAndRim) {
        canvas.drawRect(bounds, Paint()..color = fill);
        // Crisp hairline divider along top edge + delicate inner lit rim.
        canvas.drawRect(
          Rect.fromLTWH(0, 0, size.width, dividerStroke),
          Paint()..color = colors.separator,
        );
        canvas.drawRect(
          Rect.fromLTWH(0, dividerStroke, size.width, rimStroke),
          Paint()
            ..color = glassTheme.rimTopLeft.withValues(
              alpha: glassTheme.rimTopLeft.a * 0.45,
            ),
        );
      }
      return;
    }

    final RRect pill = shape == GfGlassShape.circle
        ? RRect.fromRectAndRadius(
            bounds,
            Radius.circular(size.shortestSide / 2),
          )
        : radius.toRRect(bounds).scaleRadii();

    // Keep primary actions legible even if a shared backdrop loses its tint.
    if (paintFillAndRim || variant == GfGlassVariant.tinted) {
      canvas.drawRRect(pill, Paint()..color = fill);
    }

    if (paintFillAndRim) {
      // 2. Subtle top luminous sheen (concentrated in upper 40% so text stays crisp).
      final Paint sheenPaint = Paint()
        ..shader = ui.Gradient.linear(
          bounds.topCenter,
          Offset(bounds.center.dx, bounds.top + bounds.height * 0.44),
          <Color>[glassTheme.innerSheen, glassTheme.innerSheen.withValues(alpha: 0)],
        );
      canvas.drawRRect(pill, sheenPaint);

      // 3. Directional top-left -> bottom-right 1-physical-px Fresnel specular rim.
      final double inset = rimStroke / 2;
      final Color topLeft = variant == GfGlassVariant.tinted
          ? Colors.white.withValues(alpha: glassTheme.isDark ? 0.34 : 0.46)
          : glassTheme.rimTopLeft;
      final Color bottomRight = variant == GfGlassVariant.tinted
          ? Colors.white.withValues(alpha: glassTheme.isDark ? 0.12 : 0.18)
          : glassTheme.rimBottomRight;
      final Paint rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimStroke
        ..shader = ui.Gradient.linear(
          bounds.topLeft,
          bounds.bottomRight,
          <Color>[topLeft, bottomRight],
        );
      canvas.drawRRect(pill.deflate(inset), rimPaint);
    }

    // 4. Subtle outer micro-contour keeping Light & OLED Dark edges crisp.
    final Paint contourPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = rimStroke
      ..color = glassTheme.rimOuterStroke;
    canvas.drawRRect(pill.deflate(rimStroke / 2), contourPaint);
  }

  @override
  bool shouldRepaint(GfGlassRimPainter oldDelegate) =>
      oldDelegate.glassTheme != glassTheme ||
      oldDelegate.colors != colors ||
      oldDelegate.variant != variant ||
      oldDelegate.shape != shape ||
      oldDelegate.radius != radius ||
      oldDelegate.fill != fill ||
      oldDelegate.rimStroke != rimStroke ||
      oldDelegate.dividerStroke != dividerStroke ||
      oldDelegate.paintFillAndRim != paintFillAndRim;
}
