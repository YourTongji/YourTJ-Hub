import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/info/site_info_page.dart';
import 'package:forum_app/src/providers.dart';
import 'fixtures/page_fixtures.dart';
import 'pages_smoke_test.dart' show MemoryTokenStorage;

class _Pages extends PageRepository {
  _Pages(super.client, this.kind, this.props);
  final SiteInfoKind kind;
  final Map<String, dynamic> props;
  final paths = <String>[];
  bool fail = false;
  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    paths.add(path);
    if (fail) throw StateError('offline');
    return PagePayload.fromJson({
      'component': '${kind.name}.index',
      'props': props,
      'meta': {'title': kind.name},
      'layout': minimalLayoutJson(),
      'url': path,
      'version': '1.0',
    });
  }
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    _Pages pages,
    GfApiClient client,
  ) async {
    final container = ProviderContainer(
      overrides: [
        pageRepositoryProvider.overrideWithValue(pages),
        apiClientProvider.overrideWithValue(client),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SiteInfoPage(kind: pages.kind),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  GfApiClient client() => GfApiClient(
    dio: Dio(),
    tokenStorage: MemoryTokenStorage(),
    baseUrl: 'https://example.test',
  );

  for (final scale in [0.8, 1.0, 1.5, 2.0]) {
    testWidgets('site directory keeps scaled 900px boundary at $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final threshold = 900 * (scale < 1 ? 1.0 : scale);
      tester.view.physicalSize = Size(threshold - 1, 900);
      final api = client();
      final pages = _Pages(api, SiteInfoKind.privacy, {
        'enabled': true,
        'contentHtml': '<p>Privacy content</p>',
      });
      await pump(tester, pages, api);
      expect(find.byKey(const ValueKey('site-info-directory')), findsNothing);
      final requests = pages.paths.length;
      tester.view.physicalSize = Size(threshold, 900);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('site-info-directory')), findsOneWidget);
      expect(find.text('Privacy content', findRichText: true), findsOneWidget);
      expect(pages.paths.length, requests);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('wide about page keeps its directory beside bundled disclosure', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const SiteInfoIndexPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('site-info-directory')), findsOneWidget);
    expect(find.byKey(const ValueKey('site-info-content')), findsOneWidget);
    expect(find.textContaining('umi.yourtj.de'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide policy page keeps the directory beside readable content', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = client();
    await pump(
      tester,
      _Pages(api, SiteInfoKind.privacy, {
        'enabled': true,
        'contentHtml': '<h2>Your privacy</h2><p>Only necessary data.</p>',
      }),
      api,
    );
    expect(find.byKey(const ValueKey('site-info-directory')), findsOneWidget);
    expect(find.byKey(const ValueKey('site-info-content')), findsOneWidget);
    expect(find.text('Your privacy', findRichText: true), findsOneWidget);
    expect(
      find.byKey(const ValueKey('site-info-kind-privacy')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'privacy policy uses privacy payload and refuses executable links',
    (tester) async {
      final api = client();
      final pages = _Pages(api, SiteInfoKind.privacy, {
        'enabled': true,
        'contentHtml': '<h2>Your privacy</h2><p>Only necessary data.</p>',
      });
      await pump(tester, pages, api);
      expect(pages.paths, ['/privacy']);
      expect(find.text('Your privacy', findRichText: true), findsOneWidget);
      final html = tester.widget<HtmlWidget>(find.byType(HtmlWidget));
      expect(await html.onTapUrl!('javascript:alert(1)'), isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('policy links use the theme colour without an underline', (
    tester,
  ) async {
    const label = 'Contact the privacy team';
    final api = client();
    await pump(
      tester,
      _Pages(api, SiteInfoKind.privacy, {
        'enabled': true,
        'contentHtml':
            '<p><a href="https://example.test/contact">$label</a></p>',
      }),
      api,
    );
    final rich = tester.widget<RichText>(
      find.byWidgetPredicate(
        (widget) => widget is RichText && widget.text.toPlainText() == label,
      ),
    );
    final link =
        rich.text.getSpanForPosition(const TextPosition(offset: 0)) as TextSpan;
    expect(link.style?.color, GfColors.light.primary);
    expect(
      link.style?.decoration?.contains(TextDecoration.underline),
      isNot(true),
    );
  });

  testWidgets('disabled policy does not expose stale stored HTML', (
    tester,
  ) async {
    final api = client();
    await pump(
      tester,
      _Pages(api, SiteInfoKind.terms, {
        'enabled': false,
        'contentHtml': '<p>Not published</p>',
      }),
      api,
    );
    expect(find.text('No public content yet'), findsOneWidget);
    expect(find.text('Not published'), findsNothing);
  });

  for (final language in ['en', 'zh', 'ja', 'de']) {
    for (final offline in [false, true]) {
      testWidgets(
        'analytics disclosure is available in $language when policy is ${offline ? 'offline' : 'disabled'}',
        (tester) async {
          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final api = client();
          final pages = _Pages(api, SiteInfoKind.privacy, {
            'enabled': false,
            'contentHtml': '<p>Stale policy</p>',
          })..fail = offline;
          final router = GoRouter(
            initialLocation: '/privacy',
            routes: [
              GoRoute(
                path: '/about',
                builder: (_, _) => const SiteInfoIndexPage(),
              ),
              GoRoute(
                path: '/privacy',
                builder: (_, _) =>
                    const SiteInfoPage(kind: SiteInfoKind.privacy),
              ),
            ],
          );
          addTearDown(router.dispose);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                pageRepositoryProvider.overrideWithValue(pages),
                apiClientProvider.overrideWithValue(api),
              ],
              child: MaterialApp.router(
                routerConfig: router,
                theme: gfThemeData(Brightness.light),
                locale: Locale(language),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(pages.paths, ['/privacy']);
          expect(find.text('Stale policy'), findsNothing);
          router.go('/about');
          await tester.pumpAndSettle();
          final disclosure = find.byKey(
            const ValueKey('visitor-analytics-disclosure'),
          );
          for (var attempt = 0; attempt < 10; attempt++) {
            if (disclosure.evaluate().isNotEmpty &&
                tester.getRect(disclosure).center.dy <= 640) {
              break;
            }
            await tester.drag(
              find.byKey(const ValueKey('site-info-directory')),
              const Offset(0, -200),
            );
            await tester.pumpAndSettle();
          }
          expect(
            tester.getRect(disclosure).center.dy,
            inInclusiveRange(0, 640),
          );
          await tester.tap(disclosure);
          await tester.pumpAndSettle();
          expect(find.textContaining('umi.yourtj.de'), findsOneWidget);
          expect(find.textContaining('f.yourtj.de'), findsOneWidget);
          expect(find.byType(Switch), findsNothing);
          expect(pages.paths, ['/privacy']);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('links recover from an error and preserve group descriptions', (
    tester,
  ) async {
    final api = client();
    final pages = _Pages(api, SiteInfoKind.links, {
      'totalCount': 1,
      'groups': [
        {
          'name': 'Campus tools',
          'emoji': '',
          'color': '',
          'links': [
            {
              'name': 'Library',
              'desc': 'Books and opening hours',
              'url': 'https://library.example.test',
              'logoUrl': '',
            },
          ],
        },
      ],
    })..fail = true;
    await pump(tester, pages, api);
    expect(find.text('Failed to load'), findsOneWidget);
    pages.fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(pages.paths, ['/links', '/links']);
    expect(find.text('Books and opening hours'), findsOneWidget);
  });
}
