import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/l10n/app_localizations_de.dart';
import 'package:forum_app/l10n/app_localizations_en.dart';
import 'package:forum_app/l10n/app_localizations_ja.dart';
import 'package:forum_app/l10n/app_localizations_zh.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/navigation/reading_window.dart';
import 'package:forum_app/src/pages/auth/login_page.dart';
import 'package:forum_app/src/pages/profile/profile_page.dart';
import 'package:forum_app/src/pages/settings/decoration_page.dart';
import 'package:forum_app/src/pages/settings/passkey_settings_page.dart';
import 'package:forum_app/src/pages/settings/settings_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/push/push_service.dart';
import 'package:forum_app/src/router.dart';
import 'package:go_router/go_router.dart';
import 'package:forum_app/src/site_theme.dart';
import 'package:forum_app/src/theme/glass_preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/login_stub.dart';
import 'fixtures/page_fixtures.dart';
import 'fixtures/folded_duo.dart';
import 'pages_behavior_test.dart' show NoopCache;
import 'pages_smoke_test.dart' show MemoryTokenStorage;

class _FakeProfileRepo extends PageRepository {
  _FakeProfileRepo({this.isOwnProfile = false})
    : super(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemoryTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );

  final bool isOwnProfile;

  @override
  Future<PagePayload> fetch(String path, {CancelToken? cancelToken}) async {
    final Map<String, dynamic> json = userProfilePayloadJson();
    final Map<String, dynamic> props = json['props'] as Map<String, dynamic>;
    final Map<String, dynamic> user = props['user'] as Map<String, dynamic>;
    props['isOwnProfile'] = isOwnProfile;
    props['canFollow'] = !isOwnProfile;
    props['canMessage'] = !isOwnProfile;
    props['messageUrl'] = isOwnProfile ? '' : '/messages?userId=2';
    user['userId'] = isOwnProfile ? 1 : 2;
    user['isSelf'] = isOwnProfile;
    user['profileCoverUrl'] = 'https://cdn.example.com/cover.webp';
    final Map<String, dynamic> home =
        homePayloadJson()['props'] as Map<String, dynamic>;
    final Map<String, dynamic> topic =
        (home['topics'] as List<dynamic>).first as Map<String, dynamic>;
    props['topics'] = <Map<String, dynamic>>[
      <String, dynamic>{...topic, 'id': 11, 'title': 'Duo Split Profile Topic'},
    ];
    props['replies'] = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 21,
        'topicId': 11,
        'postNo': 2,
        'url': '/p/11?postNo=2',
        'excerpt': 'Duo Split Reply Excerpt',
        'createdAt': '2026-01-01T00:00:00Z',
        'topicTitle': 'Duo Split Profile Topic',
        'parentPostNo': 1,
        'topicReplyCount': 2,
        'topicViewCount': 10,
      },
    ];
    if (path.contains('/replies')) {
      props['activityTab'] = 'replies';
    }
    return parsePayload(json);
  }
}

class _FakeUserRepo extends UserRepository {
  _FakeUserRepo()
    : super(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemoryTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );

  @override
  Future<UserBlocksPayload> getUserBlocks() async =>
      const UserBlocksPayload(ownerId: 1, blocks: <BlockedUserPayload>[]);

  @override
  Future<TotpStatusPayload> getTotpStatus() async =>
      const TotpStatusPayload(enabled: false);

  @override
  Future<DecorationState> getDecorations() async => const DecorationState(
    catalog: <DecorationStyle>[
      DecorationStyle(
        code: 'frame-1',
        name: 'Tongji Blue Ring',
        kind: 'avatarFrame',
        lightColors: <String>['#2563EB', '#60A5FA'],
        darkColors: <String>['#439BF7', '#93C5FD'],
      ),
      DecorationStyle(
        code: 'name-1',
        name: 'Aurora Name',
        kind: 'nicknameStyle',
        lightColors: <String>['#2563EB', '#0EA5E9'],
        darkColors: <String>['#439BF7', '#38BDF8'],
      ),
    ],
    ownedCodes: <String>['frame-1'],
    avatarFrame: '',
    nicknameStyle: '',
  );
}

class _FakeAuthRepo extends AuthRepository {
  _FakeAuthRepo()
    : super(
        GfApiClient(
          dio: Dio(),
          tokenStorage: MemoryTokenStorage(),
          baseUrl: 'http://fake.local',
        ),
      );

  @override
  Future<PasskeyStatusPayload> getPasskeyStatus() async =>
      const PasskeyStatusPayload(enabled: true);

  @override
  Future<List<PasskeyCredentialSummary>> listPasskeyCredentials() async =>
      const <PasskeyCredentialSummary>[];
}

class _SiteThemeStub extends SiteThemeController {
  @override
  SiteThemeState build() =>
      const SiteThemeState(available: false, following: false);
}

class _PushStub extends PushController {
  @override
  PushChannelStatus build() => PushChannelStatus.unsupported;
}

class _StaticOpticalEnv extends OpticalEnvironmentNotifier {
  _StaticOpticalEnv(this._env);
  final GfOpticalEnvironment _env;

  @override
  GfOpticalEnvironment build() => _env;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets(
    'ProfilePage cover overflow menu uses GfGlassSurface.clear (#38)',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 900);
      addTearDown(tester.view.reset);

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          currentUserProvider.overrideWith(
            (_) async => const CurrentUser(id: 1, username: 'owner'),
          ),
          pageRepositoryProvider.overrideWithValue(
            _FakeProfileRepo(isOwnProfile: false),
          ),
          userRepositoryProvider.overrideWithValue(_FakeUserRepo()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ProfilePage(userId: 2),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder menuGlass = find.ancestor(
        of: find.byTooltip('更多功能'),
        matching: find.byType(GfGlassSurface),
      );
      expect(menuGlass, findsOneWidget);
      expect(
        tester.widget<GfGlassSurface>(menuGlass).variant,
        GfGlassVariant.clear,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('large text clears the division in profile', (tester) async {
    final metrics = setUpFoldedDuo(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProvider.overrideWith(
            (_) async => const CurrentUser(id: 1, username: 'alice'),
          ),
          pageRepositoryProvider.overrideWithValue(
            _FakeProfileRepo(isOwnProfile: true),
          ),
          userRepositoryProvider.overrideWithValue(_FakeUserRepo()),
        ],
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FoldableLayoutScope(
            metrics: metrics,
            child: const ProfilePage(userId: 1),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final body = tester.getRect(find.byType(NestedScrollView));
    expect(body.right, lessThanOrEqualTo(duoDivision.left));
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text clears the division in decorations', (tester) async {
    final metrics = setUpFoldedDuo(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [userRepositoryProvider.overrideWithValue(_FakeUserRepo())],
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FoldableLayoutScope(
            metrics: metrics,
            child: const DecorationPage(name: 'Alice', username: 'alice'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final body = tester.getRect(find.byKey(const Key('decoration-apply')));
    expect(body.right, lessThanOrEqualTo(duoDivision.left));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ProfilePage uses GfAdaptiveSplitView(forum) + GfGlassSegmentedControl on DuoInnerLandscape',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);
      const safe = FakeViewPadding(right: 84, bottom: 20);
      tester.view.padding = safe;
      tester.view.viewPadding = safe;
      const native = GfNativeWindowSnapshot(
        size: Size(951, 669),
        safeArea: EdgeInsets.only(right: 84, bottom: 20),
        occlusionRects: [Rect.fromLTWH(867, 0, 84, 118)],
      );
      final router = GoRouter(
        initialLocation: '/u/1',
        routes: [
          appRouter.configuration.routes.whereType<GoRoute>().singleWhere(
            (route) => route.path == '/u/:userId',
          ),
        ],
      );
      addTearDown(router.dispose);

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          currentUserProvider.overrideWith(
            (_) async => const CurrentUser(id: 1, username: 'alice'),
          ),
          pageRepositoryProvider.overrideWithValue(
            _FakeProfileRepo(isOwnProfile: true),
          ),
          userRepositoryProvider.overrideWithValue(_FakeUserRepo()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            theme: gfThemeData(Brightness.light),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => FoldableLayoutScope(
              metrics: FoldableLayoutMetrics.fromContext(
                context,
                nativeWindow: native,
              ),
              child: child!,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder splitFinder = find.byKey(
        const ValueKey('profile-adaptive-split'),
      );
      expect(splitFinder, findsOneWidget);
      final stream = tester.getRect(
        find.byKey(const ValueKey('profile-stream-pane')),
      );
      expect(
        stream.right,
        951 - 88,
        reason: 'The native pocket already contains the action rail',
      );
      expect(
        tester.widget<GfAdaptiveSplitView>(splitFinder).preset,
        GfSplitPreset.forum,
      );
      expect(
        find.byKey(const ValueKey('profile-identity-pane')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('profile-stream-pane')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('profile-decorations-pill')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('profile-stream-segmented')),
        findsOneWidget,
      );
      expect(find.byType(GfScrollEdgeBlur), findsOneWidget);
      expect(find.text('Duo Split Profile Topic'), findsOneWidget);

      // Switch to replies tab via GfGlassSegmentedControl.
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('profile-stream-segmented')),
          matching: find.text('回复'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Duo Split Reply Excerpt'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'DecorationPage uses Duo split try-on stage on DuoInnerLandscape',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          userRepositoryProvider.overrideWithValue(_FakeUserRepo()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: gfThemeData(Brightness.dark),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const DecorationPage(name: 'Alice', username: 'alice'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('decoration-adaptive-split')),
        findsOneWidget,
      );
      expect(
        find.byType(GfGlassSegmentedControl<String>),
        findsOneWidget,
      );
      expect(find.byKey(const Key('decoration-preview-name')), findsOneWidget);
      expect(find.byKey(const Key('decoration-apply')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('large text clears the division in settings', (tester) async {
    final metrics = setUpFoldedDuo(tester, textScale: 1.3);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
          siteThemeProvider.overrideWith(_SiteThemeStub.new),
          pushControllerProvider.overrideWith(_PushStub.new),
        ],
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: FoldableLayoutScope(
            metrics: metrics,
            child: const SettingsPage(initialSection: 'appearance'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final body = tester.getRect(find.byKey(const ValueKey('settings-detail')));
    expect(body.right, lessThanOrEqualTo(duoDivision.left));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'SettingsPage uses Duo split, switches 4 Glass Clarity modes & rail edge with persistence',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
          siteThemeProvider.overrideWith(_SiteThemeStub.new),
          pushControllerProvider.overrideWith(_PushStub.new),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            darkTheme: gfThemeData(Brightness.dark),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsPage(initialSection: 'appearance'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings-adaptive-split')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('settings-directory')), findsOneWidget);

      final Finder detailScrollable = find
          .descendant(
            of: find.byKey(const ValueKey('settings-detail')),
            matching: find.byType(Scrollable),
          )
          .first;

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('settings-glass-section')),
        180,
        scrollable: detailScrollable,
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('settings-glass-section')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-glass-preview')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-glass-tier-banner')),
        findsOneWidget,
      );

      // Exercise all 4 Glass Clarity modes and verify state + SharedPreferences.
      final Finder clarityControl = find.byKey(
        const ValueKey('settings-glass-clarity'),
      );
      await tester.scrollUntilVisible(
        clarityControl,
        150,
        scrollable: detailScrollable,
      );
      await tester.pumpAndSettle();

      for (final (String label, GfGlassClarity expected)
          in <(String, GfGlassClarity)>[
            ('通透', GfGlassClarity.clear),
            ('磨砂', GfGlassClarity.frosted),
            ('关闭', GfGlassClarity.off),
            ('标准', GfGlassClarity.balanced),
          ]) {
        await tester.tap(
          find.descendant(of: clarityControl, matching: find.text(label)),
        );
        await tester.pumpAndSettle();
        expect(container.read(glassClarityProvider), expected);
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(GlassClarityNotifier.prefsKey), expected.name);
      }

      // Exercise Duo side rail edge mirroring (`左侧`, `右侧`, `自动`) and live preview shift.
      final Finder railControl = find.byKey(
        const ValueKey('settings-rail-edge'),
      );
      await tester.scrollUntilVisible(
        railControl,
        180,
        scrollable: detailScrollable,
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(of: railControl, matching: find.text('左侧')),
      );
      await tester.pumpAndSettle();
      expect(
        container.read(railEdgeOverrideProvider),
        GfVerticalBarEdge.leading,
      );
      expect(
        (await SharedPreferences.getInstance()).getString(
          RailEdgeOverrideNotifier.prefsKey,
        ),
        'leading',
      );
      expect(
        tester
            .widget<AnimatedAlign>(
              find.byKey(const ValueKey('settings-glass-preview-rail')),
            )
            .alignment,
        Alignment.centerLeft,
      );

      await tester.tap(
        find.descendant(of: railControl, matching: find.text('右侧')),
      );
      await tester.pumpAndSettle();
      expect(
        container.read(railEdgeOverrideProvider),
        GfVerticalBarEdge.trailing,
      );
      expect(
        tester
            .widget<AnimatedAlign>(
              find.byKey(const ValueKey('settings-glass-preview-rail')),
            )
            .alignment,
        Alignment.centerRight,
      );

      await tester.tap(
        find.descendant(of: railControl, matching: find.text('自动')),
      );
      await tester.pumpAndSettle();
      expect(container.read(railEdgeOverrideProvider), isNull);
      expect(
        (await SharedPreferences.getInstance()).getString(
          RailEdgeOverrideNotifier.prefsKey,
        ),
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SettingsPage shows system override banner under Reduce Transparency / Low Power / Thermal throttling',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
          siteThemeProvider.overrideWith(_SiteThemeStub.new),
          pushControllerProvider.overrideWith(_PushStub.new),
          opticalEnvironmentProvider.overrideWith(
            () => _StaticOpticalEnv(
              const GfOpticalEnvironment(
                reduceTransparency: true,
                lowPowerMode: true,
                thermalState: GfThermalState.serious,
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: gfThemeData(Brightness.dark),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SettingsPage(initialSection: 'appearance'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder overrideBanner = find.byKey(
        const ValueKey('settings-glass-system-override'),
      );
      await tester.scrollUntilVisible(
        overrideBanner,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(overrideBanner, findsOneWidget);
      expect(find.textContaining('Tier C'), findsOneWidget);
      expect(find.textContaining('降低透明度'), findsOneWidget);
      expect(find.textContaining('低电量模式'), findsOneWidget);
      expect(find.textContaining('设备温控保护'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'LoginPage keeps the active editor, selection and keyboard through resizing',
    (WidgetTester tester) async {
      final LoginStubAdapter adapter = LoginStubAdapter();
      final MemoryTokenStorage storage = MemoryTokenStorage();
      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          dioProvider.overrideWithValue(Dio()..httpClientAdapter = adapter),
          authDioProvider.overrideWithValue(Dio()..httpClientAdapter = adapter),
          tokenStorageProvider.overrideWithValue(storage),
          offlineTopicCacheProvider.overrideWithValue(NoopCache()),
          offlineChatCacheProvider.overrideWithValue(NoopCache()),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(tester.view.reset);

      // 1) DuoInnerLandscape (951x669): split brand showcase + <=460pt card.
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: LoginPage(passkeyAvailability: () async => true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder card = find.byKey(const ValueKey('login-auth-card'));
      expect(card, findsOneWidget);
      expect(tester.getSize(card).width, lessThanOrEqualTo(460.0));
      expect(
        find.byKey(const ValueKey('login-duo-brand-pane')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      final center = tester.getCenter(card).dx;
      final username = find.byType(EditableText).first;
      await tester.enterText(username, 'campus-reader');
      final editor = tester.state<EditableTextState>(username);
      const selection = TextSelection.collapsed(offset: 6);
      editor.widget.controller.selection = selection;
      await tester.pumpAndSettle();

      // Simulate intermediate IME frames, a live fold with a software keyboard,
      // and the tall phone layout crossing its compact header threshold.
      for (final (size, inset) in <(Size, double)>[
        (const Size(951, 669), 80),
        (const Size(951, 669), 180),
        (const Size(951, 669), 312),
        (const Size(466, 678), 320),
        (const Size(466, 678), 0),
        (const Size(402, 874), 0),
        (const Size(402, 874), 346),
        (const Size(669, 951), 384),
        (const Size(951, 669), 0),
      ]) {
        tester.view.physicalSize = size;
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.state<EditableTextState>(username),
          same(editor),
          reason: 'Replaced editor at $size with inset $inset',
        );
        expect(editor.widget.focusNode.hasPrimaryFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(editor.widget.controller.text, 'campus-reader');
        expect(editor.widget.controller.selection, selection);
        expect(
          tester.getBottomLeft(username).dy,
          lessThan(size.height - inset),
        );
        if (size.width == 951) {
          expect(tester.getSize(card).width, lessThanOrEqualTo(460.0));
          expect(tester.getCenter(card).dx, closeTo(center, .5));
        }
        if (inset > 120) {
          expect(
            find.byKey(const ValueKey('login-duo-brand-caption')),
            findsNothing,
          );
        }
      }
    },
  );

  testWidgets(
    'PasskeySettingsPage is constrained on DuoInnerLandscape and includes Side Touch ID wording in all locales',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          userRepositoryProvider.overrideWithValue(_FakeUserRepo()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const PasskeySettingsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ReadingPageWindow), findsOneWidget);
      final Finder hint = find.byKey(const ValueKey('passkey-biometric-hint'));
      expect(hint, findsOneWidget);
      expect(tester.getSize(hint).width, lessThanOrEqualTo(460.0));
      expect(tester.takeException(), isNull);

      // Ensure all 4 mobile locales include Touch ID / side button wording (not Face ID-only).
      for (final AppLocalizations l in <AppLocalizations>[
        AppLocalizationsZh(),
        AppLocalizationsEn(),
        AppLocalizationsJa(),
        AppLocalizationsDe(),
      ]) {
        expect(
          l.settingsPasskeyBiometricHint.toLowerCase(),
          anyOf(contains('touch id'), contains('触控 id')),
          reason: l.localeName,
        );
      }
    },
  );

  const passkeyPadding = FakeViewPadding(bottom: 34);
  Future<void> pumpLargePasskeyPage(WidgetTester tester, double scale) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view
      ..physicalSize = const Size(455, 625)
      ..viewPadding = passkeyPadding
      ..padding = passkeyPadding;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          userRepositoryProvider.overrideWithValue(_FakeUserRepo()),
        ],
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const PasskeySettingsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('large passkey setup clears the bottom gesture area', (
    tester,
  ) async {
    await pumpLargePasskeyPage(tester, 1.6);
    final action = find.widgetWithText(GfButton, '添加通行密钥');
    expect(find.text('尚未添加通行密钥。').hitTestable(), findsOneWidget);
    expect(find.byType(GfEmpty), findsNothing);
    for (final height in [625.0, 358.0]) {
      tester.view.physicalSize = Size(455, height);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(action.hitTestable(), findsOneWidget);
      expect(
        tester.getBottomRight(action).dy,
        lessThanOrEqualTo(height - passkeyPadding.bottom - GfSpace.sm),
        reason: 'Add must clear the home indicator at height $height',
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Passkey setup keeps the title and fields in view at large type',
    (tester) async {
      // One Duo pane below the dev notice, with the split keyboard open.
      await pumpLargePasskeyPage(tester, 32 / 17);
      final action = find.widgetWithText(GfButton, '添加通行密钥');
      await tester.tap(action);
      await tester.pumpAndSettle();
      final dialog = find.byType(GfAlertDialog);
      final title = find.descendant(of: dialog, matching: find.text('添加通行密钥'));
      final fields = find.descendant(
        of: dialog,
        matching: find.byType(TextField),
      );
      final viewport = find
          .ancestor(of: title, matching: find.byType(SingleChildScrollView))
          .first;
      expect(fields, findsNWidgets(2));
      await tester.showKeyboard(fields.last);
      tester.view
        ..viewInsets = const FakeViewPadding(bottom: 227)
        ..padding = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      final visible = tester.getRect(viewport);
      expect(
        tester.getTopLeft(title).dy,
        greaterThanOrEqualTo(visible.top - .5),
      );
      expect(
        tester.getBottomRight(fields.last).dy,
        lessThanOrEqualTo(visible.bottom + .5),
      );
      final next = find.widgetWithText(GfButton, '下一步');
      expect(next.hitTestable(), findsOneWidget);
      expect(tester.getBottomRight(next).dy, lessThanOrEqualTo(625 - 227));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PasskeySettingsPage setup and keyboard dismissal fit a short window',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
            userRepositoryProvider.overrideWithValue(_FakeUserRepo()),
          ],
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const PasskeySettingsPage(),
          ),
        ),
      );
      final hint = find.byKey(const ValueKey('passkey-biometric-hint'));

      // The DEV row is above these windows. A first-time user should see
      // the whole add button without scrolling past an empty illustration.
      for (final (size, padding) in const [
        (Size(678, 422), FakeViewPadding(right: 84, bottom: 34)),
        (Size(874, 358), FakeViewPadding(left: 62, right: 62, bottom: 20)),
      ]) {
        tester.view
          ..physicalSize = size
          ..viewPadding = padding
          ..padding = padding;
        await tester.pumpAndSettle();
        final add = find.widgetWithText(GfButton, '添加通行密钥');
        expect(tester.takeException(), isNull);
        expect(hint.hitTestable(), findsOneWidget);
        expect(find.text('尚未添加通行密钥。').hitTestable(), findsOneWidget);
        expect(
          tester.getBottomRight(add).dy,
          lessThanOrEqualTo(size.height - padding.bottom),
          reason: 'Passkey setup action is clipped in $size',
        );
        expect(add.hitTestable(), findsOneWidget);
      }

      await tester.tap(find.text('添加通行密钥'));
      await tester.pumpAndSettle();
      final password = find.byType(TextField).last;
      await tester.showKeyboard(password);
      tester.view
        ..viewInsets = const FakeViewPadding(bottom: 224)
        ..padding = const FakeViewPadding(left: 62, right: 62);
      await tester.pumpAndSettle();
      expect(password.hitTestable(), findsOneWidget);
      expect(tester.getBottomRight(password).dy, lessThanOrEqualTo(134));
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(GfAlertDialog), findsNothing);
    },
  );
}
