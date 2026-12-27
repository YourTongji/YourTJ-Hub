import 'dart:async';
import 'dart:ui' show Tristate;
import 'package:flutter/services.dart';

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/pages/profile/profile_page.dart';
import 'package:forum_app/src/pages/profile/profile_tabs.dart';
import 'package:forum_app/src/private_notes.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/router.dart';
import 'package:forum_app/src/user_blocks.dart';
import 'package:forum_app/src/widgets/status_views.dart';
import 'package:forum_app/src/widgets/skeletons.dart';
import 'package:forum_app/src/widgets/app_refresh_indicator.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/page_fixtures.dart';
import 'fixtures/folded_duo.dart';

class _Storage implements TokenStorage {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {}
}

class _Profiles extends PageRepository {
  _Profiles()
    : super(
        GfApiClient(
          dio: Dio(),
          tokenStorage: _Storage(),
          baseUrl: 'http://fake.local',
        ),
      );
  final paths = <String>[];
  final readTokens = <String, List<CancelToken?>>{};
  final failures = <String>{};
  void Function(String, Map<String, dynamic>)? configure;
  final pending = <String, Completer<PagePayload>>{};
  PagePayload response(String path) {
    final json = userProfilePayloadJson();
    final props = json['props'] as Map<String, dynamic>;
    final home = homePayloadJson()['props'] as Map<String, dynamic>;
    final baseTopic = (home['topics'] as List).first as Map<String, dynamic>;
    props['topics'] = List.generate(
      40,
      (i) => {
        ...baseTopic,
        'id': i + 1,
        'title': 'topic-$i',
        'url': '/p/${i + 1}',
      },
    );
    final activities = props['activities'] as List;
    props['activities'] = List.generate(
      40,
      (i) => {
        ...activities.first as Map<String, dynamic>,
        'id': i + 1,
        'contentPreview': 'activity-$i',
      },
    );
    if (path.contains('/replies')) {
      props['activityTab'] = 'replies';
    }
    props['replies'] = List.generate(
      40,
      (i) => {
        'id': i + 1,
        'topicId': i + 1,
        'postNo': 2,
        'url': '/p/post/${i + 1}/2#post-${i + 1}',
        'excerpt': 'reply-$i',
        'createdAt': '2026-01-01T00:00:00Z',
        'topicTitle': 'parent-topic-$i',
        'parentAuthor': {
          'id': 2,
          'username': 'bob',
          'nickname': 'Bob',
          'avatarUrl': '',
        },
        'parentExcerpt': 'parent-excerpt-$i',
        'parentCreatedAt': '2026-01-01T00:00:00Z',
        'parentPostNo': 1,
        'topicReplyCount': 4,
        'topicViewCount': 32,
      },
    );
    props['likes'] = List.generate(
      40,
      (i) => {
        'id': i + 1,
        'topicId': i + 1,
        'title': 'like-$i',
        'url': '/p/${i + 1}',
        'likedAt': '2026-01-01T00:00:00Z',
      },
    );
    props['following'] = [
      {
        'id': 2,
        'username': 'bob',
        'nickname': 'Bob',
        'avatarUrl': '',
        'bio': '',
        'isFollowing': false,
        'url': '/u/2',
      },
    ];
    props['followers'] = [
      {
        'id': 3,
        'username': 'carol',
        'nickname': 'Carol',
        'avatarUrl': '',
        'bio': '',
        'isFollowing': false,
        'url': '/u/2',
      },
    ];
    configure?.call(path, props);
    return parsePayload(json);
  }

  @override
  Future<PagePayload> fetch(String path, {CancelToken? cancelToken}) async {
    paths.add(path);
    readTokens.putIfAbsent(path, () => []).add(cancelToken);
    if (failures.contains(path)) throw StateError('unavailable');
    return pending[path]?.future ?? response(path);
  }
}

class _FollowActions extends TopicRepository {
  _FollowActions()
    : super(
        GfApiClient(
          dio: Dio(),
          tokenStorage: _Storage(),
          baseUrl: 'http://fake.local',
        ),
      );
  final pending = Completer<bool>();
  int calls = 0;
  @override
  Future<({bool isFollowing, bool isMutualFollowing})> followUser({
    required int userId,
    required bool isFollowing,
  }) async {
    calls++;
    await pending.future;
    // 入参是操作前状态：假仓库执行后翻转，与服务端返回的 applied 状态一致。
    return (isFollowing: !isFollowing, isMutualFollowing: false);
  }
}

class _ContentActions extends _FollowActions {
  final writes = <(int, bool, int)>[];
  final write = Completer<bool>();
  @override
  Future<bool> likeTopic({
    required int topicId,
    required int action,
    TopicPayload? feedTopic,
  }) {
    writes.add((topicId, false, action));
    return write.future;
  }

  @override
  Future<bool> bookmarkTopic({
    required int topicId,
    required int action,
    TopicPayload? feedTopic,
  }) {
    writes.add((topicId, true, action));
    return write.future;
  }
}

class _UserBlocks extends UserRepository {
  _UserBlocks()
    : super(
        GfApiClient(
          dio: Dio(),
          tokenStorage: _Storage(),
          baseUrl: 'http://fake.local',
        ),
      );
  final blocked = <int>{};

  @override
  Future<UserBlocksPayload> getUserBlocks() async => UserBlocksPayload(
    ownerId: 1,
    blocks: [
      for (final id in blocked)
        BlockedUserPayload(targetUserId: id, username: 'alice'),
    ],
  );

  @override
  Future<void> setUserBlock(int targetUserId, bool value) async {
    if (value) {
      blocked.add(targetUserId);
    } else {
      blocked.remove(targetUserId);
    }
  }
}

void _contentFixture(String path, Map<String, dynamic> props) {
  final home = homePayloadJson()['props'] as Map<String, dynamic>;
  props['topics'] = path.contains('/replies')
      ? <Map<String, dynamic>>[]
      : [
          {
            ...(home['topics'] as List).first as Map<String, dynamic>,
            'id': 100,
            'liked': false,
            'bookmarked': false,
            'likeCount': 2,
          },
        ];
  if (path.contains('/replies')) {
    props['activityTab'] = 'replies';
  }
  props['replies'] = path.contains('/topics')
      ? <Map<String, dynamic>>[]
      : [
          {
            'id': 100,
            'topicId': 200,
            'postNo': 2,
            'url': '/p/post/200/2#post-100',
            'excerpt': 'reply-0',
            'createdAt': '2026-01-01T00:00:00Z',
            'liked': false,
            'bookmarked': false,
            'likeCount': 2,
            'topicTitle': 'Parent Discussion',
            'parentAuthor': {
              'id': 2,
              'username': 'bob',
              'nickname': 'Bob',
              'avatarUrl': '',
            },
            'parentExcerpt': 'Opening post excerpt',
            'parentCreatedAt': '2026-01-01T00:00:00Z',
            'parentPostNo': 1,
            'topicReplyCount': 5,
            'topicViewCount': 40,
          },
        ];
  props['activities'] = [
    {
      ...(props['activities'] as List).first as Map<String, dynamic>,
      'action': 5,
      'subjectType': 'Post',
      'subjectId': 100,
      'liked': false,
      'bookmarked': false,
      'likeCount': 2,
    },
  ];
}

Future<void> _showContent(WidgetTester tester, Type type) async {
  await tester.scrollUntilVisible(
    find.byType(type).first,
    300,
    scrollable: find
        .descendant(
          of: find.byType(CustomScrollView).first,
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await tester.pumpAndSettle();
}

ScrollPosition _innerPosition(WidgetTester tester) {
  final scrollable = find.descendant(
    of: find.byType(CustomScrollView).first,
    matching: find.byType(Scrollable),
  );
  return tester.state<ScrollableState>(scrollable.first).position;
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Profiles repo, {
  Widget home = const ProfilePage(userId: 1),
  GoRouter? router,
  TopicRepository? topics,
  UserRepository? users,
  bool settle = true,
  double scale = 1,
  bool disableAnimations = false,
  CurrentUser? currentUser,
  Locale locale = const Locale('zh'),
}) async {
  final container = ProviderContainer(
    overrides: [
      currentUserProvider.overrideWith((ref) async => currentUser),
      pageRepositoryProvider.overrideWithValue(repo),
      if (topics != null) topicRepositoryProvider.overrideWithValue(topics),
      if (users != null) userRepositoryProvider.overrideWithValue(users),
    ],
  );
  addTearDown(container.dispose);
  final app = router == null
      ? MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              textScaler: TextScaler.linear(scale),
              disableAnimations: disableAnimations,
            ),
            child: home,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
        )
      : MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
        );
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: app),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
  }
  return container;
}

/// A profile tab by its label. Locked tabs (issue #1124) add the reason on
/// a second tooltip line, so match the first line only.
Finder _tab(String label) => find.descendant(
  of: find.byType(ProfileTabs),
  matching: find.byWidgetPredicate(
    (w) => w is Tooltip && w.message?.split('\n').first == label,
  ),
);

void _select(WidgetTester tester, String label) {
  tester
      .widget<InkWell>(
        find.descendant(of: _tab(label), matching: find.byType(InkWell)).first,
      )
      .onTap!();
}

void main() {
  for (final firstType in ['topic', 'post']) {
    testWidgets(
      'bookmark pagination retains equal IDs across types: $firstType first',
      (tester) async {
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final nextType = firstType == 'topic' ? 'post' : 'topic';
        Map<String, dynamic> bookmark(String type) => {
          'id': 7,
          'type': type,
          'topicId': type == 'topic' ? 100 : 200,
          if (type == 'post') 'postId': 555,
          if (type == 'post') 'postNo': 3,
          'title': 'Saved $type',
          'url': type == 'topic' ? '/p/100' : '/p/200?postNo=3',
          'bookmarkedAt': '2026-01-01T00:00:00Z',
        };
        final repo = _Profiles()
          ..configure = (path, props) {
            props['bookmarks'] = path.endsWith('cursor=next')
                ? [bookmark(firstType), bookmark(nextType), bookmark(nextType)]
                : [bookmark(firstType)];
            props['pagination'] = {
              'page': 1,
              'nextPage': path.endsWith('cursor=next') ? 0 : 2,
              'hasNext': !path.endsWith('cursor=next'),
              'nextUrl': path.endsWith('cursor=next')
                  ? ''
                  : '/u/1/bookmarks?cursor=next',
            };
          };
        final pending = Completer<PagePayload>();
        repo.pending['/u/1/bookmarks?cursor=next'] = pending;
        await _pump(
          tester,
          repo,
          home: const ProfilePage(userId: 1, initialStream: 'bookmarks'),
          settle: false,
        );
        expect(find.text('Saved $firstType'), findsOneWidget);
        // Exercise pagination explicitly, independently of viewport prefetch.
        tester.widget<GfListFooter>(find.byType(GfListFooter)).onLoadMore();
        await tester.pump();
        expect(repo.paths, contains('/u/1/bookmarks?cursor=next'));
        pending.complete(repo.response('/u/1/bookmarks?cursor=next'));
        await tester.pumpAndSettle();
        expect(find.text('Saved topic'), findsOneWidget);
        expect(find.text('Saved post'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Saved $firstType')).dy,
          lessThan(tester.getTopLeft(find.text('Saved $nextType')).dy),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'topic deletion retains replies in surviving discussions while hiding deleted topic replies',
    (tester) async {
      final pages = _Profiles()
        ..configure = (_, props) {
          props['activityTab'] = 'replies';
          props['replies'] = [
            {
              'id': 1,
              'topicId': 100,
              'postNo': 2,
              'url': '/p/post/100/2#post-1',
              'excerpt': 'Removed topic reply',
              'createdAt': '2026-01-01T00:00:00Z',
              'topicTitle': 'Deleted Topic',
              'parentPostNo': 1,
              'topicReplyCount': 1,
              'topicViewCount': 5,
            },
            {
              'id': 2,
              'topicId': 200,
              'postNo': 2,
              'url': '/p/post/200/2#post-2',
              'excerpt': 'Retained reply in surviving topic',
              'createdAt': '2026-01-01T00:00:00Z',
              'topicTitle': 'Surviving Topic',
              'parentPostNo': 1,
              'topicReplyCount': 2,
              'topicViewCount': 10,
            },
          ];
        };
      final container = await _pump(
        tester,
        pages,
        home: const ProfilePage(userId: 1, initialStream: 'replies'),
      );
      await tester.scrollUntilVisible(
        find.text('Retained reply in surviving topic'),
        250,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Retained reply in surviving topic'), findsOneWidget);
      container.read(removedTopicsProvider.notifier).add(100);
      await tester.pumpAndSettle();
      expect(find.text('Removed topic reply'), findsNothing);
      expect(find.text('Retained reply in surviving topic'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'replies tab gracefully falls back to comment activities on older servers',
    (tester) async {
      final pages = _Profiles()
        ..configure = (_, props) {
          props['activityTab'] = 'timeline';
          props['replies'] = [];
          props['activities'] = [
            {
              'id': 1,
              'action': 2,
              'subjectType': 'Topic',
              'subjectId': 100,
              'contentPreview': 'Published a topic (filtered out)',
              'url': '/p/100',
              'label': 'post',
              'createdAt': '2026-01-01T00:00:00Z',
            },
            {
              'id': 2,
              'action': 5,
              'subjectType': 'Post',
              'subjectId': 201,
              'contentPreview': 'Legacy server reply body',
              'url': '/p/post/100/2#post-201',
              'label': 'comment',
              'createdAt': '2026-01-01T00:00:00Z',
            },
          ];
        };
      await _pump(
        tester,
        pages,
        home: const ProfilePage(userId: 1, initialStream: 'replies'),
      );
      await _showContent(tester, GfReplyThreadCard);
      expect(find.text('Legacy server reply body'), findsOneWidget);
      expect(find.text('Published a topic (filtered out)'), findsNothing);
      expect(
        find.byKey(const ValueKey('reply-thread-parent-fallback-badge')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('reply-thread-connector')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'topic deletion retains reply bookmarks but hides its topic and opening post',
    (tester) async {
      final pages = _Profiles()
        ..configure = (_, props) {
          props['bookmarks'] = [
            {
              'id': 1,
              'type': 'topic',
              'topicId': 100,
              'title': 'Removed topic bookmark',
              'url': '/p/100',
              'bookmarkedAt': '2026-01-01T00:00:00Z',
            },
            {
              'id': 2,
              'type': 'post',
              'topicId': 100,
              'postId': 199,
              'postNo': 1,
              'title': 'Removed opening post bookmark',
              'url': '/p/100?postNo=1',
              'bookmarkedAt': '2026-01-01T00:00:00Z',
            },
            {
              'id': 3,
              'type': 'post',
              'topicId': 100,
              'postId': 200,
              'postNo': 2,
              'title': 'Retained reply bookmark',
              'url': '/p/100?postNo=2',
              'bookmarkedAt': '2026-01-01T00:00:00Z',
            },
          ];
        };
      final container = await _pump(
        tester,
        pages,
        home: const ProfilePage(userId: 1, initialStream: 'bookmarks'),
      );
      await tester.scrollUntilVisible(
        find.text('Retained reply bookmark'),
        250,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      container.read(removedTopicsProvider.notifier).add(100);
      await tester.pumpAndSettle();
      expect(find.text('Removed topic bookmark'), findsNothing);
      expect(find.text('Removed opening post bookmark'), findsNothing);
      expect(find.text('Retained reply bookmark'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('other profile actions use the overflow menu for blocking', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _Profiles()
      ..configure = (_, props) {
        props['isOwnProfile'] = false;
        props['canMessage'] = true;
        props['canFollow'] = true;
        props['messageUrl'] = '/messages?userId=2&username=Bob&avatar=';
        (props['user'] as Map<String, dynamic>)
          ..['userId'] = 2
          ..['isSelf'] = false;
      };
    final users = _UserBlocks();
    await _pump(
      tester,
      repo,
      home: Theme(
        data: gfThemeData(Brightness.light),
        child: const PrivateNotesScope(
          ownerId: 1,
          notes: {},
          child: ProfilePage(userId: 2),
        ),
      ),
      currentUser: const CurrentUser(id: 1, username: 'owner'),
      users: users,
    );

    expect(find.byType(GfFollowButton), findsOneWidget);
    expect(find.byTooltip('新私信'), findsOneWidget);
    expect(find.byType(UserBlockButton), findsNothing);
    final actions = [
      tester.getRect(find.byType(PrivateNoteButton)),
      tester.getRect(find.byType(GfFollowButton)),
      tester.getRect(find.byTooltip('新私信')),
    ];
    final actionTops = actions.map((rect) => rect.top).toList()..sort();
    expect(actionTops.last - actionTops.first, lessThan(8));
    await tester.tap(find.byTooltip('更多功能'));
    await tester.pumpAndSettle();
    expect(find.text('屏蔽用户'), findsOneWidget);
    await tester.tap(find.text('屏蔽用户'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '屏蔽用户'));
    await tester.pumpAndSettle();
    expect(users.blocked, {2});

    await tester.tap(find.byTooltip('更多功能'));
    await tester.pumpAndSettle();
    expect(find.text('取消屏蔽'), findsOneWidget);
  });

  testWidgets(
    'initial profile skeleton matches the immersive header geometry',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _Profiles();
      final pending = Completer<PagePayload>();
      repo.pending['/u/1/activity/topics'] = pending;
      await _pump(
        tester,
        repo,
        settle: false,
        home: const MediaQuery(
          data: MediaQueryData(
            size: Size(390, 1000),
            padding: EdgeInsets.only(top: 47),
          ),
          child: ProfilePage(userId: 1),
        ),
      );
      final skeleton = find.byType(GfProfileSkeleton);
      expect(skeleton, findsOneWidget);
      final cover = tester.getRect(
        find.descendant(of: skeleton, matching: find.byType(GfSkeleton)).first,
      );
      expect(cover.top, 0);
      expect(cover.height, GfUserCard.coverHeightFor(390, topInset: 47));
      final avatar = find
          .descendant(
            of: skeleton,
            matching: find.byWidgetPredicate(
              (w) => w is GfSkeleton && w.radius == 999,
            ),
          )
          .first;
      final avatarRect = tester.getRect(avatar);
      expect(avatarRect.size, const Size.square(GfUserCardHeader.avatarSize));
      expect(avatarRect.top, cover.bottom - GfUserCardHeader.avatarSize / 2);
      expect(avatarRect.bottom, cover.bottom + GfUserCardHeader.avatarSize / 2);
      expect(
        tester
            .getSize(find.descendant(of: skeleton, matching: find.byType(Wrap)))
            .height,
        44,
        reason: 'Compact profile statistics remain on one line at 390px',
      );
      for (var i = 0; i < 5; i++) {
        expect(find.byKey(ValueKey('profile-skeleton-tab-$i')), findsOneWidget);
      }
      pending.complete(repo.response('/u/1/activity/topics'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const Key('profile-cover-image'))),
        cover,
      );
      expect(
        tester.getRect(
          find.byWidgetPredicate(
            (w) => w is GfAvatar && w.size == GfUserCardHeader.avatarSize,
          ),
        ),
        avatarRect,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('connection loading shows two tabs and people without a cover', (
    tester,
  ) async {
    final repo = _Profiles();
    final pending = Completer<PagePayload>();
    repo.pending['/u/1/following'] = pending;
    await _pump(
      tester,
      repo,
      settle: false,
      home: const ProfilePage.connections(userId: 1),
    );
    expect(find.byType(GfProfileSkeleton), findsNothing);
    expect(
      find.byKey(const Key('profile-connections-skeleton')),
      findsOneWidget,
    );
    for (var i = 0; i < 2; i++) {
      expect(find.byKey(ValueKey('profile-skeleton-tab-$i')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('profile-skeleton-tab-2')), findsNothing);
    expect(tester.takeException(), isNull);
    pending.complete(repo.response('/u/1/following'));
    await tester.pumpAndSettle();
    expect(find.byType(GfUserCardHeader), findsNothing);
  });

  testWidgets('immersive cover shares its sliver with the complete avatar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pump(
      tester,
      _Profiles(),
      home: const MediaQuery(
        data: MediaQueryData(
          size: Size(390, 900),
          padding: EdgeInsets.only(top: 47),
        ),
        child: ProfilePage(userId: 1),
      ),
    );
    final cover = tester.getRect(find.byKey(const Key('profile-cover-image')));
    final avatar = tester.getRect(
      find.byWidgetPredicate(
        (w) => w is GfAvatar && w.size == GfUserCardHeader.avatarSize,
      ),
    );
    expect(cover.top, 0);
    expect(cover.width, 390);
    expect(cover.height, GfUserCard.coverHeightFor(390, topInset: 47));
    expect(avatar.top, cover.bottom - GfUserCardHeader.avatarSize / 2);
    expect(avatar.bottom, cover.bottom + GfUserCardHeader.avatarSize / 2);
    final name = tester.getRect(
      find.descendant(
        of: find.byType(GfUserCard),
        matching: find.text('Alice'),
      ),
    );
    expect(
      name.top - cover.bottom,
      closeTo(GfUserCardHeader.actionHeightFor(TextScaler.noScaling), .01),
    );
    expect(
      name.top - avatar.bottom - GfUserCardHeader.avatarRing,
      closeTo(
        GfUserCardHeader.actionHeightFor(TextScaler.noScaling) -
            GfUserCardHeader.avatarOverlap,
        .01,
      ),
    );
    expect(
      find.ancestor(
        of: find.byWidgetPredicate(
          (w) => w is GfAvatar && w.size == GfUserCardHeader.avatarSize,
        ),
        matching: find.byType(SliverAppBar),
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('通知'), findsNothing);
    expect(
      tester
          .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
          .edgeOffset,
      103,
    );
    final appBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(
      find.descendant(of: find.byWidget(appBar), matching: find.text('Alice')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('own profile keeps edit target clear at 320px and 2x text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      _Profiles(),
      scale: 2,
      home: Theme(
        data: gfThemeData(Brightness.light),
        child: const ProfilePage(userId: 1),
      ),
    );
    final name = tester.getRect(
      find.descendant(
        of: find.byType(GfUserCard),
        matching: find.text('Alice'),
      ),
    );
    final avatar = tester.getRect(
      find.byWidgetPredicate(
        (widget) => widget is GfAvatar && widget.size == GfUserCardHeader.avatarSize,
      ),
    );
    final edit = tester.getRect(
      find.descendant(
        of: find.byType(GfUserCardHeader),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(edit.height, greaterThanOrEqualTo(44));
    expect(
      name.top,
      greaterThanOrEqualTo(avatar.bottom + GfUserCardHeader.avatarRing + 8),
    );
    expect(name.top, greaterThanOrEqualTo(edit.bottom + 4 - .01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('short profile keeps tabs above gestures with bio and badges', (
    tester,
  ) async {
    const size = Size(750, 358);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final repo = _Profiles()
      ..configure = (_, props) {
        final user = props['user'] as Map<String, dynamic>;
        user['bio'] = '同济学生，喜欢摄影和音乐。' * 18;
        user['signature'] = '今天也要加油';
        user['displayBadges'] = [
          {
            'code': 'starter',
            'type': 'achievement',
            'grantMode': 'auto',
            'name': '初来乍到',
            'description': '首帖',
            'iconType': 'asset',
            'iconKey': '',
            'iconUrl': '',
            'color': 'blue',
            'level': 'bronze',
            'isEnabled': true,
            'isWearable': true,
            'sortOrder': 0,
            'source': 'auto',
            'reason': '新成员',
            'grantedAt': '2026-09-20T08:00:00Z',
          },
        ];
      };
    await _pump(
      tester,
      repo,
      home: const MediaQuery(
        data: MediaQueryData(size: size, padding: EdgeInsets.only(bottom: 20)),
        child: ProfilePage(userId: 1, initialStream: 'bookmarks'),
      ),
    );
    expect(tester.takeException(), isNull);
    final tabs = find.byType(ProfileTabs, skipOffstage: false);
    expect(find.text('Alice'), findsWidgets);
    expect(tester.getBottomRight(tabs).dy, lessThanOrEqualTo(338));
    expect(_tab('收藏').hitTestable(), findsOneWidget);
    final toggle = find.byKey(const Key('profile-detail-toggle'));
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(44));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('今天也要加油'), findsOneWidget);
    expect(find.byKey(const Key('profile-badges-row')), findsOneWidget);
    final bio = find.text('同济学生，喜欢摄影和音乐。' * 18);
    expect(tester.getSize(bio).height, greaterThan(44));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(_tab('收藏').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('short split identity keeps the full profile layout', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(1280, 480);
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      _Profiles(),
      home: const MediaQuery(
        data: MediaQueryData(size: Size(1280, 480)),
        child: ProfilePage(userId: 1),
      ),
    );
    final pane = find.byKey(const Key('profile-identity-pane'));
    expect(pane, findsOneWidget);
    final stats = find.byKey(const Key('profile-stats-row'));
    expect(
      tester.getTopLeft(stats).dy,
      greaterThan(tester.getBottomLeft(find.text('同济学生')).dy),
    );
    expect(find.byKey(const Key('profile-detail-toggle')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // Widths exclude side insets. The DEV notice sits above these windows.
  for (final (size, bottom) in const [
    (duoCoverLandscapeHudNoticeSize, 34.0),
    (Size(750, 358), 20.0),
  ]) {
    testWidgets(
      'landscape profile shows the selected tab above $bottom at $size',
      (tester) async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = size;
        addTearDown(tester.view.reset);
        final repo = _Profiles();
        final pending = Completer<PagePayload>();
        repo.pending['/u/1/bookmarks'] = pending;
        await _pump(
          tester,
          repo,
          settle: false,
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              padding: EdgeInsets.only(bottom: bottom),
            ),
            child: Theme(
              data: gfThemeData(Brightness.light),
              child: const ProfilePage(userId: 1, initialStream: 'bookmarks'),
            ),
          ),
        );
        final cover = tester.getRect(
          find
              .descendant(
                of: find.byType(GfProfileSkeleton),
                matching: find.byType(GfSkeleton),
              )
              .first,
        );
        pending.complete(repo.response('/u/1/bookmarks'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(find.byKey(const Key('profile-cover-image'))),
          cover,
        );
        final tabs = find.byType(ProfileTabs);
        expect(
          tester.getBottomRight(tabs).dy,
          lessThanOrEqualTo(size.height - bottom),
        );
        expect(_tab('收藏').hitTestable(), findsOneWidget);
        expect(tester.getSize(_tab('收藏')).height, greaterThanOrEqualTo(44));
        for (final label in ['10', '20']) {
          expect(find.text(label).first.hitTestable(), findsOneWidget);
        }
        final avatar = tester.getRect(
          find.byWidgetPredicate(
            (w) => w is GfAvatar && w.size == GfUserCardHeader.avatarSize,
          ),
        );
        expect(avatar.top, greaterThanOrEqualTo(56));
        expect(avatar.size, const Size.square(76));
        await tester.tap(_tab('内容'));
        await tester.pumpAndSettle();
        await tester.dragFrom(
          Offset(168, size.height - bottom - 60),
          const Offset(0, -420),
        );
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(tabs).dy, closeTo(56, 1));
        await tester.tap(_tab('回复'));
        await tester.pumpAndSettle();
        expect(tester.widget<ProfileTabs>(tabs).index, 1);
        expect(tester.getTopLeft(tabs).dy, greaterThanOrEqualTo(56));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('collapsed profile reveals title with tabs below the toolbar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _pump(
      tester,
      _Profiles(),
      home: const MediaQuery(
        data: MediaQueryData(
          size: Size(390, 900),
          padding: EdgeInsets.only(top: 47),
        ),
        child: ProfilePage(userId: 1),
      ),
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Alice')),
      findsOneWidget,
    );
    expect(find.byType(GfGlassSurface), findsNothing);
    expect(tester.getRect(_tab('内容')).top, greaterThanOrEqualTo(103));
    _select(tester, '徽章');
    await tester.pumpAndSettle();
    expect(tester.getRect(_tab('徽章')).top, greaterThanOrEqualTo(103));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'collapsed iOS profile title and count align beside the back button',
    (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('origin')),
          ),
          GoRoute(
            path: '/profile',
            builder: (_, _) => Theme(
              data: gfThemeData(
                Brightness.light,
              ).copyWith(platform: TargetPlatform.iOS),
              child: const ProfilePage(userId: 1),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await _pump(tester, _Profiles(), router: router);
      router.push('/profile');
      await tester.pumpAndSettle();
      expect(find.byTooltip('通知'), findsNothing);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Alice')),
        findsNothing,
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -650));
      await tester.pumpAndSettle();
      final name = tester.getRect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Alice')),
      );
      final count = tester.getRect(
        find.descendant(of: find.byType(AppBar), matching: find.text('5 主题')),
      );
      final back = tester.getRect(find.byTooltip('返回'));
      expect(name.left - back.right, inInclusiveRange(0, 12));
      expect(count.left, closeTo(name.left, .01));
      expect(count.top, greaterThanOrEqualTo(name.bottom));
      expect(back.width, greaterThanOrEqualTo(44));
      expect(back.height, greaterThanOrEqualTo(44));
      expect(find.byType(GfGlassSurface), findsNothing);
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/');
      expect(find.text('origin'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (following, mutual, locale) in [
    (false, false, const Locale('zh')),
    (true, false, const Locale('zh')),
    (true, true, const Locale('de')),
  ]) {
    testWidgets(
      'peer profile keeps wrapped actions above identity at 320px and 2x text (following=$following, mutual=$mutual, locale=$locale)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repo = _Profiles()
          ..configure = (_, props) {
            props.addAll(
              peerProfilePayloadJson()['props'] as Map<String, dynamic>,
            );
            (props['user'] as Map<String, dynamic>)
              ..['isFollowing'] = following
              ..['isMutualFollowing'] = mutual;
          };
        await _pump(
          tester,
          repo,
          scale: 2,
          locale: locale,
          currentUser: const CurrentUser(id: 1, username: 'alice'),
          home: Theme(
            data: gfThemeData(Brightness.light),
            child: const PrivateNotesScope(
              ownerId: 1,
              notes: {},
              child: ProfilePage(userId: 2),
            ),
          ),
        );
        final header = tester.getRect(find.byType(GfUserCardHeader));
        final name = tester.getRect(
          find.descendant(
            of: find.byType(GfUserCard),
            matching: find.text('Bob'),
          ),
        );
        final l10n = AppLocalizations.of(
          tester.element(find.byType(ProfilePage)),
        );
        final actions = [
          tester.getRect(find.byType(PrivateNoteButton)),
          tester.getRect(find.byType(GfFollowButton)),
          tester.getRect(find.byTooltip(l10n.messagesNew)),
        ];
        expect(actions.map((rect) => rect.top).toSet().length, greaterThan(1));
        for (final action in actions) {
          expect(action.width, greaterThanOrEqualTo(44));
          expect(action.height, greaterThanOrEqualTo(44));
          expect(action.bottom, lessThanOrEqualTo(header.bottom));
          expect(action.bottom, lessThanOrEqualTo(name.top - 4));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
    testWidgets(
      'reply thread actions align together beneath the body at $width/$scale',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await _pump(
          tester,
          _Profiles()..configure = _contentFixture,
          scale: scale,
          currentUser: const CurrentUser(id: 1, username: 'alice'),
          home: const ProfilePage(userId: 1, initialStream: 'replies'),
        );
        await _showContent(tester, GfReplyThreadCard);
        expect(tester.takeException(), isNull);
        final card = find.byType(GfReplyThreadCard).first;
        final body = tester.getRect(
          find.descendant(of: card, matching: find.text('reply-0')),
        );
        final like = tester.getRect(
          find.descendant(of: card, matching: find.byTooltip('点赞')),
        );
        final bookmark = tester.getRect(
          find.descendant(
            of: card,
            matching: find.byWidgetPredicate(
              (widget) => widget is IconButton && widget.tooltip == '收藏',
            ),
          ),
        );
        expect(bookmark.center.dy, closeTo(like.center.dy, .5));
        expect(like.top, greaterThanOrEqualTo(body.bottom));
        for (final target in [like, bookmark]) {
          expect(target.width, greaterThanOrEqualTo(44));
          expect(target.height, greaterThanOrEqualTo(44));
        }
        expect(like.overlaps(bookmark), isFalse);
        expect(
          find.descendant(
            of: card,
            matching: find.byWidgetPredicate(
              (widget) => widget is GfSymbol && widget.name == 'heart',
            ),
          ),
          findsOneWidget,
        );
      },
    );
  }

  for (final fail in [false, true]) {
    testWidgets(
      'profile write survives late refresh and reconciles later (fail=$fail)',
      (tester) async {
        final repo = _Profiles()..configure = _contentFixture;
        final actions = _ContentActions();
        await _pump(
          tester,
          repo,
          topics: actions,
          currentUser: const CurrentUser(id: 1, username: 'alice'),
          home: const ProfilePage(userId: 1, initialStream: 'topics'),
        );
        await _showContent(tester, GfTopicCard);
        final card = tester.widget<GfTopicCard>(find.byType(GfTopicCard).first);
        final result = card.onLike!(true);
        await tester.pump();
        expect(
          tester.widget<GfTopicCard>(find.byType(GfTopicCard).first).liked,
          isTrue,
        );
        expect(
          await card.onBookmark!(true),
          isFalse,
        ); // serialize same-content writes
        final pending = Completer<PagePayload>();
        repo.pending['/u/1/activity/topics'] = pending;
        final refresh = tester
            .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
            .onRefresh();
        await tester.pump();
        if (fail) {
          actions.write.completeError(StateError('write failed'));
        } else {
          actions.write.complete(true);
        }
        expect(await result, !fail);
        final stale = repo.response('/u/1/activity/topics');
        pending.complete(stale);
        await refresh;
        await tester.pumpAndSettle();
        final restored = tester.widget<GfTopicCard>(
          find.byType(GfTopicCard).first,
        );
        expect(restored.liked, !fail);
        expect(restored.likeCount, fail ? 2 : 3);
        repo.pending.clear();
        await tester
            .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
            .onRefresh();
        await tester.pumpAndSettle();
        expect(
          tester.widget<GfTopicCard>(find.byType(GfTopicCard).first).liked,
          isFalse,
        );
        expect(actions.writes, [(100, false, 1)]);
      },
    );
  }
  testWidgets('reply parent avatar opens the anonymous profile', (tester) async {
    final repo = _Profiles()
      ..configure = (path, props) {
        _contentFixture(path, props);
        final reply = (props['replies'] as List).first as Map<String, dynamic>;
        reply['parentAuthor'] = {
          'id': 0,
          'username': 'Anonymous',
          'publicUid': 'persona-parent',
          'avatarUrl': '',
        };
      };
    final router = GoRouter(
      initialLocation: '/u/1',
      routes: [
        GoRoute(
          path: '/u/1',
          builder: (_, _) => const ProfilePage(userId: 1, initialStream: 'replies'),
        ),
        GoRoute(
          path: '/a/:uid',
          builder: (_, state) => Scaffold(body: Text(state.pathParameters['uid']!)),
        ),
        GoRoute(
          path: '/p/:route(.*)',
          builder: (_, _) => const Scaffold(body: Text('Parent discussion')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await _pump(tester, repo, router: router);
    await _showContent(tester, GfReplyThreadCard);
    await tester.tap(find.byKey(const ValueKey('reply-thread-parent-avatar')));
    await tester.pumpAndSettle();
    expect(find.text('persona-parent'), findsOneWidget);
  });

  testWidgets(
    'detail return updates retained topics and activity without refetch or scroll reset',
    (tester) async {
      final repo = _Profiles()..configure = _contentFixture;
      final router = GoRouter(
        initialLocation: '/u/1',
        routes: [
          GoRoute(
            path: '/u/1',
            builder: (_, _) =>
                const ProfilePage(userId: 1, initialStream: 'topics'),
          ),
          GoRoute(
            path: '/p/:id',
            builder: (_, _) => const Scaffold(body: Text('detail')),
          ),
        ],
      );
      addTearDown(router.dispose);
      final container = await _pump(
        tester,
        repo,
        router: router,
        currentUser: const CurrentUser(id: 1, username: 'alice'),
      );
      await _showContent(tester, GfTopicCard);
      final position = _innerPosition(tester);
      final offset = position.pixels;
      tester.widget<GfTopicCard>(find.byType(GfTopicCard).first).onTap!();
      await tester.pumpAndSettle();
      container.read(topicReturnStatesProvider)[100] = (
        unseen: false,
        liked: true,
        bookmarked: true,
        reposted: false,
        likeCount: 3,
        repostCount: 0,
        replyCount: 0,
        viewCount: 1,
      );
      router.pop();
      await tester.pumpAndSettle();
      final card = tester.widget<GfTopicCard>(find.byType(GfTopicCard).first);
      expect(card.liked, isTrue);
      expect(card.bookmarked, isTrue);
      expect(card.likeCount, 3);
      expect(position.pixels, offset);
      expect(repo.paths, ['/u/1/activity/topics']);
      _select(tester, '回复');
      await tester.pumpAndSettle();
      await _showContent(tester, GfReplyThreadCard);
      // This fresh read is authoritative, then the next detail handoff updates it.
      tester
          .widget<GfReplyThreadCard>(find.byType(GfReplyThreadCard).first)
          .onTap!();
      await tester.pumpAndSettle();
      container.read(postReturnStatesProvider)[100] = (
        liked: true,
        bookmarked: false,
        likeCount: 4,
      );
      router.pop();
      await tester.pumpAndSettle();
      final replyCard = find.byType(GfReplyThreadCard).first;
      expect(
        find.descendant(
          of: replyCard,
          matching: find.byWidgetPredicate(
            (widget) => widget is GfSymbol && widget.name == 'heart-filled',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: replyCard, matching: find.text('4')),
        findsOneWidget,
      );
      _select(tester, '内容');
      await tester.pumpAndSettle();
      expect(
        tester.widget<GfTopicCard>(find.byType(GfTopicCard).first).bookmarked,
        isTrue,
      );
    },
  );

  testWidgets(
    'reply return state stays separate from a topic with the same ID',
    (tester) async {
      final repo = _Profiles()..configure = _contentFixture;
      final router = GoRouter(
        initialLocation: '/u/1',
        routes: [
          GoRoute(
            path: '/u/1',
            builder: (_, _) =>
                const ProfilePage(userId: 1, initialStream: 'replies'),
          ),
          GoRoute(
            path: '/p/:id',
            builder: (_, _) => const Scaffold(body: Text('detail')),
          ),
        ],
      );
      addTearDown(router.dispose);
      final container = await _pump(
        tester,
        repo,
        router: router,
        currentUser: const CurrentUser(id: 1, username: 'alice'),
      );
      await _showContent(tester, GfReplyThreadCard);
      tester
          .widget<GfReplyThreadCard>(find.byType(GfReplyThreadCard).first)
          .onTap!();
      await tester.pumpAndSettle();
      container.read(postReturnStatesProvider)[100] = (
        liked: true,
        bookmarked: true,
        likeCount: 9,
      );
      router.pop();
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(GfReplyThreadCard).first,
          matching: find.byWidgetPredicate(
            (widget) => widget is GfSymbol && widget.name == 'heart-filled',
          ),
        ),
        findsOneWidget,
      );
      _select(tester, '内容');
      await tester.pumpAndSettle();
      await _showContent(tester, GfTopicCard);
      expect(
        tester.widget<GfTopicCard>(find.byType(GfTopicCard).first).liked,
        isFalse,
      );
    },
  );

  testWidgets('profile topics expose viewer interaction actions', (
    tester,
  ) async {
    final repo = _Profiles()
      ..configure = (_, props) {
        final home = homePayloadJson()['props'] as Map<String, dynamic>;
        props['topics'] = [
          {
            ...(home['topics'] as List).first as Map<String, dynamic>,
            'liked': true,
            'bookmarked': true,
          },
        ];
      };
    await _pump(
      tester,
      repo,
      home: const ProfilePage(userId: 1, initialStream: 'topics'),
    );
    await tester.scrollUntilVisible(
      find.byType(GfTopicCard).first,
      300,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final card = tester.widget<GfTopicCard>(find.byType(GfTopicCard).first);
    expect(card.liked, isTrue);
    expect(card.bookmarked, isTrue);
    expect(card.onLike, isNotNull);
    expect(card.onBookmark, isNotNull);
  });

  testWidgets('older tab response cannot overwrite a newer relationship read', (
    tester,
  ) async {
    final repo = _Profiles()
      ..configure = (path, props) {
        if (path.endsWith('/followers')) {
          props['followers'] = [
            {
              ...(props['following'] as List).first as Map<String, dynamic>,
              'isFollowing': true,
            },
          ];
        }
      };
    await _pump(tester, repo, home: const ProfilePage.connections(userId: 1));
    final pending = Completer<PagePayload>();
    repo.pending['/u/1/following'] = pending;
    final refresh = tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pump();
    _select(tester, '粉丝');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(GfFollowButton, '已关注'), findsOneWidget);
    pending.complete(repo.response('/u/1/following'));
    await refresh;
    await tester.pumpAndSettle();
    _select(tester, '关注');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(GfFollowButton, '已关注'), findsOneWidget);
  });

  testWidgets('post-mutation refresh reconciles external follow changes', (
    tester,
  ) async {
    final repo = _Profiles();
    final actions = _FollowActions();
    await _pump(
      tester,
      repo,
      home: const ProfilePage.connections(userId: 1),
      topics: actions,
      currentUser: const CurrentUser(id: 1, username: 'alice'),
    );
    await tester.tap(find.widgetWithText(GfFollowButton, '关注'));
    await tester.pump();
    actions.pending.complete(true);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(GfFollowButton, '已关注'), findsOneWidget);
    // Another device unfollowed after this mutation settled.
    await tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(GfFollowButton, '关注'), findsOneWidget);
  });

  testWidgets('guest connection action opens login without following', (
    tester,
  ) async {
    final repo = _Profiles();
    final actions = _FollowActions();
    final router = GoRouter(
      initialLocation: '/u/1/following',
      routes: [
        GoRoute(
          path: '/u/1/following',
          builder: (_, _) => const ProfilePage.connections(userId: 1),
        ),
        GoRoute(
          path: '/login',
          builder: (_, _) => const Scaffold(body: Text('login-target')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await _pump(tester, repo, router: router, topics: actions);
    await tester.tap(find.widgetWithText(GfFollowButton, '关注'));
    await tester.pumpAndSettle();
    expect(find.text('login-target'), findsOneWidget);
    expect(router.state.uri.queryParameters['returnTo'], '/u/1/following');
    expect(actions.calls, 0);
  });

  testWidgets('pending connection mutation is discarded at account boundary', (
    tester,
  ) async {
    final repo = _Profiles();
    final actions = _FollowActions();
    final container = await _pump(
      tester,
      repo,
      home: const ProfilePage.connections(userId: 1),
      topics: actions,
      currentUser: const CurrentUser(id: 1, username: 'alice'),
    );
    await tester.tap(find.widgetWithText(GfFollowButton, '关注'));
    await tester.pump();
    container.read(offlineCacheEpochProvider.notifier).invalidate();
    await tester.pumpAndSettle();
    actions.pending.complete(true);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(GfFollowButton, '关注'), findsOneWidget);
    expect(
      tester.widget<GfFollowButton>(find.byType(GfFollowButton)).busy,
      isFalse,
    );
  });

  testWidgets(
    'connection follow rolls back on failure without opening profile',
    (tester) async {
      final repo = _Profiles();
      final actions = _FollowActions();
      await _pump(
        tester,
        repo,
        home: const ProfilePage.connections(userId: 1),
        topics: actions,
        currentUser: const CurrentUser(id: 1, username: 'alice'),
      );
      expect(find.text('@bob'), findsOneWidget);
      final toggle = tester
          .widget<GfFollowButton>(find.byType(GfFollowButton))
          .onPressed!;
      toggle();
      toggle();
      expect(actions.calls, 1);
      await tester.pump();
      expect(
        tester.widget<GfFollowButton>(find.byType(GfFollowButton)).busy,
        isTrue,
      );
      actions.pending.completeError(StateError('unavailable'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(GfFollowButton, '关注'), findsOneWidget);
      expect(
        tester.widget<GfFollowButton>(find.byType(GfFollowButton)).busy,
        isFalse,
      );
      expect(repo.paths, ['/u/1/following']);
    },
  );

  testWidgets(
    'late connection read cannot undo follow and self has no action',
    (tester) async {
      final repo = _Profiles();
      final actions = _FollowActions();
      await _pump(
        tester,
        repo,
        home: const ProfilePage.connections(userId: 1),
        topics: actions,
        currentUser: const CurrentUser(id: 1, username: 'alice'),
      );
      await tester.tap(find.widgetWithText(GfFollowButton, '关注'));
      await tester.pump();
      final pending = Completer<PagePayload>();
      repo.pending['/u/1/following'] = pending;
      final refresh = tester
          .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
          .onRefresh();
      await tester.pump();
      actions.pending.complete(true);
      await tester.pump();
      pending.complete(repo.response('/u/1/following'));
      await refresh;
      await tester.pumpAndSettle();
      expect(find.widgetWithText(GfFollowButton, '已关注'), findsOneWidget);
      repo.pending.clear();
      repo.configure = (_, props) =>
          (props['following'] as List).first['isSelf'] = true;
      await tester
          .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();
      expect(find.byType(GfFollowButton), findsNothing);
    },
  );

  testWidgets(
    'liked content uses its author and bookmarks retain reply floor',
    (tester) async {
      final repo = _Profiles()
        ..configure = (_, props) {
          final author = {
            'id': 77,
            'username': 'post-author',
            'nickname': 'Post Author',
            'avatarUrl': '',
          };
          props['likes'] = [
            {
              'id': 1,
              'topicId': 9,
              'title': 'Liked topic',
              'url': '/p/9',
              'likedAt': '2026-01-01',
              'author': author,
              'excerpt': 'Original body',
            },
          ];
          props['bookmarks'] = [
            {
              'id': 1,
              'type': 'post',
              'topicId': 9,
              'postId': 42,
              'postNo': 7,
              'title': 'Saved reply',
              'url': '/p/post/9/7#post-42',
              'bookmarkedAt': '2026-01-01',
              'author': author,
              'excerpt': 'Reply body',
            },
          ];
        };
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const ProfilePage(userId: 1)),
          GoRoute(
            path: '/p/:id',
            builder: (_, state) =>
                Text('floor=${state.uri.queryParameters['postNo']}'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await _pump(tester, repo, router: router);
      _select(tester, '赞过');
      await tester.pumpAndSettle();
      var row = tester.widget<GfContentRow>(find.byType(GfContentRow).first);
      expect(row.author, 'Post Author');
      expect(row.text, 'Original body');
      _select(tester, '收藏');
      await tester.pumpAndSettle();
      row = tester.widget<GfContentRow>(find.byType(GfContentRow).first);
      expect(row.author, 'Post Author');
      expect(row.text, 'Reply body');
      row.onTap!();
      await tester.pumpAndSettle();
      expect(find.text('floor=7'), findsOneWidget);
    },
  );

  testWidgets(
    'profile tabs expand only the selected label and retain tooltips',
    (tester) async {
      await _pump(tester, _Profiles());
      void expectLabel(String label, {required bool expanded}) {
        final tab = _tab(label);
        expect(tab, findsOneWidget);
        // The tab icon, plus the lock badge on a restricted section.
        expect(
          find.descendant(of: tab, matching: find.byType(GfSymbol)),
          findsWidgets,
        );
        final opacity = find.descendant(
          of: tab,
          matching: find.byType(AnimatedOpacity),
        );
        expect(
          tester.widget<AnimatedOpacity>(opacity).opacity,
          expanded ? 1 : 0,
        );
        final clip = find.descendant(of: tab, matching: find.byType(ClipRect));
        expect(tester.getSize(clip).width, expanded ? greaterThan(0) : 0);
        final cell = find.descendant(of: tab, matching: find.byType(InkWell));
        expect(tester.getSize(cell).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(cell).height, greaterThanOrEqualTo(48));
      }

      expectLabel('内容', expanded: true);
      for (final label in ['回复', '赞过', '收藏', '徽章']) {
        expectLabel(label, expanded: false);
      }
      _select(tester, '回复');
      await tester.pumpAndSettle();
      expectLabel('内容', expanded: false);
      expectLabel('回复', expanded: true);
    },
  );

  testWidgets('profile tab selection respects reduced motion', (tester) async {
    await _pump(tester, _Profiles(), disableAnimations: true);
    _select(tester, '赞过');
    await tester.pump();
    final indicator = find.byKey(const ValueKey('profile-tab-indicator'));
    final selected = find.byKey(const ValueKey('profile-tab-segment-3'));
    final rect = tester.getRect(indicator);
    expect(rect.center.dx, closeTo(tester.getRect(selected).center.dx, .1));
    await tester.pump(const Duration(milliseconds: 110));
    expect(tester.getRect(indicator), rect);
    final opacity = tester.widget<AnimatedOpacity>(
      find.descendant(of: _tab('赞过'), matching: find.byType(AnimatedOpacity)),
    );
    expect(opacity.duration, Duration.zero);
    expect(opacity.opacity, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'profile tab segments stay contiguous as the active segment moves',
    (tester) async {
      await _pump(tester, _Profiles());
      const labels = ['内容', '回复', '转发', '赞过', '收藏', '徽章'];
      Finder cell(String label) => find
          .descendant(of: _tab(label), matching: find.byType(InkWell))
          .first;
      void expectNoGaps() {
        final rects = [for (final label in labels) tester.getRect(cell(label))];
        for (var i = 0; i < rects.length - 1; i++) {
          expect(rects[i].right, closeTo(rects[i + 1].left, .1));
        }
      }

      expectNoGaps();
      var segment = find.byKey(const ValueKey('profile-tab-segment-0')).first;
      final underline = find
          .byKey(const ValueKey('profile-tab-indicator'))
          .first;
      final start = tester.getRect(segment).center.dx;
      expect(tester.getRect(underline).width, greaterThan(40));

      _select(tester, '赞过');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      expectNoGaps();
      segment = find.byKey(const ValueKey('profile-tab-segment-3')).first;
      final halfway = tester.getRect(segment).center.dx;
      expect(halfway, greaterThan(start));
      await tester.pumpAndSettle();
      expect(tester.getRect(segment).center.dx, greaterThan(halfway));
    },
  );

  testWidgets('profile tab taps animate icons and labels quickly', (
    tester,
  ) async {
    await _pump(tester, _Profiles());
    final from = _tab('内容').first;
    final to = _tab('赞过').first;
    final indicator = find.byKey(const ValueKey('profile-tab-indicator')).first;
    final start = tester.getRect(indicator).center.dx;

    await tester.tap(to);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    final fromLabel = tester.widget<AnimatedOpacity>(
      find.descendant(of: from, matching: find.byType(AnimatedOpacity)).first,
    );
    final toLabel = tester.widget<AnimatedOpacity>(
      find.descendant(of: to, matching: find.byType(AnimatedOpacity)).first,
    );
    final toIcon = tester.widget<AnimatedScale>(
      find.descendant(of: to, matching: find.byType(AnimatedScale)).first,
    );
    expect(fromLabel.opacity, greaterThan(0));
    expect(fromLabel.opacity, lessThan(1));
    expect(toLabel.opacity, greaterThan(0));
    expect(toLabel.opacity, lessThan(1));
    expect(toIcon.scale, greaterThan(.96));
    expect(toIcon.scale, lessThan(1));
    expect(tester.getRect(indicator).center.dx, greaterThan(start));
    expect(
      tester.getRect(indicator).center.dx,
      lessThan(tester.getRect(to).center.dx),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('profile icons and labels follow a held swipe', (tester) async {
    await _pump(tester, _Profiles());
    final Rect viewport = tester.getRect(find.byType(CustomScrollView));
    final gesture = await tester.startGesture(
      Offset(viewport.center.dx, viewport.bottom - 48),
    );
    await gesture.moveBy(
      const Offset(-32, 0),
      timeStamp: const Duration(milliseconds: 16),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(
      const Offset(-60, 0),
      timeStamp: const Duration(milliseconds: 32),
    );
    await tester.pump(const Duration(milliseconds: 16));

    final nextTab = _tab('回复').first;
    final label = tester.widget<AnimatedOpacity>(
      find
          .descendant(of: nextTab, matching: find.byType(AnimatedOpacity))
          .first,
    );
    final icon = tester.widget<AnimatedScale>(
      find.descendant(of: nextTab, matching: find.byType(AnimatedScale)).first,
    );
    expect(label.opacity, greaterThan(0));
    expect(label.opacity, lessThan(1));
    expect(icon.scale, greaterThan(.9));
    expect(icon.scale, lessThan(1));
    expect(
      tester
          .getSize(
            find.descendant(of: nextTab, matching: find.byType(ClipRect)).first,
          )
          .width,
      greaterThan(0),
    );
    await gesture.up(timeStamp: const Duration(milliseconds: 48));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'profile tabs support keyboard activation and selected semantics',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, _Profiles());
      final tabText = find.descendant(
        of: _tab('赞过'),
        matching: find.text('赞过'),
      );
      Focus.of(tester.element(tabText)).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.bySemanticsLabel('赞过'));
      expect(
        node.getSemanticsData().flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
      semantics.dispose();
    },
  );

  testWidgets(
    'profile streams retain loaded content and independent scroll offsets',
    (tester) async {
      final repo = _Profiles();
      await _pump(tester, repo);
      ScrollPosition scroll = _innerPosition(tester);
      scroll.jumpTo(1100);
      await tester.pump();
      _select(tester, '赞过');
      await tester.pumpAndSettle();
      scroll = _innerPosition(tester);
      scroll.jumpTo(850);
      await tester.pump();
      _select(tester, '内容');
      await tester.pumpAndSettle();
      expect(
        repo.paths.where((path) => path == '/u/1/activity/topics'),
        hasLength(1),
      );
      scroll = _innerPosition(tester);
      expect(scroll.pixels, 1100);
      _select(tester, '赞过');
      await tester.pumpAndSettle();
      expect(repo.paths.where((path) => path.endsWith('/likes')), hasLength(1));
      scroll = _innerPosition(tester);
      expect(scroll.pixels, 850);
    },
  );

  testWidgets(
    'unloaded profile stream keeps the immersive header above its skeleton',
    (tester) async {
      final repo = _Profiles();
      final pending = Completer<PagePayload>();
      repo.pending['/u/1/activity/likes'] = pending;
      await _pump(tester, repo);
      final cover = tester.getRect(
        find.byKey(const Key('profile-cover-image')),
      );
      final card = tester.getRect(find.byType(GfUserCard));
      _select(tester, '赞过');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        tester.getRect(find.byKey(const Key('profile-cover-image'))),
        cover,
      );
      expect(tester.getRect(find.byType(GfUserCard)), card);
      expect(find.byTooltip('通知'), findsNothing);
      expect(_tab('赞过'), findsOneWidget);
      expect(find.byType(GfSkeleton), findsWidgets);
      expect(find.byType(GfLoadingIndicator), findsNothing);
      expect(find.text('like-0'), findsNothing);
      pending.complete(repo.response('/u/1/activity/likes'));
      await tester.pumpAndSettle();
      expect(find.byType(GfSkeleton), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'leaving the profile cancels the active read and ignores its completion',
    (tester) async {
      final repo = _Profiles();
      final pending = Completer<PagePayload>();
      repo.pending['/u/1/activity/likes'] = pending;
      await _pump(tester, repo);
      _select(tester, '赞过');
      await tester.pump();
      final token = repo.readTokens['/u/1/activity/likes']!.single!;
      await tester.pumpWidget(const SizedBox.shrink());
      expect(token.isCancelled, isTrue);
      pending.complete(repo.response('/u/1/activity/likes'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  for (final loaded in [false, true]) {
    testWidgets(
      'own profile returns to the shell without a duplicate notification action (loaded=$loaded)',
      (tester) async {
        final repo = _Profiles();
        final pending = Completer<PagePayload>();
        if (!loaded) repo.pending['/u/1/activity/topics'] = pending;
        final router = GoRouter(
          initialLocation: '/notifications',
          routes: [
            StatefulShellRoute.indexedStack(
              builder: (_, _, shell) => Scaffold(body: shell),
              branches: [
                StatefulShellBranch(
                  routes: [
                    GoRoute(
                      path: '/notifications',
                      builder: (_, _) => const Text('notification branch'),
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(path: '/profile', builder: (_, _) => const ProfilePage()),
          ],
        );
        addTearDown(router.dispose);
        await _pump(
          tester,
          repo,
          router: router,
          currentUser: const CurrentUser(id: 1, username: 'alice'),
        );
        router.push('/profile');
        if (loaded) {
          await tester.pumpAndSettle();
          expect(find.byType(GfGlassIconButton), findsWidgets);
        } else {
          for (var i = 0; i < 5; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
        expect(find.byTooltip('通知'), findsNothing);
        router.pop();
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/notifications');
        expect(router.canPop(), isFalse);
        expect(find.byType(ProfilePage), findsNothing);
        expect(find.text('notification branch'), findsOneWidget);
        if (!loaded) {
          expect(
            repo.readTokens['/u/1/activity/topics']!.single!.isCancelled,
            isTrue,
          );
          pending.complete(repo.response('/u/1/activity/topics'));
          await tester.pump();
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'profile cancels an inactive read and reloads it without accepting its late response',
    (tester) async {
      final repo = _Profiles();
      final pending = Completer<PagePayload>();
      repo.pending['/u/1/activity/likes'] = pending;
      await _pump(tester, repo);
      _select(tester, '赞过');
      await tester.pump();
      final cancelledRead = repo.readTokens['/u/1/activity/likes']!.single!;
      expect(cancelledRead.isCancelled, isFalse);
      _select(tester, '内容');
      await tester.pumpAndSettle();
      expect(cancelledRead.isCancelled, isTrue);
      pending.complete(repo.response('/u/1/activity/likes'));
      await tester.pumpAndSettle();
      expect(find.text('like-0'), findsNothing);
      _select(tester, '赞过');
      await tester.pumpAndSettle();
      expect(repo.paths.where((path) => path.endsWith('/likes')), hasLength(2));
      _innerPosition(tester).jumpTo(0);
      await tester.pump();
      expect(find.text('like-0'), findsOneWidget);
    },
  );

  testWidgets(
    'profile follower statistic navigates to the real public stream',
    (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const ProfilePage(userId: 1)),
          GoRoute(
            path: '/u/1/followers',
            builder: (_, _) => const ProfilePage.connections(
              userId: 1,
              initialStream: 'followers',
            ),
          ),
        ],
      );
      addTearDown(router.dispose);
      await _pump(tester, _Profiles(), router: router);
      await tester.tap(
        find.descendant(of: find.byType(GfUserCard), matching: find.text('粉丝')),
      );
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/u/1/followers');
    },
  );
  testWidgets(
    'public profile connections use real routes and return to preserved content',
    (tester) async {
      final repo = _Profiles()
        ..configure = (_, props) {
          props['isOwnProfile'] = false;
          (props['user'] as Map<String, dynamic>)['isSelf'] = false;
        };
      final router = GoRouter(
        initialLocation: '/u/1',
        routes: appRouter.configuration.routes,
      );
      addTearDown(router.dispose);
      await _pump(tester, repo, router: router);
      expect(_tab('收藏'), findsNothing);
      final stat = find.descendant(
        of: find.byType(GfUserCard),
        matching: find.text('关注'),
      );
      await tester.tap(stat);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/u/1/following');
      expect(repo.paths, contains('/u/1/following'));
      expect(find.byType(GfUserCard), findsNothing);
      expect(find.text('@alice'), findsOneWidget);
      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/u/2');
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Bob'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(
        repo.paths.where((p) => p == '/u/1/activity/topics'),
        hasLength(1),
      );
    },
  );

  testWidgets(
    'own connections require login for guests without fetching a user',
    (tester) async {
      final repo = _Profiles();
      await _pump(tester, repo, home: const ProfilePage.connections());
      expect(repo.paths, isEmpty);
      expect(find.widgetWithText(GfButton, '登录'), findsOneWidget);
    },
  );

  testWidgets(
    'connection pagination is cancelled when hidden and resumes from its retained cursor',
    (tester) async {
      final repo = _Profiles()
        ..configure = (path, props) {
          if (path == '/u/1/following') {
            props['pagination'] = {
              'page': 1,
              'nextPage': 2,
              'hasNext': true,
              'nextUrl': '/u/1/following?page=2',
            };
          }
          if (path.endsWith('page=2')) {
            props['following'] = [
              {
                'id': 4,
                'username': 'dan',
                'nickname': 'Dan',
                'avatarUrl': '',
                'bio': '',
                'url': '/u/4',
              },
            ];
          }
        };
      final pending = Completer<PagePayload>();
      repo.pending['/u/1/following?page=2'] = pending;
      await _pump(
        tester,
        repo,
        home: const ProfilePage.connections(userId: 1),
        settle: false,
      );
      expect(repo.paths, contains('/u/1/following?page=2'));
      final cancelledPage = repo.readTokens['/u/1/following?page=2']!.single!;
      _select(tester, '粉丝');
      await tester.pumpAndSettle();
      expect(cancelledPage.isCancelled, isTrue);
      pending.complete(repo.response('/u/1/following?page=2'));
      await tester.pumpAndSettle();
      expect(find.text('Dan'), findsNothing);
      _select(tester, '关注');
      await tester.pumpAndSettle();
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('Dan'), findsOneWidget);
      expect(
        repo.paths.where((p) => p.startsWith('/u/1/following')),
        hasLength(3),
      );
    },
  );

  testWidgets(
    'connection pagination error preserves rows and waits for explicit retry',
    (tester) async {
      final repo = _Profiles()
        ..configure = (path, props) {
          if (path == '/u/1/following') {
            props['pagination'] = {
              'page': 1,
              'nextPage': 2,
              'hasNext': true,
              'nextUrl': '/u/1/following?page=2',
            };
          }
        };
      repo.failures.add('/u/1/following?page=2');
      await _pump(tester, repo, home: const ProfilePage.connections(userId: 1));
      expect(find.text('Bob'), findsOneWidget);
      expect(
        tester.widget<GfListFooter>(find.byType(GfListFooter)).error,
        isNotNull,
      );
      await tester.pump(const Duration(seconds: 2));
      expect(repo.paths.where((p) => p.endsWith('page=2')), hasLength(1));
      repo.failures.clear();
      tester.widget<GfListFooter>(find.byType(GfListFooter)).onLoadMore();
      await tester.pumpAndSettle();
      expect(
        find.text('Bob'),
        findsOneWidget,
        reason: 'overlapping pages are deduplicated',
      );
      expect(repo.paths.where((p) => p.endsWith('page=2')), hasLength(2));
    },
  );

  testWidgets('refresh invalidates an older pending pagination response', (
    tester,
  ) async {
    final repo = _Profiles()
      ..configure = (path, props) {
        if (path == '/u/1/following') {
          props['pagination'] = {
            'page': 1,
            'nextPage': 2,
            'hasNext': true,
            'nextUrl': '/u/1/following?page=2',
          };
        }
        if (path.endsWith('page=2')) props['following'] = [];
      };
    final pending = Completer<PagePayload>();
    repo.pending['/u/1/following?page=2'] = pending;
    await _pump(
      tester,
      repo,
      home: const ProfilePage.connections(userId: 1),
      settle: false,
    );
    repo.configure = (_, props) {
      props['following'] = [];
    };
    await tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
    pending.complete(repo.response('/u/1/following?page=2'));
    await tester.pumpAndSettle();
    expect(find.text('Bob'), findsNothing);
    expect(find.byType(GfListFooter), findsNothing);
  });

  testWidgets(
    'profile account boundary clears cached content and rejects old responses',
    (tester) async {
      final repo = _Profiles();
      final pending = Completer<PagePayload>();
      repo.pending['/u/1/activity/likes'] = pending;
      final container = await _pump(tester, repo);
      _select(tester, '赞过');
      await tester.pump();
      final old = repo.response('/u/1/activity/likes');
      final oldRead = repo.readTokens['/u/1/activity/likes']!.single!;
      repo.pending.clear();
      repo.configure = (_, props) {
        props['likes'] = [];
      };
      container.read(offlineCacheEpochProvider.notifier).invalidate();
      await tester.pumpAndSettle();
      expect(oldRead.isCancelled, isTrue);
      pending.complete(old);
      await tester.pumpAndSettle();
      _innerPosition(tester).jumpTo(0);
      await tester.pump();
      expect(find.text('暂无点赞'), findsOneWidget);
      expect(find.text('like-0'), findsNothing);
    },
  );

  for (final width in [320.0, 1200.0]) {
    testWidgets('profile tabs and statistics support 2x text at width $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _pump(tester, _Profiles(), scale: 2);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(CustomScrollView)).width,
        lessThanOrEqualTo(760),
      );
      final scroll = _innerPosition(tester);
      scroll.jumpTo(1000);
      await tester.pump();
      await tester.ensureVisible(_tab('徽章'));
      await tester.tap(_tab('徽章'));
      await tester.pumpAndSettle();
      expect(find.text('暂无徽章'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _pump(
        tester,
        _Profiles(),
        home: const ProfilePage.connections(userId: 1),
        scale: 2,
      );
      expect(find.text('Bob'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
    });
  }
  for (final nextUrl in [
    'https://foreign.example/u/1/following?page=2',
    '/u/2/following?page=2',
    '/u/1/followers?page=2',
  ]) {
    testWidgets(
      'profile pagination rejects a cursor outside its user and stream: $nextUrl',
      (tester) async {
        final repo = _Profiles()
          ..configure = (_, props) {
            props['pagination'] = {
              'page': 1,
              'nextPage': 2,
              'hasNext': true,
              'nextUrl': nextUrl,
            };
          };
        await _pump(
          tester,
          repo,
          home: const ProfilePage.connections(userId: 1),
        );
        expect(repo.paths, ['/u/1/following']);
        expect(find.text('Bob'), findsOneWidget);
      },
    );
  }
  testWidgets(
    'profile refresh begun during follow cannot undo the completed action',
    (tester) async {
      final repo = _Profiles()
        ..configure = (_, props) {
          props['isOwnProfile'] = false;
          props['canFollow'] = true;
          (props['user'] as Map<String, dynamic>)['isSelf'] = false;
        };
      final actions = _FollowActions();
      await _pump(tester, repo, topics: actions);
      await tester.tap(find.widgetWithText(GfFollowButton, '关注'));
      await tester.pump();
      final refresh = Completer<PagePayload>();
      repo.pending['/u/1/activity/topics'] = refresh;
      final refreshDone = tester
          .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
          .onRefresh();
      await tester.pump();
      actions.pending.complete(true);
      await tester.pump();
      refresh.complete(repo.response('/u/1/activity/topics'));
      await refreshDone;
      await tester.pumpAndSettle();
      expect(find.widgetWithText(GfFollowButton, '已关注'), findsOneWidget);
    },
  );
}
