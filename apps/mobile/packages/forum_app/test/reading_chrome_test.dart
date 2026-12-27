import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:core/core.dart';
import 'package:forum_app/src/navigation/reading_chrome.dart';
import 'package:forum_app/src/widgets/root_surface.dart';
import 'package:forum_app/src/widgets/topic_list.dart';
import 'package:forum_app/src/widgets/account_drawer.dart';
import 'package:forum_app/src/pages/schedule/scheduler_web_tip.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:ui_kit/ui_kit.dart';
import 'fixtures/page_fixtures.dart';
import 'fixtures/folded_duo.dart';

/// One [ChromeAlignedPage] whose scroll view, visibility and chrome state the
/// test flips directly, like a retained Home feed that swaps to a loader.
class _DetachingPage extends StatefulWidget {
  const _DetachingPage();

  @override
  State<_DetachingPage> createState() => _DetachingPageState();
}

class _DetachingPageState extends State<_DetachingPage> {
  bool scrollable = true;
  bool offstage = false;
  bool hidden = false;
  double topInset = 48;

  void set({
    bool? scrollable,
    bool? offstage,
    bool? hidden,
    double? topInset,
  }) => setState(() {
    this.topInset = topInset ?? this.topInset;
    this.scrollable = scrollable ?? this.scrollable;
    this.offstage = offstage ?? this.offstage;
    this.hidden = hidden ?? this.hidden;
  });

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: TickerMode(
      enabled: !offstage,
      child: ChromeAlignedPage(
        collapsedHeader: hidden ? topInset : 0,
        current: !offstage,
        child: scrollable
            ? ListView(
                padding: const EdgeInsets.only(top: 48),
                children: const [SizedBox(height: 2000)],
              )
            : const Text('loading'),
      ),
    ),
  );
}

void main() {
  testWidgets('measuring a second filter row synchronizes hidden root chrome', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        accountLayoutProvider.overrideWith(
          (_) async => LayoutPayload.fromJson(minimalLayoutJson()),
        ),
      ],
    );
    addTearDown(container.dispose);
    Future<void> pumpRoot(double toolbarHeight) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RootSurface(
              title: 'Feed',
              toolbar: const SizedBox.shrink(),
              toolbarHeight: toolbarHeight,
              body: (_, _) => Consumer(
                builder: (_, ref, _) => Text(
                  'offset ${ref.watch(readingChromeProvider).collapsedHeader}',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await pumpRoot(48);
    container.read(readingChromeProvider)
      ..update(200, 200)
      ..settle(200);
    await tester.pumpAndSettle();
    expect(find.text('offset 104.0'), findsOneWidget);
    await pumpRoot(92);
    expect(find.text('offset 148.0'), findsOneWidget);
  });

  test('hidden chrome realigns retained pages when filters arrive late', () {
    final chrome = ReadingChrome()..travel = 104;
    addTearDown(chrome.dispose);
    chrome
      ..update(200, 200)
      ..settle(200);
    expect(chrome.collapsedHeader, 104);
    int changes = 0;
    chrome.addListener(() => changes++);
    chrome.travel = 148;
    expect(chrome.collapsedHeader, 148);
    expect(chrome.reveal.value.navigation, 0);
    expect(changes, 1);
    chrome.travel = 148;
    expect(changes, 1);
  });

  test('filters stay pinned when a taller category row is measured', () {
    final chrome = ReadingChrome()..travel = 104;
    addTearDown(chrome.dispose);
    chrome
      ..begin()
      ..update(68, 68)
      ..settle(68);
    expect(chrome.collapsedHeader, kToolbarHeight);
    chrome.travel = 148;
    expect(chrome.reveal.value.value * chrome.travel, closeTo(92, .001));
    expect(chrome.reveal.value.navigation, 1);
    expect(chrome.collapsedHeader, kToolbarHeight);
    chrome.travel = kToolbarHeight;
    expect(chrome.reveal.value.value, 1);
    expect(chrome.collapsedHeader, 0);
  });

  testWidgets('root title stays centered and only avoids an overlapping HUD', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (size, top, rects) in const [
      (duoInnerPortraitSize, 0.0, [Rect.fromLTWH(550, 0, 110, 70)]),
      (duoInnerPortraitSize, 80.0, [Rect.fromLTWH(550, 0, 110, 70)]),
      // On ordinary phones UIKit reports the full-width status bar.
      (Size(402, 874), 62.0, [Rect.fromLTWH(0, 0, 402, 62)]),
    ]) {
      tester.view.physicalSize = size;
      tester.view.padding = FakeViewPadding(top: top);
      tester.view.viewPadding = FakeViewPadding(top: top);
      final metrics = FoldableLayoutMetrics.resolve(
        size: size,
        safeArea: EdgeInsets.only(top: top),
        nativeWindow: GfNativeWindowSnapshot(
          size: size,
          safeArea: EdgeInsets.only(top: top),
          userInterfaceIdiom: GfUserInterfaceIdiom.phone,
          occlusionRects: rects,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountLayoutProvider.overrideWith(
              (_) async => LayoutPayload.fromJson(minimalLayoutJson()),
            ),
          ],
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: FoldableLayoutScope(
              metrics: metrics,
              child: RootSurface(
                showLogo: true,
                actions: [
                  IconButton(onPressed: () {}, icon: const Icon(Icons.search)),
                ],
                body: (_, _) => const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byType(GfLogo)).dx,
        closeTo(size.width / 2, 1),
      );
      final search = tester.getRect(find.byIcon(Icons.search));
      expect(
        search.right,
        top == 0 ? lessThan(550) : greaterThan(size.width - 30),
      );
    }
  });

  testWidgets(
    'the full root toolbar shields content and intercepts stray taps',
    (tester) async {
      final boundary = GlobalKey();
      var taps = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountLayoutProvider.overrideWith(
              (_) async => LayoutPayload.fromJson(minimalLayoutJson()),
            ),
          ],
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(
              key: boundary,
              child: RootSurface(
                toolbarHeight: 96,
                toolbar: const SizedBox.expand(),
                body: (_, _) => GestureDetector(
                  onTap: () => taps++,
                  child: const ColoredBox(color: Colors.red),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      const point = Offset(100, 142);
      await tester.runAsync(() async {
        final box =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await box.toImage();
        final pixels = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        final offset = (point.dy.toInt() * image.width + point.dx.toInt()) * 4;
        image.dispose();
        expect(pixels.getUint8(offset + 1), greaterThan(220));
      });
      await tester.tapAt(point);
      expect(taps, 0);
      await tester.tapAt(const Offset(100, 155));
      expect(taps, 1);
    },
  );

  testWidgets('an empty feed still supports pull to refresh', (tester) async {
    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: RefreshIndicator(
            onRefresh: () async {
              refreshed++;
            },
            child: ProviderScope(
              child: GfTopicList(
                loading: false,
                topics: const [],
                hasMore: false,
                onLoadMore: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.drag(find.text('暂无话题'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(refreshed, 1);
  });
  testWidgets('reading controls move without changing the content viewport', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        accountLayoutProvider.overrideWith(
          (_) async => LayoutPayload.fromJson(minimalLayoutJson()),
        ),
      ],
    );
    addTearDown(container.dispose);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.padding = FakeViewPadding(top: 62);
    addTearDown(tester.view.resetPadding);
    final boundary = GlobalKey();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AccountDrawerLayer(
            key: accountDrawerLayerKey,
            onChanged: (open) {
              if (open) container.read(readingChromeProvider).show();
            },
            child: RepaintBoundary(
              key: boundary,
              child: RootSurface(
                title: 'YourTJ',
                showLogo: true,
                onAction: () {},
                body: (top, bottom) => ListView(
                  controller: scroll,
                  padding: EdgeInsets.only(top: top, bottom: bottom),
                  children: List.generate(
                    30,
                    (i) => SizedBox(height: 60, child: Text('row $i')),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    scroll.jumpTo(120);
    await tester.pump();
    final position = tester.getTopLeft(find.text('row 4'));
    final viewport = scroll.position.viewportDimension;
    // Mid-gesture the header tracks the finger instead of waiting.
    final logo = tester.getTopLeft(find.byType(GfLogo)).dy;
    container.read(readingChromeProvider).update(32, 120);
    await tester.pump();
    // The header leaves 1:1 with the content under the finger.
    expect(tester.getTopLeft(find.byType(GfLogo)).dy, closeTo(logo - 32, 1));
    expect(tester.getTopLeft(find.text('row 4')), position);
    container.read(readingChromeProvider)
      ..update(40, 120)
      ..settle(120);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('row 4')), position);
    expect(scroll.offset, 120);
    expect(scroll.position.viewportDimension, viewport);
    await tester.runAsync(() async {
      final image =
          await (boundary.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final pixels = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      var ink = 0;
      for (var y = 0; y < 62; y++) {
        for (var x = 0; x < image.width; x++) {
          final index = (y * image.width + x) * 4;
          if (pixels.getUint8(index) < 200 &&
              pixels.getUint8(index + 1) < 200 &&
              pixels.getUint8(index + 2) < 200) {
            ink++;
          }
        }
      }
      image.dispose();
      expect(
        ink,
        0,
        reason: 'hidden toolbar must not paint in the system safe area',
      );
    });

    container.read(readingChromeProvider).show();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('我的'));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
  });
  testWidgets('scheduler tip exposes the full public web destination', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SchedulerWebTip(onOpen: () => opened = true)),
      ),
    );
    expect(fullSchedulerUri.toString(), 'https://f.yourtj.de/schedule');
    expect(fullSchedulerUri.userInfo, isEmpty);
    await tester.tap(find.byType(GfButton));
    expect(opened, isTrue);
  });
  testWidgets('a retained tab matches full and title-only collapses', (
    tester,
  ) async {
    await tester.pumpWidget(const _DetachingPage());
    await tester.pumpAndSettle();
    final page = tester.state<_DetachingPageState>(find.byType(_DetachingPage));
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    position.jumpTo(12);
    await tester.pumpAndSettle();
    page.set(offstage: true, hidden: true, topInset: 152);
    await tester.pumpAndSettle();
    expect(position.pixels, 152);
    page.set(topInset: 56);
    await tester.pumpAndSettle();
    expect(position.pixels, 56);
    page.set(hidden: false);
    await tester.pumpAndSettle();
    expect(position.pixels, 12);
  });

  testWidgets('a page whose scroll view was replaced is left alone', (
    tester,
  ) async {
    await tester.pumpWidget(const _DetachingPage());
    await tester.pumpAndSettle();
    final page = tester.state<_DetachingPageState>(find.byType(_DetachingPage));

    // Align path: the feed swaps to a loader, then goes off screen hidden.
    page.set(scrollable: false);
    await tester.pumpAndSettle();
    page.set(offstage: true, hidden: true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Restore path: aligned off screen, then replaced before chrome returns.
    page.set(scrollable: true, offstage: false, hidden: false);
    await tester.pumpAndSettle();
    page.set(offstage: true, hidden: true);
    await tester.pumpAndSettle();
    page.set(scrollable: false);
    await tester.pumpAndSettle();
    page.set(hidden: false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // A new scroll view is picked up and aligned again.
    page.set(scrollable: true, hidden: true);
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
      48,
    );
  });
  test('chrome follows the finger and settles in the last direction', () {
    final chrome = ReadingChrome();
    addTearDown(chrome.dispose);
    chrome.update(16, 200);
    expect(chrome.reveal.value.value, .75);
    expect(chrome.reveal.value.animate, isFalse);
    expect(chrome.hidden, isFalse);
    chrome.update(24, 224);
    expect(chrome.reveal.value.value, .375);
    expect(chrome.hidden, isTrue);
    chrome.settle(224);
    expect(chrome.reveal.value.value, 0);
    expect(chrome.reveal.value.animate, isTrue);
    // Any upward travel pulls chrome back immediately.
    chrome.update(-16, 208);
    expect(chrome.reveal.value.value, .25);
    chrome.settle(208);
    expect(chrome.reveal.value.value, 1);
    expect(chrome.hidden, isFalse);
  });
  test('settling follows the gesture, not a release jitter', () {
    final chrome = ReadingChrome()..travel = 120;
    addTearDown(chrome.dispose);
    chrome.begin();
    chrome.update(90, 400);
    // A tiny upward jitter just before release.
    chrome.update(-2, 398);
    chrome.settle(398);
    expect(chrome.reveal.value.value, 0);
    chrome.begin();
    chrome.update(-40, 358);
    chrome.update(1, 359);
    chrome.settle(359);
    expect(chrome.reveal.value.value, 1);
    // A fling decides by its velocity.
    chrome.begin();
    chrome.update(30, 389);
    chrome.update(-10, 379);
    chrome.settle(379, velocity: 1500);
    expect(chrome.reveal.value.value, 0);
  });
  test('a short feed drag parks a complete filter row below the safe area', () {
    final chrome = ReadingChrome()..travel = 152;
    addTearDown(chrome.dispose);
    chrome
      ..begin()
      ..update(116, 116)
      ..settle(116);
    expect(chrome.reveal.value.value * chrome.travel, closeTo(96, .01));
    expect(chrome.reveal.value.navigation, 1);
    expect(chrome.hidden, isFalse);
    chrome
      ..begin()
      ..update(-14, 102)
      ..settle(102);
    expect(chrome.reveal.value.value, 1);
    chrome
      ..begin()
      ..update(24, 24)
      ..settle(24);
    expect(chrome.reveal.value.value, 1);
  });

  test('returning from bottom overscroll never pulls controls back', () {
    final chrome = ReadingChrome();
    addTearDown(chrome.dispose);
    chrome
      ..begin()
      ..update(180, 400, maxScrollExtent: 400)
      ..update(40, 440, maxScrollExtent: 400)
      ..update(-40, 400, maxScrollExtent: 400);
    expect(chrome.reveal.value.value, 0);
    chrome.settle(400);
    expect(chrome.reveal.value.value, 0);
  });

  test('the top keeps chrome attached; bounce and locks are ignored', () {
    final chrome = ReadingChrome();
    addTearDown(chrome.dispose);
    chrome.update(32, 32);
    expect(chrome.reveal.value.value, .5);
    chrome.settle(32);
    expect(chrome.reveal.value.value, 1);
    chrome.update(200, 400);
    expect(chrome.hidden, isTrue);
    chrome.update(-30, 1030, maxScrollExtent: 1000);
    expect(chrome.reveal.value.value, 0);
    chrome.update(-80, -20);
    expect(chrome.hidden, isFalse);
    chrome.update(100, 200, locked: true);
    expect(chrome.reveal.value.value, 1);
    chrome.update(64, 264);
    expect(chrome.hidden, isTrue);
    chrome.show();
    expect(chrome.hidden, isFalse);
  });
}
