import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/components/gf_glass_button.dart';
import 'package:ui_kit/src/components/surfaces/gf_floating_surface.dart';
import 'package:ui_kit/src/components/surfaces/gf_navigation_surface.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_surface.dart';
import 'package:ui_kit/src/theme/gf_theme.dart';
import 'package:ui_kit/src/theme/gf_theme_data.dart';

/// Captures fill colors painted into a [Canvas] so tests can assert that a
/// [BackdropFilter] is never buried under a 100% opaque fill (D-02).
class _FillColorSpyCanvas implements Canvas {
  final List<Color> fillColors = <Color>[];

  void _record(Paint paint) {
    // Only record solid fills; paints with a shader (e.g. top inner sheen
    // gradient) use default Paint.color = 0xFF000000 while alpha lives in the
    // gradient stops.
    if (paint.style == PaintingStyle.fill && paint.shader == null) {
      fillColors.add(paint.color);
    }
  }

  @override
  void drawRRect(RRect rrect, Paint paint) => _record(paint);

  @override
  void drawRSuperellipse(ui.RSuperellipse rsuperellipse, Paint paint) =>
      _record(paint);

  @override
  void drawRect(Rect rect, Paint paint) => _record(paint);

  @override
  void drawOval(Rect rect, Paint paint) => _record(paint);

  @override
  void drawCircle(Offset c, double radius, Paint paint) => _record(paint);

  @override
  void drawPath(Path path, Paint paint) => _record(paint);

  @override
  void drawPaint(Paint paint) => _record(paint);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Widget _wrap(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: gfThemeData(brightness),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  test('primary controls retain tint with a composited shader', () {
    for (final brightness in Brightness.values) {
      final colors = GfColors.forBrightness(brightness);
      final glass = GfGlassThemeExtension.fromColors(colors);
      final fill = glass.resolveFill(
        GfGlassVariant.tinted,
        GfGlassClarity.balanced,
      );
      final spy = _FillColorSpyCanvas();
      GfGlassRimPainter(
        glassTheme: glass,
        colors: colors,
        variant: GfGlassVariant.tinted,
        shape: GfGlassShape.capsule,
        radius: BorderRadius.circular(28),
        fill: fill,
        rimStroke: .5,
        dividerStroke: 1,
        paintFillAndRim: false,
      ).paint(spy, const Size.square(56));
      expect(spy.fillColors, hasLength(1));
      expect(spy.fillColors.single.toARGB32(), fill.toARGB32());
    }
  });

  group('D-02 regression: no wasted BackdropFilter behind opaque prominent fill', () {
    testWidgets(
      'GfNavigationSurface(prominent) never covers an active BackdropFilter with an opaque fill',
      (WidgetTester tester) async {
        for (final Brightness brightness in Brightness.values) {
          await tester.pumpWidget(
            _wrap(
              const SizedBox(
                width: 56,
                height: 56,
                child: GfNavigationSurface(tone: GfGlassTone.prominent),
              ),
              brightness: brightness,
            ),
          );

          final Finder backdrop = find.byType(BackdropFilter);
          if (backdrop.evaluate().isNotEmpty) {
            final Finder innerPaints = find.descendant(
              of: backdrop,
              matching: find.byType(CustomPaint),
            );
            final _FillColorSpyCanvas spy = _FillColorSpyCanvas();
            for (final Element element in innerPaints.evaluate()) {
              final CustomPaint widget = element.widget as CustomPaint;
              widget.painter?.paint(spy, const Size(56, 56));
              widget.foregroundPainter?.paint(spy, const Size(56, 56));
            }
            expect(
              spy.fillColors,
              isNotEmpty,
              reason: 'Prominent glass should paint a tinted fill in $brightness',
            );
            for (final Color fill in spy.fillColors) {
              expect(
                fill.a,
                lessThan(1.0),
                reason:
                    'Active BackdropFilter in $brightness must not be covered by an opaque fill ($fill)',
              );
            }
          }
        }
      },
    );
  });

  group('D-03 regression: GfGlassButton pointer moves cause 0 spurious repaints', () {
    testWidgets(
      'dragging pointer across pressed GfGlassButton does not dirty CustomPaint',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrap(
            GfGlassButton(
              key: const Key('glass-btn'),
              tone: GfGlassTone.regular,
              onPressed: () {},
              child: const Icon(Icons.add),
            ),
          ),
        );

        final Rect rect = tester.getRect(find.byKey(const Key('glass-btn')));
        final TestGesture gesture = await tester.startGesture(rect.center);
        await tester.pumpAndSettle();

        final Iterable<RenderCustomPaint> painters = find
            .descendant(
              of: find.byKey(const Key('glass-btn')),
              matching: find.byType(CustomPaint),
            )
            .evaluate()
            .map((Element e) => e.renderObject! as RenderCustomPaint)
            .toList();

        expect(painters, isNotEmpty);
        for (final RenderCustomPaint ro in painters) {
          expect(ro.debugNeedsPaint, isFalse);
        }

        // Move the pointer while held down; without an active touch-light effect
        // this must not trigger any 120Hz CustomPaint repaint.
        await gesture.moveBy(const Offset(4, 2));

        for (final RenderCustomPaint ro in painters) {
          expect(
            ro.debugNeedsPaint,
            isFalse,
            reason:
                'Pointer move on GfGlassButton must not schedule dead repaints',
          );
        }
        expect(tester.binding.hasScheduledFrame, isFalse);

        await gesture.up();
        await tester.pumpAndSettle();
      },
    );
  });

  group('D-05 regression: GfFloatingSurface shadow outside clip & honors usesGlass', () {
    testWidgets('GfFloatingSurface disables BackdropFilter under highContrast', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(highContrast: true),
          child: _wrap(
            const GfFloatingSurface(child: SizedBox(width: 120, height: 48)),
          ),
        ),
      );

      expect(
        find.byType(BackdropFilter),
        findsNothing,
        reason: 'GfFloatingSurface must honor highContrast accessibility fallback',
      );
    });

    testWidgets(
      'GfFloatingSurface paints outer shadow outside the clip boundary',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrap(
            const GfFloatingSurface(child: SizedBox(width: 160, height: 48)),
          ),
        );

        final Finder surface = find.byType(GfFloatingSurface);
        final Finder clips = find.descendant(
          of: surface,
          matching: find.byWidgetPredicate(
            (Widget w) =>
                w is ClipRRect || w is ClipRSuperellipse || w is ClipOval,
          ),
        );
        expect(clips, findsWidgets);

        // No DecoratedBox inside the clip may carry a boxShadow (which would be clipped!).
        for (final Element clipElement in clips.evaluate()) {
          final Finder innerDecorated = find.descendant(
            of: find.byWidget(clipElement.widget),
            matching: find.byType(DecoratedBox),
          );
          for (final Element decElement in innerDecorated.evaluate()) {
            final Decoration decoration =
                (decElement.widget as DecoratedBox).decoration;
            if (decoration is BoxDecoration) {
              expect(
                decoration.boxShadow,
                anyOf(isNull, isEmpty),
                reason:
                    'BoxShadow inside ClipRRect/ClipRSuperellipse gets clipped off!',
              );
            }
          }
        }

        // And an outer CustomPaint shadow painter must wrap the clip.
        final Finder outerShadow = find.ancestor(
          of: clips.first,
          matching: find.descendant(
            of: surface,
            matching: find.byType(CustomPaint),
          ),
        );
        expect(
          outerShadow,
          findsWidgets,
          reason:
              'External shadow painter must sit outside the clip boundary in GfFloatingSurface',
        );
      },
    );
  });
}
