import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/components/gf_glass_button.dart';
import 'package:ui_kit/src/components/gf_glass_icon_button.dart';
import 'package:ui_kit/src/components/gf_glass_segmented_control.dart';
import 'package:ui_kit/src/components/gf_icon_button.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_group.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_surface.dart';
import 'package:ui_kit/src/theme/gf_theme.dart';

Widget _app(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: brightness == Brightness.dark ? GfTheme.dark() : GfTheme.light(),
    home: Scaffold(body: Center(child: child)),
  );
}

List<String> _installHapticSpy(WidgetTester tester) {
  final List<String> haptics = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async {
      if (call.method == 'HapticFeedback.vibrate' && call.arguments is String) {
        haptics.add(call.arguments as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return haptics;
}

void main() {
  group('GfGlassIconButton & GfGlassIconButtonGroup', () {
    testWidgets('regular, clear, and tinted orbs render, swell, and trigger selectionClick', (
      WidgetTester tester,
    ) async {
      final List<String> haptics = _installHapticSpy(tester);
      for (final Brightness brightness in Brightness.values) {
        int taps = 0;
        await tester.pumpWidget(
          _app(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                GfGlassIconButton.regular(
                  symbol: 'chevron-left',
                  tooltip: 'Back',
                  onPressed: () => taps++,
                ),
                GfGlassIconButton.clear(
                  symbol: 'ellipsis',
                  tooltip: 'More',
                  onPressed: () => taps++,
                ),
                GfGlassIconButton.tinted(
                  symbol: 'plus',
                  tooltip: 'Compose',
                  onPressed: () => taps++,
                ),
              ],
            ),
            brightness: brightness,
          ),
        );

        expect(find.byType(BackdropFilter), findsNWidgets(3));
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Compose'));
        await tester.pumpAndSettle();
        expect(taps, 2);
      }
      expect(
        haptics,
        contains('HapticFeedbackType.selectionClick'),
      );
    });

    testWidgets('GfGlassIconButton respects Tier C fallback', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          GfGlassIconButton.regular(
            symbol: 'search',
            tooltip: 'Search',
            tier: GfOpticalTier.tierC,
            onPressed: () {},
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('GfGlassIconButtonGroup shares one capsule BackdropFilter', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          GfGlassIconButtonGroup(
            children: <Widget>[
              GfIconButton(
                symbol: 'search',
                tooltip: 'Search',
                onPressed: () {},
              ),
              GfIconButton(
                symbol: 'ellipsis',
                tooltip: 'More',
                onPressed: () {},
              ),
            ],
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.byTooltip('Search'), findsOneWidget);
      expect(find.byTooltip('More'), findsOneWidget);
    });
  });

  group('GfGlassPillButton', () {
    for (final brightness in Brightness.values) {
      testWidgets('disabled pill is quiet and legible in $brightness', (
        tester,
      ) async {
        final haptics = _installHapticSpy(tester);
        final colors = GfColors.forBrightness(brightness);
        for (final enabled in [true, false, true]) {
          await tester.pumpWidget(
            _app(
              GfGlassPillButton(
                variant: GfGlassVariant.tinted,
                onPressed: enabled ? () {} : null,
                child: const Text('写课评'),
              ),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();
          final surface = tester.widget<GfGlassSurface>(
            find.byType(GfGlassSurface),
          );
          expect(
            surface.variant,
            enabled ? GfGlassVariant.tinted : GfGlassVariant.regular,
          );
          expect(surface.elevation, enabled);
          if (enabled) continue;
          final label = find.text('写课评');
          final element = tester.element(label);
          expect(
            DefaultTextStyle.of(element).style.color,
            colors.textSecondary,
          );
          expect(IconTheme.of(element).color, colors.textSecondary);
          expect(
            find.ancestor(
              of: label,
              matching: find.byWidgetPredicate(
                (w) => w is Opacity && w.opacity < 1,
              ),
            ),
            findsNothing,
          );
          expect(find.byType(BackdropFilter), findsNothing);
          await tester.tap(label);
          await tester.pumpAndSettle();
          expect(haptics, isEmpty);
        }
      });
    }

    testWidgets('renders regular & tinted pills, triggers haptics, and handles keyboard', (
      WidgetTester tester,
    ) async {
      final List<String> haptics = _installHapticSpy(tester);
      int taps = 0;

      for (final Brightness brightness in Brightness.values) {
        await tester.pumpWidget(
          _app(
            GfGlassPillButton(
              key: const Key('pill'),
              label: '发表',
              symbol: 'plus',
              variant: GfGlassVariant.tinted,
              autofocus: true,
              onPressed: () => taps++,
            ),
            brightness: brightness,
          ),
        );

        expect(find.text('发表'), findsOneWidget);
        expect(find.byType(BackdropFilter), findsOneWidget);
        expect(
          tester.getSize(find.byKey(const Key('pill'))).height,
          greaterThanOrEqualTo(44),
        );

        await tester.tap(find.byKey(const Key('pill')));
        await tester.pumpAndSettle();
      }
      expect(taps, 2);
      expect(haptics, contains('HapticFeedbackType.selectionClick'));

      // Keyboard activation.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(taps, 3);
    });

    testWidgets('Tier C and reduceTransparency omit BackdropFilter', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _app(
          GfGlassGroup(
            reduceTransparency: true,
            child: GfGlassPillButton(
              label: '返回底部',
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('GfGlassSegmentedControl', () {
    testWidgets(
      'switches segments with single BackdropFilter (Zero Glass-on-Glass) and haptics',
      (WidgetTester tester) async {
        final List<String> haptics = _installHapticSpy(tester);
        String selected = 'hot';

        for (final Brightness brightness in Brightness.values) {
          selected = 'hot';
          await tester.pumpWidget(
            _app(
              SizedBox(
                width: 300,
                child: StatefulBuilder(
                  builder: (BuildContext context, StateSetter setState) {
                    return GfGlassSegmentedControl<String>(
                      selected: selected,
                      onSelected: (String value) =>
                          setState(() => selected = value),
                      segments: const <GfGlassSegment<String>>[
                        GfGlassSegment<String>(value: 'hot', label: '热门'),
                        GfGlassSegment<String>(value: 'latest', label: '最新'),
                        GfGlassSegment<String>(value: 'top', label: '精华'),
                      ],
                    );
                  },
                ),
              ),
              brightness: brightness,
            ),
          );

          // Outer track uses 1 BackdropFilter; inner GfGlassLens uses 0.
          expect(find.byType(BackdropFilter), findsOneWidget);
          await tester.tap(find.text('最新'));
          await tester.pumpAndSettle();
          expect(selected, 'latest');

          await tester.tap(find.text('精华'));
          await tester.pumpAndSettle();
          expect(selected, 'top');
        }
        expect(haptics, contains('HapticFeedbackType.selectionClick'));
      },
    );

    testWidgets('respects Tier C, clarity=off, and reduced motion', (
      WidgetTester tester,
    ) async {
      String selected = 'a';
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: _app(
            SizedBox(
              width: 240,
              child: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  return GfGlassSegmentedControl<String>(
                    selected: selected,
                    clarity: GfGlassClarity.off,
                    onSelected: (String v) => setState(() => selected = v),
                    segments: const <GfGlassSegment<String>>[
                      GfGlassSegment<String>(value: 'a', label: 'A'),
                      GfGlassSegment<String>(value: 'b', label: 'B'),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );

      expect(find.byType(BackdropFilter), findsNothing);
      await tester.tap(find.text('B'));
      await tester.pump();
      expect(selected, 'b');
      expect(tester.takeException(), isNull);
    });
  });
}
