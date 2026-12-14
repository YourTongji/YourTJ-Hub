import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_group.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_lens.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_shader_cache.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_surface.dart';
import 'package:ui_kit/src/components/surfaces/gf_scroll_edge_blur.dart';
import 'package:ui_kit/src/theme/gf_theme.dart';

Widget _app(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: brightness == Brightness.dark ? GfTheme.dark() : GfTheme.light(),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  tearDown(GfGlassShaderCache.resetForTest);

  group('GfGlassShaderCache', () {
    test('warmUp safely returns null when shader filters are unsupported', () async {
      GfGlassShaderCache.debugConfigureForTest(supported: false);
      expect(GfGlassShaderCache.isSupported, isFalse);
      expect(GfGlassShaderCache.canUseShader, isFalse);
      final program = await GfGlassShaderCache.warmUp();
      expect(program, isNull);
      expect(
        GfGlassShaderCache.createForTheme(
          glassTheme: GfGlassThemeExtension.light(),
          clarity: GfGlassClarity.balanced,
          tintColor: const Color.fromRGBO(255, 255, 255, 0.72),
          cornerRadiusDp: 20,
          devicePixelRatio: 3.0,
        ),
        isNull,
      );
    });

    test('warmUp never throws in flutter test environment', () async {
      GfGlassShaderCache.resetForTest();
      await expectLater(GfGlassShaderCache.warmUp(), completes);
    });
  });

  group('GfGlassGroup & Zero Glass-on-Glass', () {
    testWidgets('sibling surfaces share one hoisted BackdropKey', (
      WidgetTester tester,
    ) async {
      BackdropKey? keyA;
      BackdropKey? keyB;
      await tester.pumpWidget(
        _app(
          GfGlassGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                GfGlassSurface.regular(
                  child: Builder(
                    builder: (BuildContext context) {
                      keyA = BackdropGroup.of(context)?.backdropKey;
                      return const SizedBox(width: 80, height: 40);
                    },
                  ),
                ),
                const SizedBox(height: 12),
                GfGlassSurface.tinted(
                  child: Builder(
                    builder: (BuildContext context) {
                      keyB = BackdropGroup.of(context)?.backdropKey;
                      return const SizedBox(width: 80, height: 40);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(keyA, isNotNull);
      expect(keyA, same(keyB));
      expect(find.byType(BackdropGroup), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNWidgets(2));
    });

    testWidgets('nested GfGlassSurface suppresses nested BackdropFilter', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const GfGlassGroup(
            child: GfGlassSurface.regular(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: GfGlassSurface.tinted(
                  child: SizedBox(width: 60, height: 32),
                ),
              ),
            ),
          ),
        ),
      );

      // Outer surface uses 1 BackdropFilter; inner nested surface drops to Tier C.
      expect(find.byType(BackdropFilter), findsOneWidget);
    });

    testWidgets(
      'isolated GfGlassGroup creates a distinct BackdropKey and resets nesting',
      (WidgetTester tester) async {
        BackdropKey? outerKey;
        BackdropKey? overlayKey;
        await tester.pumpWidget(
          _app(
            GfGlassGroup(
              child: GfGlassSurface.regular(
                child: Builder(
                  builder: (BuildContext context) {
                    outerKey = BackdropGroup.of(context)?.backdropKey;
                    return GfGlassGroup(
                      isolated: true,
                      child: GfGlassSurface.regular(
                        child: Builder(
                          builder: (BuildContext inner) {
                            overlayKey = BackdropGroup.of(inner)?.backdropKey;
                            return const SizedBox(width: 48, height: 48);
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        expect(outerKey, isNotNull);
        expect(overlayKey, isNotNull);
        expect(overlayKey, isNot(same(outerKey)));
        expect(find.byType(BackdropFilter), findsNWidgets(2));
      },
    );

    testWidgets('ambient reduceTransparency & clarity=off disable blur', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const GfGlassGroup(
            reduceTransparency: true,
            child: GfGlassSurface.regular(
              child: SizedBox(width: 100, height: 44),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);

      await tester.pumpWidget(
        _app(
          const GfGlassGroup(
            clarity: GfGlassClarity.off,
            child: GfGlassSurface.tinted(
              child: SizedBox(width: 100, height: 44),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('GfGlassSurface variants, tiers, clarity & accessibility', () {
    for (final Brightness brightness in Brightness.values) {
      testWidgets('renders all variants cleanly in $brightness', (
        WidgetTester tester,
      ) async {
        for (final GfGlassVariant variant in GfGlassVariant.values) {
          await tester.pumpWidget(
            _app(
              GfGlassSurface(
                variant: variant,
                child: const SizedBox(width: 120, height: 48),
              ),
              brightness: brightness,
            ),
          );
          expect(find.byType(BackdropFilter), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('sheet blur reflects edge samples before tinting', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const GfGlassSurface.regular(
            useSheetBlur: true,
            child: SizedBox(width: 240, height: 160),
          ),
        ),
      );
      final backdrop = find.byType(BackdropFilter);
      final glass = GfTheme.glassOf(tester.element(backdrop));
      final sigma = glass.blurSigmaSheet;
      expect(
        tester.widget<BackdropFilter>(backdrop).filter,
        ui.ImageFilter.compose(
          outer: ui.ImageFilter.blur(
            sigmaX: sigma,
            sigmaY: sigma,
            tileMode: ui.TileMode.mirror,
          ),
          inner: ColorFilter.matrix(glass.saturationMatrix),
        ),
      );
    });

    testWidgets('Tier A, Tier B, Tier C behave as specified', (
      WidgetTester tester,
    ) async {
      for (final GfOpticalTier tier in GfOpticalTier.values) {
        await tester.pumpWidget(
          _app(
            GfGlassSurface.regular(
              tier: tier,
              child: const SizedBox(width: 120, height: 48),
            ),
          ),
        );
        expect(
          find.byType(BackdropFilter),
          tier == GfOpticalTier.tierC ? findsNothing : findsOneWidget,
          reason: 'tier=$tier',
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
      'disableAnimations keeps static blur orthogonal to fluid motion',
      (WidgetTester tester) async {
        late bool optical;
        late bool fluid;
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: _app(
              Builder(
                builder: (BuildContext context) {
                  optical = GfGlassSurface.usesOpticalBlur(context);
                  fluid = GfGlassSurface.usesFluidMotion(context);
                  return const GfGlassSurface.regular(
                    child: SizedBox(width: 120, height: 48),
                  );
                },
              ),
            ),
          ),
        );

        expect(optical, isTrue);
        expect(fluid, isFalse);
        expect(find.byType(BackdropFilter), findsOneWidget);
      },
    );

    testWidgets('highContrast & accessibleNavigation force Tier C zero blur', (
      WidgetTester tester,
    ) async {
      for (final MediaQueryData mq in const <MediaQueryData>[
        MediaQueryData(highContrast: true),
        MediaQueryData(accessibleNavigation: true),
      ]) {
        await tester.pumpWidget(
          MediaQuery(
            data: mq,
            child: _app(
              const GfGlassSurface.regular(
                child: SizedBox(width: 120, height: 48),
              ),
            ),
          ),
        );
        expect(find.byType(BackdropFilter), findsNothing);
      }
    });
  });

  group('GfGlassLens', () {
    for (final Brightness brightness in Brightness.values) {
      for (final Axis axis in Axis.values) {
        testWidgets('renders $axis lens in $brightness with zero BackdropFilter', (
          WidgetTester tester,
        ) async {
          final ValueNotifier<double> lift = ValueNotifier<double>(0.0);
          addTearDown(lift.dispose);

          await tester.pumpWidget(
            _app(
              SizedBox(
                width: axis == Axis.horizontal ? 80 : 48,
                height: axis == Axis.horizontal ? 44 : 72,
                child: GfGlassLens(axis: axis, liftListenable: lift),
              ),
              brightness: brightness,
            ),
          );

          final Finder lensTransform = find.descendant(
            of: find.byType(GfGlassLens),
            matching: find.byType(Transform),
          );
          expect(find.byType(BackdropFilter), findsNothing);
          expect(lensTransform, findsNothing);

          lift.value = 1.0;
          await tester.pump();
          // Fluid motion applies gentle magnification scale when lifted.
          expect(lensTransform, findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('disableAnimations skips magnification scale when lifted', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _app(
            const SizedBox(
              width: 80,
              height: 44,
              child: GfGlassLens(lifted: true),
            ),
          ),
        ),
      );
      expect(
        find.descendant(
          of: find.byType(GfGlassLens),
          matching: find.byType(Transform),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('GfScrollEdgeBlur', () {
    testWidgets('overlapping controls and edges sample separate backdrops', (
      tester,
    ) async {
      final controls = BackdropKey();
      for (final style in GfScrollEdgeStyle.values) {
        await tester.pumpWidget(
          _app(
            GfGlassGroup(
              backdropKey: controls,
              child: GfScrollEdgeBlur(
                style: style,
                child: const GfGlassSurface.regular(
                  child: SizedBox(width: 44, height: 44),
                ),
              ),
            ),
          ),
        );
        final filters = tester.renderObjectList<RenderBackdropFilter>(
          find.byType(BackdropFilter),
        );
        expect(filters, hasLength(2));
        expect(filters.last.backdropKey, same(controls));
        expect(filters.first.backdropKey, isNot(same(controls)));
      }
    });

    for (final Brightness brightness in Brightness.values) {
      for (final GfScrollEdgePosition edge in GfScrollEdgePosition.values) {
        for (final GfScrollEdgeStyle style in GfScrollEdgeStyle.values) {
          testWidgets('renders $style edge at $edge in $brightness', (
            WidgetTester tester,
          ) async {
            await tester.pumpWidget(
              _app(
                GfScrollEdgeBlur(edge: edge, style: style),
                brightness: brightness,
              ),
            );
            expect(find.byType(BackdropFilter), findsOneWidget);
            expect(
              find.byType(ShaderMask),
              style == GfScrollEdgeStyle.soft ? findsOneWidget : findsNothing,
            );
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('Tier C, clarity=off, and intensity=0 skip BackdropFilter', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(const GfScrollEdgeBlur(tier: GfOpticalTier.tierC)),
      );
      expect(find.byType(BackdropFilter), findsNothing);

      await tester.pumpWidget(
        _app(const GfScrollEdgeBlur(clarity: GfGlassClarity.off)),
      );
      expect(find.byType(BackdropFilter), findsNothing);

      await tester.pumpWidget(_app(const GfScrollEdgeBlur(intensity: 0.0)));
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('decorative overlay passes taps through to content underneath', (
      WidgetTester tester,
    ) async {
      int taps = 0;
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 240,
            height: 120,
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                  ),
                ),
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: GfScrollEdgeBlur(extent: 64),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tapAt(tester.getTopLeft(find.byType(GfScrollEdgeBlur)) + const Offset(40, 20));
      expect(taps, 1);
    });
  });

  group('GfOpticalFilterCache shader lifecycle & memoization', () {
    testWidgets(
      'GfGlassSurface reuses identical BackdropFilter.filter across unchanged rebuilds',
      (WidgetTester tester) async {
        final ValueNotifier<int> counter = ValueNotifier<int>(0);
        addTearDown(counter.dispose);

        await tester.pumpWidget(
          _app(
            ValueListenableBuilder<int>(
              valueListenable: counter,
              builder: (_, int value, _) => GfGlassSurface.regular(
                child: Text('Build $value'),
              ),
            ),
          ),
        );
        final ui.ImageFilter? firstFilter = tester
            .widget<BackdropFilter>(find.byType(BackdropFilter))
            .filter;

        counter.value = 1;
        await tester.pump();
        final ui.ImageFilter? secondFilter = tester
            .widget<BackdropFilter>(find.byType(BackdropFilter))
            .filter;

        expect(firstFilter, isNotNull);
        expect(identical(firstFilter, secondFilter), isTrue);
      },
    );

    test(
      'reuses FragmentShader on identical uniforms and defers retired shader disposal to post-frame',
      () {
        final List<VoidCallback> postFrameCallbacks = <VoidCallback>[];
        final GfOpticalFilterCache<_SpyShaderHandle> cache =
            GfOpticalFilterCache<_SpyShaderHandle>(
              disposeShader: (_SpyShaderHandle s) => s.dispose(),
              schedulePostFrame: postFrameCallbacks.add,
            );
        final List<_SpyShaderHandle> created = <_SpyShaderHandle>[];

        GfOpticalFilterConfig configFor({
          GfGlassClarity clarity = GfGlassClarity.balanced,
          bool useShader = true,
        }) => GfOpticalFilterConfig(
          program: null,
          useShader: useShader,
          variant: GfGlassVariant.regular,
          clarity: clarity,
          sigma: 22.0,
          cornerRadiusDp: 20.0,
          bevelWidthDp: 12.0,
          dpr: 3.0,
          refractionScale: 1.0,
          refractionIor: 1.45,
          chromaticDispersion: 0.04,
          fill: const Color(0xCCFFFFFF),
          rimTopLeftAlpha: 0.9,
          rimBottomRightAlpha: 0.45,
          innerSheenAlpha: 0.25,
          isDark: false,
          saturationMatrix: const <double>[
            1, 0, 0, 0, 0,
            0, 1, 0, 0, 0,
            0, 0, 1, 0, 0,
            0, 0, 0, 1, 0,
          ],
        );

        ui.ImageFilter resolve(GfOpticalFilterConfig cfg) => cache.resolve(
          config: cfg,
          buildBlurFilter: () => ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          createShader: () {
            final _SpyShaderHandle spy = _SpyShaderHandle();
            created.add(spy);
            return spy;
          },
          composeShaderFilter: (_, ui.ImageFilter blur) => blur,
        );

        final ui.ImageFilter f1 = resolve(configFor());
        final ui.ImageFilter f2 = resolve(configFor());
        expect(identical(f1, f2), isTrue);
        expect(created, hasLength(1));
        expect(created.single.disposed, isFalse);

        // Changing uniforms allocates a new shader but does NOT dispose the
        // previous shader synchronously during build.
        resolve(configFor(clarity: GfGlassClarity.clear));
        expect(created, hasLength(2));
        expect(created[0].disposed, isFalse);
        expect(created[1].disposed, isFalse);
        expect(cache.pendingRetirementCount, 1);
        expect(postFrameCallbacks, hasLength(1));

        // Post-frame drains and disposes the retired shader cleanly.
        postFrameCallbacks.removeAt(0)();
        expect(created[0].disposed, isTrue);
        expect(created[1].disposed, isFalse);
        expect(cache.pendingRetirementCount, 0);

        // Switching to Tier C defers retirement; dispose() cleans up immediately.
        cache.clear();
        expect(created[1].disposed, isFalse);
        expect(cache.pendingRetirementCount, 1);
        cache.dispose();
        expect(created[1].disposed, isTrue);
        expect(cache.pendingRetirementCount, 0);
      },
    );
  });
}

class _SpyShaderHandle {
  bool disposed = false;

  void dispose() {
    disposed = true;
  }
}
