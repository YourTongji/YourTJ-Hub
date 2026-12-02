import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

void main() {
  test('small semantic labels keep AA contrast on supported surfaces', () {
    for (final colors in [GfColors.light, GfColors.dark]) {
      for (final tone in GfTone.values) {
        for (final surface in [
          colors.base100,
          colors.base200,
          colors.base300,
          colors.surfaceRaised,
          colors.surfaceTonal,
        ]) {
          final background = Color.alphaBlend(colors.toneSoft(tone), surface);
          final foreground = colors.toneOnSoft(tone);
          final a = foreground.computeLuminance(),
              b = background.computeLuminance();
          final ratio = (math.max(a, b) + .05) / (math.min(a, b) + .05);
          expect(
            ratio,
            greaterThanOrEqualTo(4.5),
            reason: '${colors.isDark}/$tone',
          );
        }
      }
    }
  });

  test('flat-modern surface roles and elevation stay distinct per brightness', () {
    for (final colors in [GfColors.light, GfColors.dark]) {
      expect(colors.canvas, colors.base100);
      expect(colors.surfaceTonal, isNot(colors.canvas));
      expect(colors.surfaceTonalStrong, isNot(colors.surfaceTonal));
      expect(colors.surfaceBand, isNot(colors.canvas));
      expect(colors.separator.a, lessThan(0.15));
      expect(colors.mediaBorder.a, lessThan(0.15));
      if (colors.isDark) {
        expect(colors.elevation(GfElevation.low), isEmpty);
        expect(colors.elevation(GfElevation.mid), isEmpty);
        expect(colors.elevation(GfElevation.high), isEmpty);
      } else {
        expect(colors.elevation(GfElevation.low), isNotEmpty);
        expect(colors.elevation(GfElevation.mid), isNotEmpty);
        expect(colors.elevation(GfElevation.high), isNotEmpty);
      }
    }
  });
}
