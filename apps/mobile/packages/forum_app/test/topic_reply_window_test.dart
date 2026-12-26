import 'dart:async';
import 'dart:math' as math;
import 'dart:convert';
import 'dart:ui' show Tristate;

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/local/writing_store.dart';
import 'package:forum_app/src/navigation/window_reserved_regions.dart';
import 'package:forum_app/src/pages/topic/post_actions.dart';
import 'package:forum_app/src/pages/topic/topic_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/widgets/markdown_view.dart';
import 'package:forum_app/src/widgets/skeletons.dart';
import 'package:forum_app/src/widgets/stickers/sticker_image.dart';
import 'package:forum_app/src/widgets/app_refresh_indicator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/page_fixtures.dart';
import 'pages_smoke_test.dart' show MemoryTokenStorage, NoopOfflineCache;
import 'fixtures/folded_duo.dart';

/// 通知锚定与回复窗口(issue #878):
/// 1. 通知深链进入的锚点窗口仍可向前/向后续载;
/// 2. 回复后已加载评论不消失,新回复按 id 去重并入并滚入视野;
/// 3. 合并后前后游标仍指向已加载窗口边界,续载不重复也不跳楼。
PostPayload floorPost(
  int floor, {
  String? content,
  int? replyToPostId,
  String? replyToUsername,
}) {
  return PostPayload(
    id: 9000 + floor,
    topicId: 100,
    postNo: floor,
    content: content ?? '$floor楼内容',
    renderedContent: '',
    processStatus: 0,
    isHidden: false,
    canModerate: false,
    author: UserBriefPayload(id: floor, username: 'user$floor', avatarUrl: ''),
    createdAt: '2025-01-15T09:00:00+08:00',
    isOwnPost: false,
    revisionCount: 1,
    likeCount: 0,
    isLiked: false,
    isBookmarked: false,
    replyToPostId: replyToPostId,
    replyToUsername: replyToUsername,
  );
}

/// 通知锚点页:与服务端 topicInitialPosts 一致,返回锚点起的窗口。
Map<String, dynamic> anchoredPageJson({
  required List<PostPayload> posts,
  required bool hasBefore,
  required bool hasAfter,
  List<ReplyTargetPayload> replyTargets = const <ReplyTargetPayload>[],
}) {
  final Map<String, dynamic> json = topicDetailPayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  final Map<String, dynamic> topic = props['topic'] as Map<String, dynamic>;
  final Map<String, dynamic> stream =
      props['postStream'] as Map<String, dynamic>;
  final int maxPostNo = posts.isEmpty ? 1 : posts.last.postNo;
  topic
    ..['replyCount'] = maxPostNo - 1
    ..['maxPostNo'] = maxPostNo;
  stream
    ..['posts'] = <Map<String, dynamic>>[
      for (final PostPayload post in posts)
        <String, dynamic>{...post.toJson(), 'author': post.author.toJson()},
    ]
    ..['replyTargets'] = <Map<String, dynamic>>[
      for (final ReplyTargetPayload target in replyTargets)
        <String, dynamic>{...target.toJson(), 'author': target.author.toJson()},
    ]
    ..['hasBefore'] = hasBefore
    ..['hasAfter'] = hasAfter
    ..['beforePostNo'] = posts.isEmpty ? null : posts.first.postNo
    ..['afterPostNo'] = posts.isEmpty ? null : posts.last.postNo
    ..['total'] = maxPostNo
    ..['maxPostNo'] = maxPostNo;
  return json;
}

class _NotificationPageRepository extends PageRepository {
  _NotificationPageRepository(
    super.client,
    this.page, [
    this.pageByPath = const <String, Map<String, dynamic>>{},
  ]);

  final Map<String, dynamic> page;

  /// 跳楼/刷新后按请求路径返回不同窗口。
  final Map<String, Map<String, dynamic>> pageByPath;
  final List<String> paths = <String>[];

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    if (!path.startsWith('/p/post/')) {
      throw UnimplementedError('unexpected page path: $path');
    }
    paths.add(path);
    return parsePayload(pageByPath[path] ?? page);
  }
}

/// 内存版帖子窗口服务:复刻后端 PostWindow 的 anchor/before/after 分支语义,
/// 以便断言客户端请求的 limit 与游标。
class TopicWindowServer extends TopicRepository {
  TopicWindowServer(super.client);

  final List<String> topicActions = [];

  @override
  Future<bool> likeTopic({
    required int topicId,
    required int action,
    TopicPayload? feedTopic,
  }) async {
    topicActions.add('like:$topicId:$action');
    return true;
  }

  @override
  Future<bool> bookmarkTopic({
    required int topicId,
    required int action,
    TopicPayload? feedTopic,
  }) async {
    topicActions.add('bookmark:$topicId:$action');
    return true;
  }

  @override
  Future<bool> watchTopic({required int topicId, required int action}) async {
    topicActions.add('watch:$topicId:$action');
    return true;
  }

  /// 服务端楼层(按 postNo 升序)。
  final List<PostPayload> posts = <PostPayload>[];

  /// 非版主视角下被服务端过滤的楼层(如待审回复,payload.go 的 pending 过滤)。
  final Set<int> hiddenPostIds = <int>{};

  /// before 窗口是否包含游标楼层本身(真实服务端严格早于游标,这里用于
  /// 构造重叠窗口,验证客户端仍按 id 去重)。
  bool overlapBeforeCursor = false;
  bool delayNextTail = false;
  Completer<PostWindowPayload>? delayedTail;
  int failTailRequests = 0;
  int failFirstPostRequests = 0;
  bool delayFirstPostRequest = false;
  Completer<PostWindowPayload>? delayedFirstPost;
  final List<String> calls = <String>[];

  PostWindowPayload _payload(
    List<PostPayload> window, {
    required bool hasBefore,
    required bool hasAfter,
    int? anchorPostId,
  }) {
    // 查询窗口已按可见性过滤,游标只来自公开或本人可见的楼层。
    final List<PostPayload> visible = window
        .where((PostPayload post) => !hiddenPostIds.contains(post.id))
        .toList(growable: false);
    return PostWindowPayload(
      posts: visible,
      replyTargets: const <ReplyTargetPayload>[],
      anchorPostId: anchorPostId,
      beforePostNo: visible.isEmpty ? null : visible.first.postNo,
      afterPostNo: visible.isEmpty ? null : visible.last.postNo,
      hasBefore: hasBefore,
      hasAfter: hasAfter,
      total: posts.length,
      maxPostNo: posts.isEmpty ? 1 : posts.last.postNo,
    );
  }

  @override
  Future<PostWindowPayload> getPostWindow({
    required int topicId,
    int? anchorPostId,
    int? anchorPostNo,
    int? beforePostNo,
    int? afterPostNo,
    int? limit,
  }) async {
    calls.add(
      'anchor=${anchorPostId ?? 0}${anchorPostNo == null ? '' : ' anchorNo=$anchorPostNo'} '
      'before=${beforePostNo ?? 0} '
      'after=${afterPostNo ?? 0} limit=${limit ?? 0}',
    );
    final List<PostPayload> visiblePosts = posts
        .where((post) => !hiddenPostIds.contains(post.id))
        .toList(growable: false);
    final int size = limit ?? 20;
    if (anchorPostNo != null) {
      if (anchorPostNo == 1 && failFirstPostRequests > 0) {
        failFirstPostRequests--;
        throw StateError('temporary first post failure');
      }
      if (anchorPostNo == 1 && delayFirstPostRequest) {
        delayFirstPostRequest = false;
        delayedFirstPost = Completer<PostWindowPayload>();
        return delayedFirstPost!.future;
      }
      final int index = visiblePosts.indexWhere(
        (post) => post.postNo >= anchorPostNo,
      );
      if (index < 0) {
        return _payload(
          const <PostPayload>[],
          hasBefore: false,
          hasAfter: false,
        );
      }
      final beforeLimit = math.min(5, size ~/ 2);
      final afterLimit = size - beforeLimit - 1;
      final before = visiblePosts.sublist(
        math.max(0, index - beforeLimit - 1),
        index,
      );
      final after = visiblePosts.sublist(
        index + 1,
        math.min(visiblePosts.length, index + afterLimit + 2),
      );
      final hasBefore = before.length > beforeLimit;
      final hasAfter = after.length > afterLimit;
      return _payload(
        <PostPayload>[
          ...(hasBefore ? before.sublist(1) : before),
          visiblePosts[index],
          ...(hasAfter ? after.sublist(0, afterLimit) : after),
        ],
        hasBefore: hasBefore,
        hasAfter: hasAfter,
      );
    }
    if (beforePostNo != null && beforePostNo >= 0x7fffffffffffffff) {
      if (failTailRequests > 0) {
        failTailRequests--;
        throw StateError('temporary window failure');
      }
      if (delayNextTail) {
        delayNextTail = false;
        delayedTail = Completer<PostWindowPayload>();
        return delayedTail!.future;
      }
    }
    if (anchorPostId != null) {
      final int index = visiblePosts.indexWhere(
        (post) => post.id == anchorPostId,
      );
      if (index < 0) {
        return _payload(
          const <PostPayload>[],
          hasBefore: false,
          hasAfter: false,
          anchorPostId: anchorPostId,
        );
      }
      final int beforeLimit = math.min(5, size ~/ 2);
      final int afterLimit = size - beforeLimit - 1;
      final List<PostPayload> before = visiblePosts.sublist(
        math.max(0, index - beforeLimit - 1),
        index,
      );
      final List<PostPayload> after = visiblePosts.sublist(
        index + 1,
        math.min(visiblePosts.length, index + afterLimit + 2),
      );
      final bool hasBefore = before.length > beforeLimit;
      final bool hasAfter = after.length > afterLimit;
      return _payload(
        <PostPayload>[
          ...(hasBefore ? before.sublist(1) : before),
          visiblePosts[index],
          ...(hasAfter ? after.sublist(0, afterLimit) : after),
        ],
        hasBefore: hasBefore,
        hasAfter: hasAfter,
        anchorPostId: anchorPostId,
      );
    }
    if (beforePostNo != null) {
      final int found = visiblePosts.indexWhere(
        (post) => post.postNo >= beforePostNo,
      );
      final int cursor = found < 0 ? visiblePosts.length : found;
      final int stop = overlapBeforeCursor
          ? math.min(visiblePosts.length, cursor + 1)
          : cursor;
      final int begin = math.max(0, stop - size - 1);
      final bool hasBefore = stop - begin > size;
      return _payload(
        visiblePosts.sublist(hasBefore ? begin + 1 : begin, stop),
        hasBefore: hasBefore,
        hasAfter: true,
      );
    }
    final int found = afterPostNo == null
        ? 0
        : visiblePosts.indexWhere((post) => post.postNo > afterPostNo);
    final int from = found < 0 ? visiblePosts.length : found;
    final int end = math.min(visiblePosts.length, from + size + 1);
    final bool hasAfter = end - from > size;
    return _payload(
      visiblePosts.sublist(from, hasAfter ? from + size : end),
      hasBefore: afterPostNo != null,
      hasAfter: hasAfter,
    );
  }
}

class _CreatedReplyPostRepository extends PostRepository {
  _CreatedReplyPostRepository(
    super.client, {
    required this.onCreated,
    this.requireCaptcha = false,
    this.captchaAction = 'post.create',
    this.postNo = 16,
  });

  final void Function(String content, int replyToPostId) onCreated;
  final bool requireCaptcha;
  final String captchaAction;
  final int postNo;

  int get postId => 9000 + postNo;

  final List<int> likes = <int>[];

  @override
  Future<bool> likePost({required int postId, required int action}) async {
    likes.add(action);
    return true;
  }

  @override
  Future<CreatePostResult> createPost({
    required int topicId,
    required String content,
    int replyToPostId = 0,
    String? captchaId,
    String? captchaCode,
    String? identity,
  }) async {
    if (requireCaptcha &&
        (captchaId != 'challenge' ||
            captchaCode == null ||
            captchaCode.isEmpty)) {
      throw ApiException(
        fallbackMessage: 'Captcha required',
        messageCode: 'common.captchaRequired',
        params: <String, dynamic>{'action': captchaAction},
      );
    }
    if (requireCaptcha && captchaCode != 'ABCD') {
      throw const ApiException(
        fallbackMessage: 'Captcha invalid',
        messageCode: 'auth.captcha.invalid',
      );
    }
    onCreated(content, replyToPostId);
    return CreatePostResult(id: postId, postNo: postNo, renderedContent: '');
  }
}

class _CaptchaAuthRepository extends AuthRepository {
  _CaptchaAuthRepository(super.client);

  @override
  Future<CaptchaPayload> getCaptcha() async => CaptchaPayload(
    captchaId: 'challenge',
    captchaImg: base64Encode(img.encodePng(img.Image(width: 2, height: 2))),
  );
}

class _TopicStickerRepository extends StickerRepository {
  _TopicStickerRepository(super.client);

  @override
  Future<List<StickerItemPayload>> list() async => const <StickerItemPayload>[
    StickerItemPayload(name: 'smile', url: '/file/img/stickers/smile.png'),
  ];

  @override
  Future<List<StickerItemPayload>> resolve(List<String> names) async =>
      const <StickerItemPayload>[];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  late TopicWindowServer server;
  late ProviderContainer container;
  late _NotificationPageRepository pageRepo;
  late _CreatedReplyPostRepository postRepo;

  Future<void> pumpTopic(
    WidgetTester tester, {
    required Map<String, dynamic> page,
    Map<String, Map<String, dynamic>> pageByPath =
        const <String, Map<String, dynamic>>{},
    int floors = 15,
    List<PostPayload>? serverPosts,
    Set<int> hiddenFloors = const <int>{},
    int? postNo,
    bool pendingReply = false,
    bool requireReplyCaptcha = false,
    String replyCaptchaAction = 'post.create',
    bool trailingReplies = false,
    int createdPostNo = 16,
    bool preserveReplyTo = false,
    double textScale = 1,
    WindowReservedRegions? reservedRegions,
    String mainPostContent = '1楼内容',
    bool resolveSmileSticker = false,
    bool failMainPostRequest = false,
    bool delayMainPostRequest = false,
    bool settle = true,
  }) async {
    final GfApiClient client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemoryTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    server = TopicWindowServer(client)
      ..posts.addAll(
        serverPosts ??
            <PostPayload>[
              for (int floor = 1; floor <= floors; floor++)
                floorPost(floor, content: floor == 1 ? mainPostContent : null),
            ],
      )
      ..hiddenPostIds.addAll(hiddenFloors.map((floor) => 9000 + floor));
    if (failMainPostRequest) server.failFirstPostRequests = 1;
    server.delayFirstPostRequest = delayMainPostRequest;
    container = ProviderContainer(
      overrides: <Override>[
        windowReservedRegionsProvider.overrideWith(
          (ref) => Stream.value(reservedRegions),
        ),
        apiClientProvider.overrideWithValue(client),
        pageRepositoryProvider.overrideWithValue(
          pageRepo = _NotificationPageRepository(client, page, pageByPath),
        ),
        topicRepositoryProvider.overrideWithValue(server),
        postRepositoryProvider.overrideWithValue(
          postRepo = _CreatedReplyPostRepository(
            client,
            requireCaptcha: requireReplyCaptcha,
            captchaAction: replyCaptchaAction,
            postNo: createdPostNo,
            onCreated: (String content, int replyToPostId) {
              server.posts.add(
                floorPost(
                  createdPostNo,
                  content: content,
                  replyToPostId: preserveReplyTo && replyToPostId > 0
                      ? replyToPostId
                      : null,
                ),
              );
              // 待审回复对非版主不可见:服务端窗口会过滤掉它。
              if (pendingReply) {
                server.hiddenPostIds.add(9000 + createdPostNo);
              }
              // 提交成功到取回锚点窗口之间,其他人又发了更晚的楼层。
              if (trailingReplies) {
                for (
                  int floor = createdPostNo + 1;
                  floor <= createdPostNo + 9;
                  floor++
                ) {
                  server.posts.add(floorPost(floor));
                }
              }
            },
          ),
        ),
        currentUserProvider.overrideWith(
          (ref) async => const CurrentUser(id: 1, username: 'alice'),
        ),
        authRepositoryProvider.overrideWithValue(
          _CaptchaAuthRepository(client),
        ),
        writingStoreProvider.overrideWithValue(WritingStore()),
        offlineTopicCacheProvider.overrideWithValue(NoopOfflineCache()),
        if (resolveSmileSticker)
          stickerLibraryProvider.overrideWith((ref) {
            final library = StickerLibrary(_TopicStickerRepository(client));
            ref.onDispose(library.dispose);
            return library;
          }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          home: TopicPage(topicId: 100, initialPostNo: postNo),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump();
    }
  }

  GfPostComposer composer(WidgetTester tester) =>
      tester.widget<GfPostComposer>(find.byType(GfPostComposer));

  AppLocalizations l10nOf(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(TopicPage)));

  // 展开视口以便一次断言整个已加载窗口,避免 sliver 懒构建漏检。
  Future<void> expandViewport(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
  }

  // markdown_widget 的 VisibilityDetector 会创建 500ms 延迟 Timer,
  // 需推进时钟让其过期,避免 "Timer is still pending"。
  Future<void> disposePage(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> replyToFloor(WidgetTester tester, int floor, String text) async {
    final List<PostActions> actions = tester
        .widgetList<PostActions>(find.byType(PostActions))
        .toList();
    actions
        .firstWhere((PostActions action) => action.post.postNo == floor)
        .onReply!();
    await tester.pumpAndSettle();
    composer(tester).controller.text = text;
    composer(tester).onPublish();
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Duo topic moves back and topic actions into the clear side pocket',
    (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = duoLandscapeSize;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(right: 84, bottom: 20);
      tester.view.viewPadding = const FakeViewPadding(right: 84, bottom: 20);
      addTearDown(tester.view.reset);
      await pumpTopic(
        tester,
        page: anchoredPageJson(
          posts: [floorPost(1), floorPost(2)],
          hasBefore: false,
          hasAfter: false,
        ),
        reservedRegions: const WindowReservedRegions(
          size: duoLandscapeSize,
          safeArea: EdgeInsets.only(right: 84, bottom: 20),
          occlusions: [Rect.fromLTWH(867, 0, 84, 120)],
        ),
      );
      final rail = find.byKey(const Key('topic-action-rail'));
      expect(rail, findsOneWidget);
      expect(tester.getRect(rail).left, greaterThanOrEqualTo(867));
      expect(tester.getRect(rail).top, greaterThanOrEqualTo(120));
      expect(tester.getRect(rail).bottom, lessThanOrEqualTo(649));
      expect(find.byType(GfFloatingControls), findsNothing);
      expect(find.byTooltip(l10nOf(tester).commonBack), findsOneWidget);
      for (final label in [
        '${l10nOf(tester).topicLike} · 2',
        l10nOf(tester).topicBookmark,
        l10nOf(tester).topicWatch,
      ]) {
        await tester.tap(
          find.descendant(of: rail, matching: find.byTooltip(label)),
        );
        await tester.pumpAndSettle();
      }
      expect(server.topicActions, [
        'like:100:1',
        'bookmark:100:1',
        'watch:100:1',
      ]);
      final watchSemantics = tester.getSemantics(
        find.bySemanticsLabel(l10nOf(tester).topicUnwatch),
      );
      expect(watchSemantics.flagsCollection.isEnabled, Tristate.isTrue);
      expect(watchSemantics.flagsCollection.isToggled, Tristate.isTrue);
      expect(
        find.descendant(
          of: rail,
          matching: find.byTooltip(l10nOf(tester).topicUnwatch),
        ),
        findsOneWidget,
      );
      final floors = find.descendant(
        of: rail,
        matching: find.byWidgetPredicate(
          (widget) => widget is GfIconButton && widget.symbol == 'list-ordered',
        ),
      );
      await tester.tap(floors);
      await tester.pumpAndSettle();
      expect(find.byType(GfPostPositionRail), findsOneWidget);
      await tester.tap(floors);
      await tester.pumpAndSettle();
      final reply = find.descendant(
        of: rail,
        matching: find.byTooltip(l10nOf(tester).topicJoinDiscussion),
      );
      await tester.tap(reply);
      await tester.pumpAndSettle();
      composer(tester).controller.text = '侧栏回复草稿';
      expect(
        tester.getRect(find.byType(GfPostComposer)).right,
        lessThanOrEqualTo(tester.getRect(rail).left),
      );
      // Stale geometry must restore safe controls without replacing the draft.
      final draft = composer(tester).controller;
      tester.view.physicalSize = duoCoverSize;
      await tester.pumpAndSettle();
      expect(rail, findsNothing);
      expect(composer(tester).controller, same(draft));
      expect(draft.text, '侧栏回复草稿');
      expect(find.byTooltip(l10nOf(tester).commonBack), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
      await disposePage(tester);
    },
  );

  testWidgets(
    'expanded topic separates body and replies without losing the draft',
    (tester) async {
      tester.view.physicalSize = duoLandscapeHudSize;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final page = anchoredPageJson(
        posts: [
          floorPost(
            1,
            content: List.generate(
              40,
              (i) => '正文段落 $i，展开后可以一边读正文一边看评论。',
            ).join('\n\n'),
          ),
          for (var floor = 2; floor <= 15; floor++) floorPost(floor),
        ],
        hasBefore: false,
        hasAfter: false,
      );
      await pumpTopic(tester, page: page);
      final body = find.byKey(const Key('topic-body-scroll'));
      final replies = find.byType(CustomScrollView);
      expect(body, findsOneWidget);
      expect(
        tester.getRect(body).right,
        lessThan(tester.getRect(replies).left),
      );
      final replyController = tester
          .widget<CustomScrollView>(replies)
          .controller!;
      final bodyController = tester
          .widget<SingleChildScrollView>(body)
          .controller!;
      await tester.drag(replies, const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(replyController.offset, greaterThan(100));
      expect(bodyController.offset, 0);
      final replyOffset = replyController.offset;
      await tester.drag(body, const Offset(0, -220));
      await tester.pumpAndSettle();
      expect(bodyController.offset, greaterThan(100));
      expect(replyController.offset, replyOffset);
      final bodyOffset = bodyController.offset;
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(body, findsNothing);
      expect(replyController.offset, closeTo(bodyOffset, 1));
      tester.view.physicalSize = duoLandscapeHudSize;
      await tester.pumpAndSettle();
      expect(
        tester.widget<SingleChildScrollView>(body).controller!.offset,
        closeTo(bodyOffset, 1),
      );
      await tester.drag(replies, const Offset(0, -250));
      await tester.pumpAndSettle();
      final activeReplyOffset = replyController.offset;
      tester
          .widget<GfFloatingControls>(find.byType(GfFloatingControls))
          .onOpenReply!();
      await tester.pumpAndSettle();
      composer(tester).controller.text = '保留我的回复草稿';
      final draft = composer(tester).controller;
      expect(
        tester.getRect(find.byType(GfPostComposer)).left,
        greaterThanOrEqualTo(tester.getRect(replies).left),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(tester.getRect(body).bottom, lessThanOrEqualTo(669 - 240));
      expect(
        tester.getRect(replies).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(GfPostComposer)).top),
      );
      expect(
        tester.widget<SingleChildScrollView>(body).controller!.offset,
        closeTo(bodyOffset, 1),
      );
      expect(replyController.offset, closeTo(activeReplyOffset, 1));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(body, findsNothing);
      expect(composer(tester).controller, same(draft));
      expect(draft.text, '保留我的回复草稿');
      expect(replyController.offset, greaterThan(activeReplyOffset));
      tester.view.physicalSize = duoLandscapeHudSize;
      await tester.pumpAndSettle();
      expect(body, findsOneWidget);
      expect(composer(tester).controller, same(draft));
      expect(replyController.offset, closeTo(activeReplyOffset, 1));
      expect(tester.takeException(), isNull);
      await disposePage(tester);
    },
  );

  testWidgets('large text keeps topic content and comments in one column', (
    tester,
  ) async {
    tester.view.physicalSize = duoLandscapeHudSize;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpTopic(
      tester,
      page: anchoredPageJson(
        posts: [floorPost(1), floorPost(2)],
        hasBefore: false,
        hasAfter: false,
      ),
      textScale: 2,
    );
    expect(find.byKey(const Key('topic-body-scroll')), findsNothing);
    expect(tester.getSize(find.byType(CustomScrollView)).width, 720);
    expect(tester.takeException(), isNull);
    await disposePage(tester);
  });

  for (final removed in ['', 'authorDeleted', 'moderatorRemoved']) {
    testWidgets('robot reply banner requires an available topic ($removed)', (
      tester,
    ) async {
      final page = topicDetailPayloadJson();
      final topic =
          (page['props'] as Map<String, dynamic>)['topic']
              as Map<String, dynamic>;
      topic['agentRepliesDisabled'] = true;
      if (removed.isNotEmpty) topic[removed] = true;
      await pumpTopic(tester, page: page);
      await expandViewport(tester);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget.key == const Key('agent-replies-notice') ||
              widget.key == const Key('agent-replies-manage'),
        ),
        removed.isEmpty ? findsOneWidget : findsNothing,
      );
      await disposePage(tester);
    });
  }

  testWidgets('跨多页不可见待审回复后仍可加载公开楼层', (tester) async {
    final page = anchoredPageJson(
      posts: [floorPost(1)],
      hasBefore: false,
      hasAfter: true,
    );
    (page['props'] as Map<String, dynamic>)['postStream']['maxPostNo'] = 62;
    await pumpTopic(
      tester,
      page: page,
      floors: 62,
      hiddenFloors: {for (int floor = 2; floor < 62; floor++) floor},
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(server.calls.any((call) => call.contains('after=1 ')), isTrue);
    expect(find.text('62楼内容'), findsOneWidget);
    expect(find.text('2楼内容'), findsNothing);
    await disposePage(tester);
  });

  testWidgets('通知锚定进入后前后楼层仍可通过分页入口续载', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: true,
    );
    await pumpTopic(tester, page: page, floors: 40, postNo: 8);
    final AppLocalizations l10n = AppLocalizations.of(
      tester.element(find.byType(TopicPage)),
    );

    // 锚点窗口内的多条评论都在,而不是只剩目标评论。
    expect(find.text('8楼内容'), findsOneWidget);
    expect(find.text('9楼内容'), findsOneWidget);
    expect(find.text(l10n.topicEarlierReplies), findsOneWidget);

    // 向后:页脚自动续载锚点之后的楼层。
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(
      server.calls.any((String call) => call.contains('after=15')),
      isTrue,
    );
    expect(find.text('20楼内容'), findsOneWidget);

    // 向前:更早楼层通过游标续载,且不重复已加载楼层。
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 8000));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.topicEarlierReplies));
    await tester.pumpAndSettle();
    expect(server.calls.last, 'anchor=0 before=8 after=0 limit=0');
    expect(find.text('7楼内容'), findsOneWidget);
    expect(find.text('8楼内容'), findsOneWidget);
    await disposePage(tester);
  });

  testWidgets('深链锚点窗口缺少一楼时补取真实正文并保留回复分页', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 35; floor <= 40; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: false,
    );
    final Map<String, dynamic> topic =
        ((page['props'] as Map<String, dynamic>)['topic']
            as Map<String, dynamic>);
    topic['description'] = '旧摘要 [:sticker:smile:]';

    await pumpTopic(
      tester,
      page: page,
      floors: 60,
      postNo: 35,
      mainPostContent: '一楼正文的完整内容 [:sticker:smile:]',
      resolveSmileSticker: true,
    );
    await expandViewport(tester);

    expect(
      server.calls,
      contains('anchor=0 anchorNo=1 before=0 after=0 limit=1'),
    );
    final List<String> renderedMarkdown = tester
        .widgetList<GfMarkdownView>(find.byType(GfMarkdownView))
        .map((view) => view.data)
        .toList();
    expect(renderedMarkdown, contains('一楼正文的完整内容 [:sticker:smile:]'));
    expect(find.text('旧摘要 [:sticker:smile:]'), findsNothing);
    expect(find.byType(StickerImage), findsOneWidget);
    expect(find.textContaining('[:sticker:'), findsNothing);
    expect(renderedMarkdown, contains('35楼内容'));
    expect(renderedMarkdown, contains('40楼内容'));

    await tester.tap(find.text(l10nOf(tester).topicEarlierReplies));
    await tester.pumpAndSettle();
    expect(server.calls.last, 'anchor=0 before=35 after=0 limit=0');
    await disposePage(tester);
  });

  testWidgets('普通进入直接使用首屏的一楼且不补发请求', (tester) async {
    await pumpTopic(tester, page: topicDetailPayloadJson());

    expect(
      tester
          .widgetList<GfMarkdownView>(find.byType(GfMarkdownView))
          .map((view) => view.data),
      contains(startsWith('## 第一楼')),
    );
    expect(server.calls.where((call) => call.contains('anchorNo=1')), isEmpty);
    await disposePage(tester);
  });

  testWidgets('深链首帖补取等待期间维持加载态且不显示摘要', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[floorPost(35), floorPost(36)],
      hasBefore: true,
      hasAfter: true,
    );
    final Map<String, dynamic> topic =
        ((page['props'] as Map<String, dynamic>)['topic']
            as Map<String, dynamic>);
    topic['description'] = '摘要里有 [:sticker:smile:]';

    await pumpTopic(
      tester,
      page: page,
      floors: 60,
      postNo: 35,
      delayMainPostRequest: true,
      settle: false,
    );

    expect(
      server.calls,
      contains('anchor=0 anchorNo=1 before=0 after=0 limit=1'),
    );
    expect(find.byType(GfTopicDetailSkeleton), findsOneWidget);
    expect(find.text('摘要里有 [:sticker:smile:]'), findsNothing);
    expect(find.text('35楼内容'), findsNothing);

    server.delayedFirstPost!.complete(
      server._payload([server.posts.first], hasBefore: false, hasAfter: true),
    );
    await tester.pumpAndSettle();

    expect(find.byType(GfTopicDetailSkeleton), findsNothing);
    expect(
      tester
          .widgetList<GfMarkdownView>(find.byType(GfMarkdownView))
          .map((view) => view.data),
      contains('1楼内容'),
    );
    expect(
      tester
          .widgetList<GfMarkdownView>(find.byType(GfMarkdownView))
          .map((view) => view.data),
      contains('35楼内容'),
    );
    await disposePage(tester);
  });

  testWidgets('首帖补取失败时保留锚点回复并显示加载错误', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[floorPost(8), floorPost(9)],
      hasBefore: true,
      hasAfter: true,
    );
    final Map<String, dynamic> topic =
        ((page['props'] as Map<String, dynamic>)['topic']
            as Map<String, dynamic>);
    topic['description'] = '不可当作正文的摘要 [:sticker:smile:]';

    await pumpTopic(
      tester,
      page: page,
      floors: 20,
      postNo: 8,
      failMainPostRequest: true,
    );

    expect(find.text(l10nOf(tester).commonLoadFailed), findsOneWidget);
    expect(find.text('不可当作正文的摘要 [:sticker:smile:]'), findsNothing);
    expect(
      tester
          .widgetList<GfMarkdownView>(find.byType(GfMarkdownView))
          .map((view) => view.data),
      contains('8楼内容'),
    );
    expect(find.byType(GfLoadingIndicator), findsNothing);

    await tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();

    expect(pageRepo.paths.last, '/p/post/100/8');
    expect(find.text(l10nOf(tester).commonLoadFailed), findsNothing);
    expect(
      tester
          .widgetList<GfMarkdownView>(find.byType(GfMarkdownView))
          .map((view) => view.data),
      contains('1楼内容'),
    );
    await disposePage(tester);
  });

  testWidgets('不可用贴纸沿用正文 Markdown 的现有回退行为', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[floorPost(8)],
      hasBefore: true,
      hasAfter: false,
    );
    final Map<String, dynamic> topic =
        ((page['props'] as Map<String, dynamic>)['topic']
            as Map<String, dynamic>);
    topic['description'] = '不显示的摘要';

    await pumpTopic(
      tester,
      page: page,
      floors: 10,
      postNo: 8,
      mainPostContent: '一楼正文 [:sticker:disabled:]',
      resolveSmileSticker: true,
    );

    expect(
      tester
          .widgetList<GfMarkdownView>(find.byType(GfMarkdownView))
          .map((view) => view.data),
      contains('一楼正文 [:sticker:disabled:]'),
    );
    expect(find.byType(StickerImage), findsNothing);
    expect(find.text('不显示的摘要'), findsNothing);
    await disposePage(tester);
  });

  testWidgets('重复刷新保留深链窗口、滚动位置且不重复一楼', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: true,
    );
    final Map<String, dynamic> topic =
        ((page['props'] as Map<String, dynamic>)['topic']
            as Map<String, dynamic>);
    topic['description'] = '服务端摘要';
    const String firstPostContent = '唯一一楼正文 [:sticker:smile:]';

    await pumpTopic(
      tester,
      page: page,
      floors: 40,
      postNo: 8,
      mainPostContent: firstPostContent,
      resolveSmileSticker: true,
    );
    final ScrollController replies = tester
        .widget<CustomScrollView>(find.byType(CustomScrollView).first)
        .controller!;
    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    final double readingOffset = replies.offset;
    expect(readingOffset, greaterThan(0));

    await tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();

    expect(pageRepo.paths.last, '/p/post/100/8');
    expect(
      server.calls.where((call) => call.contains('anchorNo=1')),
      hasLength(2),
    );
    expect(replies.offset, closeTo(readingOffset, 1));
    replies.jumpTo(0);
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<GfMarkdownView>(find.byType(GfMarkdownView))
          .where((view) => view.data == firstPostContent),
      hasLength(1),
    );
    expect(find.byType(StickerImage), findsOneWidget);
    await disposePage(tester);
  });

  testWidgets('深链中间楼层切换倒序时直接读取最新尾窗', (tester) async {
    tester.view.physicalSize = const Size(1080, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: true,
    );
    await pumpTopic(tester, page: page, floors: 40, postNo: 8);

    await tester.tap(find.text('倒序'));
    await tester.pumpAndSettle();

    expect(server.calls.last, contains('before=9223372036854775807'));
    expect(find.text('40楼内容'), findsOneWidget);
    expect(find.text('15楼内容'), findsNothing);
    await disposePage(tester);
  });

  testWidgets('普通首屏切换倒序时直接读取最新尾窗', (tester) async {
    tester.view.physicalSize = const Size(1080, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 1; floor <= 20; floor++) floorPost(floor),
      ],
      hasBefore: false,
      hasAfter: true,
    );
    await pumpTopic(tester, page: page, floors: 40);

    await tester.tap(find.text('倒序'));
    await tester.pumpAndSettle();

    expect(server.calls.last, contains('before=9223372036854775807'));
    expect(find.text('40楼内容'), findsOneWidget);
    expect(find.text('20楼内容'), findsNothing);
    await disposePage(tester);
  });

  testWidgets('倒序下静默刷新重新读取最新尾窗', (tester) async {
    tester.view.physicalSize = const Size(1080, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 1; floor <= 20; floor++) floorPost(floor),
      ],
      hasBefore: false,
      hasAfter: true,
    );
    await pumpTopic(tester, page: page, floors: 40);

    await tester.tap(find.text('倒序'));
    await tester.pumpAndSettle();
    expect(find.text('40楼内容'), findsOneWidget);
    final int tailRequests = server.calls
        .where((String call) => call.contains('before=9223372036854775807'))
        .length;
    expect(tailRequests, 1);

    await tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();

    expect(find.text('40楼内容'), findsOneWidget);
    expect(find.text('20楼内容'), findsNothing);
    expect(
      server.calls
          .where((String call) => call.contains('before=9223372036854775807'))
          .length,
      tailRequests + 1,
    );
    await disposePage(tester);
  });

  // slider 跳楼 + 加载更早回复后点赞:只原地替换该楼,不重载评论窗口。
  testWidgets('滑条跳楼加载更早回复后点赞不折叠已加载楼层', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Map<String, dynamic> firstPage = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 1; floor <= 20; floor++) floorPost(floor),
      ],
      hasBefore: false,
      hasAfter: true,
    );
    final Map<String, dynamic> anchored = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: true,
    );
    await pumpTopic(
      tester,
      page: firstPage,
      pageByPath: <String, Map<String, dynamic>>{'/p/post/100/8': anchored},
      floors: 40,
    );

    // 真实控件:打开楼层 rail 并拖动滑条到第 8 楼。
    tester
        .widget<GfFloatingControls>(find.byType(GfFloatingControls))
        .onFloorTap!();
    await tester.pumpAndSettle();
    tester.widget<Slider>(find.byType(Slider)).onChanged!(8);
    tester.widget<Slider>(find.byType(Slider)).onChangeEnd!(8);
    await tester.pumpAndSettle();
    expect(pageRepo.paths.last, '/p/post/100/8');
    expect(find.text('8楼内容'), findsOneWidget);

    // 加载更早回复:[1..7] 并入已加载窗口。
    final AppLocalizations l10n = l10nOf(tester);
    await tester.tap(find.text(l10n.topicEarlierReplies));
    await tester.pumpAndSettle();
    expect(find.text('7楼内容'), findsOneWidget);
    expect(find.text('8楼内容'), findsOneWidget);

    // 给第 8 楼点赞:不得再请求整窗。
    final int windowRequests = pageRepo.paths.length;
    final PostActions target = tester
        .widgetList<PostActions>(find.byType(PostActions))
        .firstWhere((PostActions action) => action.post.postNo == 8);
    await tester.tap(
      find.descendant(
        of: find.byWidget(target),
        matching: find.byTooltip(l10n.topicLike),
      ),
    );
    await tester.pumpAndSettle();

    expect(pageRepo.paths, hasLength(windowRequests));
    expect(postRepo.likes, <int>[1]);
    for (final int floor in <int>[2, 7, 8, 10, 15]) {
      expect(find.text('$floor楼内容'), findsOneWidget);
    }
    final PostActions liked = tester
        .widgetList<PostActions>(find.byType(PostActions))
        .firstWhere((PostActions action) => action.post.postNo == 8);
    expect(liked.post.isLiked, isTrue);
    expect(liked.post.likeCount, 1);
    await disposePage(tester);
  });

  testWidgets('滑条跳楼后静默刷新保留锚定窗口', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Map<String, dynamic> firstPage = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 1; floor <= 20; floor++) floorPost(floor),
      ],
      hasBefore: false,
      hasAfter: true,
    );
    final Map<String, dynamic> anchored = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: true,
    );
    await pumpTopic(
      tester,
      page: firstPage,
      pageByPath: <String, Map<String, dynamic>>{'/p/post/100/8': anchored},
      floors: 40,
    );
    tester
        .widget<GfFloatingControls>(find.byType(GfFloatingControls))
        .onFloorTap!();
    await tester.pumpAndSettle();
    tester.widget<Slider>(find.byType(Slider)).onChanged!(8);
    tester.widget<Slider>(find.byType(Slider)).onChangeEnd!(8);
    await tester.pumpAndSettle();
    expect(pageRepo.paths.last, '/p/post/100/8');

    final int requests = pageRepo.paths.length;
    await tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();

    expect(pageRepo.paths, hasLength(requests + 1));
    expect(pageRepo.paths.last, '/p/post/100/8');
    expect(find.text('8楼内容'), findsOneWidget);
    expect(find.text('15楼内容'), findsOneWidget);
    await disposePage(tester);
  });

  // 倒序⇒正序不重载:刷新若用被尾窗改写的 _currentFloor,服务端锚点窗口
  // 只向前取,列表塌成最后一楼。
  testWidgets('倒序切回正序后下拉刷新不塌缩为最后一楼', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Map<String, dynamic> firstPage = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 1; floor <= 20; floor++) floorPost(floor),
      ],
      hasBefore: false,
      hasAfter: true,
    );
    // 第 40 楼是话题最后一楼:真实锚点窗口只有它自己,没有前置楼层。
    final Map<String, dynamic> tailAnchor = anchoredPageJson(
      posts: <PostPayload>[floorPost(40)],
      hasBefore: true,
      hasAfter: false,
    );
    await pumpTopic(
      tester,
      page: firstPage,
      pageByPath: <String, Map<String, dynamic>>{'/p/post/100/40': tailAnchor},
      floors: 40,
    );

    await tester.tap(find.text('倒序'));
    await tester.pumpAndSettle();
    expect(find.text('40楼内容'), findsOneWidget);
    await tester.tap(find.text('正序'));
    await tester.pumpAndSettle();

    await tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();

    // 已加载的最早一楼是主帖(1 楼):刷新落回默认首窗,而不是塌成最后一楼。
    expect(pageRepo.paths.last, '/p/post/100');
    expect(find.text('40楼内容'), findsNothing);
    expect(find.text('2楼内容'), findsOneWidget);
    await disposePage(tester);
  });

  // 跳楼后加载更早回复再刷新:已合并的更早楼层不能被锚点窗口丢掉。
  testWidgets('跳楼加载更早回复后下拉刷新保留更早楼层', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Map<String, dynamic> firstPage = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 1; floor <= 20; floor++) floorPost(floor),
      ],
      hasBefore: false,
      hasAfter: true,
    );
    final Map<String, dynamic> anchored = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: true,
    );
    await pumpTopic(
      tester,
      page: firstPage,
      pageByPath: <String, Map<String, dynamic>>{'/p/post/100/8': anchored},
      floors: 40,
    );
    tester
        .widget<GfFloatingControls>(find.byType(GfFloatingControls))
        .onFloorTap!();
    await tester.pumpAndSettle();
    tester.widget<Slider>(find.byType(Slider)).onChanged!(8);
    tester.widget<Slider>(find.byType(Slider)).onChangeEnd!(8);
    await tester.pumpAndSettle();
    expect(pageRepo.paths.last, '/p/post/100/8');
    await tester.tap(find.text(l10nOf(tester).topicEarlierReplies));
    await tester.pumpAndSettle();
    expect(find.text('2楼内容'), findsOneWidget);

    await tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();

    expect(pageRepo.paths.last, '/p/post/100');
    expect(find.text('2楼内容'), findsOneWidget);
    expect(find.text('8楼内容'), findsOneWidget);
    await disposePage(tester);
  });

  testWidgets('倒序加载失败保留原窗口,切换后可重试', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: false,
    );
    await pumpTopic(tester, page: page, floors: 40, postNo: 8);
    server.failTailRequests = 1;

    await tester.tap(find.text('倒序'));
    await tester.pumpAndSettle();
    expect(find.text('8楼内容'), findsOneWidget);
    expect(find.text('40楼内容'), findsNothing);

    await tester.tap(find.text('加载更新回复'));
    await tester.pumpAndSettle();
    expect(find.text('40楼内容'), findsOneWidget);
    await disposePage(tester);
  });

  testWidgets('快速切换排序会丢弃过期的倒序窗口响应', (tester) async {
    tester.view.physicalSize = const Size(1080, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: true,
    );
    await pumpTopic(tester, page: page, floors: 40, postNo: 8);
    server.delayNextTail = true;

    await tester.tap(find.text('倒序'));
    await tester.pump();
    expect(server.delayedTail, isNotNull);
    await tester.tap(find.text('正序'));
    await tester.pump();
    await tester.tap(find.text('倒序'));
    await tester.pumpAndSettle();
    expect(find.text('40楼内容'), findsOneWidget);

    server.delayedTail!.complete(
      PostWindowPayload(
        posts: <PostPayload>[floorPost(20)],
        replyTargets: const <ReplyTargetPayload>[],
        beforePostNo: 20,
        afterPostNo: 20,
        hasBefore: true,
        hasAfter: false,
        total: 40,
        maxPostNo: 40,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('40楼内容'), findsOneWidget);
    expect(find.text('20楼内容'), findsNothing);
    await disposePage(tester);
  });

  testWidgets('回复通知锚定的楼层后保留已加载评论并露出新回复', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: false,
    );
    await pumpTopic(tester, page: page, postNo: 8);

    expect(find.text('8楼内容'), findsOneWidget);
    await replyToFloor(tester, 8, '刚发出的回复');

    // 新回复自动滚入视野,且只渲染一次。
    expect(find.text('刚发出的回复').hitTestable(), findsOneWidget);

    // 已加载评论不因回复消失;两个窗口重叠的楼层不重复。
    await expandViewport(tester);
    expect(find.text('8楼内容'), findsOneWidget);
    expect(find.text('11楼内容'), findsOneWidget);
    await disposePage(tester);
  });

  testWidgets('回复合并后已加载楼层的引用目标不丢失', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++)
          floorPost(
            floor,
            replyToPostId: floor == 9 ? 9008 : null,
            replyToUsername: floor == 9 ? 'user8' : null,
          ),
      ],
      replyTargets: <ReplyTargetPayload>[
        ReplyTargetPayload(
          id: 9008,
          postNo: 8,
          author: const UserBriefPayload(
            id: 8,
            username: 'user8',
            avatarUrl: '',
          ),
          renderedContent: '<p>被引用楼层预览</p>',
        ),
      ],
      hasBefore: true,
      hasAfter: false,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'comment_view_mode': 'flat',
    });
    await pumpTopic(tester, page: page, postNo: 8);
    expect(find.text('8楼内容'), findsOneWidget);
    expect(find.text(l10nOf(tester).topicReplyTargetUnavailable), findsNothing);

    await replyToFloor(tester, 8, '刚发出的回复');
    await expandViewport(tester);
    expect(find.text('被引用楼层预览'), findsOneWidget);
    expect(find.text(l10nOf(tester).topicReplyTargetUnavailable), findsNothing);
    await disposePage(tester);
  });

  testWidgets('回复较远楼层时替换窗口并把新回复滚入视野', (tester) async {
    // 通知锚定窗口 [2..5];回复第 2 楼后新回复落在第 16 楼,与已加载窗口不相接。
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 2; floor <= 5; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: true,
    );
    await pumpTopic(tester, page: page, postNo: 2);
    expect(find.text('2楼内容'), findsOneWidget);
    await replyToFloor(tester, 2, '刚发出的回复');

    // 整窗替换为 [11..16]:窗口顶部不是新回复,必须把新回复本身滚入视野。
    expect(server.calls.last, 'anchor=9016 before=0 after=0 limit=20');
    expect(find.text('刚发出的回复').hitTestable(), findsOneWidget);
    await disposePage(tester);
  });

  testWidgets('回复待审时保留已加载窗口与游标', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: false,
    );
    await pumpTopic(tester, page: page, postNo: 8, pendingReply: true);
    expect(find.text('8楼内容'), findsOneWidget);
    await replyToFloor(tester, 8, '待审核的回复');

    // 服务端不把待审楼层放进任何窗口:不能因此清空已加载评论与游标。
    expect(server.calls.last, 'anchor=9016 before=0 after=0 limit=20');
    expect(find.text('待审核的回复'), findsNothing);
    await expandViewport(tester);
    expect(find.text('8楼内容'), findsOneWidget);
    expect(find.text('15楼内容'), findsOneWidget);
    await tester.tap(find.text(l10nOf(tester).topicEarlierReplies));
    await tester.pumpAndSettle();
    expect(server.calls.last, 'anchor=0 before=8 after=0 limit=0');
    await disposePage(tester);
  });

  testWidgets('新回复之后仍有他人楼层时也把它滚入视野', (tester) async {
    // 已加载窗口 24..35;回复第 24 楼后新回复落在 41 楼,取回的锚点窗口
    // 是 36..50(其后还有他人 42..50 楼),新回复不在列表末尾。
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 24; floor <= 35; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: true,
    );
    await pumpTopic(
      tester,
      page: page,
      floors: 40,
      postNo: 24,
      createdPostNo: 41,
      trailingReplies: true,
    );
    expect(find.text('24楼内容'), findsOneWidget);
    await replyToFloor(tester, 24, '刚发出的回复');

    expect(server.calls.last, 'anchor=9041 before=0 after=0 limit=20');
    expect(find.text('刚发出的回复').hitTestable(), findsOneWidget);
    await disposePage(tester);
  });

  testWidgets('回复合并后前后游标仍指向已加载窗口边界', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: false,
    );
    await pumpTopic(tester, page: page, postNo: 8);
    await replyToFloor(tester, 8, '刚发出的回复');
    final AppLocalizations l10n = AppLocalizations.of(
      tester.element(find.byType(TopicPage)),
    );

    // 展开视口以便完整断言已加载窗口;合并已到话题末尾,不再提供向后续载入口。
    await expandViewport(tester);
    expect(find.text(l10n.commonLoadMore), findsNothing);

    // 向前续载使用已加载窗口上界(第 8 楼),而不是新回复楼层;
    // 服务端即使返回与已加载窗口重叠的楼层(游标漂移),也不得重复渲染。
    server.overlapBeforeCursor = true;
    await tester.tap(find.text(l10n.topicEarlierReplies));
    await tester.pumpAndSettle();
    expect(server.calls.last, 'anchor=0 before=8 after=0 limit=0');
    expect(find.text('7楼内容'), findsOneWidget);
    expect(find.text('8楼内容'), findsOneWidget);
    await disposePage(tester);
  });

  testWidgets('外屏快速回复遇到验证码时展开验证并保留草稿', (tester) async {
    tester.view.physicalSize = duoCoverSize;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(right: 84, bottom: 34);
    tester.view.viewPadding = tester.view.padding;
    addTearDown(tester.view.reset);
    await pumpTopic(
      tester,
      page: anchoredPageJson(
        posts: [floorPost(1), floorPost(2)],
        hasBefore: false,
        hasAfter: false,
      ),
      reservedRegions: const WindowReservedRegions(
        size: duoCoverSize,
        safeArea: EdgeInsets.only(right: 84, bottom: 34),
        occlusions: [Rect.fromLTWH(382, 0, 84, 208)],
      ),
      requireReplyCaptcha: true,
    );
    const draft = '这是我的快速回复';
    await tester.enterText(find.byType(EditableText), draft);
    tester.view.padding = const FakeViewPadding(right: 84);
    tester.view.viewInsets = const FakeViewPadding(bottom: 304);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(GfFloatingComposer.trailingOrbKey));
    await tester.pumpAndSettle();
    final captcha = find.byKey(const Key('reply-captcha'));
    expect(captcha.hitTestable(), findsOneWidget);
    expect(tester.getRect(captcha).bottom, lessThanOrEqualTo(374));
    expect(composer(tester).controller.text, draft);
    expect(server.posts, hasLength(15));
    await tester.enterText(
      find.descendant(of: captcha, matching: find.byType(EditableText)),
      'ABCD',
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(GfPostComposer),
        matching: find.text(l10nOf(tester).commonSend),
      ),
    );
    await tester.pumpAndSettle();
    expect(server.posts.last.content, draft);
    expect(server.posts, hasLength(16));
    await disposePage(tester);
  });

  testWidgets('新用户高频回复验证码显示原因说明', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: false,
    );
    await pumpTopic(tester, page: page, postNo: 8, requireReplyCaptcha: true);

    await replyToFloor(tester, 8, '需要验证码的回复');

    expect(find.text(l10nOf(tester).publishCaptchaExplanation), findsOneWidget);
    expect(find.byKey(const Key('reply-captcha')), findsOneWidget);
    await disposePage(tester);
  });

  testWidgets('非回复 action 的验证码不显示回复说明', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[
        for (int floor = 8; floor <= 15; floor++) floorPost(floor),
      ],
      hasBefore: true,
      hasAfter: false,
    );
    await pumpTopic(
      tester,
      page: page,
      postNo: 8,
      requireReplyCaptcha: true,
      replyCaptchaAction: 'login',
    );

    await replyToFloor(tester, 8, '其他验证码 action');

    expect(find.byKey(const Key('reply-captcha')), findsOneWidget);
    expect(find.text(l10nOf(tester).publishCaptchaExplanation), findsNothing);
    await disposePage(tester);
  });

  testWidgets('点击楼层正文直接以该楼层为回复目标', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[floorPost(1), floorPost(2), floorPost(3)],
      hasBefore: false,
      hasAfter: false,
    );
    await pumpTopic(tester, page: page, floors: 3);
    final Finder body = find.text('2楼内容', findRichText: true);
    expect(body, findsOneWidget);

    await tester.tapAt(tester.getTopLeft(body) + const Offset(8, 8));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('topic-reply-composer')), findsOneWidget);
    final GfPostComposer replyComposer = composer(tester);
    expect(replyComposer.targetName, 'user2');
    expect(replyComposer.controller.text, '@user2 ');
    await disposePage(tester);
  });

  testWidgets('长按楼层正文可以选择文本且不误触直接回复', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[floorPost(1), floorPost(2), floorPost(3)],
      hasBefore: false,
      hasAfter: false,
    );
    await pumpTopic(tester, page: page, floors: 3);
    final Finder body = find.text('2楼内容', findRichText: true);
    expect(body, findsOneWidget);

    // RichText 在列表里会撑满可用宽度，按控件中心长按可能落在文字之外；
    // 这里取正文左上角附近，确保手势真正落在字形上。
    final Offset bodyPoint = tester.getTopLeft(body) + const Offset(8, 8);
    await tester.longPressAt(bodyPoint);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('topic-reply-composer')), findsNothing);
    final Finder bodyRegion = find.ancestor(
      of: body,
      matching: find.byType(SelectableRegion),
    );
    final SelectableRegionState region = tester.state<SelectableRegionState>(
      bodyRegion.first,
    );
    expect(
      region.contextMenuButtonItems.map(
        (ContextMenuButtonItem item) => item.type,
      ),
      contains(ContextMenuButtonType.copy),
    );

    // 选择态下再次轻点正文只应清除选择，不应误触回复。
    await tester.tapAt(bodyPoint);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('topic-reply-composer')), findsNothing);
    await disposePage(tester);
  });

  testWidgets('点击楼层操作栏或拖动滚动不会误触直接回复', (tester) async {
    final Map<String, dynamic> page = anchoredPageJson(
      posts: <PostPayload>[floorPost(1), floorPost(2), floorPost(3)],
      hasBefore: false,
      hasAfter: false,
    );
    await pumpTopic(tester, page: page, floors: 3);
    final AppLocalizations l10n = l10nOf(tester);
    final PostActions actions = tester
        .widgetList<PostActions>(find.byType(PostActions))
        .firstWhere((PostActions action) => action.post.postNo == 2);
    await tester.tap(
      find.descendant(
        of: find.byWidget(actions),
        matching: find.byTooltip(l10n.topicLike),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('topic-reply-composer')), findsNothing);

    final Finder body = find.text('2楼内容', findRichText: true);
    await tester.drag(body, const Offset(0, -120));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('topic-reply-composer')), findsNothing);
    await disposePage(tester);
  });

  testWidgets(
    '树状模式下回复早期线程且其后有大量长评论时仍滚动揭示新回复',
    (tester) async {
      tester.view.physicalSize = const Size(390, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      // 2 楼是早期根线程(已有 12 条较长子回复 3..14 楼,默认折叠只显示前 2 条),
      // 其后还有 35 条很长的独立根线程(15..49 楼),总高度远超 14 屏。
      // 回复 2 楼后展开线程会把新回复 50 楼推到当前视口与 cacheExtent 之外,
      // 且其后有大量内容,尾部回溯 14 屏无法到达。
      final String tallBody = List<String>.generate(
        18,
        (int i) => '长评论段落 $i：用于确保后续根线程占据超过二十个视口高度。',
      ).join('\n\n');
      final String childBody = List<String>.generate(
        4,
        (int i) => '子回复段落 $i：展开早期线程后把新回复推到首屏之外。',
      ).join('\n\n');
      final List<PostPayload> initialPosts = <PostPayload>[
        floorPost(1, content: '1楼主题正文'),
        floorPost(2, content: '早期根线程正文'),
        for (int floor = 3; floor <= 14; floor++)
          floorPost(
            floor,
            content: '早期线程子回复$floor\n\n$childBody',
            replyToPostId: 9002,
            replyToUsername: 'user2',
          ),
        for (int floor = 15; floor <= 49; floor++)
          floorPost(floor, content: '后续线程$floor\n\n$tallBody'),
      ];
      final Map<String, dynamic> page = anchoredPageJson(
        posts: initialPosts,
        hasBefore: false,
        hasAfter: false,
      );

      await pumpTopic(
        tester,
        page: page,
        serverPosts: List<PostPayload>.of(initialPosts),
        createdPostNo: 50,
        preserveReplyTo: true,
      );

      expect(find.text('早期根线程正文'), findsOneWidget);
      await replyToFloor(tester, 2, '早期线程的新回复内容');

      // 早期线程应自动展开,且新回复被准确滚入视野、可点击。
      expect(find.text('早期线程的新回复内容').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await disposePage(tester);
    },
  );

  testWidgets(
    '树状倒序模式下跳楼到长线程内早期子回复时可双向定位并展开',
    (tester) async {
      tester.view.physicalSize = const Size(390, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final String tallBody = List<String>.generate(
        16,
        (int i) => '倒序长评段落 $i：把较早根线程推到远离倒序列表顶部的位置。',
      ).join('\n\n');
      final List<PostPayload> posts = <PostPayload>[
        floorPost(1, content: '1楼主题正文'),
        floorPost(2, content: '2楼早期根线程'),
        for (int floor = 3; floor <= 7; floor++)
          floorPost(
            floor,
            content: floor == 6 ? '目标早期嵌套子回复6楼' : '早期线程子回复$floor',
            replyToPostId: 9002,
            replyToUsername: 'user2',
          ),
        for (int floor = 8; floor <= 35; floor++)
          floorPost(floor, content: '较晚根线程$floor\n\n$tallBody'),
      ];
      final Map<String, dynamic> fullPage = anchoredPageJson(
        posts: posts,
        hasBefore: false,
        hasAfter: false,
      );

      await pumpTopic(
        tester,
        page: fullPage,
        pageByPath: <String, Map<String, dynamic>>{
          '/p/post/100/6': fullPage,
          '/p/post/100/35': fullPage,
        },
        serverPosts: List<PostPayload>.of(posts),
      );

      // 切换为倒序模式:35 楼在最上方,2 楼早期线程在最底部(超过 20 屏之下)。
      final AppLocalizations l10n = l10nOf(tester);
      await tester.tap(find.text(l10n.commentSortDesc));
      await tester.pumpAndSettle();

      // 1) 倒序下跳到靠底部早期线程的第 6 楼(原本折叠在 2 楼下)。
      tester
          .widget<GfFloatingControls>(find.byType(GfFloatingControls))
          .onFloorTap!();
      await tester.pumpAndSettle();
      tester.widget<Slider>(find.byType(Slider)).onChanged!(6);
      tester.widget<Slider>(find.byType(Slider)).onChangeEnd!(6);
      await tester.pumpAndSettle();

      expect(find.text('目标早期嵌套子回复6楼').hitTestable(), findsOneWidget);

      // 2) 再从底部跳回倒序靠顶部的第 35 楼(远超 14 屏之上)。
      tester
          .widget<GfFloatingControls>(find.byType(GfFloatingControls))
          .onFloorTap!();
      await tester.pumpAndSettle();
      tester.widget<Slider>(find.byType(Slider)).onChanged!(35);
      tester.widget<Slider>(find.byType(Slider)).onChangeEnd!(35);
      await tester.pumpAndSettle();

      expect(find.textContaining('较晚根线程35').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await disposePage(tester);
    },
  );

  testWidgets(
    '树状只看楼主模式下跳楼到非楼主楼层时安全回退且不盲跳列表尾',
    (tester) async {
      tester.view.physicalSize = const Size(390, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final String tallBody = List<String>.generate(
        18,
        (int i) => '楼主长回复段落 $i：用于制造超过二十屏的只看楼主列表。',
      ).join('\n\n');
      final List<PostPayload> posts = <PostPayload>[
        floorPost(1, content: '1楼楼主正文'),
        // 非楼主第 2 楼
        floorPost(2, content: '非楼主评论2楼'),
        // 楼主自己的多条回复(author.id == 1)
        for (int floor = 3; floor <= 32; floor++)
          PostPayload(
            id: 9000 + floor,
            topicId: 100,
            postNo: floor,
            content: '楼主回复$floor\n\n$tallBody',
            renderedContent: '',
            processStatus: 0,
            isHidden: false,
            canModerate: false,
            author: const UserBriefPayload(
              id: 1,
              username: 'alice',
              avatarUrl: '',
            ),
            createdAt: '2025-01-15T09:00:00+08:00',
            isOwnPost: true,
            revisionCount: 1,
            likeCount: 0,
            isLiked: false,
            isBookmarked: false,
          ),
      ];
      final Map<String, dynamic> fullPage = anchoredPageJson(
        posts: posts,
        hasBefore: false,
        hasAfter: false,
      );

      await pumpTopic(
        tester,
        page: fullPage,
        pageByPath: <String, Map<String, dynamic>>{'/p/post/100/2': fullPage},
        serverPosts: List<PostPayload>.of(posts),
      );

      final AppLocalizations l10n = l10nOf(tester);
      await tester.tap(find.text(l10n.commentSortOnlyOp));
      await tester.pumpAndSettle();

      // 记录跳楼前位置(顶部附近)。
      final ScrollableState scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      final double beforeJump = scrollable.position.pixels;

      tester
          .widget<GfFloatingControls>(find.byType(GfFloatingControls))
          .onFloorTap!();
      await tester.pumpAndSettle();
      tester.widget<Slider>(find.byType(Slider)).onChanged!(2);
      tester.widget<Slider>(find.byType(Slider)).onChangeEnd!(2);
      await tester.pumpAndSettle();

      // 非楼主第 2 楼在只看楼主视图中不存在:不应盲目跳到列表尾部。
      expect(scrollable.position.pixels, closeTo(beforeJump, 24));
      expect(tester.takeException(), isNull);
      await disposePage(tester);
    },
  );
}
