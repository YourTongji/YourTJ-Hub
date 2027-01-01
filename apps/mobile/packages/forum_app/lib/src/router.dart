import 'offline/drift_cache.dart';
import 'dart:async';
import 'dart:convert';

import 'package:core/core.dart';
import 'package:dio/dio.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'navigation/auth_navigation.dart';
import 'navigation/session_overlays.dart';
import 'navigation/tab_scroll_registry.dart';
import 'navigation/shell_sections.dart';
import 'navigation/route_visibility.dart';
import 'navigation/reading_chrome.dart';
import 'navigation/reading_window.dart';
import 'notifications/unread_display.dart';
import 'navigation/window_reserved_regions.dart';
import 'widgets/account_drawer.dart';
import 'widgets/campus_shortcuts.dart';
import 'pages/auth/login_page.dart';
import 'pages/admin/admin_page.dart';
import 'pages/campus/campus_page.dart';
import 'pages/campus/campus_settings_page.dart';
import 'pages/content/content_page.dart';
import 'pages/category/category_page.dart';
import 'pages/courses/catalog_page.dart';
import 'pages/courses/academy_page.dart';
import 'pages/courses/detail_page.dart';
import 'pages/courses/my_reviews_page.dart';
import 'pages/drafts/drafts_page.dart';
import 'pages/home/home_page.dart';
import 'pages/info/site_info_page.dart';
import 'pages/messages/messages_page.dart';
import 'pages/notifications/notifications_page.dart';
import 'pages/profile/profile_page.dart';
import 'pages/profile/anonymous_profile_page.dart';
import 'pages/settings/anonymous_identity_page.dart';
import 'pages/publish/publish_page.dart';
import 'pages/wiki/wiki_home_page.dart';
import 'pages/wiki/wiki_page.dart';
import 'pages/schedule/schedule_page.dart';
import 'pages/search/search_page.dart';
import 'pages/settings/profile_privacy_page.dart';
import 'pages/settings/settings_page.dart';
import 'widgets/stickers/sticker_library_page.dart';
import 'pages/topic/topic_page.dart';
import 'providers.dart';
import 'current_user.dart';
import 'realtime/foreground_realtime.dart';
import 'realtime/realtime_updates.dart';

/// Persistent mobile shell with four navigation destinations and one compose
/// action. Each branch owns its own navigator and state; compose is pushed as
/// a global page rather than kept alive as a destination.
class GfShell extends ConsumerStatefulWidget {
  const GfShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<GfShell> createState() => _GfShellState();
}

class _GfShellState extends ConsumerState<GfShell> with WidgetsBindingObserver {
  late ForegroundRealtimeCoordinator _realtime;
  late int _realtimeEpoch;
  bool _realtimeSessionStarted = false;
  bool _activeInTree = true;
  Future<void>? _unreadInFlight;
  bool _unreadDirty = false;
  bool _categorySavePending = false;
  CancelToken? _unreadCancel;
  bool _unreadNotifications = false;
  bool _unreadMessages = false;
  int? _unreadNotificationCount, _unreadMessageCount;
  ShortcutRegistryEntry? _shortcuts;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    routeVisibilityChanges.addListener(_onRouteVisibilityChanged);
    _realtimeEpoch = ref.read(offlineCacheEpochProvider);
    _realtime = _createRealtime();
    unawaited(_purgeStaleOfflineCacheOnBoot());
    unawaited(_pollUnread());
    _onRouteVisibilityChanged();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _shortcuts ??= ShortcutRegistry.of(context).addAll({
      for (var i = 0; i < 4; i++)
        SingleActivator(
          [
            LogicalKeyboardKey.digit1,
            LogicalKeyboardKey.digit2,
            LogicalKeyboardKey.digit3,
            LogicalKeyboardKey.digit4,
          ][i],
          meta: true,
        ): VoidCallbackIntent(
          () => _activateShortcut(() => _selectDestination(i)),
        ),
      const SingleActivator(
        LogicalKeyboardKey.keyF,
        meta: true,
      ): VoidCallbackIntent(
        () => _activateShortcut(() => context.push('/search')),
      ),
    });
  }

  void _activateShortcut(VoidCallback action) {
    if (_activeInTree && routeIsUncovered(context) && !shellDrawerOpen.value) {
      action();
    }
  }

  ForegroundRealtimeCoordinator _createRealtime() {
    return ForegroundRealtimeCoordinator(
      readToken: ref.read(tokenStorageProvider).read,
      connect: ref.read(realtimeConnectProvider),
      onResync: () {
        if (!mounted || !_activeInTree) return;
        ref.read(realtimeInvalidationsProvider.notifier).resync();
        unawaited(_pollUnread());
      },
      onEvent: _handleRealtimeEvent,
      onFallbackTick: () {
        if (!mounted || !_activeInTree) return;
        ref.read(realtimeInvalidationsProvider.notifier).notifications();
        unawaited(_pollUnread());
      },
      onHealthChanged: (healthy) {
        if (mounted && _activeInTree) {
          ref.read(realtimeHealthyProvider.notifier).setHealthy(healthy);
        }
      },
    );
  }

  void _onRouteVisibilityChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _activeInTree) {
        unawaited(_ensureRealtimeForCurrentSession());
      }
    });
  }

  Future<void> _ensureRealtimeForCurrentSession() async {
    if (!mounted ||
        !_activeInTree ||
        (WidgetsBinding.instance.lifecycleState != null &&
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed) ||
        !routeIsUncovered(context)) {
      return;
    }
    final epoch = ref.read(offlineCacheEpochProvider);
    if (_realtimeEpoch != epoch) {
      _realtime.stop();
      _realtimeEpoch = epoch;
      _realtimeSessionStarted = false;
      _realtime = _createRealtime();
    }
    if (_realtimeSessionStarted) return;
    try {
      final token = await ref.read(tokenStorageProvider).read();
      if (!mounted ||
          !_activeInTree ||
          epoch != ref.read(offlineCacheEpochProvider) ||
          !routeIsUncovered(context) ||
          (WidgetsBinding.instance.lifecycleState != null &&
              WidgetsBinding.instance.lifecycleState !=
                  AppLifecycleState.resumed)) {
        return;
      }
      if (token == null || token.isEmpty) return;
      _realtime.start();
      _realtimeSessionStarted = true;
      unawaited(_pollUnread());
    } catch (_) {
      // Token storage errors leave the public shell usable; another route or
      // foreground transition can retry the connection.
    }
  }

  @override
  void deactivate() {
    _realtime.stop();
    _realtimeSessionStarted = false;
    _activeInTree = false;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _activeInTree = true;
    _onRouteVisibilityChanged();
  }

  @override
  void dispose() {
    _activeInTree = false;
    _shortcuts?.dispose();
    _realtime.stop();
    _unreadCancel?.cancel('shell disposed');
    shellDrawerOpen.value = false;
    routeVisibilityChanges.removeListener(_onRouteVisibilityChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_ensureRealtimeForCurrentSession());
    } else {
      _realtime.stop();
      _realtimeSessionStarted = false;
      _unreadCancel?.cancel('application backgrounded');
    }
  }

  void _handleRealtimeEvent(ForumSseFrame frame) {
    if (!mounted) return;
    switch (frame.event) {
      case 'content.changed':
        ref.read(realtimeInvalidationsProvider.notifier).content();
      case 'chat.changed':
        try {
          final event = ForumRealtimeChatChanged.fromJson(
            jsonDecode(frame.data) as Map<String, dynamic>,
          );
          ref.read(realtimeInvalidationsProvider.notifier).chat(event.convId);
        } catch (_) {
          // Unknown or malformed hints cannot replace REST as truth.
        }
      case 'notifications.changed':
        ref.read(realtimeInvalidationsProvider.notifier).notifications();
      case 'unread.changed':
        unawaited(_pollUnread());
    }
  }

  /// 启动兜底:无令牌(上次 401 清库可能被进程中断)时清空离线缓存,
  /// 防止未登录态读取上一账号残留的私信/话题。清理失败不影响启动。
  Future<void> _purgeStaleOfflineCacheOnBoot() async {
    try {
      if (await hasSessionToken(ref.read(tokenStorageProvider))) return;
      // Guest forum snapshots have their own scope and survive app restarts.
      final cache = ref.read(offlineTopicCacheProvider);
      if (cache is DriftOfflineCache) {
        await ref.read(offlineDatabaseProvider).purgePrivateScopes();
        await ref.read(scheduleWidgetBridgeProvider).clear(state: 'signedOut');
      } else {
        await clearOfflineCacheQuietly(
          cache,
          ref.read(offlineChatCacheProvider),
          ref.read(scheduleWidgetBridgeProvider),
        );
      }
    } catch (_) {
      // 兜底清理失败(缓存不可用)不阻塞启动。
    }
  }

  Future<void> _pollUnread() {
    if (_unreadInFlight case final inFlight?) {
      _unreadDirty = true;
      return inFlight;
    }
    final request = _fetchUnread();
    _unreadInFlight = request;
    unawaited(
      request.whenComplete(() {
        _unreadInFlight = null;
        if (_unreadDirty && mounted && _activeInTree) {
          _unreadDirty = false;
          unawaited(_pollUnread());
        }
      }),
    );
    return request;
  }

  Future<void> _fetchUnread() async {
    final epoch = ref.read(offlineCacheEpochProvider);
    final display = ref.read(unreadDisplayProvider.notifier);
    final displayRevision = display.revision;
    final cancel = _unreadCancel = CancelToken();
    try {
      final String? token = await ref.read(tokenStorageProvider).read();
      if (token == null || token.isEmpty) return;
      final status = await ref
          .read(notificationRepositoryProvider)
          .getUnreadStatus(cancelToken: cancel);
      if (!mounted ||
          cancel.isCancelled ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      final savingPreferences = ref.read(unreadDisplayProvider).saving;
      if (displayRevision != display.revision || savingPreferences) {
        if (!savingPreferences) _unreadDirty = true;
        return;
      }
      display.acceptRemote(
        UnreadBadgeStyle.parse(status.badgeStyle),
        categories: status.badgeCategories ?? notificationBadgeCategories,
        expectedRevision: displayRevision,
      );
      if (_unreadNotifications == status.notifications &&
          _unreadMessages == status.messages &&
          _unreadNotificationCount == status.notificationCount &&
          _unreadMessageCount == status.messageCount) {
        return;
      }
      setState(() {
        _unreadNotifications = status.notifications;
        _unreadMessages = status.messages;
        _unreadNotificationCount = status.notificationCount;
        _unreadMessageCount = status.messageCount;
      });
    } catch (_) {
      // Unread state is best-effort and never blocks navigation.
    } finally {
      if (identical(_unreadCancel, cancel)) _unreadCancel = null;
    }
  }

  /// Opens [section] of [destination] from the dock's long-press menu.
  void _openSection(GfShellDestination destination, String section) {
    ref.read(shellSectionsProvider).request(destination, section);
    ref.read(readingChromeProvider).show();
    if (widget.navigationShell.currentIndex != destination.index) {
      widget.navigationShell.goBranch(destination.index);
    }
  }

  /// The section [destination] shows, checked in its menu only while that
  /// destination is the one on screen.
  String? _shownSection(GfShellDestination destination, String fallback) {
    if (widget.navigationShell.currentIndex != destination.index) return null;
    return ref.read(shellSectionsProvider).currentOf(destination) ?? fallback;
  }

  /// Campus tabs for a signed-in reader, then the campus tools that open
  /// their own pages.
  List<GfDockMenuEntry> _campusMenu(AppLocalizations l10n) {
    final current = _shownSection(
      GfShellDestination.campus,
      campusTabSymbols.keys.first,
    );
    final labels = campusTabLabels(l10n);
    return [
      if (ref.read(currentUserProvider).valueOrNull != null)
        for (final MapEntry(key: tab, value: symbol)
            in campusTabSymbols.entries)
          GfDockMenuEntry(
            label: labels[tab]!,
            symbol: symbol,
            selected: tab == current,
            onSelected: () => _openSection(GfShellDestination.campus, tab),
          ),
      for (final (symbol, label, route) in campusTools(l10n))
        GfDockMenuEntry(
          label: label,
          symbol: symbol,
          group: 1,
          opensPage: true,
          onSelected: () => context.push(route),
        ),
    ];
  }

  List<GfDockMenuEntry> _notificationsMenu(AppLocalizations l10n) {
    final current = _shownSection(
      GfShellDestination.notifications,
      notificationCategories.first.$1,
    );
    return [
      for (final (category, symbol) in notificationCategories)
        GfDockMenuEntry(
          label: notificationCategoryLabel(l10n, category),
          symbol: symbol,
          selected: category == current,
          onSelected: () =>
              _openSection(GfShellDestination.notifications, category),
        ),
    ];
  }

  void _selectDestination(int index) {
    ref.read(readingChromeProvider).show();
    if (index == widget.navigationShell.currentIndex) {
      ref
          .read(tabScrollRegistryProvider)
          .scrollToTop(GfShellDestination.values[index]);
      return;
    }
    widget.navigationShell.goBranch(index);
  }

  // Fade only within the moving dock. Its touch shield is independent of
  // the gradient, so even a partially visible dock protects covered rows.
  Widget _bottomChrome(Widget navigation) {
    final base = GfTheme.colorsOf(context).base100;
    return ReadingChromeSlide(
      direction: 1,
      child: Consumer(
        builder: (context, ref, child) {
          final hidden = ref.watch(
            readingChromeProvider.select((chrome) => chrome.hidden),
          );
          // A partly offscreen dock must not forward the remaining strip's
          // touches to the feed. Once fully translated it leaves the hit area.
          return AbsorbPointer(
            absorbing: hidden,
            child: ExcludeSemantics(excluding: hidden, child: child),
          );
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          child: GfScrollEdgeBlur(
            edge: GfScrollEdgePosition.bottom,
            // The glass dock already samples the backdrop. Only tint its edge.
            clarity: GfGlassClarity.off,
            baseColor: base,
            child: navigation,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);

    ref.listen(unauthorizedEventsProvider, (int? previous, int next) {
      if (next > (previous ?? 0) &&
          mounted &&
          GoRouter.of(context).state.uri.path != '/login') {
        // 401 即会话边界:使缓存的当前用户身份失效(旧账号 id 不再被
        // 后续新 shell 读取),用 go 替换导航栈销毁保留旧账号内存态的
        // shell;重新登录后 go('/') 得到全新 shell。
        ref.invalidate(currentUserProvider);
        context.go('/login');
      }
    });
    ref.listen(offlineCacheEpochProvider, (int? previous, int next) {
      if (next != previous) {
        _realtime.stop();
        _realtimeSessionStarted = false;
        _unreadCancel?.cancel('session changed');
        _unreadDirty = false;
        _categorySavePending = false;
      }
    });

    ref.listen(unreadDisplayProvider, (previous, next) {
      if (next.saving && previous != null && !previous.saving) {
        _categorySavePending = !listEquals(
          previous.categories,
          next.categories,
        );
      }
      if (_categorySavePending && !next.saving) {
        _categorySavePending = false;
        if (next.error == null) unawaited(_pollUnread());
      }
    });

    final unreadStyle = ref.watch(unreadDisplayProvider.select((s) => s.style));
    // Every notification category asks a guest to sign in; skip that menu.
    final signedIn = ref.watch(
      currentUserProvider.select((user) => user.valueOrNull != null),
    );
    final destinations = [
      for (final destination in GfShellDestination.values)
        GfBottomNavigationItem(
          symbol: destination.symbol,
          selectedSymbol: '${destination.symbol}-filled',
          label: destination.label(l10n),
          compactLabel: destination.compactLabel(l10n),
          badge: destination == GfShellDestination.notifications
              ? _unreadNotifications
              : destination == GfShellDestination.messages && _unreadMessages,
          badgeCount: unreadStyle == UnreadBadgeStyle.number
              ? switch (destination) {
                  GfShellDestination.notifications => _unreadNotificationCount,
                  GfShellDestination.messages => _unreadMessageCount,
                  _ => null,
                }
              : null,
          badgeSemanticLabel:
              (destination == GfShellDestination.notifications &&
                      _unreadNotifications) ||
                  (destination == GfShellDestination.messages &&
                      _unreadMessages)
              ? l10n.notificationsUnread
              : null,
          menu: switch (destination) {
            GfShellDestination.campus => () => _campusMenu(l10n),
            GfShellDestination.notifications when signedIn =>
              () => _notificationsMenu(l10n),
            _ => null,
          },
          menuHint:
              destination == GfShellDestination.campus ||
                  (destination == GfShellDestination.notifications && signedIn)
              ? l10n.navShortcutsHint
              : null,
        ),
    ];

    final GfShellDestination currentDestination =
        GfShellDestination.values[widget.navigationShell.currentIndex];
    return Scaffold(
      // Branch pages own keyboard avoidance. Resizing here first also changes
      // their window height, so composers would subtract the keyboard twice.
      resizeToAvoidBottomInset: false,
      body: AccountDrawerLayer(
        key: accountDrawerLayerKey,
        // The drawer overlays the page; chrome keeps whatever state the
        // reader left it in.
        onChanged: (open) {
          shellDrawerOpen.value = open;
          if (open) ref.invalidate(accountCardProvider);
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.depth != 0 ||
                notification.metrics.axis != Axis.vertical) {
              return false;
            }
            // Detail lists are independent reading surfaces. Campus also
            // shares one fixed header across both halves of its workspace.
            final pane = notification.context
                ?.getInheritedWidgetOfExactType<GfAdaptiveSplitPaneScope>();
            if (pane != null &&
                pane.isSplit &&
                (pane.role == GfSplitPaneRole.detail ||
                    currentDestination == GfShellDestination.campus)) {
              return false;
            }
            if (notification is ScrollUpdateNotification) {
              ref
                  .read(readingChromeProvider)
                  .update(
                    notification.scrollDelta ?? 0,
                    notification.metrics.pixels,
                    maxScrollExtent: notification.metrics.maxScrollExtent,
                    locked:
                        MediaQuery.viewInsetsOf(context).bottom > 0 ||
                        ModalRoute.of(context)?.isCurrent == false,
                  );
            } else if (notification is ScrollStartNotification &&
                notification.dragDetails != null) {
              ref.read(readingChromeProvider).begin();
            } else if (notification is ScrollEndNotification) {
              ref
                  .read(readingChromeProvider)
                  .settle(
                    notification.metrics.pixels,
                    // Finger moving up scrolls toward the end.
                    velocity:
                        -(notification
                                .dragDetails
                                ?.velocity
                                .pixelsPerSecond
                                .dy ??
                            0),
                  );
            }
            return false;
          },
          child: ReadingWindow(
            reservedRegions: ref.watch(windowReservedRegionsProvider).value,
            enableDuoAdaptiveShell: true,
            navigationRailWidth: ReadingNavigationRail.widthFor(
              context,
              destinations,
            ),
            maxContentWidth:
                // All root shell tabs expand to 1120 on wide/Duo postures to
                // support asymmetric Master-Detail splits (PRD §5.0 / §5.5).
                switch (currentDestination) {
                  GfShellDestination.home ||
                  GfShellDestination.campus ||
                  GfShellDestination.notifications ||
                  GfShellDestination.messages => 1120,
                },
            rail: ReadingNavigationRail(
              currentIndex: widget.navigationShell.currentIndex,
              onSelected: _selectDestination,
              items: destinations,
              useGlassThumbRail: true,
            ),
            duoThumbRail: GfSideThumbRail(
              currentIndex: widget.navigationShell.currentIndex,
              onSelected: _selectDestination,
              items: destinations,
            ),
            duoPortraitBottomNavigation: _bottomChrome(
              Padding(
                padding: EdgeInsets.only(
                  bottom: GfFloatingTabDock.bottomMarginFor(
                    MediaQuery.paddingOf(context).bottom,
                    homeIndicator:
                        Theme.of(context).platform == TargetPlatform.iOS,
                  ),
                ),
                child: GfFloatingTabDock(
                  currentIndex: widget.navigationShell.currentIndex,
                  onSelected: _selectDestination,
                  showLabels: shellNavigationShowsLabels,
                  items: destinations,
                ),
              ),
            ),
            bottomNavigation: _bottomChrome(
              Builder(
                builder: (context) {
                  final metrics = FoldableLayoutMetrics.of(context);
                  final navStyle = GfNavigationStyleScope.of(context);
                  if (metrics.windowClass == GfWindowClass.duoCover &&
                      navStyle == GfNavigationStyle.dock) {
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: GfFloatingTabDock.bottomMarginFor(
                          MediaQuery.paddingOf(context).bottom,
                          homeIndicator:
                              Theme.of(context).platform == TargetPlatform.iOS,
                        ),
                      ),
                      child: GfFloatingTabDock(
                        currentIndex: widget.navigationShell.currentIndex,
                        onSelected: _selectDestination,
                        showLabels: false,
                        compact: true,
                        items: destinations,
                      ),
                    );
                  }
                  return GfBottomNavigation(
                    currentIndex: widget.navigationShell.currentIndex,
                    onSelected: _selectDestination,
                    showLabels: shellNavigationShowsLabels,
                    items: destinations,
                  );
                },
              ),
            ),
            child: widget.navigationShell,
          ),
        ),
      ),
    );
  }
}

/// Resolves the topic being edited from both the mobile link and the
/// server-authored draft edit URL.
int? publishTopicIdFromUri(Uri uri) {
  final String rawTopicId =
      uri.queryParameters['topicId'] ?? uri.queryParameters['id'] ?? '';
  return int.tryParse(rawTopicId);
}

GoRoute _readingPageRoute({
  required String path,
  required GoRouterWidgetBuilder builder,
  GoRouterRedirect? redirect,
  double maxContentWidth = 720,
  bool usesActionRail = false,
  bool hasSplitView = false,
}) => GoRoute(
  path: path,
  redirect: redirect,
  builder: (context, state) => ReadingPageWindow(
    maxContentWidth: maxContentWidth,
    usesActionRail: usesActionRail,
    hasSplitView: hasSplitView,
    child: builder(context, state),
  ),
);

final appNavigatorKey = GlobalKey<NavigatorState>();
final appSessionOverlays = SessionOverlayRegistry();
final GoRouter appRouter = GoRouter(
  navigatorKey: appNavigatorKey,
  initialLocation: '/',
  observers: [VisibilityRouteObserver(), appSessionOverlays.observer()],
  redirect: (context, state) => authNavigationRedirect(
    requested: state.uri,
    previousLocation: appRouter.routerDelegate.currentConfiguration.isEmpty
        ? null
        : appRouter.state.uri.toString(),
    tokenStorage: ProviderScope.containerOf(
      context,
      listen: false,
    ).read(tokenStorageProvider),
  ),
  routes: <RouteBase>[
    StatefulShellRoute.indexedStack(
      builder:
          (
            BuildContext context,
            GoRouterState state,
            StatefulNavigationShell navigationShell,
          ) => GfShell(navigationShell: navigationShell),
      branches: <StatefulShellBranch>[
        StatefulShellBranch(
          observers: [VisibilityRouteObserver(), appSessionOverlays.observer()],
          routes: <RouteBase>[
            GoRoute(path: '/', builder: (_, _) => const HomePage()),
          ],
        ),
        StatefulShellBranch(
          observers: [VisibilityRouteObserver(), appSessionOverlays.observer()],
          routes: <RouteBase>[
            GoRoute(path: '/campus', builder: (_, _) => const CampusPage()),
          ],
        ),
        StatefulShellBranch(
          observers: [VisibilityRouteObserver(), appSessionOverlays.observer()],
          routes: [
            GoRoute(
              path: '/notifications',
              builder: (_, _) => const NotificationsPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          observers: [VisibilityRouteObserver(), appSessionOverlays.observer()],
          routes: <RouteBase>[
            GoRoute(
              path: '/messages',
              redirect: (_, state) =>
                  int.tryParse(state.uri.queryParameters['userId'] ?? '') !=
                      null
                  ? Uri(
                      path: '/chat',
                      queryParameters: state.uri.queryParameters,
                    ).toString()
                  : null,
              builder: (_, _) => const MessagesPage(),
            ),
          ],
        ),
      ],
    ),
    _readingPageRoute(
      path: '/chat',
      maxContentWidth: 1120,
      hasSplitView: true,
      redirect: (_, state) =>
          (int.tryParse(state.uri.queryParameters['userId'] ?? '') ?? 0) > 0
          ? null
          : '/messages',
      builder: (_, state) => MessagesPage(
        targetUserId: int.tryParse(state.uri.queryParameters['userId'] ?? ''),
        targetUsername: state.uri.queryParameters['username'] ?? '',
        targetAvatarUrl: state.uri.queryParameters['avatar'] ?? '',
      ),
    ),
    _readingPageRoute(
      path: '/search',
      maxContentWidth: 1120,
      hasSplitView: true,
      builder: (_, state) => SearchPage(
        initialScope: state.uri.queryParameters['scope'] ?? 'all',
        initialQuery: state.uri.queryParameters['q'] ?? '',
      ),
    ),
    _readingPageRoute(
      path: '/publish',
      maxContentWidth: 1120,
      usesActionRail: true,
      hasSplitView: true,
      builder: (BuildContext context, GoRouterState state) => PublishPage(
        topicId: publishTopicIdFromUri(state.uri),
        quoteTopicId: int.tryParse(
          state.uri.queryParameters['quoteTopicId'] ?? '',
        ),
        localDraftKey: state.uri.queryParameters['local'],
        initialContentType: switch (state.uri.queryParameters['type'] ??
            state.uri.queryParameters['contentType']) {
          '1' || 'question' => 1,
          '3' || 'article' => 3,
          _ => 2,
        },
      ),
    ),
    _readingPageRoute(
      path: '/c/:slug/:id',
      maxContentWidth: 1120,
      usesActionRail: true,
      hasSplitView: true,
      builder: (BuildContext context, GoRouterState state) => CategoryPage(
        key: ValueKey(state.pathParameters['id']),
        slug: state.pathParameters['slug']!,
        categoryId: int.parse(state.pathParameters['id']!),
      ),
    ),
    GoRoute(
      path: '/p/:postId',
      builder: (BuildContext context, GoRouterState state) => TopicPage(
        topicId: int.parse(state.pathParameters['postId']!),
        initialPostNo: int.tryParse(state.uri.queryParameters['postNo'] ?? ''),
      ),
    ),
    for (final stream in ['following', 'followers'])
      _readingPageRoute(
        path: '/u/:userId/$stream',
        builder: (_, state) => ProfilePage.connections(
          userId: int.parse(state.pathParameters['userId']!),
          initialStream: stream,
        ),
      ),
    _readingPageRoute(
      path: '/a/:publicUid',
      builder: (_, state) =>
          AnonymousProfilePage(uid: state.pathParameters['publicUid']!),
    ),
    _readingPageRoute(
      path: '/settings/anonymous-identity',
      builder: (_, state) => const AnonymousIdentityPage(),
    ),
    _readingPageRoute(
      path: '/u/:userId',
      maxContentWidth: 1120,
      usesActionRail: true,
      hasSplitView: true,
      builder: (BuildContext context, GoRouterState state) =>
          ProfilePage(userId: int.parse(state.pathParameters['userId']!)),
    ),
    _readingPageRoute(
      path: '/stickers',
      builder: (_, _) => const StickerLibraryPage(),
    ),
    _readingPageRoute(
      path: '/settings',
      maxContentWidth: 1120,
      usesActionRail: true,
      hasSplitView: true,
      builder: (_, _) => const SettingsPage(),
    ),
    _readingPageRoute(
      path: '/settings/widgets',
      maxContentWidth: 1120,
      usesActionRail: true,
      hasSplitView: true,
      builder: (_, _) => const SettingsPage(initialSection: 'widgets'),
    ),
    _readingPageRoute(
      path: '/settings/chat-permissions',
      maxContentWidth: 1120,
      builder: (_, _) => const ProfilePrivacyPage(chatOnly: true),
    ),
    _readingPageRoute(
      path: '/settings/profile-privacy',
      maxContentWidth: 1120,
      builder: (_, _) => const ProfilePrivacyPage(),
    ),
    _readingPageRoute(
      path: '/settings/text-size',
      maxContentWidth: 1120,
      usesActionRail: true,
      hasSplitView: true,
      builder: (_, _) => const SettingsPage(initialSection: 'textSize'),
    ),
    GoRoute(
      path: '/settings/:section',
      builder: (_, state) {
        final section = state.pathParameters['section'];
        // Profile and badge deep links open a form in place of the split
        // directory. Like a pushed editor, the form owns one pane.
        return ReadingPageWindow(
          maxContentWidth: 1120,
          usesActionRail: true,
          hasSplitView: section != 'profile' && section != 'badges',
          child: SettingsPage(
            key: ValueKey(state.uri.toString()),
            initialSection: section,
            autoEditProfile: state.uri.queryParameters['edit'] == '1',
          ),
        );
      },
    ),
    _readingPageRoute(
      path: '/my-course-reviews',
      builder: (_, _) => const MyCourseReviewsPage(),
    ),
    _readingPageRoute(
      path: '/my-content',
      maxContentWidth: 1120,
      builder: (_, state) =>
          ContentPage(initialType: state.uri.queryParameters['type']),
    ),
    _readingPageRoute(
      path: '/recycle-bin',
      maxContentWidth: 1120,
      builder: (_, _) => const ContentPage(deleted: true),
    ),
    GoRoute(
      path: '/profile',
      builder: (_, state) {
        final stream = state.uri.queryParameters['stream'];
        final connections = stream == 'following' || stream == 'followers';
        return ReadingPageWindow(
          maxContentWidth: 1120,
          usesActionRail: true,
          hasSplitView: !connections,
          child: connections
              ? ProfilePage.connections(initialStream: stream!)
              : ProfilePage(
                  initialStream: stream == 'bookmarks' ? 'bookmarks' : 'topics',
                ),
        );
      },
    ),
    GoRoute(
      path: '/moderation',
      builder: (_, _) => const AdminPage(target: MobileWebTarget.moderation),
    ),
    _readingPageRoute(
      path: '/about',
      maxContentWidth: 1120,
      builder: (_, _) => const SiteInfoIndexPage(),
    ),
    for (final kind in SiteInfoKind.values)
      _readingPageRoute(
        path: '/${kind.name}',
        maxContentWidth: 1120,
        builder: (_, _) => SiteInfoPage(kind: kind),
      ),
    GoRoute(
      path: '/moderation/courses',
      builder: (_, _) =>
          const AdminPage(target: MobileWebTarget.courseManagement),
    ),
    GoRoute(
      path: '/moderation/course-reviews',
      builder: (_, _) => const AdminPage(target: MobileWebTarget.courseReviews),
    ),
    GoRoute(path: '/campus/official', redirect: (_, _) => '/campus'),
    GoRoute(path: '/campus/explore', redirect: (_, _) => '/campus'),
    _readingPageRoute(
      path: '/campus/settings',
      maxContentWidth: 720,
      builder: (_, _) => const CampusSettingsPage(),
    ),
    GoRoute(path: '/admin', builder: (_, _) => const AdminPage()),
    GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
    _readingPageRoute(
      path: '/drafts',
      maxContentWidth: 1120,
      builder: (_, _) => const DraftsPage(),
    ),
    GoRoute(
      path: '/schedule',
      builder: (_, state) => SchedulePage(
        courseCode: state.uri.queryParameters['course'],
        classCode: state.uri.queryParameters['class'],
        termCode: state.uri.queryParameters['term'],
        courseName: state.uri.queryParameters['name'],
      ),
    ),
    _readingPageRoute(
      path: '/academy',
      maxContentWidth: 820,
      builder: (_, state) => AcademyPageView(
        keyword: state.uri.queryParameters['q'] ?? '',
        cardId: int.tryParse(state.uri.queryParameters['cardId'] ?? ''),
        courseId: int.tryParse(state.uri.queryParameters['courseId'] ?? ''),
        audience: state.uri.queryParameters['audience'] == 'graduate' ? 'graduate' : 'undergraduate',
        history: state.uri.queryParameters['history'] == 'true',
      ),
    ),
    _readingPageRoute(
      path: '/courses',
      maxContentWidth: 1120,
      usesActionRail: true,
      hasSplitView: true,
      builder: (_, state) =>
          CourseCatalogPage(initialQuery: state.uri.queryParameters['q'] ?? ''),
    ),
    _readingPageRoute(
      path: '/courses/:courseId',
      maxContentWidth: 1120,
      usesActionRail: true,
      hasSplitView: true,
      builder: (BuildContext context, GoRouterState state) => CourseDetailPage(
        courseId: int.parse(state.pathParameters['courseId']!),
        focusReviewId: int.tryParse(
          state.uri.queryParameters['reviewId'] ?? '',
        ),
        focusOfferingId: int.tryParse(
          state.uri.queryParameters['offeringId'] ?? '',
        ),
      ),
    ),
    _readingPageRoute(
      path: '/wiki/search',
      redirect: (_, state) => Uri(
        path: '/search',
        queryParameters: {
          'scope': 'wiki',
          if (state.uri.queryParameters['q']?.isNotEmpty ?? false)
            'q': state.uri.queryParameters['q']!,
        },
      ).toString(),
      builder: (_, _) => const SizedBox.shrink(),
    ),
    _readingPageRoute(
      path: '/wiki',
      maxContentWidth: 1120,
      usesActionRail: true,
      hasSplitView: true,
      builder: (_, _) => const WikiHomePage(),
    ),
    _readingPageRoute(
      // 多段 wiki 路径（如 /wiki/guide/getting-started）经 (.*) 通配捕获；
      // go_router 对 path 参数自动 percent-decode，页面内按段重新编码。
      path: '/wiki/:wikiPath(.*)',
      maxContentWidth: 1120,
      usesActionRail: true,
      hasSplitView: true,
      builder: (BuildContext context, GoRouterState state) => WikiPage(
        wikiPath: state.pathParameters['wikiPath']!,
        // state.uri.fragment 保留 percent-encoded 态;解码后再传给 scrollToAnchor。
        initialAnchor: decodeWikiAnchor(state.uri.fragment),
      ),
    ),
  ],
);
