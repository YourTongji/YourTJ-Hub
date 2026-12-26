import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/navigation/reading_chrome.dart';
import 'package:forum_app/src/pages/notifications/notifications_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/folded_duo.dart';
import 'fixtures/page_fixtures.dart';

class _Tokens implements TokenStorage {
  @override
  Future<String?> read() async => 'session';
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {}
}

GfApiClient _client() => GfApiClient(dio: Dio(), tokenStorage: _Tokens());

class _Pages extends PageRepository {
  _Pages() : super(_client());
  @override
  Future<PagePayload> fetch(String path, {CancelToken? cancelToken}) async =>
      parsePayload(homePayloadJson());
}

class _FakeNotificationsRepo extends NotificationRepository {
  _FakeNotificationsRepo(this.items) : super(_client());

  final List<NotificationPayload> items;
  final List<(String filter, String category)> calls = <(String, String)>[];
  final List<int> markedRead = <int>[];

  @override
  Future<NotificationListResponse> fetchNotifications({
    String filter = 'all',
    String category = 'all',
    int cursor = 0,
    int limit = 20,
    CancelToken? cancelToken,
  }) async {
    calls.add((filter, category));
    final List<NotificationPayload> filtered = items
        .where((NotificationPayload n) => filter != 'unread' || !n.isRead)
        .toList();
    return NotificationListResponse(
      items: filtered,
      nextCursor: 0,
      hasNext: false,
      unreadCount: items.where((n) => !n.isRead).length,
    );
  }

  @override
  Future<bool> markNotificationRead({required int notificationId}) async {
    markedRead.add(notificationId);
    return true;
  }

  @override
  Future<bool> markAllNotificationsRead() async => true;
}

List<NotificationPayload> _sampleNotifications() => <NotificationPayload>[
  const NotificationPayload(
    id: 10,
    eventType: 'comment',
    isRead: false,
    createdAt: '2026-09-24T10:00:00Z',
    title: 'Alice replied to your topic',
    content: 'Here is the detailed reply preview content for Duo split view.',
    actor: NotificationActorPayload(id: 77, username: 'Alice'),
    topic: NotificationTopicPayload(
      id: 42,
      title: 'Campus Guide',
      url: '/p/42',
    ),
    payload: NotificationInnerPayload(
      actorId: 77,
      topicId: 42,
      topicTitle: 'Campus Guide',
      templateKey: 'notifications.templates.comment',
    ),
  ),
  const NotificationPayload(
    id: 11,
    eventType: 'follow',
    isRead: true,
    createdAt: '2026-09-24T09:00:00Z',
    title: 'Bob followed you',
    content: '',
    actor: NotificationActorPayload(id: 88, username: 'Bob'),
    payload: NotificationInnerPayload(
      actorId: 88,
      templateKey: 'notifications.templates.follow',
    ),
  ),
];

Future<GoRouter> _pumpNotifications(
  WidgetTester tester, {
  required _FakeNotificationsRepo repo,
  required Size surfaceSize,
  Brightness brightness = Brightness.light,
  Locale locale = const Locale('en'),
  FoldableLayoutMetrics? metrics,
  bool highContrast = false,
}) async {
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final GoRouter router = GoRouter(
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) {
          Widget page = const NotificationsPage();
          if (metrics != null) {
            page = FoldableLayoutScope(metrics: metrics, child: page);
          }
          if (highContrast) {
            page = MediaQuery(
              data: MediaQueryData(size: surfaceSize, highContrast: true),
              child: page,
            );
          }
          return page;
        },
      ),
      GoRoute(
        path: '/p/:id',
        builder: (_, state) =>
            Scaffold(body: Text('topic:${state.pathParameters['id']}')),
      ),
      GoRoute(
        path: '/u/:id',
        builder: (_, state) =>
            Scaffold(body: Text('user:${state.pathParameters['id']}')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        notificationRepositoryProvider.overrideWithValue(repo),
        tokenStorageProvider.overrideWithValue(_Tokens()),
        pageRepositoryProvider.overrideWithValue(_Pages()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: gfThemeData(brightness),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets(
    'split selection is visible even when a different row is unread',
    (tester) async {
      final repo = _FakeNotificationsRepo(_sampleNotifications());
      await _pumpNotifications(
        tester,
        repo: repo,
        surfaceSize: duoLandscapeSize,
      );
      final rows = find.byType(GfNotificationRow);
      final colors = GfTheme.colorsOf(tester.element(rows.first));
      final selectedColor = Color.alphaBlend(colors.primarySoft, colors.canvas);
      Color? rowColor(Finder row) => tester
          .widget<Material>(
            find.descendant(of: row, matching: find.byType(Material)).first,
          )
          .color;

      expect(rowColor(rows.first), selectedColor);
      await tester.tap(rows.last);
      await tester.pumpAndSettle();
      expect(rowColor(rows.last), selectedColor);
      expect(rowColor(rows.first), isNot(selectedColor));
      expect(tester.widget<GfNotificationRow>(rows.first).unread, isTrue);
      expect(repo.markedRead, isEmpty);
    },
  );

  testWidgets('previewing is passive until the reader opens the target', (
    tester,
  ) async {
    final repo = _FakeNotificationsRepo(_sampleNotifications());
    final router = await _pumpNotifications(
      tester,
      repo: repo,
      surfaceSize: duoLandscapeSize,
    );
    expect(repo.markedRead, isEmpty);
    await tester.tap(find.byKey(const Key('notification-detail-open-target')));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/p/42');
    expect(repo.markedRead, [10]);
  });

  testWidgets('the collapsing header leaves no fixed blur across list rows', (
    tester,
  ) async {
    final repo = _FakeNotificationsRepo(_sampleNotifications());
    await _pumpNotifications(
      tester,
      repo: repo,
      surfaceSize: const Size(390, 844),
    );
    final context = tester.element(find.byType(NotificationsPage));
    final fade = find.byType(GfScrollEdgeBlur);
    expect(fade, findsOneWidget);
    expect(tester.getRect(fade).top, greaterThan(0));
    ProviderScope.containerOf(
        context,
        listen: false,
      ).read(readingChromeProvider)
      ..update(300, 300)
      ..settle(300);
    await tester.pumpAndSettle();
    expect(tester.getRect(fade).bottom, lessThanOrEqualTo(0));
  });

  testWidgets('filtering drops an unrelated preview and resets detail scroll', (
    tester,
  ) async {
    final notices = _sampleNotifications();
    notices[1] = notices[1].copyWith(content: 'Long text. ' * 180);
    final repo = _FakeNotificationsRepo(notices);
    await _pumpNotifications(
      tester,
      repo: repo,
      surfaceSize: duoLandscapeSize,
    );
    final detail = find.byKey(const Key('notification-detail-pane'));
    final rows = find.byType(GfNotificationRow);
    final scroll = find.descendant(
      of: detail,
      matching: find.byType(SingleChildScrollView),
    );
    await tester.tap(rows.last);
    await tester.pumpAndSettle();
    await tester.drag(scroll, const Offset(0, -240));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Bob').last).top, lessThan(0));
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('notifications-filter-segmented')),
        matching: find.text('Unread'),
      ),
    );
    await tester.pumpAndSettle();
    expect(rows, findsOneWidget);
    expect(
      find.descendant(of: detail, matching: find.text('Bob')),
      findsNothing,
    );
    final actor = find.descendant(of: detail, matching: find.text('Alice'));
    expect(actor.hitTestable(), findsOneWidget);
    expect(repo.markedRead, isEmpty);
  });

  testWidgets('narrow split preview actions wrap at large text sizes', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repo = _FakeNotificationsRepo(_sampleNotifications());
    await _pumpNotifications(
      tester,
      repo: repo,
      surfaceSize: const Size(820, 580),
      locale: const Locale('de'),
    );
    final open = find.byKey(const Key('notification-detail-open-target'));
    final mark = find.byKey(const Key('notification-detail-mark-read'));
    expect(tester.takeException(), isNull);
    for (final button in [open, mark]) {
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(button.hitTestable(), findsOneWidget);
    }
  });

  final posture = ValueVariant<String>({'flat', 'folded'});
  testWidgets(
    'Duo landscape shows GfAdaptiveSplitView(chat), glass segmented filter, and live detail preview',
    (WidgetTester tester) async {
      final folded = posture.currentValue == 'folded';
      const hinge = duoDivision;
      final FoldableLayoutMetrics metrics = FoldableLayoutMetrics.resolve(
        size: duoLandscapeSize,
        safeArea: const EdgeInsets.only(right: 84, bottom: 20),
        nativeWindow: GfNativeWindowSnapshot(
          size: duoLandscapeSize,
          safeArea: const EdgeInsets.only(right: 84, bottom: 20),
          divisionRects: folded ? const [hinge] : const [],
        ),
      );
      final _FakeNotificationsRepo repo = _FakeNotificationsRepo(
        _sampleNotifications(),
      );
      final GoRouter router = await _pumpNotifications(
        tester,
        repo: repo,
        surfaceSize: duoLandscapeSize,
        metrics: metrics,
      );

      // Split view active with page chrome.
      expect(find.byType(GfAdaptiveSplitView), findsOneWidget);
      expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsOneWidget);
      expect(find.byKey(GfAdaptiveSplitView.detailPaneKey), findsOneWidget);
      final GfAdaptiveSplitView split = tester.widget<GfAdaptiveSplitView>(
        find.byType(GfAdaptiveSplitView),
      );
      expect(split.preset, GfSplitPreset.chat);
      final Rect masterRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.masterPaneKey),
      );
      final Rect detailRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.detailPaneKey),
      );
      if (folded) {
        expect(masterRect.overlaps(hinge), isFalse);
        expect(detailRect.overlaps(hinge), isFalse);
        expect(masterRect.right, lessThanOrEqualTo(hinge.left));
        expect(detailRect.left, greaterThanOrEqualTo(hinge.right));
      } else {
        expect(detailRect.left, closeTo(masterRect.right, 0.01));
      }

      // Glass segmented filter + progressive top scroll edge blur present.
      expect(
        find.byKey(const ValueKey<String>('notifications-filter-segmented')),
        findsOneWidget,
      );
      expect(find.byType(GfScrollEdgeBlur), findsWidgets);

      // First item is previewed on the right pane.
      expect(
        find.byKey(const ValueKey<String>('notification-detail-pane')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('notification-detail-pane')),
          matching: find.textContaining('Campus Guide'),
        ),
        findsWidgets,
      );

      // Tapping second row updates the preview pane and does not immediately push.
      await tester.tap(find.byType(GfNotificationRow).last);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey<String>('notification-detail-pane')),
          matching: find.text('Bob'),
        ),
        findsOneWidget,
      );

      // Tapping open-target CTA navigates to Bob's profile.
      await tester.tap(
        find.byKey(const ValueKey<String>('notification-detail-open-target')),
      );
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/u/88');
      router.pop();
      await tester.pumpAndSettle();

      // Switching All -> Unread via GfGlassSegmentedControl queries unread filter.
      await tester.tap(
        find.descendant(
          of: find.byKey(
            const ValueKey<String>('notifications-filter-segmented'),
          ),
          matching: find.text('Unread'),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.calls.last.$1, 'unread');
      expect(tester.takeException(), isNull);
    },
    variant: posture,
  );

  testWidgets('compact & portrait postures stay single-pane and push on tap', (
    WidgetTester tester,
  ) async {
    final _FakeNotificationsRepo repo = _FakeNotificationsRepo(
      _sampleNotifications(),
    );
    final GoRouter router = await _pumpNotifications(
      tester,
      repo: repo,
      surfaceSize: const Size(390, 844),
    );

    expect(find.byKey(GfAdaptiveSplitView.detailPaneKey), findsNothing);
    expect(find.byKey(GfAdaptiveSplitView.dividerKey), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('notification-detail-pane')),
      findsNothing,
    );

    await tester.tap(find.byType(GfNotificationRow).first);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/p/42');
    expect(repo.markedRead, contains(10));
    expect(tester.takeException(), isNull);
  });

  for (final Brightness brightness in Brightness.values) {
    testWidgets(
      'Duo split notifications renders cleanly in $brightness with Tier C fallback',
      (WidgetTester tester) async {
        final _FakeNotificationsRepo repo = _FakeNotificationsRepo(
          _sampleNotifications(),
        );
        await _pumpNotifications(
          tester,
          repo: repo,
          surfaceSize: largeTabletSize,
          brightness: brightness,
          highContrast: true,
        );
        expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('notification-detail-pane')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
