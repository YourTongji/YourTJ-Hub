import 'dart:async';
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/widgets/markdown_view.dart';
import 'package:forum_app/src/widgets/share/share_image_preview.dart';
import 'package:forum_app/src/widgets/share/share_image_readiness.dart';
import 'package:image/image.dart' as img;
import 'package:ui_kit/ui_kit.dart';
import 'test_font_helpers.dart';

class _PendingImageProvider extends ImageProvider<int> {
  const _PendingImageProvider(this.image);
  final Future<ImageInfo> image;

  @override
  Future<int> obtainKey(ImageConfiguration configuration) async => 0;

  @override
  ImageStreamCompleter loadImage(int key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(image);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'image readiness freezes after timeout and can reset for recovery',
    () async {
      final tracker = ShareImageReadinessTracker(
        timeout: const Duration(milliseconds: 5),
      );
      addTearDown(tracker.dispose);
      tracker.begin('pending');
      await tracker.wait();
      expect(tracker.isFrozen('pending'), isTrue);
      tracker.reset();
      expect(tracker.isFrozen('pending'), isFalse);
      tracker.begin('pending');
      tracker.finish('pending');
      await tracker.wait();
      expect(tracker.isFrozen('pending'), isFalse);
    },
  );

  testWidgets('share image loading placeholder recovers after reset', (
    tester,
  ) async {
    final tracker = ShareImageReadinessTracker(
      timeout: const Duration(milliseconds: 5),
    );
    addTearDown(tracker.dispose);
    final image = Completer<ImageInfo>();
    await tester.pumpWidget(
      GfMediaScope(
        identity: 'pending-share-image',
        factory:
            (
              _, {
              int? width,
              int? height,
              Set<String>? allowedOrigins,
              ResizeImagePolicy policy = ResizeImagePolicy.exact,
            }) => _PendingImageProvider(image.future),
        child: MaterialApp(
          home: ShareImageReadiness(
            tracker: tracker,
            child: const SizedBox(
              width: 40,
              height: 40,
              child: ShareImageNetworkImage(
                'pending-image',
                width: 40,
                height: 40,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(tracker.wait);
    await tester.pump();
    expect(tracker.isFrozen('pending-image'), isTrue);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is GfSymbol && widget.name == 'image-off',
      ),
      findsOneWidget,
    );

    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 1, 1),
      ui.Paint()..color = Colors.blue,
    );
    final pixel = await recorder.endRecording().toImage(1, 1);
    tracker.reset();
    image.complete(ImageInfo(image: pixel));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(tracker.isFrozen('pending-image'), isFalse);
    expect(find.byType(Image), findsOneWidget);
    pixel.dispose();
  });

  testWidgets('direct capture returns a 3x PNG', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: const SizedBox(
              width: 120,
              height: 80,
              child: ColoredBox(color: Colors.red),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bytes = (await tester.runAsync(
      () => captureShareImageForTesting(key),
    ))!;
    final decoded = img.decodePng(bytes)!;
    expect((decoded.width, decoded.height), (360, 240));
    expect(decoded.getPixel(10, 10).r, greaterThan(240));

    final rejectedOversize = await tester.runAsync(() async {
      try {
        await captureShareImageForTesting(key, maxImageBytes: 1);
        return false;
      } on Exception {
        return true;
      }
    });
    expect(rejectedOversize, isTrue);

    final captureLockWorks = await tester.runAsync(() async {
      final firstCapture = captureShareImageForTesting(key);
      try {
        await captureShareImageForTesting(key);
        return false;
      } on StateError {
        await firstCapture;
        return true;
      }
    });
    expect(captureLockWorks, isTrue);
  });

  testWidgets('tiled capture stitches pixels across the texture boundary', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(375, 2500);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: SizedBox(
              width: 375,
              height: 2200,
              child: const Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: Colors.red),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(
                      width: double.infinity,
                      height: 100,
                      child: ColoredBox(color: Colors.blue),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final bytes = (await tester.runAsync(
      () => captureShareImageForTesting(key),
    ))!;
    final decoded = img.decodePng(bytes)!;
    expect((decoded.width, decoded.height), (1125, 6600));
    expect(decoded.getPixel(10, 10).r, greaterThan(240));
    expect(decoded.getPixel(10, 6590).b, greaterThan(240));
  });

  testWidgets(
    'fixed card keeps Markdown wrapping and exports light and dark examples',
    (tester) async {
      final tracker = ShareImageReadinessTracker(
        timeout: const Duration(seconds: 2),
      );
      addTearDown(tracker.dispose);
      final key = GlobalKey();
      final markdown = '''
## Share card preview

Bold **course notes** with an inline `code` sample.

- First item
- Second item

> A quoted passage uses the same Markdown renderer.

| Part | Result |
| --- | --- |
| Lab | Useful |

[:sticker:not-loaded:]

![Mock image](https://mock.invalid/course.png)
''';
      await loadTestFonts(tester);
      final mockImage = img.Image(width: 400, height: 200, numChannels: 4);
      img.fill(mockImage, color: img.ColorRgba8(255, 0, 255, 255));
      final mockPng = Uint8List.fromList(img.encodePng(mockImage));
      final palettes = [
        ShareImageTheme('paper', 'Paper', GfColors.light),
        ShareImageTheme('dark', 'Dark', GfColors.dark),
      ];
      for (final theme in palettes) {
        await tester.pumpWidget(
          ProviderScope(
            child: GfMediaScope(
              identity: 'share-mock',
              factory:
                  (
                    url, {
                    int? width,
                    int? height,
                    Set<String>? allowedOrigins,
                    ResizeImagePolicy policy = ResizeImagePolicy.exact,
                  }) => MemoryImage(mockPng),
              child: MaterialApp(
                theme: gfThemeData(Brightness.light),
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: Center(
                      child: ShareImageReadiness(
                        tracker: tracker,
                        child: RepaintBoundary(
                          key: key,
                          child: ShareImageCard(
                            theme: theme,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GfMarkdownView(
                                  data: markdown,
                                  screenshot: true,
                                  colors: theme.colors,
                                ),
                                const SizedBox(height: 8),
                                const SizedBox(
                                  width: 200,
                                  height: 100,
                                  child: ShareImageNetworkImage(
                                    'https://mock.invalid/course.png',
                                    width: 200,
                                    height: 100,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(
          () => precacheImage(
            const AssetImage('assets/splash/brand_mark.png'),
            tester.element(find.byType(ShareImageCard)),
          ),
        );
        expect(find.byType(ShareImageNetworkImage), findsOneWidget);
        expect(find.textContaining('Sticker unavailable'), findsOneWidget);
        expect(find.textContaining('[:sticker:not-loaded:]'), findsNothing);
        final bytes = (await tester.runAsync(
          () => captureShareImageForTesting(key),
        ))!;
        final decoded = img.decodePng(bytes)!;
        expect(bytes, isNotEmpty);
        expect(decoded.width, 1125);
        expect(decoded.height, greaterThan(500));
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'share preview keeps a 375 logical pixel card at supported view widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      final cardKey = GlobalKey();
      final scaledTextKey = GlobalKey();
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigatorKey,
          theme: gfThemeData(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.5)),
            child: child!,
          ),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showShareImagePreview(
                    context,
                    fileName: 'test.png',
                    cardBuilder: (theme) => ShareImageCard(
                      key: cardKey,
                      theme: theme,
                      child: Builder(
                        key: scaledTextKey,
                        builder: (context) => Text(
                          'scale ${MediaQuery.textScalerOf(context).scale(100)}',
                        ),
                      ),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      for (final width in [320.0, 375.0, 430.0, 600.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pump();
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byKey(cardKey)).width, 375);
        expect(
          MediaQuery.textScalerOf(
            tester.element(find.byKey(scaledTextKey)),
          ).scale(100),
          100,
        );
        await navigatorKey.currentState!.maybePop();
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('short landscape keeps the share card and palette usable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(874, 356);
    tester.view.viewPadding = const FakeViewPadding(
      left: 62,
      right: 62,
      bottom: 20,
    );
    tester.view.padding = tester.view.viewPadding;
    addTearDown(tester.view.reset);
    final card = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showShareImagePreview(
                context,
                fileName: 'test.png',
                cardBuilder: (theme) => ShareImageCard(
                  key: card,
                  theme: theme,
                  child: const SizedBox(height: 650, child: Text('第一段')),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final preview = find
        .ancestor(
          of: find.byKey(card),
          matching: find.byType(SingleChildScrollView),
        )
        .first;
    expect(tester.getSize(preview).height, greaterThanOrEqualTo(160));
    // The preview still needs the reading width of a compact phone.
    expect(tester.getRect(find.byKey(card)).width, greaterThanOrEqualTo(310));
    expect(tester.getSize(find.byKey(card)).width, 375);
    final sand = find.byKey(const ValueKey('share-theme-sand'));
    expect(sand.hitTestable(), findsOneWidget);
    await tester.tap(sand);
    await tester.pumpAndSettle();
    expect(tester.widget<ShareImageCard>(find.byKey(card)).theme.id, 'sand');
    final start = tester.getTopLeft(find.byKey(card)).dy;
    await tester.drag(preview, const Offset(0, -130));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(card)).dy, lessThan(start - 40));
    expect(find.text('保存图片').hitTestable(), findsOneWidget);
    expect(tester.getSize(find.text('保存图片')).height, lessThan(30));
    expect(find.text('分享').hitTestable(), findsOneWidget);
    final boundary = find
        .ancestor(of: find.byKey(card), matching: find.byType(RepaintBoundary))
        .first;
    final key = tester.widget<RepaintBoundary>(boundary).key! as GlobalKey;
    final bytes = await tester.runAsync(() => captureShareImageForTesting(key));
    expect(img.decodePng(bytes!)!.width, 1125);
    tester.view.viewPadding = const FakeViewPadding(top: 62, bottom: 34);
    tester.view.padding = tester.view.viewPadding;
    tester.view.physicalSize = const Size(402, 874);
    await tester.pumpAndSettle();
    expect(tester.widget<ShareImageCard>(find.byKey(card)).theme.id, 'sand');
    expect(tester.getSize(preview).height, greaterThan(300));
    expect(tester.getSize(find.byKey(card)).width, 375);
  });

  for (final scale in [2.0, 3.1]) {
    testWidgets(
      'larger type leaves the preview and localized share actions reachable at $scale×',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(874, 356);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('de'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showShareImagePreview(
                    context,
                    fileName: 'test.png',
                    cardBuilder: (theme) => ShareImageCard(
                      theme: theme,
                      child: const SizedBox(height: 800),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final sand = find.byKey(const ValueKey('share-theme-sand'));
        final label = find.descendant(
          of: sand,
          matching: find.byType(RichText),
        );
        final paragraph = tester.renderObject<RenderParagraph>(label);
        expect(paragraph.didExceedMaxLines, isFalse);
        final preview = find
            .ancestor(
              of: find.byType(ShareImageCard),
              matching: find.byType(SingleChildScrollView),
            )
            .first;
        for (final size in const [
          Size(874, 356),
          Size(402, 874),
          Size(375, 480),
          Size(320, 514),
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(tester.getSize(preview).height, greaterThanOrEqualTo(120));
          for (final action in ['Bild speichern', 'Teilen']) {
            await Scrollable.ensureVisible(
              tester.element(find.text(action)),
              alignment: .5,
            );
            await tester.pumpAndSettle();
            expect(find.text(action).hitTestable(), findsOneWidget);
          }
          expect(find.byType(IconButton).hitTestable(), findsOneWidget);
        }
      },
    );
  }

  testWidgets('theme swatches show each palette accent and switch the card', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    addTearDown(tester.view.reset);
    final List<String> built = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showShareImagePreview(
                  context,
                  fileName: 'test.png',
                  cardBuilder: (theme) {
                    built.add(theme.id);
                    return ShareImageCard(
                      theme: theme,
                      child: const Text('card'),
                    );
                  },
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // 淡彩主题的 base100 只有 3.5% 着色，色卡必须显示主题主色才分得出来。
    final Finder sand = find.byKey(const ValueKey<String>('share-theme-sand'));
    final BoxDecoration face = tester
        .widgetList<DecoratedBox>(
          find.descendant(of: sand, matching: find.byType(DecoratedBox)),
        )
        .map((box) => box.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((d) => d.gradient != null);
    expect(face.gradient!.colors, contains(GfColors.light.warning));
    // 五个色卡同一行。
    final double row = tester.getCenter(sand).dy;
    for (final String id in <String>['paper', 'blue', 'mint', 'dark']) {
      expect(
        tester.getCenter(find.byKey(ValueKey<String>('share-theme-$id'))).dy,
        closeTo(row, .5),
      );
    }
    expect(tester.getSize(sand).height, greaterThanOrEqualTo(44));
    expect(
      tester.getSemantics(sand),
      matchesSemantics(
        label: '暖砂',
        isButton: true,
        hasSelectedState: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    await tester.tap(sand);
    await tester.pumpAndSettle();
    expect(built.last, 'sand');
    expect(
      tester.getSemantics(sand),
      matchesSemantics(
        label: '暖砂',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasEnabledState: true,
        isEnabled: true,
        hasTapAction: true,
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
