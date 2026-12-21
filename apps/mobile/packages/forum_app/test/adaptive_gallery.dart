// Opt-in layout captures for visual review, no screenshot baselines.
// flutter test test/adaptive_gallery.dart --dart-define=YOURTJ_ENVIRONMENT=dev
// To use a complete CJK font, pass --dart-define=YOURTJ_CJK=/path/to/NotoSansCJKsc
// (expects -Regular.otf and -Bold.otf). The bundled test fonts are subsets.
// These are synthetic windows, not native simulator/device captures.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/src/theme/glass_preferences_provider.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/adaptive_gallery.dart';
import 'test_font_helpers.dart';
import 'fixtures/folded_duo.dart';

class _Geometry extends NativeWindowSnapshotNotifier {
  _Geometry(this.snapshot);
  final GfNativeWindowSnapshot snapshot;
  @override
  GfNativeWindowSnapshot build() => snapshot;
}

// The test engine otherwise uses Ahem, including for AppBar and ButtonStyle
// text that bypasses Material's default text theme.
ThemeData _hostTheme(Brightness brightness, String family) {
  final theme = gfThemeData(brightness);
  final type = theme.extension<GfTypography>()!;
  TextStyle withFont(TextStyle style) => style.copyWith(fontFamily: family);
  ButtonStyle buttons(ButtonStyle style) => style.copyWith(
    textStyle: WidgetStateProperty.resolveWith(
      (states) => withFont(style.textStyle!.resolve(states)!),
    ),
  );
  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamily: family),
    primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: family),
    textButtonTheme: TextButtonThemeData(
      style: buttons(theme.textButtonTheme.style!),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: buttons(theme.filledButtonTheme.style!),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: buttons(theme.outlinedButtonTheme.style!),
    ),
    appBarTheme: theme.appBarTheme.copyWith(
      titleTextStyle: withFont(type.title3),
    ),
    listTileTheme: theme.listTileTheme.copyWith(
      titleTextStyle: withFont(theme.listTileTheme.titleTextStyle!),
      subtitleTextStyle: withFont(theme.listTileTheme.subtitleTextStyle!),
    ),
    extensions: [
      ...theme.extensions.values.where((t) => t is! GfTypography),
      GfTypography(
        display: withFont(type.display),
        title1: withFont(type.title1),
        title2: withFont(type.title2),
        title3: withFont(type.title3),
        heading: withFont(type.heading),
        body: withFont(type.body),
        bodyStrong: withFont(type.bodyStrong),
        small: withFont(type.small),
        subhead: withFont(type.subhead),
        caption: withFont(type.caption),
        meta: withFont(type.meta),
        label: withFont(type.label),
      ),
    ],
  );
}

void main() {
  var fontsReady = false;
  const cases = [
    ('duo-landscape', duoLandscapeSize, FakeViewPadding(right: 84, bottom: 20)),
    ('duo-portrait', duoInnerPortraitSize, FakeViewPadding(top: 80, bottom: 20)),
    ('duo-cover', duoCoverSize, FakeViewPadding(right: 84, bottom: 20)),
    ('ios-phone', Size(402, 874), FakeViewPadding(top: 62, bottom: 34)),
    ('android-phone', Size(360, 800), FakeViewPadding(top: 24, bottom: 24)),
    ('android-tablet', Size(1280, 800), FakeViewPadding(top: 24, bottom: 24)),
    (
      'android-tablet-portrait',
      Size(800, 1280),
      FakeViewPadding(top: 24, bottom: 24),
    ),
  ];
  for (final (name, size, padding) in cases) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      testWidgets('$name ${brightness.name}', (tester) async {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity_status'),
          (_) async => null,
        );
        const cjk = String.fromEnvironment('YOURTJ_CJK');
        final family = cjk.isEmpty ? 'NotoSansCJK' : 'GalleryCJK';
        if (!fontsReady) {
          await loadTestFonts(tester);
          if (cjk.isNotEmpty) {
            await tester.runAsync(() async {
              final loader = FontLoader(family);
              for (final weight in ['Regular', 'Bold']) {
                loader.addFont(
                  File(
                    '$cjk-$weight.otf',
                  ).readAsBytes().then((data) => ByteData.sublistView(data)),
                );
              }
              await loader.load();
            });
          }
          fontsReady = true;
        }
        final android = name.startsWith('android');
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = size
          ..padding = padding
          ..viewPadding = padding;
        addTearDown(tester.view.reset);
        debugDefaultTargetPlatformOverride = android
            ? TargetPlatform.android
            : TargetPlatform.iOS;
        final oldShadows = debugDisableShadows;
        debugDisableShadows = false;
        try {
          await captureAdaptiveGallery(
            tester,
            brightness,
            (scene) async {
              await tester.runAsync(() async {
                final view = tester.binding.renderViews.single;
                final image = await (view.debugLayer! as OffsetLayer).toImage(
                  view.paintBounds,
                  pixelRatio: 1,
                );
                final data = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                image.dispose();
                final file = File(
                  'build/adaptive-gallery/$name-${brightness.name}-$scene.png',
                );
                file.parent.createSync(recursive: true);
                file.writeAsBytesSync(data!.buffer.asUint8List());
              });
            },
            hostTheme: _hostTheme(brightness, family),
            overrides: [
              if (!android)
                nativeWindowSnapshotProvider.overrideWith(
                  () => _Geometry(
                    GfNativeWindowSnapshot(
                      size: size,
                      safeArea: EdgeInsets.fromViewPadding(padding, 1),
                      userInterfaceIdiom: GfUserInterfaceIdiom.phone,
                      occlusionRects: name.startsWith('duo')
                          ? [Rect.fromLTWH(size.width - 74, 14, 60, 94)]
                          : [],
                    ),
                  ),
                ),
            ],
          );
        } finally {
          debugDefaultTargetPlatformOverride = null;
          debugDisableShadows = oldShadows;
        }
      });
    }
  }
}
