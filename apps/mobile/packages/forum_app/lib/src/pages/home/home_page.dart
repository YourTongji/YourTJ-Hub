import '../../realtime/realtime_updates.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:core/core.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../asset_url.dart';
import '../../widgets/logo_pull_refresh.dart';
import '../../widgets/cache_snapshot_hint.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../format.dart';
import '../../navigation/reading_window.dart';
import '../../navigation/tab_scroll_registry.dart';
import '../../theme/glass_preferences_provider.dart';
import '../../widgets/compose_menu.dart';
import '../topic/topic_page.dart';
import '../../server_messages.dart';
import '../../widgets/status_views.dart';
import '../../widgets/topic_list.dart';
import '../../widgets/root_surface.dart';
import '../../widgets/logo_motion_loader.dart';
import '../../widgets/announcement_banner.dart';
import '../../app_config.dart';
import '../../current_user.dart';
import '../../offline/drift_cache.dart';
import '../../startup_metrics.dart';

double _categoryRailHeight(BuildContext context) =>
    math.max(48, MediaQuery.textScalerOf(context).scale(13) * 1.3 + 16);

List<TabItemPayload> _homeSortTabs(
  HomeProps? props,
  CategoryNavPayload? category,
) =>
    props?.tabs ??
    (category == null
        ? const [
            TabItemPayload(key: 'latest', url: '', active: true),
            TabItemPayload(key: 'hot', url: '', active: false),
            TabItemPayload(key: 'popular', url: '', active: false),
          ]
        : const [
            TabItemPayload(key: 'latest', url: '', active: true),
            TabItemPayload(key: 'new', url: '', active: false),
          ]);

/// 首页:公告 + 话题流(web HomePage.vue 的移动端形态)。
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

enum _TopicInteractionKind { like, bookmark, repost }

/// Per-action overrides keep a failed like independent of concurrent bookmark/repost.
typedef _InteractionOverride = ({
  int revision,
  int epoch,
  bool value,
  int? count,
});

/// Each visited sort owns its request generation, pagination and reading
/// position. Switching tabs never supersedes another tab's in-flight read.
class _HomeFeedState {
  _HomeFeedState(this.sort, {this.category});

  String sort;
  final CategoryNavPayload? category;
  AsyncValue<HomeProps> page = const AsyncValue.loading();
  final List<TopicPayload> topics = [];
  bool cached = false;
  bool refreshing = false;
  bool cleared = false;
  DateTime? snapshotTime;
  bool loadingMore = false;
  String? loadMoreError;
  int loadSequence = 0;
  CancelToken? loadCancel;
  CancelToken? loadMoreCancel;
  late final PageStorageKey<String> scrollKey = PageStorageKey<String>(
    'home:${category?.id ?? 'all'}:$sort',
  );

  void cancel() {
    loadCancel?.cancel("home feed disposed");
    loadMoreCancel?.cancel("home feed disposed");
  }

  bool get collapsePinned => category == null
      ? sort != 'following'
      : page.valueOrNull?.sort == 'latest';

  final scrollToTop = GfScrollToTopController();
}

class _HomePageState extends ConsumerState<HomePage>
    with SingleTickerProviderStateMixin {
  static const String _feedModeKey = 'goose:home-feed-mode';
  late final LogoRefreshController _pullRefresh = LogoRefreshController(
    vsync: this,
  );

  String _sort = '';
  CategoryNavPayload? _category;
  String _allSort = '';
  String? _defaultRootSort;
  final _categorySorts = <int, String>{};
  String _key(String sort, CategoryNavPayload? category) =>
      category == null ? sort : 'category:${category.id}:$sort';
  String get _activeKey => _key(_sort, _category);
  final _feeds = <String, _HomeFeedState>{'': _HomeFeedState('')};
  _HomeFeedState get _activeFeed => _feeds[_activeKey]!;
  HomeProps? _navigationProps;
  bool _dailyRanking = false;
  bool _announcementCollapsed = true;
  String? _swipeLoadingFeedKey;
  int _interactionRevision = 0;
  bool _firstCardFrameRecorded = false;
  final GlobalKey _masterSurfaceKey = GlobalKey();
  int? _selectedTopicId;
  final Map<int, GlobalKey> _embeddedTopicKeys = <int, GlobalKey>{};
  bool _pinnedExpanded = false;

  GlobalKey _topicKeyFor(int topicId) {
    _embeddedTopicKeys.removeWhere((id, _) => id != topicId);
    return _embeddedTopicKeys.putIfAbsent(topicId, GlobalKey.new);
  }

  void _selectSplitTopic(TopicPayload topic) {
    if (_selectedTopicId == topic.id) return;
    setState(() => _selectedTopicId = topic.id);
  }
  final _pendingInteractions = <(int, _TopicInteractionKind)>{};
  final _interactionOverrides =
      <(int, _TopicInteractionKind), _InteractionOverride>{};
  final _returnedTopicOverrides =
      <int, ({int revision, int epoch, TopicReturnState state})>{};

  // Pending writes and writes completed after a read started override that
  // response. A refresh started after completion remains authoritative.
  List<TopicPayload> _mergeInteractions(
    List<TopicPayload> incoming,
    int readRevision,
  ) => [for (final topic in incoming) _mergeInteraction(topic, readRevision)];

  TopicPayload _mergeInteraction(TopicPayload topic, int readRevision) {
    var result = topic;
    final returned = _returnedTopicOverrides[topic.id];
    final returnRevision =
        returned != null &&
            returned.epoch == ref.read(offlineCacheEpochProvider) &&
            returned.revision > readRevision
        ? returned.revision
        : 0;
    if (returnRevision > 0) {
      final state = returned!.state;
      result = result.copyWith(
        unseen: state.unseen,
        liked: state.liked,
        bookmarked: state.bookmarked,
        reposted: state.reposted ?? result.reposted,
        likeCount: state.likeCount,
        repostCount: state.repostCount,
        replyCount: state.replyCount,
        viewCount: state.viewCount,
      );
    }
    for (final kind in _TopicInteractionKind.values) {
      final key = (topic.id, kind);
      final update = _interactionOverrides[key];
      if (update == null) continue;
      if (update.epoch != ref.read(offlineCacheEpochProvider)) {
        _interactionOverrides.remove(key);
        continue;
      }
      // Keep the revision fence for reads still running in other sorts.
      if (!_pendingInteractions.contains(key) &&
          update.revision <= math.max(readRevision, returnRevision)) {
        continue;
      }
      result = switch (kind) {
        _TopicInteractionKind.bookmark => result.copyWith(
          bookmarked: update.value,
        ),
        _TopicInteractionKind.like => result.copyWith(
          liked: update.value,
          likeCount: update.count!,
        ),
        _TopicInteractionKind.repost => result.copyWith(
          reposted: update.value,
          repostCount: update.count!,
        ),
      };
    }
    return result;
  }

  GfTopicFeedMode _feedMode = GfTopicFeedMode.card;
  List<CategoryNavPayload> _categories = const <CategoryNavPayload>[];
  GfScrollToTopController get _scrollToTopController => _activeFeed.scrollToTop;
  late final GfTabScrollRegistry _tabScrollRegistry;

  @override
  void initState() {
    super.initState();
    _tabScrollRegistry = ref.read(tabScrollRegistryProvider)
      ..register(GfShellDestination.home, _scrollToTopController);
    _restoreFeedMode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        recordStartupMilestone('startup.home_skeleton_frame_submitted');
      }
    });
    _load();
  }

  @override
  void dispose() {
    _pullRefresh.dispose();
    for (final feed in _feeds.values) {
      feed.cancel();
    }
    _tabScrollRegistry.unregister(
      GfShellDestination.home,
      _scrollToTopController,
    );
    super.dispose();
  }

  Future<void> _restoreFeedMode() async {
    try {
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      final String? stored = preferences.getString(_feedModeKey);
      if (!mounted || stored == null) return;
      setState(() {
        _feedMode = GfTopicFeedMode.values.firstWhere(
          (GfTopicFeedMode mode) => mode.name == stored,
          orElse: () => GfTopicFeedMode.card,
        );
      });
    } catch (_) {
      // Restricted storage keeps the web-compatible mobile default: card.
    }
  }

  Future<void> _setFeedMode(GfTopicFeedMode mode) async {
    if (_feedMode == mode) return;
    setState(() => _feedMode = mode);
    try {
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      await preferences.setString(_feedModeKey, mode.name);
    } catch (_) {
      // The in-memory choice remains valid for this session.
    }
  }

  void _setAnnouncementCollapsed(bool collapsed) {
    if (_announcementCollapsed == collapsed) return;
    setState(() => _announcementCollapsed = collapsed);
  }

  Future<PagePayload> _fetchFeed(_HomeFeedState feed, CancelToken cancel) {
    final repository = ref.read(pageRepositoryProvider);
    final category = feed.category;
    if (category == null) {
      return repository.home(sort: feed.sort, cancelToken: cancel);
    }
    final uri = Uri.parse(category.url);
    final path = feed.sort.isEmpty || feed.sort == 'latest'
        ? uri.path
        : '${uri.path}/l/${Uri.encodeComponent(feed.sort)}';
    return repository.fetch(
      uri.replace(path: path).toString(),
      cancelToken: cancel,
    );
  }

  HomeProps? _feedProps(PagePayload payload, _HomeFeedState feed) {
    if (feed.category == null) return parsePageProps<HomeProps>(payload);
    final category = parsePageProps<CategoryPageProps>(payload);
    if (category == null || category.category.id != feed.category!.id) {
      return null;
    }
    return HomeProps(
      sort: category.sort,
      tabs: category.tabs,
      topics: category.topics,
      pagination: category.pagination,
      announcement: const AnnouncementPayload(enabled: false, html: ''),
    );
  }

  Future<void> _load({bool silent = false, _HomeFeedState? target}) async {
    final feed = target ?? _activeFeed;
    if (!mounted || (silent && feed.cleared)) return;
    final cache = captureTopicCache(ref.read(offlineTopicCacheProvider));
    if (!cacheRequestCurrent(cache, CacheCategory.forum)) {
      setState(() => feed.cleared = true);
      return;
    }
    feed.cleared = false;
    feed.refreshing = true;
    final shouldPrecacheAvatars = !feed.page.hasValue;
    final sequence = ++feed.loadSequence;
    final revision = _interactionRevision;
    final epoch = ref.read(offlineCacheEpochProvider);
    feed.loadCancel?.cancel('home request superseded');
    feed.loadMoreCancel?.cancel('home refresh superseded');
    feed.loadingMore = false;
    feed.loadMoreError = null;
    final cancel = feed.loadCancel = CancelToken();
    final requestedSort = feed.sort;
    final cacheScopeFuture = feed.category == null
        ? _homeCacheScope()
        : Future<(int, String)?>.value(null);
    var cachedPageShown = false;
    var networkPageShown = false;
    setState(() {
      if (!silent) feed.page = const AsyncValue.loading();
    });
    final cacheShownFuture =
        (!silent
                ? () async {
                    try {
                      final scope = await cacheScopeFuture;
                      if (scope == null) return false;
                      if (cache is! OfflineHomeCache) return false;
                      final cached = await (cache as OfflineHomeCache)
                          .getHomePage(
                            accountId: scope.$1,
                            baseUrl: scope.$2,
                            sort: requestedSort,
                          );
                      if (cached == null ||
                          networkPageShown ||
                          !mounted ||
                          !cacheRequestCurrent(cache, CacheCategory.forum) ||
                          sequence != feed.loadSequence ||
                          epoch != ref.read(offlineCacheEpochProvider)) {
                        return false;
                      }
                      final cachedProps = parsePageProps<HomeProps>(cached);
                      if (cachedProps == null) return false;
                      if (shouldPrecacheAvatars) {
                        await _precacheFirstAvatars(cachedProps.topics);
                      }
                      if (networkPageShown ||
                          !mounted ||
                          !cacheRequestCurrent(cache, CacheCategory.forum) ||
                          sequence != feed.loadSequence ||
                          epoch != ref.read(offlineCacheEpochProvider)) {
                        return false;
                      }
                      setState(() {
                        feed.cached = true;
                        feed.snapshotTime = cache is DriftOfflineCache
                            ? cache.snapshotTime
                            : null;
                        feed.page = AsyncValue.data(cachedProps);
                        _navigationProps ??= cachedProps;
                        _categories = cached.layout.sidebar.categories;
                        _dailyRanking = cached.layout.dailyRanking;
                        feed.topics
                          ..clear()
                          ..addAll(
                            _mergeInteractions(cachedProps.topics, revision),
                          );
                      });
                      _recordFirstHomeContent(cachedProps.topics.isNotEmpty);
                      return true;
                    } catch (_) {
                      return false;
                    }
                  }()
                : Future<bool>.value(false))
            .then((shown) => cachedPageShown = shown);
    try {
      final PagePayload payload = await _fetchFeed(feed, cancel);
      if (!mounted ||
          !cacheRequestCurrent(cache, CacheCategory.forum) ||
          sequence != feed.loadSequence ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      final HomeProps? props = _feedProps(payload, feed);
      if (props == null) throw const FormatException('home props');
      networkPageShown = true;
      if (shouldPrecacheAvatars) {
        await _precacheFirstAvatars(props.topics);
      }
      if (!mounted ||
          !cacheRequestCurrent(cache, CacheCategory.forum) ||
          cancel.isCancelled ||
          sequence != feed.loadSequence ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      setState(() {
        feed.cached = false;
        // Resolve the root into its actual tab while retaining list and scroll.
        if (feed.category == null &&
            feed.sort.isEmpty &&
            identical(feed, _activeFeed)) {
          final actual = props.actualSort ?? props.sort;
          if (actual.isNotEmpty) {
            _defaultRootSort = actual;
          }
          if (actual.isNotEmpty && !_feeds.containsKey(actual)) {
            _feeds.remove('');
            feed.sort = actual;
            _feeds[actual] = feed;
            _sort = actual;
            _allSort = actual;
          }
        }
        feed.page = AsyncValue.data(props);
        if (feed.category == null) {
          _navigationProps = props;
          _categories = payload.layout.sidebar.categories;
          _dailyRanking = payload.layout.dailyRanking;
        }
        feed.topics.clear();
        feed.topics.addAll(_mergeInteractions(props.topics, revision));
      });
      recordStartupMilestone('startup.home_data_parsed');
      _recordFirstHomeContent(props.topics.isNotEmpty);
      final syncDefaultRoot =
          feed.category == null &&
          _defaultRootSort != null &&
          requestedSort == _defaultRootSort;
      unawaited(() async {
        try {
          final scope = await cacheScopeFuture;
          if (sequence != feed.loadSequence ||
              epoch != ref.read(offlineCacheEpochProvider) ||
              scope == null) {
            return;
          }
          if (cache is OfflineHomeCache) {
            final homeCache = cache as OfflineHomeCache;
            final sortsToPersist = <String>{
              requestedSort,
              if (syncDefaultRoot) '',
            };
            for (final sortKey in sortsToPersist) {
              await homeCache.putHomePage(
                accountId: scope.$1,
                baseUrl: scope.$2,
                sort: sortKey,
                payload: payload,
              );
            }
          }
        } catch (_) {
          // Persistent SWR is optional; the network result is already visible.
        }
      }());
    } catch (e, st) {
      if (!mounted ||
          !cacheRequestCurrent(cache, CacheCategory.forum) ||
          sequence != feed.loadSequence ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      if (cancel.isCancelled) return;
      await cacheShownFuture;
      if (!mounted ||
          !cacheRequestCurrent(cache, CacheCategory.forum) ||
          sequence != feed.loadSequence ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      if (revokesSnapshot(e)) {
        // Revoke the visible snapshot immediately, even when disk cleanup fails.
        setState(() {
          feed.cached = false;
          feed.snapshotTime = null;
          feed.page = AsyncValue.error(e, st);
          feed.topics.clear();
        });
        if (cache is DriftOfflineCache) {
          try {
            final scope = await cacheScopeFuture;
            if (scope != null) {
              await cache.removeHome(accountId: scope.$1, baseUrl: scope.$2);
            }
          } catch (_) {}
        }
        return;
      }
      if ((silent || cachedPageShown) && feed.page.hasValue) {
        showGfToast(
          context,
          AppLocalizations.of(context).refreshFailedRetained,
          error: true,
        );
      } else {
        setState(() => feed.page = AsyncValue.error(e, st));
      }
    } finally {
      if (mounted && sequence == feed.loadSequence) {
        setState(() => feed.refreshing = false);
      }
      if (identical(feed.loadCancel, cancel)) feed.loadCancel = null;
    }
  }

  Future<void> _precacheFirstAvatars(List<TopicPayload> topics) async {
    if (!mounted || topics.isEmpty) return;
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final urls = <String>{
      for (final topic in topics.take(4))
        if (topic.author.avatarUrl.isNotEmpty)
          resolveApiAssetUrl(topic.author.avatarUrl),
    };
    final providers = <ImageProvider<Object>>[
      for (final url in urls)
        ?GfAvatar.imageProviderFor(
          url,
          context: context,
          size: 40,
          devicePixelRatio: devicePixelRatio,
        ),
    ];
    if (providers.isEmpty) return;
    await Future.wait<void>(
      providers.map(
        (provider) => precacheImage(provider, context, onError: (_, _) {}),
      ),
    ).timeout(
      const Duration(milliseconds: 240),
      onTimeout: () => const <void>[],
    );
  }

  Future<(int, String)?> _homeCacheScope() async {
    CurrentUser? user;
    try {
      user = await ref.read(currentUserProvider.future);
    } catch (_) {
      // A cache identity failure must not block the network request.
    }
    final hasToken = await hasSessionToken(ref.read(tokenStorageProvider));
    final accountId = user?.id ?? (hasToken ? null : 0);
    if (accountId == null) return null;
    final baseUrl = AppConfig.apiBaseUrl.isNotEmpty
        ? AppConfig.apiBaseUrl
        : GfApiClient.defaultBaseUrl;
    return (accountId, baseUrl);
  }

  void _recordFirstHomeContent(bool hasTopics) {
    if (_firstCardFrameRecorded) return;
    _firstCardFrameRecorded = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        recordFirstHomeContentAndFullyDrawn(hasTopics: hasTopics);
      }
    });
  }

  /// 从话题详情返回:先消费详情页带回的话题增量(unseen/点赞/收藏/计数,
  /// 条目落在任何已加载页都生效),再后台请求第一页,按 id 原位更新已加载
  /// 话题的最新状态。不把第一页 payload 写入 feed.page——分页游标
  /// (nextUrl/hasNext)保留,「加载更多」从原进度继续;列表长度不回缩,
  /// 滚动位置不跳顶(MADR 0012 Preserve scroll position)。下拉刷新仍走
  /// _load(silent: true) 的整页重置语义,两条静默路径分开接线。
  Future<void> _refreshAfterReturn(_HomeFeedState feed) async {
    if (feed.cleared || feed.cached) return;
    if (!mounted) return;
    // Replies are only needed by retained profile activity pages. Once back at
    // the home feed, discard their detail handoff along with the topic handoff.
    ref.read(postReturnStatesProvider).clear();
    final returnReadRevision = _interactionRevision;
    final epoch = ref.read(offlineCacheEpochProvider);
    final Map<int, TopicReturnState> returned = Map.of(
      ref.read(topicReturnStatesProvider),
    );
    if (returned.isNotEmpty) {
      ref.read(topicReturnStatesProvider).clear();
      setState(() {
        for (final entry in returned.entries) {
          // A not-yet-loaded sort can still return an older read after this
          // detail handoff. Preserve its revision just like a local mutation.
          _returnedTopicOverrides[entry.key] = (
            revision: ++_interactionRevision,
            epoch: epoch,
            state: entry.value,
          );
          _updateLoadedTopic(
            entry.key,
            (topic) => _mergeInteraction(topic, returnReadRevision),
          );
        }
      });
    }
    if (feed.topics.isEmpty) return;
    final sequence = ++feed.loadSequence;
    final revision = _interactionRevision;
    feed.loadCancel?.cancel('home return refresh superseded');
    feed.loadMoreCancel?.cancel('home return refresh superseded');
    final cancel = feed.loadCancel = CancelToken();
    // 在途「加载更多」已随序号失效,其 finally 的同序号守卫不会清理加载态,
    // 这里必须像 _load 一样接管,否则 feed.loadingMore 卡死、分页失效。
    feed.loadingMore = false;
    feed.loadMoreError = null;
    try {
      final PagePayload payload = await _fetchFeed(feed, cancel);
      if (!mounted ||
          sequence != feed.loadSequence ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      final HomeProps? props = _feedProps(payload, feed);
      if (props == null) throw const FormatException('home props');
      final Map<int, TopicPayload> incoming = {
        for (final TopicPayload topic in props.topics) topic.id: topic,
      };
      setState(() {
        // 只原位替换已加载条目:不追加新热帖、不移除已消失条目,
        // 保证列表形状与滚动位置稳定。
        for (var i = 0; i < feed.topics.length; i++) {
          final TopicPayload? fresh = incoming[feed.topics[i].id];
          if (fresh != null) {
            feed.topics[i] = _mergeInteraction(fresh, revision);
          }
        }
      });
    } catch (_) {
      // 返回刷新失败:保留当前列表与分页进度,并按 Home 失败刷新的
      // 产品约定轻提示(docs/product/mobile-experience.md)。
      if (!mounted ||
          sequence != feed.loadSequence ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      if (cancel.isCancelled) return;
      showGfToast(
        context,
        AppLocalizations.of(context).refreshFailedRetained,
        error: true,
      );
    } finally {
      if (identical(feed.loadCancel, cancel)) feed.loadCancel = null;
    }
  }

  Future<void> _loadMore(_HomeFeedState feed) async {
    if (feed.cleared || feed.cached) return;
    final HomeProps? props = feed.page.asData?.value;
    if (props == null || !props.pagination.hasNext || feed.loadingMore) return;
    final String nextUrl = props.pagination.nextUrl;
    if (nextUrl.isEmpty) return;
    final sequence = feed.loadSequence;
    final revision = _interactionRevision;
    final epoch = ref.read(offlineCacheEpochProvider);
    final cancel = feed.loadMoreCancel = CancelToken();
    setState(() {
      feed.loadingMore = true;
      feed.loadMoreError = null;
    });
    try {
      // 真实分页:按后端 nextUrl 请求下一页(页面级数据通道)。
      final PagePayload payload = await ref
          .read(pageRepositoryProvider)
          .fetch(nextUrl, cancelToken: cancel);
      if (!mounted ||
          sequence != feed.loadSequence ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      final HomeProps? next = _feedProps(payload, feed);
      if (next == null) throw const FormatException('home pagination');
      setState(() {
        final previous = feed.page.asData?.value;
        if ((next.actualSort ?? next.sort) !=
            (previous?.actualSort ?? previous?.sort)) {
          feed.topics.clear();
        }
        final seen = feed.topics.map((topic) => topic.id).toSet();
        feed.topics.addAll(
          _mergeInteractions(
            next.topics.where((topic) => seen.add(topic.id)).toList(),
            revision,
          ),
        );
        feed.page = AsyncValue.data(next);
      });
    } catch (error) {
      if (error is ApiException && error.statusCode == 409) {
        feed.loadingMore = false;
        await _load(target: feed);
        return;
      }
      if (mounted &&
          sequence == feed.loadSequence &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        setState(
          () => feed.loadMoreError = resolveErrorMessage(
            AppLocalizations.of(context),
            error,
          ),
        );
      }
    } finally {
      if (identical(feed.loadMoreCancel, cancel)) feed.loadMoreCancel = null;
      if (mounted && sequence == feed.loadSequence) {
        setState(() => feed.loadingMore = false);
      }
    }
  }

  Future<bool> _toggleTopicInteraction(
    TopicPayload topic,
    bool target, {
    _TopicInteractionKind kind = _TopicInteractionKind.like,
  }) async {
    if (!mounted || _activeFeed.cached || _activeFeed.cleared) return false;
    final key = (topic.id, kind);
    if (!_pendingInteractions.add(key)) return false;
    final epoch = ref.read(offlineCacheEpochProvider);
    final clearEpoch =
        ref.read(cacheClearEpochProvider)[CacheCategory.forum] ?? 0;
    final topics = _activeFeed.topics;
    final index = topics.indexWhere((t) => t.id == topic.id);
    final current = index >= 0 ? topics[index] : topic;
    // 乐观更新先于请求落盘：图标与计数立即切换并记录 override（并发刷新
    // 据此折叠）；失败按字段回滚，过期会话丢弃结果，避免跨会话污染。
    final snapshot = (
      liked: current.liked,
      bookmarked: current.bookmarked,
      reposted: current.reposted,
      likeCount: current.likeCount,
      repostCount: current.repostCount,
      override: _interactionOverrides[key],
    );
    final int? optimisticCount = switch (kind) {
      _TopicInteractionKind.bookmark => null,
      _TopicInteractionKind.like => math.max(
        0,
        snapshot.likeCount + (target ? 1 : -1),
      ),
      _TopicInteractionKind.repost => math.max(
        0,
        snapshot.repostCount + (target ? 1 : -1),
      ),
    };
    final optimistic = (
      revision: ++_interactionRevision,
      epoch: epoch,
      value: target,
      count: optimisticCount,
    );
    setState(() {
      _interactionOverrides[key] = optimistic;
      _updateLoadedTopic(
        topic.id,
        (loaded) => switch (kind) {
          _TopicInteractionKind.bookmark => loaded.copyWith(bookmarked: target),
          _TopicInteractionKind.like => loaded.copyWith(
            liked: target,
            likeCount: optimisticCount!,
          ),
          _TopicInteractionKind.repost => loaded.copyWith(
            reposted: target,
            repostCount: optimisticCount!,
          ),
        },
      );
    });
    try {
      final repository = ref.read(topicRepositoryProvider);
      bool success = true;
      bool appliedValue = optimistic.value;
      int? appliedCount = optimistic.count;
      switch (kind) {
        case _TopicInteractionKind.bookmark:
          success = await repository.bookmarkTopic(
              topicId: topic.id,
              action: target ? 1 : 2,
              feedTopic: topic,
            );
        case _TopicInteractionKind.like:
          success = await repository.likeTopic(
            topicId: topic.id,
            action: target ? 1 : 2,
            feedTopic: topic,
          );
        case _TopicInteractionKind.repost:
          final applied = await repository.repostTopic(
            topicId: topic.id,
            action: target ? 1 : 2,
            feedTopic: topic,
          );
          appliedValue = applied.reposted;
          appliedCount = applied.repostCount;
      }
      if (!mounted ||
          clearEpoch !=
              (ref.read(cacheClearEpochProvider)[CacheCategory.forum] ?? 0) ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return false;
      }
      if (!success) {
        _rollbackInteraction(topic.id, kind, snapshot);
        showGfToast(
          context,
          AppLocalizations.of(context).commonLoadFailed,
          error: true,
        );
        return false;
      }
      // A read begun before completion must still retain this action, even if
      // it began after the optimistic update. A subsequent refresh is authoritative.
      _interactionOverrides[key] = (
        revision: ++_interactionRevision,
        epoch: epoch,
        value: appliedValue,
        count: appliedCount,
      );
      if (kind == _TopicInteractionKind.repost) {
        setState(() {
          _updateLoadedTopic(
            topic.id,
            (loaded) => loaded.copyWith(
              reposted: appliedValue,
              repostCount: appliedCount!,
            ),
          );
        });
      }
      return true;
    } catch (error) {
      if (mounted &&
          clearEpoch ==
              (ref.read(cacheClearEpochProvider)[CacheCategory.forum] ?? 0) &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        _rollbackInteraction(topic.id, kind, snapshot);
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
      return false;
    } finally {
      if (mounted &&
          clearEpoch ==
              (ref.read(cacheClearEpochProvider)[CacheCategory.forum] ?? 0) &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        _pendingInteractions.remove(key);
      }
    }
  }

  void _rollbackInteraction(
    int topicId,
    _TopicInteractionKind kind,
    ({
      bool? liked,
      bool? bookmarked,
      bool? reposted,
      int likeCount,
      int repostCount,
      _InteractionOverride? override,
    })
    snapshot,
  ) {
    if (!mounted) return;
    setState(() {
      final key = (topicId, kind);
      if (snapshot.override == null) {
        _interactionOverrides.remove(key);
      } else {
        _interactionOverrides[key] = snapshot.override!;
      }
      _updateLoadedTopic(
        topicId,
        (topic) => switch (kind) {
          _TopicInteractionKind.bookmark => topic.copyWith(
            bookmarked: snapshot.bookmarked,
          ),
          _TopicInteractionKind.like => topic.copyWith(
                liked: snapshot.liked,
                likeCount: snapshot.likeCount,
              ),
          _TopicInteractionKind.repost => topic.copyWith(
            reposted: snapshot.reposted,
            repostCount: snapshot.repostCount,
          ),
        },
      );
    });
  }

  void _updateLoadedTopic(
    int topicId,
    TopicPayload Function(TopicPayload) update,
  ) {
    for (final feed in _feeds.values) {
      final index = feed.topics.indexWhere((topic) => topic.id == topicId);
      if (index >= 0) {
        feed.topics[index] = update(feed.topics[index]);
      }
    }
  }

  void _activateFeed() {
    final key = _activeKey;
    final firstVisit = !_feeds.containsKey(key);
    setState(() {
      _feeds.putIfAbsent(key, () => _HomeFeedState(_sort, category: _category));
    });
    _tabScrollRegistry.register(
      GfShellDestination.home,
      _scrollToTopController,
    );
    if (firstVisit) _load();
  }

  void _switchSort(String sort, {bool fromSwipe = false}) {
    if (sort == _sort) return;
    _sort = sort;
    _swipeLoadingFeedKey = fromSwipe ? _key(sort, _category) : null;
    if (_category == null) _allSort = sort;
    _activateFeed();
  }

  void _switchCategory(CategoryNavPayload? category) {
    if (_category?.id == category?.id) return;
    _swipeLoadingFeedKey = null;
    if (_category == null) {
      _allSort = _sort;
    } else {
      _categorySorts[_category!.id] = _sort;
    }
    _category = category;
    _sort = category == null ? _allSort : (_categorySorts[category.id] ?? '');
    _activateFeed();
  }

  void _filterCategory(int id) {
    for (final category in _categories) {
      if (category.id == id) {
        _switchCategory(category);
        return;
      }
    }
    // Visible topic categories may be absent from a curated sidebar.
    for (final topic in _activeFeed.topics) {
      for (final category in topic.categories) {
        if (category.id == id && category.url.isNotEmpty) {
          _switchCategory(
            CategoryNavPayload(
              id: category.id,
              label: category.name,
              color: category.color,
              url: category.url,
            ),
          );
          return;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(
      realtimeInvalidationsProvider.select((state) => state.contentRevision),
      (_, _) {
        if (mounted) _load(silent: true);
      },
    );
    ref.listen<int>(
      cacheClearEpochProvider.select(
        (epochs) => epochs[CacheCategory.forum] ?? 0,
      ),
      (_, _) {
        for (final feed in _feeds.values) {
          feed.cancel();
          feed.loadSequence++;
          feed.topics.clear();
          feed.page = const AsyncValue.loading();
          feed.cached = false;
          feed.refreshing = false;
          feed.cleared = true;
          feed.loadingMore = false;
        }
        _pendingInteractions.clear();
        _interactionOverrides.clear();
        _returnedTopicOverrides.clear();
        _navigationProps = null;
        _defaultRootSort = null;
        _dailyRanking = false;
        _categories = [];
        _selectedTopicId = null;
        _embeddedTopicKeys.clear();
        setState(() {});
      },
    );
    ref.listen<int>(offlineCacheEpochProvider, (_, _) {
      _pendingInteractions.clear();
      _interactionOverrides.clear();
      _returnedTopicOverrides.clear();
      _selectedTopicId = null;
      _embeddedTopicKeys.clear();
      for (final feed in _feeds.values) {
        feed.cancel();
      }
      _category = null;
      _defaultRootSort = null;
      _sort = _allSort;
      _categorySorts.clear();
      _feeds
        ..clear()
        ..[_sort] = _HomeFeedState(_sort);
      _navigationProps = null;
      _dailyRanking = false;
      _categories = [];
      _tabScrollRegistry.register(
        GfShellDestination.home,
        _scrollToTopController,
      );
      // Wait until every provider has observed the new session before
      // capturing a cache lease; synchronous listeners run in registration order.
      final epoch = ref.read(offlineCacheEpochProvider);
      scheduleMicrotask(() {
        if (mounted && epoch == ref.read(offlineCacheEpochProvider)) _load();
      });
    });
    final AppLocalizations l10n = AppLocalizations.of(context);
    final categories = [
      ..._categories,
      if (_category case final active?)
        if (!_categories.any((category) => category.id == active.id)) active,
    ];
    final toolbarProps =
        _activeFeed.page.valueOrNull ??
        (_category == null ? _navigationProps : null);
    final sortKeys = [
      for (final tab in _homeSortTabs(toolbarProps, _category)) tab.key,
    ];
    // A chosen sort that is still loading must stay selected: the fallback
    // navigation props describe the previous sort, and following them would
    // pull the underline back before the new feed arrives.
    final selectedSort =
        _activeFeed.page.valueOrNull?.actualSort ??
        (_sort.isEmpty
            ? (toolbarProps?.actualSort ?? toolbarProps?.sort ?? 'latest')
            : _sort);
    final selectedSortPosition = sortKeys.indexOf(selectedSort);
    final selectedSortIndex = selectedSortPosition < 0
        ? 0
        : selectedSortPosition;
    if (_swipeLoadingFeedKey != null &&
        _feeds[_swipeLoadingFeedKey]?.page.isLoading != true) {
      _swipeLoadingFeedKey = null;
    }
    final pinnedCount = _activeFeed.collapsePinned && _activeFeed.page.hasValue
        ? _activeFeed.topics.where((topic) => topic.pinWeight > 0).length
        : 0;
    final FoldableLayoutMetrics ambientMetrics = FoldableLayoutMetrics.of(
      context,
    );
    final GfVerticalBarEdge? railEdgeOverride = ref.watch(
      railEdgeOverrideProvider,
    );
    final GfGlassClarity userClarity = ref.watch(glassClarityProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final media = MediaQuery.of(context);
        final colors = GfTheme.colorsOf(context);
        final FoldableLayoutMetrics effectiveMetrics =
            (ambientMetrics.size.width - constraints.maxWidth).abs() < 0.5 &&
                (ambientMetrics.size.height - constraints.maxHeight).abs() < 0.5
            ? ambientMetrics
            : FoldableLayoutMetrics.fromContext(
                context,
                sizeOverride: constraints.biggest,
                nativeWindow: ambientMetrics.nativeWindow,
                opticalEnvironment: ambientMetrics.opticalEnvironment,
                userRailEdgeOverride: railEdgeOverride,
                userClarity: userClarity,
              );
        final window = ReadingWindowScope.maybeOf(context);
        final bool useSplit =
            effectiveMetrics.supportsSplitView &&
            effectiveMetrics.textScale <= 1.4;
        Widget buildFeedSurface(BuildContext context, BoxConstraints pane) {
          // Keep the logo centred even when the rail moves to the other side.
          // Measure the actual pane, after the split has consumed its gutter.
          final available =
              pane.maxWidth - MediaQuery.paddingOf(context).horizontal;
          final trailing =
              8 + 44 + 4 + 44 + GfAppBar.headerTrailingInset(context);
          final headerCompose = available >= 48 + 2 * trailing;
          final actionClearance = headerCompose && pinnedCount <= 1
              ? 0.0
              : 72.0;
          return RootSurface(
            swipeTabIndex: selectedSortIndex,
            swipeTabCount: sortKeys.length,
            onSwipeTabChanged: (index) =>
                _switchSort(sortKeys[index], fromSwipe: true),
            titleWidget: IconButton(
              key: const ValueKey<String>('home-logo-scroll-to-top'),
              onPressed: () => unawaited(_scrollToTopController.scrollToTop()),
              tooltip: l10n.commonBackToTop,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 48, height: 48),
              icon: RefreshingLogo(controller: _pullRefresh),
            ),
            headerStretch: _pullRefresh.stretch,
            contentShift: _pullRefresh.contentShift,
            showComposeAction: !headerCompose,
            actionAccessory: pinnedCount <= 1
                ? null
                : GfFloatingStatusPill(
                    key: const ValueKey<String>('home-pinned-status-pill'),
                    collapsible: true,
                    collapsed: !_pinnedExpanded,
                    symbol: 'pin-filled',
                    label: _pinnedExpanded
                        ? l10n.announcementCollapseAction
                        : l10n.homePinnedTopics(pinnedCount),
                    onPressed: () {
                      setState(() => _pinnedExpanded = !_pinnedExpanded);
                      if (_pinnedExpanded) {
                        unawaited(_scrollToTopController.scrollToTop());
                      }
                    },
                  ),
            actions: [
              if (headerCompose) ...[
                Builder(
                  builder: (anchor) => GfGlassIconButton.tinted(
                    key: const ValueKey('root-compose-action'),
                    tooltip: l10n.navPublish,
                    symbol: 'plus',
                    onPressed: () => showComposeMenu(anchor),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              GfGlassIconButton.regular(
                symbol: 'search',
                tooltip: l10n.commonSearch,
                size: 40,
                onPressed: () => context.push('/search'),
              ),
            ],
            toolbarHeight:
                GfTabBar.heightFor(context) +
                (categories.isEmpty ? 0 : _categoryRailHeight(context)),
            toolbar: _HomeToolbar(
              dailyRanking: _dailyRanking,
              props: toolbarProps,
              categories: categories,
              activeCategory: _category,
              onCategorySelected: _switchCategory,
              selected: selectedSort,
              feedMode: _feedMode,
              onSelected: _switchSort,
              onFeedModeSelected: _setFeedMode,
            ),
            statusBarScrollToTopController: _activeFeed.scrollToTop,
            body: (top, bottom) => GfScrollToTop(
              key: _activeFeed.scrollKey,
              semanticLabel: l10n.commonBackToTop,
              controller: _activeFeed.scrollToTop,
              showButton: false,
              builder: (_, controller) => _buildFeed(
                _activeFeed,
                controller,
                top,
                bottom + actionClearance,
                splitActive: useSplit,
              ),
            ),
            swipePageKey: (index) => _key(sortKeys[index], _category),
            swipePageBuilder: (index, top, bottom) {
              if (index < 0 || index >= sortKeys.length) {
                return const LogoMotionLoader();
              }
              final sort = sortKeys[index];
              final feed = _sort.isEmpty && sort == selectedSort
                  ? _activeFeed
                  : _feeds[_key(sort, _category)];
              if (feed == null) {
                return const LogoMotionLoader(showMessage: true);
              }
              return GfScrollToTop(
                key: feed.scrollKey,
                semanticLabel: l10n.commonBackToTop,
                controller: feed.scrollToTop,
                showButton: false,
                builder: (_, controller) => _buildFeed(
                  feed,
                  controller,
                  top,
                  bottom + actionClearance,
                  swipePreview: true,
                  splitActive: useSplit,
                ),
              );
            },
          );
        }

        final surface = LayoutBuilder(
          key: _masterSurfaceKey,
          builder: buildFeedSurface,
        );
        final int? selectedId = _selectedTopicId;
        final Widget masterPane;
        if (useSplit || constraints.maxWidth <= 720) {
          masterPane = surface;
        } else {
          // Large-text (> 1.4x) wide single-column fallback: center cleanly at
          // 720pt without duplicating ReadingWindow vertical borders (D-07).
          final bool boundedByWindow = ReadingPageWindowScope.isBoundedOf(
            context,
          );
          final double gutter = math.max(0.0, (constraints.maxWidth - 720) / 2);
          EdgeInsets columnInsets(EdgeInsets insets) => insets.copyWith(
            left: math.max(0, insets.left - gutter),
            right: math.max(0, insets.right - gutter),
          );
          masterPane = ColoredBox(
            color: colors.canvasGrouped,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: !boundedByWindow && gutter > 0
                        ? Border.symmetric(
                            vertical: BorderSide(
                              color: colors.separator,
                              width: gfHairline(context),
                            ),
                          )
                        : null,
                  ),
                  position: DecorationPosition.foreground,
                  child: LayoutBuilder(
                    builder: (context, innerConstraints) => MediaQuery(
                      data: media.copyWith(
                        size: Size(
                          innerConstraints.maxWidth,
                          innerConstraints.maxHeight,
                        ),
                        padding: columnInsets(media.padding),
                        viewPadding: columnInsets(media.viewPadding),
                      ),
                      child: surface,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final FoldableLayoutMetrics splitMetrics = useSplit
            ? effectiveMetrics
            : FoldableLayoutMetrics.resolve(
                size: Size(
                  math.min(constraints.maxWidth, 720),
                  constraints.maxHeight,
                ),
                safeArea: media.padding,
                textScale: effectiveMetrics.textScale,
                nativeWindow: effectiveMetrics.nativeWindow,
                opticalEnvironment: effectiveMetrics.opticalEnvironment,
                userRailEdgeOverride: railEdgeOverride,
                userClarity: userClarity,
              );

        // A folded reader is still inside the Home branch. TopicPage owns
        // its safe-area padding, and the keyboard temporarily hides the dock.
        final dockInset =
            !useSplit &&
                selectedId != null &&
                window?.hasRail == false &&
                media.viewInsets.bottom == 0
            ? RootSurface.navigationMetricsOf(context).contentBottomInset -
                  media.padding.bottom
            : 0.0;
        return GfAdaptiveSplitView(
          preset: GfSplitPreset.forum,
          metrics: splitMetrics,
          // A tablet sidebar already sits outside this column. Only an
          // overlaid thumb rail needs a corridor inside the split.
          reserveRailSpace: window?.edgeNavigation ?? true,
          master: masterPane,
          showDetailOnSinglePane: selectedId != null,
          detail: selectedId == null
              ? null
              : Padding(
                  padding: EdgeInsets.only(bottom: dockInset),
                  child: TopicPage(
                    key: _topicKeyFor(selectedId),
                    topicId: selectedId,
                    embedded: true,
                    onBackOverride: () =>
                        setState(() => _selectedTopicId = null),
                    onExpandFullScreen: () => context.push('/p/$selectedId'),
                  ),
                ),
          emptyDetail: _HomeSplitEmptyDetail(l10n: l10n),
        );
      },
    );
  }

  Widget _buildFeed(
    _HomeFeedState feed,
    ScrollController controller,
    double top,
    double bottom, {
    bool swipePreview = false,
    bool splitActive = false,
  }) {
    final l10n = AppLocalizations.of(context);
    if (feed.cleared) {
      return Padding(
        padding: EdgeInsets.only(top: top),
        child: CacheSnapshotHint(
          cleared: true,
          onRetry: () => _load(target: feed),
        ),
      );
    }
    return feed.page.when(
      loading: () => Padding(
        padding: EdgeInsets.only(top: top, bottom: bottom),
        child: LogoMotionLoader(
          showMessage:
              swipePreview ||
              _swipeLoadingFeedKey == _key(feed.sort, feed.category) ||
              (feed.sort.isEmpty && feed.category == null),
        ),
      ),
      error: (e, _) => Padding(
        padding: EdgeInsets.only(top: top, bottom: bottom),
        child: GfErrorRetry(
          message: resolveErrorMessage(l10n, e),
          onRetry: () => _load(target: feed),
        ),
      ),
      data: (props) {
        return LogoPullRefresh(
          controller: _pullRefresh,
          enabled: !swipePreview,
          onRefresh: () => _load(silent: true, target: feed),
          child: GfTopicList(
            loadMoreError: feed.loadMoreError,
            controller: controller,
            padding: EdgeInsets.only(top: top, bottom: bottom),
            header:
                !feed.cached &&
                    AnnouncementBanner.itemsOf(props.announcement).isEmpty
                ? null
                : Column(
                    children: [
                      if (feed.cached)
                        CacheSnapshotHint(
                          savedAt: feed.snapshotTime,
                          refreshing: feed.refreshing,
                          onRetry: () => _load(silent: true, target: feed),
                        ),
                      AnnouncementBanner(
                        announcement: props.announcement,
                        collapsed: _announcementCollapsed,
                        onCollapsedChanged: _setAnnouncementCollapsed,
                      ),
                    ],
                  ),
            loading: feed.loadingMore,
            topics: feed.topics,
            hiddenCategoryId: feed.category?.id,
            onCategorySelected: _filterCategory,
            stickerLibrary: ref.watch(stickerLibraryProvider),
            feedMode: _feedMode,
            collapsePinned: feed.collapsePinned,
            pinnedExpanded: _pinnedExpanded,
            onPinnedExpandedChanged: (expanded) =>
                setState(() => _pinnedExpanded = expanded),
            selectedTopicId: splitActive ? _selectedTopicId : null,
            onSelectTopic: splitActive ? _selectSplitTopic : null,
            onFirstMediaFrame: recordFirstHomeMediaFrame,
          onRepostTopic: feed.cached
              ? null
              : (topic, target) => _toggleTopicInteraction(
                  topic,
                  target,
                  kind: _TopicInteractionKind.repost,
                ),
            onLikeTopic: feed.cached ? null : _toggleTopicInteraction,
            onBookmarkTopic: feed.cached
                ? null
              : (topic, target) => _toggleTopicInteraction(
                  topic,
                  target,
                  kind: _TopicInteractionKind.bookmark,
                ),
            onReturnFromTopic: () => _refreshAfterReturn(feed),
            hasMore: !feed.cached && props.pagination.hasNext,
            onLoadMore: () => _loadMore(feed),
          ),
        );
      },
    );
  }
}

class _HomeSplitEmptyDetail extends StatelessWidget {
  const _HomeSplitEmptyDetail({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    return ColoredBox(
      key: const ValueKey<String>('home-split-empty-detail'),
      color: colors.canvasGrouped,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GfGlassSurface.regular(
                shape: GfGlassShape.circle,
                elevation: false,
                padding: const EdgeInsets.all(16),
                child: GfSymbol(
                  'message-circle',
                  size: 28,
                  color: colors.iconMuted,
                ),
              ),
              const SizedBox(height: 12),
              GfText(
                l10n.topicTitle,
                style: typography.bodyStrong.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeToolbar extends ConsumerWidget {
  const _HomeToolbar({
    required this.dailyRanking,
    required this.props,
    required this.categories,
    required this.selected,
    required this.feedMode,
    required this.onSelected,
    required this.onFeedModeSelected,
    required this.activeCategory,
    required this.onCategorySelected,
  });

  final HomeProps? props;
  final bool dailyRanking;
  final CategoryNavPayload? activeCategory;
  final ValueChanged<CategoryNavPayload?> onCategorySelected;
  final List<CategoryNavPayload> categories;
  final String selected;
  final GfTopicFeedMode feedMode;
  final ValueChanged<String> onSelected;
  final ValueChanged<GfTopicFeedMode> onFeedModeSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 选中项:显式 selected 优先;为空时回退到服务端标记的 active tab。
    final tabs = _homeSortTabs(props, activeCategory);
    String effective = selected;
    if (effective.isEmpty) {
      for (final tab in tabs) {
        if (tab.active) {
          effective = tab.key;
          break;
        }
      }
    }
    final AppLocalizations l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: GfTabBar(
                tabs: [
                  for (final tab in tabs)
                    GfTab(
                      label: _sortTabLabel(context, tab.key, tab.label ?? ''),
                      value: tab.key,
                    ),
                ],
                selected: effective,
                onSelected: (value) => onSelected(value as String),
              ),
            ),
            // Two layouts, so one tap switches; the glyph and label name the
            // layout the tap switches to.
            GfGlassIconButton.regular(
              tooltip: feedMode == GfTopicFeedMode.card
                  ? l10n.homeFeedSwitchToList
                  : l10n.homeFeedSwitchToCard,
              symbol: feedMode == GfTopicFeedMode.card
                  ? 'list-square'
                  : 'layout-grid',
              size: 44,
              iconSize: 19,
              elevation: false,
              onPressed: () => onFeedModeSelected(
                feedMode == GfTopicFeedMode.card
                    ? GfTopicFeedMode.list
                    : GfTopicFeedMode.card,
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        if (categories.isNotEmpty)
          _CategoryRail(
            categories: categories,
            selectedId: activeCategory?.id,
            onSelected: onCategorySelected,
          ),
      ],
    );
  }

  /// Known feed labels follow the app locale; custom server tabs retain their label.
  String _sortTabLabel(BuildContext context, String key, String label) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return switch (key) {
      'latest' => l10n.sortLatest,
      'hot' => l10n.sortHot,
      'popular' => dailyRanking ? l10n.sortDaily : l10n.sortPopular,
      'following' => l10n.sortFollowing,
      'for_you' => l10n.sortForYou,
      'new' => l10n.sortNew,
      _ => label.isNotEmpty ? label : key,
    };
  }
}

class _CategoryRail extends StatefulWidget {
  const _CategoryRail({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  final List<CategoryNavPayload> categories;
  final int? selectedId;
  final ValueChanged<CategoryNavPayload?> onSelected;

  @override
  State<_CategoryRail> createState() => _CategoryRailState();
}

class _CategoryRailState extends State<_CategoryRail> {
  final _controller = ScrollController();
  final _itemKeys = <int?, GlobalKey>{};
  bool _revealScheduled = false;

  @override
  void initState() {
    super.initState();
    _revealSelected();
  }

  @override
  void didUpdateWidget(covariant _CategoryRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId) _revealSelected();
  }

  void _revealSelected() {
    if (_revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      if (!mounted || !_controller.hasClients) return;
      final target = _itemKeys[widget.selectedId]?.currentContext
          ?.findRenderObject();
      if (target == null || !target.attached) return;
      // Address only this horizontal position, never a reading-list ancestor.
      unawaited(
        _controller.position.ensureVisible(
          target,
          alignment: .5,
          duration:
              MediaQuery.disableAnimationsOf(context) ||
                  !TickerMode.valuesOf(context).enabled
              ? Duration.zero
              : GfMotion.content,
          curve: GfMotion.enterCurve,
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = <CategoryNavPayload?>[null, ...widget.categories];
    final ids = items.map((item) => item?.id).toSet();
    _itemKeys.removeWhere((id, _) => !ids.contains(id));
    final colors = GfTheme.colorsOf(context);
    return NotificationListener<ScrollNotification>(
      onNotification: (_) => true,
      child: SizedBox(
        height: _categoryRailHeight(context),
        child: SingleChildScrollView(
          key: const ValueKey('home-category-rail'),
          controller: _controller,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (var index = 0; index < items.length; index++) ...[
                if (index > 0) const SizedBox(width: 6),
                KeyedSubtree(
                  key: _itemKeys.putIfAbsent(items[index]?.id, GlobalKey.new),
                  child: _CategoryPill(
                    key: ValueKey('home-category-${items[index]?.id ?? 'all'}'),
                    label:
                        items[index]?.label ??
                        AppLocalizations.of(context).homeAllCategories,
                    color: items[index] == null
                        ? colors.primary
                        : colorFromHex(items[index]!.color),
                    selected: widget.selectedId == items[index]?.id,
                    onTap: () => widget.onSelected(items[index]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact borderless category capsule; its touch target stays at least 44px high.
class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    super.key,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : GfMotion.content;
    final pillHeight = math.max(
      28.0,
      MediaQuery.textScalerOf(context).scale(13) * 1.3 + 10,
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(GfRadius.full),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: GfControl.touch),
            child: Center(
              child: AnimatedContainer(
                duration: duration,
                curve: GfMotion.enterCurve,
                height: pillHeight,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: selected
                      ? colors.primarySoft
                      : colors.surfaceTonal.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(GfRadius.full),
                  border: Border.all(
                    color: selected
                        ? colors.primary.withValues(alpha: 0.28)
                        : colors.separator.withValues(alpha: 0.6),
                    width: gfPhysicalHairline(context),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (selected)
                      GfSymbol('check', size: 12.5, color: colors.primary)
                    else
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    const SizedBox(width: 5),
                    GfText(
                      label,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: selected ? colors.primary : colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
