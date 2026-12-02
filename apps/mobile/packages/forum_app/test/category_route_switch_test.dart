import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/src/router.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'category_pins_test.dart' show CategoryPinsRepository, categoryPinsApp;

class _CategoryRepository extends CategoryPinsRepository {
  final firstRequest = Completer<void>();

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    calls.add(path);
    if (path == '/c/dev/1') await firstRequest.future;
    final id = int.parse(Uri.parse(path).pathSegments.last);
    final sample = payload(category: true);
    final props = sample.props;
    final category = props['category'] as Map<String, dynamic>;
    final topic = (props['topics'] as List).last as Map<String, dynamic>;
    return sample.copyWith(
      url: path,
      props: {
        ...props,
        'category': {
          ...category,
          'id': id,
          'name': 'Category $id',
          'url': path,
        },
        'topics': [
          {...topic, 'id': id, 'title': 'Topic $id', 'url': '/p/post/$id'},
        ],
      },
    );
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<GoRouter> mount(WidgetTester tester, _CategoryRepository pages) async {
    final route = appRouter.configuration.routes
        .whereType<GoRoute>()
        .singleWhere((route) => route.path == '/c/:slug/:id');
    final router = GoRouter(initialLocation: '/c/dev/1', routes: [route]);
    addTearDown(router.dispose);
    await tester.pumpWidget(categoryPinsApp(pages, router, Brightness.light));
    await tester.pump();
    return router;
  }

  testWidgets('a second category link ignores the late first category', (
    tester,
  ) async {
    final pages = _CategoryRepository();
    final router = await mount(tester, pages);
    expect(pages.calls, ['/c/dev/1']);

    await router.routeInformationProvider.didPushRouteInformation(
      RouteInformation(uri: Uri.parse('/c/life/2')),
    );
    await tester.pump();
    pages.firstRequest.complete();
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/c/life/2');
    expect(
      find.text('Topic 1', findRichText: true),
      findsNothing,
      reason: 'Requests: ${pages.calls}',
    );
    expect(find.text('Category 2', findRichText: true), findsOneWidget);
    expect(find.text('Topic 2', findRichText: true), findsOneWidget);
    expect(pages.calls, ['/c/dev/1', '/c/life/2']);
  });

  testWidgets('popping a pushed category restores the first list', (
    tester,
  ) async {
    final pages = _CategoryRepository();
    pages.firstRequest.complete();
    final router = await mount(tester, pages);
    await tester.pumpAndSettle();
    expect(find.text('Topic 1', findRichText: true), findsOneWidget);

    unawaited(router.push<void>('/c/life/2'));
    await tester.pumpAndSettle();
    expect(find.text('Topic 2', findRichText: true), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/c/dev/1');
    expect(find.text('Topic 1', findRichText: true), findsOneWidget);
    expect(pages.calls, ['/c/dev/1', '/c/life/2']);
  });
}
