import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/theme/gf_runtime_theme.dart';
import 'package:ui_kit/src/theme/gf_theme.dart';
import 'package:ui_kit/src/theme/gf_theme_data.dart';

double _contrastRatio(Color foreground, Color background) {
  final double a = foreground.computeLuminance();
  final double b = background.computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

void main() {
  group('D-01 regression: GfTheme.colorsOf honors GfRuntimeTheme overrides', () {
    testWidgets('returns overridden light palette from gfThemeData', (
      WidgetTester tester,
    ) async {
      final GfRuntimeTheme runtime = GfRuntimeTheme.fromTokens(const {
        'light': {
          'color-primary': '#D946EF',
          'color-base-100': '#FAFAFA',
          'color-accent': '#F97316',
        },
        'dark': {
          'color-primary': '#A855F7',
          'color-base-100': '#121216',
        },
      })!;

      late GfColors resolvedLight;
      late GfGlassThemeExtension resolvedGlass;
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light, overrides: runtime.light),
          home: Builder(
            builder: (BuildContext context) {
              resolvedLight = GfTheme.colorsOf(context);
              resolvedGlass = GfTheme.glassOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolvedLight.primary, const Color(0xFFD946EF));
      expect(resolvedLight.base100, const Color(0xFFFAFAFA));
      expect(resolvedLight.accent, const Color(0xFFF97316));
      expect(resolvedGlass.tintedFillBase, const Color(0xFFD946EF));
    });

    testWidgets('returns overridden dark palette from gfThemeData', (
      WidgetTester tester,
    ) async {
      final GfRuntimeTheme runtime = GfRuntimeTheme.fromTokens(const {
        'dark': {
          'color-primary': '#38BDF8',
          'color-base-200': '#09090D',
        },
      })!;

      late GfColors resolvedDark;
      late GfGlassThemeExtension resolvedGlass;
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.dark, overrides: runtime.dark),
          home: Builder(
            builder: (BuildContext context) {
              resolvedDark = GfTheme.colorsOf(context);
              resolvedGlass = GfTheme.glassOf(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      expect(resolvedDark.primary, const Color(0xFF38BDF8));
      expect(resolvedDark.base200, const Color(0xFF09090D));
      expect(resolvedGlass.tintedFillBase, const Color(0xFF38BDF8));
    });

    testWidgets('GfTheme.light() and GfTheme.dark() register glass & colors', (
      WidgetTester tester,
    ) async {
      final ThemeData light = GfTheme.light();
      final ThemeData dark = GfTheme.dark();

      expect(light.extension<GfColors>(), GfColors.light);
      expect(dark.extension<GfColors>(), GfColors.dark);
      expect(light.extension<GfGlassThemeExtension>(), isNotNull);
      expect(dark.extension<GfGlassThemeExtension>(), isNotNull);
      expect(light.extension<GfGlassThemeExtension>()!.isDark, isFalse);
      expect(dark.extension<GfGlassThemeExtension>()!.isDark, isTrue);
    });
  });

  group('D-14 hairline & concentric geometry helpers', () {
    testWidgets(
      'gfPhysicalHairline is strictly 1 physical pixel while gfHairline stays 2 physical pixels',
      (WidgetTester tester) async {
        for (final double dpr in const <double>[1.0, 2.0, 3.0]) {
          late double physical;
          late double content;
          await tester.pumpWidget(
            MediaQuery(
              data: MediaQueryData(devicePixelRatio: dpr),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Builder(
                  builder: (BuildContext context) {
                    physical = gfPhysicalHairline(context);
                    content = gfHairline(context);
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          );

          expect(physical, closeTo(1.0 / dpr, 1e-6), reason: 'dpr=$dpr');
          expect(
            content,
            closeTo((2.0 / dpr).clamp(0.5, 1.0), 1e-6),
            reason: 'dpr=$dpr',
          );
          if (dpr > 1.0) {
            expect(physical, lessThan(content));
          }
        }
      },
    );

    test('gfConcentricRadius and GfRadius.concentric enforce minRadius clamp', () {
      expect(gfConcentricRadius(28, 4), 24.0);
      expect(gfConcentricRadius(28, 8), 20.0);
      expect(gfConcentricRadius(10, 8), 8.0);
      expect(gfConcentricRadius(12, 8, minRadius: 6.0), 6.0);
      expect(GfRadius.concentric(28, 6), 22.0);
      expect(GfRadius.concentric(10, 6), 8.0);
    });
  });

  group('GfGlassThemeExtension Light / OLED Dark / Clarity / WCAG', () {
    test('Light and OLED Dark parameters match optical spec', () {
      final GfGlassThemeExtension light = GfGlassThemeExtension.light();
      final GfGlassThemeExtension dark = GfGlassThemeExtension.dark();

      expect(light.isDark, isFalse);
      expect(dark.isDark, isTrue);

      // Fixed blur sigmas.
      expect(light.blurSigmaRegular, 18.0);
      expect(light.blurSigmaSheet, 22.0);
      expect(light.blurSigmaClear, 12.0);
      expect(dark.blurSigmaRegular, 20.0);
      expect(dark.blurSigmaSheet, 24.0);
      expect(dark.blurSigmaClear, 14.0);

      // Saturation matrices have 20 entries and match brightness targets.
      expect(light.saturation, 1.22);
      expect(dark.saturation, 1.16);
      expect(light.saturationMatrix, hasLength(20));
      expect(dark.saturationMatrix, hasLength(20));

      // OLED dark regular fill has smoked lift above #070707 canvas + rim.
      expect(dark.regularFillBalanced.r, greaterThan(0.05));
      expect(dark.rimTopLeft.a, closeTo(0.26, 0.01));
      expect(dark.rimBottomRight.a, closeTo(0.10, 0.01));
      expect(dark.ambientShadows, isNotEmpty);

      // Light rim highlights and dual ambient shadows.
      expect(light.rimTopLeft.a, closeTo(0.78, 0.01));
      expect(light.rimBottomRight.a, closeTo(0.28, 0.01));
      expect(light.ambientShadows, hasLength(2));
    });

    test('clarity multipliers and tier resolution behave deterministically', () {
      final GfGlassThemeExtension glass = GfGlassThemeExtension.light();

      expect(glass.refractionMultiplier(GfGlassClarity.clear), greaterThan(1.0));
      expect(glass.refractionMultiplier(GfGlassClarity.balanced), 1.0);
      expect(glass.refractionMultiplier(GfGlassClarity.frosted), 0.0);
      expect(glass.refractionMultiplier(GfGlassClarity.off), 0.0);

      expect(
        glass.resolveEffectiveTier(GfOpticalTier.tierA, GfGlassClarity.clear),
        GfOpticalTier.tierA,
      );
      expect(
        glass.resolveEffectiveTier(GfOpticalTier.tierA, GfGlassClarity.frosted),
        GfOpticalTier.tierB,
      );
      expect(
        glass.resolveEffectiveTier(GfOpticalTier.tierA, GfGlassClarity.off),
        GfOpticalTier.tierC,
      );
      expect(
        glass.resolveEffectiveTier(
          GfOpticalTier.tierA,
          GfGlassClarity.balanced,
          reduceTransparency: true,
        ),
        GfOpticalTier.tierC,
      );
      expect(
        glass.resolveEffectiveTier(
          GfOpticalTier.tierB,
          GfGlassClarity.balanced,
          highContrast: true,
        ),
        GfOpticalTier.tierC,
      );
    });

    test('Android balanced regular fill lifts opacity by +0.04', () {
      final GfGlassThemeExtension light = GfGlassThemeExtension.light();
      final Color iosFill = light.resolveFill(
        GfGlassVariant.regular,
        GfGlassClarity.balanced,
        platform: TargetPlatform.iOS,
      );
      final Color androidFill = light.resolveFill(
        GfGlassVariant.regular,
        GfGlassClarity.balanced,
        platform: TargetPlatform.android,
      );
      expect(androidFill.a, closeTo(iosFill.a + 0.04, 0.01));
    });

    test('lerp step-snaps blur sigmas and interpolates fills smoothly', () {
      final GfGlassThemeExtension light = GfGlassThemeExtension.light();
      final GfGlassThemeExtension dark = GfGlassThemeExtension.dark();

      final GfGlassThemeExtension early = light.lerp(dark, 0.25);
      final GfGlassThemeExtension late = light.lerp(dark, 0.75);

      // Blur sigmas never interpolate mid-frame (prevents Impeller kernel churn).
      expect(early.blurSigmaRegular, light.blurSigmaRegular);
      expect(late.blurSigmaRegular, dark.blurSigmaRegular);
      expect(early.regularFillBalanced, isNot(light.regularFillBalanced));
      expect(light.copyWith(saturation: 1.30).saturation, 1.30);
    });

    test('WCAG contrast guard holds across worst-case backdrops', () {
      const List<Color> worstBackdrops = <Color>[
        Color(0xFFFFFFFF),
        Color(0xFF000000),
        Color(0xFF2563EB),
        Color(0xFFE7000B),
      ];

      for (final GfColors palette in <GfColors>[GfColors.light, GfColors.dark]) {
        final GfGlassThemeExtension glass = GfGlassThemeExtension.fromColors(
          palette,
        );

        // Balanced & Frosted & Off regular glass maintain >= 4.5:1 text contrast.
        for (final GfGlassClarity clarity in <GfGlassClarity>[
          GfGlassClarity.balanced,
          GfGlassClarity.frosted,
          GfGlassClarity.off,
        ]) {
          final Color fill = glass.resolveFill(GfGlassVariant.regular, clarity);
          final Color fg = glass.resolveForeground(
            GfGlassVariant.regular,
            palette,
          );
          for (final Color bg in worstBackdrops) {
            final Color blended = Color.alphaBlend(fill, bg);
            expect(
              _contrastRatio(fg, blended),
              greaterThanOrEqualTo(4.5),
              reason:
                  'regular/$clarity isDark=${palette.isDark} over $bg must meet 4.5:1',
            );
          }
        }

        // Clear media HUD orbs keep >= 3.0:1 white icon contrast on pure white & black.
        for (final GfGlassClarity clarity in GfGlassClarity.values) {
          final Color fill = glass.resolveFill(GfGlassVariant.clear, clarity);
          final Color fg = glass.resolveForeground(GfGlassVariant.clear, palette);
          for (final Color bg in worstBackdrops) {
            final Color blended = Color.alphaBlend(fill, bg);
            expect(
              _contrastRatio(fg, blended),
              greaterThanOrEqualTo(3.0),
              reason:
                  'clear/$clarity isDark=${palette.isDark} over $bg must meet 3.0:1',
            );
          }
        }

        // Tinted primary CTA keeps >= 3.0:1 icon contrast across worst backdrops.
        for (final GfGlassClarity clarity in GfGlassClarity.values) {
          final Color fill = glass.resolveFill(GfGlassVariant.tinted, clarity);
          final Color fg = glass.resolveForeground(GfGlassVariant.tinted, palette);
          for (final Color bg in worstBackdrops) {
            final Color blended = Color.alphaBlend(fill, bg);
            expect(
              _contrastRatio(fg, blended),
              greaterThanOrEqualTo(3.0),
              reason:
                  'tinted/$clarity isDark=${palette.isDark} over $bg must meet 3.0:1',
            );
          }
        }
      }
    });
  });
}
