import 'dart:async';

import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'offline/drift_cache.dart';
import 'offline/campus_snapshot_store.dart';
import 'campus_widget/schedule_widget_bridge.dart';
import 'app_config.dart';
import 'app_locale.dart';
import 'current_user.dart';
import 'storage/storage_providers.dart';

/// 会话令牌存储:生产用 auth 包 SecureTokenStorage(flutter_secure_storage)。
/// 测试可通过 override 注入内存实现。
final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => SecureTokenStorage(namespace: AppConfig.sessionNamespace),
);

/// 会话失效事件计数(401):每次未授权响应 +1。
/// GfShell 监听后清会话并跳转登录页。
class UnauthorizedNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void trigger() => state++;
}

final unauthorizedEventsProvider = NotifierProvider<UnauthorizedNotifier, int>(
  UnauthorizedNotifier.new,
);

/// 离线缓存写入世代。
///
/// 会话边界(401 会话失效、登出、进入登录页)自增一次;页面在网络响应返回后
/// 校验世代,不一致说明会话已切换,必须丢弃 setState 与缓存写入,防止旧会话
/// 在途响应把上一账号数据写回刚清空的离线库(跨账号数据泄漏)。
class OfflineCacheEpoch extends Notifier<int> {
  @override
  int build() => 0;

  /// 使所有在途缓存写入失效(自增世代)。
  void invalidate() => state++;

  /// 判断回调是否仍属于当前会话。
  bool isCurrent(int epoch) => state == epoch;
}

final offlineCacheEpochProvider = NotifierProvider<OfflineCacheEpoch, int>(
  OfflineCacheEpoch.new,
);

/// 详情页带回的话题最新状态:打开详情即记录服务器读取真相(未读清除、
/// 计数、点赞/收藏),动作成功后就地更新。列表页返回刷新时按 id 原位
/// 合并并清空——不依赖条目落在第几页;watch 离线纪元,换账号自动作废。
typedef TopicReturnState = ({
  bool unseen,
  bool? liked,
  bool? bookmarked,
  bool? reposted,
  int likeCount,
  int repostCount,
  int replyCount,
  int viewCount,
});

final topicReturnStatesProvider = Provider<Map<int, TopicReturnState>>((ref) {
  ref.watch(offlineCacheEpochProvider);
  return <int, TopicReturnState>{};
});

/// Successful topic deletions hide stale list responses in place. The session
/// epoch drops tombstones on account/site changes; no private data is persisted.
class RemovedTopics extends Notifier<Set<int>> {
  @override
  Set<int> build() {
    ref.watch(offlineCacheEpochProvider);
    return {};
  }

  void add(int id) => state = {...state, id};

  /// A confirmed restore makes this topic eligible for the existing lists again.
  void remove(int id) {
    if (state.contains(id)) state = {...state}..remove(id);
  }
}

final removedTopicsProvider = NotifierProvider<RemovedTopics, Set<int>>(
  RemovedTopics.new,
);

/// Reply state handed back to profile activity without confusing post/topic IDs.
typedef PostReturnState = ({bool liked, bool bookmarked, int likeCount});
final postReturnStatesProvider = Provider<Map<int, PostReturnState>>((ref) {
  ref.watch(offlineCacheEpochProvider);
  return <int, PostReturnState>{};
});

/// Dio 实例(测试可 override 注入 mock adapter)。
final dioProvider = Provider<Dio>((ref) => _localizedDio(ref));

/// 登录流程专用 Dio:不复用 [dioProvider],避免主客户端安装的旧会话
/// Bearer interceptor 污染 password/TOTP/OIDC 认证请求。
final authDioProvider = Provider<Dio>((ref) => _localizedDio(ref));

Dio _localizedDio(Ref ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 20),
      sendTimeout: const Duration(seconds: 20),
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        options.headers['Accept-Language'] = resolveAppLocale(
          ref.read(appLocaleProvider),
        ).languageCode;
        handler.next(options);
      },
    ),
  );
  return dio;
}

/// drift 数据库单例(话题 + IM 会话缓存共用)。
final Provider<AppDatabase> offlineDatabaseProvider = Provider<AppDatabase>((
  ref,
) {
  final db = openDatabase();
  ref.onDispose(db.close);
  return db;
});

/// 已浏览话题离线缓存(生产为 drift;测试 override 为 no-op)。
final offlineTopicCacheProvider = Provider<OfflineTopicCache>((ref) {
  return _scopedOfflineCache(ref);
});

/// IM 会话离线缓存(与话题缓存共用同一 drift 数据库)。
final offlineChatCacheProvider = Provider<OfflineChatCache>((ref) {
  return _scopedOfflineCache(ref);
});

DriftOfflineCache _scopedOfflineCache(Ref ref) {
  // Session cleanup belongs to these views, above the coordinator and database.
  // A callback on the database provider itself creates a Riverpod back-edge
  // when it reads the coordinator (which depends on that same database).
  final coordinator = ref.watch(cacheCoordinatorProvider);
  final epoch = ref.watch(offlineCacheEpochProvider);
  final session = ref.read(offlineCacheEpochProvider.notifier);
  final user = ref.watch(currentUserProvider.future);
  final storage = ref.watch(tokenStorageProvider);
  final language = resolveAppLocale(ref.watch(appLocaleProvider)).languageCode;
  final scope = () async {
    final account = await user;
    if (account == null && await hasSessionToken(storage)) {
      throw StateError('Unresolved cache account');
    }
    return CacheScope(
      AppConfig.apiBaseUrl.isNotEmpty
          ? AppConfig.apiBaseUrl
          : GfApiClient.defaultBaseUrl,
      account?.id ?? 0,
      language: language,
    );
  }();
  // Resolution may fail before a page requests the optional cache. Attach an
  // error observer while retaining the failed future for its actual caller.
  unawaited(scope.then<void>((_) {}, onError: (Object _, StackTrace _) {}));
  return DriftOfflineCache(
    ref.watch(offlineDatabaseProvider),
    clearAllCaches: () async {
      final result = await coordinator.clear(CacheCategory.values.toSet());
      if (!result.succeeded) {
        throw StateError('Session cache cleanup incomplete');
      }
    },
    resolveScope: () => scope,
    sessionCurrent: () => session.isCurrent(epoch),
  );
}

/// Cache cleanup is independent of authentication and recoverable user work.
class CacheClearEpoch extends Notifier<Map<CacheCategory, int>> {
  @override
  Map<CacheCategory, int> build() => {};
  int generationFor(CacheCategory category) => state[category] ?? 0;
  void invalidate(Set<CacheCategory> categories) => state = {
    ...state,
    for (final category in categories) category: (state[category] ?? 0) + 1,
  };
}

final cacheClearEpochProvider =
    NotifierProvider<CacheClearEpoch, Map<CacheCategory, int>>(
      CacheClearEpoch.new,
    );

/// Invalidate campus reads without clearing drafts, plans or the forum session.
final campusCacheEpochProvider = NotifierProvider<OfflineCacheEpoch, int>(
  OfflineCacheEpoch.new,
);

final Provider<CampusSnapshotStore> campusSnapshotStoreProvider =
    Provider<CampusSnapshotStore>((ref) {
      final store = CampusSnapshotStore(ref.watch(offlineDatabaseProvider));
      ref.listen(offlineCacheEpochProvider, (_, _) => store.invalidate());
      return store;
    });

final scheduleWidgetBridgeProvider = Provider<ScheduleWidgetBridge>((ref) {
  final bridge = ScheduleWidgetBridge();
  ref.listen(offlineCacheEpochProvider, (_, _) => bridge.invalidate());
  return bridge;
});

final scheduleWidgetLinkProvider = StreamProvider<Uri?>((ref) {
  return ref.watch(scheduleWidgetBridgeProvider).links();
});

/// Counts home-screen widget taps. The campus page opens the timetable from
/// its device snapshot once for each new value.
final scheduleWidgetEntryProvider = StateProvider<int>((ref) => 0);

/// 清除全部离线缓存(话题 + 会话 + 消息)。
///
/// 登出、401 会话失效、重新登录(进入登录页)时必须清空,否则同一设备上
/// 下一账号可读到上一账号缓存的私信/话题,造成跨账号数据泄漏。
Future<void> clearOfflineCache(
  OfflineTopicCache topicCache,
  OfflineChatCache chatCache,
  ScheduleWidgetBridge widgetBridge,
) async {
  // Production topic/chat views share one coordinated cleanup, including
  // campus and media owners. Do not repeat its sweep and database compaction.
  final sharedStorage =
      identical(topicCache, chatCache) ||
      (topicCache is DriftOfflineCache &&
          topicCache.sharesStorageWith(chatCache));
  await topicCache.clear();
  if (!sharedStorage) await chatCache.clear();
  // Publish the session's terminal widget state after category cleanup.
  await widgetBridge.clear(state: 'signedOut');
}

/// 尽力清除离线缓存,失败静默(清理失败不阻塞登出/会话失效流程,
/// 下次登出或进入登录页会重试)。
Future<void> clearOfflineCacheQuietly(
  OfflineTopicCache topicCache,
  OfflineChatCache chatCache,
  ScheduleWidgetBridge widgetBridge,
) async {
  try {
    await clearOfflineCache(topicCache, chatCache, widgetBridge);
  } catch (_) {
    // 缓存不可用时忽略。
  }
}

/// 是否持有会话令牌。
///
/// 离线回退读取前的认证门槛:无令牌(如启动时上一会话已失效但离线缓存
/// 残留)时不得读取缓存,防止未登录态渲染上一账号的私信/话题。
Future<bool> hasSessionToken(TokenStorage storage) async {
  try {
    final String? token = await storage.read();
    return token != null && token.isNotEmpty;
  } catch (_) {
    return false;
  }
}

final apiClientProvider = Provider<GfApiClient>((ref) {
  final storage = ref.watch(tokenStorageProvider);
  // 只读捕获创建时的会话世代:该 client 固定属于此会话,边界变化后其
  // 续期/401 回调一律失效。不能 watch,否则每次边界都会重建 client。
  final int sessionEpoch = ref.read(offlineCacheEpochProvider);
  final epochNotifier = ref.read(offlineCacheEpochProvider.notifier);
  final unauthorizedNotifier = ref.read(unauthorizedEventsProvider.notifier);
  return GfApiClient(
    dio: ref.watch(dioProvider),
    tokenStorage: storage,
    // --dart-define=YOURTJ_API_BASE_URL 注入;为空时必须回落到
    // GfApiClient.defaultBaseUrl(Android 模拟器 10.0.2.2),不能把
    // Dio baseUrl 显式设成 ''(否则请求打到无效 host)。
    baseUrl: AppConfig.apiBaseUrl.isNotEmpty
        ? AppConfig.apiBaseUrl
        : GfApiClient.defaultBaseUrl,
    // 旧会话请求可能在新账号登录后才带着 New-Token 返回。client 创建时
    // 捕获会话世代,边界变化后直接丢弃续期,避免覆盖新账号 token。
    onTokenRenewed: (newToken) async {
      if (!epochNotifier.isCurrent(sessionEpoch)) return;
      await storage.write(newToken);
    },
    // 仅当前会话的首个 401 可启动 teardown。同步自增世代后,同一旧
    // client 的重复 401 与迟到 New-Token 都立即失效。离线缓存按需读取,
    // 避免 client 构造时初始化 drift 数据库。
    onUnauthorized: () {
      if (!epochNotifier.isCurrent(sessionEpoch)) return;
      epochNotifier.invalidate();
      unawaited(() async {
        try {
          await storage.clear();
        } catch (_) {
          // 清理失败仍进入登录页;新登录会在缓存清理成功后覆盖旧 token。
        }
        await clearOfflineCacheQuietly(
          ref.read(offlineTopicCacheProvider),
          ref.read(offlineChatCacheProvider),
          ref.read(scheduleWidgetBridgeProvider),
        );
        unauthorizedNotifier.trigger();
      }());
    },
  );
});

class RewardAccess {
  const RewardAccess(this.owner, this.planLimit);
  final int owner;
  final int planLimit;
}

// A live response advertises the opted-in policy. Never unlock purchasing
// from an offline snapshot or a response from a previous login.
final _rewardLayout = StateProvider<RewardAccess?>((ref) {
  ref.watch(offlineCacheEpochProvider);
  return null;
});

final rewardAccessProvider = Provider<RewardAccess?>((ref) {
  final access = ref.watch(_rewardLayout);
  if (access == null) return null;
  final user = ref.watch(currentUserProvider);
  if (user.isLoading || user.hasError || user.valueOrNull?.id != access.owner) {
    return null;
  }
  return access;
});

final pageRepositoryProvider = Provider<PageRepository>((ref) {
  ref.watch(offlineCacheEpochProvider);
  var disposed = false;
  ref.onDispose(() => disposed = true);
  return PageRepository(
    ref.watch(apiClientProvider),
    onPage: (page) {
      if (disposed) return;
      final viewer = page.layout.viewer;
      final notifier = ref.read(_rewardLayout.notifier);
      if (!page.layout.site.rewardsEnabled ||
          !viewer.isAuthenticated ||
          viewer.id <= 0 ||
          viewer.requiresEmailVerification) {
        notifier.state = null;
        return;
      }
      final limit = viewer.planLimit.clamp(10, 15);
      if (notifier.state?.owner != viewer.id ||
          notifier.state?.planLimit != limit) {
        notifier.state = RewardAccess(viewer.id, limit);
      }
    },
  );
});

final topicRepositoryProvider = Provider<TopicRepository>((ref) {
  return TopicRepository(ref.watch(apiClientProvider));
});

typedef UserFollowRead = int;

int _userFollowReadOrder = 0;

int nextUserFollowReadOrder() => ++_userFollowReadOrder;

final userFollowStateProvider = ChangeNotifierProvider.autoDispose
    .family<UserFollowState, int>((ref, _) {
      ref.watch(offlineCacheEpochProvider);
      return UserFollowState(ref.watch(topicRepositoryProvider));
    });

/// One optimistic follow value shared by profile pages, lists and previews.
class UserFollowState extends ChangeNotifier {
  UserFollowState(this._repository);

  final TopicRepository _repository;
  bool? following;
  // 双向关注态（issue #1320）：服务端返回后同步给所有展示面。
  bool? mutualFollowing;
  bool busy = false;
  int _mutation = 0;
  int _lastAcceptedRead = 0;
  int _lastMutationRead = 0;
  bool _disposed = false;

  UserFollowRead beginRead() => nextUserFollowReadOrder();

  void acceptServerValue(bool value, UserFollowRead read, {bool? mutual}) {
    if (_disposed ||
        busy ||
        read <= _lastMutationRead ||
        read <= _lastAcceptedRead) {
      return;
    }
    _lastAcceptedRead = read;
    following = value;
    if (mutual != null) mutualFollowing = value && mutual;
    notifyListeners();
  }

  Future<void> toggle({required int userId, required bool fallback}) async {
    if (_disposed || busy) return;
    final previous = following ?? fallback;
    final previousMutual = mutualFollowing ?? false;
    final mutation = ++_mutation;
    _lastMutationRead = nextUserFollowReadOrder();
    following = !previous;
    mutualFollowing = false;
    busy = true;
    notifyListeners();
    try {
      final applied = await _repository.followUser(
        userId: userId,
        isFollowing: previous,
      );
      if (!_disposed && mutation == _mutation) {
        following = applied.isFollowing;
        mutualFollowing = applied.isFollowing && applied.isMutualFollowing;
      }
    } catch (_) {
      if (!_disposed && mutation == _mutation) {
        following = previous;
        mutualFollowing = previousMutual;
      }
      rethrow;
    } finally {
      if (!_disposed && mutation == _mutation) {
        busy = false;
        _mutation++;
        _lastMutationRead = nextUserFollowReadOrder();
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final postRepositoryProvider = Provider<PostRepository>((ref) {
  return PostRepository(ref.watch(apiClientProvider));
});

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository(ref.watch(apiClientProvider));
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(ref.watch(apiClientProvider));
});

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(ref.watch(apiClientProvider));
});

final fileRepositoryProvider = Provider<FileRepository>((ref) {
  return FileRepository(ref.watch(apiClientProvider));
});

final linkPreviewRepositoryProvider = Provider<LinkPreviewRepository>((ref) {
  ref.watch(offlineCacheEpochProvider);
  return LinkPreviewRepository(ref.watch(apiClientProvider));
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider));
});

final pkRepositoryProvider = Provider<PkRepository>((ref) {
  return PkRepository(ref.watch(apiClientProvider));
});

final courseRepositoryProvider = Provider<CourseRepository>((ref) {
  ref.watch(offlineCacheEpochProvider);
  ref.watch(
    cacheClearEpochProvider.select(
      (epochs) => epochs[CacheCategory.forum] ?? 0,
    ),
  );
  return CourseRepository(
    ref.watch(apiClientProvider),
    cacheTtl: const Duration(minutes: 2),
  );
});

final wikiRepositoryProvider = Provider<WikiRepository>((ref) {
  ref.watch(offlineCacheEpochProvider);
  ref.watch(
    cacheClearEpochProvider.select(
      (epochs) => epochs[CacheCategory.forum] ?? 0,
    ),
  );
  return WikiRepository(
    ref.watch(apiClientProvider),
    cacheTtl: const Duration(minutes: 5),
  );
});

final themeRepositoryProvider = Provider<ThemeRepository>((ref) {
  return ThemeRepository(ref.watch(apiClientProvider));
});

final externalLinkPolicyRepositoryProvider =
    Provider<ExternalLinkPolicyRepository>((ref) {
      return ExternalLinkPolicyRepository(ref.watch(apiClientProvider));
    });

final pushRepositoryProvider = Provider<PushRepository>((ref) {
  return PushRepository(ref.watch(apiClientProvider));
});

final contentRepositoryProvider = Provider<ContentRepository>(
  (ref) => ContentRepository(ref.watch(apiClientProvider)),
);

/// Personalized token resolution lasts for the current session. Only the
/// origin-scoped official catalog may be restored from the forum cache.
final stickerLibraryProvider = Provider<StickerLibrary>((ref) {
  const category = CacheCategory.forum;
  final epoch = ref.watch(offlineCacheEpochProvider);
  final session = ref.read(offlineCacheEpochProvider.notifier);
  final cacheEpoch = ref.watch(
    cacheClearEpochProvider.select((epochs) => epochs[category] ?? 0),
  );
  final cacheGeneration = ref.read(cacheClearEpochProvider.notifier);
  final client = ref.watch(apiClientProvider);
  final scope = CacheScope(client.baseUrl, 0, language: '');
  var active = true;
  final cache = DriftOfflineCache(
    ref.watch(offlineDatabaseProvider),
    resolveScope: () async => scope,
    sessionCurrent: () =>
        active &&
        session.isCurrent(epoch) &&
        cacheGeneration.generationFor(category) == cacheEpoch,
  );
  final library = StickerLibrary(
    StickerRepository(client),
    readCached: cache.readOfficialStickers,
    writeCached: (items, _) => cache.writeOfficialStickers(items),
  );
  ref.onDispose(() {
    active = false;
    library.dispose();
  });
  return library;
});

final campusRepositoryProvider = Provider<CampusRepository>((ref) {
  return CampusRepository(ref.watch(apiClientProvider));
});
