import 'fixtures/sticker_fixtures.dart';
import 'package:forum_app/src/widgets/stickers/sticker_picker.dart';
import 'package:forum_app/src/widgets/stickers/sticker_image.dart';
import 'package:forum_app/src/widgets/stickers/sticker_library_state.dart';
import 'package:image/image.dart' as img;
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ui_kit/ui_kit.dart';

import 'package:core/core.dart';
import 'package:auth/auth.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/local/writing_store.dart';
import 'package:forum_app/src/messages/message_content.dart';
import 'package:forum_app/src/messages/chat_drafts.dart';
import 'package:forum_app/src/offline/drift_cache.dart';
import 'package:forum_app/src/pages/auth/login_page.dart';
import 'package:forum_app/src/pages/drafts/drafts_page.dart';
import 'package:forum_app/src/pages/home/home_page.dart';
import 'package:forum_app/src/pages/messages/messages_page.dart';
import 'package:forum_app/src/pages/notifications/notifications_page.dart';
import 'package:forum_app/src/pages/profile/profile_page.dart';
import 'package:forum_app/src/pages/search/search_page.dart';
import 'package:forum_app/src/pages/settings/settings_page.dart';
import 'package:forum_app/src/pages/topic/comment_tree.dart';
import 'package:forum_app/src/pages/topic/topic_page.dart';
import 'package:forum_app/src/pages/topic/topic_actions.dart';
import 'package:forum_app/src/pages/topic/mention_panel.dart';
import 'package:forum_app/src/pages/topic/mention_search.dart';
import 'package:forum_app/src/pages/topic/mention_session.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/reading_preferences.dart';
import 'package:forum_app/src/router.dart';
import 'package:forum_app/src/realtime/realtime_updates.dart';
import 'package:forum_app/src/navigation/tab_scroll_registry.dart';
import 'package:forum_app/src/widgets/topic_list.dart';
import 'package:forum_app/src/widgets/status_views.dart';
import 'package:forum_app/src/widgets/skeletons.dart';

import 'fixtures/page_fixtures.dart';

/// 内存 TokenStorage(与 pages_smoke_test 同款)。
class _EmptyWikiSearch extends WikiRepository {
  _EmptyWikiSearch(super.client);
  @override
  Future<WikiSearchResult> search(
    String query, {
    int? limit,
    CancelToken? cancelToken,
  }) async => WikiSearchResult(
    query: query,
    items: const [],
    total: 0,
    searchUnavailable: false,
  );
}

class _RootScrollController extends GfScrollToTopController {
  int calls = 0;
  @override
  Future<void> scrollToTop() async {
    calls++;
  }
}

class MemTokenStorage implements TokenStorage {
  MemTokenStorage([this._token]);
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}

/// write() 抛异常的真实 TokenStorage(安全存储提交失败断言)。
class ThrowingWriteTokenStorage implements TokenStorage {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String token) async =>
      throw StateError('secure storage unavailable');

  @override
  Future<void> clear() async {}
}

/// 构造携带指定 UserId 的伪 JWT(header.payload.sig,payload 为 base64url JSON)。
String _jwtForUser(int userId) {
  String b64url(String json) =>
      base64UrlEncode(utf8.encode(json)).replaceAll('=', '');
  return '${b64url('{"alg":"none"}')}.${b64url('{"UserId":$userId}')}.sig';
}

/// no-op 离线缓存。
class NoopCache implements OfflineTopicCache, OfflineChatCache {
  @override
  Future<void> put(int topicId, Map<String, dynamic> payload) async {}

  @override
  Future<PagePayload?> get(int topicId) async => null;

  @override
  Future<void> putConversations(List<ChatItemPayload> conversations) async {}

  @override
  Future<List<ChatItemPayload>> getConversations() async => const [];

  @override
  Future<void> putMessages(
    int convId,
    List<ChatMessagePayload> messages,
  ) async {}

  @override
  Future<List<ChatMessagePayload>> getMessages(int convId) async => const [];

  @override
  Future<void> clear() async {}

  @override
  Future<void> close() async {}
}

class RecordingChatCache extends NoopCache {
  int putMessageCalls = 0;
  final List<List<int>> storedMessageIds = <List<int>>[];

  @override
  Future<void> putMessages(
    int convId,
    List<ChatMessagePayload> messages,
  ) async {
    putMessageCalls++;
    storedMessageIds.add(
      messages.map((ChatMessagePayload message) => message.id).toList(),
    );
  }
}

class SeededMessageCache extends NoopCache {
  @override
  Future<List<ChatMessagePayload>> getMessages(int convId) async => [
    makeChatMessage(9).copyWith(content: '离线缓存消息'),
  ];
}

/// 记录 clear 调用次数的离线缓存(登出/登录清缓存断言)。
class RecordingCache implements OfflineTopicCache, OfflineChatCache {
  int clears = 0;

  @override
  Future<void> put(int topicId, Map<String, dynamic> payload) async {}

  @override
  Future<PagePayload?> get(int topicId) async => null;

  @override
  Future<void> putConversations(List<ChatItemPayload> conversations) async {}

  @override
  Future<List<ChatItemPayload>> getConversations() async => const [];

  @override
  Future<void> putMessages(
    int convId,
    List<ChatMessagePayload> messages,
  ) async {}

  @override
  Future<List<ChatMessagePayload>> getMessages(int convId) async => const [];

  @override
  Future<void> clear() async {
    clears++;
  }

  @override
  Future<void> close() async {}
}

/// clear() 抛错的离线缓存替身(登录门禁失败路径)。
class ThrowingCache implements OfflineTopicCache, OfflineChatCache {
  @override
  Future<void> put(int topicId, Map<String, dynamic> payload) async {}

  @override
  Future<PagePayload?> get(int topicId) async => null;

  @override
  Future<void> putConversations(List<ChatItemPayload> conversations) async {}

  @override
  Future<List<ChatItemPayload>> getConversations() async => const [];

  @override
  Future<void> putMessages(
    int convId,
    List<ChatMessagePayload> messages,
  ) async {}

  @override
  Future<List<ChatMessagePayload>> getMessages(int convId) async => const [];

  @override
  Future<void> clear() async => throw StateError('sqlite locked');

  @override
  Future<void> close() async {}
}

/// clear() 等待测试放行的缓存,用于证明真实 token 只能在清库完成后提交。
class GatedClearCache extends NoopCache {
  final clearStarted = Completer<void>();
  final allowClear = Completer<void>();

  @override
  Future<void> clear() async {
    if (!clearStarted.isCompleted) clearStarted.complete();
    await allowClear.future;
  }
}

/// fetch 总是失败(无令牌离线回退门槛断言)。
class FailingPageRepository extends PageRepository {
  FailingPageRepository(super.client);

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async =>
      throw StateError('network down');
}

/// getConversations 返回预置数据的会话缓存(无令牌回退门槛断言)。
class SeededConversationCache extends NoopCache {
  SeededConversationCache(this.conversations);

  final List<ChatItemPayload> conversations;

  @override
  Future<List<ChatItemPayload>> getConversations() async => conversations;
}

/// 记录 putConversations 调用次数的会话缓存(在途写回断言)。
class RecordingConversationCache extends NoopCache {
  int putConversationCalls = 0;

  @override
  Future<void> putConversations(List<ChatItemPayload> conversations) async {
    putConversationCalls++;
  }
}

/// 登录即写入令牌并进入 authenticated 的 AuthController 替身(不触网)。
class InstantLoginController extends AuthController {
  // ignore: use_super_parameters — authRepository 依赖 apiClient,无法用 super 参数。
  InstantLoginController({
    required GfApiClient apiClient,
    required TokenStorage tokenStorage,
  }) : _storage = tokenStorage,
       super(
         authRepository: AuthRepository(apiClient),
         apiClient: apiClient,
         tokenStorage: tokenStorage,
       );

  final TokenStorage _storage;

  @override
  Future<void> login({
    required String username,
    required String password,
    String? captchaId,
    String? captchaCode,
  }) async {
    await _storage.write('session-token');
    await init();
  }
}

/// 登录时写入携带指定 UserId 伪 JWT 的 AuthController 替身(不触网)。
class TokenWritingLoginController extends AuthController {
  // ignore: use_super_parameters — authRepository 依赖 apiClient,无法用 super 参数。
  TokenWritingLoginController({
    required GfApiClient apiClient,
    required TokenStorage tokenStorage,
    required this.userId,
  }) : _storage = tokenStorage,
       super(
         authRepository: AuthRepository(apiClient),
         apiClient: apiClient,
         tokenStorage: tokenStorage,
       );

  final TokenStorage _storage;
  final int userId;

  @override
  Future<void> login({
    required String username,
    required String password,
    String? captchaId,
    String? captchaCode,
  }) async {
    await _storage.write(_jwtForUser(userId));
    await init();
  }
}

class RetryChatRepository extends RecordingChatRepository {
  RetryChatRepository(super.client);
  bool fail = true;
  @override
  Future<int> sendMessage({
    required int peerId,
    required String content,
    int msgType = 1,
    String? clientMessageId,
    int? replyToMessageId,
  }) async {
    sent.add((peerId, content));
    if (fail) throw const NetworkException(fallbackMessage: 'offline');
    return 9;
  }
}

class FailingChatDraftCleanup extends ChatDraftStore {
  @override
  Future<void> clearAccount(String scope) async =>
      throw PlatformException(code: 'locked');
}

class RecordingWritingCleanup extends WritingStore {
  final scopes = <String>[];
  @override
  Future<void> clearAccount(String scope) async {
    scopes.add(scope);
    await super.clearAccount(scope);
  }
}

/// Simulates the generation fence rejecting a stale write: [forget] advances
/// the cache epoch (as an account switch does) before throwing.
class _FailingForgetStore extends WritingStore {
  _FailingForgetStore(this.onForget);
  final void Function() onForget;
  @override
  Future<void> forget(String scope, String query) async {
    onForget();
    throw StateError('Local work operation invalidated');
  }
}

class DelayedChatRepository extends RecordingChatRepository {
  DelayedChatRepository(super.client);
  final acknowledgement = Completer<int>();
  @override
  Future<int> sendMessage({
    required int peerId,
    required String content,
    int msgType = 1,
    String? clientMessageId,
    int? replyToMessageId,
  }) {
    sent.add((peerId, content));
    return acknowledgement.future;
  }
}

class EmptyStickerRepository extends StickerRepository {
  EmptyStickerRepository(super.client);
  @override
  Future<List<StickerItemPayload>> list() async => [];
}

class InitialHistoryChatRepository extends RecordingChatRepository {
  InitialHistoryChatRepository(super.client);
  Completer<ChatMessagesResponse> initial = Completer();
  CancelToken? initialCancel;

  @override
  Future<ChatMessagesResponse> getMessages({
    required int convId,
    int beforeId = 0,
    int afterId = 0,
    int aroundId = 0,
    int limit = 30,
    Object? cancelToken,
  }) {
    if (afterId == 0) {
      initialCancel = cancelToken as CancelToken?;
      return initial.future;
    }
    return super.getMessages(convId: convId, afterId: afterId);
  }
}

class RecordingChatRepository extends ChatRepository {
  RecordingChatRepository(super.client);

  final List<(int, String)> sent = <(int, String)>[];

  @override
  Future<int> sendMessage({
    required int peerId,
    required String content,
    int msgType = 1,
    String? clientMessageId,
    int? replyToMessageId,
  }) async {
    sent.add((peerId, content));
    return 9;
  }

  @override
  Future<ChatMessagesResponse> getMessages({
    required int convId,
    int beforeId = 0,
    int afterId = 0,
    int aroundId = 0,
    int limit = 30,
    Object? cancelToken,
  }) async {
    return const ChatMessagesResponse(
      list: <ChatMessagePayload>[],
      hasMoreBefore: false,
      hasMoreAfter: false,
      nextBeforeId: 0,
      latestId: 0,
    );
  }

  @override
  Future<bool> markRead({required int convId}) async => true;

  @override
  Future<ChatVisibleReadResult> markVisible({
    required int convId,
    required List<int> messageIds,
  }) async => ChatVisibleReadResult(
    convId: convId,
    acknowledgedMessageIds: messageIds,
    unreadCount: 0,
  );
}

ChatMessagePayload makeChatMessage(int id) {
  return ChatMessagePayload(
    id: id,
    senderId: 2,
    content: '消息 $id',
    msgType: 1,
    isRead: 0,
    createdAt: '2026-08-07T10:${(id % 60).toString().padLeft(2, '0')}:00+08:00',
    isSelf: false,
  );
}

class PollingChatRepository extends ChatRepository {
  PollingChatRepository(
    super.client, {
    required this.messages,
    this.hasMoreBefore = false,
    this.failOlder = false,
  });

  final List<ChatMessagePayload> messages;
  final bool hasMoreBefore;
  final bool failOlder;
  int afterCalls = 0;
  int beforeCalls = 0;
  int markReadCalls = 0;
  final visibleReadBatches = <List<int>>[];

  @override
  Future<ChatMessagesResponse> getMessages({
    required int convId,
    int beforeId = 0,
    int afterId = 0,
    int aroundId = 0,
    int limit = 30,
    Object? cancelToken,
  }) async {
    if (beforeId > 0) {
      beforeCalls++;
      if (failOlder) throw StateError('older messages unavailable');
      return const ChatMessagesResponse(
        list: <ChatMessagePayload>[],
        hasMoreBefore: false,
        hasMoreAfter: false,
        nextBeforeId: 0,
        latestId: 0,
      );
    }
    afterCalls++;
    return ChatMessagesResponse(
      list: messages,
      hasMoreBefore: hasMoreBefore,
      hasMoreAfter: false,
      nextBeforeId: hasMoreBefore ? messages.first.id : 0,
      latestId: messages.isEmpty ? 0 : messages.last.id,
    );
  }

  @override
  Future<bool> markRead({required int convId}) async {
    markReadCalls++;
    return true;
  }

  @override
  Future<ChatVisibleReadResult> markVisible({
    required int convId,
    required List<int> messageIds,
  }) async {
    visibleReadBatches.add(List.of(messageIds));
    return ChatVisibleReadResult(
      convId: convId,
      acknowledgedMessageIds: messageIds,
      unreadCount: 0,
    );
  }
}

class IncomingChatRepository extends RecordingChatRepository {
  IncomingChatRepository(super.client);

  final List<int> fetchedConvIds = <int>[];

  @override
  Future<ChatMessagesResponse> getMessages({
    required int convId,
    int beforeId = 0,
    int afterId = 0,
    int aroundId = 0,
    int limit = 30,
    Object? cancelToken,
  }) async {
    fetchedConvIds.add(convId);
    return const ChatMessagesResponse(
      list: <ChatMessagePayload>[
        ChatMessagePayload(
          id: 41,
          senderId: 2,
          content: '刚刚发来的消息',
          msgType: 1,
          isRead: 0,
          createdAt: '2026-08-10T12:00:00+08:00',
          isSelf: false,
        ),
      ],
      hasMoreBefore: false,
      hasMoreAfter: false,
      nextBeforeId: 0,
      latestId: 41,
    );
  }
}

/// 记录 fetch 调用次数的 PageRepository。
class CountingPageRepository extends PageRepository {
  CountingPageRepository(super.client);

  int fetchCalls = 0;

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    fetchCalls++;
    if (path == '/' || path.startsWith('/?sort=')) {
      return parsePayload(homePayloadJson());
    }
    if (path == '/settings') {
      return parsePayload(settingsPayloadJson());
    }
    if (path == '/messages') {
      return parsePayload(messagesPayloadJson());
    }
    if (path == '/u/1' || path.startsWith('/u/1/')) {
      return parsePayload(userProfilePayloadJson());
    }
    if (path == '/u/2' || path.startsWith('/u/2/')) {
      return parsePayload(peerProfilePayloadJson());
    }
    if (path.startsWith('/p/post/')) {
      return parsePayload(topicDetailPayloadJson());
    }
    throw UnimplementedError('unexpected page path: $path');
  }
}

class FailingRefreshPageRepository extends CountingPageRepository {
  FailingRefreshPageRepository(super.client);
  bool fail = false;
  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) {
    if (fail) throw const NetworkException(fallbackMessage: 'offline');
    return super.fetch(path);
  }
}

class FailingSearchRepository extends PagingTopicRepository {
  FailingSearchRepository(super.client);
  bool fail = false;
  bool failMore = false;
  @override
  Future<SearchPageProps> search({
    required String query,
    String scope = '',
    int page = 1,
    Object? cancelToken,
  }) {
    if (fail || (failMore && page > 1)) {
      throw const NetworkException(fallbackMessage: 'offline');
    }
    return super.search(query: query, scope: scope, page: page);
  }
}

class EditableProfileRepository extends CountingPageRepository {
  EditableProfileRepository(super.client);
  String nickname = 'Alice';
  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    final page = await super.fetch(path);
    if (!path.startsWith('/u/1')) return page;
    final json = jsonDecode(jsonEncode(page)) as Map<String, dynamic>;
    (json['props'] as Map<String, dynamic>)['user']['nickname'] = nickname;
    return PagePayload.fromJson(json);
  }
}

class CountingMessagesPageRepository extends PageRepository {
  CountingMessagesPageRepository(super.client);

  int fetchCalls = 0;

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    if (path != '/messages') {
      throw UnimplementedError('unexpected page path: $path');
    }
    fetchCalls++;
    return parsePayload(messagesPayloadJson());
  }
}

class DelayedMessagesPageRepository extends PageRepository {
  DelayedMessagesPageRepository(super.client);

  final requests = <Completer<PagePayload>>[];

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) {
    if (path != '/messages') throw StateError('unexpected path: $path');
    final request = Completer<PagePayload>();
    requests.add(request);
    return request.future;
  }
}

/// 首次 /messages 成功,之后失败(模拟 B 登录后刷新失败)。
class FailAfterFirstMessagesRepository extends CountingPageRepository {
  FailAfterFirstMessagesRepository(super.client);

  int messagesCalls = 0;

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    if (path == '/messages') {
      messagesCalls++;
      if (messagesCalls > 1) throw StateError('network down');
      return parsePayload(messagesPayloadJson());
    }
    return super.fetch(path);
  }
}

/// Returns richer, long-form fixtures for the redesigned content pages.
class RedesignPageRepository extends PageRepository {
  RedesignPageRepository(
    super.client, {
    this.profilePayload,
    this.topicPayload,
  });

  final Map<String, dynamic>? profilePayload;
  final Map<String, dynamic>? topicPayload;
  final paths = <String>[];

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    paths.add(path);
    if (path.startsWith('/p/post/')) {
      return parsePayload(topicPayload ?? redesignedTopicPayloadJson());
    }
    if (path.startsWith('/u/')) {
      return parsePayload(profilePayload ?? redesignedProfilePayloadJson());
    }
    if (path == '/' || path.startsWith('/?sort=')) {
      return parsePayload(homePayloadJson());
    }
    throw UnimplementedError('unexpected page path: $path');
  }
}

class _ShortProfileStreams extends RedesignPageRepository {
  _ShortProfileStreams(super.client);
  bool fail = false;
  Future<void>? pending;
  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    await pending;
    if (fail) throw StateError('stream unavailable');
    final payload = redesignedProfilePayloadJson();
    final props = payload['props'] as Map<String, dynamic>;
    if (path.endsWith('/likes')) {
      props['likes'] = [];
      props['topics'] = [];
      props['activities'] = [];
    } else {
      final home = homePayloadJson()['props'] as Map<String, dynamic>;
      final baseTopic = (home['topics'] as List).first as Map<String, dynamic>;
      props['topics'] = List.generate(
        30,
        (i) => {...baseTopic, 'id': i + 1, 'title': '短流话题-$i'},
      );
      final activities = props['activities'] as List;
      props['activities'] = List.generate(
        30,
        (i) => {...(activities.first as Map<String, dynamic>), 'id': i + 1},
      );
    }
    return parsePayload(payload);
  }
}

class RecordingFollowTopicRepository extends TopicRepository {
  RecordingFollowTopicRepository(super.client);
  Completer<bool>? pending;

  final List<int> userIds = <int>[];
  final List<bool> currentStates = <bool>[];

  @override
  Future<({bool isFollowing, bool isMutualFollowing})> followUser({
    required int userId,
    required bool isFollowing,
  }) async {
    userIds.add(userId);
    currentStates.add(isFollowing);
    if (pending != null) await pending!.future;
    // 入参是操作前状态：假仓库执行后翻转，与服务端返回的 applied 状态一致。
    return (isFollowing: !isFollowing, isMutualFollowing: false);
  }
}

class PagedTopicPageRepository extends PageRepository {
  PagedTopicPageRepository(super.client);

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    if (path.startsWith('/p/post/')) {
      return parsePayload(pagedTopicPayloadJson());
    }
    throw UnimplementedError('unexpected page path: $path');
  }
}

class JumpingTopicPageRepository extends CountingPageRepository {
  JumpingTopicPageRepository(super.client);
  final paths = <String>[];
  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    paths.add(path);
    if (path.endsWith('/2')) return parsePayload(anchoredTopicPayloadJson());
    return super.fetch(path);
  }
}

class AnchoredTopicPageRepository extends PageRepository {
  AnchoredTopicPageRepository(super.client);

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    if (path.startsWith('/p/post/')) {
      return parsePayload(anchoredTopicPayloadJson());
    }
    throw UnimplementedError('unexpected page path: $path');
  }
}

/// Holds page loading open until a test explicitly resolves it.
class DelayedPageRepository extends PageRepository {
  DelayedPageRepository(super.client);

  final Completer<PagePayload> response = Completer<PagePayload>();

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) =>
      response.future;

  void complete(Map<String, dynamic> payload) {
    if (!response.isCompleted) response.complete(parsePayload(payload));
  }
}

Map<String, dynamic> redesignedTopicPayloadJson() {
  final Map<String, dynamic> json = topicDetailPayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  final Map<String, dynamic> stream =
      props['postStream'] as Map<String, dynamic>;
  final List<dynamic> sourcePosts = stream['posts'] as List<dynamic>;
  final List<Map<String, dynamic>> posts = <Map<String, dynamic>>[
    Map<String, dynamic>.from(sourcePosts.first as Map<dynamic, dynamic>),
    for (int floor = 2; floor <= 14; floor++)
      <String, dynamic>{
        'id': 9000 + floor,
        'topicId': 100,
        'postNo': floor,
        'content': '第 $floor 楼回复：简洁而有力的移动端内容层级。',
        'renderedContent': '',
        'processStatus': 0,
        'isHidden': false,
        'canModerate': false,
        'author': <String, dynamic>{
          'id': floor,
          'username': 'user$floor',
          'nickname': '用户 $floor',
          'avatarUrl': '',
        },
        'createdAt':
            '2025-01-15T09:${floor.toString().padLeft(2, '0')}:00+08:00',
        'isOwnPost': false,
        'likeCount': floor,
        'isLiked': false,
        'isBookmarked': false,
      },
  ];
  stream
    ..['posts'] = posts
    ..['total'] = posts.length
    ..['maxPostNo'] = posts.length
    ..['hasAfter'] = false;
  final Map<String, dynamic> topic = props['topic'] as Map<String, dynamic>;
  topic
    ..['replyCount'] = posts.length - 1
    ..['maxPostNo'] = posts.length;
  return json;
}

Map<String, dynamic> redesignedProfilePayloadJson() {
  final Map<String, dynamic> json = userProfilePayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  props['topics'] = <Object>[
    <String, dynamic>{
      'id': 101,
      'title': 'Alice 的移动端设计主题',
      'description': '对齐 Web 设计语言，同时保留移动端的信息效率。',
      'url': '/p/post/101',
      'author': <String, dynamic>{
        'id': 1,
        'username': 'alice',
        'avatarUrl': '',
      },
      'participants': <Object>[],
      'categories': <Object>[],
      'replyCount': 8,
      'viewCount': 128,
      'pinWeight': 0,
      'processStatus': 0,
      'activityText': '2025-01-15T09:30:00+08:00',
      'lastUpdateTime': '2025-01-15T09:30:00+08:00',
    },
  ];
  props['following'] = <Object>[
    <String, dynamic>{
      'id': 2,
      'username': 'bob',
      'nickname': 'Bob',
      'avatarUrl': '',
      'bio': '建筑与设计',
      'url': '/u/2',
    },
  ];
  return json;
}

Map<String, dynamic> followableProfilePayloadJson() {
  final Map<String, dynamic> json = redesignedProfilePayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  final Map<String, dynamic> user = props['user'] as Map<String, dynamic>;
  user
    ..['userId'] = 2
    ..['isSelf'] = false
    ..['isFollowing'] = false;
  props
    ..['isOwnProfile'] = false
    ..['canFollow'] = true
    ..['canMessage'] = false
    ..['settingsUrl'] = '';
  return json;
}

Map<String, dynamic> mutualFollowProfilePayloadJson() {
  final Map<String, dynamic> json = followableProfilePayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  final Map<String, dynamic> user = props['user'] as Map<String, dynamic>;
  user
    ..['isFollowing'] = true
    ..['isMutualFollowing'] = true;
  return json;
}

PostPayload makePostPayload(int id, int postNo, String content) {
  return PostPayload(
    id: id,
    topicId: 100,
    postNo: postNo,
    content: content,
    renderedContent: '',
    processStatus: 0,
    isHidden: false,
    canModerate: false,
    author: UserBriefPayload(
      id: postNo,
      username: 'user$postNo',
      avatarUrl: '',
    ),
    createdAt: '2025-01-15T09:${postNo.toString().padLeft(2, '0')}:00+08:00',
    isOwnPost: false,
    revisionCount: 1,
    likeCount: postNo,
    isLiked: false,
    isBookmarked: false,
  );
}

Map<String, dynamic> makePostJson(int id, int postNo, String content) {
  final PostPayload post = makePostPayload(id, postNo, content);
  return <String, dynamic>{...post.toJson(), 'author': post.author.toJson()};
}

Map<String, dynamic> pagedTopicPayloadJson() {
  final Map<String, dynamic> json = topicDetailPayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  final Map<String, dynamic> stream =
      props['postStream'] as Map<String, dynamic>;
  final List<dynamic> initialPosts = stream['posts'] as List<dynamic>;
  stream
    ..['posts'] = <Object>[
      Map<String, dynamic>.from(initialPosts.first as Map<dynamic, dynamic>),
      makePostJson(9002, 2, '二楼内容'),
    ]
    ..['afterPostNo'] = 2
    ..['hasAfter'] = true
    ..['total'] = 5
    ..['maxPostNo'] = 5;
  final Map<String, dynamic> topic = props['topic'] as Map<String, dynamic>;
  topic
    ..['replyCount'] = 4
    ..['maxPostNo'] = 5;
  return json;
}

Map<String, dynamic> anchoredTopicPayloadJson() {
  final Map<String, dynamic> json = topicDetailPayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  final Map<String, dynamic> topic = props['topic'] as Map<String, dynamic>;
  final Map<String, dynamic> stream =
      props['postStream'] as Map<String, dynamic>;
  topic['description'] = '服务端提供的主帖摘要';
  stream
    ..['posts'] = <Object>[makePostJson(9002, 2, '锚定窗口中的二楼回复')]
    ..['hasBefore'] = true
    ..['beforePostNo'] = 2
    ..['hasAfter'] = false
    ..['total'] = 3
    ..['maxPostNo'] = 3;
  return json;
}

/// 三楼作者改为话题楼主(alice),供「只看楼主」过滤断言。
Map<String, dynamic> opReplyTopicPayloadJson() {
  final Map<String, dynamic> json = topicDetailPayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  final Map<String, dynamic> stream =
      props['postStream'] as Map<String, dynamic>;
  final List<dynamic> posts = stream['posts'] as List<dynamic>;
  (posts[2] as Map<String, dynamic>)['author'] = <String, dynamic>{
    'id': 1,
    'username': 'alice',
    'avatarUrl': '',
  };
  return json;
}

/// 记录 after 游标并返回楼主的三楼回复(供「只看楼主」自动扫描断言)。
class LongOpScanTopicRepository extends TopicRepository {
  LongOpScanTopicRepository(super.client);
  int calls = 0;
  @override
  Future<PostWindowPayload> getPostWindow({
    required int topicId,
    int? anchorPostId,
    int? anchorPostNo,
    int? beforePostNo,
    int? afterPostNo,
    int? limit,
  }) async {
    calls++;
    final next = (afterPostNo ?? 2) + 1;
    return PostWindowPayload(
      posts: [makePostPayload(9000 + next, next, 'other $next')],
      replyTargets: [],
      afterPostNo: next,
      hasAfter: calls < 12,
      hasBefore: false,
      total: 5000,
      maxPostNo: 5000,
    );
  }
}

class OpScanTopicRepository extends TopicRepository {
  OpScanTopicRepository(super.client);

  final List<int?> cursors = <int?>[];

  @override
  Future<PostWindowPayload> getPostWindow({
    required int topicId,
    int? anchorPostId,
    int? anchorPostNo,
    int? beforePostNo,
    int? afterPostNo,
    int? limit,
  }) async {
    cursors.add(afterPostNo);
    return PostWindowPayload(
      posts: <PostPayload>[
        makePostPayload(9003, 3, '楼主在第三楼的回复').copyWith(
          author: UserBriefPayload(id: 1, username: 'alice', avatarUrl: ''),
        ),
      ],
      replyTargets: const <ReplyTargetPayload>[],
      afterPostNo: 3,
      hasBefore: false,
      hasAfter: false,
      total: 3,
      maxPostNo: 3,
    );
  }
}

/// 深链落在中间窗口:仅含他人三楼,双向各有楼层,楼主回复在更早楼层。
Map<String, dynamic> midWindowTopicPayloadJson() {
  final Map<String, dynamic> json = topicDetailPayloadJson();
  final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
  final Map<String, dynamic> stream =
      props['postStream'] as Map<String, dynamic>;
  stream
    ..['posts'] = <Object>[makePostJson(9003, 3, '中间窗口的三楼')]
    ..['hasBefore'] = true
    ..['beforePostNo'] = 3
    ..['hasAfter'] = true
    ..['afterPostNo'] = 3
    ..['total'] = 5
    ..['maxPostNo'] = 5;
  return json;
}

class MidWindowTopicPageRepository extends PageRepository {
  MidWindowTopicPageRepository(super.client);

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    if (path.startsWith('/p/post/')) {
      return parsePayload(midWindowTopicPayloadJson());
    }
    throw UnimplementedError('unexpected page path: $path');
  }
}

/// 深链场景:向前扫描先耗尽(after 游标),未命中后经 before 游标
/// 反向扫描命中楼主回复。记录两个方向的调用顺序供断言。
class BidirectionalScanTopicRepository extends TopicRepository {
  BidirectionalScanTopicRepository(super.client);

  final List<String> calls = <String>[];

  @override
  Future<PostWindowPayload> getPostWindow({
    required int topicId,
    int? anchorPostId,
    int? anchorPostNo,
    int? beforePostNo,
    int? afterPostNo,
    int? limit,
  }) async {
    if (beforePostNo != null) {
      calls.add('before:$beforePostNo');
      return PostWindowPayload(
        posts: <PostPayload>[
          makePostPayload(9002, 2, '楼主在第二楼的回复').copyWith(
            author: UserBriefPayload(id: 1, username: 'alice', avatarUrl: ''),
          ),
        ],
        replyTargets: const <ReplyTargetPayload>[],
        hasBefore: false,
        hasAfter: false,
        total: 5,
        maxPostNo: 5,
      );
    }
    calls.add('after:$afterPostNo');
    return PostWindowPayload(
      posts: <PostPayload>[makePostPayload(9004, 4, '别人的四楼')],
      replyTargets: const <ReplyTargetPayload>[],
      hasBefore: false,
      hasAfter: false,
      total: 5,
      maxPostNo: 5,
    );
  }
}

/// 记录 search 调用 page 的 TopicRepository。

class ActivatingConversationPageRepository extends CountingPageRepository {
  ActivatingConversationPageRepository(super.client);

  int messagesFetches = 0;

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    if (path != '/messages') return super.fetch(path);

    fetchCalls++;
    messagesFetches++;
    final Map<String, dynamic> payload = messagesPayloadJson();
    final Map<String, dynamic> props = payload['props'] as Map<String, dynamic>;
    final List<dynamic> conversations = props['conversations'] as List<dynamic>;
    if (messagesFetches == 1) {
      conversations.clear();
    } else {
      final Map<String, dynamic> conversation =
          conversations.first as Map<String, dynamic>;
      conversation
        ..['convId'] = 9
        ..['lastMsg'] = '刚刚发来的消息';
    }
    return parsePayload(payload);
  }
}

class ErroringProfilePageRepository extends CountingPageRepository {
  ErroringProfilePageRepository(super.client);

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    if (path.startsWith('/u/')) {
      fetchCalls++;
      throw StateError('profile request failed');
    }
    return super.fetch(path);
  }
}

/// 记录 search 调用 page 的 TopicRepository。
class ControlledSearchRepository extends PagingTopicRepository {
  ControlledSearchRepository(super.client);
  Future<void>? pending;
  @override
  Future<SearchPageProps> search({
    required String query,
    String scope = '',
    int page = 1,
    Object? cancelToken,
  }) async {
    if (page > 1) await pending;
    return super.search(query: query, scope: scope, page: page);
  }
}

class PagingTopicRepository extends TopicRepository {
  PagingTopicRepository(super.client);

  final List<int> searchPages = [];

  @override
  Future<SearchPageProps> search({
    required String query,
    String scope = '',
    int page = 1,
    Object? cancelToken,
  }) async {
    searchPages.add(page);
    if (page <= 1) {
      return SearchPageProps(
        query: query,
        scope: scope,
        topics: [makeTopic(1, '结果-第一页')],
        users: const [],
        categories: const [],
        courses: const [],
        total: 2,
        usersTotal: 0,
        categoriesTotal: 0,
        coursesTotal: 0,
        totalPages: 2,
        pagination: const PaginationPayload(
          page: 1,
          nextPage: 2,
          hasNext: true,
          nextUrl: '/search?page=2',
        ),
      );
    }
    return SearchPageProps(
      query: query,
      scope: scope,
      topics: [makeTopic(2, '结果-第二页')],
      users: const [],
      categories: const [],
      courses: const [],
      total: 2,
      usersTotal: 0,
      categoriesTotal: 0,
      coursesTotal: 0,
      totalPages: 2,
      pagination: const PaginationPayload(
        page: 2,
        nextPage: 0,
        hasNext: false,
        nextUrl: '',
      ),
    );
  }
}

class AggregateSearchRepository extends PagingTopicRepository {
  AggregateSearchRepository(super.client);

  final List<String> scopes = <String>[];

  @override
  Future<SearchPageProps> search({
    required String query,
    String scope = '',
    int page = 1,
    Object? cancelToken,
  }) async {
    scopes.add(scope);
    return SearchPageProps(
      query: query,
      scope: scope,
      topics: <TopicPayload>[makeTopic(1, '聚合帖子结果')],
      users: const <UserSearchPayload>[
        UserSearchPayload(
          id: 2,
          username: 'bob',
          nickname: 'Bob',
          avatarUrl: '',
          bio: '校园开发者',
        ),
      ],
      categories: const <CategorySearchPayload>[
        CategorySearchPayload(
          id: 3,
          name: '开发',
          slug: 'dev',
          icon: '#',
          color: '#2563eb',
          desc: '技术交流',
        ),
      ],
      courses: const <CourseSearchPayload>[],
      total: 1,
      usersTotal: 1,
      categoriesTotal: 1,
      coursesTotal: 0,
      totalPages: 1,
      pagination: const PaginationPayload(
        page: 1,
        nextPage: 0,
        hasNext: false,
        nextUrl: '',
      ),
    );
  }
}

class WindowTopicRepository extends TopicRepository {
  WindowTopicRepository(super.client);

  final List<int?> cursors = <int?>[];
  final List<int?> beforeCursors = <int?>[];

  @override
  Future<PostWindowPayload> getPostWindow({
    required int topicId,
    int? anchorPostId,
    int? anchorPostNo,
    int? beforePostNo,
    int? afterPostNo,
    int? limit,
  }) async {
    if (beforePostNo != null && beforePostNo >= 0x7fffffffffffffff) {
      beforeCursors.add(beforePostNo);
      return PostWindowPayload(
        posts: <PostPayload>[
          makePostPayload(9002, 2, '独立回复'),
          makePostPayload(9003, 3, '嵌套回复'),
        ],
        replyTargets: const <ReplyTargetPayload>[],
        beforePostNo: 2,
        afterPostNo: 3,
        hasBefore: false,
        hasAfter: false,
        total: 5,
        maxPostNo: 5,
      );
    }
    if (beforePostNo != null) {
      beforeCursors.add(beforePostNo);
      return PostWindowPayload(
        posts: [
          makePostPayload(9001, 1, '载入的首帖全文'),
          makePostPayload(9002, 2, '重复的二楼'),
        ],
        replyTargets: const [],
        beforePostNo: 1,
        hasBefore: false,
        hasAfter: true,
        total: 3,
        maxPostNo: 3,
      );
    }
    cursors.add(afterPostNo);
    if (afterPostNo == 2) {
      return PostWindowPayload(
        posts: <PostPayload>[
          makePostPayload(9003, 3, '三楼内容'),
          makePostPayload(9004, 4, '四楼内容'),
        ],
        replyTargets: const <ReplyTargetPayload>[],
        afterPostNo: 4,
        hasBefore: false,
        hasAfter: true,
        total: 5,
        maxPostNo: 5,
      );
    }
    if (afterPostNo == 4) {
      return PostWindowPayload(
        posts: <PostPayload>[
          makePostPayload(9004, 4, '四楼内容'),
          makePostPayload(9005, 5, '五楼内容'),
        ],
        replyTargets: const <ReplyTargetPayload>[],
        afterPostNo: 5,
        hasBefore: false,
        hasAfter: false,
        total: 5,
        maxPostNo: 5,
      );
    }
    throw StateError('unexpected afterPostNo: $afterPostNo');
  }
}

class EmptyWindowTopicRepository extends TopicRepository {
  EmptyWindowTopicRepository(super.client);

  final List<int?> cursors = <int?>[];

  @override
  Future<PostWindowPayload> getPostWindow({
    required int topicId,
    int? anchorPostId,
    int? anchorPostNo,
    int? beforePostNo,
    int? afterPostNo,
    int? limit,
  }) async {
    cursors.add(afterPostNo);
    return PostWindowPayload(
      posts: const <PostPayload>[],
      replyTargets: const <ReplyTargetPayload>[],
      afterPostNo: afterPostNo,
      hasBefore: false,
      hasAfter: true,
      total: 5,
      maxPostNo: 5,
    );
  }
}

class StalledWindowTopicRepository extends TopicRepository {
  StalledWindowTopicRepository(super.client);

  final List<int?> cursors = <int?>[];

  @override
  Future<PostWindowPayload> getPostWindow({
    required int topicId,
    int? anchorPostId,
    int? anchorPostNo,
    int? beforePostNo,
    int? afterPostNo,
    int? limit,
  }) async {
    cursors.add(afterPostNo);
    return PostWindowPayload(
      posts: <PostPayload>[makePostPayload(9003, 3, '停滞游标返回的内容')],
      replyTargets: const <ReplyTargetPayload>[],
      afterPostNo: afterPostNo,
      hasBefore: false,
      hasAfter: true,
      total: 5,
      maxPostNo: 5,
    );
  }
}

class DraftsPageRepository extends PageRepository {
  DraftsPageRepository(super.client, {required this.editUrl});

  final String editUrl;

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    if (path != '/drafts') {
      throw UnimplementedError('unexpected page path: $path');
    }
    return parsePayload(draftsPayloadJson(editUrl: editUrl));
  }
}

/// 记录 filter 的 NotificationRepository。
class FilteringNotificationRepository extends NotificationRepository {
  NotificationPayload? overrideItem;
  FilteringNotificationRepository(super.client);

  final List<String> filters = [];

  @override
  Future<NotificationListResponse> fetchNotifications({
    String filter = 'all',
    String category = 'all',
    int cursor = 0,
    int limit = 20,
    Object? cancelToken,
  }) async {
    filters.add(filter);
    final NotificationPayload n = NotificationPayload(
      id: 1,
      eventType: 'reply',
      isRead: filter == 'all',
      createdAt: '2026-08-07T10:00:00+08:00',
      title: filter == 'all' ? '全部通知' : '未读通知',
      content: '内容',
      actor: const NotificationActorPayload(id: 1, username: 'alice'),
      payload: const NotificationInnerPayload(actorId: 1),
    );
    return NotificationListResponse(
      items: [overrideItem ?? n],
      nextCursor: 0,
      hasNext: false,
      unreadCount: 1,
    );
  }
}

/// 记录 logout 的 AuthRepository。
int nativePushStops = 0;

class LogoutAuthRepository extends AuthRepository {
  LogoutAuthRepository(super.client);

  @override
  Future<ActivationStatus> getActivationStatus({
    CancelToken? cancelToken,
  }) async => const ActivationStatus(
    currentEmail: 'alice@example.test',
    pendingEmail: '',
    targetEmail: '',
    targetKind: 'none',
    state: 'verified',
    remainingToday: 3,
    dailyLimit: 3,
    retryAfterSeconds: 0,
  );

  int logoutCalls = 0;

  @override
  Future<bool> logout() async {
    expect(
      nativePushStops,
      greaterThan(0),
      reason: 'Unbind push before revoking the session',
    );
    logoutCalls++;
    return true;
  }
}

class RecordingPostRepository extends PostRepository {
  RecordingPostRepository(super.client);

  int? lastTopicId;
  String? lastContent;
  int? lastReplyToPostId;

  @override
  Future<CreatePostResult> createPost({
    required int topicId,
    required String content,
    int replyToPostId = 0,
    String? captchaId,
    String? captchaCode,
    String? identity,
  }) async {
    lastTopicId = topicId;
    lastContent = content;
    lastReplyToPostId = replyToPostId;
    return const CreatePostResult(id: 9999, postNo: 15, renderedContent: '');
  }
}

class ReplyCaptchaAuthRepository extends LogoutAuthRepository {
  ReplyCaptchaAuthRepository(super.client);
  @override
  Future<CaptchaPayload> getCaptcha() async => CaptchaPayload(
    captchaId: 'reply-challenge',
    captchaImg: base64Encode(img.encodePng(img.Image(width: 2, height: 2))),
  );
}

class ReplyCaptchaPostRepository extends RecordingPostRepository {
  ReplyCaptchaPostRepository(super.client);
  int attempts = 0;
  @override
  Future<CreatePostResult> createPost({
    required int topicId,
    required String content,
    int replyToPostId = 0,
    String? captchaId,
    String? captchaCode,
    String? identity,
  }) async {
    attempts++;
    if (captchaId != 'reply-challenge' || captchaCode != 'ABCD') {
      throw const ApiException(
        fallbackMessage: 'Captcha required',
        messageCode: 'common.captchaRequired',
      );
    }
    return super.createPost(
      topicId: topicId,
      content: content,
      replyToPostId: replyToPostId,
    );
  }
}

class EmptySessionsUserRepository extends UserRepository {
  EmptySessionsUserRepository(super.client);

  int sessionCalls = 0;

  @override
  Future<List<UserSessionPayload>> listSessions() async {
    sessionCalls++;
    return const <UserSessionPayload>[];
  }
}

class EmailChangeUserRepository extends EmptySessionsUserRepository {
  EmailChangeUserRepository(super.client, {this.fail = false, this.onChanged});

  final bool fail;
  final void Function(String)? onChanged;

  @override
  Future<String> setUserEmail(String email, String password) async {
    if (fail) throw Exception('email change failed');
    onChanged?.call(email);
    return 'user.updateSuccess';
  }
}

class _ChangingEmailAuthRepository extends LogoutAuthRepository {
  _ChangingEmailAuthRepository(super.client);
  ActivationStatus status = const ActivationStatus(
    currentEmail: 'alice@example.com',
    pendingEmail: '',
    targetEmail: '',
    targetKind: 'none',
    state: 'verified',
    remainingToday: 3,
    dailyLimit: 3,
    retryAfterSeconds: 0,
  );
  Completer<ActivationStatus>? pending;
  @override
  Future<ActivationStatus> getActivationStatus({
    CancelToken? cancelToken,
  }) async => pending?.future ?? status;
}

/// 可编程 revoke-all 的 UserRepository:记录调用并可注入失败。
class RevokingUserRepository extends UserRepository {
  RevokingUserRepository(super.client, {this.revokeAllFails = false});

  int revokeAllCalls = 0;
  bool revokeAllFails;

  @override
  Future<bool> revokeAllSessions() async {
    revokeAllCalls++;
    if (revokeAllFails) {
      throw Exception('revoke-all failed');
    }
    return true;
  }

  @override
  Future<List<UserSessionPayload>> listSessions() async {
    // 非空会话列表,保证设置页安全 tab 渲染"吊销全部会话"按钮。
    return <UserSessionPayload>[
      UserSessionPayload(
        id: 1,
        ipMasked: '10.0.0.1',
        userAgent: 'test-agent',
        createdAt: 1750000000,
        expiresAt: 1800000000,
        isCurrent: true,
      ),
    ];
  }
}

/// 返回固定毫秒时间戳会话的 UserRepository,用于渲染时间戳测试。
class FixedSessionsUserRepository extends UserRepository {
  FixedSessionsUserRepository(super.client, this.createdAtMs);

  final int createdAtMs;

  @override
  Future<List<UserSessionPayload>> listSessions() async {
    return <UserSessionPayload>[
      UserSessionPayload(
        id: 1,
        ipMasked: '10.0.0.1',
        userAgent: 'test-agent',
        createdAt: createdAtMs,
        expiresAt: createdAtMs + 86400000,
        isCurrent: true,
      ),
    ];
  }
}

/// 构造最小 TopicPayload。
TopicPayload makeTopic(int id, String title) {
  return TopicPayload(
    id: id,
    title: title,
    description: '摘要',
    url: '/p/post/$id',
    author: const UserBriefPayload(id: 1, username: 'alice', avatarUrl: ''),
    participants: const [],
    categories: const [],
    replyCount: 0,
    viewCount: 10,
    pinWeight: 0,
    processStatus: 0,
    activityText: '2026-08-07T10:00:00+08:00',
    lastUpdateTime: '2026-08-07T10:00:00+08:00',
  );
}

/// 构造最小 settings payload(登录态用户 + 空会话)。
Map<String, dynamic> settingsPayloadJson() {
  return {
    'component': PageComponent.settings,
    'props': {
      'user': {
        'id': 1,
        'username': 'alice',
        'email': 'alice@example.com',
        'nickname': 'Alice',
        'locale': 'zh',
        'avatarUrl': '',
        'profileCoverUrl': '',
        'bio': '',
        'signature': '',
        'websiteName': '',
        'website': '',
        'prestige': 0,
        'createdAt': '2026-01-01T00:00:00+08:00',
        'externalInformation': <String, Object>{},
        'wornBadgeCode': '',
        'badges': <Object>[],
        'wearableBadges': <Object>[],
      },
      'stats': {
        'topicCount': 0,
        'replyCount': 0,
        'followerCount': 0,
        'followingCount': 0,
        'likeReceivedCount': 0,
        'likeGivenCount': 0,
        'collectionCount': 0,
        'createdAt': '2026-01-01T00:00:00+08:00',
      },
      'tabs': <Object>[],
    },
    'meta': {'title': '设置'},
    'layout': minimalLayoutJson(),
    'url': '/settings',
    'version': '1.0',
  };
}

Map<String, dynamic> draftsPayloadJson({required String editUrl}) {
  return <String, dynamic>{
    'component': PageComponent.drafts,
    'props': <String, dynamic>{
      'total': 1,
      'drafts': <Object>[
        <String, dynamic>{
          'id': 42,
          'title': '受控草稿',
          'description': '草稿摘要',
          'editUrl': editUrl,
          'replyCount': 0,
          'viewCount': 3,
          'processStatus': 0,
          'updatedAt': '2026-08-07T10:00:00+08:00',
          'createdAt': '2026-08-06T10:00:00+08:00',
          'categories': <Object>[],
        },
      ],
      'pagination': <String, dynamic>{
        'page': 1,
        'nextPage': 0,
        'hasNext': false,
        'nextUrl': '',
      },
    },
    'meta': <String, dynamic>{'title': '草稿箱'},
    'layout': minimalLayoutJson(),
    'url': '/drafts',
    'version': '1.0',
  };
}

/// Picker cells show only the image; their accessible label names them.
Finder _pickerSticker(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      widget.properties.label == label &&
      widget.child is InkWell,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues({});
    nativePushStops = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('yourtj/push'), (
          call,
        ) async {
          if (call.method == 'stop') nativePushStops++;
          return call.method == 'configured' ? false : null;
        });
  });

  Future<ProviderContainer> makeContainer({
    required PageRepository pageRepo,
    TopicRepository? topicRepo,
    PostRepository? postRepo,
    FilteringNotificationRepository? notifRepo,
    LogoutAuthRepository? authRepo,
    ChatRepository? chatRepo,
    UserRepository? userRepo,
    OfflineTopicCache? topicCache,
    OfflineChatCache? chatCache,
    int? currentUserId,
    TokenStorage? tokenStorage,
    List<Override> extraOverrides = const [],
  }) async {
    final storage = tokenStorage ?? (MemTokenStorage()..write('token'));
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: storage,
      baseUrl: 'http://fake.local',
    );
    final container = ProviderContainer(
      overrides: [
        tokenStorageProvider.overrideWithValue(storage),
        currentUserProvider.overrideWith(
          (ref) async => currentUserId == null
              ? null
              : CurrentUser(id: currentUserId, username: 'alice'),
        ),
        pageRepositoryProvider.overrideWithValue(pageRepo),
        wikiRepositoryProvider.overrideWithValue(_EmptyWikiSearch(client)),
        topicRepositoryProvider.overrideWithValue(
          topicRepo ?? PagingTopicRepository(client),
        ),
        postRepositoryProvider.overrideWithValue(
          postRepo ?? PostRepository(client),
        ),
        notificationRepositoryProvider.overrideWithValue(
          notifRepo ?? FilteringNotificationRepository(client),
        ),
        authRepositoryProvider.overrideWithValue(
          authRepo ?? LogoutAuthRepository(client),
        ),
        if (chatRepo != null)
          chatRepositoryProvider.overrideWithValue(chatRepo),
        userRepositoryProvider.overrideWithValue(
          userRepo ?? EmptySessionsUserRepository(client),
        ),
        offlineTopicCacheProvider.overrideWithValue(topicCache ?? NoopCache()),
        offlineChatCacheProvider.overrideWithValue(chatCache ?? NoopCache()),
        ...extraOverrides,
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Widget app(
    ProviderContainer container,
    Widget home, {
    Locale locale = const Locale('zh'),
  }) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: home,
      ),
    );
  }

  GoRouter profileRouter({required String initialLocation}) {
    return GoRouter(
      initialLocation: initialLocation,
      routes: <RouteBase>[
        GoRoute(path: '/profile', builder: (_, _) => const ProfilePage()),
        GoRoute(
          path: '/u/:userId',
          builder: (_, GoRouterState state) =>
              ProfilePage(userId: int.parse(state.pathParameters['userId']!)),
        ),
        GoRoute(
          path: '/messages',
          builder: (_, GoRouterState state) => MessagesPage(
            targetUserId: int.tryParse(
              state.uri.queryParameters['userId'] ?? '',
            ),
            targetUsername: state.uri.queryParameters['username'] ?? '',
            targetAvatarUrl: state.uri.queryParameters['avatar'] ?? '',
          ),
        ),
        GoRoute(
          path: '/settings/profile',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('settings-page'))),
        ),
        GoRoute(
          path: '/settings',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('settings-page'))),
        ),
        GoRoute(
          path: '/login',
          builder: (_, _) =>
              const Scaffold(body: Center(child: Text('login-page'))),
        ),
      ],
    );
  }

  Widget routerApp(ProviderContainer container, GoRouter router) {
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
      ),
    );
  }

  for (final stream in ['following', 'followers', 'bookmarks', 'invalid']) {
    testWidgets('review regression: profile route selects $stream stream', (
      tester,
    ) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final repo = RedesignPageRepository(client);
      final container = await makeContainer(pageRepo: repo, currentUserId: 1);
      final router = GoRouter(
        initialLocation: '/profile?stream=$stream',
        routes: appRouter.configuration.routes,
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();
      final path = switch (stream) {
        'bookmarks' => '/u/1/bookmarks',
        'invalid' => '/u/1/activity/topics',
        _ => '/u/1/$stream',
      };
      expect(repo.paths, contains(path));
      final label = switch (stream) {
        'following' => '关注',
        'followers' => '粉丝',
        'bookmarks' => '收藏',
        _ => '内容',
      };
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.label?.split('\n').first == label &&
              w.properties.selected == true,
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'review regression: successful search refresh clears pagination error',
    (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final repo = FailingSearchRepository(client)..failMore = true;
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        topicRepo: repo,
      );
      await tester.pumpWidget(app(container, const SearchPage()));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '测试');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      // Short first page automatically attempts pagination and exposes failure.
      expect(find.text('重试'), findsOneWidget);
      repo.fail = false;
      repo.failMore = false;
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, 400),
        1200,
      );
      await tester.pumpAndSettle();
      expect(repo.searchPages, [1, 1]);
      expect(find.text('结果-第一页'), findsOneWidget);
      expect(find.text('重试'), findsNothing);
      await tester.tap(find.text('加载更多'));
      await tester.pumpAndSettle();

      expect(repo.searchPages, [1, 1, 2]);
      expect(find.text('结果-第二页'), findsOneWidget);
    },
  );

  for (final scenario in ['delayed', 'failure', 'cached', 'activated']) {
    testWidgets(
      'review regression: chat waits for initial history ($scenario)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final chats = InitialHistoryChatRepository(client);
        final container = await makeContainer(
          pageRepo: scenario == 'activated'
              ? ActivatingConversationPageRepository(client)
              : CountingPageRepository(client),
          chatRepo: chats,
          chatCache: scenario == 'cached' ? SeededMessageCache() : null,
          currentUserId: 1,
        );
        await tester.pumpWidget(
          app(
            container,
            scenario == 'activated'
                ? const MessagesPage(targetUserId: 2, targetUsername: 'Bob')
                : const MessagesPage(),
          ),
        );
        await tester.pumpAndSettle();
        if (scenario == 'activated') {
          await tester.pump(const Duration(seconds: 15));
        } else {
          await tester.tap(find.text('bob'));
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          chats.initialCancel?.isCancelled,
          isFalse,
          reason:
              'Configuring foreground polling must preserve initial history',
        );
        await tester.enterText(
          find.descendant(
            of: find.byType(GfChatInput),
            matching: find.byType(TextField),
          ),
          'OK',
        );
        await tester.pump();
        final input = tester
            .widget<GfChatInput>(find.byType(GfChatInput))
            .controller!;
        expect(
          tester
              .widget<IconButton>(find.byKey(const Key('chat-send')))
              .onPressed,
          isNull,
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(chats.sent, isEmpty);
        expect(input.text, 'OK');
        if (scenario != 'delayed') {
          chats.initial.completeError(StateError('offline'));
          await tester.pumpAndSettle();
          if (scenario == 'cached') {
            expect(find.text('离线缓存消息'), findsOneWidget);
          }
          expect(
            tester
                .widget<IconButton>(find.byKey(const Key('chat-send')))
                .onPressed,
            isNull,
          );
          chats.initial = Completer();
          await tester.tap(find.text('重试'));
          await tester.pump();
        }
        chats.initial.complete(
          ChatMessagesResponse(
            list: [makeChatMessage(10).copyWith(content: 'OK', isSelf: true)],
            hasMoreBefore: false,
            hasMoreAfter: false,
            nextBeforeId: 0,
            latestId: 10,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('发送'));
        await tester.pumpAndSettle();
        expect(chats.sent, [(2, 'OK')]);
        expect(input.text, isEmpty);
        expect(find.text('OK'), findsNWidgets(2), reason: '旧历史不能吞掉刚发送的同文气泡');
        expect(find.text('已发送'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets('pending topic and reply explain who can see them (issue #975)', (
    tester,
  ) async {
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final Map<String, dynamic> payload = topicDetailPayloadJson();
    final Map<String, dynamic> props = payload['props'] as Map<String, dynamic>;
    (props['topic'] as Map<String, dynamic>)['processStatus'] = 2;
    (props['permissions'] as Map<String, dynamic>)
      ..['isOwnTopic'] = true
      ..['canPost'] = false;
    final List<dynamic> posts =
        (props['postStream'] as Map<String, dynamic>)['posts'] as List<dynamic>;
    // 与服务端一致：作者本人的待审楼层带正文，但 isHidden 仍为 true。
    for (final post in posts.take(2)) {
      (post as Map<String, dynamic>)
        ..['processStatus'] = 2
        ..['isHidden'] = true
        ..['isOwnPost'] = true;
    }
    final container = await makeContainer(
      pageRepo: RedesignPageRepository(client, topicPayload: payload),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('topic-pending-review')), findsOneWidget);
    expect(find.text('这篇内容正在审核，目前只有你和审核员能看到。通过后所有人可见。'), findsOneWidget);
    expect(find.byKey(const Key('post-pending-review-9002')), findsOneWidget);
    expect(find.byKey(const Key('post-pending-review-9003')), findsNothing);
    expect(find.textContaining('独立回复'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('mention panel fits above the keyboard on a short phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final parent = await makeContainer(
      pageRepo: RedesignPageRepository(
        client,
        topicPayload: topicDetailPayloadJson(),
      ),
    );
    final container = ProviderContainer(
      parent: parent,
      overrides: [
        mentionUserSearchProvider.overrideWithValue(
          (_) async => [
            for (var i = 2; i < 10; i++)
              MentionUser(id: i, username: 'user$i', avatarUrl: ''),
          ],
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
    await tester.pumpAndSettle();
    // On a 320dp dock the join label collapses into the reply icon, so the
    // control is reached through its tooltip (same as the sticker composer
    // integration test).
    await tester.tap(find.byTooltip('参与讨论'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 280);
    await tester.enterText(
      find.descendant(
        of: find.byType(GfPostComposer),
        matching: find.byType(TextField),
      ),
      '@user',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byType(MentionCandidatesPanel));
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(288));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('short multiline quotes expand by actual line overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final payload = redesignedTopicPayloadJson();
    final stream =
        (payload['props'] as Map<String, dynamic>)['postStream']
            as Map<String, dynamic>;
    final posts = stream['posts'] as List;
    final reply = posts[2] as Map<String, dynamic>;
    reply['replyToPostId'] = 9002;
    reply['replyToUsername'] = 'quoted';
    stream['posts'] = [posts.first, reply];
    stream['replyTargets'] = [
      {
        'id': 9002,
        'postNo': 2,
        'unavailable': false,
        'author': {'id': 2, 'username': 'quoted', 'avatarUrl': ''},
        'renderedContent': 'one<br>two<br>three<br>four<br>five<br>six',
      },
    ];
    final container = await makeContainer(
      pageRepo: RedesignPageRepository(client, topicPayload: payload),
    );
    await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
    await tester.pumpAndSettle();
    container
        .read(commentViewModeProvider.notifier)
        .setMode(CommentViewMode.flat);
    await tester.pumpAndSettle();
    const preview = 'one\ntwo\nthree\nfour\nfive\nsix';
    await tester.ensureVisible(find.text(preview));
    expect(tester.widget<Text>(find.text(preview)).maxLines, 4);
    await tester.tap(find.text('展开引用'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text(preview)).maxLines, isNull);
    await tester.tap(find.text('收起引用'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text(preview)).maxLines, 4);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets(
    'topic has one action dock and reveals its title only after scrolling',
    (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final container = await makeContainer(
        pageRepo: RedesignPageRepository(
          client,
          topicPayload: redesignedTopicPayloadJson(),
        ),
      );
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.forum_outlined), findsNothing);
      expect(find.byKey(const ValueKey('topic-inline-actions')), findsNothing);
      expect(find.byType(GfFloatingControls), findsOneWidget);
      final title =
          tester.widget<GfAppBar>(find.byType(GfAppBar)).title as Text;
      expect(
        title.data,
        AppLocalizations.of(tester.element(find.byType(GfAppBar))).topicTitle,
      );
      final expectedTitle =
          (redesignedTopicPayloadJson()['props'] as Map)['topic']['title'];
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -500),
      );
      await tester.pumpAndSettle();
      expect(
        (tester.widget<GfAppBar>(find.byType(GfAppBar)).title as Text).data,
        expectedTitle,
      );
      final reply = find.text(
        AppLocalizations.of(
          tester.element(find.byType(GfFloatingControls)),
        ).topicJoinDiscussion,
      );
      await tester.ensureVisible(reply);
      await tester.tap(reply);
      await tester.pumpAndSettle();
      expect(find.byType(GfPostComposer), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );

  testWidgets(
    'untitled moment hides the detail title and keeps a generic app bar label',
    (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      // 两种标题状态都跑：有标题时断言同一探针能找到 title1 文本，
      // 无标题时断言找不到，避免「把 fixture 标题清空后断言旧标题不存在」的空洞测试。
      for (final title in <String>['', '移动端测试话题']) {
        final payload = redesignedTopicPayloadJson();
        final topic =
            (payload['props'] as Map)['topic'] as Map<String, dynamic>;
        topic
          ..['title'] = title
          ..['contentType'] = 2;
        final container = await makeContainer(
          pageRepo: RedesignPageRepository(client, topicPayload: payload),
        );
        await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
        await tester.pumpAndSettle();

        final l10n = AppLocalizations.of(tester.element(find.byType(GfAppBar)));
        final titleStyle = GfTheme.typographyOf(
          tester.element(find.byType(TopicPage)),
        ).title1;
        final detailTitle = find.byWidgetPredicate(
          (Widget w) =>
              w is Text &&
              w.data == title &&
              w.style?.fontSize == titleStyle.fontSize &&
              w.style?.fontWeight == titleStyle.fontWeight,
        );
        if (title.isEmpty) {
          // 详情页大标题不渲染空标题（探针在没有守卫时能命中空 Text）。
          expect(
            detailTitle,
            findsNothing,
            reason: 'untitled moment must not render an empty detail title',
          );
        } else {
          expect(
            detailTitle,
            findsOneWidget,
            reason: 'titled topic must render its detail title',
          );
        }

        expect(
          (tester.widget<GfAppBar>(find.byType(GfAppBar)).title as Text).data,
          l10n.topicTitle,
          reason: 'app bar shows the generic label until the title scrolls in',
        );
        await tester.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -500),
        );
        await tester.pumpAndSettle();
        expect(
          (tester.widget<GfAppBar>(find.byType(GfAppBar)).title as Text).data,
          title.isEmpty ? l10n.topicTitle : title,
          reason:
              'scrolled app bar falls back to the generic label only when untitled',
        );
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 600));
      }
    },
  );

  testWidgets('narrow topic dock renders the floor number in full', (
    tester,
  ) async {
    // Issue #886: on phone widths the dock showed "1 …" because the floor
    // number was squeezed into a flex share the reply control never used.
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final container = await makeContainer(
      pageRepo: RedesignPageRepository(
        client,
        topicPayload: redesignedTopicPayloadJson(),
      ),
    );
    await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
    await tester.pumpAndSettle();
    final RenderParagraph floor = tester.renderObject<RenderParagraph>(
      find.text('1 / 14'),
    );
    final TextPainter natural = TextPainter(
      text: floor.text,
      textDirection: floor.textDirection,
      textScaler: floor.textScaler,
    )..layout();
    expect(
      floor.size.width,
      moreOrLessEquals(natural.width, epsilon: .5),
      reason: '楼层号必须完整渲染,不能被省略号截断',
    );
    natural.dispose();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets(
    'profile replies tab renders parent thread context and legacy fallback',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final payload = redesignedProfilePayloadJson();
      final props = payload['props'] as Map<String, dynamic>;
      props['activityTab'] = 'replies';
      props['replies'] = [
        {
          'id': 301,
          'topicId': 100,
          'postNo': 2,
          'url': '/p/post/100/2#post-301',
          'excerpt': '这是一条带上下文的回复',
          'createdAt': '2025-01-15T09:30:00+08:00',
          'topicTitle': '父级主题标题',
          'parentAuthor': {
            'id': 2,
            'username': 'bob',
            'nickname': 'Bob',
            'avatarUrl': '',
          },
          'parentExcerpt': '父级内容摘要',
          'parentCreatedAt': '2025-01-15T08:30:00+08:00',
          'parentPostNo': 1,
          'topicReplyCount': 4,
          'topicViewCount': 30,
        },
      ];
      final container = await makeContainer(
        pageRepo: RedesignPageRepository(client, profilePayload: payload),
      );
      await tester.pumpWidget(
        app(
          container,
          ProfilePage(key: UniqueKey(), userId: 1, initialStream: 'replies'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GfReplyThreadCard), findsOneWidget);
      expect(find.text('父级主题标题'), findsOneWidget);
      expect(find.text('这是一条带上下文的回复'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('reply-thread-connector')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'notifications resolve template keys instead of showing raw titles',
    (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final notifications = FilteringNotificationRepository(client)
        ..overrideItem = const NotificationPayload(
          id: 9,
          eventType: 'comment',
          isRead: false,
          createdAt: '2026-09-07',
          title: 'notifications.templates.comment',
          content: '',
          actor: NotificationActorPayload(id: 2, username: 'Bob'),
          topic: NotificationTopicPayload(id: 1, title: '选课经验', url: '/p/1'),
          payload: NotificationInnerPayload(
            actorId: 2,
            templateKey: 'notifications.templates.comment',
          ),
        );
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        notifRepo: notifications,
      );
      await tester.pumpWidget(app(container, const NotificationsPage()));
      await tester.pumpAndSettle();
      expect(find.text('notifications.templates.comment'), findsNothing);
      expect(find.textContaining('Bob'), findsWidgets);
      expect(find.text('选课经验'), findsOneWidget);
    },
  );

  testWidgets('followed administrators retain the unfollow action', (
    tester,
  ) async {
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final payload = peerProfilePayloadJson();
    final props = payload['props'] as Map<String, dynamic>;
    final user = props['user'] as Map<String, dynamic>;
    user['isAdmin'] = true;
    user['isFollowing'] = true;
    final repo = RecordingFollowTopicRepository(client);
    final container = await makeContainer(
      pageRepo: RedesignPageRepository(client, profilePayload: payload),
      topicRepo: repo,
    );
    await tester.pumpWidget(app(container, const ProfilePage(userId: 2)));
    await tester.pumpAndSettle();
    final followed = find.widgetWithText(GfFollowButton, '已关注');
    expect(followed, findsOneWidget);
    await tester.tap(followed);
    await tester.pumpAndSettle();
    expect(repo.currentStates, [true]);
    expect(find.widgetWithText(GfFollowButton, '关注'), findsOneWidget);
    repo.pending = Completer<bool>();
    final retry = tester
        .widget<GfFollowButton>(find.widgetWithText(GfFollowButton, '关注'))
        .onPressed!;
    retry();
    retry();
    await tester.pump();
    expect(repo.currentStates, [true, false]);
    expect(
      tester
          .widget<GfFollowButton>(find.widgetWithText(GfFollowButton, '已关注'))
          .busy,
      isTrue,
    );
    repo.pending!.completeError(StateError('follow failed'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(GfFollowButton, '关注'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'profile renders provider marks and worn badge even without badge list',
    (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final payload = redesignedProfilePayloadJson();
      final props = payload['props'] as Map<String, dynamic>;
      final user = props['user'] as Map<String, dynamic>;
      user['badges'] = [];
      props['badges'] = [];
      user['wornBadge'] = {
        'code': 'moderator',
        'type': 'system',
        'grantMode': 'manual',
        'name': '社区维护者',
        'description': '维护社区',
        'iconType': 'asset',
        'iconKey': '',
        'iconUrl': '/test-badge.png',
        'color': 'emerald',
        'level': 'special',
        'isEnabled': true,
        'isWearable': true,
        'sortOrder': 120,
        'source': 'manual',
        'reason': '',
        'grantedAt': '',
      };
      user['externalInformation'] = {
        'github': {'link': 'https://github.com/alice'},
        'twitter': {'link': 'https://x.com/alice'},
      };
      final container = await makeContainer(
        pageRepo: RedesignPageRepository(client, profilePayload: payload),
      );
      await tester.pumpWidget(app(container, const ProfilePage(userId: 1)));
      await tester.pumpAndSettle();
      final avatar = tester
          .widgetList<GfAvatar>(find.byType(GfAvatar))
          .firstWhere((a) => a.size == GfUserCardHeader.avatarSize);
      expect(avatar.badge, isNotNull);
      expect(
        find.byWidgetPredicate((w) => w is GfSymbol && w.name == 'github'),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate((w) => w is GfSymbol && w.name == 'twitter'),
        findsOneWidget,
      );
    },
  );

  testWidgets('deep profile switches keep loading empty and retry visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final repo = _ShortProfileStreams(client);
    final container = await makeContainer(pageRepo: repo);
    await tester.pumpWidget(app(container, const ProfilePage(userId: 1)));
    await tester.pumpAndSettle();
    final scroll = tester
        .widget<NestedScrollView>(find.byType(NestedScrollView))
        .controller!;
    final selectLikes = tester
        .widget<InkWell>(
          find
              .descendant(
                of: find.byTooltip('赞过'),
                matching: find.byType(InkWell),
              )
              .first,
        )
        .onTap!;
    scroll.jumpTo(1200);
    await tester.pump();
    bool visible(Finder finder) =>
        tester.getRect(finder).overlaps(const Rect.fromLTWH(0, 56, 390, 788));
    final pending = Completer<void>();
    repo.pending = pending.future;
    selectLikes();
    await tester.pumpAndSettle();
    expect(find.byType(GfSkeleton), findsWidgets);
    expect(visible(find.byType(GfSkeleton).first), isTrue);
    expect(visible(find.byTooltip('赞过')), isTrue);
    pending.complete();
    await tester.pumpAndSettle();
    expect(visible(find.text('暂无点赞')), isTrue);
    expect(scroll.offset, greaterThan(0));
    repo.fail = true;
    await tester.ensureVisible(find.byTooltip('回复'));
    await tester.tap(find.byTooltip('回复'));
    await tester.pumpAndSettle();
    expect(find.byType(GfErrorRetry), findsOneWidget);
    expect(visible(find.byType(GfErrorRetry)), isTrue);
  });

  testWidgets('clearing search resets results and ignores pending responses', (
    tester,
  ) async {
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final pending = Completer<void>();
    final repo = ControlledSearchRepository(client)..pending = pending.future;
    final container = await makeContainer(
      pageRepo: CountingPageRepository(client),
      topicRepo: repo,
    );
    await tester.pumpWidget(app(container, const SearchPage()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '同济');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.pump();
    expect(find.text('结果-第一页'), findsOneWidget);
    await tester.tap(find.byTooltip('清空搜索'));
    await tester.pump();
    expect(find.text('结果-第一页'), findsNothing);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('结果-第二页'), findsNothing);
    await tester.enterText(find.byType(TextField), '新查询');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repo.searchPages.where((page) => page == 1), hasLength(2));
  });

  testWidgets('badges tab has badge-specific empty state', (tester) async {
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final payload = redesignedProfilePayloadJson();
    (payload['props'] as Map<String, dynamic>)['badges'] = [];
    final container = await makeContainer(
      pageRepo: RedesignPageRepository(client, profilePayload: payload),
    );
    await tester.pumpWidget(app(container, const ProfilePage(userId: 1)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('徽章'));
    await tester.tap(find.byTooltip('徽章'));
    await tester.pumpAndSettle();
    expect(find.text('暂无徽章'), findsOneWidget);
  });

  testWidgets(
    'profile tab changes retain vertical position with short and failed streams',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final repo = _ShortProfileStreams(client);
      final container = await makeContainer(pageRepo: repo);
      await tester.pumpWidget(app(container, const ProfilePage(userId: 1)));
      await tester.pumpAndSettle();
      final scroll = tester
          .widget<NestedScrollView>(find.byType(NestedScrollView))
          .controller!;
      scroll.jumpTo(180);
      await tester.pump();
      final offset = scroll.offset;
      await tester.tap(find.byTooltip('赞过'));
      await tester.pumpAndSettle();
      expect(scroll.offset, offset);
      repo.fail = true;
      await tester.tap(find.byTooltip('回复'));
      await tester.pumpAndSettle();
      expect(find.byType(GfUserCard), findsOneWidget);
      expect(scroll.offset, offset);
    },
  );

  testWidgets(
    'search forwards the typed query and offers clearable recent history',
    (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        extraOverrides: [
          writingScopeProvider.overrideWith((ref) async => 'site:1'),
        ],
      );
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const SearchPage()),
          GoRoute(
            path: '/courses',
            builder: (_, state) =>
                Scaffold(body: Text(state.uri.queryParameters['q']!)),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();
      const query = '高等数学 & 选课';
      await tester.enterText(find.byType(TextField), query);
      await tester.pump();
      await tester.tap(find.text('在课程中搜索“$query”'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/');
      expect(
        tester.widget<GfTabBar>(find.byType(GfTabBar)).selected,
        'courses',
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        query,
      );
      await tester.tap(find.byTooltip('清空搜索'));
      await tester.pumpAndSettle();
      expect(find.text('最近搜索'), findsOneWidget);
      expect(find.text('搜索课程'), findsOneWidget);
      expect(find.text('搜索 Wiki'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '高等');
      await tester.pump();
      // Matching history is offered while typing.
      expect(find.text(query), findsOneWidget);
      await tester.tap(find.byTooltip('清空搜索'));
      await tester.pumpAndSettle();
      expect(await container.read(writingStoreProvider).history('site:1'), [
        query,
      ]);
      await tester.tap(find.text('清空记录'));
      await tester.pumpAndSettle();
      expect(
        await container.read(writingStoreProvider).history('site:1'),
        isEmpty,
      );
      expect(find.text('最近搜索'), findsNothing);
    },
  );

  testWidgets('a single recent search can be removed', (tester) async {
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final container = await makeContainer(
      pageRepo: CountingPageRepository(client),
      extraOverrides: [
        writingScopeProvider.overrideWith((ref) async => 'site:1'),
      ],
    );
    final store = container.read(writingStoreProvider);
    await store.remember('site:1', '选课');
    await store.remember('site:1', '宿舍');
    await tester.pumpWidget(app(container, const SearchPage()));
    await tester.pumpAndSettle();
    expect(find.text('选课'), findsOneWidget);
    expect(find.text('宿舍'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('search-recent-宿舍')),
        matching: find.byTooltip('从最近搜索中移除'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('宿舍'), findsNothing);
    expect(find.text('选课'), findsOneWidget);
    expect(await store.history('site:1'), ['选课']);
  });

  testWidgets(
    'recent search history pills keep >= 44x44 non-overlapping touch targets',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        extraOverrides: [
          writingScopeProvider.overrideWith((ref) async => 'site:1'),
        ],
      );
      final store = container.read(writingStoreProvider);
      const String longQuery = '这是一条非常长的同济大学选课与宿舍指南历史搜索记录用于测试胶囊省略号与热区';
      await store.remember('site:1', '选课');
      await store.remember('site:1', '宿舍');
      await store.remember('site:1', longQuery);
      await tester.pumpWidget(app(container, const SearchPage()));
      await tester.pumpAndSettle();

      final List<Rect> pillBounds = <Rect>[];
      for (final String query in const <String>[longQuery, '宿舍', '选课']) {
        final Finder pill = find.byKey(ValueKey('search-recent-$query'));
        expect(pill, findsOneWidget);
        final Finder queryTap = find.ancestor(
          of: find.descendant(of: pill, matching: find.text(query)),
          matching: find.byType(InkWell),
        );
        final Finder removeTap = find.descendant(
          of: pill,
          matching: find.byTooltip('从最近搜索中移除'),
        );
        final Rect queryRect = tester.getRect(queryTap.first);
        final Rect removeRect = tester.getRect(removeTap);
        expect(queryRect.width, greaterThanOrEqualTo(44));
        expect(queryRect.height, greaterThanOrEqualTo(44));
        expect(removeRect.width, greaterThanOrEqualTo(44));
        expect(removeRect.height, greaterThanOrEqualTo(44));
        expect(queryRect.overlaps(removeRect), isFalse);
        pillBounds.add(tester.getRect(pill));
      }
      for (int i = 0; i < pillBounds.length; i++) {
        for (int j = i + 1; j < pillBounds.length; j++) {
          expect(pillBounds[i].overlaps(pillBounds[j]), isFalse);
        }
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a failed recent-search removal during an account switch does not toast',
    (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      ProviderContainer? holder;
      final failing = _FailingForgetStore(() {
        holder!.read(offlineCacheEpochProvider.notifier).invalidate();
      });
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        extraOverrides: [
          writingScopeProvider.overrideWith((ref) async => 'site:1'),
          writingStoreProvider.overrideWithValue(failing),
        ],
      );
      holder = container;
      await failing.remember('site:1', '选课');
      await tester.pumpWidget(app(container, const SearchPage()));
      await tester.pumpAndSettle();
      expect(find.text('选课'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('search-recent-选课')),
          matching: find.byTooltip('从最近搜索中移除'),
        ),
      );
      await tester.pumpAndSettle();
      // The epoch advanced mid-write, so no meaningless error toast is shown.
      expect(
        find.text('Bad state: Local work operation invalidated'),
        findsNothing,
      );
    },
  );

  testWidgets('short search screen keeps the field usable above the keyboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final container = await makeContainer(
      pageRepo: CountingPageRepository(client),
    );
    await tester.pumpWidget(app(container, const SearchPage()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '选课');
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byType(TextField)).dy,
      lessThanOrEqualTo(268),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'local drafts remain accessible when cloud loading fails and can be deleted',
    (tester) async {
      await WritingStore().save(
        'site:1',
        const LocalDraft(
          key: 'new-3',
          title: '本机尚未完成',
          content: '半句话',
          contentType: 3,
          topicId: 0,
          categories: [],
          images: [],
          updatedAt: 1,
        ),
      );
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final repo = FailingRefreshPageRepository(client)..fail = true;
      final container = await makeContainer(
        pageRepo: repo,
        extraOverrides: [
          writingScopeProvider.overrideWith((ref) async => 'site:1'),
        ],
      );
      await tester.pumpWidget(app(container, const DraftsPage()));
      await tester.pumpAndSettle();
      expect(find.text('本机尚未完成'), findsOneWidget);
      await tester.tap(find.byTooltip('删除本机草稿'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除本机草稿').last);
      await tester.pumpAndSettle();
      expect(await WritingStore().drafts('site:1'), isEmpty);
      expect(find.byKey(const ValueKey('new-3')), findsNothing);
      expect(find.text('撤销'), findsOneWidget);
    },
  );

  testWidgets('home refresh failure preserves the current feed', (
    tester,
  ) async {
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final repo = FailingRefreshPageRepository(client);
    final container = await makeContainer(pageRepo: repo);
    await tester.pumpWidget(app(container, const HomePage()));
    await tester.pumpAndSettle();
    repo.fail = true;
    await tester.fling(find.byType(GfTopicList), const Offset(0, 400), 1200);
    await tester.pumpAndSettle();
    expect(find.text('移动端测试话题'), findsOneWidget);
    expect(find.text('刷新失败，已保留当前内容'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets(
    'search refresh and pagination failure retain results and expose retry',
    (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final repo = FailingSearchRepository(client)..failMore = true;
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        topicRepo: repo,
      );
      await tester.pumpWidget(app(container, const SearchPage()));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '测试');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      // Short first page automatically attempts pagination and exposes failure.
      expect(find.text('结果-第一页'), findsOneWidget);
      expect(find.text('重试'), findsOneWidget);
      repo.fail = true;
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, 400),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.text('结果-第一页'), findsOneWidget);
      repo.fail = false;
      repo.failMore = false;
      await tester.tap(find.text('重试'));
      await tester.pumpAndSettle();
      expect(find.text('结果-第二页'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 4));
    },
  );

  group('首页下拉刷新', () {
    testWidgets(
      'returning from settings refreshes the public profile identity',
      (tester) async {
        final repo = EditableProfileRepository(
          GfApiClient(
            dio: Dio(),
            tokenStorage: MemTokenStorage(),
            baseUrl: 'http://fake.local',
          ),
        );
        final container = await makeContainer(pageRepo: repo, currentUserId: 1);
        final router = profileRouter(initialLocation: '/profile');
        addTearDown(router.dispose);
        await tester.pumpWidget(routerApp(container, router));
        await tester.pumpAndSettle();
        expect(find.text('Alice'), findsOneWidget);
        await tester.tap(find.text('编辑资料'));
        await tester.pumpAndSettle();
        expect(find.text('settings-page'), findsOneWidget);
        repo.nickname = 'Updated profile';
        router.pop();
        await tester.pumpAndSettle();
        expect(find.text('Updated profile'), findsOneWidget);
        expect(find.text('Alice'), findsNothing);
      },
    );

    testWidgets(
      'profile tabs fetch their server stream instead of using summary arrays',
      (tester) async {
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final repo = RedesignPageRepository(client);
        final container = await makeContainer(pageRepo: repo);
        await tester.pumpWidget(app(container, const ProfilePage(userId: 1)));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('内容'));
        await tester.pumpAndSettle();
        expect(repo.paths, contains('/u/1/activity/topics'));
      },
    );
    testWidgets('下拉触发重载第一页(fetch 再次调用)', (tester) async {
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: pageRepo);
      await tester.pumpWidget(app(container, const HomePage()));
      await tester.pumpAndSettle();

      expect(find.text('移动端测试话题'), findsOneWidget);
      final int callsBefore = pageRepo.fetchCalls;
      expect(callsBefore, greaterThanOrEqualTo(1));

      // 下拉手势触发 RefreshIndicator。
      await tester.fling(find.byType(GfTopicList), const Offset(0, 400), 1200);
      await tester.pumpAndSettle();

      expect(
        pageRepo.fetchCalls,
        greaterThan(callsBefore),
        reason: '下拉刷新应再次调用 fetch 重载第一页',
      );
    });
  });

  group('首页话题布局', () {
    testWidgets('卡片和列表一点即切换且记住选择', (tester) async {
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: pageRepo);
      await tester.pumpWidget(app(container, const HomePage()));
      await tester.pumpAndSettle();

      expect(find.byType(GfTopicCard), findsOneWidget);
      expect(find.byType(GfTopicRow), findsNothing);
      expect(find.text('新建话题'), findsNothing);
      expect(find.byType(GfLogo), findsOneWidget);
      // The button names the layout it switches to (issue #1372 H1).
      final semantics = tester.ensureSemantics();
      expect(
        tester.getSemantics(find.byTooltip('切换为列表')),
        isSemantics(
          label: '切换为列表',
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      semantics.dispose();
      await tester.tap(find.byTooltip('切换为列表'));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byType(GfTopicCard), findsNothing);
      expect(find.byType(GfTopicRow), findsOneWidget);
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      expect(preferences.getString('goose:home-feed-mode'), 'list');

      await tester.tap(find.byTooltip('切换为卡片'));
      await tester.pumpAndSettle();
      expect(find.byType(GfTopicCard), findsOneWidget);
      expect(find.byType(GfTopicRow), findsNothing);
      expect(find.byTooltip('切换为列表'), findsOneWidget);
      expect(preferences.getString('goose:home-feed-mode'), 'card');
    });
  });

  group('消息轮询', () {
    testWidgets(
      'late older conversation snapshot cannot replace event refresh',
      (tester) async {
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final pageRepo = DelayedMessagesPageRepository(client);
        final container = await makeContainer(pageRepo: pageRepo);
        PagePayload snapshot(String text) {
          final payload = messagesPayloadJson();
          final props = payload['props'] as Map<String, dynamic>;
          final conversations = props['conversations'] as List<dynamic>;
          (conversations.first as Map<String, dynamic>)['lastMsg'] = text;
          return parsePayload(payload);
        }

        await tester.pumpWidget(app(container, const MessagesPage()));
        await tester.pump();
        expect(pageRepo.requests.length, 1);
        container.read(realtimeInvalidationsProvider.notifier).chat(1);
        await tester.pump();
        // Coalesce the hint behind the in-flight request and never paint its
        // obsolete snapshot while waiting for the follow-up refresh.
        expect(pageRepo.requests.length, 1);
        pageRepo.requests[0].complete(snapshot('stale snapshot'));
        await tester.pump();
        expect(pageRepo.requests.length, 2);
        expect(find.text('stale snapshot'), findsNothing);
        pageRepo.requests[1].complete(snapshot('new snapshot'));
        await tester.pumpAndSettle();
        expect(find.text('new snapshot'), findsOneWidget);
        expect(find.text('stale snapshot'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('healthy stream stops polling and reconciles a chat hint', (
      tester,
    ) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final pageRepo = CountingMessagesPageRepository(client);
      final container = await makeContainer(pageRepo: pageRepo);
      await tester.pumpWidget(app(container, const MessagesPage()));
      await tester.pumpAndSettle();
      expect(pageRepo.fetchCalls, 1);

      container.read(realtimeHealthyProvider.notifier).setHealthy(true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 16));
      expect(pageRepo.fetchCalls, 1);

      container.read(realtimeInvalidationsProvider.notifier).chat(7);
      await tester.pumpAndSettle();
      expect(pageRepo.fetchCalls, 2);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      container.read(realtimeHealthyProvider.notifier).setHealthy(false);
      await tester.pump();
      await tester.pump(const Duration(seconds: 15));
      expect(pageRepo.fetchCalls, 2);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(pageRepo.fetchCalls, greaterThanOrEqualTo(3));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('notification hint reconciles the visible filter', (
      tester,
    ) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final notifications = FilteringNotificationRepository(client);
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        notifRepo: notifications,
      );
      await tester.pumpWidget(app(container, const NotificationsPage()));
      await tester.pumpAndSettle();
      expect(notifications.filters, ['all']);

      container.read(realtimeInvalidationsProvider.notifier).notifications();
      await tester.pumpAndSettle();
      expect(notifications.filters, ['all', 'all']);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('隐藏分支暂停轮询，重新可见后立即刷新', (tester) async {
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final CountingMessagesPageRepository pageRepo =
          CountingMessagesPageRepository(client);
      final ProviderContainer container = await makeContainer(
        pageRepo: pageRepo,
      );
      bool active = false;
      late StateSetter setTickerMode;

      await tester.pumpWidget(
        app(
          container,
          StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setTickerMode = setState;
              return TickerMode(enabled: active, child: const MessagesPage());
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(pageRepo.fetchCalls, 1);

      await tester.pump(const Duration(seconds: 16));
      expect(pageRepo.fetchCalls, 1);

      setTickerMode(() => active = true);
      await tester.pumpAndSettle();
      expect(pageRepo.fetchCalls, 2);

      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
      expect(pageRepo.fetchCalls, 3);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('登录表单', () {
    testWidgets('忘记密码入口不被遮挡并可进入重置模式', (tester) async {
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: pageRepo);
      await tester.pumpWidget(app(container, const LoginPage()));
      await tester.pumpAndSettle();

      final Finder forgotPassword = find.text('忘记密码？');
      expect(forgotPassword, findsOneWidget);
      expect(forgotPassword.hitTestable(), findsOneWidget);

      await tester.tap(forgotPassword);
      await tester.pumpAndSettle();

      expect(find.text('重置密码'), findsOneWidget);
      expect(find.text('邮箱'), findsOneWidget);
      expect(find.text('返回登录'), findsOneWidget);
    });

    testWidgets('从登录页返回 pop 回上一页', (tester) async {
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: pageRepo);
      final GoRouter router = GoRouter(
        initialLocation: '/host',
        routes: <RouteBase>[
          GoRoute(
            path: '/host',
            builder: (BuildContext context, GoRouterState state) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => context.push('/login'),
                  child: const Text('打开登录'),
                ),
              ),
            ),
          ),
          GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
          ),
        ),
      );
      await tester.tap(find.text('打开登录'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/login');

      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/host');
      expect(find.text('打开登录'), findsOneWidget);
    });
  });

  testWidgets('topic authors and reply authors open their own profiles', (
    tester,
  ) async {
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final container = await makeContainer(
      pageRepo: CountingPageRepository(client),
    );
    final router = GoRouter(
      initialLocation: '/p/100',
      routes: [
        GoRoute(
          path: '/p/:id',
          builder: (_, _) => const TopicPage(topicId: 100),
        ),
        GoRoute(
          path: '/u/:id',
          builder: (_, state) =>
              Scaffold(body: Text('profile ${state.pathParameters['id']}')),
        ),
      ],
    );
    await tester.pumpWidget(routerApp(container, router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('alice').first);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/u/1');
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('bob').first);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/u/2');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
    router.dispose();
  });

  testWidgets('topic and reply reports sit in their own ⋯ menus (#1372 F1)', (
    tester,
  ) async {
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final container = await makeContainer(
      pageRepo: CountingPageRepository(client),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
    await tester.pumpAndSettle();
    // No always-visible flag beside the title or on a floor.
    expect(find.byTooltip('举报帖子'), findsNothing);
    await tester.tap(
      find.descendant(
        of: find.byType(TopicActions),
        matching: find.byTooltip('更多功能'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('举报帖子'), findsOneWidget);
    expect(find.text('生成分享图片'), findsOneWidget);
    expect(find.text('分享'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  for (final removed in [false, true]) {
    testWidgets(
      'topic reply controls respect ${removed ? 'removed content' : 'account posting permission'}',
      (tester) async {
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final repository = DelayedPageRepository(client);
        final container = await makeContainer(
          pageRepo: repository,
          currentUserId: 1,
        );
        final payload = topicDetailPayloadJson();
        payload['layout']['viewer']['isAuthenticated'] = true;
        final props = payload['props'] as Map<String, dynamic>;
        if (removed) {
          props['topic']['authorDeleted'] = true;
        } else {
          props['permissions']['canPost'] = false;
        }
        await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
        repository.complete(payload);
        await tester.pumpAndSettle();
        expect(find.text('参与讨论'), findsNothing);
        expect(find.byTooltip('回复'), findsNothing);
        if (removed) {
          expect(find.text('这条内容已被删除或移除'), findsOneWidget);
          expect(find.text('第一楼'), findsNothing);
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 600));
      },
    );
  }

  group('话题回复', () {
    for (final compact in [false, true]) {
      testWidgets(
        'sticker composer keeps reply input above panel with live preview compact=$compact',
        (tester) async {
          tester.view.physicalSize = compact
              ? const Size(320, 500)
              : const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          if (compact) tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          addTearDown(tester.view.reset);
          final client = GfApiClient(
            dio: Dio(),
            tokenStorage: MemTokenStorage(),
            baseUrl: 'http://fake.local',
          );
          final library = StickerLibrary(ComposerStickerRepository(client));
          final container = await makeContainer(
            pageRepo: CountingPageRepository(client),
            extraOverrides: [
              stickerLibraryProvider.overrideWithValue(library),
              stickerCollectionProvider.overrideWith(
                (ref) => StickerCollection(
                  ComposerStickerRepository(client),
                  library,
                ),
              ),
            ],
          );
          await tester.pumpWidget(
            app(container, const TopicPage(topicId: 100)),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('参与讨论'));
          await tester.pump();
          final field = find
              .descendant(
                of: find.byType(GfPostComposer),
                matching: find.byType(TextField),
              )
              .first;
          await tester.enterText(field, 'before after');
          final controller = tester.widget<TextField>(field).controller!;
          controller.selection = const TextSelection.collapsed(offset: 7);
          await tester.tap(find.byTooltip('表情库'));
          await tester.pumpAndSettle();
          expect(find.byType(BottomSheet), findsNothing);
          expect(field.hitTestable(), findsOneWidget);
          expect(
            tester.getBottomLeft(field).dy,
            lessThan(tester.getTopLeft(find.byType(StickerPicker)).dy),
          );
          await tester.ensureVisible(_pickerSticker('Smile').last);
          await tester.pumpAndSettle();
          await tester.tap(_pickerSticker('Smile').last);
          await tester.pumpAndSettle();
          await tester.ensureVisible(_pickerSticker('Smile').last);
          await tester.pumpAndSettle();
          await tester.tap(_pickerSticker('Smile').last);
          await tester.pumpAndSettle();
          expect(
            controller.text,
            'before [:sticker:smile:][:sticker:smile:]after',
          );
          // The reply field itself shows both stickers inline.
          expect(
            find.descendant(of: field, matching: find.byType(StickerImage)),
            findsNWidgets(2),
          );
          await tester.drag(find.byType(StickerPicker), const Offset(0, 300));
          await tester.pumpAndSettle();
          // Search starts as an icon in the picker's header.
          await tester.tap(find.byTooltip('搜索全部表情'));
          await tester.pumpAndSettle();
          final search = find.descendant(
            of: find.byType(StickerPicker),
            matching: find.byType(TextField),
          );
          await tester.enterText(search, 'Smile');
          tester.view.viewInsets = FakeViewPadding(bottom: compact ? 180 : 300);
          await tester.pumpAndSettle();
          expect(field.hitTestable(), findsOneWidget);
          expect(find.byType(StickerPicker), findsOneWidget);
          expect(tester.takeException(), isNull);
          tester.view.viewInsets = const FakeViewPadding();
          await tester.tap(find.byTooltip('键盘'));
          await tester.pumpAndSettle();
          expect(find.byType(StickerPicker), findsNothing);
          expect(tester.testTextInput.isVisible, isTrue);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 1));
        },
      );
    }
    testWidgets(
      'reply input keeps its anchor while keyboard and stickers trade places',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final library = StickerLibrary(ComposerStickerRepository(client));
        final container = await makeContainer(
          pageRepo: CountingPageRepository(client),
          extraOverrides: [
            stickerLibraryProvider.overrideWithValue(library),
            stickerCollectionProvider.overrideWith(
              (ref) =>
                  StickerCollection(ComposerStickerRepository(client), library),
            ),
          ],
        );
        await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('参与讨论'));
        await tester.pump();
        final surface = find.byKey(const Key('reply-input-surface'));
        // The identity docks into the input's leading edge, centred on it.
        final identity = find.byKey(const Key('identity-picker'));
        expect(find.descendant(of: surface, matching: identity), findsNothing);
        expect(tester.getSize(identity), const Size.square(44));
        expect(
          tester.getCenter(identity).dx,
          lessThan(tester.getTopLeft(surface).dx),
        );
        expect(
          tester.getTopRight(identity).dx,
          greaterThan(tester.getTopLeft(surface).dx),
        );
        expect(
          tester.getCenter(identity).dy,
          closeTo(tester.getCenter(surface).dy, 1),
        );
        expect(find.byKey(const Key('identity-switch-badge')), findsOneWidget);
        final field = find
            .descendant(
              of: find.byType(GfPostComposer),
              matching: find.byType(TextField),
            )
            .first;
        await tester.enterText(field, 'line one\nline two\nline three');
        // Draft state sits beside send, never above the editor where the
        // composer's top edge could clip it.
        await tester.pump();
        final saveState = find.textContaining('保存');
        expect(saveState, findsOneWidget);
        expect(
          tester.getCenter(saveState).dy,
          closeTo(tester.getCenter(find.widgetWithText(GfButton, '发送')).dy, 1),
        );

        // Frame-by-frame IME animation, as reported through window insets.
        Future<List<double>> keyboard(double from, double to) async {
          final trace = <double>[tester.getBottomLeft(surface).dy];
          for (var frame = 1; frame <= 10; frame++) {
            tester.view.viewInsets = FakeViewPadding(
              bottom: from + (to - from) * frame / 10,
            );
            await tester.pump(const Duration(milliseconds: 16));
            trace.add(tester.getBottomLeft(surface).dy);
          }
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();
          trace.add(tester.getBottomLeft(surface).dy);
          return trace;
        }

        await keyboard(0, 300);
        final anchor = tester.getBottomLeft(surface).dy;
        expect(anchor, lessThan(844 - 300));

        // Switching identity lends focus to a sheet; the keyboard space is
        // kept while it is away and the editor gets focus back.
        await tester.tap(identity);
        await tester.pump();
        final toSheet = await keyboard(300, 0);
        expect(find.byKey(const Key('identity-option-member')), findsOneWidget);
        for (final y in toSheet) {
          expect(y, closeTo(anchor, 3), reason: 'identity sheet opening');
        }
        await tester.tap(find.byKey(const Key('identity-option-member')));
        await tester.pump();
        final fromSheet = await keyboard(0, 300);
        expect(find.byKey(const Key('identity-option-member')), findsNothing);
        expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
        for (final y in fromSheet) {
          expect(y, closeTo(anchor, 3), reason: 'identity sheet closing');
        }
        for (var round = 0; round < 2; round++) {
          await tester.tap(find.byTooltip('表情库'));
          await tester.pump();
          final toStickers = await keyboard(300, 0);
          expect(find.byType(StickerPicker), findsOneWidget);
          for (final y in toStickers) {
            expect(y, closeTo(anchor, 3), reason: 'keyboard → stickers');
          }
          expect(tester.widget<TextField>(field).maxLines, 4);
          await tester.tap(find.byTooltip('键盘'));
          await tester.pump();
          final toKeyboard = await keyboard(0, 300);
          expect(find.byType(StickerPicker), findsNothing);
          for (final y in toKeyboard) {
            expect(y, closeTo(anchor, 3), reason: 'stickers → keyboard');
          }
        }
        expect(
          tester.widget<TextField>(field).controller!.text,
          'line one\nline two\nline three',
        );
        // Dismissing the keyboard lowers the editor in one direction only.
        final dismissal = await keyboard(300, 0);
        for (var i = 1; i < dismissal.length; i++) {
          expect(dismissal[i], greaterThanOrEqualTo(dismissal[i - 1] - 0.5));
        }
        tester.view.viewInsets = const FakeViewPadding();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );
    testWidgets('sticker caret follows removal of the reply target', (
      tester,
    ) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final repository = ComposerStickerRepository(client);
      final library = StickerLibrary(repository);
      addTearDown(library.dispose);
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        extraOverrides: [
          stickerLibraryProvider.overrideWithValue(library),
          stickerCollectionProvider.overrideWith(
            (ref) => StickerCollection(repository, library),
          ),
        ],
      );
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('回复').first);
      await tester.tap(find.byTooltip('回复').first);
      await tester.pumpAndSettle();
      final composer = tester.widget<GfPostComposer>(
        find.byType(GfPostComposer),
      );
      final controller = composer.controller;
      controller.value = TextEditingValue(
        text: '${controller.text}before after',
        selection: const TextSelection.collapsed(offset: 8),
      );
      await tester.tap(find.byTooltip('表情库'));
      await tester.pumpAndSettle();
      final close = MaterialLocalizations.of(
        tester.element(find.byType(GfPostComposer)),
      ).closeButtonTooltip;
      await tester.tap(
        find
            .descendant(
              of: find.byType(GfPostComposer),
              matching: find.byTooltip(close),
            )
            .first,
      );
      await tester.pumpAndSettle();
      final caret = controller.selection.baseOffset;
      final before = controller.text;
      await tester.ensureVisible(_pickerSticker('Smile').last);
      await tester.pumpAndSettle();
      await tester.tap(_pickerSticker('Smile').last);
      await tester.pumpAndSettle();
      expect(
        controller.text,
        before.replaceRange(caret, caret, '[:sticker:smile:]'),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets(
      'reply captcha challenge preserves the draft and can be completed',
      (tester) async {
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final posts = ReplyCaptchaPostRepository(client);
        final container = await makeContainer(
          currentUserId: 1,
          extraOverrides: [apiClientProvider.overrideWithValue(client)],
          pageRepo: CountingPageRepository(client),
          postRepo: posts,
          authRepo: ReplyCaptchaAuthRepository(client),
        );
        await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byTooltip('回复').first);
        await tester.tap(find.byTooltip('回复').first);
        await tester.pump();
        final field = find
            .descendant(
              of: find.byType(GfPostComposer),
              matching: find.byType(TextField),
            )
            .first;
        await tester.enterText(field, 'Keep my reply');
        await tester.tap(find.text('发送'));
        await tester.pumpAndSettle();
        expect(posts.attempts, 1);
        expect(find.byKey(const Key('reply-captcha')), findsOneWidget);
        expect(find.byType(GfCaptchaImage), findsOneWidget);
        expect(
          tester
              .widget<GfPostComposer>(find.byType(GfPostComposer))
              .controller
              .text,
          'Keep my reply',
        );
        await tester.enterText(find.byKey(const Key('reply-captcha')), 'ABCD');
        await tester.tap(find.text('发送'));
        await tester.pumpAndSettle();
        expect(posts.lastContent, 'Keep my reply');
        expect(posts.attempts, 2);
        expect(find.byType(GfPostComposer), findsNothing);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 600));
      },
    );

    testWidgets('点击帖子回复后展开编辑器并自动聚焦', (tester) async {
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: pageRepo);
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();

      expect(find.byType(GfPostComposer), findsNothing);
      await tester.ensureVisible(find.byTooltip('回复').first);
      await tester.tap(find.byTooltip('回复').first);
      await tester.pump();

      final Finder composer = find.byType(GfPostComposer);
      final Finder replyField = find.descendant(
        of: composer,
        matching: find.byType(TextField),
      );
      expect(composer, findsOneWidget);
      expect(replyField, findsOneWidget);
      final TextField textField = tester.widget<TextField>(replyField);
      expect(textField.focusNode, isNotNull);
      expect(textField.focusNode!.hasFocus, isTrue);
      expect(textField.controller!.text, '@bob ');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });
  });

  group('评论排序', () {
    testWidgets('sort controls fit 320px and enlarged English text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final container = await makeContainer(
        pageRepo: RedesignPageRepository(
          client,
          topicPayload: topicDetailPayloadJson(),
        ),
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: const TopicPage(topicId: 100),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets(
      'author scan is bounded and never claims empty while windows remain',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final topics = LongOpScanTopicRepository(client);
        final container = await makeContainer(
          pageRepo: RedesignPageRepository(
            client,
            topicPayload: pagedTopicPayloadJson(),
          ),
          topicRepo: topics,
        );
        await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
        await tester.pumpAndSettle();
        final beforeScan = topics.calls;
        await tester.tap(find.text('只看楼主'));
        await tester.pumpAndSettle();
        expect(topics.calls - beforeScan, lessThanOrEqualTo(5));
        expect(find.text('楼主还没有回复'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 600));
      },
    );

    testWidgets('倒序胶囊读取尾窗并按楼层倒序', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final RedesignPageRepository repo = RedesignPageRepository(
        client,
        topicPayload: topicDetailPayloadJson(),
      );
      final WindowTopicRepository windowRepo = WindowTopicRepository(client);
      final ProviderContainer container = await makeContainer(
        pageRepo: repo,
        topicRepo: windowRepo,
      );
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();

      container
          .read(commentViewModeProvider.notifier)
          .setMode(CommentViewMode.flat);
      await tester.pumpAndSettle();

      // 正序:二楼在三楼之上。
      expect(
        tester.getTopLeft(find.text('独立回复')).dy,
        lessThan(tester.getTopLeft(find.text('嵌套回复')).dy),
      );
      final int fetchesBefore = repo.paths.length;

      await tester.tap(find.text('倒序'));
      await tester.pumpAndSettle();

      // 倒序:三楼位于二楼之上,并请求了尾窗。
      expect(
        tester.getTopLeft(find.text('嵌套回复')).dy,
        lessThan(tester.getTopLeft(find.text('独立回复')).dy),
      );
      expect(repo.paths.length, fetchesBefore);
      expect(windowRepo.beforeCursors.last, 0x7fffffffffffffff);

      await tester.tap(find.text('正序'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('独立回复')).dy,
        lessThan(tester.getTopLeft(find.text('嵌套回复')).dy),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('只看楼主过滤他人回复,无楼主回复时展示空态', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final RedesignPageRepository repo = RedesignPageRepository(
        client,
        topicPayload: topicDetailPayloadJson(),
      );
      final ProviderContainer container = await makeContainer(pageRepo: repo);
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('只看楼主'));
      await tester.pumpAndSettle();

      expect(find.text('楼主还没有回复'), findsOneWidget);
      expect(find.text('独立回复'), findsNothing);
      expect(find.text('嵌套回复'), findsNothing);

      // 切回正序恢复全部楼层。
      await tester.tap(find.text('正序'));
      await tester.pumpAndSettle();
      expect(find.text('独立回复'), findsOneWidget);
      expect(find.text('嵌套回复'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('只看楼主直接过滤已加载窗口中的楼主回复', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final RedesignPageRepository repo = RedesignPageRepository(
        client,
        topicPayload: opReplyTopicPayloadJson(),
      );
      final ProviderContainer container = await makeContainer(pageRepo: repo);
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();
      final int fetchesBefore = repo.paths.length;

      await tester.tap(find.text('只看楼主'));
      await tester.pumpAndSettle();

      // 三楼是楼主回复:直接过滤显示,他人二楼消失,且未发起窗口请求。
      expect(find.text('嵌套回复'), findsOneWidget);
      expect(find.text('独立回复'), findsNothing);
      expect(repo.paths.length, fetchesBefore);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('只看楼主自动扫描窗口直到出现楼主回复', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final OpScanTopicRepository topicRepo = OpScanTopicRepository(client);
      final ProviderContainer container = await makeContainer(
        pageRepo: PagedTopicPageRepository(client),
        topicRepo: topicRepo,
      );
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();

      expect(find.text('二楼内容'), findsOneWidget);

      await tester.tap(find.text('只看楼主'));
      await tester.pumpAndSettle();

      // 自动扫描用 after=2 拉取窗口,楼主三楼回复出现,他人二楼被过滤。
      expect(topicRepo.cursors, [2]);
      expect(find.text('楼主在第三楼的回复'), findsOneWidget);
      expect(find.text('二楼内容'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });
    testWidgets('只看楼主向前扫尽后继续反向扫描更早楼层', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final BidirectionalScanTopicRepository topicRepo =
          BidirectionalScanTopicRepository(client);
      final ProviderContainer container = await makeContainer(
        pageRepo: MidWindowTopicPageRepository(client),
        topicRepo: topicRepo,
      );
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();

      expect(find.text('中间窗口的三楼'), findsOneWidget);

      await tester.tap(find.text('只看楼主'));
      await tester.pumpAndSettle();

      // 先向后扫尽(after 游标),未命中再经 before 游标反向扫描命中楼主回复;
      // 空态不得出现,他人楼层全部被过滤。
      expect(topicRepo.calls, <String>['after:3', 'before:3']);
      expect(find.text('楼主在第二楼的回复'), findsOneWidget);
      expect(find.text('中间窗口的三楼'), findsNothing);
      expect(find.text('别人的四楼'), findsNothing);
      expect(find.text('楼主还没有回复'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });
  });

  group('搜索分页', () {
    testWidgets('加载更多调用 page+1 并追加结果', (tester) async {
      final topicRepo = PagingTopicRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(
        pageRepo: pageRepo,
        topicRepo: topicRepo,
      );
      await tester.pumpWidget(app(container, const SearchPage()));
      await tester.pumpAndSettle();

      // 输入关键词并搜索。
      await tester.enterText(find.byType(TextField), 'flutter');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('结果-第一页'), findsOneWidget);
      // The short first page fills the viewport without a manual click.

      expect(topicRepo.searchPages, [1, 2], reason: '加载更多应调用 search(page+1)');
      expect(find.text('结果-第一页'), findsOneWidget);
      expect(find.text('结果-第二页'), findsOneWidget, reason: '第二页结果应追加到列表');
    });

    testWidgets('全部范围同时展示帖子、用户与分类，并使用复数 scope', (tester) async {
      final topicRepo = AggregateSearchRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(
        pageRepo: pageRepo,
        topicRepo: topicRepo,
      );
      await tester.pumpWidget(app(container, const SearchPage()));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '同济');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(topicRepo.scopes, <String>['']);
      expect(find.text('聚合帖子结果'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('@bob'), findsOneWidget);
      // Results are built per row; reveal the later category section first.
      await tester.scrollUntilVisible(
        find.text('开发'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('开发'), findsOneWidget);

      await tester.tap(find.text('用户').first);
      await tester.pumpAndSettle();
      expect(topicRepo.scopes.last, 'users');
      await tester.tap(find.byTooltip('清空搜索'));
      await tester.pumpAndSettle();
      expect(find.text('聚合帖子结果'), findsNothing);
      await tester.enterText(find.byType(TextField), '新查询');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(topicRepo.scopes.last, '');
    });
  });

  testWidgets(
    'account closure still clears writing and signs out when chat cleanup fails',
    (tester) async {
      final storage = MemTokenStorage()..write('token');
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {'code': 0, 'result': null},
                ),
              );
            },
          ),
        );
      final client = GfApiClient(
        dio: dio,
        tokenStorage: storage,
        baseUrl: 'http://fake.local',
      );
      final writing = RecordingWritingCleanup();
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        currentUserId: 1,
        tokenStorage: storage,
        extraOverrides: [
          contentRepositoryProvider.overrideWithValue(
            ContentRepository(client),
          ),
          chatDraftStoreProvider.overrideWithValue(FailingChatDraftCleanup()),
          writingStoreProvider.overrideWithValue(writing),
        ],
      );
      final router = GoRouter(
        initialLocation: '/settings',
        routes: [
          GoRoute(
            path: '/settings',
            builder: (_, _) => const SettingsPage(initialSection: 'account'),
          ),
          GoRoute(
            path: '/login',
            builder: (_, _) => const Scaffold(body: Text('signed-out')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings-close-account')),
        250,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('settings-detail')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const Key('settings-close-account'))),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('注销账号'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'password');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, '注销账号'));
      await tester.pumpAndSettle();
      expect(writing.scopes, hasLength(1));
      expect(await storage.read(), isNull);
      expect(find.text('signed-out'), findsOneWidget);
    },
  );

  group('私信列表', () {
    testWidgets(
      'local draft waits for server conversation and initial history',
      (tester) async {
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final pages = DelayedPageRepository(client);
        final chats = InitialHistoryChatRepository(client);
        final container = await makeContainer(
          pageRepo: pages,
          chatRepo: chats,
          currentUserId: 1,
        );
        final server = parsePageProps<MessagesPageProps>(
          parsePayload(messagesPayloadJson()),
        )!.conversations.first;
        final draftPeer = ChatItemPayload(
          id: 0,
          peerId: server.peerId,
          peerUsername: server.peerUsername,
          peerAvatar: '',
          convId: 0,
          lastMsg: '',
          lastMsgTime: '',
          unreadCount: 0,
          peerUrl: server.peerUrl,
        );
        final drafts = container.read(chatDraftsProvider);
        drafts.update(draftPeer, const TextEditingValue(text: '等待解析的草稿'));
        await drafts.flush();
        await tester.pumpWidget(app(container, const MessagesPage()));
        await tester.pump();
        final row = find.byType(GfConversationRow);
        expect(find.text('草稿 · 等待解析的草稿'), findsOneWidget);
        expect(tester.widget<GfConversationRow>(row).onTap, isNull);
        pages.complete(messagesPayloadJson());
        await tester.pumpAndSettle();
        await tester.tap(find.text('草稿 · 等待解析的草稿'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(
          tester.widget<GfChatInput>(find.byType(GfChatInput)).canSend,
          isFalse,
        );
        expect(chats.sent, isEmpty);
        chats.initial.complete(
          ChatMessagesResponse(
            list: [
              makeChatMessage(42).copyWith(content: '等待解析的草稿', isSelf: true),
            ],
            hasMoreBefore: false,
            hasMoreAfter: false,
            nextBeforeId: 0,
            latestId: 42,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<GfChatInput>(find.byType(GfChatInput)).canSend,
          isTrue,
        );
        await tester.tap(find.byTooltip('发送'));
        await tester.pumpAndSettle();
        expect(chats.sent, [(server.peerId, '等待解析的草稿')]);
        expect(
          find.text('等待解析的草稿'),
          findsNWidgets(2),
          reason:
              'An identical historical message cannot acknowledge the new send',
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'acknowledgement after leaving still clears the submitted draft',
      (tester) async {
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final chats = DelayedChatRepository(client);
        final container = await makeContainer(
          pageRepo: CountingPageRepository(client),
          chatRepo: chats,
          currentUserId: 1,
        );
        await tester.pumpWidget(
          app(
            container,
            const MessagesPage(targetUserId: 4, targetUsername: 'Dave'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '等待发送结果');
        await tester.pump();
        await tester.tap(find.byTooltip('发送'));
        await tester.pump();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '等待发送结果',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        chats.acknowledgement.complete(9);
        await tester.pumpAndSettle();
        await container.read(chatDraftsProvider).flush();
        expect(container.read(chatDraftsProvider).items, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'switching accounts hides the previous private draft and input',
      (tester) async {
        var scope = 'site:1';
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final container = await makeContainer(
          pageRepo: CountingPageRepository(client),
          chatRepo: RecordingChatRepository(client),
          extraOverrides: [
            writingScopeProvider.overrideWith((ref) async {
              ref.watch(offlineCacheEpochProvider);
              return scope;
            }),
          ],
        );
        await tester.pumpWidget(
          app(
            container,
            const MessagesPage(targetUserId: 2, targetUsername: 'Bob'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '账号 A 的私密草稿');
        await tester.pump(const Duration(seconds: 1));
        await container.read(chatDraftsProvider).flush();
        scope = 'site:2';
        container.read(offlineCacheEpochProvider.notifier).invalidate();
        await tester.pumpAndSettle();
        expect(find.textContaining('账号 A 的私密草稿'), findsNothing);
        expect(container.read(chatDraftsProvider).items, isEmpty);
        expect(
          (await ChatDraftStore().read('site:1')).single.value.text,
          '账号 A 的私密草稿',
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'successful send clears the composer and persisted conversation draft',
      (tester) async {
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final container = await makeContainer(
          pageRepo: CountingPageRepository(client),
          chatRepo: RecordingChatRepository(client),
          currentUserId: 1,
        );
        await tester.pumpWidget(
          app(
            container,
            const MessagesPage(targetUserId: 4, targetUsername: 'Dave'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '成功后清除');
        await container.read(chatDraftsProvider).flush();
        await tester.pump();
        await tester.tap(find.byTooltip('发送'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty,
        );
        await container.read(chatDraftsProvider).flush();
        expect(container.read(chatDraftsProvider).items, isEmpty);
        expect(
          await ChatDraftStore().read(
            await container.read(writingScopeProvider.future),
          ),
          isEmpty,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'unsent conversation text and selection survive leaving and returning',
      (tester) async {
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final container = await makeContainer(
          pageRepo: CountingPageRepository(client),
          chatRepo: RecordingChatRepository(client),
          currentUserId: 1,
          extraOverrides: [
            stickerLibraryProvider.overrideWithValue(
              StickerLibrary(EmptyStickerRepository(client)),
            ),
          ],
        );
        await tester.pumpWidget(
          app(
            container,
            const MessagesPage(targetUserId: 4, targetUsername: 'Dave'),
          ),
        );
        await tester.pumpAndSettle();
        final controller = tester
            .widget<TextField>(find.byType(TextField))
            .controller!;
        controller.value = const TextEditingValue(
          text: '还没写完的私信',
          selection: TextSelection(baseOffset: 2, extentOffset: 5),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(app(container, const MessagesPage()));
        await tester.pumpAndSettle();
        expect(find.text('草稿 · 还没写完的私信'), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          app(
            container,
            const MessagesPage(targetUserId: 4, targetUsername: 'Dave'),
          ),
        );
        await tester.pumpAndSettle();
        final restored = tester
            .widget<TextField>(find.byType(TextField))
            .controller!
            .value;
        expect(restored.text, '还没写完的私信');
        expect(
          restored.selection,
          const TextSelection(baseOffset: 2, extentOffset: 5),
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
    testWidgets('发送失败保留消息气泡并可重试且保留下一条输入', (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final chats = RetryChatRepository(client);
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        chatRepo: chats,
      );
      await tester.pumpWidget(app(container, const MessagesPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('新私信'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dave'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '不能丢失的消息');
      await tester.pump();
      await tester.tap(find.byTooltip('发送'));
      await tester.pumpAndSettle();
      expect(find.text('不能丢失的消息'), findsNWidgets(2));
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '不能丢失的消息',
      );
      final pending = tester.widget<GfMessageBubble>(
        find.byType(GfMessageBubble).last,
      );
      expect(pending.selectable, isTrue);
      expect(pending.copyMessageLabel, '复制整条消息');
      expect(
        find.descendant(
          of: find.byType(GfMessageBubble).last,
          matching: find.byType(MessageContent),
        ),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), '正在写下一条');
      chats.fail = false;
      await tester.tap(find.text('重新发送'));
      await tester.pumpAndSettle();
      expect(chats.sent, [(4, '不能丢失的消息'), (4, '不能丢失的消息')]);
      expect(find.text('正在写下一条'), findsOneWidget);
      expect(find.text('已发送'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
    testWidgets('新私信弹层可渲染并搜索用户', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: pageRepo);
      await tester.pumpWidget(app(container, const MessagesPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('新私信'));
      await tester.pumpAndSettle();

      expect(find.text('新私信'), findsOneWidget);
      expect(find.text('Bob'), findsOneWidget);
      expect(find.text('@bob'), findsOneWidget);
      // Shared sheets own the sole visual handle; content must not draw a
      // second legacy handle above its title/search field.
      final handles = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Container &&
              widget.constraints?.maxHeight == 5 &&
              (widget.constraints?.maxWidth == 32 ||
                  widget.constraints?.maxWidth == 36),
        ),
      );
      expect(handles, findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byType(TextField).last, 'bob');
      await tester.pumpAndSettle();
      expect(find.text('Bob'), findsOneWidget);

      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('选择新用户不发空消息，首条真实消息才建立会话', (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final chatRepo = RecordingChatRepository(client);
      final pageRepo = CountingPageRepository(client);
      final container = await makeContainer(
        pageRepo: pageRepo,
        chatRepo: chatRepo,
      );
      await tester.pumpWidget(app(container, const MessagesPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('新私信'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dave'));
      await tester.pumpAndSettle();

      expect(chatRepo.sent, isEmpty, reason: '选联系人时不应向后端发送空消息');
      expect(find.text('开始聊天'), findsOneWidget);
      expect(find.text('给 Dave 发出第一条消息。'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(GfAppBar), matching: find.text('Dave')),
        findsOneWidget,
        reason: 'Pushing the selected contact must preserve their nickname',
      );

      await tester.enterText(find.byType(TextField), '你好');
      await tester.pump();
      await tester.tap(find.byTooltip('发送'));
      await tester.pumpAndSettle();
      expect(chatRepo.sent, <(int, String)>[(4, '你好')]);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('会话搜索同时过滤用户名和消息预览', (tester) async {
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: pageRepo);
      await tester.pumpWidget(app(container, const MessagesPage()));
      await tester.pumpAndSettle();

      expect(find.text('bob'), findsOneWidget);
      expect(find.text('carol'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '樱花');
      await tester.pumpAndSettle();

      expect(find.text('bob'), findsNothing);
      expect(find.text('carol'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('重复轮询不重复写缓存或上报已读', (tester) async {
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final PollingChatRepository chatRepo = PollingChatRepository(
        client,
        messages: <ChatMessagePayload>[makeChatMessage(101)],
      );
      final RecordingChatCache chatCache = RecordingChatCache();
      final ProviderContainer container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        chatRepo: chatRepo,
        chatCache: chatCache,
      );
      await tester.pumpWidget(app(container, const MessagesPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('bob'));
      await tester.pumpAndSettle();

      expect(chatRepo.afterCalls, 1);
      expect(chatRepo.markReadCalls, 0);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(chatRepo.visibleReadBatches, [
        [101],
      ]);
      expect(chatCache.putMessageCalls, 1);
      expect(chatCache.storedMessageIds, <List<int>>[
        <int>[101],
      ]);
      expect(find.byIcon(Icons.more_horiz), findsNothing);

      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();

      expect(chatRepo.afterCalls, 2);
      expect(chatRepo.markReadCalls, 0);
      expect(chatRepo.visibleReadBatches, [
        [101],
      ]);
      expect(chatCache.putMessageCalls, 1);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('历史消息加载失败后清理 loading 状态并允许重试', (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final PollingChatRepository chatRepo = PollingChatRepository(
        client,
        messages: List<ChatMessagePayload>.generate(
          40,
          (int index) => makeChatMessage(100 + index),
        ),
        hasMoreBefore: true,
        failOlder: true,
      );
      final ProviderContainer container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        chatRepo: chatRepo,
      );
      await tester.pumpWidget(app(container, const MessagesPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('bob'));
      await tester.pumpAndSettle();
      final Finder messageList = find.byType(ListView).last;

      await tester.fling(messageList, const Offset(0, 3000), 3000);
      await tester.pumpAndSettle();
      final int callsAfterFailure = chatRepo.beforeCalls;
      expect(callsAfterFailure, greaterThanOrEqualTo(1));
      expect(tester.takeException(), isNull);
      expect(find.byType(GfLoadingIndicator), findsNothing);

      await tester.drag(messageList, const Offset(0, -160));
      await tester.pumpAndSettle();
      await tester.drag(messageList, const Offset(0, 240));
      await tester.pumpAndSettle();
      expect(chatRepo.beforeCalls, greaterThan(callsAfterFailure));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('话题分页', () {
    testWidgets('floor selection loads the corresponding server window', (
      tester,
    ) async {
      final repo = JumpingTopicPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: repo);
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();
      tester
          .widget<GfFloatingControls>(find.byType(GfFloatingControls))
          .onFloorTap!();
      await tester.pumpAndSettle();
      tester
          .widget<GfPostPositionRail>(find.byType(GfPostPositionRail))
          .onSelect(2);
      await tester.pumpAndSettle();
      expect(repo.paths.last, '/p/post/100/2');
      expect(find.text('锚定窗口中的二楼回复'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('same topic route reacts to a new reply anchor', (
      tester,
    ) async {
      final repo = JumpingTopicPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: repo);
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        app(container, const TopicPage(topicId: 100, initialPostNo: 2)),
      );
      await tester.pumpAndSettle();
      expect(repo.paths.last, '/p/post/100/2');
      expect(find.text('锚定窗口中的二楼回复'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets(
      'anchored window loads earlier posts without duplicating replies',
      (tester) async {
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final repo = WindowTopicRepository(client);
        final container = await makeContainer(
          pageRepo: AnchoredTopicPageRepository(client),
          topicRepo: repo,
        );
        await tester.pumpWidget(
          app(container, const TopicPage(topicId: 100, initialPostNo: 2)),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('加载更早回复'));
        await tester.pumpAndSettle();
        expect(repo.beforeCursors, [2]);
        expect(find.text('载入的首帖全文'), findsOneWidget);
        expect(find.text('锚定窗口中的二楼回复'), findsOneWidget);
        expect(find.text('重复的二楼'), findsNothing);
        expect(find.text('加载更早回复'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 600));
      },
    );

    testWidgets('锚定窗口不把第一条回复误作主帖', (tester) async {
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final ProviderContainer container = await makeContainer(
        pageRepo: AnchoredTopicPageRepository(client),
      );
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();

      expect(find.text('服务端提供的主帖摘要'), findsOneWidget);
      expect(find.text('锚定窗口中的二楼回复'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });
    testWidgets('加载更多用服务端 cursor 续拉并去重追加', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final WindowTopicRepository topicRepo = WindowTopicRepository(client);
      final ProviderContainer container = await makeContainer(
        pageRepo: PagedTopicPageRepository(client),
        topicRepo: topicRepo,
      );
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();

      expect(find.text('二楼内容'), findsOneWidget);

      expect(topicRepo.cursors, <int?>[2, 4]);
      expect(find.text('三楼内容'), findsOneWidget);
      expect(find.text('四楼内容'), findsOneWidget);

      expect(topicRepo.cursors, <int?>[2, 4]);
      expect(find.text('四楼内容'), findsOneWidget);
      expect(find.text('五楼内容'), findsOneWidget);
      expect(find.text('加载更多'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });
  });

  testWidgets('服务端返回空窗口时立即终止加载更多', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final GfApiClient client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final EmptyWindowTopicRepository topicRepo = EmptyWindowTopicRepository(
      client,
    );
    final ProviderContainer container = await makeContainer(
      pageRepo: PagedTopicPageRepository(client),
      topicRepo: topicRepo,
    );
    await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
    await tester.pumpAndSettle();

    expect(topicRepo.cursors, <int?>[2]);
    expect(find.text('加载更多'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('服务端游标未前进时追加本次内容后终止加载更多', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final GfApiClient client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final StalledWindowTopicRepository topicRepo = StalledWindowTopicRepository(
      client,
    );
    final ProviderContainer container = await makeContainer(
      pageRepo: PagedTopicPageRepository(client),
      topicRepo: topicRepo,
    );
    await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
    await tester.pumpAndSettle();

    expect(topicRepo.cursors, <int?>[2]);
    expect(find.text('停滞游标返回的内容'), findsOneWidget);
    expect(find.text('加载更多'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  group('草稿导航', () {
    testWidgets('草稿条目忽略服务端外部 URL 并进入内部编辑路由', (tester) async {
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final ProviderContainer container = await makeContainer(
        pageRepo: DraftsPageRepository(
          client,
          editUrl: 'https://unexpected.invalid/publish?id=999',
        ),
      );
      final GoRouter router = GoRouter(
        initialLocation: '/drafts',
        routes: <RouteBase>[
          GoRoute(path: '/drafts', builder: (_, _) => const DraftsPage()),
          GoRoute(
            path: '/publish',
            builder: (BuildContext context, GoRouterState state) => Scaffold(
              body: Center(
                child: Text('publish-${state.uri.queryParameters['id']}'),
              ),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('受控草稿'));
      await tester.pumpAndSettle();

      expect(router.state.uri.toString(), '/publish?id=42');
      expect(find.text('publish-42'), findsOneWidget);
    });
  });

  testWidgets(
    'pushed conversation preserves mounted Messages root registration',
    (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        chatRepo: RecordingChatRepository(client),
      );
      final registry = container.read(tabScrollRegistryProvider);
      final root = _RootScrollController();
      registry.register(GfShellDestination.messages, root);
      await tester.pumpWidget(
        app(
          container,
          const MessagesPage(targetUserId: 2, targetUsername: 'bob'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await registry.scrollToTop(GfShellDestination.messages);
      expect(root.calls, 1);
    },
  );

  group('个人主页发私信', () {
    test('messageUrl 正确解码 Go QueryEscape 的空格', () {
      final Uri uri = Uri.parse(
        '/messages?userId=4&username=Bob+Smith&avatar=',
      );

      expect(uri.queryParameters['username'], 'Bob Smith');
    });

    testWidgets('按 messageUrl 打开目标会话且返回原用户主页', (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final pageRepo = CountingPageRepository(client);
      final chatRepo = RecordingChatRepository(client);
      final container = await makeContainer(
        pageRepo: pageRepo,
        chatRepo: chatRepo,
      );
      final GoRouter router = profileRouter(initialLocation: '/u/2');

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();

      expect(find.text('Bob'), findsOneWidget);
      await tester.tap(find.byTooltip('新私信'));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/messages');
      expect(router.state.uri.queryParameters['userId'], '2');
      expect(
        find.descendant(of: find.byType(GfAppBar), matching: find.text('bob')),
        findsOneWidget,
      );
      expect(find.text('开始聊天'), findsOneWidget);
      expect(router.canPop(), isTrue);

      router.pop();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/u/2');
      expect(find.text('Bob'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  testWidgets('轮询发现新会话后立即加载对方消息', (tester) async {
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemTokenStorage(),
      baseUrl: 'http://fake.local',
    );
    final pageRepo = ActivatingConversationPageRepository(client);
    final chatRepo = IncomingChatRepository(client);
    final container = await makeContainer(
      pageRepo: pageRepo,
      chatRepo: chatRepo,
    );

    await tester.pumpWidget(
      app(
        container,
        const MessagesPage(targetUserId: 2, targetUsername: 'Bob'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('开始聊天'), findsOneWidget);
    expect(chatRepo.fetchedConvIds, isEmpty);
    expect(find.byType(GfConversationRow), findsNothing);

    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();

    expect(pageRepo.messagesFetches, greaterThanOrEqualTo(2));
    expect(chatRepo.fetchedConvIds, contains(9));
    expect(find.text('刚刚发来的消息'), findsOneWidget);
    final resolvedFetches = pageRepo.messagesFetches;
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(
      pageRepo.messagesFetches,
      resolvedFetches,
      reason:
          'The hidden directory stops polling once the conversation resolves',
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('个人主页错误态', () {
    testWidgets('未登录时仍展示登录与设置入口', (tester) async {
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: pageRepo);
      final GoRouter router = profileRouter(initialLocation: '/profile');

      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();

      expect(find.text('未登录'), findsOneWidget);
      expect(find.text('登录'), findsOneWidget);
      expect(find.text('设置'), findsOneWidget);
    });

    testWidgets('未登录时登录入口可导航', (tester) async {
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(pageRepo: pageRepo);
      final GoRouter router = profileRouter(initialLocation: '/profile');

      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();

      await tester.tap(find.text('登录'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/login');
      expect(find.text('login-page'), findsOneWidget);
    });

    testWidgets('资料请求失败时设置入口仍可导航', (tester) async {
      final pageRepo = ErroringProfilePageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(
        pageRepo: pageRepo,
        currentUserId: 1,
      );
      final GoRouter router = profileRouter(initialLocation: '/profile');

      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();

      expect(find.textContaining('profile request failed'), findsOneWidget);
      expect(find.text('登录'), findsNothing);
      expect(find.text('设置'), findsOneWidget);

      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/settings');
      expect(find.text('settings-page'), findsOneWidget);
    });
  });

  group('通知筛选', () {
    testWidgets('all/unread 切换触发重新请求(filter 参数变化)', (tester) async {
      final notifRepo = FilteringNotificationRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final container = await makeContainer(
        pageRepo: pageRepo,
        notifRepo: notifRepo,
      );
      await tester.pumpWidget(app(container, const NotificationsPage()));
      await tester.pumpAndSettle();

      expect(notifRepo.filters, ['all']);
      expect(find.textContaining('全部通知'), findsOneWidget);

      // 切到"未读"。
      await tester.tap(find.text('未读'));
      await tester.pumpAndSettle();

      expect(notifRepo.filters, [
        'all',
        'unread',
      ], reason: '切换 tab 应以 filter=unread 重新请求');
      expect(find.textContaining('未读通知'), findsOneWidget);
    });
  });

  group('设置页加载与导航', () {
    testWidgets(
      'email edits refresh verified and pending targets and fence stale status',
      (tester) async {
        tester.view.physicalSize = const Size(600, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final client = GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final auth = _ChangingEmailAuthRepository(client);
        final container = await makeContainer(
          pageRepo: CountingPageRepository(client),
          authRepo: auth,
          userRepo: EmailChangeUserRepository(
            client,
            onChanged: (email) {
              auth.pending = null;
              auth.status = ActivationStatus(
                currentEmail: 'alice@example.com',
                pendingEmail: email,
                targetEmail: email,
                targetKind: 'pending',
                state: 'ready',
                remainingToday: 3,
                dailyLimit: 3,
                retryAfterSeconds: 0,
              );
            },
          ),
        );
        await tester.pumpWidget(
          app(container, const SettingsPage(initialSection: 'account')),
        );
        await tester.pumpAndSettle();
        final l = AppLocalizations.of(
          tester.element(find.byType(SettingsPage)),
        );
        expect(find.text(l.activationStatusVerified), findsOneWidget);
        Future<void> change(String email) async {
          await tester.ensureVisible(find.text('alice@example.com'));
          await tester.tap(find.text('alice@example.com'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          await tester.enterText(find.byType(TextField).at(0), email);
          await tester.enterText(find.byType(TextField).at(1), 'password');
          await tester.tap(find.text(l.commonSave));
          await tester.pumpAndSettle();
        }

        await change('first@example.test');
        expect(
          find.text(l.activationStatusTarget('first@example.test')),
          findsOneWidget,
        );
        expect(find.text(l.activationStatusVerified), findsNothing);
        final stale = Completer<ActivationStatus>();
        final oldStatus = auth.status;
        auth.pending = stale;
        await tester.ensureVisible(find.text(l.activationStatusRefresh));
        await tester.tap(find.text(l.activationStatusRefresh));
        await tester.pump();
        await change('second@example.test');
        expect(
          find.text(l.activationStatusTarget('second@example.test')),
          findsOneWidget,
        );
        stale.complete(oldStatus);
        await tester.pumpAndSettle();
        expect(
          find.text(l.activationStatusTarget('second@example.test')),
          findsOneWidget,
        );
        expect(find.textContaining('first@example.test'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    for (final language in ['zh', 'en', 'ja', 'de']) {
      testWidgets(
        'email change success shows localized inbox guidance ($language)',
        (tester) async {
          final client = GfApiClient(
            dio: Dio(),
            tokenStorage: MemTokenStorage(),
            baseUrl: 'http://fake.local',
          );
          final container = await makeContainer(
            pageRepo: CountingPageRepository(client),
            userRepo: EmailChangeUserRepository(client),
          );
          await tester.pumpWidget(
            app(
              container,
              const SettingsPage(initialSection: 'account'),
              locale: Locale(language),
            ),
          );
          await tester.pumpAndSettle();
          final l10n = AppLocalizations.of(
            tester.element(find.byType(SettingsPage)),
          );
          await tester.tap(find.text('alice@example.com'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byType(TextField).at(0),
            'new@example.com',
          );
          await tester.enterText(find.byType(TextField).at(1), 'password');
          await tester.tap(find.text(l10n.commonSave));
          await tester.pumpAndSettle();
          expect(find.text(l10n.settingsEmailChangeStaged), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('failed email change does not show a success notice', (
      tester,
    ) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        userRepo: EmailChangeUserRepository(client, fail: true),
      );
      await tester.pumpWidget(
        app(container, const SettingsPage(initialSection: 'account')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('alice@example.com'));
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(
        tester.element(find.byType(SettingsPage)),
      );
      await tester.enterText(find.byType(TextField).at(0), 'new@example.com');
      await tester.enterText(find.byType(TextField).at(1), 'password');
      await tester.tap(find.text(l10n.commonSave));
      await tester.pumpAndSettle();
      expect(find.text(l10n.settingsEmailChangeStaged), findsNothing);
      expect(find.byType(TextField), findsNWidgets(2));
    });

    testWidgets(
      'username edits use the account endpoint and retain a rejected value for retry',
      (tester) async {
        final writes = <Map<String, dynamic>>[];
        final dio = Dio()
          ..interceptors.add(
            InterceptorsWrapper(
              onRequest: (options, handler) {
                if (options.path == '/api/set-user-name') {
                  writes.add(Map<String, dynamic>.from(options.data as Map));
                  if (writes.length == 1) {
                    handler.reject(
                      DioException(
                        requestOptions: options,
                        message: 'Name unavailable',
                      ),
                    );
                    return;
                  }
                }
                handler.resolve(
                  Response(
                    requestOptions: options,
                    statusCode: 200,
                    data: {
                      'code': 0,
                      'result': options.path.contains('session') ? [] : null,
                    },
                  ),
                );
              },
            ),
          );
        final client = GfApiClient(
          dio: dio,
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        );
        final pages = DelayedPageRepository(client);
        final container = await makeContainer(
          pageRepo: pages,
          userRepo: UserRepository(client),
        );
        await tester.pumpWidget(
          app(container, const SettingsPage(initialSection: 'account')),
        );
        pages.complete(settingsPayloadJson());
        await tester.pumpAndSettle();
        await tester.tap(find.text('用户名'));
        await tester.pumpAndSettle();
        final input = find.byKey(const Key('settings-username-input'));
        await tester.enterText(input, 'alice_updated');
        await tester.tap(find.text('保存'));
        await tester.pumpAndSettle();
        expect(writes, [
          {'username': 'alice_updated'},
        ]);
        expect(
          tester.widget<TextField>(input).controller!.text,
          'alice_updated',
        );
        await tester.enterText(input, 'alice_available');
        await tester.tap(find.text('保存'));
        await tester.pumpAndSettle();
        expect(writes.last, {'username': 'alice_available'});
        expect(input, findsNothing);
        await tester.pump(const Duration(seconds: 4));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('preset avatar selection submits the selected built-in URL', (
      tester,
    ) async {
      Map<String, dynamic>? saved;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (options.path == '/api/set-preset-avatar') {
                saved = Map<String, dynamic>.from(options.data as Map);
              }
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'code': 0,
                    'result': options.path.contains('session') ? [] : null,
                  },
                ),
              );
            },
          ),
        );
      final client = GfApiClient(
        dio: dio,
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final pages = DelayedPageRepository(client);
      final container = await makeContainer(
        pageRepo: pages,
        userRepo: UserRepository(client),
      );
      await tester.pumpWidget(
        app(container, const SettingsPage(initialSection: 'profile')),
      );
      pages.complete(settingsPayloadJson());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-edit-avatar')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('选择预设头像'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == '选择预设头像 4',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-preset-confirm')));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      await tester.tap(find.byKey(const Key('profile-save')));
      await tester.pumpAndSettle();
      expect(saved, {'avatarUrl': '/static/pic/4.webp'});
      await tester.pump(const Duration(seconds: 4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('editing profile preserves website and social links', (
      tester,
    ) async {
      Map<String, dynamic>? saved;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (options.path == '/api/set-user-info') {
                saved = Map<String, dynamic>.from(options.data as Map);
              }
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {
                    'code': 0,
                    'result': options.path.contains('session') ? [] : null,
                  },
                ),
              );
            },
          ),
        );
      final client = GfApiClient(
        dio: dio,
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final pages = DelayedPageRepository(client);
      final container = await makeContainer(
        pageRepo: pages,
        userRepo: UserRepository(client),
      );
      await tester.pumpWidget(
        app(container, const SettingsPage(initialSection: 'profile')),
      );
      final payload = settingsPayloadJson();
      final user = (payload['props'] as Map)['user'] as Map;
      user['websiteName'] = 'Alice’s notebook';
      user['website'] = 'https://alice.example.com';
      user['externalInformation'] = {
        'github': {'link': 'https://github.com/alice'},
      };
      pages.complete(payload);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('profile-nickname')),
        'Updated nickname',
      );
      await tester.pump();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(saved?['websiteName'], 'Alice’s notebook');
      expect(saved?['website'], 'https://alice.example.com');
      expect(
        saved?['externalInformation'],
        containsPair('github', {'link': 'https://github.com/alice'}),
      );
      await tester.pump(const Duration(seconds: 4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('首次加载显示设置骨架', (tester) async {
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final DelayedPageRepository pageRepo = DelayedPageRepository(client);
      final ProviderContainer container = await makeContainer(
        pageRepo: pageRepo,
        userRepo: EmptySessionsUserRepository(client),
      );

      await tester.pumpWidget(
        app(container, const SettingsPage(initialSection: 'profile')),
      );
      await tester.pump();
      expect(find.byType(GfSettingsSkeleton), findsOneWidget);

      pageRepo.complete(settingsPayloadJson());
      await tester.pumpAndSettle();
      expect(find.byType(GfSettingsSkeleton), findsNothing);
      expect(find.byKey(const Key('profile-save')), findsOneWidget);
      expect(find.text('编辑资料'), findsOneWidget);
    });

    testWidgets('下拉刷新再次请求设置数据', (tester) async {
      final CountingPageRepository pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final ProviderContainer container = await makeContainer(
        pageRepo: pageRepo,
      );
      await tester.pumpWidget(
        app(container, const SettingsPage(initialSection: 'account')),
      );
      await tester.pumpAndSettle();
      final int callsBefore = pageRepo.fetchCalls;

      await tester.fling(
        find.descendant(
          of: find.byKey(const ValueKey('settings-detail')),
          matching: find.byType(ListView),
        ),
        const Offset(0, 400),
        1200,
      );
      await tester.pumpAndSettle();

      expect(pageRepo.fetchCalls, greaterThan(callsBefore));
    });

    testWidgets('从设置页返回 pop 回上一页', (tester) async {
      final CountingPageRepository pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final ProviderContainer container = await makeContainer(
        pageRepo: pageRepo,
      );
      final GoRouter router = GoRouter(
        initialLocation: '/host',
        routes: <RouteBase>[
          GoRoute(
            path: '/host',
            builder: (BuildContext context, GoRouterState state) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => context.push('/settings'),
                  child: const Text('打开设置'),
                ),
              ),
            ),
          ),
          GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
          ),
        ),
      );
      await tester.tap(find.text('打开设置'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/settings');

      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/host');
      expect(find.text('打开设置'), findsOneWidget);
    });
  });

  group('设置页会话时间戳渲染', () {
    testWidgets('Unix 毫秒 createdAt 直接渲染为正确日期(2026-08-07)', (tester) async {
      // 2026-08-07 12:00:00 UTC(正午,任何时区本地日期均为 08-07)。
      const int createdAtMs = 1786104000000;
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final ProviderContainer container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        userRepo: FixedSessionsUserRepository(client, createdAtMs),
      );
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(app(container, const SettingsPage()));
      await tester.pumpAndSettle();

      // 打开 Security 分类 查看会话列表。
      await tester.tap(find.text('账号与安全'));
      await tester.pumpAndSettle();

      // 契约(Unix 毫秒)直接渲染,不得再乘 1000。
      expect(find.textContaining('2026-08-07'), findsOneWidget);
    });

    testWidgets('2038 边界(毫秒)渲染正确年份而非溢出', (tester) async {
      // 2038-01-19 12:00:00 UTC(2038 问题边界附近,秒级 int32 溢出点之后)。
      const int createdAtMs = 2147515200000;
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final ProviderContainer container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        userRepo: FixedSessionsUserRepository(client, createdAtMs),
      );
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(app(container, const SettingsPage()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('账号与安全'));
      await tester.pumpAndSettle();

      expect(find.textContaining('2038-01-19'), findsOneWidget);
    });
  });

  group('设置登出', () {
    testWidgets('设置索引登出支持取消，确认后清 token 和缓存并跳转登录页', (tester) async {
      final authRepo = LogoutAuthRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final storage = MemTokenStorage()..write('token');
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: storage,
        baseUrl: 'http://fake.local',
      );
      final topicCache = RecordingCache();
      final chatCache = RecordingCache();
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          pageRepositoryProvider.overrideWithValue(pageRepo),
          wikiRepositoryProvider.overrideWithValue(_EmptyWikiSearch(client)),
          topicRepositoryProvider.overrideWithValue(
            PagingTopicRepository(client),
          ),
          notificationRepositoryProvider.overrideWithValue(
            FilteringNotificationRepository(client),
          ),
          authRepositoryProvider.overrideWithValue(authRepo),
          offlineTopicCacheProvider.overrideWithValue(topicCache),
          offlineChatCacheProvider.overrideWithValue(chatCache),
        ],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: '/settings',
        routes: [
          GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
          GoRoute(
            path: '/login',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('login-page'))),
          ),
        ],
      );

      // 设置更大视口，保证索引底部的登出入口无需滚动即可见。
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final directory = find.byKey(const ValueKey('settings-directory'));
      final detail = find.byKey(const ValueKey('settings-detail'));
      final logout = find.descendant(
        of: directory,
        matching: find.widgetWithText(GfButton, '退出登录'),
      );
      // 宽屏安全详情不提供登出；持久目录保留该操作。
      await tester.tap(
        find.descendant(of: directory, matching: find.text('账号与安全')),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: detail, matching: find.text('退出登录')),
        findsNothing,
      );
      expect(logout, findsOneWidget);

      await tester.tap(logout);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(GfAlertDialog),
          matching: find.text('取消'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GfAlertDialog), findsNothing);
      expect(logout, findsOneWidget);
      expect(authRepo.logoutCalls, 0);
      expect(await storage.read(), 'token');
      expect(topicCache.clears + chatCache.clears, 0);
      expect(router.state.uri.path, '/settings');

      // 点击登出 → 确认对话框 → 确认。
      await tester.tap(logout);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(GfAlertDialog),
          matching: find.text('退出登录'),
        ),
      );
      await tester.pumpAndSettle();

      expect(authRepo.logoutCalls, 1, reason: '登出应调用 authRepository.logout');
      expect(await storage.read(), isNull, reason: '登出应清空本地 token');
      expect(
        topicCache.clears + chatCache.clears,
        2,
        reason: '登出应清空话题与私信离线缓存,防止跨账号数据泄漏',
      );
      expect(router.state.uri.path, '/login', reason: '登出后应跳转登录页');
      expect(find.text('login-page'), findsOneWidget);
    });
  });

  group('设置吊销全部会话', () {
    testWidgets('revoke-all 成功后清 token/缓存并跳转登录页', (tester) async {
      final userRepo = RevokingUserRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final storage = MemTokenStorage()..write('token');
      final topicCache = RecordingCache();
      final chatCache = RecordingCache();
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          userRepositoryProvider.overrideWithValue(userRepo),
          pageRepositoryProvider.overrideWithValue(
            CountingPageRepository(
              GfApiClient(
                dio: Dio(),
                tokenStorage: MemTokenStorage(),
                baseUrl: 'http://fake.local',
              ),
            ),
          ),
          offlineTopicCacheProvider.overrideWithValue(topicCache),
          offlineChatCacheProvider.overrideWithValue(chatCache),
        ],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: '/settings',
        routes: [
          GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
          GoRoute(
            path: '/login',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('login-page'))),
          ),
        ],
      );
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 打开 Security 分类 找"吊销全部会话"按钮。
      await tester.tap(find.text('账号与安全'));
      await tester.pumpAndSettle();
      expect(find.text('吊销全部会话'), findsOneWidget);

      await tester.tap(find.text('吊销全部会话'));
      await tester.pumpAndSettle();

      expect(userRepo.revokeAllCalls, 1, reason: '应调用 revokeAllSessions');
      expect(await storage.read(), isNull, reason: 'revoke-all 后必须清空本地 JWT');
      expect(
        topicCache.clears + chatCache.clears,
        2,
        reason: 'revoke-all 后应清空离线缓存,防止跨账号数据泄漏',
      );
      expect(router.state.uri.path, '/login', reason: 'revoke-all 后应跳转登录页');
      expect(find.text('login-page'), findsOneWidget);

      // 走完 toast 展示定时器,避免测试结束时 pending timer。
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
    });

    testWidgets('revoke-all 失败保留当前会话与页面', (tester) async {
      final userRepo = RevokingUserRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
        revokeAllFails: true,
      );
      final storage = MemTokenStorage()..write('token');
      final topicCache = RecordingCache();
      final chatCache = RecordingCache();
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(storage),
          userRepositoryProvider.overrideWithValue(userRepo),
          pageRepositoryProvider.overrideWithValue(
            CountingPageRepository(
              GfApiClient(
                dio: Dio(),
                tokenStorage: MemTokenStorage(),
                baseUrl: 'http://fake.local',
              ),
            ),
          ),
          offlineTopicCacheProvider.overrideWithValue(topicCache),
          offlineChatCacheProvider.overrideWithValue(chatCache),
        ],
      );
      addTearDown(container.dispose);

      final router = GoRouter(
        initialLocation: '/settings',
        routes: [
          GoRoute(path: '/settings', builder: (_, _) => const SettingsPage()),
          GoRoute(
            path: '/login',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('login-page'))),
          ),
        ],
      );
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('账号与安全'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('吊销全部会话'));
      await tester.pumpAndSettle();

      expect(userRepo.revokeAllCalls, 1);
      expect(await storage.read(), 'token', reason: '失败时不得清空 token');
      expect(topicCache.clears + chatCache.clears, 0, reason: '失败时不得清空离线缓存');
      expect(router.state.uri.path, '/settings', reason: '失败时不得跳转登录页');

      // 走完 toast 展示定时器,避免测试结束时 pending timer。
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
    });
  });

  group('核心页面移动端交互', () {
    testWidgets('长话题保留固定回复入口并通过楼层控制导航', (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final container = await makeContainer(
        pageRepo: RedesignPageRepository(client),
      );
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();

      expect(find.byType(GfPostComposer), findsNothing);
      expect(find.byTooltip('返回顶部'), findsNothing);
      final Finder topicList = find.byWidgetPredicate(
        (Widget widget) =>
            widget is CustomScrollView &&
            widget.physics is AlwaysScrollableScrollPhysics,
        description: 'topic page primary scroll view',
      );
      await tester.drag(topicList, const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.drag(topicList, const Offset(0, 160));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byTooltip('返回顶部'), findsNothing);
      expect(find.text('参与讨论'), findsOneWidget);

      await tester.tap(find.text('参与讨论'));
      await tester.pumpAndSettle();
      expect(find.byType(GfPostComposer), findsOneWidget);
      expect(find.byTooltip('添加图片'), findsOneWidget);
      expect(find.byTooltip('返回顶部'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('取消定向回复后重新参与讨论不会沿用旧回复目标', (tester) async {
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final RecordingPostRepository postRepo = RecordingPostRepository(client);
      final ProviderContainer container = await makeContainer(
        currentUserId: 1,
        extraOverrides: [apiClientProvider.overrideWithValue(client)],
        pageRepo: RedesignPageRepository(client),
        postRepo: postRepo,
      );
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byTooltip('回复').first);
      await tester.tap(find.byTooltip('回复').first);
      await tester.pumpAndSettle();
      expect(find.text('回复 用户 2'), findsOneWidget);
      expect(find.text('@user2 '), findsOneWidget);

      final composerContext = tester.element(find.byType(GfPostComposer));
      await tester.tap(
        find.byTooltip(
          MaterialLocalizations.of(composerContext).closeButtonTooltip,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GfPostComposer), findsOneWidget);
      expect(
        tester
            .widget<GfPostComposer>(find.byType(GfPostComposer))
            .controller
            .text,
        isEmpty,
      );
      await tester.tap(
        find.byTooltip(AppLocalizations.of(composerContext).draftCollapse),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GfPostComposer), findsNothing);
      await tester.tap(find.text('参与讨论'));
      await tester.pumpAndSettle();
      expect(find.text('回复 用户 2'), findsNothing);
      expect(find.text('@user2 '), findsNothing);

      await tester.enterText(find.byType(TextField).last, '普通回复');
      await tester.pump();
      final Finder sendButton = find.descendant(
        of: find.byType(GfPostComposer),
        matching: find.widgetWithText(GfButton, '发送'),
      );
      expect(sendButton, findsOneWidget);
      expect(tester.widget<GfButton>(sendButton).onPressed, isNotNull);
      await tester.ensureVisible(sendButton);
      await tester.tap(sendButton);
      await tester.pumpAndSettle();

      expect(postRepo.lastTopicId, 100);
      expect(postRepo.lastContent, '普通回复');
      expect(postRepo.lastReplyToPostId, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 3100));
    });

    testWidgets('个人主页提供明确返回并从标签内容导航', (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final container = await makeContainer(
        pageRepo: RedesignPageRepository(client),
      );
      late final GoRouter router;
      router = GoRouter(
        initialLocation: '/profile-host',
        routes: <RouteBase>[
          GoRoute(
            path: '/profile-host',
            builder: (BuildContext context, GoRouterState state) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => context.push('/u/1'),
                  child: const Text('打开个人主页'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/u/:id/following',
            builder: (_, state) => ProfilePage.connections(
              userId: int.parse(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: '/u/:id',
            builder: (BuildContext context, GoRouterState state) {
              final int id = int.parse(state.pathParameters['id']!);
              return id == 1
                  ? const ProfilePage(userId: 1)
                  : Scaffold(body: Center(child: Text('user-$id')));
            },
          ),
          GoRoute(
            path: '/p/:id',
            builder: (BuildContext context, GoRouterState state) => Scaffold(
              body: Center(child: Text("topic-${state.pathParameters['id']}")),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
          ),
        ),
      );
      await tester.tap(find.text('打开个人主页'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/u/1');
      expect(router.canPop(), isTrue);

      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/profile-host');

      await tester.tap(find.text('打开个人主页'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('内容'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('内容'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alice 的移动端设计主题'), findsOneWidget);
      await tester.ensureVisible(find.text('Alice 的移动端设计主题'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alice 的移动端设计主题'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/p/101');

      router.pop();
      await tester.pumpAndSettle();
      final profileScroll = tester
          .widget<NestedScrollView>(find.byType(NestedScrollView))
          .controller!;
      profileScroll.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(GfUserCard), matching: find.text('关注')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bob'), findsOneWidget);
      await tester.tap(find.text('Bob'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/u/2');
    });

    testWidgets('互关时关注按钮显示已互关并可取消 (issue #1320)', (tester) async {
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final RecordingFollowTopicRepository topicRepo =
          RecordingFollowTopicRepository(client);
      final ProviderContainer container = await makeContainer(
        pageRepo: RedesignPageRepository(
          client,
          profilePayload: mutualFollowProfilePayloadJson(),
        ),
        topicRepo: topicRepo,
      );

      await tester.pumpWidget(app(container, const ProfilePage(userId: 2)));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(GfFollowButton, '已互关'), findsOneWidget);

      await tester.tap(find.widgetWithText(GfFollowButton, '已互关'));
      await tester.pumpAndSettle();

      expect(topicRepo.currentStates, <bool>[true]);
      expect(find.widgetWithText(GfFollowButton, '关注'), findsOneWidget);
    });

    testWidgets('关注按钮按操作前状态映射关注与取消关注', (tester) async {
      final GfApiClient client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final RecordingFollowTopicRepository topicRepo =
          RecordingFollowTopicRepository(client);
      final ProviderContainer container = await makeContainer(
        pageRepo: RedesignPageRepository(
          client,
          profilePayload: followableProfilePayloadJson(),
        ),
        topicRepo: topicRepo,
      );

      await tester.pumpWidget(app(container, const ProfilePage(userId: 2)));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(GfFollowButton, '关注'));
      await tester.pump();
      expect(topicRepo.userIds, <int>[2]);
      expect(topicRepo.currentStates, <bool>[false]);
      expect(find.widgetWithText(GfFollowButton, '已关注'), findsOneWidget);

      await tester.tap(find.widgetWithText(GfFollowButton, '已关注'));
      await tester.pump();
      expect(topicRepo.userIds, <int>[2, 2]);
      expect(topicRepo.currentStates, <bool>[false, true]);
      expect(find.widgetWithText(GfFollowButton, '关注'), findsOneWidget);
    });
  });

  group('结构化加载态', () {
    testWidgets('首页首次加载显示品牌动画和加载文案', (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final repo = DelayedPageRepository(client);
      final container = await makeContainer(pageRepo: repo);
      await tester.pumpWidget(app(container, const HomePage()));
      await tester.pump();
      expect(find.text('正在努力加载...'), findsOneWidget);

      repo.complete(homePayloadJson());
      await tester.pumpAndSettle();
      expect(find.text('正在努力加载...'), findsNothing);
      expect(find.text('移动端测试话题'), findsOneWidget);
    });

    testWidgets('话题等待数据时显示详情骨架', (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final repo = DelayedPageRepository(client);
      final container = await makeContainer(pageRepo: repo);
      await tester.pumpWidget(app(container, const TopicPage(topicId: 100)));
      await tester.pump();
      expect(find.byType(GfTopicDetailSkeleton), findsOneWidget);

      repo.complete(topicDetailPayloadJson());
      await tester.pumpAndSettle();
      expect(find.byType(GfTopicDetailSkeleton), findsNothing);
      expect(find.text('移动端测试话题'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('个人主页等待数据时显示身份卡骨架', (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final repo = DelayedPageRepository(client);
      final container = await makeContainer(pageRepo: repo);
      await tester.pumpWidget(app(container, const ProfilePage(userId: 1)));
      await tester.pump();
      expect(find.byType(GfProfileSkeleton), findsOneWidget);

      repo.complete(userProfilePayloadJson());
      await tester.pumpAndSettle();
      expect(find.byType(GfProfileSkeleton), findsNothing);
      expect(find.text('Alice'), findsOneWidget);
    });
  });

  group('离线缓存清理(登出/换账号数据泄漏)', () {
    testWidgets('进入登录页即清空上一账号的离线缓存(换账号场景)', (tester) async {
      final pageRepo = CountingPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final topicCache = RecordingCache();
      final chatCache = RecordingCache();
      final container = await makeContainer(
        pageRepo: pageRepo,
        topicCache: topicCache,
        chatCache: chatCache,
      );

      // 模拟上一账号遗留的缓存:非空缓存应被清空。
      await tester.pumpWidget(app(container, const LoginPage()));
      await tester.pumpAndSettle();

      expect(
        topicCache.clears + chatCache.clears,
        2,
        reason: '进入登录页应清空话题与私信离线缓存,换账号后不能读到上一账号数据',
      );
      expect(
        container.read(offlineCacheEpochProvider),
        1,
        reason: '进入登录页应使旧会话在途缓存写入失效',
      );
    });

    testWidgets('缓存清理失败时登录被阻止并提示重试', (tester) async {
      final topicCache = ThrowingCache();
      final chatCache = ThrowingCache();
      final realStorage = MemTokenStorage();
      final stagedStorage = MemTokenStorage();
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: stagedStorage,
        baseUrl: 'http://fake.local',
      );
      final controller = InstantLoginController(
        apiClient: client,
        tokenStorage: stagedStorage,
      );
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(realStorage),
          offlineTopicCacheProvider.overrideWithValue(topicCache),
          offlineChatCacheProvider.overrideWithValue(chatCache),
        ],
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/login',
            builder: (_, _) => LoginPage(
              authController: controller,
              authTokenStorage: stagedStorage,
            ),
          ),
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('home-page'))),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'alice');
      await tester.enterText(find.byType(TextField).at(1), 'secret');
      await tester.tap(find.widgetWithText(GfButton, '登录账号'));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/login', reason: '上一账号缓存清理失败时不得放行登录');
      expect(find.text('清除上一账号离线数据失败,请重试'), findsOneWidget);
      expect(await realStorage.read(), isNull, reason: '缓存清理失败前新令牌从未进入真实安全存储');
      expect(await stagedStorage.read(), isNull, reason: '失败后应丢弃内存中的暂存令牌');
      // 返回按钮被拦截,无法回到 401 保留的旧 shell。
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/login', reason: '失败后禁止返回旧 shell');
    });

    testWidgets('缓存清理成功后登录放行并离开登录页', (tester) async {
      final topicCache = RecordingCache();
      final chatCache = RecordingCache();
      final realStorage = MemTokenStorage();
      final stagedStorage = MemTokenStorage();
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: stagedStorage,
        baseUrl: 'http://fake.local',
      );
      final controller = InstantLoginController(
        apiClient: client,
        tokenStorage: stagedStorage,
      );
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(realStorage),
          offlineTopicCacheProvider.overrideWithValue(topicCache),
          offlineChatCacheProvider.overrideWithValue(chatCache),
        ],
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/login',
            builder: (_, _) => LoginPage(
              authController: controller,
              authTokenStorage: stagedStorage,
            ),
          ),
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('home-page'))),
          ),
        ],
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('zh'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'alice');
      await tester.enterText(find.byType(TextField).at(1), 'secret');
      await tester.tap(find.widgetWithText(GfButton, '登录账号'));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/', reason: '清理成功应放行登录');
      expect(await realStorage.read(), 'session-token', reason: '清库成功后才提交真实会话');
      expect(await stagedStorage.read(), isNull, reason: '提交后清除暂存令牌');
      expect(
        topicCache.clears + chatCache.clears,
        2,
        reason: '登录页应清空话题与私信离线缓存',
      );
    });

    testWidgets('缓存清理完成前新令牌不会进入真实安全存储', (tester) async {
      final gatedCache = GatedClearCache();
      final realStorage = MemTokenStorage();
      final stagedStorage = MemTokenStorage();
      final authClient = GfApiClient(
        dio: Dio(),
        tokenStorage: stagedStorage,
        baseUrl: 'http://fake.local',
      );
      final controller = InstantLoginController(
        apiClient: authClient,
        tokenStorage: stagedStorage,
      );
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(realStorage),
          offlineTopicCacheProvider.overrideWithValue(gatedCache),
          offlineChatCacheProvider.overrideWithValue(NoopCache()),
        ],
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/login',
            builder: (_, _) => LoginPage(
              authController: controller,
              authTokenStorage: stagedStorage,
            ),
          ),
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('home-page'))),
          ),
        ],
      );
      await tester.pumpWidget(routerApp(container, router));
      await tester.pump();
      await gatedCache.clearStarted.future;

      await tester.enterText(find.byType(TextField).at(0), 'alice');
      await tester.enterText(find.byType(TextField).at(1), 'secret');
      await tester.tap(find.widgetWithText(GfButton, '登录账号'));
      await tester.pump();

      expect(await realStorage.read(), isNull, reason: '旧缓存仍未清完时不得持久化新会话');
      expect(router.state.uri.path, '/login');
      final GfButton submitButton = tester.widget<GfButton>(
        find.widgetWithText(GfButton, '登录账号'),
      );
      expect(submitButton.loading, isTrue, reason: '缓存清理/会话提交期间按钮应禁用,防止重复提交');

      gatedCache.allowClear.complete();
      await tester.pumpAndSettle();
      expect(await realStorage.read(), 'session-token');
      expect(router.state.uri.path, '/');
    });

    testWidgets('会话失效后在途的会话列表响应不写回离线缓存', (tester) async {
      final pageRepo = DelayedPageRepository(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );
      final chatCache = RecordingConversationCache();
      final container = await makeContainer(
        pageRepo: pageRepo,
        chatCache: chatCache,
      );
      await tester.pumpWidget(app(container, const MessagesPage()));
      await tester.pump();

      // 列表请求仍在途时触发 401 会话失效(缓存世代自增)。
      container.read(offlineCacheEpochProvider.notifier).invalidate();
      pageRepo.response.complete(parsePayload(messagesPayloadJson()));
      // 只推进一帧处理响应 continuation,不推进 15s 轮询 timer。
      await tester.pump();

      expect(
        chatCache.putConversationCalls,
        0,
        reason: '失效后的在途响应不得把上一账号数据写回离线缓存',
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('A 加载消息→401→B 登录→B 刷新失败:不可见 A 数据', (tester) async {
      final realStorage = MemTokenStorage()..write('a-token');
      final stagedStorage = MemTokenStorage();
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: realStorage,
        baseUrl: 'http://fake.local',
      );
      final pageRepo = FailAfterFirstMessagesRepository(client);
      final controller = InstantLoginController(
        apiClient: GfApiClient(
          dio: Dio(),
          tokenStorage: stagedStorage,
          baseUrl: 'http://fake.local',
        ),
        tokenStorage: stagedStorage,
      );
      final container = await makeContainer(
        pageRepo: pageRepo,
        chatCache: RecordingCache(),
        topicCache: RecordingCache(),
        tokenStorage: realStorage,
      );
      final router = GoRouter(
        initialLocation: '/',
        routes: <RouteBase>[
          StatefulShellRoute.indexedStack(
            builder:
                (
                  BuildContext context,
                  GoRouterState state,
                  StatefulNavigationShell navigationShell,
                ) {
                  return GfShell(navigationShell: navigationShell);
                },
            branches: <StatefulShellBranch>[
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(path: '/', builder: (_, _) => const HomePage()),
                ],
              ),
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(
                    path: '/search',
                    builder: (_, _) => const SearchPage(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(
                    path: '/messages',
                    builder: (_, _) => const MessagesPage(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(
                    path: '/profile',
                    builder: (_, _) => const ProfilePage(),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/login',
            builder: (_, _) => LoginPage(
              authController: controller,
              authTokenStorage: stagedStorage,
            ),
          ),
        ],
      );
      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();

      // A 打开消息 tab,看到自己的会话(peerUsername 小写 bob)。
      router.go('/messages');
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/messages');
      expect(find.text('bob'), findsOneWidget, reason: 'A 的会话应可见');

      // 401:替换导航栈到登录页,销毁保留 A 内存态的旧 shell。
      container.read(unauthorizedEventsProvider.notifier).trigger();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/login');
      expect(router.canPop(), isFalse, reason: '401 应替换而非压栈登录页');
      expect(find.text('bob'), findsNothing, reason: '旧 shell 已被销毁');

      // B 登录(缓存清理成功)。
      await tester.enterText(find.byType(TextField).at(0), 'bob');
      await tester.enterText(find.byType(TextField).at(1), 'secret');
      await tester.tap(find.widgetWithText(GfButton, '登录账号'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/', reason: 'B 登录后进入全新 shell');

      // B 打开消息 tab:网络失败 → 错误态,无 A 数据。
      router.go('/messages');
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/messages');
      expect(find.text('bob'), findsNothing, reason: 'B 看不到 A 的会话');
      expect(find.byType(GfErrorRetry), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('真实安全存储写入失败时不进入 shell', (tester) async {
      final stagedStorage = MemTokenStorage();
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: stagedStorage,
        baseUrl: 'http://fake.local',
      );
      final controller = InstantLoginController(
        apiClient: client,
        tokenStorage: stagedStorage,
      );
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(ThrowingWriteTokenStorage()),
          offlineTopicCacheProvider.overrideWithValue(RecordingCache()),
          offlineChatCacheProvider.overrideWithValue(RecordingCache()),
        ],
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/login',
            builder: (_, _) => LoginPage(
              authController: controller,
              authTokenStorage: stagedStorage,
            ),
          ),
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('home-page'))),
          ),
        ],
      );
      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'alice');
      await tester.enterText(find.byType(TextField).at(1), 'secret');
      await tester.tap(find.widgetWithText(GfButton, '登录账号'));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/login');
      expect(find.text('安全保存新会话失败,请重试'), findsOneWidget);
      expect(await stagedStorage.read(), isNull, reason: '提交失败后不得保留暂存令牌');
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/login', reason: '提交结果不确定时禁止返回旧 shell');
    });

    testWidgets('无令牌时离线回退不渲染上一账号残留会话', (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final chatCache = SeededConversationCache(<ChatItemPayload>[
        ChatItemPayload(
          id: 0,
          peerId: 99,
          peerUsername: 'old-peer',
          peerAvatar: '',
          lastMsg: '私密消息',
          lastMsgTime: '',
          unreadCount: 0,
          convId: 1,
          peerUrl: '/u/99',
        ),
      ]);
      // 无令牌:模拟上次 401 清库被进程中断后的重启状态。
      final container = await makeContainer(
        pageRepo: FailingPageRepository(client),
        chatCache: chatCache,
        tokenStorage: MemTokenStorage(),
      );
      await tester.pumpWidget(app(container, const MessagesPage()));
      await tester.pumpAndSettle();

      expect(
        find.byType(GfErrorRetry),
        findsOneWidget,
        reason: '无令牌时网络失败应显示错误态而非离线缓存',
      );
      expect(find.text('old-peer'), findsNothing, reason: '无令牌时不得渲染上一账号残留会话');
      expect(find.text('私密消息'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });

    testWidgets('启动无令牌时清空上一账号残留离线缓存', (tester) async {
      final topicCache = RecordingCache();
      final chatCache = RecordingCache();
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      // 无令牌:模拟 401 后进程被杀、清库未完成的重启状态。
      final container = await makeContainer(
        pageRepo: CountingPageRepository(client),
        topicCache: topicCache,
        chatCache: chatCache,
        tokenStorage: MemTokenStorage(),
      );
      final router = GoRouter(
        initialLocation: '/',
        routes: <RouteBase>[
          StatefulShellRoute.indexedStack(
            builder:
                (
                  BuildContext context,
                  GoRouterState state,
                  StatefulNavigationShell navigationShell,
                ) {
                  return GfShell(navigationShell: navigationShell);
                },
            branches: <StatefulShellBranch>[
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(path: '/', builder: (_, _) => const HomePage()),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/login',
            builder: (_, _) =>
                const Scaffold(body: Center(child: Text('login-page'))),
          ),
        ],
      );
      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();

      expect(
        topicCache.clears + chatCache.clears,
        2,
        reason: '启动无令牌时应清空上一账号残留离线缓存',
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('A profile→401→B 登录:shell profile 使用 B 的 id', (tester) async {
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemTokenStorage(),
        baseUrl: 'http://fake.local',
      );
      final pageRepo = CountingPageRepository(client);
      final realStorage = MemTokenStorage()..write(_jwtForUser(1));
      final stagedStorage = MemTokenStorage();
      // A 的令牌携带 UserId=1;currentUserProvider 走真实 JWT 解析(不 override)。
      final controller = TokenWritingLoginController(
        apiClient: GfApiClient(
          dio: Dio(),
          tokenStorage: stagedStorage,
          baseUrl: 'http://fake.local',
        ),
        tokenStorage: stagedStorage,
        userId: 2, // B 登录把 UserId=2 的 JWT 暂存到内存。
      );
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(realStorage),
          pageRepositoryProvider.overrideWithValue(pageRepo),
          wikiRepositoryProvider.overrideWithValue(_EmptyWikiSearch(client)),
          topicRepositoryProvider.overrideWithValue(
            PagingTopicRepository(client),
          ),
          postRepositoryProvider.overrideWithValue(PostRepository(client)),
          notificationRepositoryProvider.overrideWithValue(
            FilteringNotificationRepository(client),
          ),
          authRepositoryProvider.overrideWithValue(
            LogoutAuthRepository(client),
          ),
          userRepositoryProvider.overrideWithValue(
            EmptySessionsUserRepository(client),
          ),
          offlineTopicCacheProvider.overrideWithValue(NoopCache()),
          offlineChatCacheProvider.overrideWithValue(NoopCache()),
        ],
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        initialLocation: '/',
        routes: <RouteBase>[
          StatefulShellRoute.indexedStack(
            builder:
                (
                  BuildContext context,
                  GoRouterState state,
                  StatefulNavigationShell navigationShell,
                ) {
                  return GfShell(navigationShell: navigationShell);
                },
            branches: <StatefulShellBranch>[
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(path: '/', builder: (_, _) => const HomePage()),
                ],
              ),
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(
                    path: '/search',
                    builder: (_, _) => const SearchPage(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(
                    path: '/messages',
                    builder: (_, _) => const MessagesPage(),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: <RouteBase>[
                  GoRoute(
                    path: '/profile',
                    builder: (_, _) => const ProfilePage(),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/login',
            builder: (_, _) => LoginPage(
              authController: controller,
              authTokenStorage: stagedStorage,
            ),
          ),
        ],
      );
      await tester.pumpWidget(routerApp(container, router));
      await tester.pumpAndSettle();

      // A 打开 profile:从 A 的令牌解析 id=1,显示 Alice。
      router.go('/profile');
      await tester.pumpAndSettle();
      expect(
        find.text('Alice'),
        findsOneWidget,
        reason: 'A 的 profile 应显示 Alice',
      );

      // 401 → 登录页(同时使 currentUserProvider 失效)。
      container.read(unauthorizedEventsProvider.notifier).trigger();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/login');

      // B 登录:写入 UserId=2 的 JWT。
      await tester.enterText(find.byType(TextField).at(0), 'bob');
      await tester.enterText(find.byType(TextField).at(1), 'secret');
      await tester.tap(find.widgetWithText(GfButton, '登录账号'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/', reason: 'B 登录后进入全新 shell');

      // B 打开 profile:必须用 B 的 id(=2)请求,显示 Bob,而非缓存的 A。
      router.go('/profile');
      await tester.pumpAndSettle();
      expect(find.text('Bob'), findsOneWidget, reason: 'B 的 profile 应显示 Bob');
      expect(find.text('Alice'), findsNothing, reason: '不得残留 A 的 profile');

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
