import 'dart:async';

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/topic/question_solution.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/question_state.dart';
import 'package:forum_app/src/widgets/repost_sheet.dart';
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
  Completer<void>? pending;
  bool fail = false;

  @override
  Future<void> setTopicSolution({
    required int topicId,
    required bool solved,
  }) async {
    changes.add((topicId, solved));
    if (fail) throw StateError('denied');
    await pending?.future;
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

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> mount(
    WidgetTester tester,
    _Topics repo, {
    bool canManage = true,
    bool initial = false,
  }) async {
    final container = ProviderContainer(
      overrides: [topicRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    var solved = initial;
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
              builder: (context, setState) => QuestionSolution(
                topicId: 42,
                canManage: canManage,
                solved: solved,
                onChanged: (value) => setState(() => solved = value),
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
      await tester.tap(find.text('标为已解决'));
      await tester.pumpAndSettle();
      expect(find.text('标为已解决'), findsOneWidget);
      expect(find.byKey(const Key('question-error')), findsOneWidget);
      expect(container.read(questionChangeProvider), isNull);
      repo.fail = false;
      await tester.tap(find.text('标为已解决'));
      await tester.pumpAndSettle();
      expect(find.text('已解决'), findsOneWidget);
      expect(container.read(questionChangeProvider)?.solved, isTrue);
      await tester.tap(find.text('标为未解决'));
      await tester.pumpAndSettle();
      expect(repo.changes, [(42, true), (42, true), (42, false)]);
      expect(container.read(questionChangeProvider)?.solved, isFalse);
      expect(find.byKey(const Key('question-error')), findsNothing);
    },
  );

  testWidgets(
    'readers see a solved label without author controls, unavailable quotes reveal no state',
    (tester) async {
      await mount(tester, _Topics(), canManage: false, initial: true);
      expect(find.text('已解决'), findsOneWidget);
      expect(find.byType(GfButton), findsNothing);
      final context = tester.element(find.byType(QuestionSolution));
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
    await tester.tap(find.text('标为已解决'));
    await tester.pump();
    await tester.tap(find.text('标为已解决'));
    container.read(offlineCacheEpochProvider.notifier).invalidate();
    repo.pending!.complete();
    await tester.pumpAndSettle();
    expect(repo.changes, [(42, true)]);
    expect(container.read(questionChangeProvider), isNull);
    expect(find.text('已解决'), findsNothing);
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
  }
}
