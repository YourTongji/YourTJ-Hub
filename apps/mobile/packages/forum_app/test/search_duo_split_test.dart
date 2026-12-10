import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/local/writing_store.dart';
import 'package:forum_app/src/pages/search/search_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

class _Tokens implements TokenStorage {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {}
}

GfApiClient _client() => GfApiClient(
  dio: Dio(),
  tokenStorage: _Tokens(),
  baseUrl: 'http://fake.local',
);

class _FakeTopicSearchRepo extends TopicRepository {
  _FakeTopicSearchRepo() : super(_client());

  final List<String> scopes = <String>[];

  @override
  Future<SearchPageProps> search({
    required String query,
    String scope = '',
    int page = 1,
    CancelToken? cancelToken,
  }) async {
    scopes.add(scope);
    return SearchPageProps(
      query: query,
      scope: scope,
      topics: const <TopicPayload>[
        TopicPayload(
          id: 101,
          title: 'Tongji Liquid Glass Guide',
          description: 'Complete overview of the Duo split search preview.',
          url: '/p/101',
          author: UserBriefPayload(id: 1, username: 'alice', avatarUrl: ''),
          participants: <UserBriefPayload>[],
          categories: <CategoryBriefPayload>[],
          replyCount: 18,
          viewCount: 340,
          pinWeight: 0,
          processStatus: 0,
          activityText: '',
          lastUpdateTime: '',
        ),
      ],
      users: const <UserSearchPayload>[
        UserSearchPayload(
          id: 55,
          username: 'bob_dev',
          nickname: 'Bob Dev',
          avatarUrl: '',
          bio: 'Builds campus apps on iPhone Duo.',
        ),
      ],
      categories: const <CategorySearchPayload>[
        CategorySearchPayload(
          id: 7,
          name: 'Campus Life',
          slug: 'campus-life',
          icon: '#',
          color: '#0066CC',
          desc: 'Daily discussions around Siping & Jiading.',
        ),
      ],
      courses: const <CourseSearchPayload>[
        CourseSearchPayload(
          id: 9,
          primaryCode: 'CS301',
          name: 'Computer Graphics',
          department: 'Software Engineering',
          creditX10: 30,
          teacherName: 'Prof. Lin',
        ),
      ],
      total: 1,
      usersTotal: 1,
      categoriesTotal: 1,
      coursesTotal: 1,
      totalPages: 1,
      pagination: const PaginationPayload(
        page: 1,
        hasNext: false,
        nextPage: 1,
        nextUrl: '',
      ),
    );
  }
}

class _FakeWikiSearchRepo extends WikiRepository {
  _FakeWikiSearchRepo() : super(_client());

  @override
  Future<WikiSearchResult> search(
    String query, {
    int? limit,
    CancelToken? cancelToken,
  }) async {
    return WikiSearchResult(
      query: query,
      items: const <WikiSearchItem>[
        WikiSearchItem(
          path: 'guide/duo',
          title: 'Duo Ergonomics Wiki',
          heading: 'Split Layout',
          snippet: 'Use <mark>32% / 58.5% / 9.5%</mark> split ratios.',
          anchors: <String>['split'],
          namespace: 'Guide',
          titleHit: true,
          score: 0.98,
          hitType: 'title',
        ),
      ],
      total: 1,
      searchUnavailable: false,
    );
  }
}

Future<GoRouter> _pumpSearch(
  WidgetTester tester, {
  required Size surfaceSize,
  Brightness brightness = Brightness.light,
  FoldableLayoutMetrics? metrics,
  bool highContrast = false,
  String initialQuery = 'duo',
  _FakeTopicSearchRepo? topicRepo,
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) {
          Widget page = SearchPage(initialQuery: initialQuery);
          if (metrics != null) {
            page = FoldableLayoutScope(metrics: metrics, child: page);
          }
          if (highContrast) {
            page = MediaQuery(
              data: MediaQueryData(size: surfaceSize, highContrast: true),
              child: page,
            );
          }
          return page;
        },
      ),
      for (final String path in <String>[
        '/p/:id',
        '/u/:id',
        '/c/:slug/:id',
        '/courses/:id',
        '/wiki/:path(.*)',
      ])
        GoRoute(
          path: path,
          builder: (_, state) => Scaffold(body: Text('dest:${state.uri}')),
        ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        topicRepositoryProvider.overrideWithValue(
          topicRepo ?? _FakeTopicSearchRepo(),
        ),
        wikiRepositoryProvider.overrideWithValue(_FakeWikiSearchRepo()),
        writingScopeProvider.overrideWith((ref) async => 'test:guest'),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: gfThemeData(brightness),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Duo landscape renders Linear-style GfSplitPreset.search (32%/58.5%/9.5%) with live rich preview',
    (WidgetTester tester) async {
      const Size duoLandscape = Size(951, 669);
      const Rect hinge = Rect.fromLTWH(475, 0, 1, 669);
      final FoldableLayoutMetrics metrics = FoldableLayoutMetrics.resolve(
        size: duoLandscape,
        nativeWindow: const GfNativeWindowSnapshot(
          size: duoLandscape,
          safeArea: EdgeInsets.only(right: 84, bottom: 20),
          divisionRects: <Rect>[hinge],
        ),
      );
      final _FakeTopicSearchRepo repo = _FakeTopicSearchRepo();
      final GoRouter router = await _pumpSearch(
        tester,
        surfaceSize: duoLandscape,
        metrics: metrics,
        topicRepo: repo,
      );

      // 3-zone split view active & avoids 50% hinge.
      expect(find.byType(GfAdaptiveSplitView), findsOneWidget);
      expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsOneWidget);
      expect(find.byKey(GfAdaptiveSplitView.detailPaneKey), findsOneWidget);
      final Rect masterRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.masterPaneKey),
      );
      expect(masterRect.width, closeTo(duoLandscape.width * 0.32, 12.0));
      expect(masterRect.right, lessThan(hinge.left - 12.0));

      // Morphing glass search pill + glass segmented scope control present.
      expect(find.byType(GfGlassSearchPill), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('search-scope-segmented')),
        findsOneWidget,
      );
      expect(find.byType(GfScrollEdgeBlur), findsWidgets);

      // First ranked result (User Bob Dev) is live-previewed in detail pane.
      final Finder previewPane = find.byKey(
        const ValueKey<String>('search-preview-pane'),
      );
      expect(previewPane, findsOneWidget);
      expect(
        find.descendant(
          of: previewPane,
          matching: find.text('Builds campus apps on iPhone Duo.'),
        ),
        findsOneWidget,
      );

      // Select topic in left master list -> preview pane updates without pushing.
      await tester.tap(
        find.descendant(
          of: find.byKey(GfAdaptiveSplitView.masterPaneKey),
          matching: find.text('Tongji Liquid Glass Guide'),
        ),
      );
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/');
      expect(
        find.descendant(
          of: previewPane,
          matching: find.text(
            'Complete overview of the Duo split search preview.',
          ),
        ),
        findsOneWidget,
      );

      // Tap open-full-page glass pill button -> navigates to /p/101.
      await tester.tap(
        find.byKey(const ValueKey<String>('search-preview-open')),
      );
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/p/101');
      router.pop();
      await tester.pumpAndSettle();

      // Switch scope via GfGlassSegmentedControl -> queries topics scope.
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('search-scope-segmented')),
          matching: find.text('Topics'),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.scopes.last, 'topics');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('compact posture stays single-pane and pushes result directly', (
    WidgetTester tester,
  ) async {
    final GoRouter router = await _pumpSearch(
      tester,
      surfaceSize: const Size(390, 844),
    );
    expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('search-preview-pane')),
      findsNothing,
    );
    expect(find.byType(GfGlassSearchPill), findsOneWidget);

    await tester.tap(find.text('Bob Dev'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/u/55');
    expect(tester.takeException(), isNull);
  });

  for (final Brightness brightness in Brightness.values) {
    testWidgets(
      'Duo search split renders cleanly in $brightness with Tier C fallback',
      (WidgetTester tester) async {
        await _pumpSearch(
          tester,
          surfaceSize: const Size(1120, 900),
          brightness: brightness,
          highContrast: true,
        );
        expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('search-preview-pane')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
