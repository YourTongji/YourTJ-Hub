import 'package:core/core.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/widgets/announcement_banner.dart';

TapGestureRecognizer? _linkRecognizer(InlineSpan span) {
  if (span is TextSpan && span.recognizer is TapGestureRecognizer) {
    return span.recognizer! as TapGestureRecognizer;
  }
  if (span is! TextSpan) return null;
  for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
    final TapGestureRecognizer? recognizer = _linkRecognizer(child);
    if (recognizer != null) return recognizer;
  }
  return null;
}

/// 点击正文里含 [label] 的链接（fwfh 把 `<a>` 渲染成带识别器的 TextSpan）。
void _tapLink(WidgetTester tester, String label) {
  final RichText rich = tester.widget<RichText>(
    find.byWidgetPredicate(
      (Widget widget) =>
          widget is RichText && widget.text.toPlainText().contains(label),
    ),
  );
  final TapGestureRecognizer? recognizer = _linkRecognizer(rich.text);
  expect(recognizer, isNotNull, reason: '$label should be tappable');
  final link =
      rich.text.getSpanForPosition(
            TextPosition(offset: rich.text.toPlainText().indexOf(label)),
          )
          as TextSpan;
  expect(link.style?.color, GfColors.light.primary);
  expect(
    link.style?.decoration?.contains(TextDecoration.underline),
    isNot(true),
  );
  recognizer!.onTap!();
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    AnnouncementPayload announcement, {
    Locale locale = const Locale('zh'),
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Column(
              children: [AnnouncementBanner(announcement: announcement)],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets(
    'reduced motion suppresses manual expansion and indicator motion',
    (tester) async {
      tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pump(
        tester,
        const AnnouncementPayload(
          enabled: true,
          html: '',
          items: [
            AnnouncementItemPayload(
              id: '1',
              title: 'First',
              html: '<p>First body</p>',
            ),
            AnnouncementItemPayload(
              id: '2',
              title: 'Second',
              html: '<p>Second body</p>',
            ),
          ],
        ),
      );
      expect(
        find.descendant(
          of: find.byType(AnnouncementBanner),
          matching: find.byType(AnimatedSize),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      final indicators = tester.widgetList<AnimatedContainer>(
        find.descendant(
          of: find.byType(AnnouncementBanner),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(indicators, isNotEmpty);
      expect(
        indicators.every((widget) => widget.duration == Duration.zero),
        isTrue,
      );
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('First'), findsOneWidget);
      await tester.tap(find.byKey(const Key('announcement-collapse-btn')));
      await tester.pump();
      final collapsed = find.byKey(const Key('announcement-collapsed-tap'));
      expect(collapsed.hitTestable(), findsOneWidget);
      await tester.tap(collapsed);
      await tester.pump();
      expect(find.text('First'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('announcement body is indented alongside a leading bell', (
    tester,
  ) async {
    await pump(
      tester,
      const AnnouncementPayload(
        enabled: true,
        html: '<p>Announcement body</p>',
      ),
    );
    final bell = find.byWidgetPredicate(
      (widget) => widget is GfSymbol && widget.name == 'bell',
    );
    expect(bell, findsOneWidget);
    expect(
      tester.getCenter(bell).dy,
      closeTo(tester.getCenter(find.text('公告')).dy, 1),
    );
    final text = find.text('Announcement body', findRichText: true).last;
    expect(
      tester.getTopLeft(text).dx,
      greaterThanOrEqualTo(tester.getTopRight(bell).dx + 10),
    );
  });

  testWidgets('HTML-only announcements display their body', (tester) async {
    await pump(
      tester,
      const AnnouncementPayload(
        enabled: true,
        html: '',
        items: [
          AnnouncementItemPayload(
            id: '1',
            title: '',
            html: '<p>欢迎来到 <strong>YourTJ</strong></p>',
          ),
        ],
      ),
    );
    expect(find.textContaining('欢迎来到', findRichText: true), findsWidgets);
  });
  testWidgets('announcement chrome follows the selected locale', (
    tester,
  ) async {
    await pump(
      tester,
      const AnnouncementPayload(
        enabled: true,
        html: '<p>System maintenance</p>',
      ),
      locale: const Locale('en'),
    );

    expect(find.text('Announcement'), findsOneWidget);
    expect(find.text('Collapse'), findsOneWidget);
  });
  testWidgets('legacy HTML announcements remain readable', (tester) async {
    await pump(
      tester,
      const AnnouncementPayload(enabled: true, html: '<p>选课提醒</p>'),
    );
    expect(find.text('选课提醒', findRichText: true), findsWidgets);
  });
  testWidgets('empty items do not leave a colored empty strip', (tester) async {
    await pump(
      tester,
      const AnnouncementPayload(
        enabled: true,
        html: '',
        items: [AnnouncementItemPayload(id: 'empty', title: '', html: '')],
      ),
    );
    expect(tester.getSize(find.byType(AnnouncementBanner)).height, 0);
  });
  testWidgets(
    'rotation uses refreshed items and stops for a single replacement',
    (tester) async {
      await pump(
        tester,
        const AnnouncementPayload(
          enabled: true,
          html: '',
          items: [
            AnnouncementItemPayload(
              id: '1',
              title: 'First',
              html: '<p>Body one</p>',
            ),
            AnnouncementItemPayload(
              id: '2',
              title: 'Second',
              html: '<p>Body two</p>',
            ),
          ],
        ),
      );
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Second'), findsOneWidget);
      await pump(
        tester,
        const AnnouncementPayload(
          enabled: true,
          html: '',
          items: [
            AnnouncementItemPayload(
              id: '3',
              title: 'Replacement',
              html: '<p>Updated body</p>',
            ),
          ],
        ),
      );
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('Replacement'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'large text grows the banner and disabled announcements stay hidden',
    (tester) async {
      const payload = AnnouncementPayload(
        enabled: true,
        html:
            '<p>A complete announcement with a link: <a href="/about">About YourTJ</a></p>',
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: const Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 320,
                    child: AnnouncementBanner(announcement: payload),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.getSize(find.byType(AnnouncementBanner)).height,
        greaterThan(38),
      );
      expect(
        find.textContaining('About YourTJ', findRichText: true),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
      await pump(tester, payload.copyWith(enabled: false));
      expect(tester.getSize(find.byType(AnnouncementBanner)).height, 0);
    },
  );

  testWidgets(
    'announcement can be collapsed to single-line ticker and re-expanded',
    (tester) async {
      await pump(
        tester,
        const AnnouncementPayload(
          enabled: true,
          html: '',
          items: [
            AnnouncementItemPayload(
              id: '1',
              title: '维护通知',
              html: '<p>今晚 22:00 进行系统维护</p>',
            ),
          ],
        ),
      );

      // Initial state: expanded
      expect(find.text('收起'), findsOneWidget);
      expect(find.text('今晚 22:00 进行系统维护', findRichText: true), findsWidgets);
      final expandedHeight = tester
          .getSize(find.byType(AnnouncementBanner))
          .height;

      // Tap collapse button
      await tester.tap(find.byKey(const Key('announcement-collapse-btn')));
      await tester.pumpAndSettle();

      // Collapsed state: compact snippet visible, full body hidden
      expect(find.text('收起'), findsNothing);
      expect(
        find.byKey(const Key('announcement-collapsed-tap')),
        findsOneWidget,
      );
      final collapsedHeight = tester
          .getSize(find.byType(AnnouncementBanner))
          .height;
      expect(collapsedHeight, lessThan(expandedHeight));

      // Tap collapsed ticker to re-expand
      await tester.tap(find.byKey(const Key('announcement-collapsed-tap')));
      await tester.pumpAndSettle();

      // Re-expanded
      expect(find.text('收起'), findsOneWidget);
      expect(find.text('今晚 22:00 进行系统维护', findRichText: true), findsWidgets);
    },
  );

  testWidgets(
    'announcement keeps collapsed state after scrolling out and back',
    (tester) async {
      const payload = AnnouncementPayload(
        enabled: true,
        html: '',
        items: [
          AnnouncementItemPayload(
            id: '1',
            title: '维护通知',
            html: '<p>今晚 22:00 进行系统维护</p>',
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ListView(
                children: const [
                  AnnouncementBanner(announcement: payload),
                  SizedBox(height: 720),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('announcement-collapse-btn')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('announcement-collapsed-tap')),
        findsOneWidget,
      );

      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('announcement-collapsed-tap')),
        findsOneWidget,
      );
      expect(find.text('收起'), findsNothing);
    },
  );

  testWidgets('collapsed state is shared across latest hot and popular tabs', (
    tester,
  ) async {
    const payload = AnnouncementPayload(
      enabled: true,
      html: '',
      items: [
        AnnouncementItemPayload(
          id: '1',
          title: '维护通知',
          html: '<p>今晚 22:00 进行系统维护</p>',
        ),
      ],
    );
    int selectedTab = 0;
    bool collapsed = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => ListView(
                children: [
                  for (int index = 0; index < 3; index++)
                    TextButton(
                      key: Key('announcement-tab-$index'),
                      onPressed: () => setState(() => selectedTab = index),
                      child: Text('$index'),
                    ),
                  AnnouncementBanner(
                    key: ValueKey<int>(selectedTab),
                    announcement: payload,
                    collapsed: collapsed,
                    onCollapsedChanged: (value) =>
                        setState(() => collapsed = value),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('announcement-collapse-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('announcement-collapsed-tap')), findsOneWidget);

    for (final int tab in [1, 2, 0]) {
      await tester.tap(find.byKey(Key('announcement-tab-$tab')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('announcement-collapsed-tap')),
        findsOneWidget,
        reason: 'tab $tab should use the shared collapsed state',
      );
      expect(find.text('收起'), findsNothing);
    }
  });

  for (final MapEntry<String, String> link in <String, String>{
    '${GfApiClient.defaultBaseUrl}/p/post/123': 'topic 123',
    '/topics/9': 'topic 9',
  }.entries) {
    testWidgets('announcement body link ${link.key} opens its in-app route', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(420, 900);
      addTearDown(tester.view.reset);
      final GoRouter router = GoRouter(
        initialLocation: '/',
        routes: [
          GoRoute(
            path: '/',
            builder: (BuildContext context, GoRouterState state) => Scaffold(
              body: AnnouncementBanner(
                announcement: AnnouncementPayload(
                  enabled: true,
                  html: '<p>公告正文 <a href="${link.key}">公告链接</a></p>',
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/p/:topicId',
            builder: (BuildContext context, GoRouterState state) => Scaffold(
              body: Text('topic ${state.pathParameters['topicId']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      _tapLink(tester, '公告链接');
      await tester.pumpAndSettle();
      expect(
        find.text(link.value),
        findsOneWidget,
        reason: '${link.key} should push its in-app route',
      );
      // 应用内跳转，不当成外链弹出确认层。
      expect(find.text('即将离开 YourTJ'), findsNothing);
    });
  }

  testWidgets('announcement body external links keep the confirmation layer', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: AnnouncementBanner(
              announcement: const AnnouncementPayload(
                enabled: true,
                html:
                    '<p>News <a href="https://example.com/doc">Details</a></p>',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    _tapLink(tester, 'Details');
    await tester.pumpAndSettle();
    expect(find.text('Leaving YourTJ'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'narrow announcements keep large text and page controls in the pane',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(
        tester,
        AnnouncementPayload(
          enabled: true,
          html: '',
          items: [
            for (var i = 1; i <= 16; i++)
              AnnouncementItemPayload(
                id: '$i',
                title: 'A campus notice $i',
                html: '<p>Notice $i</p>',
              ),
          ],
        ),
        locale: const Locale('en'),
      );
      expect(tester.takeException(), isNull);
      final prev = find.byKey(const Key('announcement-prev-btn'));
      final next = find.byKey(const Key('announcement-next-btn'));
      final collapse = find.byKey(const Key('announcement-collapse-btn'));
      for (final control in [
        prev,
        next,
        collapse,
        find.byKey(const Key('announcement-dot-0')),
      ]) {
        expect(tester.getSize(control).shortestSide, greaterThanOrEqualTo(44));
        expect(control.hitTestable(), findsOneWidget);
      }
      await tester.tap(prev);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('announcement-dot-15')).hitTestable(),
        findsOneWidget,
      );
      expect(
        find.textContaining('Notice 16', findRichText: true),
        findsWidgets,
      );
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.textContaining('Notice 1', findRichText: true), findsWidgets);
      await tester.tap(collapse);
      await tester.pumpAndSettle();
      final ticker = find.byKey(const Key('announcement-collapsed-tap'));
      expect(tester.getSize(ticker).height, greaterThanOrEqualTo(44));
      await tester.tap(ticker);
      await tester.pumpAndSettle();
      expect(collapse.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('fluid pill dots and prev/next chevrons switch announcements', (
    tester,
  ) async {
    await pump(
      tester,
      const AnnouncementPayload(
        enabled: true,
        html: '',
        items: [
          AnnouncementItemPayload(
            id: '1',
            title: 'First Notice',
            html: '<p>Content 1</p>',
          ),
          AnnouncementItemPayload(
            id: '2',
            title: 'Second Notice',
            html: '<p>Content 2</p>',
          ),
        ],
      ),
    );

    expect(find.text('First Notice'), findsOneWidget);
    expect(find.text('Second Notice'), findsNothing);

    // Tap second dot
    await tester.tap(find.byKey(const Key('announcement-dot-1')));
    await tester.pumpAndSettle();

    expect(find.text('Second Notice'), findsOneWidget);
    expect(find.text('First Notice'), findsNothing);

    // Tap prev button
    await tester.tap(find.byKey(const Key('announcement-prev-btn')));
    await tester.pumpAndSettle();

    expect(find.text('First Notice'), findsOneWidget);

    // Tap next button
    await tester.tap(find.byKey(const Key('announcement-next-btn')));
    await tester.pumpAndSettle();

    expect(find.text('Second Notice'), findsOneWidget);
  });
}
