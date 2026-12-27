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

import 'fixtures/folded_duo.dart';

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
  String initialScope = 'all',
  _FakeTopicSearchRepo? topicRepo,
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (context, _) {
          Widget page = SearchPage(
            initialQuery: initialQuery,
            initialScope: initialScope,
          );
          if (metrics != null) {
            final inset = metrics.nativeWindow?.safeArea ?? metrics.safeArea;
            page = FoldableLayoutScope(
              metrics: metrics,
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(padding: inset, viewPadding: inset),
                child: page,
              ),
            );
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

  testWidgets('large text clears the division in search', (tester) async {
    final metrics = setUpFoldedDuo(tester);
    await _pumpSearch(tester, surfaceSize: metrics.size, metrics: metrics);
    final input = tester.getRect(find.byType(EditableText).first);
    expect(input.right, lessThanOrEqualTo(duoDivision.left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Wiki links open the results without raising the keyboard', (
    tester,
  ) async {
    final metrics = setUpFoldedDuo(tester, textScale: 33 / 17);
    await _pumpSearch(
      tester,
      surfaceSize: metrics.size,
      metrics: metrics,
      initialScope: 'wiki',
      initialQuery: '选课',
    );
    final field = find.byType(EditableText);
    expect(find.text('Duo Ergonomics Wiki'), findsOneWidget);
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isFalse);
    await tester.tap(field);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    expect(tester.getRect(field).right, lessThanOrEqualTo(duoDivision.left));
  });

  testWidgets('search keeps the active edit when the Duo changes columns', (
    tester,
  ) async {
    await _pumpSearch(
      tester,
      surfaceSize: duoCoverSize,
      initialQuery: '',
    );
    final field = find.byType(EditableText);
    final input = tester.widget<EditableText>(field);
    expect(input.focusNode.hasFocus, isTrue);
    const edit = TextEditingValue(
      text: 'tong ji',
      selection: TextSelection.collapsed(offset: 4),
      composing: TextRange(start: 0, end: 7),
    );
    tester.testTextInput.updateEditingValue(edit);
    tester.testTextInput.log.clear();
    await tester.pump();
    for (final size in [duoLandscapeSize, duoCoverSize]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditableText>(field).focusNode,
        same(input.focusNode),
      );
      expect(input.focusNode.hasFocus, isTrue);
      expect(input.controller.value, edit);
      expect(
        tester.testTextInput.log.map((call) => call.method),
        isNot(contains('TextInput.clearClient')),
      );
    }
  });

  testWidgets('short landscape results stay usable with accessibility text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 53 / 17;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // The 18 Pro landscape window below a 44 point build notice.
    await _pumpSearch(
      tester,
      surfaceSize: const Size(874, 358),
      initialScope: 'wiki',
    );
    final field = find.byType(EditableText);
    await tester.tap(field);
    tester.view.viewInsets = const FakeViewPadding(bottom: 180);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    expect(tester.getRect(field).bottom, lessThanOrEqualTo(178));
    final results = find.byType(ListView);
    expect(tester.getSize(results).height, greaterThanOrEqualTo(44));
    expect(find.byType(GfTabBar), findsNothing);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(find.byType(GfTabBar), findsOneWidget);
    final wiki = find.text('Duo Ergonomics Wiki');
    await tester.scrollUntilVisible(
      wiki,
      92,
      scrollable: find
          .descendant(of: results, matching: find.byType(Scrollable))
          .first,
    );
    await tester.pumpAndSettle();
    expect(wiki.hitTestable(), findsOneWidget);
  });

  final posture = ValueVariant<String>({'flat', 'folded'});
  testWidgets(
    'Duo keeps search preview after reserving the native status strip once',
    (WidgetTester tester) async {
      final folded = posture.currentValue == 'folded';
      const hinge = duoDivision;
      final FoldableLayoutMetrics metrics = FoldableLayoutMetrics.resolve(
        size: duoLandscapeSize,
        safeArea: const EdgeInsets.only(right: 84, bottom: 20),
        nativeWindow: GfNativeWindowSnapshot(
          size: duoLandscapeSize,
          safeArea: const EdgeInsets.only(right: 84, bottom: 20),
          divisionRects: folded ? const [hinge] : const [],
        ),
      );
      final _FakeTopicSearchRepo repo = _FakeTopicSearchRepo();
      final GoRouter router = await _pumpSearch(
        tester,
        surfaceSize: duoLandscapeSize,
        metrics: metrics,
        topicRepo: repo,
      );

      // 3-zone split view active with page chrome.
      expect(find.byType(GfAdaptiveSplitView), findsOneWidget);
      expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsOneWidget);
      expect(find.byKey(GfAdaptiveSplitView.detailPaneKey), findsOneWidget);
      final GfAdaptiveSplitView split = tester.widget<GfAdaptiveSplitView>(
        find.byType(GfAdaptiveSplitView),
      );
      expect(split.preset, GfSplitPreset.search);
      final Rect masterRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.masterPaneKey),
      );
      final Rect detailRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.detailPaneKey),
      );
      if (folded) {
        expect(masterRect.overlaps(hinge), isFalse);
        expect(detailRect.overlaps(hinge), isFalse);
        expect(masterRect.right, lessThanOrEqualTo(hinge.left));
        expect(detailRect.left, greaterThanOrEqualTo(hinge.right));
      } else {
        expect(detailRect.left, closeTo(masterRect.right, 0.01));
      }
      final detail = tester.getRect(
        find.byKey(const ValueKey<String>('search-preview-pane')),
      );
      expect(detail.right, duoLandscapeSize.width - 84);

      // Search and the scope selector are both available.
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

      // Switch scope via GfTabBar -> queries topics scope.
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
    variant: posture,
  );

  for (final (scope, title) in [
    ('wiki', 'Duo Ergonomics Wiki'),
    ('courses', 'Computer Graphics'),
  ]) {
    testWidgets(
      'tablet $scope selection paints the highlight on the tile ink surface',
      (tester) async {
        await _pumpSearch(
          tester,
          surfaceSize: const Size(1280, 800),
          initialScope: scope,
        );
        if (scope == 'wiki') {
          expect(
            find
                .descendant(
                  of: find.byKey(const ValueKey('search-sidebar')),
                  matching: find.text('Wiki'),
                )
                .hitTestable(),
            findsOneWidget,
          );
        }
        final tile = find.widgetWithText(ListTile, title);
        expect(tile.hitTestable(), findsOneWidget);
        final context = tester.element(tile);
        final material = context.findAncestorWidgetOfExactType<Material>();
        expect(material?.color, GfTheme.colorsOf(context).primarySoft);
        expect(
          find.descendant(
            of: find.byKey(GfAdaptiveSplitView.detailPaneKey),
            matching: find.text(title),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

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
