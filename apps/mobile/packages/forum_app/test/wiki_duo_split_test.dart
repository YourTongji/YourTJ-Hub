import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/courses/catalog_page.dart';
import 'package:forum_app/src/pages/courses/detail_page.dart';
import 'package:forum_app/src/pages/wiki/wiki_home_page.dart';
import 'package:forum_app/src/pages/wiki/wiki_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/widgets/rich_content/gf_code_block.dart';
import 'package:forum_app/src/widgets/rich_content/gf_table.dart';

import 'fixtures/folded_duo.dart';
import 'fixtures/page_fixtures.dart';

class _MemoryTokenStorage implements TokenStorage {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> clear() async {}
}

class _FakeWikiRepository extends WikiRepository {
  _FakeWikiRepository(super.client, {required this.data});

  final WikiHomeData data;

  @override
  Future<WikiHomeData> home() async => data;
}

class _FakePageRepository extends PageRepository {
  _FakePageRepository(super.client, {required this.payloads});

  final Map<String, PagePayload> payloads;

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async =>
      payloads[path]!;
}

class _FakeCourseRepository extends CourseRepository {
  _FakeCourseRepository(super.client);

  @override
  Future<CourseListResultPayload> list({
    String? keyword,
    List<String> departments = const <String>[],
    List<String> terms = const <String>[],
    List<String> campuses = const <String>[],
    List<String> instructors = const <String>[],
    bool onlyWithReviews = false,
    String sortBy = '',
    int page = 1,
    int size = 20,
  }) async {
    return CourseListResultPayload(
      list: <CourseSummaryPayload>[
        CourseSummaryPayload.fromJson(const <String, dynamic>{
          'id': 10,
          'primaryCode': '110001',
          'name': '高等数学',
          'department': '数学科学学院',
          'creditX10': 50,
          'reviewCount': 12,
          'avgRating': 4.6,
          'terms': <String>['2025-2026-1'],
        }),
      ],
      page: page,
      size: size,
      total: 1,
      hasNext: false,
    );
  }

  @override
  Future<CourseDetailPayload> detail(
    int courseId, {
    bool refresh = false,
  }) async {
    return CourseDetailPayload.fromJson(<String, dynamic>{
      'id': courseId,
      'primaryCode': '110001',
      'name': '高等数学',
      'department': '数学科学学院',
      'creditX10': 50,
      'reviewCount': 1,
      'avgRating': 4.6,
      'ratingDist': const <int>[0, 0, 0, 0, 1],
      'bookmarked': false,
      'offerings': const <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 101,
          'termCode': '2025-2026-1',
          'classCode': '110001.01',
          'campus': '四平',
          'teachers': <String>['张老师'],
          'reviewCount': 1,
        },
      ],
    });
  }

  @override
  Future<CourseRelatedResult> related(
    int courseId, {
    bool refresh = false,
  }) async => const CourseRelatedResult(
    teacherOtherCourses: <RelatedCourseItem>[],
    sameCourseOtherTeachers: <RelatedCourseItem>[],
  );

  @override
  Future<ReviewListResult> reviews(
    int courseId, {
    int? offeringId,
    String? cursor,
    int pageSize = 20,
  }) async => ReviewListResult.fromJson(const <String, dynamic>{
    'list': <Object>[],
    'total': 0,
    'nextCursor': '',
    'hasMore': false,
  });

  @override
  Future<CourseAiSummaryResult> aiSummary(
    int courseId, {
    bool refresh = false,
    bool check = false,
  }) async => const CourseAiSummaryResult(status: 'none');
}

PagePayload _wikiDetailPayload({String? content}) {
  final String body =
      content ??
      <String>[
        '<h2 id="intro">同济指南概览</h2>',
        for (int i = 0; i < 18; i++)
          '<p>第 $i 段：同济校园维基正文内容用于验证分栏滚动位置保持与宽屏排版效果。</p>',
        '<h2 id="campus">四平与嘉定校区</h2>',
        for (int i = 0; i < 12; i++)
          '<p>校区说明段落 $i：包含选课、食堂、图书馆与班车信息。</p>',
        '<h3 id="shuttle">班车时刻</h3>',
        '<p>工作日早晚高峰均有跨校区班车发车。</p>',
      ].join();
  return PagePayload.fromJson(<String, dynamic>{
    'component': 'wiki.detail',
    'props': <String, dynamic>{
      'page': <String, dynamic>{
        'id': 11,
        'topicId': 0,
        'namespace': 'guide',
        'path': 'guide/start',
        'title': '同济新生指南',
        'content': body,
        'toc': const <Map<String, dynamic>>[
          <String, dynamic>{'level': 2, 'id': 'intro', 'text': '同济指南概览'},
          <String, dynamic>{'level': 2, 'id': 'campus', 'text': '四平与嘉定校区'},
          <String, dynamic>{'level': 3, 'id': 'shuttle', 'text': '班车时刻'},
        ],
        'updatedAt': '2026-08-10T15:00:00+08:00',
        'likeCount': 12,
        'viewCount': 128,
        'postCount': 0,
        'liked': false,
        'bookmarked': false,
        'watched': false,
        'canEdit': true,
        'editUrl': 'https://github.com/yourtj/wiki/edit/main/guide/start.md',
        'historyUrl': '',
        'publishedRevisionNo': 1,
      },
      'contributors': const <Object>[],
      'hotTopics': const <Object>[],
    },
    'meta': const <String, dynamic>{'title': '同济新生指南'},
    'layout': minimalLayoutJson(),
    'url': '/wiki/guide/start',
    'version': '1.0',
  });
}

PagePayload _coursesPagePayload() {
  return PagePayload.fromJson(<String, dynamic>{
    'component': 'courses.index',
    'props': const <String, dynamic>{
      'departments': <String>['数学科学学院', '软件学院'],
      'terms': <Map<String, String>>[
        <String, String>{'value': '2025-2026-1', 'label': '2025-2026 第一学期'},
      ],
      'campuses': <String>['四平', '嘉定'],
    },
    'meta': const <String, dynamic>{'title': '课程目录'},
    'layout': minimalLayoutJson(),
    'url': '/courses',
    'version': '1.0',
  });
}

WikiHomeData _wikiHomeData() => WikiHomeData.fromJson(const <String, dynamic>{
  'namespaces': <Map<String, dynamic>>[
    <String, dynamic>{
      'name': '新生指南',
      'description': '入学与选课必读',
      'sortOrder': 1,
      'pageCount': 6,
      'updatedAt': '2026-08-10T15:00:00+08:00',
      'firstPagePath': 'guide/start',
    },
  ],
  'recent': <Map<String, dynamic>>[
    <String, dynamic>{
      'pageId': 11,
      'path': 'guide/start',
      'title': '同济新生指南',
      'updatedAt': '2026-08-10T15:00:00+08:00',
    },
  ],
});

Future<void> _pumpPage(
  WidgetTester tester, {
  required Widget home,
  required Size size,
  FoldableLayoutMetrics? metrics,
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final GfApiClient client = GfApiClient(
    dio: Dio(),
    tokenStorage: _MemoryTokenStorage(),
    baseUrl: 'http://fake.local',
  );
  final _FakePageRepository pages = _FakePageRepository(
    client,
    payloads: <String, PagePayload>{
      '/wiki/guide/start': _wikiDetailPayload(),
      '/courses': _coursesPagePayload(),
    },
  );
  final _FakeWikiRepository wiki = _FakeWikiRepository(
    client,
    data: _wikiHomeData(),
  );
  final _FakeCourseRepository courses = _FakeCourseRepository(client);

  final GoRouter router = GoRouter(
    initialLocation: '/',
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) => home,
      ),
      GoRoute(
        path: '/search',
        builder: (BuildContext context, GoRouterState state) =>
            const Scaffold(body: Text('search')),
      ),
      GoRoute(
        path: '/schedule',
        builder: (BuildContext context, GoRouterState state) =>
            const Scaffold(body: Text('schedule')),
      ),
      GoRoute(
        path: '/courses/:id',
        builder: (BuildContext context, GoRouterState state) =>
            const Scaffold(body: Text('course-detail')),
      ),
      GoRoute(
        path: '/wiki/:path(.*)',
        builder: (BuildContext context, GoRouterState state) =>
            const Scaffold(body: Text('wiki-target')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        apiClientProvider.overrideWithValue(client),
        pageRepositoryProvider.overrideWithValue(pages),
        wikiRepositoryProvider.overrideWithValue(wiki),
        courseRepositoryProvider.overrideWithValue(courses),
      ],
      child: MaterialApp.router(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: gfThemeData(brightness),
        routerConfig: router,
        builder: (BuildContext context, Widget? child) => FoldableLayoutScope(
          metrics: metrics ?? FoldableLayoutMetrics.resolve(size: size),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'WikiPage on DuoInnerLandscape (951x669) renders 28/62.5/9.5 split, collapsible sidebar, TOC popover, and floating glass bar',
    (WidgetTester tester) async {
      await _pumpPage(
        tester,
        home: const WikiPage(wikiPath: 'guide/start'),
        size: const Size(951, 669),
      );

      // 1. GfAdaptiveSplitView uses GfSplitPreset.wiki with 28% / 62.5% / 9.5% proportions.
      final Finder splitFinder = find.byKey(WikiPage.duoSplitKey);
      expect(splitFinder, findsOneWidget);
      final GfAdaptiveSplitView splitWidget = tester.widget<GfAdaptiveSplitView>(
        splitFinder,
      );
      expect(splitWidget.preset, GfSplitPreset.wiki);

      final Rect masterRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.masterPaneKey),
      );
      final Rect detailRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.detailPaneKey),
      );
      final Rect railRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.railSlotKey),
      );
      expect(masterRect.width / 951.0, closeTo(0.28, 0.015));
      expect(railRect.width, closeTo(88.0, 0.5));
      expect((detailRect.width - railRect.width) / 951.0, closeTo(0.625, 0.015));

      // 2. Progressive soft floatingGlass app bar and floating glass bottom capsule (no opaque bottomNavigationBar).
      final GfAppBar appBar = tester.widget<GfAppBar>(find.byType(GfAppBar));
      expect(appBar.style, GfAppBarStyle.floatingGlass);
      final Scaffold scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
      expect(
        tester.getRect(find.byKey(WikiPage.floatingActionBarKey)).left,
        greaterThanOrEqualTo(railRect.left),
        reason: 'Search should not sit on top of the Wiki text',
      );
      expect(find.byKey(const Key('wiki-toc-sidebar')), findsOneWidget);

      // 3. Scroll reader, then collapse sidebar via circular GfGlassIconButton toggle.
      final ScrollableState scrollState = tester.state<ScrollableState>(
        find.descendant(
          of: find.byKey(const Key('wiki-page-scroll')),
          matching: find.byType(Scrollable),
        ),
      );
      scrollState.position.jumpTo(180);
      await tester.pumpAndSettle();

      final Finder toggleFinder = find.byKey(WikiPage.sidebarToggleKey);
      expect(toggleFinder, findsOneWidget);
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();

      // Sidebar collapses cleanly, scroll offset survives, and TOC popover button appears.
      expect(find.byKey(const Key('wiki-toc-sidebar')), findsNothing);
      expect(
        tester
            .state<ScrollableState>(
              find.descendant(
                of: find.byKey(const Key('wiki-page-scroll')),
                matching: find.byType(Scrollable),
              ),
            )
            .position
            .pixels,
        closeTo(180, 1.0),
      );
      final Finder tocPopoverButton = find.byKey(WikiPage.tocPopoverButtonKey);
      expect(tocPopoverButton, findsOneWidget);

      // 4. Tapping TOC button opens floating Liquid Glass GfPopoverMenu.
      await tester.tap(tocPopoverButton);
      await tester.pumpAndSettle();
      expect(find.byType(GfPopoverMenu<String>), findsOneWidget);
      expect(find.text('班车时刻'), findsWidgets);

      // Select an anchor item to dismiss the popover cleanly.
      await tester.tap(
        find.descendant(
          of: find.byType(GfPopoverMenu<String>),
          matching: find.text('班车时刻'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GfPopoverMenu<String>), findsNothing);

      // 5. Re-expanding sidebar restores the TOC tree.
      await tester.tap(toggleFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('wiki-toc-sidebar')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'WikiHomePage on DuoInnerLandscape renders GfSplitPreset.wiki and real GfGlassSearchPill in dark mode',
    (WidgetTester tester) async {
      await _pumpPage(
        tester,
        home: const WikiHomePage(),
        size: const Size(951, 669),
        brightness: Brightness.dark,
      );

      final Finder splitFinder = find.byKey(WikiHomePage.duoSplitKey);
      expect(splitFinder, findsOneWidget);
      expect(
        tester.widget<GfAdaptiveSplitView>(splitFinder).preset,
        GfSplitPreset.wiki,
      );
      expect(find.byType(GfGlassSearchPill), findsOneWidget);
      expect(find.byKey(const Key('wiki-namespace-sidebar')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final scale in [1.0, 1.6]) {
    testWidgets('active fold clears course review actions at $scale', (
      tester,
    ) async {
      final metrics = setUpFoldedDuo(tester, textScale: scale);
      await _pumpPage(
        tester,
        home: const CourseDetailPage(courseId: 10),
        size: metrics.size,
        metrics: metrics,
      );
      final target = find.byType(GfGlassPillButton);
      final rect = tester.getRect(target);
      expect(rect.overlaps(duoDivision), isFalse, reason: '$rect');
      expect(rect.height, greaterThanOrEqualTo(44));
      expect(rect.right, lessThanOrEqualTo(867));
      final sidebar = find.byKey(const Key('course-detail-sidebar'));
      if (scale == 1) {
        expect(sidebar, findsOneWidget);
        expect(rect.left, greaterThanOrEqualTo(duoDivision.right));
        expect(rect.left, greaterThanOrEqualTo(tester.getTopRight(sidebar).dx));
      } else {
        expect(sidebar, findsNothing);
        expect(rect.right, lessThanOrEqualTo(duoDivision.left));
      }
      expect(target.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('active fold clears collapsed Wiki actions at $scale', (
      tester,
    ) async {
      final metrics = setUpFoldedDuo(tester, textScale: scale);
      await _pumpPage(
        tester,
        home: const WikiPage(wikiPath: 'guide/start'),
        size: metrics.size,
        metrics: metrics,
      );
      if (scale == 1) {
        await tester.tap(find.byKey(WikiPage.sidebarToggleKey));
        await tester.pumpAndSettle();
      }
      final rect = tester.getRect(find.byKey(WikiPage.floatingActionBarKey));
      expect(rect.overlaps(duoDivision), isFalse, reason: '$rect');
      expect(rect.right, lessThanOrEqualTo(867));
      expect(
        find.byKey(WikiPage.tocPopoverButtonKey).hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'CourseCatalogPage and CourseDetailPage render GfSplitPreset.forum and floating Liquid Glass controls',
    (WidgetTester tester) async {
      await _pumpPage(
        tester,
        home: const CourseCatalogPage(),
        size: const Size(951, 669),
      );
      final Finder catalogSplit = find.byKey(CourseCatalogPage.duoSplitKey);
      expect(catalogSplit, findsOneWidget);
      expect(
        tester.widget<GfAdaptiveSplitView>(catalogSplit).preset,
        GfSplitPreset.forum,
      );
      expect(
        tester.widget<GfAppBar>(find.byType(GfAppBar)).style,
        GfAppBarStyle.floatingGlass,
      );
      expect(tester.takeException(), isNull);

      await _pumpPage(
        tester,
        home: const CourseDetailPage(courseId: 10),
        size: const Size(951, 669),
        brightness: Brightness.dark,
      );
      final Finder detailSplit = find.byKey(CourseDetailPage.duoSplitKey);
      expect(detailSplit, findsOneWidget);
      expect(
        tester.widget<GfAdaptiveSplitView>(detailSplit).preset,
        GfSplitPreset.forum,
      );
      expect(find.byKey(CourseDetailPage.floatingActionBarKey), findsOneWidget);
      expect(find.byType(GfGlassPillButton), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GfTableViewport horizontal scroll gesture guard claims inner drag and yields at leading edge',
    (WidgetTester tester) async {
      int parentHorizontalDragUpdates = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: Scaffold(
            body: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (_) => parentHorizontalDragUpdates++,
              child: Center(
                child: SizedBox(
                  width: 320,
                  child: GfTableViewport(
                    child: SizedBox(
                      width: 900,
                      height: 120,
                      child: Row(
                        children: <Widget>[
                          for (int i = 0; i < 6; i++)
                            SizedBox(
                              width: 150,
                              child: Center(child: Text('Col $i')),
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
      );
      await tester.pumpAndSettle();

      final Finder horizontalScrollFinder = find.descendant(
        of: find.byType(GfHorizontalScrollView),
        matching: find.byType(Scrollable),
      );
      expect(horizontalScrollFinder, findsOneWidget);
      final ScrollableState innerScroll = tester.state<ScrollableState>(
        horizontalScrollFinder,
      );
      expect(innerScroll.position.pixels, 0.0);

      // 1. Dragging left scrolls the wide table AND does not leak to ancestor horizontal drag.
      await tester.drag(find.byType(GfTableViewport), const Offset(-140, 0));
      await tester.pumpAndSettle();
      expect(innerScroll.position.pixels, greaterThan(40));
      expect(parentHorizontalDragUpdates, 0);

      // 2. Dragging right while scrolled right (> 0) scrolls back toward 0 AND still blocks ancestor drag.
      final double afterLeft = innerScroll.position.pixels;
      await tester.drag(find.byType(GfTableViewport), const Offset(60, 0));
      await tester.pumpAndSettle();
      expect(innerScroll.position.pixels, lessThan(afterLeft));
      expect(parentHorizontalDragUpdates, 0);

      // Reset to exact leading edge (pixels == 0).
      innerScroll.position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(innerScroll.position.pixels, 0.0);

      // 3. Dragging right at leading edge (pixels == 0) yields cleanly so parent back-swipe works!
      await tester.drag(find.byType(GfTableViewport), const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(parentHorizontalDragUpdates, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GfCodeBlock horizontal scroll gesture guard claims inner code scroll in dark mode',
    (WidgetTester tester) async {
      int parentHorizontalDragUpdates = 0;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: gfThemeData(Brightness.dark),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) {
                final GfRichContentTypography profile =
                    GfRichContentTypography.of(context);
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (_) =>
                      parentHorizontalDragUpdates++,
                  child: Center(
                    child: SizedBox(
                      width: 300,
                      child: GfCodeBlock(
                        code:
                            'const veryLongIdentifierNameForWideHorizontalCodeBlockScrollTest = "tongji_wiki_liquid_glass_duo_split_guard";',
                        language: 'dart',
                        profile: profile,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder codeScrollFinder = find.descendant(
        of: find.byType(GfCodeBlock),
        matching: find.byType(Scrollable),
      );
      expect(codeScrollFinder, findsOneWidget);
      final ScrollableState codeScroll = tester.state<ScrollableState>(
        codeScrollFinder,
      );

      await tester.drag(
        find.byType(GfHorizontalScrollGestureGuard),
        const Offset(-120, 0),
      );
      await tester.pumpAndSettle();
      expect(codeScroll.position.pixels, greaterThan(20));
      expect(parentHorizontalDragUpdates, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
