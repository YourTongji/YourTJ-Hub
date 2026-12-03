import 'dart:async';

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/offline/drift_cache.dart';
import 'package:forum_app/src/pages/home/home_page.dart';
import 'package:forum_app/src/pages/notifications/notification_text.dart';
import 'package:forum_app/src/pages/profile/profile_page.dart';
import 'package:forum_app/src/pages/publish/publish_page.dart';
import 'package:forum_app/src/pages/topic/topic_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/page_fixtures.dart';

class _MemoryTokenStorage implements TokenStorage {
  _MemoryTokenStorage([this._token]);
  String? _token;

  @override
  Future<void> clear() async => _token = null;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;
}

class _NoopTopicCache implements OfflineTopicCache {
  @override
  Future<void> put(int topicId, Map<String, dynamic> payload) async {}

  @override
  Future<PagePayload?> get(int topicId) async => null;

  @override
  Future<void> clear() async {}

  @override
  Future<void> close() async {}
}

GfApiClient _fakeClient() => GfApiClient(
  dio: Dio(),
  tokenStorage: _MemoryTokenStorage('tok'),
  baseUrl: 'http://fake.local',
);

class _FakePageRepository extends PageRepository {
  _FakePageRepository(this._handler) : super(_fakeClient());

  final Future<PagePayload> Function(String path) _handler;
  final List<String> fetchedPaths = <String>[];

  @override
  Future<PagePayload> fetch(String path, {CancelToken? cancelToken}) {
    fetchedPaths.add(path);
    return _handler(path);
  }
}

class _FakeTopicRepository extends TopicRepository {
  _FakeTopicRepository() : super(_fakeClient());

  final List<({int topicId, int action})> repostCalls =
      <({int topicId, int action})>[];
  final List<({int topicId, int? quoteTopicId, String content, int contentType})>
  writeCalls =
      <({int topicId, int? quoteTopicId, String content, int contentType})>[];

  Future<({bool reposted, int repostCount})> Function(int topicId, int action)?
  onRepost;

  @override
  Future<({bool reposted, int repostCount})> repostTopic({
    required int topicId,
    required int action,
    TopicPayload? feedTopic,
  }) async {
    repostCalls.add((topicId: topicId, action: action));
    if (onRepost != null) return onRepost!(topicId, action);
    return (reposted: action == 1, repostCount: action == 1 ? 4 : 3);
  }

  @override
  Future<WriteTopicResult> writeTopicResult({
    required int topicId,
    required String title,
    required String content,
    required List<int> categoryIds,
    required int topicStatus,
    int contentType = 3,
    bool agentRepliesDisabled = false,
    List<String>? images,
    int? quoteTopicId,
    String? captchaId,
    String? captchaCode,
    String? identity,
  }) async {
    writeCalls.add((
      topicId: topicId,
      quoteTopicId: quoteTopicId,
      content: content,
      contentType: contentType,
    ));
    return const WriteTopicResult(id: 999);
  }
}

PagePayload _homeWithTopic({
  int repostCount = 3,
  bool reposted = false,
  Map<String, dynamic>? quotedTopic,
}) {
  final Map<String, dynamic> json = homePayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  final List<dynamic> topics = props['topics'] as List<dynamic>;
  final Map<String, dynamic> first = topics.first as Map<String, dynamic>;
  first['liked'] = false;
  first['bookmarked'] = false;
  first['reposted'] = reposted;
  first['repostCount'] = repostCount;
  if (quotedTopic != null) {
    first['quotedTopic'] = quotedTopic;
  }
  return parsePayload(json);
}

PagePayload _publishPayload({Map<String, dynamic>? quotedTopic}) {
  return parsePayload(<String, dynamic>{
    'component': PageComponent.publish,
    'props': <String, dynamic>{
      'topicId': 0,
      'isEditing': false,
      'categories': <Map<String, dynamic>>[
        <String, dynamic>{'id': 1, 'name': '开发', 'color': '#2563eb'},
      ],
      'topic': <String, dynamic>{
        'title': '',
        'content': '',
        'images': <String>[],
        'categoryIds': <int>[1],
        'topicStatus': 1,
        'contentType': 2,
        if (quotedTopic != null) 'quoteTopicId': quotedTopic['id'],
      },
      'quotedTopic': ?quotedTopic,
    },
    'meta': <String, dynamic>{'title': '发布'},
    'layout': minimalLayoutJson(),
    'url': '/publish',
    'version': '1.0',
  });
}

void main() {
  testWidgets(
    'repost sheet toggles repost optimistically, commits server state, and rolls back on failure',
    (WidgetTester tester) async {
      final Completer<({bool reposted, int repostCount})> pending =
          Completer<({bool reposted, int repostCount})>();
      final _FakePageRepository pages = _FakePageRepository(
        (_) async => _homeWithTopic(repostCount: 3, reposted: false),
      );
      final _FakeTopicRepository topics = _FakeTopicRepository()
        ..onRepost = (_, _) => pending.future;

      final GoRouter router = GoRouter(
        routes: <RouteBase>[
          GoRoute(path: '/', builder: (_, _) => const HomePage()),
          GoRoute(
            path: '/publish',
            builder: (_, GoRouterState state) => Scaffold(
              body: Text(
                'publish-route:${state.uri.queryParameters['quoteTopicId']}',
              ),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            tokenStorageProvider.overrideWithValue(_MemoryTokenStorage('tok')),
            offlineTopicCacheProvider.overrideWithValue(_NoopTopicCache()),
            pageRepositoryProvider.overrideWithValue(pages),
            topicRepositoryProvider.overrideWithValue(topics),
            currentUserProvider.overrideWith(
              (_) async => const CurrentUser(id: 1, username: 'alice'),
            ),
          ],
          child: MaterialApp.router(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: gfThemeData(Brightness.light),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initial state: not reposted, count = 3.
      GfTopicCard card = tester.widget<GfTopicCard>(
        find.byType(GfTopicCard).first,
      );
      expect(card.reposted, isFalse);
      expect(card.repostCount, 3);

      // Tap repost button -> opens X-style flat bottom sheet.
      await tester.tap(find.byTooltip('转发').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('repost-sheet-repost')), findsOneWidget);
      expect(find.byKey(const Key('repost-sheet-quote')), findsOneWidget);

      // Tap Repost -> optimistic update before server completes.
      await tester.tap(find.byKey(const Key('repost-sheet-repost')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      card = tester.widget<GfTopicCard>(find.byType(GfTopicCard).first);
      expect(card.reposted, isTrue);
      expect(card.repostCount, 4);
      expect(topics.repostCalls, <({int topicId, int action})>[
        (topicId: 100, action: 1),
      ]);

      // Server returns authoritative count = 5.
      pending.complete((reposted: true, repostCount: 5));
      await tester.pumpAndSettle();
      card = tester.widget<GfTopicCard>(find.byType(GfTopicCard).first);
      expect(card.reposted, isTrue);
      expect(card.repostCount, 5);

      // Simulate failure on undo repost -> rolls back cleanly.
      topics.onRepost = (_, _) async => throw ApiException(
        fallbackMessage: 'Network error',
        statusCode: 500,
      );
      await tester.tap(find.byTooltip('取消转发').first);
      await tester.pumpAndSettle();
      expect(find.text('取消转发'), findsOneWidget);
      await tester.tap(find.byKey(const Key('repost-sheet-repost')));
      await tester.pumpAndSettle();
      card = tester.widget<GfTopicCard>(find.byType(GfTopicCard).first);
      expect(card.reposted, isTrue);
      expect(card.repostCount, 5);

      // Tapping Quote navigates to /publish?quoteTopicId=100&type=2.
      await tester.tap(find.byTooltip('取消转发').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('repost-sheet-quote')));
      await tester.pumpAndSettle();
      expect(find.text('publish-route:100'), findsOneWidget);
    },
  );

  testWidgets(
    'PublishPage hydrates quotedTopic preview and submits quoteTopicId',
    (WidgetTester tester) async {
      final _FakePageRepository pages = _FakePageRepository(
        (_) async => _publishPayload(
          quotedTopic: <String, dynamic>{
            'id': 42,
            'title': 'Original quoted topic',
            'description': 'Quoted body preview',
            'author': <String, dynamic>{
              'id': 2,
              'username': 'bob',
              'nickname': 'Bob',
              'avatarUrl': '',
            },
            'createdAt': '2025-01-15T09:30:00+08:00',
          },
        ),
      );
      final _FakeTopicRepository topics = _FakeTopicRepository();
      final GoRouter router = GoRouter(
        initialLocation: '/publish?quoteTopicId=42&type=2',
        routes: <RouteBase>[
          GoRoute(
            path: '/publish',
            builder: (_, GoRouterState state) => PublishPage(
              quoteTopicId: int.tryParse(
                state.uri.queryParameters['quoteTopicId'] ?? '',
              ),
              initialContentType: 2,
            ),
          ),
          GoRoute(
            path: '/p/:id',
            builder: (_, GoRouterState state) =>
                Scaffold(body: Text('opened:${state.pathParameters['id']}')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            tokenStorageProvider.overrideWithValue(_MemoryTokenStorage('tok')),
            pageRepositoryProvider.overrideWithValue(pages),
            topicRepositoryProvider.overrideWithValue(topics),
            currentUserProvider.overrideWith(
              (_) async => const CurrentUser(id: 1, username: 'alice'),
            ),
          ],
          child: MaterialApp.router(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: gfThemeData(Brightness.light),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(pages.fetchedPaths, contains('/publish?quoteTopicId=42'));
      expect(find.byType(GfQuotedTopicCard), findsOneWidget);
      expect(find.text('Original quoted topic'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('publish-editor')),
        'My quote commentary',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      if (find.byKey(const Key('publish-appbar-submit')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const Key('publish-appbar-submit')));
        await tester.pumpAndSettle();
      }

      expect(topics.writeCalls, hasLength(1));
      expect(topics.writeCalls.first.quoteTopicId, 42);
      expect(topics.writeCalls.first.content, 'My quote commentary');
      expect(find.text('opened:999'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets('PublishPage allows detaching quote on create', (
    WidgetTester tester,
  ) async {
    final _FakePageRepository pages = _FakePageRepository(
      (_) async => _publishPayload(
        quotedTopic: <String, dynamic>{
          'id': 42,
          'title': 'Detachable quote',
          'description': 'Excerpt',
          'author': <String, dynamic>{
            'id': 2,
            'username': 'bob',
            'nickname': 'Bob',
            'avatarUrl': '',
          },
          'createdAt': '2025-01-15T09:30:00+08:00',
        },
      ),
    );
    final _FakeTopicRepository topics = _FakeTopicRepository();
    final GoRouter router = GoRouter(
      initialLocation: '/publish?quoteTopicId=42&type=2',
      routes: <RouteBase>[
        GoRoute(
          path: '/publish',
          builder: (_, GoRouterState state) => PublishPage(
            quoteTopicId: int.tryParse(
              state.uri.queryParameters['quoteTopicId'] ?? '',
            ),
            initialContentType: 2,
          ),
        ),
        GoRoute(
          path: '/p/:id',
          builder: (_, GoRouterState state) =>
              Scaffold(body: Text('opened:${state.pathParameters['id']}')),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          tokenStorageProvider.overrideWithValue(_MemoryTokenStorage('tok')),
          pageRepositoryProvider.overrideWithValue(pages),
          topicRepositoryProvider.overrideWithValue(topics),
          currentUserProvider.overrideWith(
            (_) async => const CurrentUser(id: 1, username: 'alice'),
          ),
        ],
        child: MaterialApp.router(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: gfThemeData(Brightness.light),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(GfQuotedTopicCard), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('移除引用'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('移除引用'));
    await tester.pumpAndSettle();
    expect(find.byType(GfQuotedTopicCard), findsNothing);

    await tester.enterText(
      find.byKey(const Key('publish-editor')),
      'Plain moment without quote',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    if (find.byKey(const Key('publish-appbar-submit')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
    }

    expect(topics.writeCalls, hasLength(1));
    expect(topics.writeCalls.first.quoteTopicId, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets(
    'TopicPage renders quoted card, toggles repost via sheet, and records TopicReturnState',
    (WidgetTester tester) async {
      final Map<String, dynamic> detailJson = topicDetailPayloadJson();
      final Map<String, dynamic> props =
          detailJson['props'] as Map<String, dynamic>;
      final Map<String, dynamic> topic = props['topic'] as Map<String, dynamic>;
      topic['repostCount'] = 2;
      topic['isReposted'] = false;
      topic['quotedTopic'] = <String, dynamic>{
        'id': 77,
        'title': 'Embedded in detail',
        'description': 'Detail quote excerpt',
        'author': <String, dynamic>{
          'id': 2,
          'username': 'bob',
          'nickname': 'Bob',
          'avatarUrl': '',
        },
        'createdAt': '2025-01-15T09:30:00+08:00',
      };
      final _FakePageRepository pages = _FakePageRepository(
        (_) async => parsePayload(detailJson),
      );
      final _FakeTopicRepository topics = _FakeTopicRepository()
        ..onRepost = (_, int action) async =>
            (reposted: action == 1, repostCount: action == 1 ? 3 : 2);

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          tokenStorageProvider.overrideWithValue(_MemoryTokenStorage('tok')),
          offlineTopicCacheProvider.overrideWithValue(_NoopTopicCache()),
          pageRepositoryProvider.overrideWithValue(pages),
          topicRepositoryProvider.overrideWithValue(topics),
          currentUserProvider.overrideWith(
            (_) async => const CurrentUser(id: 1, username: 'alice'),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: gfThemeData(Brightness.light),
            home: const TopicPage(topicId: 100),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GfQuotedTopicCard), findsOneWidget);
      expect(find.text('Embedded in detail'), findsOneWidget);

      await tester.tap(find.byTooltip('转发 · 2'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('repost-sheet-repost')));
      await tester.pumpAndSettle();

      final TopicReturnState? returned =
          container.read(topicReturnStatesProvider)[100];
      expect(returned, isNotNull);
      expect(returned!.reposted, isTrue);
      expect(returned.repostCount, 3);
      // Let VisibilityDetector settle before test teardown.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'ProfilePage Reposts tab renders attribution header and reposted topic cards',
    (WidgetTester tester) async {
      PagePayload buildProfile(String path, {required bool own}) {
        final Map<String, dynamic> json = own
            ? userProfilePayloadJson()
            : peerProfilePayloadJson();
        final Map<String, dynamic> props =
            json['props'] as Map<String, dynamic>;
        if (path.endsWith('/activity/reposts')) {
          props['activityTab'] = 'reposts';
          props['reposts'] = <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 501,
              'repostedAt': '2025-01-16T08:00:00+08:00',
              'topic': <String, dynamic>{
                'id': 301,
                'title': 'Reposted Campus Guide',
                'description': 'Helpful guide summary',
                'url': '/p/post/301',
                'author': <String, dynamic>{
                  'id': 9,
                  'username': 'carol',
                  'nickname': 'Carol',
                  'avatarUrl': '',
                },
                'participants': <Object>[],
                'categories': <Object>[],
                'replyCount': 5,
                'viewCount': 99,
                'likeCount': 12,
                'repostCount': 4,
                'reposted': true,
                'liked': false,
                'bookmarked': false,
                'pinWeight': 0,
                'processStatus': 0,
                'activityText': '2025-01-15T09:30:00+08:00',
                'lastUpdateTime': '2025-01-15T09:30:00+08:00',
              },
            },
          ];
        }
        return parsePayload(json);
      }

      final _FakePageRepository pages = _FakePageRepository(
        (String path) async => buildProfile(path, own: true),
      );
      final _FakeTopicRepository topics = _FakeTopicRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            tokenStorageProvider.overrideWithValue(_MemoryTokenStorage('tok')),
            pageRepositoryProvider.overrideWithValue(pages),
            topicRepositoryProvider.overrideWithValue(topics),
            currentUserProvider.overrideWith(
              (_) async => const CurrentUser(id: 1, username: 'alice'),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: gfThemeData(Brightness.light),
            home: const ProfilePage(userId: 1, initialStream: 'reposts'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(pages.fetchedPaths, contains('/u/1/activity/reposts'));
      expect(find.text('你已转发'), findsOneWidget);
      expect(find.text('Reposted Campus Guide'), findsOneWidget);
      expect(find.byType(GfTopicCard), findsOneWidget);
    },
  );

  testWidgets(
    'Peer ProfilePage Reposts tab shows peer attribution and respects profileTopics privacy',
    (WidgetTester tester) async {
      final _FakePageRepository peerPages = _FakePageRepository((
        String path,
      ) async {
        final Map<String, dynamic> json = peerProfilePayloadJson();
        final Map<String, dynamic> props =
            json['props'] as Map<String, dynamic>;
        props['activityTab'] = 'reposts';
        props['visibility'] = <String, dynamic>{
          'profileTopics': <String, dynamic>{
            'visible': false,
            'reason': 'private',
          },
        };
        return parsePayload(json);
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            tokenStorageProvider.overrideWithValue(_MemoryTokenStorage('tok')),
            pageRepositoryProvider.overrideWithValue(peerPages),
            topicRepositoryProvider.overrideWithValue(_FakeTopicRepository()),
            currentUserProvider.overrideWith(
              (_) async => const CurrentUser(id: 1, username: 'alice'),
            ),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: gfThemeData(Brightness.light),
            home: const ProfilePage(userId: 2, initialStream: 'reposts'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(peerPages.fetchedPaths, contains('/u/2/activity/reposts'));
      expect(find.byKey(const ValueKey('profile-section-hidden')), findsOneWidget);
      expect(find.byType(GfTopicCard), findsNothing);
    },
  );

  test('notificationText formats repost and quote templates cleanly', () {
    final AppLocalizations l10n = lookupAppLocalizations(const Locale('zh'));
    final NotificationPayload repostItem = NotificationPayload(
      id: 1,
      eventType: 'repost',
      isRead: false,
      createdAt: '2025-01-15T09:30:00+08:00',
      title: '',
      content: '',
      actor: const NotificationActorPayload(id: 2, username: 'bob'),
      payload: const NotificationInnerPayload(
        actorId: 2,
        templateKey: 'notifications.templates.repost',
        topicTitle: '校园指南',
      ),
    );
    final NotificationPayload quoteItem = NotificationPayload(
      id: 2,
      eventType: 'quote',
      isRead: false,
      createdAt: '2025-01-15T09:30:00+08:00',
      title: '',
      content: '',
      actor: const NotificationActorPayload(id: 3, username: 'carol'),
      payload: const NotificationInnerPayload(
        actorId: 3,
        templateKey: 'notifications.templates.quote',
        topicTitle: '校园指南',
      ),
    );

    expect(notificationText(repostItem, l10n).$1, 'bob 转发了《校园指南》');
    expect(notificationText(quoteItem, l10n).$1, 'carol 引用了《校园指南》');
  });
}
