import 'package:flutter/material.dart';

import 'gf_colors.dart';
import 'gf_glass_theme_extension.dart';
import 'gf_shadows.dart';
import 'gf_theme_data.dart';
import 'gf_theme_extensions.dart';
import 'gf_typography.dart';

export 'gf_colors.dart';
export 'gf_design.dart';
export 'gf_glass_theme_extension.dart';
export 'gf_shadows.dart';
export 'gf_theme_extensions.dart';
export 'gf_typography.dart';

/// Convenience accessors for the Gf design-token theme extensions.
///
/// Usage:
/// ```dart
/// final GfColors colors = GfTheme.colorsOf(context);
/// final GfRadii radii = GfTheme.radiiOf(context);
/// ```
abstract final class GfTheme {
  /// Light [ThemeData] with [GfColors] and [GfGlassThemeExtension] registered.
  static ThemeData light({
    GfColors? overrides,
    bool disableAnimations = false,
    GfGlassClarity defaultClarity = GfGlassClarity.balanced,
    GfOpticalTier defaultTier = GfOpticalTier.tierA,
  }) => gfThemeData(
    Brightness.light,
    overrides: overrides,
    disableAnimations: disableAnimations,
    defaultClarity: defaultClarity,
    defaultTier: defaultTier,
  );

  /// Dark OLED [ThemeData] with [GfColors] and [GfGlassThemeExtension] registered.
  static ThemeData dark({
    GfColors? overrides,
    bool disableAnimations = false,
    GfGlassClarity defaultClarity = GfGlassClarity.balanced,
    GfOpticalTier defaultTier = GfOpticalTier.tierA,
  }) => gfThemeData(
    Brightness.dark,
    overrides: overrides,
    disableAnimations: disableAnimations,
    defaultClarity: defaultClarity,
    defaultTier: defaultTier,
  );

  /// The [GfColors] palette active in [context], honoring [GfRuntimeTheme]
  /// overrides registered on [ThemeData.extensions].
  static GfColors colorsOf(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return theme.extension<GfColors>() ??
        GfColors.forBrightness(theme.brightness);
  }

  /// The [GfGlassThemeExtension] optical tokens registered in [context].
  static GfGlassThemeExtension glassOf(BuildContext context) {
    return Theme.of(context).extension<GfGlassThemeExtension>() ??
        GfGlassThemeExtension.fromColors(colorsOf(context));
  }

  /// The [GfRadii] tokens registered by `gfThemeData`.
  static GfRadii radiiOf(BuildContext context) {
    return Theme.of(context).extension<GfRadii>() ?? GfRadii.standard;
  }

  /// The [GfBorders] tokens registered by `gfThemeData`.
  static GfBorders bordersOf(BuildContext context) {
    return Theme.of(context).extension<GfBorders>() ?? GfBorders.standard;
  }

  /// The [GfSizes] tokens registered by `gfThemeData`.
  static GfSizes sizesOf(BuildContext context) {
    return Theme.of(context).extension<GfSizes>() ?? GfSizes.standard;
  }

  /// The [GfShadows] tokens registered by `gfThemeData`.
  static GfShadows shadowsOf(BuildContext context) {
    return Theme.of(context).extension<GfShadows>() ?? GfShadows.standard;
  }

  /// The [GfTypography] scale registered by `gfThemeData`.
  static GfTypography typographyOf(BuildContext context) {
    return Theme.of(context).extension<GfTypography>() ??
        GfTypography.standard(colorsOf(context).baseContent);
  }
}
