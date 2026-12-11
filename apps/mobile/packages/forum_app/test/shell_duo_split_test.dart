import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/navigation/reading_window.dart';
import 'package:forum_app/src/offline/drift_cache.dart';
import 'package:forum_app/src/pages/category/category_page.dart';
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
      tester.view.physicalSize = const Size(466, 678);
      await tester.pumpAndSettle();
      expect(find.byType(GfFloatingTabDock), findsOneWidget);
      expect(find.byType(GfSideThumbRail), findsNothing);

      // 3. DuoInnerPortrait (669x951): ergonomic bottom floating dock.
      tester.view.physicalSize = const Size(669, 951);
      await tester.pumpAndSettle();
      expect(find.byType(GfFloatingTabDock), findsOneWidget);
      expect(find.byType(GfSideThumbRail), findsNothing);

      // 4. DuoInnerLandscape (951x669): right-edge vertical GfSideThumbRail.
      tester.view.physicalSize = const Size(951, 669);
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
      tester.view.physicalSize = const Size(951, 669);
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
          GoRoute(path: '/', builder: (_, _) => const HomePage()),
          GoRoute(
            path: '/p/:id',
            builder: (_, state) =>
                TopicPage(topicId: int.parse(state.pathParameters['id']!)),
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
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
      expect(find.byKey(const ValueKey('home-split-empty-detail')), findsOneWidget);

      // Pinned topics floating status pill present and toggles pinned strip.
      final pinnedPill = find.byKey(const ValueKey('home-pinned-status-pill'));
      expect(pinnedPill, findsOneWidget);
      await tester.tap(pinnedPill);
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

      // Folding down to DuoCover (466x678) preserves the selected topic cleanly.
      tester.view.physicalSize = const Size(466, 678);
      await tester.pumpAndSettle();
      expect(find.byType(TopicPage), findsOneWidget);
      expect(find.text('嵌入式详情正文 #200'), findsOneWidget);

      // Tapping back returns cleanly to the Home feed.
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(find.byType(TopicPage), findsNothing);
      expect(find.byType(GfTopicList), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'CategoryPage renders Duo split view with rail slot and inline topic detail',
    (tester) async {
      final pages = _DuoForumPages();
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const CategoryPage(slug: 'life', categoryId: 7),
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
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_wrapApp(router: router, pages: pages));
      await tester.pumpAndSettle();

      expect(find.byType(GfAdaptiveSplitView), findsOneWidget);
      expect(find.byKey(const ValueKey('category-rail-back')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('category-rail-feed-mode')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('category-split-empty-detail')),
        findsOneWidget,
      );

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
      tester.view.physicalSize = const Size(951, 669);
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
