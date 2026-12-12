import 'dart:async';
import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/local/writing_store.dart';
import 'package:forum_app/src/pages/search/search_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/router.dart';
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

class _SearchCall {
  _SearchCall(this.query, this.scope, this.page);
  final String query;
  final String scope;
  final int page;
  final result = Completer<SearchPageProps>();
}

class _SearchRepository extends TopicRepository {
  _SearchRepository()
    : super(
        GfApiClient(
          dio: Dio(),
          tokenStorage: _Tokens(),
          baseUrl: 'http://fake.local',
        ),
      );
  final calls = <_SearchCall>[];
  @override
  Future<SearchPageProps> search({
    required String query,
    String scope = '',
    int page = 1,
    CancelToken? cancelToken,
  }) {
    final call = _SearchCall(query, scope, page);
    calls.add(call);
    return call.result.future;
  }
}

class _WikiCall {
  _WikiCall(this.query, this.limit);
  final String query;
  final int? limit;
  final result = Completer<WikiSearchResult>();
}

class _WikiRepository extends WikiRepository {
  _WikiRepository({this.hold = false, this.items = 0})
    : super(
        GfApiClient(
          dio: Dio(),
          tokenStorage: _Tokens(),
          baseUrl: 'http://fake.local',
        ),
      );

  /// Unheld calls answer at once, so forum-only tests keep their old shape.
  final bool hold;
  final int items;
  final calls = <_WikiCall>[];
  @override
  Future<WikiSearchResult> search(
    String query, {
    int? limit,
    CancelToken? cancelToken,
  }) {
    final call = _WikiCall(query, limit);
    calls.add(call);
    if (!hold) call.result.complete(_wiki(call, items: items));
    return call.result.future;
  }
}

WikiSearchResult _wiki(
  _WikiCall call, {
  int items = 0,
  int? total,
  bool unavailable = false,
}) => WikiSearchResult(
  query: call.query,
  items: List.generate(
    items,
    (i) => WikiSearchItem(
      path: '指南/页面$i',
      title: '${call.query} wiki $i',
      heading: 'Heading $i',
      snippet: '<mark>${call.query}</mark> snippet $i',
      anchors: ['s-$i'],
      namespace: '指南',
      titleHit: false,
      score: 0.5,
      hitType: 'body',
    ),
  ),
  total: total ?? items,
  searchUnavailable: unavailable,
);

TopicPayload _topic(int id) => TopicPayload(
  id: id,
  title: 'Topic $id',
  description: 'Topic description',
  url: '/p/$id',
  author: const UserBriefPayload(id: 1, username: 'alice', avatarUrl: ''),
  participants: const [],
  categories: const [],
  replyCount: 0,
  viewCount: 1,
  pinWeight: 0,
  processStatus: 0,
  activityText: '',
  lastUpdateTime: '',
);

SearchPageProps _result(
  _SearchCall call, {
  int topics = 0,
  int users = 0,
  int categories = 0,
  int courses = 0,
  int totalPages = 1,
  List<String>? failedScopes,
  bool unavailable = false,
}) => SearchPageProps(
  query: call.query,
  scope: call.scope,
  topics: List.generate(topics, (i) => _topic((call.page - 1) * 10 + i + 1)),
  users: List.generate(
    users,
    (i) => UserSearchPayload(
      id: i + 1,
      username: 'user$i',
      nickname: 'User $i',
      avatarUrl: '',
      bio: 'User bio',
    ),
  ),
  categories: List.generate(
    categories,
    (i) => CategorySearchPayload(
      id: i + 1,
      name: 'Category $i',
      slug: 'cat$i',
      icon: '#',
      color: '#123456',
      desc: 'Category description',
    ),
  ),
  courses: List.generate(
    courses,
    (i) => CourseSearchPayload(
      id: i + 1,
      primaryCode: 'CS10$i',
      name: 'Course $i',
      department: 'Software',
      creditX10: 30,
      teacherName: 'Teacher $i',
    ),
  ),
  total: topics * totalPages,
  usersTotal: users,
  categoriesTotal: categories,
  coursesTotal: courses,
  totalPages: totalPages,
  pagination: PaginationPayload(
    page: call.page,
    nextPage: call.page + 1,
    hasNext: call.page < totalPages,
    nextUrl: '',
  ),
  failedScopes: failedScopes,
  searchUnavailable: unavailable,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<_SearchRepository> pumpSearch(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    _WikiRepository? wiki,
  }) async {
    final repository = _SearchRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          topicRepositoryProvider.overrideWithValue(repository),
          wikiRepositoryProvider.overrideWithValue(wiki ?? _WikiRepository()),
          writingScopeProvider.overrideWith((ref) async => 'test:guest'),
        ],
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SearchPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'original');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    return repository;
  }

  /// The production `/search` and `/wiki/search` routes, with destination
  /// stubs for the pages a result opens.
  Future<GoRouter> pumpRouted(
    WidgetTester tester, {
    required String location,
    required _SearchRepository repository,
    required _WikiRepository wiki,
  }) async {
    GoRoute production(String path) => appRouter.configuration.routes
        .whereType<GoRoute>()
        .singleWhere((route) => route.path == path);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        production('/search'),
        production('/wiki/search'),
        for (final path in ['/courses', '/courses/:id', '/wiki/:path(.*)'])
          GoRoute(
            path: path,
            builder: (_, state) =>
                Scaffold(body: Text('destination:${state.uri}')),
          ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          topicRepositoryProvider.overrideWithValue(repository),
          wikiRepositoryProvider.overrideWithValue(wiki),
          writingScopeProvider.overrideWith((ref) async => 'test:guest'),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: gfThemeData(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pump();
    return router;
  }

  int selectedTab(WidgetTester tester) => tester
      .widget<TabBar>(find.byKey(const ValueKey('gf-tab-bar')))
      .controller!
      .index;

  testWidgets('search navigation glyphs exist in the bundled asset set', (
    tester,
  ) async {
    final repo = await pumpSearch(tester);
    repo.calls.first.result.complete(_result(repo.calls.first));
    await tester.pumpAndSettle();
    final names = tester
        .widgetList<GfSymbol>(find.byType(GfSymbol, skipOffstage: false))
        .map((symbol) => symbol.name)
        .toSet();
    await tester.runAsync(() async {
      for (final name in names) {
        final data = await rootBundle.load(
          'packages/ui_kit/assets/icons/$name.svg',
        );
        expect(data.lengthInBytes, greaterThan(0), reason: name);
      }
    });
  });

  testWidgets('forum unavailable is disclosed while Wiki results remain usable', (
    tester,
  ) async {
    final repo = await pumpSearch(tester, wiki: _WikiRepository(items: 1));
    repo.calls.first.result.complete(
      _result(repo.calls.first, unavailable: true),
    );
    await tester.pumpAndSettle();
    final l = AppLocalizations.of(tester.element(find.byType(SearchPage)));
    expect(
      find.text(
        '${l.searchUnavailable}: ${l.searchTopics}, ${l.searchUsers}, ${l.searchCategories}, ${l.coursesTitle}',
      ),
      findsOneWidget,
    );
    expect(find.text('original wiki 0'), findsOneWidget);
  });

  testWidgets('all caps course and Wiki groups and See all opens each type', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final wiki = _WikiRepository(hold: true);
    final repo = await pumpSearch(tester, wiki: wiki);
    // Both sources start together for the same submitted query.
    expect(repo.calls.single.scope, '');
    expect(wiki.calls.single.query, 'original');
    expect(wiki.calls.single.limit, 3);
    repo.calls.first.result.complete(
      _result(repo.calls.first, topics: 1, courses: 5),
    );
    await tester.pump();
    wiki.calls.first.result.complete(
      _wiki(wiki.calls.first, items: 3, total: 8),
    );
    await tester.pumpAndSettle();
    expect(find.text('Course 2'), findsOneWidget);
    expect(find.text('Course 3'), findsNothing);
    expect(find.text('original wiki 2'), findsOneWidget);
    expect(find.text('Topic 1'), findsOneWidget);
    expect(find.text('3 shown · 5 matches'), findsOneWidget);
    expect(find.text('3 shown · 8 matches'), findsOneWidget);
    // Course and Wiki search no longer leave the page.
    expect(find.text('Search courses'), findsNothing);
    expect(find.text('Search Wiki'), findsNothing);

    await tester.tap(find.text('See all').last);
    await tester.pump();
    expect(repo.calls, hasLength(1), reason: 'Wiki needs no forum request');
    expect(wiki.calls.last.limit, 20);
    wiki.calls.last.result.complete(_wiki(wiki.calls.last, items: 8));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 5);
    expect(find.text('original wiki 7'), findsOneWidget);
    expect(find.text('See all'), findsNothing);

    await tester.tap(find.text('Courses'));
    await tester.pump();
    expect(repo.calls.last.scope, 'courses');
    expect(repo.calls.last.query, 'original');
    expect(wiki.calls, hasLength(2), reason: 'courses come from the forum');
    repo.calls.last.result.complete(
      _result(repo.calls.last, courses: 5).copyWith(coursesTotal: 40),
    );
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 4);
    expect(find.text('Course 4'), findsOneWidget);
    expect(find.text('5 shown · 40 matches'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('course and Wiki results open their pages and the catalog', (
    tester,
  ) async {
    final repo = _SearchRepository();
    final wiki = _WikiRepository(hold: true);
    final router = await pumpRouted(
      tester,
      location: '/search?scope=courses&q=calculus',
      repository: repo,
      wiki: wiki,
    );
    expect(repo.calls.single.scope, 'courses');
    expect(repo.calls.single.query, 'calculus');
    expect(wiki.calls, isEmpty);
    repo.calls.single.result.complete(
      _result(repo.calls.single, courses: 2).copyWith(coursesTotal: 40),
    );
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 4);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'calculus',
    );
    await tester.tap(find.text('Course 1'));
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/courses/2');
    router.pop();
    await tester.pumpAndSettle();
    // The catalog keeps department, term and campus filters for the keyword.
    await tester.tap(find.text('Filter in the course catalog'));
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/courses?q=calculus');
    router.pop();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Wiki'));
    await tester.tap(find.text('Wiki'));
    await tester.pump();
    wiki.calls.single.result.complete(_wiki(wiki.calls.single, items: 1));
    await tester.pumpAndSettle();
    expect(find.text('calculus snippet 0'), findsOneWidget);
    await tester.tap(find.text('calculus wiki 0'));
    await tester.pumpAndSettle();
    expect(Uri.decodeComponent(router.state.uri.path), '/wiki/指南/页面0');
    expect(router.state.uri.fragment, 's-0');
  });

  testWidgets('the legacy Wiki search link opens Wiki-scoped global search', (
    tester,
  ) async {
    final repo = _SearchRepository();
    final wiki = _WikiRepository(hold: true);
    final router = await pumpRouted(
      tester,
      location: '/wiki/search?q=%E9%80%89%E8%AF%BE',
      repository: repo,
      wiki: wiki,
    );
    expect(router.state.uri.path, '/search');
    expect(router.state.uri.queryParameters, {'scope': 'wiki', 'q': '选课'});
    expect(repo.calls, isEmpty);
    expect(wiki.calls.single.query, '选课');
    expect(wiki.calls.single.limit, 20);
    wiki.calls.single.result.complete(_wiki(wiki.calls.single, items: 1));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 5);
    expect(find.text('选课 wiki 0'), findsOneWidget);

    router.go('/wiki/search');
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/search?scope=wiki');
    expect(wiki.calls, hasLength(1), reason: 'no query, nothing to search');
    expect(find.text('Search Wiki'), findsWidgets);
  });

  testWidgets('a Wiki failure degrades only the Wiki group', (tester) async {
    final wiki = _WikiRepository(hold: true);
    final repo = await pumpSearch(tester, wiki: wiki);
    repo.calls.first.result.complete(_result(repo.calls.first, topics: 1));
    wiki.calls.first.result.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Search unavailable: Wiki'), findsOneWidget);
    expect(find.text('Topic 1'), findsOneWidget);

    await tester.ensureVisible(find.text('Wiki'));
    await tester.tap(find.text('Wiki'));
    await tester.pump();
    wiki.calls.last.result.complete(_wiki(wiki.calls.last, unavailable: true));
    await tester.pumpAndSettle();
    expect(find.text('Search unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(wiki.calls, hasLength(3));
    wiki.calls.last.result.completeError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a late Wiki response cannot land in a newer search', (
    tester,
  ) async {
    final wiki = _WikiRepository(hold: true);
    final repo = await pumpSearch(tester, wiki: wiki);
    final stale = wiki.calls.single;
    repo.calls.first.result.complete(_result(repo.calls.first, topics: 1));
    await tester.enterText(find.byType(TextField), 'next');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(wiki.calls.last.query, 'next');
    repo.calls.last.result.complete(_result(repo.calls.last, topics: 1));
    wiki.calls.last.result.complete(_wiki(wiki.calls.last, items: 1));
    await tester.pumpAndSettle();
    stale.result.complete(_wiki(stale, items: 2));
    await tester.pumpAndSettle();
    expect(find.text('next wiki 0'), findsOneWidget);
    expect(find.text('original wiki 0'), findsNothing);
    expect(find.text('original wiki 1'), findsNothing);
  });

  testWidgets('course and Wiki shortcuts choose a type instead of leaving', (
    tester,
  ) async {
    final repo = _SearchRepository();
    final wiki = _WikiRepository(hold: true);
    final router = await pumpRouted(
      tester,
      location: '/search',
      repository: repo,
      wiki: wiki,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search Wiki'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/search');
    expect(repo.calls, isEmpty);
    expect(wiki.calls, isEmpty);
    await tester.enterText(find.byType(TextField), 'dorm');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(repo.calls, isEmpty);
    expect(wiki.calls.single.limit, 20);
    wiki.calls.single.result.complete(_wiki(wiki.calls.single));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 5);

    // Clearing returns to the type the page was opened with.
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'lab');
    await tester.pump();
    // Typed text offers each type as an explicit, in-place search.
    await tester.tap(find.text('Search courses for “lab”'));
    await tester.pump();
    expect(router.state.uri.path, '/search');
    expect(repo.calls.single.scope, 'courses');
    expect(repo.calls.single.query, 'lab');
    repo.calls.single.result.complete(_result(repo.calls.single, courses: 1));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 4);
    expect(find.text('Course 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'tablet search keeps scope navigation and submitted query on resize',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1120, 900);
      addTearDown(tester.view.reset);
      final repo = await pumpSearch(tester);
      repo.calls.first.result.complete(_result(repo.calls.first, topics: 30));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('search-sidebar')).hitTestable(),
        findsOneWidget,
      );
      final field = tester.getRect(find.byType(TextField));
      expect(field.left, greaterThan(250));
      await tester.enterText(find.byType(TextField), 'unsubmitted');
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('search-sidebar')),
          matching: find.text('Users'),
        ),
      );
      await tester.pump();
      expect(repo.calls.last.query, 'original');
      expect(repo.calls.last.scope, 'users');
      repo.calls.last.result.complete(_result(repo.calls.last, users: 2));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(500, 900);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('search-sidebar')).hitTestable(),
        findsNothing,
      );
      expect(find.text('User 0'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'unsubmitted',
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final scale in [1.0, 1.5, 1.51, 2.0]) {
    testWidgets('search keeps width and text-size boundaries at $scale', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(899, 900);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final repo = await pumpSearch(tester);
      repo.calls.first.result.complete(_result(repo.calls.first));
      await tester.pumpAndSettle();
      final sidebar = find.byKey(const ValueKey('search-sidebar'));
      expect(sidebar, findsNothing);
      for (final width in [900.0, 1120.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpAndSettle();
        expect(sidebar, scale <= 1.5 ? findsOneWidget : findsNothing);
        expect(repo.calls, hasLength(1));
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('tablet search shows the empty discovery panel once', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1120, 900);
    addTearDown(tester.view.reset);
    final repository = _SearchRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          topicRepositoryProvider.overrideWithValue(repository),
          writingScopeProvider.overrideWith((ref) async => 'test:guest'),
        ],
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SearchPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('search-sidebar')).hitTestable(),
      findsOneWidget,
    );
    expect(
      find.text('Search courses'),
      findsOneWidget,
      reason: 'the sidebar holds scope navigation only, not a second panel',
    );
    expect(find.text('Search Wiki'), findsOneWidget);
    expect(
      find.text(
        AppLocalizations.of(
          tester.element(find.byType(SearchPage)),
        ).searchIdleHint,
      ),
      findsOneWidget,
    );
    expect(find.text('Recent searches'), findsNothing);
    expect(repository.calls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'scope controls remain available while loading and after failure',
    (tester) async {
      final repo = await pumpSearch(tester);
      expect(find.text('Users'), findsOneWidget);
      await tester.tap(find.text('Users'));
      await tester.pump();
      expect(repo.calls.last.scope, 'users');
      repo.calls.last.result.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.text('Topics'), findsOneWidget);
      await tester.tap(find.text('Topics'));
      await tester.pump();
      expect(repo.calls.last.scope, 'topics');
      repo.calls.last.result.complete(_result(repo.calls.last, topics: 1));
      repo.calls.first.result.complete(_result(repo.calls.first, users: 1));
      await tester.pumpAndSettle();
      expect(find.text('Topic 1'), findsOneWidget);
      expect(find.text('User 0'), findsNothing);
    },
  );

  testWidgets('swiping the results switches between adjacent types', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = await pumpSearch(tester);
    repo.calls.first.result.complete(_result(repo.calls.first, topics: 1));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Topic 1'), const Offset(-240, 0));
    await tester.pump();
    expect(repo.calls.last.scope, 'topics');
    expect(repo.calls.last.query, 'original');
    repo.calls.last.result.complete(_result(repo.calls.last, topics: 1));
    await tester.pumpAndSettle();
    final tabBar = tester.widget<TabBar>(
      find.byKey(const ValueKey('gf-tab-bar')),
    );
    expect(tabBar.controller!.index, 1);
    await tester.drag(find.text('Topic 1'), const Offset(240, 0));
    await tester.pump();
    expect(repo.calls.last.scope, '');
    repo.calls.last.result.complete(_result(repo.calls.last, topics: 1));
    await tester.pumpAndSettle();
    expect(find.text('Topic 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('See all narrows the aggregate view to that type', (
    tester,
  ) async {
    final repo = await pumpSearch(tester);
    repo.calls.first.result.complete(
      _result(repo.calls.first, users: 1, topics: 1).copyWith(usersTotal: 50),
    );
    await tester.pumpAndSettle();
    // Only the users group has more matches than it shows.
    expect(find.text('See all'), findsOneWidget);
    await tester.tap(find.text('See all'));
    await tester.pump();
    expect(repo.calls.last.scope, 'users');
    expect(repo.calls.last.query, 'original');
    repo.calls.last.result.complete(
      _result(repo.calls.last, users: 1).copyWith(usersTotal: 50),
    );
    await tester.pumpAndSettle();
    final tabBar = tester.widget<TabBar>(
      find.byKey(const ValueKey('gf-tab-bar')),
    );
    expect(tabBar.controller!.index, 2);
    expect(find.text('See all'), findsNothing);
  });

  testWidgets('empty results name the submitted keyword in every type', (
    tester,
  ) async {
    final repo = await pumpSearch(tester);
    repo.calls.first.result.complete(_result(repo.calls.first));
    await tester.pumpAndSettle();
    expect(find.text('No results for “original”'), findsOneWidget);
    // All already covers courses and the Wiki; nothing points elsewhere.
    expect(find.text('Search courses'), findsNothing);
    await tester.enterText(find.byType(TextField), 'unsent');
    for (final label in ['Users', 'Categories']) {
      await tester.tap(find.text(label));
      await tester.pump();
      repo.calls.last.result.complete(_result(repo.calls.last));
      await tester.pumpAndSettle();
      expect(find.text('No results for “original”'), findsOneWidget);
      expect(find.text('No results for “unsent”'), findsNothing);
      expect(find.text('Search courses'), findsNothing);
    }
  });

  testWidgets('site category colors keep a readable mark', (tester) async {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance();
      final lb = b.computeLuminance();
      return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
    }

    for (final (brightness, hex) in [
      (Brightness.light, '#FFF7ED'),
      (Brightness.light, '#FF00FF'),
      (Brightness.light, '#FFC000'),
      (Brightness.dark, '#123456'),
      (Brightness.dark, '#606060'),
    ]) {
      final repo = _SearchRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            topicRepositoryProvider.overrideWithValue(repo),
            wikiRepositoryProvider.overrideWithValue(_WikiRepository()),
            writingScopeProvider.overrideWith((ref) async => 'test:guest'),
          ],
          child: MaterialApp(
            theme: gfThemeData(brightness),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SearchPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'original');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      final call = repo.calls.last;
      call.result.complete(
        _result(call).copyWith(
          categories: [
            CategorySearchPayload(
              id: 1,
              name: 'Pale',
              slug: 'pale',
              icon: '',
              color: hex,
              desc: '',
            ),
          ],
          categoriesTotal: 1,
        ),
      );
      await tester.pumpAndSettle();
      final mark = tester.widget<Text>(find.text('#'));
      final surface = brightness == Brightness.light
          ? GfColors.light.base100
          : GfColors.dark.base100;
      // The mark sits on a 14% wash of its own tone; judge against that
      // blended background, matching the implementation.
      final markColor = mark.style!.color!;
      final background = Color.alphaBlend(
        markColor.withValues(alpha: 0.14),
        surface,
      );
      expect(contrast(markColor, background), greaterThanOrEqualTo(3));
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets(
    'scope switch uses submitted query and ignores an older scope response',
    (tester) async {
      final repo = await pumpSearch(tester);
      repo.calls.first.result.complete(_result(repo.calls.first, topics: 1));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'unsent edit');
      await tester.tap(find.text('Users').first);
      await tester.pump();
      final users = repo.calls.last;
      expect(users.query, 'original');
      await tester.tap(find.text('Categories').first);
      await tester.pump();
      final categories = repo.calls.last;
      expect(categories.scope, 'categories');
      categories.result.complete(_result(categories, categories: 1));
      users.result.complete(_result(users, users: 1));
      await tester.pumpAndSettle();
      expect(find.text('Category 0'), findsOneWidget);
      expect(find.text('User 0'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'unsent edit',
      );
    },
  );

  testWidgets(
    'scoped totals are not presented as zero results in other scopes',
    (tester) async {
      final repo = await pumpSearch(tester);
      repo.calls.first.result.complete(_result(repo.calls.first, topics: 1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Users').first);
      await tester.pump();
      repo.calls.last.result.complete(
        _result(repo.calls.last, users: 1).copyWith(usersTotal: 50),
      );
      await tester.pumpAndSettle();
      expect(find.text('0'), findsNothing);
      expect(find.text('1 shown · 50 matches'), findsOneWidget);
    },
  );

  for (final scope in ['topics', 'users', 'categories']) {
    testWidgets('$scope results build only rows near the viewport', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = await pumpSearch(tester);
      repo.calls.first.result.complete(
        _result(
          repo.calls.first,
          topics: scope == 'topics' ? 10 : 0,
          users: scope == 'users' ? 30 : 0,
          categories: scope == 'categories' ? 30 : 0,
        ),
      );
      await tester.pumpAndSettle();
      final last = switch (scope) {
        'topics' => 'Topic 10',
        'users' => 'User 29',
        _ => 'Category 29',
      };
      expect(find.text(last), findsNothing);
      if (scope == 'topics') {
        expect(find.byType(GfTopicCard).evaluate().length, lessThan(10));
      }
    });
  }

  testWidgets('topic pagination preserves the other aggregate groups', (
    tester,
  ) async {
    final repo = await pumpSearch(tester);
    repo.calls.first.result.complete(
      _result(
        repo.calls.first,
        topics: 1,
        users: 1,
        categories: 1,
        totalPages: 2,
      ),
    );
    await tester.pump();
    await tester.pump();
    // The short initial result brings the topic footer into the viewport.
    final more = repo.calls.last;
    expect(more.page, 2);
    expect(more.scope, 'topics');
    more.result.complete(_result(more, topics: 1, totalPages: 2));
    await tester.pumpAndSettle();
    expect(find.text('User 0'), findsOneWidget);
    expect(find.text('Topic 1'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Topic 11'),
      160,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Topic 11'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Category 0'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Category 0'), findsOneWidget);
  });

  testWidgets(
    'a failed request retries the submitted query after further typing',
    (tester) async {
      final repo = await pumpSearch(tester);
      repo.calls.first.result.completeError(StateError('offline'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'not submitted');
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(repo.calls.last.query, 'original');
      repo.calls.last.result.complete(_result(repo.calls.last, topics: 1));
      await tester.pumpAndSettle();
      expect(find.text('Topic 1'), findsOneWidget);
    },
  );

  testWidgets(
    'unavailable scope can switch and partial failures use type labels',
    (tester) async {
      final repo = await pumpSearch(tester);
      repo.calls.first.result.complete(
        _result(repo.calls.first, unavailable: true),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Topics'));
      await tester.pump();
      repo.calls.last.result.complete(
        _result(
          repo.calls.last,
          topics: 1,
          failedScopes: ['users', 'categories'],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Search unavailable: Users, Categories'),
        findsOneWidget,
      );
      expect(find.text('Topic 1'), findsOneWidget);
    },
  );

  testWidgets('partial failure banner coexists with See all', (tester) async {
    final repo = await pumpSearch(tester);
    repo.calls.first.result.complete(
      _result(
        repo.calls.first,
        users: 1,
        topics: 1,
        failedScopes: ['categories'],
      ).copyWith(usersTotal: 50),
    );
    await tester.pumpAndSettle();
    expect(find.text('Search unavailable: Categories'), findsOneWidget);
    expect(find.text('See all'), findsOneWidget);
    expect(find.text('Topic 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('partial failure with every scope empty shows the empty state', (
    tester,
  ) async {
    final repo = await pumpSearch(tester);
    repo.calls.first.result.complete(
      _result(repo.calls.first, failedScopes: ['users', 'categories']),
    );
    await tester.pumpAndSettle();
    expect(find.text('Search unavailable: Users, Categories'), findsOneWidget);
    expect(find.text('No results for “original”'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unavailable topic page keeps prior results and retries the same page',
    (tester) async {
      final repo = await pumpSearch(tester);
      repo.calls.first.result.complete(
        _result(repo.calls.first, topics: 1, totalPages: 2),
      );
      await tester.pump();
      await tester.pump();
      expect(repo.calls.last.page, 2);
      repo.calls.last.result.complete(
        _result(repo.calls.last, unavailable: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Topic 1'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(repo.calls.last.page, 2);
      repo.calls.last.result.complete(
        _result(repo.calls.last, topics: 1, totalPages: 2),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Topic 11'),
        160,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Topic 11'), findsOneWidget);
    },
  );

  testWidgets('clear while changing scope discards all outstanding responses', (
    tester,
  ) async {
    final repo = await pumpSearch(tester);
    await tester.tap(find.text('Users'));
    await tester.pump();
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    for (final call in repo.calls) {
      call.result.complete(_result(call, users: 1));
    }
    await tester.pumpAndSettle();
    expect(find.text('User 0'), findsNothing);
    expect(find.text('All'), findsNothing);
    await tester.enterText(find.byType(TextField), 'next');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(repo.calls.last.scope, '');
    expect(repo.calls.last.page, 1);
    repo.calls.last.result.complete(_result(repo.calls.last, categories: 1));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'session invalidation resets scope and rejects its pending response',
    (tester) async {
      final repo = await pumpSearch(tester);
      await tester.tap(find.text('Users'));
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SearchPage)),
      );
      container.read(offlineCacheEpochProvider.notifier).invalidate();
      await tester.pump();
      for (final call in repo.calls) {
        call.result.complete(_result(call, users: 1));
      }
      await tester.pumpAndSettle();
      expect(find.text('User 0'), findsNothing);
      expect(find.text('All'), findsNothing);
      await tester.enterText(find.byType(TextField), 'new session');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(repo.calls.last.scope, '');
      repo.calls.last.result.complete(_result(repo.calls.last, topics: 1));
      await tester.pumpAndSettle();
      expect(find.text('Topic 1'), findsOneWidget);
    },
  );

  testWidgets('late topic pagination cannot append to a different scope', (
    tester,
  ) async {
    final repo = await pumpSearch(tester);
    repo.calls.first.result.complete(
      _result(repo.calls.first, topics: 1, totalPages: 2),
    );
    await tester.pump();
    await tester.pump();
    final more = repo.calls.last;
    expect(more.page, 2);
    await tester.tap(find.text('Users'));
    await tester.pump();
    repo.calls.last.result.complete(_result(repo.calls.last, users: 1));
    more.result.complete(_result(more, topics: 1, totalPages: 2));
    await tester.pumpAndSettle();
    expect(find.text('User 0'), findsOneWidget);
    expect(find.text('Topic 11'), findsNothing);
  });

  for (final language in ['zh', 'en', 'ja', 'de']) {
    for (final width in [320.0, 390.0, 768.0, 1024.0]) {
      testWidgets('See all headers fit at 200% in $language on $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final repo = await pumpSearch(tester, locale: Locale(language));
        // Totals above the shown rows render the See all action.
        repo.calls.first.result.complete(
          _result(
            repo.calls.first,
            users: 1,
            topics: 1,
            categories: 1,
          ).copyWith(usersTotal: 50, categoriesTotal: 50),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final seeAll = AppLocalizations.of(
          tester.element(find.byType(SearchPage)),
        ).searchSeeAll;

        // The action must render and not be silently ellipsized: its Text folds to
        // two lines under a width cap, and overflow is silent (no exception).
        void expectSeeAllIntact() {
          final finder = find.text(seeAll);
          expect(finder, findsWidgets);
          for (final element in finder.evaluate()) {
            final text = element.widget as Text;
            final paragraph = tester.renderObject<RenderParagraph>(
              find.byWidget(text),
            );
            expect(
              paragraph.didExceedMaxLines,
              isFalse,
              reason: 'See all must not be ellipsized ($language, $width)',
            );
          }
        }

        expectSeeAllIntact();
        await tester.scrollUntilVisible(
          find.text('Category 0'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.text('Category 0'), findsOneWidget);
        expect(tester.takeException(), isNull);
        expectSeeAllIntact();
      });

      testWidgets('search types at 200% in $language on $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final repo = await pumpSearch(
          tester,
          locale: Locale(language),
          wiki: _WikiRepository(items: 1),
        );
        repo.calls.first.result.complete(
          _result(
            repo.calls.first,
            users: 1,
            topics: 1,
            categories: 1,
            courses: 1,
          ),
        );
        await tester.pumpAndSettle();
        final scrollable = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;
        for (final row in ['Category 0', 'Course 0', 'original wiki 0']) {
          await tester.scrollUntilVisible(
            find.text(row),
            200,
            scrollable: scrollable,
          );
          expect(find.text(row), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
