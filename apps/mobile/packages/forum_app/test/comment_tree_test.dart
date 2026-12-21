import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/local/writing_store.dart';
import 'package:forum_app/src/pages/settings/settings_page.dart';
import 'package:forum_app/src/pages/topic/comment_tree.dart';
import 'package:forum_app/src/pages/topic/comment_tree_widgets.dart';
import 'package:forum_app/src/pages/topic/post_actions.dart';
import 'package:forum_app/src/pages/topic/topic_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/reading_preferences.dart';
import 'package:forum_app/src/widgets/markdown_view.dart';
import 'package:forum_app/src/widgets/user_badge.dart';
import 'package:markdown_widget/markdown_widget.dart' show MarkdownWidget;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/page_fixtures.dart'
    show parsePayload, topicDetailPayloadJson;
import 'pages_smoke_test.dart' show MemoryTokenStorage, NoopOfflineCache;

PostPayload _makePost({
  required int id,
  required int postNo,
  String content = '',
  int authorId = 10,
  String username = 'user',
  String? nickname,
  int? replyToPostId,
  int? replyToUserId,
  String? replyToUsername,
  int likeCount = 0,
  bool isLiked = false,
  bool isBookmarked = false,
  bool isAnonymous = false,
  String? publicUid,
}) {
  return PostPayload(
    id: id,
    topicId: 100,
    postNo: postNo,
    content: content.isEmpty ? 'Post #$postNo' : content,
    renderedContent: '<p>${content.isEmpty ? 'Post #$postNo' : content}</p>',
    processStatus: 0,
    isHidden: false,
    canModerate: false,
    author: UserBriefPayload(
      id: authorId,
      username: username,
      nickname: nickname,
      avatarUrl: '',
      publicUid: publicUid,
    ),
    isAnonymous: isAnonymous,
    createdAt: '2026-11-30T10:00:00Z',
    replyToPostId: replyToPostId,
    replyToUserId: replyToUserId,
    replyToUsername: replyToUsername,
    isOwnPost: false,
    likeCount: likeCount,
    isLiked: isLiked,
    isBookmarked: isBookmarked,
  );
}

Map<String, dynamic> _postJson({
  required int id,
  required int postNo,
  required String content,
  int authorId = 2,
  String username = 'bob',
  String? nickname,
  int? replyToPostId,
  int? replyToUserId,
  String? replyToUsername,
  int likeCount = 0,
  bool isLiked = false,
  bool isBookmarked = false,
  bool isSolution = false,
  bool canMarkSolution = false,
  bool isAnonymous = false,
  bool isOwnPost = false,
  String? publicUid,
  String createdAt = '2026-11-30T10:00:00Z',
}) => <String, dynamic>{
  'id': id,
  'topicId': 100,
  'postNo': postNo,
  'content': content,
  'renderedContent': '<p>$content</p>',
  'processStatus': 0,
  'isHidden': false,
  'canModerate': false,
  'author': <String, dynamic>{
    'id': authorId,
    'username': username,
    'nickname': ?nickname,
    'avatarUrl': '',
    'publicUid': ?publicUid,
  },
  'createdAt': createdAt,
  'replyToPostId': ?replyToPostId,
  'replyToUserId': ?replyToUserId,
  'replyToUsername': ?replyToUsername,
  'isOwnPost': isOwnPost,
  'isAnonymous': isAnonymous,
  'isSolution': isSolution,
  'canMarkSolution': canMarkSolution,
  'likeCount': likeCount,
  'isLiked': isLiked,
  'isBookmarked': isBookmarked,
};

Map<String, dynamic> _topicPayloadJson({
  required List<Map<String, dynamic>> posts,
  List<Map<String, dynamic>> replyTargets = const <Map<String, dynamic>>[],
  bool canPost = true,
  String? topicAuthorPublicUid,
}) {
  final Map<String, dynamic> json = topicDetailPayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  final Map<String, dynamic> topic = props['topic'] as Map<String, dynamic>;
  topic['replyCount'] = posts.length - 1;
  topic['author'] = <String, dynamic>{
    'id': 1,
    'username': 'alice',
    'nickname': 'Alice',
    'avatarUrl': '',
    'publicUid': ?topicAuthorPublicUid,
  };
  final Map<String, dynamic> stream =
      props['postStream'] as Map<String, dynamic>;
  stream['posts'] = posts;
  stream['replyTargets'] = replyTargets;
  stream['hasBefore'] = false;
  stream['hasAfter'] = false;
  stream['total'] = posts.length;
  stream['maxPostNo'] = posts.length;
  final Map<String, dynamic> perms =
      props['permissions'] as Map<String, dynamic>;
  perms['canPost'] = canPost;
  return json;
}

class _TreeFakePageRepository extends PageRepository {
  _TreeFakePageRepository(super.client, this.payload);

  final Map<String, dynamic> payload;

  @override
  Future<PagePayload> topicDetail(int topicId, {int? postNo}) async {
    return parsePayload(payload);
  }
}

class _TreeFakeTopicRepository extends TopicRepository {
  _TreeFakeTopicRepository(super.client, {this.windowBuilder});

  final PostWindowPayload Function({
    int? anchorPostId,
    int? anchorPostNo,
    int? beforePostNo,
    int? afterPostNo,
  })?
  windowBuilder;

  @override
  Future<PostWindowPayload> getPostWindow({
    required int topicId,
    int? anchorPostId,
    int? anchorPostNo,
    int? beforePostNo,
    int? afterPostNo,
    int? limit,
  }) async {
    if (windowBuilder != null) {
      return windowBuilder!(
        anchorPostId: anchorPostId,
        anchorPostNo: anchorPostNo,
        beforePostNo: beforePostNo,
        afterPostNo: afterPostNo,
      );
    }
    return const PostWindowPayload(
      posts: <PostPayload>[],
      replyTargets: <ReplyTargetPayload>[],
      hasBefore: false,
      hasAfter: false,
      total: 0,
      maxPostNo: 0,
    );
  }
}

class _TreeFakePostRepository extends PostRepository {
  _TreeFakePostRepository(super.client, {this.onCreate});

  final Future<CreatePostResult> Function(String content, int replyToPostId)?
  onCreate;

  int? lastLikedPostId;
  int? lastBookmarkedPostId;

  @override
  Future<bool> likePost({required int postId, required int action}) async {
    lastLikedPostId = postId;
    return action == 1;
  }

  @override
  Future<bool> bookmarkPost({required int postId, required int action}) async {
    lastBookmarkedPostId = postId;
    return action == 1;
  }

  @override
  Future<CreatePostResult> createPost({
    required int topicId,
    required String content,
    int? replyToPostId,
    String? identity,
    String? captchaId,
    String? captchaCode,
  }) async {
    if (onCreate != null) {
      return onCreate!(content, replyToPostId ?? 0);
    }
    return const CreatePostResult(id: 9999, postNo: 99, renderedContent: '');
  }
}

void main() {
  group('buildCommentThreads (pure Dart)', () {
    test('collapses arbitrary depth to 2 levels with Xiaohongshu prefix rules', () {
      final PostPayload p2 = _makePost(
        id: 202,
        postNo: 2,
        authorId: 2,
        username: 'momo',
        nickname: 'MOMO',
      );
      final PostPayload p3 = _makePost(
        id: 203,
        postNo: 3,
        authorId: 3,
        username: 'cat',
        nickname: '小猫咪',
        replyToPostId: 202,
        replyToUserId: 2,
        replyToUsername: 'momo',
      );
      final PostPayload p4 = _makePost(
        id: 204,
        postNo: 4,
        authorId: 4,
        username: 'aug16',
        replyToPostId: 203,
        replyToUserId: 3,
        replyToUsername: 'cat',
      );
      final PostPayload p5 = _makePost(
        id: 205,
        postNo: 5,
        authorId: 5,
        username: 'kris',
        replyToPostId: 204,
        replyToUserId: 4,
        replyToUsername: 'aug16',
      );

      // Pass out of order to ensure sorting and memoization do not depend on order.
      final List<CommentThread> threads = buildCommentThreads(
        <PostPayload>[p5, p3, p4, p2],
        mainPostId: 201,
      );

      expect(threads, hasLength(1));
      expect(threads.first.root.id, 202);
      expect(threads.first.orphanReplyTarget, isNull);
      expect(
        threads.first.children.map((CommentTreeChild c) => c.post.id).toList(),
        <int>[203, 204, 205],
      );
      // Direct reply to root omits prefix (null).
      expect(threads.first.children[0].replyToTarget, isNull);
      // Child-to-child replies keep their immediate parent target.
      expect(threads.first.children[1].replyToTarget?.postId, 203);
      expect(threads.first.children[1].replyToTarget?.author?.nickname, '小猫咪');
      expect(threads.first.children[2].replyToTarget?.postId, 204);
      expect(threads.first.children[2].replyToTarget?.author?.username, 'aug16');
    });

    test('treats null, 0, mainPostId, and postNo==1 replyTarget as roots', () {
      final PostPayload p2 = _makePost(id: 202, postNo: 2, replyToPostId: null);
      final PostPayload p3 = _makePost(id: 203, postNo: 3, replyToPostId: 0);
      final PostPayload p4 = _makePost(id: 204, postNo: 4, replyToPostId: 201);
      final PostPayload p5 = _makePost(id: 205, postNo: 5, replyToPostId: 201);

      final List<CommentThread> withMainId = buildCommentThreads(
        <PostPayload>[p2, p3, p4],
        mainPostId: 201,
      );
      expect(withMainId.map((t) => t.root.id).toList(), <int>[202, 203, 204]);
      for (final CommentThread t in withMainId) {
        expect(t.orphanReplyTarget, isNull);
      }

      // When mainPost is unloaded (deep link), replyTargets[201].postNo == 1
      // identifies a topic-level reply as root, not orphan.
      final List<CommentThread> withoutMainId = buildCommentThreads(
        <PostPayload>[p5],
        mainPostId: null,
        replyTargets: <int, ReplyTargetPayload>{
          201: const ReplyTargetPayload(
            id: 201,
            postNo: 1,
            author: UserBriefPayload(id: 1, username: 'op', avatarUrl: ''),
          ),
        },
      );
      expect(withoutMainId, hasLength(1));
      expect(withoutMainId.first.root.id, 205);
      expect(withoutMainId.first.orphanReplyTarget, isNull);
    });

    test('promotes unloaded-parent replies to orphan roots and collapses their descendants', () {
      final PostPayload orphan = _makePost(
        id: 308,
        postNo: 8,
        replyToPostId: 302,
        replyToUserId: 22,
        replyToUsername: 'ghost',
      );
      final PostPayload childOfOrphan = _makePost(
        id: 309,
        postNo: 9,
        replyToPostId: 308,
      );
      final PostPayload unavailableOrphan = _makePost(
        id: 310,
        postNo: 10,
        replyToPostId: 303,
      );

      final List<CommentThread> threads = buildCommentThreads(
        <PostPayload>[orphan, childOfOrphan, unavailableOrphan],
        mainPostId: 301,
        replyTargets: <int, ReplyTargetPayload>{
          302: const ReplyTargetPayload(
            id: 302,
            postNo: 2,
            author: UserBriefPayload(
              id: 22,
              username: 'ghost',
              nickname: 'Ghost',
              avatarUrl: '',
            ),
          ),
          303: const ReplyTargetPayload(
            id: 303,
            author: UserBriefPayload(id: 0, username: '', avatarUrl: ''),
            unavailable: true,
          ),
        },
      );

      expect(threads, hasLength(2));
      expect(threads[0].root.id, 308);
      expect(threads[0].orphanReplyTarget?.postNo, 2);
      expect(threads[0].orphanReplyTarget?.author?.nickname, 'Ghost');
      expect(threads[0].orphanReplyTarget?.unavailable, isFalse);
      expect(threads[0].children, hasLength(1));
      expect(threads[0].children.first.post.id, 309);
      expect(threads[0].children.first.replyToTarget, isNull);

      expect(threads[1].root.id, 310);
      expect(threads[1].orphanReplyTarget?.unavailable, isTrue);
    });

    test('guards cycles and >64 hop chains with zero-loss invariant', () {
      // Self cycle + 2-node cycle.
      final PostPayload selfCycle = _makePost(
        id: 401,
        postNo: 2,
        replyToPostId: 401,
      );
      final PostPayload cycleA = _makePost(
        id: 402,
        postNo: 3,
        replyToPostId: 403,
      );
      final PostPayload cycleB = _makePost(
        id: 403,
        postNo: 4,
        replyToPostId: 402,
      );

      final List<CommentThread> cycleThreads = buildCommentThreads(
        <PostPayload>[selfCycle, cycleA, cycleB],
      );
      final int cycleCount = cycleThreads.fold<int>(
        0,
        (int sum, CommentThread t) => sum + 1 + t.children.length,
      );
      expect(cycleCount, 3);

      // 70-hop chain passed deepest-first so maxHops is hit before ancestor is cached.
      final List<PostPayload> deepChain = <PostPayload>[
        for (int i = 70; i >= 1; i--)
          _makePost(
            id: 1000 + i,
            postNo: i + 1,
            replyToPostId: i == 1 ? null : 1000 + i - 1,
          ),
      ];
      final List<CommentThread> deepThreads = buildCommentThreads(deepChain);
      final int deepCount = deepThreads.fold<int>(
        0,
        (int sum, CommentThread t) => sum + 1 + t.children.length,
      );
      expect(deepCount, deepChain.length);
    });

    test('sorts roots asc/desc while keeping children strictly ascending', () {
      final List<PostPayload> replies = <PostPayload>[
        _makePost(id: 10, postNo: 2),
        _makePost(id: 11, postNo: 3, replyToPostId: 10),
        _makePost(id: 12, postNo: 5, replyToPostId: 10),
        _makePost(id: 20, postNo: 4),
        _makePost(id: 21, postNo: 6, replyToPostId: 20),
      ];

      final List<CommentThread> asc = buildCommentThreads(replies);
      expect(asc.map((t) => t.root.postNo).toList(), <int>[2, 4]);
      expect(asc[0].children.map((c) => c.post.postNo).toList(), <int>[3, 5]);

      final List<CommentThread> desc = buildCommentThreads(
        replies,
        sortDescending: true,
      );
      expect(desc.map((t) => t.root.postNo).toList(), <int>[4, 2]);
      expect(desc[1].children.map((c) => c.post.postNo).toList(), <int>[3, 5]);

      // findCommentThreadRootId finds both roots and nested children.
      expect(findCommentThreadRootId(asc, postId: 12), 10);
      expect(findCommentThreadRootId(asc, postNo: 6), 20);
      expect(findCommentThreadRootId(asc, postId: 999), isNull);
    });
  });

  group('Comment Tree View widgets & TopicPage integration', () {
    Future<void> pumpTopicPage(
      WidgetTester tester, {
      required Map<String, dynamic> payload,
      _TreeFakeTopicRepository? topicRepo,
      _TreeFakePostRepository? postRepo,
      int? initialPostNo,
      Size size = const Size(390, 900),
      double textScale = 1.0,
      Brightness brightness = Brightness.light,
      Locale locale = const Locale('zh'),
      Map<String, Object> initialPrefs = const <String, Object>{},
    }) async {
      SharedPreferences.setMockInitialValues(initialPrefs);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final MemoryTokenStorage storage = MemoryTokenStorage();
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: storage,
        baseUrl: 'http://fake.local',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tokenStorageProvider.overrideWithValue(storage),
            currentUserProvider.overrideWith(
              (_) async => const CurrentUser(id: 1, username: 'alice'),
            ),
            writingStoreProvider.overrideWithValue(WritingStore()),
            pageRepositoryProvider.overrideWithValue(
              _TreeFakePageRepository(client, payload),
            ),
            topicRepositoryProvider.overrideWithValue(
              topicRepo ?? _TreeFakeTopicRepository(client),
            ),
            postRepositoryProvider.overrideWithValue(
              postRepo ?? _TreeFakePostRepository(client),
            ),
            offlineTopicCacheProvider.overrideWithValue(NoopOfflineCache()),
          ],
          child: MaterialApp(
            theme: gfThemeData(brightness),
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (BuildContext context, Widget? child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: TopicPage(topicId: 100, initialPostNo: initialPostNo),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tearDownMarkdownTimers(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets(
      'tree header with solution stamp, OP and anonymous tags stays inside narrow widths',
      (WidgetTester tester) async {
        final Map<String, dynamic> payload = _topicPayloadJson(
          topicAuthorPublicUid: 'persona-1',
          posts: <Map<String, dynamic>>[
            _postJson(id: 1001, postNo: 1, content: '主帖', authorId: 1, username: 'alice', nickname: 'Alice'),
            _postJson(
              id: 1002,
              postNo: 2,
              content: '一级评论',
              authorId: 1,
              username: 'alice',
              nickname: '很长很长的昵称',
              createdAt: '2020-01-01T00:00:00Z',
              isSolution: true,
              canMarkSolution: true,
              isAnonymous: true,
              isOwnPost: true,
              publicUid: 'persona-1',
            ),
            _postJson(
              id: 1003,
              postNo: 3,
              content: '子回复',
              authorId: 1,
              username: 'alice',
              nickname: '很长很长的昵称',
              createdAt: '2020-01-01T00:00:00Z',
              replyToPostId: 1002,
              replyToUserId: 2,
              replyToUsername: 'momo',
              isSolution: true,
              canMarkSolution: true,
              isAnonymous: true,
              isOwnPost: true,
              publicUid: 'persona-1',
            ),
          ],
        );
        for (final Locale locale in const <Locale>[
          Locale('zh'),
          Locale('en'),
          Locale('de'),
        ]) {
          for (final (Size size, double scale) in <(Size, double)>[
            (const Size(320, 2400), 2.0),
            (const Size(320, 2400), 1.0),
            (const Size(390, 2400), 1.0),
          ]) {
            await pumpTopicPage(
              tester,
              payload: payload,
              size: size,
              textScale: scale,
              locale: locale,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: 'overflow at $locale $size scale $scale',
            );
            expect(find.byType(TreeRootCommentTile), findsOneWidget);
            expect(find.byType(TreeChildCommentTile), findsOneWidget);
          }
        }
        // At the normal zh 390 width the OP and anonymous tags fit fully.
        await pumpTopicPage(tester, payload: payload, size: const Size(390, 2400));
        final AppLocalizations l10n = AppLocalizations.of(
          tester.element(find.byType(TreeChildCommentTile)),
        );
        expect(find.text(l10n.commentAuthorOp), findsWidgets);
        expect(find.text(l10n.anonymousTagOwn), findsWidgets);
        expect(find.byKey(const Key('post-solution-stamp-1003')), findsOneWidget);
        expect(find.byKey(const Key('post-solution-tap-1003')), findsOneWidget);
        await tearDownMarkdownTimers(tester);
      },
    );

    testWidgets(
      'flat post header with stamp and tags stays inside narrow widths',
      (WidgetTester tester) async {
        final Map<String, dynamic> payload = _topicPayloadJson(
          posts: <Map<String, dynamic>>[
            _postJson(id: 1001, postNo: 1, content: '主帖', authorId: 1, username: 'alice', nickname: 'Alice'),
            _postJson(
              id: 1002,
              postNo: 2,
              content: '一级评论',
              authorId: 1,
              username: 'alice',
              nickname: '很长很长的昵称',
              createdAt: '2020-01-01T00:00:00Z',
              isSolution: true,
              canMarkSolution: true,
              isAnonymous: true,
              isOwnPost: true,
              publicUid: 'persona-1',
            ),
          ],
        );
        for (final Locale locale in const <Locale>[
          Locale('zh'),
          Locale('en'),
          Locale('de'),
        ]) {
          await pumpTopicPage(
            tester,
            payload: payload,
            size: const Size(320, 2400),
            textScale: 2.0,
            locale: locale,
            initialPrefs: const <String, Object>{'comment_view_mode': 'flat'},
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'flat overflow at $locale 320 scale 2.0',
          );
        }
        await pumpTopicPage(
          tester,
          payload: payload,
          size: const Size(390, 2400),
          initialPrefs: const <String, Object>{'comment_view_mode': 'flat'},
        );
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('post-solution-stamp-1002')), findsOneWidget);
        expect(find.byKey(const Key('post-solution-tap-1002')), findsOneWidget);
        await tearDownMarkdownTimers(tester);
      },
    );

    testWidgets(
      'defaults to Tree View with Xiaohongshu nesting, inline child-to-child prefix, collapse/expand, and Flat toggle persistence',
      (WidgetTester tester) async {
        final Map<String, dynamic> payload = _topicPayloadJson(
          posts: <Map<String, dynamic>>[
            _postJson(id: 1001, postNo: 1, content: '主帖内容', authorId: 1, username: 'alice', nickname: 'Alice'),
            _postJson(id: 1002, postNo: 2, content: '一级评论A', authorId: 2, username: 'momo', nickname: 'MOMO', likeCount: 12),
            _postJson(id: 1003, postNo: 3, content: '直回复一级', authorId: 3, username: 'cat', nickname: '小猫咪', replyToPostId: 1002, replyToUserId: 2, replyToUsername: 'momo'),
            _postJson(id: 1004, postNo: 4, content: '回复子评论', authorId: 4, username: 'aug16', nickname: 'aug16', replyToPostId: 1003, replyToUserId: 3, replyToUsername: 'cat'),
            _postJson(id: 1005, postNo: 5, content: '第三条子回复', authorId: 1, username: 'alice', nickname: 'Alice', replyToPostId: 1002, replyToUserId: 2, replyToUsername: 'momo'),
            _postJson(id: 1006, postNo: 6, content: '第四条子回复', authorId: 5, username: 'kris', nickname: 'Kris', replyToPostId: 1004, replyToUserId: 4, replyToUsername: 'aug16'),
            _postJson(id: 1007, postNo: 7, content: '一级评论B', authorId: 6, username: 'bob', nickname: 'Bob'),
          ],
        );

        await pumpTopicPage(tester, payload: payload, size: const Size(390, 1400));

        // Nesting conveys reply structure without shrinking the reading text.
        for (final id in [1002, 1003, 1004]) {
          final markdown = tester.widget<MarkdownWidget>(
            find.descendant(
              of: find.byKey(ValueKey('post-reply-tap-$id')),
              matching: find.byType(MarkdownWidget),
            ),
          );
          final body = markdown.config!.p.textStyle;
          expect(body.fontSize, GfRichContentTypography.readingBodySize);
          expect(body.height, greaterThanOrEqualTo(1.55));
        }

        // Default is Tree View: root #2 + first 2 children visible, 2 hidden.
        expect(find.byType(TreeRootCommentTile), findsNWidgets(2));
        expect(find.byType(TreeChildCommentTile), findsNWidgets(2));
        expect(find.text('一级评论A'), findsOneWidget);
        expect(find.text('直回复一级'), findsOneWidget);
        // Child #4 replies to child #3 -> shows inline `回复 小猫咪: 回复子评论`
        // inside a single RichText span (NOT split onto a separate line).
        final Finder child4Body = find.byKey(
          const ValueKey<String>('post-reply-tap-1004'),
        );
        final List<RichText> child4RichTexts = tester
            .widgetList<RichText>(
              find.descendant(of: child4Body, matching: find.byType(RichText)),
            )
            .toList();
        expect(child4RichTexts, hasLength(1));
        final String child4Plain = child4RichTexts.single.text.toPlainText();
        expect(child4Plain, contains('回复 小猫咪: '));
        expect(child4Plain, contains('回复子评论'));
        // Direct reply to root #2 omits `回复 MOMO`.
        expect(find.textContaining('回复 MOMO'), findsNothing);
        // Collapsed beyond 2 children.
        expect(find.text('第三条子回复'), findsNothing);
        expect(find.byKey(const Key('thread-expand-1002')), findsOneWidget);
        expect(find.text('展开 2 条回复'), findsOneWidget);

        // Child avatar left edge aligns to root content column (60dp).
        final Rect rootBodyRect = tester.getRect(
          find.byKey(const ValueKey<String>('post-reply-tap-1002')),
        );
        final Finder childTile = find.byType(TreeChildCommentTile).first;
        final Finder childAvatar = find.descendant(
          of: childTile,
          matching: find.byType(GfAvatar),
        );
        expect(tester.getRect(childAvatar).left, closeTo(rootBodyRect.left, 1));

        // Only 1 inter-thread divider between the 2 root threads (zero between children).
        expect(
          find.byWidgetPredicate(
            (Widget w) => w is GfDivider && w.inset == kCommentTreeContentInset,
          ),
          findsOneWidget,
        );

        // Expand hidden replies.
        await tester.tap(find.byKey(const Key('thread-expand-1002')));
        await tester.pumpAndSettle();
        expect(find.text('第三条子回复'), findsOneWidget);
        expect(find.textContaining('第四条子回复'), findsOneWidget);
        expect(find.textContaining('回复 aug16'), findsOneWidget);
        // OP badge shown on OP's reply (#5).
        expect(find.text('作者'), findsOneWidget);
        expect(find.byKey(const Key('thread-collapse-1002')), findsOneWidget);

        // Collapse again.
        await tester.tap(find.byKey(const Key('thread-collapse-1002')));
        await tester.pumpAndSettle();
        expect(find.text('第三条子回复'), findsNothing);
        expect(find.byKey(const Key('thread-expand-1002')), findsOneWidget);

        // Tree/Flat toggle no longer lives on TopicPage (moved to Settings).
        expect(find.byKey(const Key('comment-view-mode-tree')), findsNothing);
        expect(find.byKey(const Key('comment-view-mode-flat')), findsNothing);

        // Switching to Flat View via provider persists 'flat' and switches off Tree tiles.
        final ProviderContainer container = ProviderScope.containerOf(
          tester.element(find.byType(TopicPage)),
        );
        container
            .read(commentViewModeProvider.notifier)
            .setMode(CommentViewMode.flat);
        await tester.pumpAndSettle();
        expect(find.byType(TreeRootCommentTile), findsNothing);
        expect(find.byType(TreeChildCommentTile), findsNothing);
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(CommentViewModeNotifier.prefsKey), 'flat');

        // Switching back to Tree View persists 'tree'.
        container
            .read(commentViewModeProvider.notifier)
            .setMode(CommentViewMode.tree);
        await tester.pumpAndSettle();
        expect(find.byType(TreeRootCommentTile), findsNWidgets(2));
        expect(prefs.getString(CommentViewModeNotifier.prefsKey), 'tree');

        expect(tester.takeException(), isNull);
        await tearDownMarkdownTimers(tester);
      },
    );

    for (final Locale locale in const <Locale>[Locale('en'), Locale('zh')]) {
      testWidgets(
        'places replies count and sort capsule on the same row right-aligned at 390px (${locale.languageCode})',
        (WidgetTester tester) async {
          final Map<String, dynamic> payload = _topicPayloadJson(
            posts: <Map<String, dynamic>>[
              _postJson(
                id: 1001,
                postNo: 1,
                content: 'Main topic body',
                authorId: 1,
                username: 'alice',
              ),
              _postJson(
                id: 1002,
                postNo: 2,
                content: 'First reply',
                authorId: 2,
                username: 'bob',
              ),
            ],
          );
          ((payload['props'] as Map<String, dynamic>)['topic']
                  as Map<String, dynamic>)['replyCount'] =
              83;

          await pumpTopicPage(
            tester,
            payload: payload,
            size: const Size(390, 900),
            locale: locale,
          );

          expect(find.byKey(const Key('comment-view-mode-tree')), findsNothing);
          expect(find.byKey(const Key('comment-view-mode-flat')), findsNothing);

          final Finder countFinder = find.byKey(
            const Key('topic-replies-count'),
          );
          final Finder capsuleFinder = find.byKey(
            const Key('topic-comment-sort-capsule'),
          );
          expect(countFinder, findsOneWidget);
          expect(capsuleFinder, findsOneWidget);

          final Rect countRect = tester.getRect(countFinder);
          final Rect capsuleRect = tester.getRect(capsuleFinder);
          // Same horizontal row, non-overlapping, and flush right inside 16dp gutter.
          expect(capsuleRect.center.dy, closeTo(countRect.center.dy, 2));
          expect(capsuleRect.left, greaterThanOrEqualTo(countRect.right));
          expect(capsuleRect.right, closeTo(390 - 16, 1));
          expect(tester.takeException(), isNull);
          await tearDownMarkdownTimers(tester);
        },
      );
    }

    testWidgets(
      'Settings toggles commentViewModeProvider between Tree and Flat and updates TopicPage',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        tester.view.physicalSize = const Size(390, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final Map<String, dynamic> payload = _topicPayloadJson(
          posts: <Map<String, dynamic>>[
            _postJson(id: 1001, postNo: 1, content: '主帖', authorId: 1, username: 'alice'),
            _postJson(id: 1002, postNo: 2, content: '一级评论', authorId: 2, username: 'bob'),
            _postJson(id: 1003, postNo: 3, content: '二级回复', authorId: 3, username: 'cat', replyToPostId: 1002, replyToUsername: 'bob'),
          ],
        );
        final MemoryTokenStorage storage = MemoryTokenStorage();
        final GfApiClient client = GfApiClient(
          dio: Dio(),
          tokenStorage: storage,
          baseUrl: 'http://fake.local',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStorageProvider.overrideWithValue(storage),
              currentUserProvider.overrideWith((_) async => null),
              writingStoreProvider.overrideWithValue(WritingStore()),
              pageRepositoryProvider.overrideWithValue(
                _TreeFakePageRepository(client, payload),
              ),
              topicRepositoryProvider.overrideWithValue(
                _TreeFakeTopicRepository(client),
              ),
              postRepositoryProvider.overrideWithValue(
                _TreeFakePostRepository(client),
              ),
              offlineTopicCacheProvider.overrideWithValue(NoopOfflineCache()),
            ],
            child: MaterialApp(
              theme: gfThemeData(Brightness.light),
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Builder(
                builder: (BuildContext context) => Scaffold(
                  body: Column(
                    children: <Widget>[
                      TextButton(
                        key: const Key('open-settings-btn'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsPage(),
                          ),
                        ),
                        child: const Text('Settings'),
                      ),
                      const Expanded(child: TopicPage(topicId: 100)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // TopicPage defaults to Tree View.
        expect(find.byType(TreeRootCommentTile), findsOneWidget);
        expect(find.byType(TreeChildCommentTile), findsOneWidget);

        // Open Settings and verify Comment view row shows Tree (`树状`).
        await tester.tap(find.byKey(const Key('open-settings-btn')));
        await tester.pumpAndSettle();
        final Finder row = find.byKey(
          const Key('settings-category-comment-view'),
        );
        expect(row, findsOneWidget);
        expect(
          find.descendant(of: row, matching: find.text('评论视图')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: row, matching: find.text('树状')),
          findsOneWidget,
        );

        // Pick Flat (`扁平`) in the choice sheet.
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('settings-comment-view-tree')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('settings-comment-view-flat')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('settings-comment-view-flat')));
        await tester.pumpAndSettle();

        // Row updates to Flat (`扁平`) and SharedPreferences persists 'flat'.
        expect(
          find.descendant(of: row, matching: find.text('扁平')),
          findsOneWidget,
        );
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(CommentViewModeNotifier.prefsKey), 'flat');

        // Returning to TopicPage reflects Flat view immediately.
        Navigator.of(tester.element(find.byType(SettingsPage))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(TreeRootCommentTile), findsNothing);
        expect(find.byType(TreeChildCommentTile), findsNothing);

        // Switch back to Tree via Settings.
        await tester.tap(find.byKey(const Key('open-settings-btn')));
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settings-comment-view-tree')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: row, matching: find.text('树状')),
          findsOneWidget,
        );
        expect(prefs.getString(CommentViewModeNotifier.prefsKey), 'tree');

        Navigator.of(tester.element(find.byType(SettingsPage))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(TreeRootCommentTile), findsOneWidget);
        expect(find.byType(TreeChildCommentTile), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tearDownMarkdownTimers(tester);
      },
    );

    testWidgets(
      'auto-expands parent thread on deep-link initialPostNo to hidden child',
      (WidgetTester tester) async {
        final Map<String, dynamic> payload = _topicPayloadJson(
          posts: <Map<String, dynamic>>[
            _postJson(id: 1001, postNo: 1, content: '主帖', authorId: 1, username: 'alice'),
            _postJson(id: 1002, postNo: 2, content: '根评论', authorId: 2, username: 'u2'),
            _postJson(id: 1003, postNo: 3, content: '子1', authorId: 3, username: 'u3', replyToPostId: 1002),
            _postJson(id: 1004, postNo: 4, content: '子2', authorId: 4, username: 'u4', replyToPostId: 1002),
            _postJson(id: 1005, postNo: 5, content: '子3', authorId: 5, username: 'u5', replyToPostId: 1002),
            _postJson(id: 1006, postNo: 6, content: '深链目标子4', authorId: 6, username: 'u6', replyToPostId: 1002),
          ],
        );

        await pumpTopicPage(
          tester,
          payload: payload,
          initialPostNo: 6,
          size: const Size(390, 1400),
        );

        // Thread #1002 auto-expanded because floor #6 is its 4th child.
        expect(find.text('深链目标子4'), findsOneWidget);
        expect(find.byKey(const Key('thread-collapse-1002')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tearDownMarkdownTimers(tester);
      },
    );

    testWidgets(
      'auto-expands collapsed thread after posting a new reply to its child',
      (WidgetTester tester) async {
        final List<Map<String, dynamic>> initialPosts = <Map<String, dynamic>>[
          _postJson(id: 1001, postNo: 1, content: '主帖', authorId: 1, username: 'alice'),
          _postJson(id: 1002, postNo: 2, content: '根评论', authorId: 2, username: 'u2'),
          _postJson(id: 1003, postNo: 3, content: '子1', authorId: 3, username: 'u3', replyToPostId: 1002),
          _postJson(id: 1004, postNo: 4, content: '子2', authorId: 4, username: 'u4', replyToPostId: 1002),
          _postJson(id: 1005, postNo: 5, content: '子3', authorId: 5, username: 'u5', replyToPostId: 1002),
        ];
        final PostPayload createdPost = _makePost(
          id: 1006,
          postNo: 6,
          content: '新发出的子回复',
          authorId: 1,
          username: 'alice',
          replyToPostId: 1003,
          replyToUserId: 3,
          replyToUsername: 'u3',
        );

        final GfApiClient client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemoryTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final _TreeFakeTopicRepository topicRepo = _TreeFakeTopicRepository(
          client,
          windowBuilder: ({anchorPostId, anchorPostNo, beforePostNo, afterPostNo}) {
            return PostWindowPayload(
              posts: <PostPayload>[
                for (final Map<String, dynamic> p in initialPosts)
                  PostPayload.fromJson(p),
                createdPost,
              ],
              replyTargets: const <ReplyTargetPayload>[],
              hasBefore: false,
              hasAfter: false,
              total: 6,
              maxPostNo: 6,
            );
          },
        );
        final _TreeFakePostRepository postRepo = _TreeFakePostRepository(
          client,
          onCreate: (_, _) async => const CreatePostResult(
            id: 1006,
            postNo: 6,
            renderedContent: '<p>新发出的子回复</p>',
          ),
        );

        await pumpTopicPage(
          tester,
          payload: _topicPayloadJson(posts: initialPosts),
          topicRepo: topicRepo,
          postRepo: postRepo,
          size: const Size(390, 1400),
        );

        // Initially collapsed (only 2 children shown).
        expect(find.text('子3'), findsNothing);
        expect(find.byKey(const Key('thread-expand-1002')), findsOneWidget);

        // Tap Reply on child #3 (`postNo: 3`).
        final PostActions child3Actions = tester
            .widgetList<PostActions>(find.byType(PostActions))
            .firstWhere((PostActions a) => a.post.postNo == 3);
        child3Actions.onReply!.call();
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(EditableText).first, '新发出的子回复');
        await tester.pumpAndSettle();
        await tester.tap(find.text('发送'));
        await tester.pumpAndSettle();

        // Thread #1002 auto-expanded so the newly created 4th child is visible.
        expect(find.textContaining('新发出的子回复'), findsOneWidget);
        expect(find.byKey(const Key('thread-collapse-1002')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tearDownMarkdownTimers(tester);
      },
    );

    testWidgets(
      'Tree View desc sort reverses roots while preserving child ascending order',
      (WidgetTester tester) async {
        final List<Map<String, dynamic>> posts = <Map<String, dynamic>>[
          _postJson(id: 1001, postNo: 1, content: '主帖', authorId: 1, username: 'alice'),
          _postJson(id: 1002, postNo: 2, content: '根A', authorId: 2, username: 'u2'),
          _postJson(id: 1003, postNo: 3, content: '根A子1', authorId: 3, username: 'u3', replyToPostId: 1002),
          _postJson(id: 1004, postNo: 4, content: '根A子2', authorId: 4, username: 'u4', replyToPostId: 1002),
          _postJson(id: 1005, postNo: 5, content: '根B', authorId: 5, username: 'u5'),
        ];

        final GfApiClient client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemoryTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final _TreeFakeTopicRepository topicRepo = _TreeFakeTopicRepository(
          client,
          windowBuilder: ({anchorPostId, anchorPostNo, beforePostNo, afterPostNo}) {
            return PostWindowPayload(
              posts: <PostPayload>[
                for (final Map<String, dynamic> p in posts)
                  PostPayload.fromJson(p),
              ],
              replyTargets: const <ReplyTargetPayload>[],
              hasBefore: false,
              hasAfter: false,
              total: posts.length,
              maxPostNo: posts.length,
            );
          },
        );

        await pumpTopicPage(
          tester,
          payload: _topicPayloadJson(posts: posts),
          topicRepo: topicRepo,
          size: const Size(390, 1400),
        );

        // Asc: Root A above Root B, Child 1 above Child 2.
        expect(
          tester.getTopLeft(find.text('根A')).dy,
          lessThan(tester.getTopLeft(find.text('根B')).dy),
        );
        expect(
          tester.getTopLeft(find.text('根A子1')).dy,
          lessThan(tester.getTopLeft(find.text('根A子2')).dy),
        );

        await tester.tap(find.text('倒序'));
        await tester.pumpAndSettle();

        // Desc: Root B above Root A, while Root A's children remain ascending!
        expect(
          tester.getTopLeft(find.text('根B')).dy,
          lessThan(tester.getTopLeft(find.text('根A')).dy),
        );
        expect(
          tester.getTopLeft(find.text('根A子1')).dy,
          lessThan(tester.getTopLeft(find.text('根A子2')).dy),
        );
        expect(tester.takeException(), isNull);
        await tearDownMarkdownTimers(tester);
      },
    );

    testWidgets(
      'GfMarkdownView leadingSpan inlines before paragraphs, falls back above non-paragraph blocks, and keeps mention offsets intact',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: gfThemeData(Brightness.light),
              locale: const Locale('zh'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const <Widget>[
                    GfMarkdownView(
                      key: Key('md-quote'),
                      data: '> 引用第一行',
                      leadingSpan: TextSpan(text: '回复 小猫咪: '),
                    ),
                    GfMarkdownView(
                      key: Key('md-mention'),
                      data: '你好 @alice 测试',
                      mentions: <PostMention>[
                        PostMention(
                          username: 'alice',
                          userId: 1,
                          start: 3,
                          end: 9,
                        ),
                      ],
                      leadingSpan: TextSpan(text: '回复 冰美式: '),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Blockquote falls back to leading line above quote (2 separate RichTexts).
        final List<RichText> quoteTexts = tester
            .widgetList<RichText>(
              find.descendant(
                of: find.byKey(const Key('md-quote')),
                matching: find.byType(RichText),
              ),
            )
            .toList();
        expect(quoteTexts.length, greaterThanOrEqualTo(2));
        expect(quoteTexts.first.text.toPlainText(), contains('回复 小猫咪'));
        expect(
          quoteTexts.any((RichText t) => t.text.toPlainText().contains('引用第一行')),
          isTrue,
        );

        // Paragraph with mention inlines leadingSpan into the SAME single RichText.
        final List<RichText> mentionTexts = tester
            .widgetList<RichText>(
              find.descendant(
                of: find.byKey(const Key('md-mention')),
                matching: find.byType(RichText),
              ),
            )
            .toList();
        expect(mentionTexts, hasLength(1));
        final String mentionPlain = mentionTexts.single.text.toPlainText();
        expect(mentionPlain, contains('回复 冰美式: '));
        expect(mentionPlain, contains('你好'));
        expect(mentionPlain, contains('@alice'));
        expect(mentionPlain, contains('测试'));
        expect(tester.takeException(), isNull);
        await tearDownMarkdownTimers(tester);
      },
    );

    testWidgets(
      'keeps UserWornBadge on 34px root avatars while omitting it on 22px child avatars',
      (WidgetTester tester) async {
        final Map<String, dynamic> badge = <String, dynamic>{
          'code': 'contributor',
          'type': 'honor',
          'grantMode': 'manual',
          'name': '贡献者',
          'description': '社区贡献者',
          'iconType': 'asset',
          'iconKey': '',
          'iconUrl': '/test-badge.png',
          'color': 'emerald',
          'level': 'gold',
          'isEnabled': true,
          'isWearable': true,
          'sortOrder': 1,
          'source': 'manual',
          'reason': '',
          'grantedAt': '2026-11-30T10:00:00Z',
        };
        final Map<String, dynamic> rootPost = _postJson(
          id: 1002,
          postNo: 2,
          content: '带徽章的一级评论',
          authorId: 2,
          username: 'rooter',
        );
        (rootPost['author'] as Map<String, dynamic>)['wornBadge'] = badge;
        final Map<String, dynamic> childPost = _postJson(
          id: 1003,
          postNo: 3,
          content: '带徽章的二级回复',
          authorId: 3,
          username: 'childer',
          replyToPostId: 1002,
        );
        (childPost['author'] as Map<String, dynamic>)['wornBadge'] = badge;

        await pumpTopicPage(
          tester,
          payload: _topicPayloadJson(
            posts: <Map<String, dynamic>>[
              _postJson(id: 1001, postNo: 1, content: '主帖', authorId: 1, username: 'alice'),
              rootPost,
              childPost,
            ],
          ),
          size: const Size(390, 900),
        );

        expect(
          find.descendant(
            of: find.byType(TreeRootCommentTile),
            matching: find.byType(UserWornBadge),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(TreeChildCommentTile),
            matching: find.byType(UserWornBadge),
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
        await tearDownMarkdownTimers(tester);
      },
    );

    testWidgets(
      'compact PostActions hides zero like count, toggles like, and exposes bookmark in overflow menu',
      (WidgetTester tester) async {
        final GfApiClient client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemoryTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final _TreeFakePostRepository postRepo = _TreeFakePostRepository(client);
        final Map<String, dynamic> payload = _topicPayloadJson(
          posts: <Map<String, dynamic>>[
            _postJson(id: 1001, postNo: 1, content: '主帖', authorId: 1, username: 'alice'),
            _postJson(id: 1002, postNo: 2, content: '零赞根评论', authorId: 2, username: 'bob', likeCount: 0, isLiked: false, isBookmarked: false),
          ],
        );

        await pumpTopicPage(
          tester,
          payload: payload,
          postRepo: postRepo,
          size: const Size(390, 900),
        );

        final Finder actions = find.byType(PostActions).first;
        final AppLocalizations l10n = AppLocalizations.of(
          tester.element(actions),
        );
        // Zero like count is omitted in compact Tree View footer.
        expect(find.descendant(of: actions, matching: find.text('0')), findsNothing);
        // Tap Like -> sends likePost and displays count 1.
        await tester.tap(
          find.descendant(of: actions, matching: find.byTooltip(l10n.topicLike)),
        );
        await tester.pumpAndSettle();
        expect(postRepo.lastLikedPostId, 1002);
        expect(find.descendant(of: actions, matching: find.text('1')), findsOneWidget);

        // Open compact `⋯` menu -> contains Bookmark item and triggers bookmarkPost.
        await tester.tap(
          find.descendant(
            of: actions,
            matching: find.byTooltip(l10n.profileMore),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(l10n.topicBookmark), findsOneWidget);
        await tester.tap(find.text(l10n.topicBookmark));
        await tester.pumpAndSettle();
        expect(postRepo.lastBookmarkedPostId, 1002);
        expect(tester.takeException(), isNull);
        await tearDownMarkdownTimers(tester);
      },
    );

    for (final (Brightness brightness, double width, double scale) in const [
      (Brightness.light, 390.0, 1.0),
      (Brightness.dark, 390.0, 1.0),
      (Brightness.light, 320.0, 1.0),
      (Brightness.dark, 320.0, 2.0),
    ]) {
      testWidgets(
        'renders Tree View cleanly without overflow (${brightness.name}, ${width}px, ${scale}x)',
        (WidgetTester tester) async {
          final Map<String, dynamic> payload = _topicPayloadJson(
            posts: <Map<String, dynamic>>[
              _postJson(id: 1001, postNo: 1, content: '主帖内容', authorId: 1, username: 'alice', nickname: 'Alice'),
              _postJson(id: 1002, postNo: 2, content: '一级长评论内容测试窄屏与大字号换行表现', authorId: 2, username: 'momo', nickname: '超长昵称测试同学MOMO', likeCount: 415, isLiked: true),
              _postJson(id: 1003, postNo: 3, content: '直接回复一级评论的内容', authorId: 3, username: 'cat', nickname: '霹雳小猫咪', replyToPostId: 1002, likeCount: 302),
              _postJson(id: 1004, postNo: 4, content: '子回复嵌套内容测试', authorId: 4, username: 'aug16', nickname: 'aug16', replyToPostId: 1003, likeCount: 5),
              _postJson(id: 1005, postNo: 5, content: '隐藏的第三条子回复', authorId: 5, username: 'kris', nickname: 'Kris', replyToPostId: 1003),
            ],
          );

          await pumpTopicPage(
            tester,
            payload: payload,
            size: Size(width, 2400),
            textScale: scale,
            brightness: brightness,
          );

          expect(find.byKey(const Key('comment-view-mode-tree')), findsNothing);
          expect(find.byKey(const Key('comment-view-mode-flat')), findsNothing);
          expect(
            find.byKey(const Key('topic-comment-sort-capsule')),
            findsOneWidget,
          );
          await tester.scrollUntilVisible(
            find.byKey(const Key('thread-expand-1002')),
            200,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('thread-expand-1002')), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tearDownMarkdownTimers(tester);
        },
      );
    }

    testWidgets(
      'compact tree controls and sort capsule retain >= 44x44 non-overlapping touch targets',
      (WidgetTester tester) async {
        final Map<String, dynamic> payload = _topicPayloadJson(
          posts: <Map<String, dynamic>>[
            _postJson(
              id: 1001,
              postNo: 1,
              content: '主帖内容',
              authorId: 1,
              username: 'alice',
            ),
            _postJson(
              id: 1002,
              postNo: 2,
              content: '一级评论',
              authorId: 2,
              username: 'bob',
              likeCount: 3,
            ),
            _postJson(
              id: 1003,
              postNo: 3,
              content: '第一条子回复',
              authorId: 3,
              username: 'carol',
              replyToPostId: 1002,
            ),
            _postJson(
              id: 1004,
              postNo: 4,
              content: '第二条子回复',
              authorId: 4,
              username: 'dave',
              replyToPostId: 1002,
            ),
            _postJson(
              id: 1005,
              postNo: 5,
              content: '第三条被折叠子回复',
              authorId: 5,
              username: 'erin',
              replyToPostId: 1002,
            ),
          ],
        );

        await pumpTopicPage(
          tester,
          payload: payload,
          size: const Size(390, 1200),
        );

        final AppLocalizations l10n = AppLocalizations.of(
          tester.element(find.byType(TopicPage)),
        );

        // 1. Sort capsule segments each retain >= 44x44 non-overlapping hit regions.
        final Finder capsule = find.byKey(const Key('topic-comment-sort-capsule'));
        final List<Rect> sortRects = <Rect>[];
        for (final String label in <String>[
          l10n.commentSortAsc,
          l10n.commentSortDesc,
          l10n.commentSortOnlyOp,
        ]) {
          final Finder inkWell = find.ancestor(
            of: find.descendant(of: capsule, matching: find.text(label)),
            matching: find.byType(InkWell),
          );
          final Rect rect = tester.getRect(inkWell.first);
          expect(rect.width, greaterThanOrEqualTo(44));
          expect(rect.height, greaterThanOrEqualTo(44));
          sortRects.add(rect);
        }
        for (int i = 0; i < sortRects.length; i++) {
          for (int j = i + 1; j < sortRects.length; j++) {
            expect(sortRects[i].overlaps(sortRects[j]), isFalse);
          }
        }

        // 2. Compact PostActions on both root and child tiles retain >= 44x44
        //    non-overlapping hit regions for Reply, Like, and More controls.
        final Finder allActions = find.byType(PostActions);
        expect(allActions, findsAtLeastNWidgets(2));
        for (int idx = 0; idx < 2; idx++) {
          final Finder actions = allActions.at(idx);
          final Rect replyRect = tester.getRect(
            find.descendant(
              of: actions,
              matching: find.byTooltip(l10n.topicReply),
            ),
          );
          final Rect likeRect = tester.getRect(
            find.descendant(
              of: actions,
              matching: find.byTooltip(l10n.topicLike),
            ),
          );
          final Rect moreRect = tester.getRect(
            find.descendant(
              of: actions,
              matching: find.byTooltip(l10n.profileMore),
            ),
          );
          for (final Rect r in <Rect>[replyRect, likeRect, moreRect]) {
            expect(r.width, greaterThanOrEqualTo(44));
            expect(r.height, greaterThanOrEqualTo(44));
          }
          expect(replyRect.overlaps(likeRect), isFalse);
          expect(replyRect.overlaps(moreRect), isFalse);
          expect(likeRect.overlaps(moreRect), isFalse);
        }

        // 3. Thread expand/collapse toggle retains >= 44x44 hit region.
        final Finder expandToggle = find.byKey(const Key('thread-expand-1002'));
        await tester.ensureVisible(expandToggle);
        await tester.pumpAndSettle();
        final Rect toggleRect = tester.getRect(expandToggle);
        expect(toggleRect.width, greaterThanOrEqualTo(44));
        expect(toggleRect.height, greaterThanOrEqualTo(44));

        expect(tester.takeException(), isNull);
        await tearDownMarkdownTimers(tester);
      },
    );
  });
}
