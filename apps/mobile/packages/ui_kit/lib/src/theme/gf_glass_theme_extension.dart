import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'gf_colors.dart';
import 'gf_design.dart';

/// Cross-device optical capability tier for YourTJ Liquid Glass rendering.
///
/// - [tierA]: Impeller fragment shader bevel refraction + grouped backdrop.
/// - [tierB]: Grouped backdrop blur + 2D CustomPaint Fresnel rim (no shader).
/// - [tierC]: Zero-blur high-contrast solid/translucent surface for
///   Accessibility, Low Power, thermal throttling, HarmonyOS/Skia, or `off`.
enum GfOpticalTier { tierA, tierB, tierC }

/// User-selectable Liquid Glass clarity level (Settings › Appearance).
enum GfGlassClarity {
  /// High translucency with full bevel refraction & edge dispersion.
  clear,

  /// Balanced refraction and tint for daily high-density Chinese reading.
  balanced,

  /// Higher frosted opacity without chromatic refraction (clamps to Tier B).
  frosted,

  /// Zero blur, high-contrast solid surface (clamps to Tier C).
  off,
}

/// Visual role of a [GfGlassSurface].
enum GfGlassVariant {
  /// Standard floating navigation, chrome controls, menus, sheets, composers.
  regular,

  /// Clear media HUD orb over full-bleed photos, cover images, or maps, with
  /// an integrated protective contrast scrim.
  clear,

  /// Brand-tinted primary CTA (compose `+`, send, confirm).
  tinted,

  /// Full-width edge-anchored translucent bar (e.g., classic bottom bar).
  bar,
}

/// Computes a concentric inner corner radius:
/// `max(minRadius, outerRadius - inset)`.
double gfConcentricRadius(
  double outerRadius,
  double inset, {
  double minRadius = 8.0,
}) {
  if (!outerRadius.isFinite) return outerRadius;
  return math.max(minRadius, outerRadius - inset);
}

/// Rec.709 luminance-preserving saturation 4x5 color filter matrix.
List<double> gfSaturationColorMatrix(double amount) {
  const double r = 0.2126;
  const double g = 0.7152;
  const double b = 0.0722;
  final double rest = 1.0 - amount;
  return <double>[
    r * rest + amount, g * rest, b * rest, 0, 0, //
    r * rest, g * rest + amount, b * rest, 0, 0, //
    r * rest, g * rest, b * rest + amount, 0, 0, //
    0, 0, 0, 1, 0, //
  ];
}

/// Mobile-only Liquid Glass optical theme tokens.
///
/// Kept strictly outside `tokens.json` so the Web `tokens.css` ↔ Mobile
/// `tokens.json` mirror stays 1:1 intact (MADR 0112). All tint fills and
/// highlights derive from the active [GfColors] (including [GfRuntimeTheme]
/// site-theme overrides).
@immutable
class GfGlassThemeExtension extends ThemeExtension<GfGlassThemeExtension> {
  const GfGlassThemeExtension({
    required this.isDark,
    this.defaultClarity = GfGlassClarity.balanced,
    this.defaultTier = GfOpticalTier.tierA,
    required this.regularFillClear,
    required this.regularFillBalanced,
    required this.regularFillFrosted,
    required this.regularFillOff,
    required this.clearFill,
    required this.clearFillOff,
    required this.tintedFillBase,
    required this.tintedForeground,
    required this.barFillBase,
    required this.rimTopLeft,
    required this.rimBottomRight,
    required this.rimOuterStroke,
    required this.innerSheen,
    required this.lensRestingFill,
    required this.lensLiftedFill,
    required this.scrollEdgeFadeColor,
    required this.blurSigmaRegular,
    required this.blurSigmaSheet,
    required this.blurSigmaClear,
    required this.blurSigmaBar,
    required this.saturation,
    this.refractionIor = 1.48,
    this.bevelWidth = 8.0,
    this.lensBevelWidth = 10.0,
    required this.chromaticDispersion,
    required this.ambientShadows,
  });

  /// Derives the complete Liquid Glass optical token table from [colors].
  factory GfGlassThemeExtension.fromColors(
    GfColors colors, {
    GfGlassClarity defaultClarity = GfGlassClarity.balanced,
    GfOpticalTier defaultTier = GfOpticalTier.tierA,
  }) {
    final bool dark = colors.isDark;
    if (dark) {
      return GfGlassThemeExtension(
        isDark: true,
        defaultClarity: defaultClarity,
        defaultTier: defaultTier,
        // OLED smoked lift (#18181C / #1C1C21 / #202026) over #070707 canvas.
        regularFillClear: const Color.fromRGBO(24, 24, 28, 0.54),
        regularFillBalanced: const Color.fromRGBO(28, 28, 33, 0.70),
        regularFillFrosted: const Color.fromRGBO(32, 32, 38, 0.86),
        regularFillOff: colors.surfaceRaised,
        clearFill: const Color.fromRGBO(18, 22, 30, 0.55),
        clearFillOff: const Color.fromRGBO(18, 22, 30, 0.90),
        tintedFillBase: colors.primary,
        tintedForeground: colors.primaryContent,
        barFillBase: const Color(0xFF141418),
        rimTopLeft: const Color.fromRGBO(255, 255, 255, 0.26),
        rimBottomRight: const Color.fromRGBO(255, 255, 255, 0.10),
        rimOuterStroke: const Color.fromRGBO(0, 0, 0, 0.45),
        innerSheen: const Color.fromRGBO(255, 255, 255, 0.07),
        lensRestingFill: colors.primarySoft,
        lensLiftedFill: const Color.fromRGBO(255, 255, 255, 0.14),
        scrollEdgeFadeColor: colors.canvas,
        blurSigmaRegular: 20.0,
        blurSigmaSheet: 24.0,
        blurSigmaClear: 14.0,
        blurSigmaBar: 20.0,
        saturation: 1.16,
        chromaticDispersion: 0.035,
        ambientShadows: const <BoxShadow>[
          BoxShadow(
            color: Color.fromRGBO(0, 0, 0, 0.38),
            offset: Offset(0, 8),
            blurRadius: 24,
            spreadRadius: -4,
          ),
        ],
      );
    }

    return GfGlassThemeExtension(
      isDark: false,
      defaultClarity: defaultClarity,
      defaultTier: defaultTier,
      regularFillClear: const Color.fromRGBO(255, 255, 255, 0.56),
      regularFillBalanced: const Color.fromRGBO(255, 255, 255, 0.72),
      regularFillFrosted: const Color.fromRGBO(250, 251, 253, 0.86),
      regularFillOff: colors.surfaceRaised,
      clearFill: const Color.fromRGBO(20, 27, 40, 0.54),
      clearFillOff: const Color.fromRGBO(20, 27, 40, 0.88),
      tintedFillBase: colors.primary,
      tintedForeground: colors.primaryContent,
      barFillBase: colors.canvas,
      rimTopLeft: const Color.fromRGBO(255, 255, 255, 0.78),
      rimBottomRight: const Color.fromRGBO(255, 255, 255, 0.28),
      rimOuterStroke: const Color.fromRGBO(2, 6, 24, 0.06),
      innerSheen: const Color.fromRGBO(255, 255, 255, 0.22),
      lensRestingFill: colors.primarySoft,
      lensLiftedFill: colors.primary.withValues(alpha: 0.14),
      scrollEdgeFadeColor: colors.canvas,
      blurSigmaRegular: 18.0,
      blurSigmaSheet: 22.0,
      blurSigmaClear: 12.0,
      blurSigmaBar: 18.0,
      saturation: 1.22,
      chromaticDispersion: 0.03,
      ambientShadows: const <BoxShadow>[
        BoxShadow(
          color: Color.fromRGBO(15, 23, 42, 0.08),
          offset: Offset(0, 8),
          blurRadius: 20,
          spreadRadius: -4,
        ),
        BoxShadow(
          color: Color.fromRGBO(15, 23, 42, 0.04),
          offset: Offset(0, 2),
          blurRadius: 4,
        ),
      ],
    );
  }

  /// Light Liquid Glass preset derived from [GfColors.light].
  factory GfGlassThemeExtension.light({
    GfColors? colors,
    GfGlassClarity defaultClarity = GfGlassClarity.balanced,
    GfOpticalTier defaultTier = GfOpticalTier.tierA,
  }) => GfGlassThemeExtension.fromColors(
    colors ?? GfColors.light,
    defaultClarity: defaultClarity,
    defaultTier: defaultTier,
  );

  /// Dark OLED Liquid Glass preset derived from [GfColors.dark].
  factory GfGlassThemeExtension.dark({
    GfColors? colors,
    GfGlassClarity defaultClarity = GfGlassClarity.balanced,
    GfOpticalTier defaultTier = GfOpticalTier.tierA,
  }) => GfGlassThemeExtension.fromColors(
    colors ?? GfColors.dark,
    defaultClarity: defaultClarity,
    defaultTier: defaultTier,
  );

  final bool isDark;
  final GfGlassClarity defaultClarity;
  final GfOpticalTier defaultTier;

  final Color regularFillClear;
  final Color regularFillBalanced;
  final Color regularFillFrosted;
  final Color regularFillOff;

  final Color clearFill;
  final Color clearFillOff;

  final Color tintedFillBase;
  final Color tintedForeground;

  final Color barFillBase;

  final Color rimTopLeft;
  final Color rimBottomRight;
  final Color rimOuterStroke;
  final Color innerSheen;

  final Color lensRestingFill;
  final Color lensLiftedFill;
  final Color scrollEdgeFadeColor;

  /// Fixed blur sigmas (never animated per frame!).
  final double blurSigmaRegular;
  final double blurSigmaSheet;
  final double blurSigmaClear;
  final double blurSigmaBar;

  final double saturation;
  final double refractionIor;
  final double bevelWidth;
  final double lensBevelWidth;
  final double chromaticDispersion;

  final List<BoxShadow> ambientShadows;

  /// Saturation matrix used inside grouped backdrop blur chains.
  List<double> get saturationMatrix => gfSaturationColorMatrix(saturation);

  /// Computes a concentric inner radius using [gfConcentricRadius].
  double concentricRadius(
    double outerRadius,
    double inset, {
    double minRadius = 8.0,
  }) => gfConcentricRadius(outerRadius, inset, minRadius: minRadius);

  /// Fixed blur sigma for [variant] (never interpolated during transitions).
  double blurSigmaFor(GfGlassVariant variant, {bool sheet = false}) {
    if (sheet) return blurSigmaSheet;
    return switch (variant) {
      GfGlassVariant.regular || GfGlassVariant.tinted => blurSigmaRegular,
      GfGlassVariant.clear => blurSigmaClear,
      GfGlassVariant.bar => blurSigmaBar,
    };
  }

  /// Clarity opacity multiplier relative to `balanced` (1.0).
  double clarityOpacityMultiplier(GfGlassClarity clarity) => switch (clarity) {
    GfGlassClarity.clear => 0.78,
    GfGlassClarity.balanced => 1.0,
    GfGlassClarity.frosted => 1.20,
    GfGlassClarity.off => 1.40,
  };

  /// Bevel refraction intensity multiplier for [clarity].
  double refractionMultiplier(GfGlassClarity clarity) => switch (clarity) {
    GfGlassClarity.clear => 1.15,
    GfGlassClarity.balanced => 1.0,
    GfGlassClarity.frosted => 0.0,
    GfGlassClarity.off => 0.0,
  };

  /// Edge chromatic dispersion multiplier for [clarity].
  double dispersionMultiplier(GfGlassClarity clarity) => switch (clarity) {
    GfGlassClarity.clear => 1.15,
    GfGlassClarity.balanced => 1.0,
    GfGlassClarity.frosted => 0.0,
    GfGlassClarity.off => 0.0,
  };

  /// Clamps [requested] optical tier according to [clarity] and accessibility.
  GfOpticalTier resolveEffectiveTier(
    GfOpticalTier requested,
    GfGlassClarity clarity, {
    bool reduceTransparency = false,
    bool highContrast = false,
  }) {
    if (reduceTransparency || highContrast || clarity == GfGlassClarity.off) {
      return GfOpticalTier.tierC;
    }
    if (clarity == GfGlassClarity.frosted && requested == GfOpticalTier.tierA) {
      return GfOpticalTier.tierB;
    }
    return requested;
  }

  /// Resolves the surface tint fill for [variant] and [clarity].
  ///
  /// Android balanced regular glass lifts opacity by +0.04 per PRD §6.3 for
  /// visual harmony with Material 3 Expressive system chrome.
  Color resolveFill(
    GfGlassVariant variant,
    GfGlassClarity clarity, {
    TargetPlatform? platform,
    bool highContrast = false,
    bool forceOpaque = false,
  }) {
    final bool opaque =
        forceOpaque || highContrast || clarity == GfGlassClarity.off;
    final bool androidLift =
        platform == TargetPlatform.android &&
        clarity == GfGlassClarity.balanced;

    switch (variant) {
      case GfGlassVariant.regular:
        if (opaque) return regularFillOff;
        return switch (clarity) {
          GfGlassClarity.clear => regularFillClear,
          GfGlassClarity.balanced =>
            androidLift
                ? regularFillBalanced.withValues(
                    alpha: (regularFillBalanced.a + 0.04).clamp(0.0, 1.0),
                  )
                : regularFillBalanced,
          GfGlassClarity.frosted => regularFillFrosted,
          GfGlassClarity.off => regularFillOff,
        };
      case GfGlassVariant.clear:
        if (opaque) return clearFillOff;
        final double alpha = switch (clarity) {
          GfGlassClarity.clear => (clearFill.a - 0.04).clamp(0.46, 0.90),
          GfGlassClarity.balanced => clearFill.a,
          GfGlassClarity.frosted => (clearFill.a + 0.16).clamp(0.55, 0.90),
          GfGlassClarity.off => clearFillOff.a,
        };
        return clearFill.withValues(alpha: alpha);
      case GfGlassVariant.tinted:
        if (opaque) return tintedFillBase.withValues(alpha: 1.0);
        final double alpha = switch (clarity) {
          GfGlassClarity.clear => isDark ? 0.74 : 0.78,
          GfGlassClarity.balanced => isDark ? 0.80 : 0.84,
          GfGlassClarity.frosted => isDark ? 0.90 : 0.92,
          GfGlassClarity.off => 1.0,
        };
        return tintedFillBase.withValues(alpha: alpha);
      case GfGlassVariant.bar:
        if (opaque) return barFillBase.withValues(alpha: 1.0);
        final double alpha = switch (clarity) {
          GfGlassClarity.clear => isDark ? 0.64 : 0.66,
          GfGlassClarity.balanced => isDark ? 0.78 : 0.80,
          GfGlassClarity.frosted => isDark ? 0.88 : 0.90,
          GfGlassClarity.off => 1.0,
        };
        return barFillBase.withValues(alpha: alpha);
    }
  }

  /// Resolves a readable foreground color for icons/labels on [variant].
  Color resolveForeground(GfGlassVariant variant, GfColors colors) {
    return switch (variant) {
      GfGlassVariant.clear => Colors.white,
      GfGlassVariant.tinted => tintedForeground,
      GfGlassVariant.regular || GfGlassVariant.bar => colors.textPrimary,
    };
  }

  @override
  GfGlassThemeExtension copyWith({
    bool? isDark,
    GfGlassClarity? defaultClarity,
    GfOpticalTier? defaultTier,
    Color? regularFillClear,
    Color? regularFillBalanced,
    Color? regularFillFrosted,
    Color? regularFillOff,
    Color? clearFill,
    Color? clearFillOff,
    Color? tintedFillBase,
    Color? tintedForeground,
    Color? barFillBase,
    Color? rimTopLeft,
    Color? rimBottomRight,
    Color? rimOuterStroke,
    Color? innerSheen,
    Color? lensRestingFill,
    Color? lensLiftedFill,
    Color? scrollEdgeFadeColor,
    double? blurSigmaRegular,
    double? blurSigmaSheet,
    double? blurSigmaClear,
    double? blurSigmaBar,
    double? saturation,
    double? refractionIor,
    double? bevelWidth,
    double? lensBevelWidth,
    double? chromaticDispersion,
    List<BoxShadow>? ambientShadows,
  }) {
    return GfGlassThemeExtension(
      isDark: isDark ?? this.isDark,
      defaultClarity: defaultClarity ?? this.defaultClarity,
      defaultTier: defaultTier ?? this.defaultTier,
      regularFillClear: regularFillClear ?? this.regularFillClear,
      regularFillBalanced: regularFillBalanced ?? this.regularFillBalanced,
      regularFillFrosted: regularFillFrosted ?? this.regularFillFrosted,
      regularFillOff: regularFillOff ?? this.regularFillOff,
      clearFill: clearFill ?? this.clearFill,
      clearFillOff: clearFillOff ?? this.clearFillOff,
      tintedFillBase: tintedFillBase ?? this.tintedFillBase,
      tintedForeground: tintedForeground ?? this.tintedForeground,
      barFillBase: barFillBase ?? this.barFillBase,
      rimTopLeft: rimTopLeft ?? this.rimTopLeft,
      rimBottomRight: rimBottomRight ?? this.rimBottomRight,
      rimOuterStroke: rimOuterStroke ?? this.rimOuterStroke,
      innerSheen: innerSheen ?? this.innerSheen,
      lensRestingFill: lensRestingFill ?? this.lensRestingFill,
      lensLiftedFill: lensLiftedFill ?? this.lensLiftedFill,
      scrollEdgeFadeColor: scrollEdgeFadeColor ?? this.scrollEdgeFadeColor,
      blurSigmaRegular: blurSigmaRegular ?? this.blurSigmaRegular,
      blurSigmaSheet: blurSigmaSheet ?? this.blurSigmaSheet,
      blurSigmaClear: blurSigmaClear ?? this.blurSigmaClear,
      blurSigmaBar: blurSigmaBar ?? this.blurSigmaBar,
      saturation: saturation ?? this.saturation,
      refractionIor: refractionIor ?? this.refractionIor,
      bevelWidth: bevelWidth ?? this.bevelWidth,
      lensBevelWidth: lensBevelWidth ?? this.lensBevelWidth,
      chromaticDispersion: chromaticDispersion ?? this.chromaticDispersion,
      ambientShadows: ambientShadows ?? this.ambientShadows,
    );
  }

  @override
  GfGlassThemeExtension lerp(
    ThemeExtension<GfGlassThemeExtension>? other,
    double t,
  ) {
    if (other is! GfGlassThemeExtension) return this;
    return GfGlassThemeExtension(
      isDark: t < 0.5 ? isDark : other.isDark,
      defaultClarity: t < 0.5 ? defaultClarity : other.defaultClarity,
      defaultTier: t < 0.5 ? defaultTier : other.defaultTier,
      regularFillClear: Color.lerp(regularFillClear, other.regularFillClear, t)!,
      regularFillBalanced: Color.lerp(
        regularFillBalanced,
        other.regularFillBalanced,
        t,
      )!,
      regularFillFrosted: Color.lerp(
        regularFillFrosted,
        other.regularFillFrosted,
        t,
      )!,
      regularFillOff: Color.lerp(regularFillOff, other.regularFillOff, t)!,
      clearFill: Color.lerp(clearFill, other.clearFill, t)!,
      clearFillOff: Color.lerp(clearFillOff, other.clearFillOff, t)!,
      tintedFillBase: Color.lerp(tintedFillBase, other.tintedFillBase, t)!,
      tintedForeground: Color.lerp(
        tintedForeground,
        other.tintedForeground,
        t,
      )!,
      barFillBase: Color.lerp(barFillBase, other.barFillBase, t)!,
      rimTopLeft: Color.lerp(rimTopLeft, other.rimTopLeft, t)!,
      rimBottomRight: Color.lerp(rimBottomRight, other.rimBottomRight, t)!,
      rimOuterStroke: Color.lerp(rimOuterStroke, other.rimOuterStroke, t)!,
      innerSheen: Color.lerp(innerSheen, other.innerSheen, t)!,
      lensRestingFill: Color.lerp(lensRestingFill, other.lensRestingFill, t)!,
      lensLiftedFill: Color.lerp(lensLiftedFill, other.lensLiftedFill, t)!,
      scrollEdgeFadeColor: Color.lerp(
        scrollEdgeFadeColor,
        other.scrollEdgeFadeColor,
        t,
      )!,
      // Keep blur sigmas step-snapped instead of per-frame interpolated so
      // Impeller never rebuilds Gaussian kernels mid-theme-transition.
      blurSigmaRegular: t < 0.5 ? blurSigmaRegular : other.blurSigmaRegular,
      blurSigmaSheet: t < 0.5 ? blurSigmaSheet : other.blurSigmaSheet,
      blurSigmaClear: t < 0.5 ? blurSigmaClear : other.blurSigmaClear,
      blurSigmaBar: t < 0.5 ? blurSigmaBar : other.blurSigmaBar,
      saturation: lerpDouble(saturation, other.saturation, t)!,
      refractionIor: lerpDouble(refractionIor, other.refractionIor, t)!,
      bevelWidth: lerpDouble(bevelWidth, other.bevelWidth, t)!,
      lensBevelWidth: lerpDouble(lensBevelWidth, other.lensBevelWidth, t)!,
      chromaticDispersion: lerpDouble(
        chromaticDispersion,
        other.chromaticDispersion,
        t,
      )!,
      ambientShadows:
          BoxShadow.lerpList(ambientShadows, other.ambientShadows, t) ??
          const <BoxShadow>[],
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GfGlassThemeExtension &&
            other.isDark == isDark &&
            other.defaultClarity == defaultClarity &&
            other.defaultTier == defaultTier &&
            other.regularFillClear == regularFillClear &&
            other.regularFillBalanced == regularFillBalanced &&
            other.regularFillFrosted == regularFillFrosted &&
            other.regularFillOff == regularFillOff &&
            other.clearFill == clearFill &&
            other.clearFillOff == clearFillOff &&
            other.tintedFillBase == tintedFillBase &&
            other.tintedForeground == tintedForeground &&
            other.barFillBase == barFillBase &&
            other.rimTopLeft == rimTopLeft &&
            other.rimBottomRight == rimBottomRight &&
            other.rimOuterStroke == rimOuterStroke &&
            other.innerSheen == innerSheen &&
            other.lensRestingFill == lensRestingFill &&
            other.lensLiftedFill == lensLiftedFill &&
            other.scrollEdgeFadeColor == scrollEdgeFadeColor &&
            other.blurSigmaRegular == blurSigmaRegular &&
            other.blurSigmaSheet == blurSigmaSheet &&
            other.blurSigmaClear == blurSigmaClear &&
            other.blurSigmaBar == blurSigmaBar &&
            other.saturation == saturation &&
            other.refractionIor == refractionIor &&
            other.bevelWidth == bevelWidth &&
            other.lensBevelWidth == lensBevelWidth &&
            other.chromaticDispersion == chromaticDispersion &&
            listEquals(other.ambientShadows, ambientShadows);
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    isDark,
    defaultClarity,
    defaultTier,
    regularFillClear,
    regularFillBalanced,
    regularFillFrosted,
    regularFillOff,
    clearFill,
    clearFillOff,
    tintedFillBase,
    tintedForeground,
    barFillBase,
    rimTopLeft,
    rimBottomRight,
    rimOuterStroke,
    innerSheen,
    lensRestingFill,
    lensLiftedFill,
    scrollEdgeFadeColor,
    blurSigmaRegular,
    blurSigmaSheet,
    blurSigmaClear,
    blurSigmaBar,
    saturation,
    refractionIor,
    bevelWidth,
    lensBevelWidth,
    chromaticDispersion,
    Object.hashAll(ambientShadows),
  ]);
}
