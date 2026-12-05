import '../../widgets/user_decoration.dart';
import '../../widgets/user_profile_preview.dart';
import 'package:dio/dio.dart';

import '../../private_notes.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'package:core/core.dart';

import 'notification_text.dart';
import 'notification_target.dart';
import '../../widgets/app_refresh_indicator.dart';
import '../../server_messages.dart';

import '../../../l10n/app_localizations.dart';
import '../../format.dart';
import '../../asset_url.dart';
import '../../providers.dart';
import '../../navigation/tab_scroll_registry.dart';
import '../../navigation/shell_sections.dart';
import '../../widgets/root_surface.dart';
import '../../widgets/logo_motion_loader.dart';
import '../../widgets/status_views.dart';
import '../../realtime/realtime_updates.dart';

/// Notification categories in display order with their glyphs, shared by the
/// page's tab bar and the dock's long-press menu.
const notificationCategories = <(String, String)>[
  ('all', 'layers-filled'),
  ('mentions', 'at-sign-filled'),
  // The reply action's arrow: the speech bubble belongs to the Messages dock.
  ('replies', 'corner-down-left-filled'),
  ('likes', 'heart-filled'),
  ('following', 'user-round-check-filled'),
  ('system', 'bullhorn-filled'),
];

String notificationCategoryLabel(AppLocalizations l10n, String category) =>
    switch (category) {
      'mentions' => l10n.notificationsMentions,
      'replies' => l10n.notificationsReplies,
      'likes' => l10n.notificationsLikes,
      'following' => l10n.notificationsFollowing,
      'system' => l10n.notificationsSystem,
      _ => l10n.notificationsAll,
    };

/// 通知页(web notifications.index 的移动端形态):
/// 通知列表 + 未读标记 + 全部已读 + all/unread 筛选 + 点击跳转。
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  AsyncValue<NotificationListResponse> _list = const AsyncValue.loading();
  String _filter = 'all';
  String _category = 'all';
  static final _categories = [
    for (final (category, _) in notificationCategories) category,
  ];
  String? _swipeLoadingFilter;
  int _cursor = 0;
  final List<NotificationPayload> _items = [];
  bool _loadingMore = false;
  bool _refreshing = false;
  bool _markingAll = false;
  int _generation = 0;
  CancelToken? _loadCancel;
  CancelToken? _loadMoreCancel;
  String? _loadMoreError;
  final Set<int> _reading = {};
  final Set<int> _acknowledged = {};
  final Map<int, String> _readErrors = {};
  final _scrolls = <String, GfScrollToTopController>{};
  GfScrollToTopController _scrollFor(String filter) =>
      _scrolls.putIfAbsent(filter, GfScrollToTopController.new);
  GfScrollToTopController get _scroll => _scrollFor('$_category:$_filter');
  late final GfTabScrollRegistry _registry;
  int _seenRealtimeRevision = 0;
  bool _realtimeDirty = false;

  @override
  void dispose() {
    _generation++;
    _loadCancel?.cancel('notifications disposed');
    _loadMoreCancel?.cancel('notifications disposed');
    _registry.unregister(GfShellDestination.notifications, _scroll);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final requested = ref
        .read(shellSectionsProvider)
        .take(GfShellDestination.notifications);
    if (requested != null && _categories.contains(requested)) {
      _category = requested;
    }
    _registry = ref.read(tabScrollRegistryProvider)
      ..register(GfShellDestination.notifications, _scroll);
    _seenRealtimeRevision = ref
        .read(realtimeInvalidationsProvider)
        .notificationsRevision;
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final revision = ref
        .read(realtimeInvalidationsProvider)
        .notificationsRevision;
    if (TickerMode.valuesOf(context).enabled &&
        revision != _seenRealtimeRevision) {
      _seenRealtimeRevision = revision;
      _load(silent: true);
    }
  }

  Future<void> _load({bool silent = false}) async {
    if (silent && _refreshing) {
      _realtimeDirty = true;
      return;
    }
    _loadCancel?.cancel('notifications request superseded');
    _loadMoreCancel?.cancel('notifications refresh superseded');
    final cancel = _loadCancel = CancelToken();
    final generation = ++_generation;
    final epoch = ref.read(offlineCacheEpochProvider);
    final filter = _filter;
    final category = _category;
    _refreshing = true;
    _loadingMore = false;
    if (!silent) {
      setState(() {
        _loadMoreError = null;
        _list = const AsyncValue.loading();
      });
    }
    try {
      final resp = await ref
          .read(notificationRepositoryProvider)
          .fetchNotifications(
            filter: filter,
            category: category,
            cursor: 0,
            cancelToken: cancel,
          );
      if (!_current(generation, epoch)) return;
      final confirmedRead = resp.items
          .where((item) => item.isRead)
          .map((item) => item.id)
          .toSet();
      setState(() {
        _readErrors.removeWhere((id, _) => confirmedRead.contains(id));
        _loadMoreError = null;
        _list = AsyncValue.data(resp);
        _items.clear();
        _items.addAll(_mergeRead(resp.items));
        _cursor = resp.nextCursor;
      });
    } catch (e, st) {
      if (!_current(generation, epoch) || cancel.isCancelled) return;
      if (silent && _list.hasValue) {
        _showError(e);
      } else {
        setState(() => _list = AsyncValue.error(e, st));
      }
    } finally {
      if (identical(_loadCancel, cancel)) _loadCancel = null;
      if (_current(generation, epoch)) {
        setState(() => _refreshing = false);
        if (_realtimeDirty) {
          _realtimeDirty = false;
          _load(silent: true);
        }
      }
    }
  }

  bool _current(int generation, int epoch) =>
      mounted &&
      generation == _generation &&
      epoch == ref.read(offlineCacheEpochProvider);

  Iterable<NotificationPayload> _mergeRead(List<NotificationPayload> items) =>
      items
          .map(
            (item) => _acknowledged.contains(item.id)
                ? item.copyWith(isRead: true)
                : item,
          )
          .where((item) => _filter != 'unread' || !item.isRead);

  void _showError(Object error) => showGfToast(
    context,
    resolveErrorMessage(AppLocalizations.of(context), error),
    error: true,
  );

  void _selectFilter(String filter, {bool fromSwipe = false}) {
    if (filter == _filter) return;
    _swipeLoadingFilter = fromSwipe ? filter : null;
    setState(() => _filter = filter);
    _registry.register(
      GfShellDestination.notifications,
      _scrollFor('$_category:$filter'),
    );
    _load();
  }

  void _selectCategory(String category, {bool fromSwipe = false}) {
    if (_category == category) return;
    _swipeLoadingFilter = fromSwipe ? _filter : null;
    setState(() => _category = category);
    _registry.register(GfShellDestination.notifications, _scroll);
    _load();
  }

  Future<void> _loadMore() async {
    final l10n = AppLocalizations.of(context);
    final resp = _list.valueOrNull;
    if (resp == null || !resp.hasNext || _loadingMore || _refreshing) return;
    final generation = _generation;
    final epoch = ref.read(offlineCacheEpochProvider);
    final cancel = _loadMoreCancel = CancelToken();
    final cursor = _cursor;
    final filter = _filter;
    final category = _category;
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    try {
      final next = await ref
          .read(notificationRepositoryProvider)
          .fetchNotifications(
            filter: filter,
            category: category,
            cursor: cursor,
            cancelToken: cancel,
          );
      if (!_current(generation, epoch)) return;
      final seen = _items.map((item) => item.id).toSet();
      final additions = _mergeRead(
        next.items,
      ).where((item) => seen.add(item.id)).toList();
      if (next.hasNext && next.nextCursor == cursor && additions.isEmpty) {
        setState(() => _loadMoreError = l10n.commonLoadFailed);
        return;
      }
      setState(() {
        _items.addAll(additions);
        _cursor = next.nextCursor;
        _list = AsyncValue.data(next);
      });
    } catch (error) {
      if (!_current(generation, epoch) || cancel.isCancelled) return;
      setState(
        () => _loadMoreError = resolveErrorMessage(
          AppLocalizations.of(context),
          error,
        ),
      );
    } finally {
      if (identical(_loadMoreCancel, cancel)) _loadMoreCancel = null;
      if (_current(generation, epoch)) setState(() => _loadingMore = false);
    }
  }

  Future<void> _markAllRead() async {
    if (_markingAll || _reading.isNotEmpty) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    final ids = _items.map((item) => item.id).toSet();
    setState(() => _markingAll = true);
    try {
      final ok = await ref
          .read(notificationRepositoryProvider)
          .markAllNotificationsRead();
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      if (!ok) {
        throw const ApiException(
          fallbackMessage: 'Notification read was not acknowledged',
        );
      }
      setState(() {
        _acknowledged.addAll(ids);
        _readErrors.clear();
        final items = _mergeRead(_items).toList();
        _items
          ..clear()
          ..addAll(items);
        // Supersede a read started before this acknowledged mutation.
        _generation++;
        _refreshing = false;
      });
      await _load(silent: true);
    } catch (error) {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        _showError(error);
      }
    } finally {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        setState(() => _markingAll = false);
      }
    }
  }

  Future<void> _markRead(NotificationPayload n) async {
    if (n.isRead ||
        _acknowledged.contains(n.id) ||
        _reading.contains(n.id) ||
        _markingAll) {
      return;
    }
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() {
      _reading.add(n.id);
      _readErrors.remove(n.id);
    });
    try {
      final ok = await ref
          .read(notificationRepositoryProvider)
          .markNotificationRead(notificationId: n.id);
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      if (!ok) {
        throw const ApiException(
          fallbackMessage: 'Notification read was not acknowledged',
        );
      }
      setState(() {
        _acknowledged.add(n.id);
        for (int i = 0; i < _items.length; i++) {
          if (_items[i].id == n.id) {
            _items[i] = _items[i].copyWith(isRead: true);
          }
        }
        if (_filter == 'unread') _items.removeWhere((item) => item.id == n.id);
      });
    } catch (error) {
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      setState(
        () => _readErrors[n.id] = resolveErrorMessage(
          AppLocalizations.of(context),
          error,
        ),
      );
      _showError(error);
    } finally {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        setState(() => _reading.remove(n.id));
      }
    }
  }

  /// 点击通知:标记已读 + 跳转(web targetURL/actorURL 语义)。
  /// - 话题通知 → /p/:topicId
  /// - 关注/徽章 → /u/:actorId
  void _openNotification(NotificationPayload n) {
    _markRead(n);
    final target = notificationTarget(n);
    if (target != null) context.push(target);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(realtimeInvalidationsProvider, (previous, next) {
      if (previous?.notificationsRevision == next.notificationsRevision ||
          !TickerMode.valuesOf(context).enabled) {
        return;
      }
      _seenRealtimeRevision = next.notificationsRevision;
      _load(silent: true);
    });
    ref.listen(shellSectionsProvider, (_, sections) {
      final requested = sections.take(GfShellDestination.notifications);
      if (requested != null && _categories.contains(requested)) {
        _selectCategory(requested);
      }
    });
    ref
        .read(shellSectionsProvider)
        .report(GfShellDestination.notifications, _category);
    final AppLocalizations l10n = AppLocalizations.of(context);
    ref.listen<int>(offlineCacheEpochProvider, (_, _) {
      _generation++;
      _loadCancel?.cancel('notifications session changed');
      _loadMoreCancel?.cancel('notifications session changed');
      _loadingMore = false;
      _items.clear();
      _acknowledged.clear();
      _reading.clear();
      _readErrors.clear();
      _markingAll = false;
      _refreshing = false;
      _realtimeDirty = false;
      _cursor = 0;
      _load();
    });

    if (_swipeLoadingFilter == _filter && !_list.isLoading) {
      _swipeLoadingFilter = null;
    }
    return RootSurface(
      swipeTabIndex: _categories.indexOf(_category),
      swipeTabCount: _categories.length,
      onSwipeTabChanged: (index) =>
          _selectCategory(_categories[index], fromSwipe: true),
      swipePageKey: (index) => '${_categories[index]}:$_filter',
      swipePageBuilder: (index, top, bottom) =>
          const LogoMotionLoader(showMessage: true),
      title: l10n.notificationsTitle,
      showComposeAction: false,
      statusBarScrollToTopController: _scroll,
      actions: <Widget>[
        if (_markingAll)
          SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Semantics(
                label: l10n.commonLoading,
                liveRegion: true,
                child: const GfLoadingIndicator(small: true),
              ),
            ),
          )
        else
          GfIconButton(
            symbol: 'check-check',
            size: 44,
            tooltip: l10n.notificationsMarkAllRead,
            onPressed: _reading.isNotEmpty ? null : _markAllRead,
          ),
      ],
      toolbarHeight: GfTabBar.heightFor(context),
      // One row: categories scroll under an edge fade, and the unread filter
      // stays reachable at the trailing end because it combines with each.
      toolbar: Row(
        children: [
          Expanded(
            child: GfTabBar(
              selectedSymbolOnly: true,
              tabs: <GfTab>[
                for (final (category, symbol) in notificationCategories)
                  GfTab(
                    label: notificationCategoryLabel(l10n, category),
                    value: category,
                    symbol: symbol,
                  ),
              ],
              selected: _category,
              onSelected: (Object value) => _selectCategory(value as String),
            ),
          ),
          SizedBox(
            height: 18,
            width: gfHairline(context),
            child: ColoredBox(color: GfTheme.colorsOf(context).separator),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: GfSpace.sm,
              end: GfSpace.md,
            ),
            child: GfSelectTag(
              label: l10n.notificationsUnread,
              selected: _filter == 'unread',
              onChanged: (value) => _selectFilter(value ? 'unread' : 'all'),
            ),
          ),
        ],
      ),
      body: (top, bottom) => Column(
        children: [
          Expanded(
            child: _list.when(
              loading: () =>
                  LogoMotionLoader(showMessage: _swipeLoadingFilter == _filter),
              error: (e, _) => GfErrorRetry(
                message: resolveErrorMessage(l10n, e),
                onRetry: _load,
              ),
              data: (resp) => GfScrollToTop(
                controller: _scroll,
                semanticLabel: l10n.commonBackToTop,
                threshold: 360,
                showButton: false,
                builder: (BuildContext context, ScrollController controller) {
                  return AppRefreshIndicator(
                    edgeOffset: top,
                    onRefresh: () => _load(silent: true),
                    child: _items.isEmpty && !resp.hasNext
                        ? CustomScrollView(
                            controller: controller,
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: <Widget>[
                              SliverFillRemaining(
                                hasScrollBody: false,
                                child: Padding(
                                  padding: EdgeInsets.only(
                                    top: top,
                                    bottom: bottom,
                                  ),
                                  child: GfEmpty(
                                    message: _filter == 'unread'
                                        ? l10n.notificationsUnreadEmpty
                                        : l10n.notificationsEmpty,
                                    description: _filter == 'unread'
                                        ? l10n.notificationsUnreadEmptyDescription
                                        : l10n.notificationsEmptyDescription,
                                    symbol: 'bell',
                                    action: GfButton(
                                      label: _filter == 'unread'
                                          ? l10n.notificationsAll
                                          : l10n.navHome,
                                      onPressed: () {
                                        if (_filter == 'unread') {
                                          _selectFilter('all');
                                        } else {
                                          context.go('/');
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            controller: controller,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.only(top: top, bottom: bottom),
                            itemCount: _items.length + 1,
                            separatorBuilder: (context, _) => GfDivider(
                              inset: 16,
                              color: GfTheme.colorsOf(context).separator,
                            ),
                            itemBuilder: (context, i) {
                              if (i == _items.length) {
                                return GfListFooter(
                                  key: ValueKey((
                                    _category,
                                    _filter,
                                    _generation,
                                  )),
                                  progressKey: (_cursor, _items.length),
                                  error: _loadMoreError,
                                  loading: _loadingMore,
                                  hasMore: resp.hasNext,
                                  onLoadMore: _loadMore,
                                );
                              }
                              final NotificationPayload n = _items[i];
                              final (
                                String symbol,
                                GfNotificationTone tone,
                              ) = switch (notificationAppeal(n).isNotEmpty
                                  ? notificationAppeal(n)
                                  : notificationEvent(n)) {
                                'appealSubmitted' => (
                                  'undo-2',
                                  GfNotificationTone.info,
                                ),
                                'appealApproved' => (
                                  'circle-check',
                                  GfNotificationTone.success,
                                ),
                                'appealRejected' => (
                                  'circle-alert',
                                  GfNotificationTone.warning,
                                ),
                                'appealStale' => (
                                  'circle',
                                  GfNotificationTone.info,
                                ),
                                'like' => (
                                  'heart-filled',
                                  GfNotificationTone.like,
                                ),
                                'follow' => (
                                  'user-round-plus',
                                  GfNotificationTone.success,
                                ),
                                'badge' => (
                                  'award',
                                  GfNotificationTone.warning,
                                ),
                                'system' => ('info', GfNotificationTone.info),
                                'review_pending' => (
                                  'clock',
                                  GfNotificationTone.info,
                                ),
                                'review_approved' => (
                                  'circle-check',
                                  GfNotificationTone.success,
                                ),
                                'review_rejected' => (
                                  'info',
                                  GfNotificationTone.warning,
                                ),
                                _ => (
                                  'message-circle',
                                  GfNotificationTone.primary,
                                ),
                              };
                              final (title, subtitle) = notificationText(
                                n,
                                l10n,
                                displayName: (id, name) =>
                                    privateDisplayName(context, id, name),
                              );
                              final hasActor =
                                  n.actor.id > 0 || n.actor.publicUid != null;
                              final actorName = hasActor
                                  ? notificationActorName(
                                      n,
                                      l10n,
                                      displayName: (id, name) =>
                                          privateDisplayName(context, id, name),
                                    )
                                  : '';
                              return Column(
                                key: ValueKey(n.id),
                                children: [
                                  GfNotificationRow(
                                    avatarFrameColors: n.actor.publicUid != null
                                        ? const []
                                        : decorationColors(
                                            context,
                                            n.actor.decoration?.avatarFrame,
                                          ),
                                    avatarFrameAssetUrl:
                                        n.actor.publicUid != null
                                        ? ''
                                        : decorationFrameAssetUrl(
                                            n.actor.decoration?.avatarFrame,
                                          ),
                                    avatarFrameScale:
                                        n
                                            .actor
                                            .decoration
                                            ?.avatarFrame
                                            ?.assetScale ??
                                        1.25,
                                    nicknameColors: n.actor.publicUid != null
                                        ? const []
                                        : decorationColors(
                                            context,
                                            n.actor.decoration?.nicknameStyle,
                                          ),
                                    symbol: symbol,
                                    actorName: actorName,
                                    avatarUrl: hasActor
                                        ? resolveApiAssetUrl(
                                            n.actor.avatarUrl ?? '',
                                          )
                                        : null,
                                    onAvatarTap: n.actor.publicUid != null
                                        ? () => context.push(
                                            '/a/${n.actor.publicUid}',
                                          )
                                        : n.actor.id > 0
                                        ? () => showUserProfilePreview(
                                            context,
                                            userId: n.actor.id,
                                            username: n.actor.username,
                                            nickname: n.actor.nickname,
                                            avatarUrl: n.actor.avatarUrl ?? '',
                                          )
                                        : null,
                                    onActorTap: n.actor.publicUid != null
                                        ? () => context.push(
                                            '/a/${n.actor.publicUid}',
                                          )
                                        : n.actor.id > 0
                                        ? () => context.push('/u/${n.actor.id}')
                                        : null,
                                    tone: tone,
                                    title: title,
                                    subtitle: subtitle,
                                    subtitleMaxLines:
                                        notificationEvent(
                                          n,
                                        ).startsWith('review_')
                                        ? null
                                        : 3,
                                    time: timeAgo(n.createdAt, l10n: l10n),
                                    unread: !n.isRead,
                                    onMarkRead:
                                        n.isRead ||
                                            _reading.contains(n.id) ||
                                            _markingAll
                                        ? null
                                        : () => _markRead(n),
                                    markReadLabel: l10n.notificationsMarkRead,
                                    onTap: () => _openNotification(n),
                                  ),
                                  if (!n.isRead &&
                                      (_reading.contains(n.id) ||
                                          _readErrors.containsKey(n.id)))
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        GfSpace.gutter,
                                        0,
                                        GfSpace.gutter,
                                        GfSpace.md,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: GfSpace.md,
                                          vertical: GfSpace.xs + 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _reading.contains(n.id)
                                              ? GfTheme.colorsOf(
                                                  context,
                                                ).surfaceTonal
                                              : GfTheme.colorsOf(
                                                  context,
                                                ).toneSoft(GfTone.error),
                                          borderRadius: BorderRadius.circular(
                                            GfRadius.md,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            if (_reading.contains(n.id)) ...[
                                              const GfLoadingIndicator(
                                                small: true,
                                              ),
                                              const SizedBox(width: GfSpace.sm),
                                              Expanded(
                                                child: GfText(
                                                  l10n.commonLoading,
                                                  style: GfTheme.typographyOf(
                                                    context,
                                                  ).caption,
                                                ),
                                              ),
                                            ] else ...[
                                              Expanded(
                                                child: GfText(
                                                  _readErrors[n.id]!,
                                                  style: GfTheme.typographyOf(
                                                    context,
                                                  ).caption.copyWith(
                                                    color: GfTheme.colorsOf(
                                                      context,
                                                    ).error,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: GfSpace.sm),
                                              GfButton(
                                                label: l10n.commonRetry,
                                                variant: GfButtonVariant.ghost,
                                                size: GfButtonSize.small,
                                                onPressed: () => _markRead(n),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
