import 'dart:async';

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/topic/post_solution_check.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/question_state.dart';
import 'package:forum_app/src/widgets/repost_sheet.dart';
import 'package:forum_app/src/widgets/topic_list.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import 'category_pins_test.dart'
    show CategoryPinsRepository, categoryPinsRouter, categoryPinsApp;
import 'fixtures/page_fixtures.dart';
import 'pages_smoke_test.dart' show MemoryTokenStorage;

class _Topics extends TopicRepository {
  _Topics()
    : super(GfApiClient(dio: Dio(), tokenStorage: MemoryTokenStorage()));
  final changes = <(int, bool)>[];
  final marked = <int>{};
  Completer<void>? pending;
  bool fail = false;

  @override
  Future<({int topicId, bool solved})> setPostSolution({
    required int postId,
    required bool solved,
  }) async {
    changes.add((postId, solved));
    if (fail) throw StateError('denied');
    await pending?.future;
    if (solved) {
      marked.add(postId);
    } else {
      marked.remove(postId);
    }
    return (topicId: 42, solved: marked.isNotEmpty);
  }
}

class _Pages extends CategoryPinsRepository {
  _Pages() : super(pins: 0);
  bool solved = false;
  PagePayload questions({bool category = false, String sort = 'latest'}) {
    final data = homePayloadJson();
    final props = data['props'] as Map<String, dynamic>;
    final first = (props['topics'] as List).first as Map<String, dynamic>;
    if (category) {
      data['component'] = PageComponent.category;
      props.remove('announcement');
      props['category'] = {
        'id': 1,
        'name': '开发',
        'description': '',
        'icon': '',
        'color': '#2563eb',
        'url': '/c/dev/1',
      };
    }
    props['sort'] = sort;
    props['tabs'] = [
      for (final key in ['latest', 'unsolved', 'solved'])
        {'key': key, 'active': sort == key, 'url': '?sort=$key'},
    ];
    props['topics'] = [
      if (sort == 'latest' || solved == (sort == 'solved'))
        {
          ...first,
          'id': 42,
          'title': '有办法吗？',
          'contentType': 1,
          'pinWeight': 0,
          'solved': solved,
        },
    ];
    props['pagination'] = {
      'page': 1,
      'nextPage': 0,
      'hasNext': false,
      'nextUrl': '',
    };
    return parsePayload(data);
  }

  @override
  Future<PagePayload> home({String sort = '', Object? cancelToken}) async {
    calls.add(sort);
    return questions(sort: sort.isEmpty ? 'latest' : sort);
  }

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    calls.add(path);
    return questions(
      category: true,
      sort: path.contains('/l/') ? path.split('/').last : 'latest',
    );
  }
}

class _QuestionPaginationRepository extends CategoryPinsRepository {
  _QuestionPaginationRepository() : super(pins: 0);

  final requests = <String>[];
  int failPageOne = 0;
  bool shifted = false;
  Completer<void>? pageOneGate;

  String _firstPath({required bool category, required String sort}) =>
      category ? '/c/dev/1/l/$sort' : '/?sort=$sort';

  PagePayload _payload({
    required bool category,
    required String sort,
    required int page,
    required int firstId,
    required bool hasNext,
  }) {
    final data = homePayloadJson();
    final props = data['props'] as Map<String, dynamic>;
    final sample = (props['topics'] as List).first as Map<String, dynamic>;
    if (category) {
      data['component'] = PageComponent.category;
      props.remove('announcement');
      props['category'] = {
        'id': 1,
        'name': '开发',
        'description': '',
        'icon': '',
        'color': '#2563eb',
        'url': '/c/dev/1',
      };
    }
    props['sort'] = sort;
    props['tabs'] = [
      for (final key in ['latest', 'new', 'unsolved', 'solved'])
        {
          'key': key,
          'label': '',
          'url': category ? '/c/dev/1/l/$key' : '/?sort=$key',
          'active': key == sort,
        },
    ];
    final count = page == 1 ? 20 : 1;
    props['topics'] = [
      for (var i = 0; i < count; i++)
        {
          ...sample,
          'id': firstId + i,
          'title': '提问 ${firstId + i}',
          'contentType': 1,
          'solved': sort == 'solved',
          'pinWeight': 0,
          'url': '/p/post/${firstId + i}',
        },
    ];
    final first = _firstPath(category: category, sort: sort);
    props['pagination'] = {
      'page': page,
      'nextPage': hasNext ? page + 1 : 0,
      'hasNext': hasNext,
      'nextUrl': hasNext ? '$first${category ? '?' : '&'}page=${page + 1}' : '',
    };
    return parsePayload(data);
  }

  PagePayload _respond({
    required bool category,
    required String sort,
    required int page,
  }) {
    requests.add('${category ? 'category' : 'home'}:$sort:page=$page');
    final question = sort == 'unsolved' || sort == 'solved';
    if (question && page == 1 && failPageOne > 0) {
      failPageOne--;
      throw StateError('offline');
    }
    if (sort == 'solved') {
      return _payload(
        category: category,
        sort: sort,
        page: 1,
        firstId: 42,
        hasNext: false,
      );
    }
    if (page == 1) {
      return _payload(
        category: category,
        sort: sort,
        page: 1,
        firstId: shifted && question ? 43 : 42,
        hasNext: true,
      );
    }
    return _payload(
      category: category,
      sort: sort,
      page: 2,
      firstId: 63,
      hasNext: false,
    );
  }

  Future<PagePayload> _gated({
    required bool category,
    required String sort,
    required int page,
  }) async {
    final question = sort == 'unsolved' || sort == 'solved';
    if (question && page == 1 && pageOneGate != null) {
      final gate = pageOneGate!;
      pageOneGate = null;
      await gate.future;
    }
    return _respond(category: category, sort: sort, page: page);
  }

  @override
  Future<PagePayload> home({String sort = '', Object? cancelToken}) async =>
      _gated(category: false, sort: sort.isEmpty ? 'latest' : sort, page: 1);

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    final uri = Uri.parse(path);
    final category = uri.path.startsWith('/c/');
    final segments = uri.pathSegments;
    final sort = category
        ? (segments.length > 3 && segments[segments.length - 2] == 'l'
              ? segments.last
              : 'latest')
        : (uri.queryParameters['sort'] ?? 'latest');
    final page = int.tryParse(uri.queryParameters['page'] ?? '') ?? 1;
    return _gated(category: category, sort: sort, page: page);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> mount(
    WidgetTester tester,
    _Topics repo, {
    bool canMark = true,
    bool initial = false,
  }) async {
    final container = ProviderContainer(
      overrides: [topicRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    var marked = initial;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (marked)
                    PostSolutionStamp(
                      key: const Key('post-solution-stamp-43'),
                      label: '解决方案',
                    ),
                  if (canMark)
                    PostSolutionCheck(
                      topicId: 42,
                      postId: 43,
                      isSolution: marked,
                      onChanged: (_, isSolution, topicSolved) {
                        setState(() => marked = isSolution);
                        container
                            .read(questionChangeProvider.notifier)
                            .state = QuestionChange(42, topicSolved);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets(
    'only a confirmed change updates the owner control and retained feeds',
    (tester) async {
      final repo = _Topics()..fail = true;
      final container = await mount(tester, repo);
      expect(
        tester.getSize(find.byKey(const Key('post-solution-tap-43'))),
        const Size(44, 44),
      );
      await tester.tap(find.byKey(const Key('post-solution-tap-43')));
      await tester.pumpAndSettle();
      expect(find.text('未能更新解决状态，请重试'), findsOneWidget);
      expect(find.text('解决方案'), findsNothing);
      expect(container.read(questionChangeProvider), isNull);
      repo.fail = false;
      await tester.tap(find.byKey(const Key('post-solution-tap-43')));
      await tester.pumpAndSettle();
      expect(find.text('解决方案'), findsOneWidget);
      expect(container.read(questionChangeProvider)?.solved, isTrue);
      await tester.tap(find.byKey(const Key('post-solution-tap-43')));
      await tester.pumpAndSettle();
      expect(repo.changes, [(43, true), (43, true), (43, false)]);
      expect(container.read(questionChangeProvider)?.solved, isFalse);
      expect(find.text('解决方案'), findsNothing);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('several floors stay solved until the last one is cleared', (
    tester,
  ) async {
    final repo = _Topics();
    final container = ProviderContainer(
      overrides: [topicRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    var first = false;
    var second = false;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => Row(
                children: [
                  PostSolutionCheck(
                    topicId: 42,
                    postId: 43,
                    isSolution: first,
                    onChanged: (_, isSolution, topicSolved) {
                      setState(() => first = isSolution);
                      container.read(questionChangeProvider.notifier).state =
                          QuestionChange(42, topicSolved);
                    },
                  ),
                  PostSolutionCheck(
                    topicId: 42,
                    postId: 44,
                    isSolution: second,
                    onChanged: (_, isSolution, topicSolved) {
                      setState(() => second = isSolution);
                      container.read(questionChangeProvider.notifier).state =
                          QuestionChange(42, topicSolved);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('post-solution-tap-43')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('post-solution-tap-44')));
    await tester.pumpAndSettle();
    expect(container.read(questionChangeProvider)?.solved, isTrue);
    await tester.tap(find.byKey(const Key('post-solution-tap-43')));
    await tester.pumpAndSettle();
    expect(container.read(questionChangeProvider)?.solved, isTrue);
    await tester.tap(find.byKey(const Key('post-solution-tap-44')));
    await tester.pumpAndSettle();
    expect(container.read(questionChangeProvider)?.solved, isFalse);
  });

  test('post payload defaults solution flags when fields are absent', () {
    final post = PostPayload.fromJson({
      'id': 1,
      'topicId': 2,
      'postNo': 2,
      'content': 'c',
      'renderedContent': '<p>c</p>',
      'processStatus': 0,
      'isHidden': false,
      'canModerate': false,
      'author': {'id': 3, 'username': 'u', 'avatarUrl': ''},
      'createdAt': '2026-12-20T00:00:00Z',
      'isOwnPost': false,
      'likeCount': 0,
      'isLiked': false,
      'isBookmarked': false,
    });
    expect(post.isSolution, isFalse);
    expect(post.canMarkSolution, isFalse);
  });

  testWidgets(
    'readers see a solved stamp without author controls, unavailable quotes reveal no state',
    (tester) async {
      await mount(tester, _Topics(), canMark: false, initial: true);
      expect(find.text('解决方案'), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);
      final context = tester.element(find.byType(PostSolutionStamp));
      const quote = QuotedTopicPayload(
        id: 42,
        contentType: 1,
        title: '问题',
        solved: true,
      );
      expect(buildQuotedTopicData(context, quote).title, contains('已解决'));
      expect(
        buildQuotedTopicData(context, quote.copyWith(unavailable: true)).title,
        isNot(contains('已解决')),
      );
    },
  );

  testWidgets('a late response cannot mark a question after account change', (
    tester,
  ) async {
    final repo = _Topics()..pending = Completer<void>();
    final container = await mount(tester, repo);
    await tester.tap(find.byKey(const Key('post-solution-tap-43')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('post-solution-tap-43')));
    container.read(offlineCacheEpochProvider.notifier).invalidate();
    repo.pending!.complete();
    await tester.pumpAndSettle();
    expect(repo.changes, [(43, true)]);
    expect(container.read(questionChangeProvider), isNull);
    expect(find.text('解决方案'), findsNothing);
    expect(
      tester.widget<Checkbox>(find.byKey(const Key('post-solution-check-43'))).value,
      isFalse,
    );
  });

  for (final home in [true, false]) {
    testWidgets(
      'question filter and status survive card and row views (home=$home)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        final pages = _Pages();
        final router = categoryPinsRouter(home: home, tickersEnabled: true);
        addTearDown(router.dispose);
        await tester.pumpWidget(
          categoryPinsApp(pages, router, Brightness.light),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('未解决').hitTestable());
        await tester.pumpAndSettle();
        expect(
          pages.calls,
          contains(home ? 'unsolved' : '/c/dev/1/l/unsolved'),
        );
        final card = find.byType(GfTopicCard).hitTestable();
        expect(card, findsOneWidget);
        pages.solved = true;
        ProviderScope.containerOf(
          tester.element(card),
          listen: false,
        ).read(questionChangeProvider.notifier).state = const QuestionChange(
          42,
          true,
        );
        await tester.pumpAndSettle();
        expect(card, findsNothing);
        await tester.tap(find.text('已解决').hitTestable());
        await tester.pumpAndSettle();
        expect(pages.calls, contains(home ? 'solved' : '/c/dev/1/l/solved'));
        expect(
          find.descendant(of: card, matching: find.text('已解决')),
          findsOneWidget,
        );
        final strings = AppLocalizations.of(tester.element(card));
        await tester.tap(find.byTooltip(strings.homeFeedSwitchToList));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(GfTopicRow).hitTestable(),
            matching: find.text('已解决'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'failed question refresh retries page one before loading more (home=$home)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        final pages = _QuestionPaginationRepository();
        final router = categoryPinsRouter(home: home, tickersEnabled: true);
        addTearDown(router.dispose);
        await tester.pumpWidget(
          categoryPinsApp(pages, router, Brightness.light),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('未解决').hitTestable());
        await tester.pumpAndSettle();
        List<int> visibleIds() => tester
            .widget<GfTopicList>(find.byType(GfTopicList))
            .topics
            .map((topic) => topic.id)
            .toList();
        expect(visibleIds(), [for (var id = 42; id <= 61; id++) id]);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(GfTopicList)),
          listen: false,
        );
        pages
          ..shifted = true
          ..failPageOne = 1;
        container.read(questionChangeProvider.notifier).state =
            const QuestionChange(42, true);
        await tester.pumpAndSettle();
        expect(visibleIds(), [for (var id = 43; id <= 61; id++) id]);
        expect(pages.requests.where((r) => r.contains('page=2')), isEmpty);

        // The failed silent refresh left the old nextUrl behind; loading more
        // must reload page one instead of appending the stale second page.
        tester.widget<GfTopicList>(find.byType(GfTopicList)).onLoadMore();
        await tester.pumpAndSettle();
        expect(pages.requests.where((r) => r.contains('page=2')), isEmpty);
        expect(visibleIds(), [for (var id = 43; id <= 62; id++) id]);

        tester.widget<GfTopicList>(find.byType(GfTopicList)).onLoadMore();
        await tester.pumpAndSettle();
        expect(pages.requests.last, endsWith(':unsolved:page=2'));
        expect(visibleIds(), [for (var id = 43; id <= 63; id++) id]);

        // Let the refresh-failure toast expire so no timer outlives the test.
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'dirty question refresh ignores repeated load-more triggers (home=$home)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        final pages = _QuestionPaginationRepository();
        final router = categoryPinsRouter(home: home, tickersEnabled: true);
        addTearDown(router.dispose);
        await tester.pumpWidget(
          categoryPinsApp(pages, router, Brightness.light),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('未解决').hitTestable());
        await tester.pumpAndSettle();
        int pageOneRequests() =>
            pages.requests.where((r) => r.endsWith(':unsolved:page=1')).length;
        final before = pageOneRequests();

        final gate = Completer<void>();
        pages
          ..shifted = true
          ..pageOneGate = gate;
        ProviderScope.containerOf(
          tester.element(find.byType(GfTopicList)),
          listen: false,
        ).read(questionChangeProvider.notifier).state = const QuestionChange(
          42,
          true,
        );
        await tester.pump();
        final list = tester.widget<GfTopicList>(find.byType(GfTopicList));
        list.onLoadMore();
        list.onLoadMore();
        await tester.pump();
        gate.complete();
        await tester.pumpAndSettle();
        expect(pageOneRequests(), before + 1);
        expect(
          tester
              .widget<GfTopicList>(find.byType(GfTopicList))
              .topics
              .map((topic) => topic.id),
          [for (var id = 43; id <= 62; id++) id],
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'load-more dirty retry ignores repeated triggers (home=$home)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        final pages = _QuestionPaginationRepository();
        final router = categoryPinsRouter(home: home, tickersEnabled: true);
        addTearDown(router.dispose);
        await tester.pumpWidget(
          categoryPinsApp(pages, router, Brightness.light),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('未解决').hitTestable());
        await tester.pumpAndSettle();
        int pageOneRequests() =>
            pages.requests.where((r) => r.endsWith(':unsolved:page=1')).length;

        // The automatic refresh fails, so the dirty filter keeps the retained
        // rows until load-more retries page one.
        pages
          ..shifted = true
          ..failPageOne = 1;
        ProviderScope.containerOf(
          tester.element(find.byType(GfTopicList)),
          listen: false,
        ).read(questionChangeProvider.notifier).state = const QuestionChange(
          42,
          true,
        );
        await tester.pumpAndSettle();
        final before = pageOneRequests();
        final gate = Completer<void>();
        pages.pageOneGate = gate;
        final list = tester.widget<GfTopicList>(find.byType(GfTopicList));
        list.onLoadMore();
        list.onLoadMore();
        await tester.pump();
        gate.complete();
        await tester.pumpAndSettle();
        expect(pageOneRequests(), before + 1);
        expect(
          tester
              .widget<GfTopicList>(find.byType(GfTopicList))
              .topics
              .map((topic) => topic.id),
          [for (var id = 43; id <= 62; id++) id],
        );
        await tester.pump(const Duration(seconds: 8));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('returning to a dirty question tab retries silently', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final pages = _QuestionPaginationRepository();
    final router = categoryPinsRouter(home: true, tickersEnabled: true);
    addTearDown(router.dispose);
    await tester.pumpWidget(categoryPinsApp(pages, router, Brightness.light));
    await tester.pumpAndSettle();
    await tester.tap(find.text('未解决').hitTestable());
    await tester.pumpAndSettle();
    pages
      ..shifted = true
      ..failPageOne = 1;
    ProviderScope.containerOf(
      tester.element(find.byType(GfTopicList)),
      listen: false,
    ).read(questionChangeProvider.notifier).state = const QuestionChange(
      42,
      true,
    );
    await tester.pumpAndSettle();

    tester.widget<GfTabBar>(find.byType(GfTabBar)).onSelected('latest');
    await tester.pumpAndSettle();
    final gate = Completer<void>();
    pages.pageOneGate = gate;
    tester.widget<GfTabBar>(find.byType(GfTabBar)).onSelected('unsolved');
    await tester.pump();
    List<List<int>> visibleLists() => [
      for (final list in tester.widgetList<GfTopicList>(
        find.byType(GfTopicList),
      ))
        list.topics.map((topic) => topic.id).toList(),
    ];
    // Silent retry keeps the retained rows instead of flashing a full loader.
    expect(
      visibleLists(),
      anyElement(equals([for (var id = 43; id <= 61; id++) id])),
    );
    gate.complete();
    await tester.pumpAndSettle();
    expect(
      visibleLists(),
      anyElement(equals([for (var id = 43; id <= 62; id++) id])),
    );
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
