import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/updates/preview_status.dart';
import 'package:forum_app/src/widgets/app_system_ui_overlay.dart';
import 'package:forum_app/src/widgets/stickers/sticker_preview.dart';
import 'package:image/image.dart' as img;
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/folded_duo.dart';

void main() {
  void usePhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = const FakeViewPadding(top: 62, bottom: 34);
    tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
    addTearDown(tester.view.reset);
  }

  for (final preview in [false, true]) {
    testWidgets(
      'Duo image preview restores status contrast (banner: $preview)',
      (tester) async {
        tester.view.physicalSize = duoCoverSize;
        tester.view.devicePixelRatio = 1;
        tester.view.viewPadding = const FakeViewPadding(right: 84, bottom: 34);
        tester.view.padding = tester.view.viewPadding;
        addTearDown(tester.view.reset);
        final navigator = GlobalKey<NavigatorState>();
        final image = MemoryImage(
          img.encodePng(img.Image(width: 8, height: 8)),
        );
        await tester.pumpWidget(
          GfMediaScope(
            identity: image,
            factory:
                (
                  _, {
                  int? width,
                  int? height,
                  Set<String>? allowedOrigins,
                  ResizeImagePolicy policy = ResizeImagePolicy.exact,
                }) => image,
            child: MaterialApp(
              navigatorKey: navigator,
              theme: gfThemeData(Brightness.light),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => AppSystemUiOverlay(
                child: preview
                    ? PreviewStatusHost(
                        fetchStatus: () async => null,
                        child: child!,
                      )
                    : child!,
              ),
              home: const Scaffold(body: Text('Feed')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        void expectStatus(Brightness brightness) {
          expect(SystemChrome.latestStyle!.statusBarBrightness, brightness);
          // Darken only the notice, never the theme of the navigation stack.
          expect(
            Theme.of(navigator.currentContext!).brightness,
            Brightness.light,
          );
          if (preview) {
            final banner = find.byKey(const Key('preview-status-toggle'));
            final bannerColor = Material.of(tester.element(banner)).color!;
            expect(
              ThemeData.estimateBrightnessForColor(bannerColor),
              brightness,
            );
          }
        }

        expectStatus(Brightness.light);
        await tester.runAsync(
          () => precacheImage(image, navigator.currentContext!),
        );
        unawaited(
          showStickerPreview(
            navigator.currentContext!,
            'https://example.com/sticker.png',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(GfImageViewer), findsOneWidget);
        expectStatus(Brightness.dark);
        // A translucent dialog leaves the image behind the system indicators.
        unawaited(
          showDialog<void>(
            context: navigator.currentContext!,
            builder: (_) => const AlertDialog(title: Text('Image details')),
          ),
        );
        await tester.pumpAndSettle();
        expectStatus(Brightness.dark);
        navigator.currentState!.pop();
        await tester.pumpAndSettle();

        // An opaque route can cover the still-mounted viewer.
        unawaited(
          navigator.currentState!.push<void>(
            MaterialPageRoute(
              builder: (_) => const Scaffold(body: Text('Other')),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expectStatus(Brightness.light);
        navigator.currentState!.pop();
        await tester.pumpAndSettle();
        expectStatus(Brightness.dark);

        // On the inner portrait display the status icons are above the app.
        // The development banner must match the viewer under the system glyphs.
        tester.view.physicalSize = duoInnerPortraitSize;
        tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
          top: 82,
          bottom: 34,
        );
        await tester.pumpAndSettle();
        expectStatus(Brightness.dark);
        tester.view.physicalSize = duoCoverLandscapeSize;
        tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
          left: 84,
          bottom: 34,
        );
        await tester.pumpAndSettle();
        expectStatus(Brightness.dark);
        navigator.currentState!.pop();
        await tester.pumpAndSettle();
        expectStatus(Brightness.light);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  for (final appBar in [false, true]) {
    testWidgets(
      'a light route restores dark status icons after popping ${appBar ? 'an AppBar' : 'a cover region'}',
      (tester) async {
        usePhoneViewport(tester);
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            theme: ThemeData.light(),
            builder: (_, child) => AppSystemUiOverlay(child: child!),
            home: const Scaffold(body: Text('Home')),
          ),
        );
        expect(
          SystemChrome.latestStyle!.statusBarIconBrightness,
          Brightness.dark,
        );
        expect(SystemChrome.latestStyle!.statusBarBrightness, Brightness.light);

        unawaited(
          navigator.currentState!.push<void>(
            MaterialPageRoute<void>(
              builder: (_) => appBar
                  ? Scaffold(
                      appBar: AppBar(
                        systemOverlayStyle: SystemUiOverlayStyle.light,
                        title: const Text('Cover'),
                      ),
                    )
                  : const AnnotatedRegion<SystemUiOverlayStyle>(
                      value: SystemUiOverlayStyle.light,
                      child: Scaffold(body: Text('Cover')),
                    ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          SystemChrome.latestStyle!.statusBarIconBrightness,
          Brightness.light,
        );
        expect(SystemChrome.latestStyle!.statusBarBrightness, Brightness.dark);

        navigator.currentState!.pop();
        await tester.pumpAndSettle();
        expect(find.text('Home'), findsOneWidget);
        expect(
          SystemChrome.latestStyle!.statusBarIconBrightness,
          Brightness.dark,
        );
        expect(SystemChrome.latestStyle!.statusBarBrightness, Brightness.light);
      },
    );
  }

  testWidgets(
    'plain routes use white status icons in dark mode and follow theme changes',
    (tester) async {
      usePhoneViewport(tester);
      final mode = ValueNotifier(ThemeMode.dark);
      addTearDown(mode.dispose);
      await tester.pumpWidget(
        ValueListenableBuilder<ThemeMode>(
          valueListenable: mode,
          builder: (_, value, _) => MaterialApp(
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            themeMode: value,
            builder: (_, child) => AppSystemUiOverlay(child: child!),
            home: const Scaffold(body: Text('Home')),
          ),
        ),
      );
      expect(
        SystemChrome.latestStyle!.statusBarIconBrightness,
        Brightness.light,
      );
      expect(SystemChrome.latestStyle!.statusBarBrightness, Brightness.dark);
      expect(
        SystemChrome.latestStyle!.systemNavigationBarIconBrightness,
        Brightness.light,
      );
      expect(
        SystemChrome.latestStyle!.systemNavigationBarColor,
        Colors.transparent,
      );

      mode.value = ThemeMode.light;
      await tester.pumpAndSettle();
      expect(
        SystemChrome.latestStyle!.statusBarIconBrightness,
        Brightness.dark,
      );
      expect(SystemChrome.latestStyle!.statusBarBrightness, Brightness.light);
      expect(
        SystemChrome.latestStyle!.systemNavigationBarIconBrightness,
        Brightness.dark,
      );
      expect(
        SystemChrome.latestStyle!.systemNavigationBarDividerColor,
        Colors.transparent,
      );
    },
  );

  testWidgets('a local navigation-bar region wins and restores on return', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        theme: ThemeData.light(),
        builder: (_, child) => AppSystemUiOverlay(child: child!),
        home: const Scaffold(body: Text('Home')),
      ),
    );
    unawaited(
      navigator.currentState!.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              systemNavigationBarColor: Colors.indigo,
              systemNavigationBarIconBrightness: Brightness.light,
            ),
            child: Scaffold(body: Text('Local')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(SystemChrome.latestStyle!.systemNavigationBarColor, Colors.indigo);
    expect(
      SystemChrome.latestStyle!.systemNavigationBarIconBrightness,
      Brightness.light,
    );
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(
      SystemChrome.latestStyle!.systemNavigationBarColor,
      Colors.transparent,
    );
    expect(
      SystemChrome.latestStyle!.systemNavigationBarIconBrightness,
      Brightness.dark,
    );
  });
}
