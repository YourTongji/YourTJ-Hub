import 'dart:async';

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/messages/chat_viewport_scroll_physics.dart';
import 'package:forum_app/src/navigation_style.dart';
import 'package:forum_app/src/offline/drift_cache.dart';
import 'package:forum_app/src/pages/campus/campus_page.dart';
import 'package:forum_app/src/pages/search/search_page.dart';
import 'package:forum_app/src/pages/settings/profile_privacy_page.dart';
import 'package:forum_app/src/pages/topic/topic_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/reading_preferences.dart';
import 'package:forum_app/src/router.dart';
import 'package:forum_app/src/theme/glass_preferences_provider.dart';
import 'package:forum_app/src/updates/preview_status.dart';
import 'package:forum_app/src/widgets/account_drawer.dart';
import 'package:forum_app/src/widgets/app_system_ui_overlay.dart';
import 'package:forum_app/src/widgets/status_views.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import '../courses_page_test.dart' as courses;
import '../pages_behavior_test.dart'
    show
        CountingPageRepository,
        draftsPayloadJson,
        MemTokenStorage,
        NoopCache,
        PollingChatRepository,
        makeChatMessage;
import '../pages_smoke_test.dart' show FakeTopicRepository;
import '../schedule_page_test.dart' show FakePkRepository;
import 'campus_fixtures.dart';
import 'page_fixtures.dart';

const _titles = [
  '同济校园散步指南：从四平路到图书馆',
  '周末去哪里自习比较安静？',
  '新学期选课和课表使用心得',
  '毕业季的校园摄影路线',
  '社团招新，欢迎来参加读书会',
  '一起听音乐会吗',
  '求推荐校园周边的面馆',
  '今天的夕阳特别好看',
];
const _categories = ['校园生活', '闲聊茶馆', '课程讨论', '转专业', '升学求职', '技术分享'];
const _summaries = [
  '从校门口沿着林荫道一直往前走，经过运动场，右转就是图书馆。周末不赶时间的话，还可以在草坪旁边坐一会儿。',
  '想找个安静的地方看书，大家有没有推荐的教室？希望附近有插座，周日也可以进去。',
  '选课前先把必修课排好，再看选修课的上课地点和时间，两个校区之间要留出通勤时间。',
  '趁着天还没黑，约上朋友从南门一路走到大草坪吧。',
  '这周六下午一起聊聊最近读过的小说，想参加的同学可以留言。',
  '学生乐团本周日有一场演出，还有人一起去吗？',
  '上完晚课想吃碗热汤面，求推荐。',
  '转过拐角时，正好看见晚霞映在教学楼的窗户上。',
];

class _Pages extends CountingPageRepository {
  _Pages(super.client, this.coursesRepo);
  final PageRepository coursesRepo;

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    if (path == '/drafts') {
      return parsePayload(draftsPayloadJson(editUrl: '/publish?draft=1'));
    }
    if (path == '/courses') return coursesRepo.fetch(path);
    if (path.startsWith('/p/post/')) {
      final detail = topicDetailPayloadJson();
      detail['props']['topic']['title'] = _titles.first;
      detail['props']['postStream']['posts'][0]['content'] =
          '## 从校门出发\n\n${_summaries.first}\n\n## 自习和休息\n\n'
          '图书馆内有不同的阅览区，想讨论问题的话，可以提前预约小组研讨间。'
          '一楼的展厅最近也有活动，有兴趣的同学可以顺路看看。\n\n'
          '傍晚回去时可以沿河慢慢走，绕过桥头的大树，沿着小路走回校门。';
      return parsePayload(detail);
    }
    if (path.startsWith('/u/1')) {
      final profile = userProfilePayloadJson();
      profile['props']['topics'] = _topics();
      return parsePayload(profile);
    }
    if (path != '/' && !path.startsWith('/?')) {
      return super.fetch(path, cancelToken: cancelToken);
    }
    final data = homePayloadJson();
    data['layout']['viewer']['isAuthenticated'] = true;
    data['layout']['viewer']['username'] = 'alice';
    data['layout']['sidebar']['categories'] = [
      for (var i = 0; i < _categories.length; i++)
        {
          'id': i + 1,
          'label': _categories[i],
          'url': '/c/news/${i + 1}',
          'color': i.isEven ? '#2563eb' : '#00a478',
        },
    ];
    data['props']['tabs'] = [
      for (final key in ['for_you', 'latest', 'following', 'hot', 'popular'])
        {
          'key': key,
          'label': key,
          'url': '/?sort=$key',
          'active': key == 'latest',
        },
    ];
    data['props']['topics'] = _topics();
    data['props']['announcement'] = {
      'enabled': true,
      'html': '欢迎来到同济校园社区！查看最新活动和选课信息。',
    };
    return parsePayload(data);
  }

  List<Map<String, dynamic>> _topics() => [
    for (final (i, title) in _titles.indexed)
      {
        ...homePayloadJson()['props']['topics'][0] as Map<String, dynamic>,
        'id': 100 + i,
        'url': '/p/post/${100 + i}',
        'title': title,
        'description': _summaries[i],
        'bookmarked': i == 2,
        'liked': i == 0,
        'likeCount': 14 - i,
        'viewCount': 577 - 21 * i,
        'categories': [
          {
            'id': 1,
            'name': _categories[i % _categories.length],
            'url': '/c/news/1',
            'color': '#2563eb',
          },
        ],
      },
  ];
}

class _Notifications extends NotificationRepository {
  _Notifications(super.client);
  @override
  Future<UnreadStatusPayload> getUnreadStatus({
    CancelToken? cancelToken,
  }) async => const UnreadStatusPayload(
    notifications: true,
    messages: false,
    notificationCount: 2,
    badgeStyle: 'number',
  );

  @override
  Future<NotificationListResponse> fetchNotifications({
    String filter = 'all',
    String category = 'all',
    int cursor = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) async => NotificationListResponse(
    items: [
      for (final (i, title) in _titles.indexed)
        NotificationPayload(
          id: i + 1,
          eventType: 'comment',
          isRead: i >= 2,
          createdAt: '2026-10-11T09:00:00Z',
          title: title,
          content: i == 0 ? '谢谢分享！' : '这次活动需要提前预约吗？',
          actor: NotificationActorPayload(
            id: i + 2,
            username: ['bob', 'carol', 'dave'][i % 3],
          ),
          topic: NotificationTopicPayload(
            id: 100 + i,
            title: title,
            url: '/p/${100 + i}',
          ),
          payload: NotificationInnerPayload(
            actorId: i + 2,
            topicId: 100 + i,
            topicTitle: title,
            templateKey: 'notifications.templates.comment',
          ),
        ),
    ],
    nextCursor: 0,
    hasNext: false,
    unreadCount: 2,
  );
  @override
  Future<bool> markNotificationRead({required int notificationId}) async =>
      true;
}

Finder _destination(int index) => find.byKey(
  [
    GfSideThumbRail.itemKey(index),
    GfFloatingTabDock.itemKey(index),
    ValueKey('gf-bottom-navigation-target-$index'),
    ValueKey('rail-destination-$index'),
  ].firstWhere((key) => find.byKey(key).evaluate().isNotEmpty),
);

/// Share one real navigation journey between host-side layout inspection
/// and device integration runs. Only repository data and storage are faked.
Future<void> captureAdaptiveGallery(
  WidgetTester tester,
  Brightness brightness,
  Future<void> Function(String) capture, {
  List<Override> overrides = const [],
  ThemeData? hostTheme,
}) async {
  FlutterSecureStorage.setMockInitialValues({});
  SharedPreferences.setMockInitialValues({});
  final tokens = MemTokenStorage('local-fixture');
  final dio = Dio()
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) => handler.reject(
          DioException(
            requestOptions: options,
            error: 'Network disabled for screenshots',
          ),
        ),
      ),
    );
  final client = GfApiClient(
    dio: dio,
    tokenStorage: tokens,
    baseUrl: 'https://gallery.invalid',
  );
  final pages = _Pages(client, courses.FakePageRepository(client));
  final cache = NoopCache();
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final container = ProviderContainer(
    overrides: [
      dioProvider.overrideWithValue(dio),
      apiClientProvider.overrideWithValue(client),
      tokenStorageProvider.overrideWithValue(tokens),
      currentUserProvider.overrideWith(
        (_) async => const CurrentUser(id: 1, username: 'alice'),
      ),
      offlineDatabaseProvider.overrideWithValue(db),
      offlineTopicCacheProvider.overrideWithValue(cache),
      offlineChatCacheProvider.overrideWithValue(cache),
      accountLayoutProvider.overrideWith(
        (_) async => (await pages.fetch('/')).layout,
      ),
      accountCardProvider(1).overrideWith(
        (_) async =>
            UserCardPayload.fromJson(userProfilePayloadJson()['props']['user']),
      ),
      profilePrivacySettingsProvider.overrideWith(
        (_) async => UserPrivacySettingsPayload({
          for (final key in profilePrivacyAudiences.keys) key: 'everyone',
        }),
      ),
      pageRepositoryProvider.overrideWithValue(pages),
      chatRepositoryProvider.overrideWithValue(
        PollingChatRepository(
          client,
          messages: [
            for (var i = 1; i <= 30; i++)
              makeChatMessage(i).copyWith(
                senderId: i.isEven ? 1 : 2,
                isSelf: i.isEven,
                content: [
                  '周末一起去看樱花吗？',
                  '好啊，计划几点出发？',
                  '上午九点在校门口集合。',
                  '没问题，到时候见。',
                  '需要带什么东西吗？',
                  '我带相机，你带张野餐垫吧。',
                  '好，放在书包里了。',
                  '还约了几位同学一起，拍张合影。',
                  '我去买点饮料。',
                  '那我就负责带些面包和水果。',
                ][(i - 1) % 10],
              ),
          ],
        ),
      ),
      notificationRepositoryProvider.overrideWithValue(_Notifications(client)),
      campusRepositoryProvider.overrideWithValue(FakeCampusRepository()),
      pkRepositoryProvider.overrideWithValue(FakePkRepository(client)),
      topicRepositoryProvider.overrideWithValue(FakeTopicRepository(client)),
      courseRepositoryProvider.overrideWithValue(
        courses.FakeCourseRepository(
          client,
          listPages: {
            1: (
              [
                for (final (i, name) in ['高等数学', '大学物理', '数据结构与算法'].indexed)
                  CourseSummaryPayload(
                    id: i + 1,
                    primaryCode: '1000$i',
                    name: name,
                    department: '数学科学学院',
                    creditX10: 30,
                    teacherName: '张老师',
                    instructors: const ['张老师'],
                    recentTerms: const ['2025-2026-1'],
                    ratingAvg: 4.5,
                    reviewCount: 5,
                  ),
              ],
              false,
            ),
          },
        ),
      ),
      ...overrides,
    ],
  );
  Future<void> settle() async {
    await tester.pump();
    await tester.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 6),
    );
    expect(tester.takeException(), isNull);
  }

  Future<void> shot(String name) async {
    if (name == 'search') {
      // Native caret animation may never settle. Wait for the route and
      // keyboard to enter, and verify the actual editor before capturing.
      await tester.pump();
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        find
            .descendant(
              of: find.byType(SearchPage),
              matching: find.byType(EditableText),
            )
            .hitTestable(),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    } else {
      await settle();
    }
    expect(find.byType(GfErrorRetry), findsNothing, reason: name);
    await capture(name);
  }

  try {
    appRouter.go('/');
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: hostTheme ?? gfThemeData(brightness),
          routerConfig: appRouter,
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            FlutterQuillLocalizations.delegate,
            ...AppLocalizations.localizationsDelegates,
          ],
          builder: (_, child) => AppTextScaleScope(
            child: AppNavigationStyleScope(
              child: AppFoldableGlassScope(
                child: AppSystemUiOverlay(
                  child: PreviewStatusHost(
                    fetchStatus: () async => null,
                    child: child!,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await shot('home');
    final anchor = tester.getCenter(_destination(1));
    final gesture = await tester.startGesture(anchor);
    await tester.pump(const Duration(milliseconds: 650));
    await shot('menu');
    final panel = find.byKey(const ValueKey('gf-dock-menu-panel'));
    expect(panel, findsNothing);
    expect(find.byKey(const ValueKey('gf-dock-magnifier')), findsOneWidget);
    await gesture.moveTo(tester.getCenter(_destination(2)));
    await shot('menu-unread');
    await gesture.moveTo(anchor);
    await settle();
    await gesture.up();
    await settle();
    expect(panel, findsOneWidget);
    await shot('shortcuts');
    // Tap the scrim inside the menu's edge margin, below any dev banner.
    await tester.tapAt(Offset(8, tester.getCenter(panel).dy));
    await settle();
    expect(panel, findsNothing);
    await tester.tap(find.text(_titles.first).first);
    await shot('topic');
    expect(find.byType(TopicPage), findsOneWidget);
    if (appRouter.canPop()) {
      appRouter.pop();
      await settle();
    }
    await tester.drag(find.text(_titles[1]).first, const Offset(0, -116));
    await shot('feed-scroll');
    await tester.drag(find.text(_titles[1]).first, const Offset(0, 116));
    await settle();
    await tester.tap(_destination(2));
    await shot('notifications');
    if (find
        .byKey(const ValueKey('notification-detail-pane'))
        .evaluate()
        .isNotEmpty) {
      await tester.tap(find.byType(GfNotificationRow).at(1));
      await shot('notification-selection');
    }
    accountDrawerLayerKey.currentState!.open();
    await shot('drawer');
    accountDrawerLayerKey.currentState!.close();
    await settle();
    await tester.tap(_destination(3));
    await shot('messages');
    await tester.tap(find.byType(GfConversationRow).first);
    await shot('chat');
    expect(find.byType(GfChatInput), findsOneWidget);
    // On large tablets the last ListView belongs to the navigation rail.
    final history = find.byWidgetPredicate(
      (widget) =>
          widget is ListView && widget.physics is ChatViewportScrollPhysics,
    );
    final controller = tester.widget<ListView>(history).controller!;
    final before = controller.offset;
    await tester.drag(history, const Offset(0, 220));
    await shot('chat-scroll');
    expect(controller.offset, lessThan(before));
    // Compact chats are imperative routes on the root Navigator, outside
    // GoRouter's shell. Dismiss them before changing the active branch.
    final root = appNavigatorKey.currentState!;
    if (root.canPop()) {
      root.pop();
      await settle();
    }
    await tester.tap(_destination(1));
    await shot('campus');
    expect(find.byType(CampusPage), findsOneWidget);
    for (final (name, route) in [
      ('profile', '/u/1'),
      ('search', '/search'),
      ('settings', '/settings'),
      ('courses', '/courses'),
      ('schedule', '/schedule'),
      ('text-size', '/settings/text-size'),
      ('privacy', '/settings/profile-privacy'),
      ('drafts', '/drafts'),
      ('about', '/about'),
    ]) {
      unawaited(appRouter.push<void>(route));
      await shot(name);
      if (name == 'search') FocusManager.instance.primaryFocus?.unfocus();
      appRouter.pop();
      await settle();
    }
  } finally {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    container.dispose();
    dio.close(force: true);
  }
}
