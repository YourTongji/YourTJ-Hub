import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/navigation/reading_window.dart';
import 'package:forum_app/src/navigation/window_reserved_regions.dart';
import 'package:forum_app/src/offline/drift_cache.dart';
import 'package:forum_app/src/pages/home/home_page.dart';
import 'package:forum_app/src/pages/topic/topic_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/router.dart';
import 'package:forum_app/src/theme/glass_preferences_provider.dart';
import 'package:forum_app/src/widgets/account_drawer.dart';
import 'package:forum_app/src/widgets/topic_list.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';
// ignore: depend_on_referenced_packages
import 'package:visibility_detector/visibility_detector.dart';

import 'fixtures/folded_duo.dart';
import 'fixtures/page_fixtures.dart';

class _MemTokens implements TokenStorage {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String value) async {}
  @override
  Future<void> clear() async {}
}

class _NoopCache implements OfflineTopicCache {
  @override
  Future<void> put(int id, Map<String, dynamic> payload) async {}
  @override
  Future<PagePayload?> get(int id) async => null;
  @override
  Future<void> clear() async {}
  @override
  Future<void> close() async {}
}

class _DuoForumPages extends PageRepository {
  _DuoForumPages({this.pins = 0})
    : super(
        GfApiClient(
          dio: Dio(),
          tokenStorage: _MemTokens(),
          baseUrl: 'http://fake',
        ),
      );

  final int pins;
  final List<String> calls = <String>[];

  PagePayload _homePayload() {
    final data = homePayloadJson();
    final props = data['props'] as Map<String, dynamic>;
    final first = (props['topics'] as List).first as Map<String, dynamic>;
    props['topics'] = [
      for (int i = 0; i < pins; i++)
        {
          ...first,
          'id': 900 + i,
          'title': '置顶帖 ${i + 1}',
          'description': '置顶摘要 ${i + 1}',
          'url': '/p/post/${900 + i}',
          'pinWeight': 10 - i,
        },
      for (int i = 0; i < 6; i++)
        {
          ...first,
          'id': 200 + i,
          'title': '同济广场话题 $i',
          'description': '广场摘要 $i',
          'url': '/p/post/${200 + i}',
          'pinWeight': 0,
        },
    ];
    return parsePayload(data);
  }

  PagePayload _categoryPayload() {
    final data = homePayloadJson();
    data['component'] = PageComponent.category;
    final props = data['props'] as Map<String, dynamic>;
    final first = (props['topics'] as List).first as Map<String, dynamic>;
    props.remove('announcement');
    props['sort'] = 'latest';
    props['category'] = {
      'id': 7,
      'name': '校园生活',
      'description': '同济生活互助区',
      'icon': '',
      'color': '#0b5cab',
      'url': '/c/life/7',
    };
    props['topics'] = [
      for (int i = 0; i < 4; i++)
        {
          ...first,
          'id': 300 + i,
          'title': '分类话题 $i',
          'description': '分类摘要 $i',
          'url': '/p/post/${300 + i}',
          'pinWeight': 0,
        },
    ];
    return parsePayload(data);
  }

  PagePayload _topicPayload(int id) {
    final data = topicDetailPayloadJson();
    final props = data['props'] as Map<String, dynamic>;
    (props['topic'] as Map<String, dynamic>)['id'] = id;
    (props['topic'] as Map<String, dynamic>)['title'] = '详情标题 #$id';
    final posts = (props['postStream'] as Map<String, dynamic>)['posts']
        as List<dynamic>;
    (posts.first as Map<String, dynamic>)['topicId'] = id;
    (posts.first as Map<String, dynamic>)['content'] = '嵌入式详情正文 #$id';
    return parsePayload(data);
  }

  @override
  Future<PagePayload> home({String sort = '', Object? cancelToken}) async {
    calls.add('home:$sort');
    return _homePayload();
  }

  @override
  Future<PagePayload> category(
    String slug,
    int categoryId, {
    String sort = '',
  }) async {
    calls.add('category:$slug/$categoryId:$sort');
    return _categoryPayload();
  }

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    calls.add('fetch:$path');
    final RegExpMatch? match = RegExp(r'/p/post/(\d+)').firstMatch(path);
    if (match != null) {
      return _topicPayload(int.parse(match.group(1)!));
    }
    if (path.startsWith('/c/')) return _categoryPayload();
    return _homePayload();
  }
}

Widget _wrapApp({
  Key? scopeKey,
  required GoRouter router,
  required _DuoForumPages pages,
  GfVerticalBarEdge? railEdgeOverride,
}) {
  return ProviderScope(
    key: scopeKey,
    overrides: [
      pageRepositoryProvider.overrideWithValue(pages),
      currentUserProvider.overrideWith((_) async => null),
      tokenStorageProvider.overrideWithValue(_MemTokens()),
      offlineTopicCacheProvider.overrideWithValue(_NoopCache()),
      accountLayoutProvider.overrideWith((_) async => pages._homePayload().layout),
      if (railEdgeOverride != null)
        railEdgeOverrideProvider.overrideWith(
          () => _FixedRailEdgeNotifier(railEdgeOverride),
        ),
    ],
    child: MaterialApp.router(
      theme: gfThemeData(Brightness.light),
      routerConfig: router,
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => AppFoldableGlassScope(child: child!),
    ),
  );
}

class _FixedRailEdgeNotifier extends RailEdgeOverrideNotifier {
  _FixedRailEdgeNotifier(this._edge);
  final GfVerticalBarEdge _edge;

  @override
  GfVerticalBarEdge? build() => _edge;
}

void _expectTopicPrompt(WidgetTester tester, String key) {
  final empty = find.byKey(ValueKey(key));
  expect(empty, findsOneWidget);
  final label = tester.widget<RichText>(
    find.descendant(of: empty, matching: find.byType(RichText)),
  );
  expect(label.text.style?.decoration, isNot(TextDecoration.underline));
  expect(label.text.toPlainText(), '选择一个话题，查看正文和回复');
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  testWidgets(
    'GfShell adapts across all 5 Duo postures and supports left-hand rail mirror',
    (tester) async {
      final pages = _DuoForumPages();
      final router = GoRouter(
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => GfShell(navigationShell: shell),
            branches: [
              for (final path in ['/', '/campus', '/notifications', '/messages'])
                StatefulShellBranch(
                  routes: [
                    GoRoute(
                      path: path,
                      builder: (_, _) => Scaffold(
                        body: Center(child: Text('tab:$path')),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // 1. CompactSlab (390x844): classic bottom navigation.
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(_wrapApp(router: router, pages: pages));
      await tester.pumpAndSettle();
      expect(find.byType(GfBottomNavigation), findsOneWidget);
      expect(find.byType(GfSideThumbRail), findsNothing);

      // 2. DuoCover (466x678): compact floating glass dock.
      tester.view.physicalSize = duoCoverSize;
      await tester.pumpAndSettle();
      expect(find.byType(GfFloatingTabDock), findsOneWidget);
      expect(find.byType(GfSideThumbRail), findsNothing);

      // 3. DuoInnerPortrait (669x951): ergonomic bottom floating dock.
      tester.view.physicalSize = duoInnerPortraitSize;
      await tester.pumpAndSettle();
      expect(find.byType(GfFloatingTabDock), findsOneWidget);
      final edge = find.ancestor(
        of: find.byType(GfFloatingTabDock),
        matching: find.byType(GfScrollEdgeBlur),
      );
      expect(edge, findsOneWidget);
      final protection = tester.widget<GfScrollEdgeBlur>(edge);
      expect(protection.edge, GfScrollEdgePosition.bottom);
      expect(protection.style, GfScrollEdgeStyle.soft);
      final dock = find.byType(GfFloatingTabDock);
      final filters = find.byType(BackdropFilter);
      expect(
        find.descendant(of: edge, matching: filters).evaluate().length,
        find.descendant(of: dock, matching: filters).evaluate().length,
        reason: 'Only the dock needs a backdrop filter',
      );
      expect(tester.getRect(edge).top, tester.getRect(dock).top);
      expect(find.byType(GfSideThumbRail), findsNothing);

      // 4. DuoInnerLandscape (951x669): right-edge vertical GfSideThumbRail.
      tester.view.physicalSize = duoLandscapeSize;
      await tester.pumpAndSettle();
      final railFinder = find.byType(GfSideThumbRail);
      expect(railFinder, findsOneWidget);
      expect(tester.getRect(railFinder).right, greaterThan(900));

      // 5. LargeTablet (1200x900): extended left ReadingNavigationRail sidebar.
      tester.view.physicalSize = const Size(1200, 900);
      await tester.pumpAndSettle();
      expect(find.byType(GfSideThumbRail), findsNothing);
      expect(find.byType(ReadingNavigationRail), findsOneWidget);

      // Left-hand rail mirror override on DuoInnerLandscape (951x669).
      tester.view.physicalSize = duoLandscapeSize;
      final leftRouter = GoRouter(
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => GfShell(navigationShell: shell),
            branches: [
              for (final path in ['/', '/campus', '/notifications', '/messages'])
                StatefulShellBranch(
                  routes: [
                    GoRoute(
                      path: path,
                      builder: (_, _) => Scaffold(
                        body: Center(child: Text('tab:$path')),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      );
      addTearDown(leftRouter.dispose);
      await tester.pumpWidget(
        _wrapApp(
          scopeKey: UniqueKey(),
          router: leftRouter,
          pages: pages,
          railEdgeOverride: GfVerticalBarEdge.leading,
        ),
      );
      await tester.pumpAndSettle();
      final mirroredRail = find.byType(GfSideThumbRail);
      expect(mirroredRail, findsOneWidget);
      expect(tester.getRect(mirroredRail).left, lessThan(40));
    },
  );

  testWidgets(
    'HomePage uses 35.5/55/9.5 split on DuoInnerLandscape, selects topic inline, and preserves it when folding down',
    (tester) async {
      final pages = _DuoForumPages(pins: 2);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const ReadingWindow(
              enableDuoAdaptiveShell: true,
              maxContentWidth: 1120,
              reservedRegions: WindowReservedRegions(
                size: duoCoverSize,
                safeArea: EdgeInsets.only(right: 84, bottom: 34),
                occlusions: [Rect.fromLTWH(382, 0, 84, 190)],
              ),
              navigationRailWidth: 220,
              rail: SizedBox.expand(key: Key('cover-rail')),
              duoThumbRail: SizedBox.shrink(),
              duoPortraitBottomNavigation: SizedBox(height: 68),
              bottomNavigation: SizedBox(key: Key('folded-dock'), height: 68),
              child: HomePage(),
            ),
          ),
          GoRoute(
            path: '/publish',
            builder: (_, state) => Text('publish:${state.uri.query}'),
          ),
          GoRoute(
            path: '/p/:id',
            builder: (_, state) =>
                TopicPage(topicId: int.parse(state.pathParameters['id']!)),
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = duoLandscapeSize;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_wrapApp(router: router, pages: pages));
      await tester.pumpAndSettle();

      // Asymmetric 3-zone split active (no D-07 720px double gutter).
      expect(find.byType(GfAdaptiveSplitView), findsOneWidget);
      final Rect masterRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.masterPaneKey),
      );
      final Rect detailRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.detailPaneKey),
      );
      expect(masterRect.width, closeTo(951 * 0.355, 8));
      expect(detailRect.left, closeTo(masterRect.right, 2));
      _expectTopicPrompt(tester, 'home-split-empty-detail');

      // The inline disclosure is the only control over the topic list.
      final pins = find.byKey(const ValueKey('pinned-strip-line'));
      expect(pins.hitTestable(), findsOneWidget);
      expect(find.byType(GfFloatingStatusPill), findsNothing);
      final compose = find.byKey(const ValueKey('root-compose-action'));
      expect(
        tester.getRect(pins).overlaps(tester.getRect(compose)),
        isFalse,
      );
      expect(
        tester.getCenter(compose).dy,
        closeTo(tester.getCenter(find.byTooltip('搜索')).dy, 1),
      );
      await tester.tap(compose);
      await tester.pumpAndSettle();
      final menu = tester.getRect(find.byType(GfMenuSurface));
      expect(menu.top, greaterThanOrEqualTo(tester.getRect(compose).bottom));
      expect(menu.left, lessThan(tester.getCenter(compose).dx));
      expect(menu.right, greaterThan(tester.getCenter(compose).dx));
      await tester.tapAt(const Offset(800, 500));
      await tester.pumpAndSettle();
      await tester.tap(pins);
      await tester.pumpAndSettle();
      expect(find.text('置顶帖 2'), findsOneWidget);

      // Selecting a topic renders embedded live TopicPage without pushing route.
      await tester.tap(find.text('同济广场话题 0'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/');
      expect(find.byType(TopicPage), findsOneWidget);
      expect(find.text('嵌入式详情正文 #200'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('selected-topic-card-200')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('topic-expand-fullscreen')),
        findsOneWidget,
      );

      // Tablet's 220pt sidebar already occupies the left edge. The resulting
      // 1060pt local pane must not reserve a second rail on the right.
      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(GfTopicList)).left, closeTo(220, 1));
      expect(tester.getRect(find.byType(TopicPage)).right, closeTo(1280, 1));

      // Folding down to DuoCover (466x678) preserves the selected topic cleanly.
      tester.view.physicalSize = duoCoverSize;
      await tester.pumpAndSettle();
      expect(find.byType(TopicPage), findsOneWidget);
      expect(find.text('嵌入式详情正文 #200'), findsOneWidget);

      final controls = tester.getRect(find.byType(GfFloatingControls));
      final dock = tester.getRect(find.byKey(const Key('folded-dock')));
      expect(controls.bottom, lessThanOrEqualTo(dock.top));
      final thread = find.descendant(
        of: find.byKey(const Key('topic-replies-pane')),
        matching: find.byType(CustomScrollView),
      );
      expect(tester.getRect(thread).bottom, dock.bottom);
      final retainedFeed = find.byType(GfTopicList, skipOffstage: false);
      expect(
        TickerMode.valuesOf(tester.element(retainedFeed)).enabled,
        isFalse,
      );

      // Tapping back returns cleanly to the Home feed.
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(find.byType(TopicPage), findsNothing);
      expect(find.byType(GfTopicList), findsOneWidget);
      // An unusually narrow window keeps its floating action.
      tester.view.physicalSize = Size(240, duoCoverSize.height);
      await tester.pumpAndSettle();
      expect(tester.getCenter(compose).dy, greaterThan(500));

      // The dock leaves the full title row available above a compact feed.
      final logo = find.byKey(const ValueKey('home-logo-scroll-to-top'));
      for (final size in const [
        Size(402, 874),
        duoInnerPortraitSize,
        Size(360, 800),
        duoCoverSize,
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        final search = tester.getRect(find.byTooltip('搜索'));
        final publish = tester.getRect(compose);
        expect(publish.center.dy, closeTo(search.center.dy, 1));
        expect(publish.right, lessThan(search.left));
        expect(tester.getCenter(logo).dx, closeTo(size.width / 2, 1));
      }

      // A matched native pocket replaces the dock on the same cover.
      tester.view.padding = const FakeViewPadding(right: 84, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(right: 84, bottom: 34);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('cover-rail')), findsOneWidget);
      expect(
        tester.getCenter(compose).dy,
        closeTo(tester.getCenter(find.byTooltip('搜索')).dy, 1),
      );
      expect(tester.getCenter(logo).dx, closeTo(382 / 2, 1));
      await tester.tap(compose);
      await tester.pumpAndSettle();
      await tester.tap(find.text('瞬间'));
      await tester.pumpAndSettle();
      expect(find.text('publish:type=2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CategoryPage renders Duo split view with rail slot and inline topic detail',
    (tester) async {
      final pages = _DuoForumPages();
      final router = GoRouter(
        initialLocation: '/c/life/7',
        routes: [
          appRouter.configuration.routes.whereType<GoRoute>().singleWhere(
            (route) => route.path == '/c/:slug/:id',
          ),
          GoRoute(
            path: '/p/:id',
            builder: (_, state) =>
                TopicPage(topicId: int.parse(state.pathParameters['id']!)),
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = duoLandscapeSize;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_wrapApp(router: router, pages: pages));
      await tester.pumpAndSettle();

      expect(find.byType(GfAdaptiveSplitView), findsOneWidget);
      expect(find.byKey(const ValueKey('category-rail-back')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('category-rail-feed-mode')),
        findsOneWidget,
      );
      _expectTopicPrompt(tester, 'category-split-empty-detail');

      await tester.tap(find.text('分类话题 0'));
      await tester.pumpAndSettle();
      expect(find.byType(TopicPage), findsOneWidget);
      expect(find.text('嵌入式详情正文 #300'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AccountDrawer uses isolated GfGlassGroup + GfGlassSurface.regular',
    (tester) async {
      final pages = _DuoForumPages();
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => Scaffold(
              drawer: const AccountDrawer(),
              body: Builder(
                builder: (inner) => TextButton(
                  onPressed: () => Scaffold.of(inner).openDrawer(),
                  child: const Text('open-drawer'),
                ),
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = duoLandscapeSize;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_wrapApp(router: router, pages: pages));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open-drawer'));
      await tester.pumpAndSettle();

      expect(find.byType(Drawer), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AccountDrawer),
          matching: find.byType(GfGlassGroup),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AccountDrawer),
          matching: find.byType(GfGlassSurface),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
