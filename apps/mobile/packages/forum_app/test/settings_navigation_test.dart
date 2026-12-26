import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/settings/settings_page.dart';
import 'package:forum_app/src/pages/settings/storage_settings_panel.dart';
import 'package:forum_app/src/pages/settings/text_size_settings_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/push/push_service.dart';
import 'package:forum_app/src/site_theme.dart';
import 'package:forum_app/src/theme_mode.dart';
import 'package:forum_app/src/navigation_style.dart';
import 'package:forum_app/src/widgets/app_refresh_indicator.dart';
import 'package:forum_app/src/widgets/skeletons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/page_fixtures.dart';
import 'pages_behavior_test.dart' show settingsPayloadJson;
import 'pages_smoke_test.dart' show MemoryTokenStorage;

class _CountingPageRepository extends PageRepository {
  _CountingPageRepository(super.client);
  int requests = 0;
  bool fail = false;
  bool malformed = false;
  String email = 'alice@example.com';
  bool needsVerification = false;
  Completer<PagePayload>? pending;
  @override
  Future<PagePayload> fetch(String path, {CancelToken? cancelToken}) async {
    requests++;
    if (fail) throw StateError('Settings temporarily unavailable');
    if (pending != null) return pending!.future;
    final json = malformed ? homePayloadJson() : settingsPayloadJson();
    if (!malformed) {
      ((json['props'] as Map)['user'] as Map)['email'] = email;
      ((json['layout'] as Map)['viewer'] as Map)['requiresEmailVerification'] =
          needsVerification;
    }
    return PagePayload.fromJson(json);
  }
}

class _CountingUserRepository extends UserRepository {
  _CountingUserRepository(super.client);
  int requests = 0;
  bool fail = false;
  int saveAttempts = 0;
  Completer<bool>? savePending;
  @override
  Future<bool> saveUserInfo({
    required String nickname,
    required String bio,
    required String signature,
    required String websiteName,
    required String website,
    String? locale,
    required Map<String, ExternalLinkPayload> externalInformation,
  }) async {
    saveAttempts++;
    if (savePending != null) return savePending!.future;
    throw StateError('Profile save unavailable');
  }

  final credentialFailures = <String>{};
  final emailWrites = <({String email, String password})>[];
  final setupPasswords = <String>[];
  final enabledCodes = <String>[];
  final disabledCodes = <String>[];
  bool totpEnabled = false;
  Completer<bool>? emailPending;
  String emailReceiptCode = 'user.updateSuccess';

  @override
  Future<String> setUserEmail(String email, String password) async {
    emailWrites.add((email: email, password: password));
    if (credentialFailures.contains('email')) {
      throw StateError('Email unavailable');
    }
    await emailPending?.future;
    return emailReceiptCode;
  }

  @override
  Future<TotpStatusPayload> getTotpStatus() async =>
      TotpStatusPayload(enabled: totpEnabled);

  @override
  Future<TotpSetupPayload> getTotpSetup({required String password}) async {
    setupPasswords.add(password);
    if (credentialFailures.contains('setup')) {
      throw StateError('Password rejected');
    }
    return const TotpSetupPayload(
      secret: 'TEST-SECRET',
      otpauthUrl: 'otpauth://test',
    );
  }

  @override
  Future<TotpEnablePayload> enableTotp({required String code}) async {
    enabledCodes.add(code);
    if (credentialFailures.contains('enable')) {
      throw StateError('Code rejected');
    }
    return const TotpEnablePayload(recoveryCodes: ['recovery-1']);
  }

  @override
  Future<bool> disableTotp({required String code}) async {
    disabledCodes.add(code);
    if (credentialFailures.contains('disable')) {
      throw StateError('Code rejected');
    }
    return true;
  }

  @override
  Future<List<UserSessionPayload>> listSessions() async {
    requests++;
    if (fail) throw StateError('Sessions temporarily unavailable');
    return const [
      UserSessionPayload(
        id: 1,
        ipMasked: '192.168.*.*',
        userAgent: 'Current phone',
        createdAt: 1786104000000,
        expiresAt: 1787104000000,
        isCurrent: true,
      ),
      UserSessionPayload(
        id: 2,
        ipMasked: '192.168.*.*',
        userAgent: 'A browser session on another device',
        createdAt: 1786104000000,
        expiresAt: 1787104000000,
        isCurrent: false,
      ),
    ];
  }
}

class _DelayedTokenStorage extends MemoryTokenStorage {
  final initialRead = Completer<String?>();
  bool firstRead = true;
  @override
  Future<String?> read() {
    if (firstRead) {
      firstRead = false;
      return initialRead.future;
    }
    return super.read();
  }
}

class _SiteTheme extends SiteThemeController {
  @override
  SiteThemeState build() =>
      const SiteThemeState(available: true, following: true);
}

class _Push extends PushController {
  @override
  PushChannelStatus build() => PushChannelStatus.unsupported;
}

typedef _Harness = ({
  ProviderContainer container,
  _CountingPageRepository page,
  _CountingUserRepository user,
});

Future<_Harness> _mount(
  WidgetTester tester, {
  bool signedIn = false,
  bool needsVerification = false,
  bool pageFails = false,
  String? section,
  bool autoEditProfile = false,
  bool withOrigin = false,
  String language = 'zh',
  double scale = 1,
  TokenStorage? tokenStorage,
  bool settle = true,
  Size? viewport = const Size(390, 844),
}) async {
  if (viewport != null) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = viewport;
    addTearDown(tester.view.reset);
  }
  final storage = tokenStorage ?? MemoryTokenStorage();
  if (signedIn) await storage.write('test-session');
  final client = GfApiClient(
    dio: Dio(),
    tokenStorage: storage,
    baseUrl: 'http://fake.local',
  );
  final page = _CountingPageRepository(client)
    ..fail = pageFails
    ..needsVerification = needsVerification;
  final user = _CountingUserRepository(client);
  final container = ProviderContainer(
    overrides: [
      tokenStorageProvider.overrideWithValue(storage),
      pageRepositoryProvider.overrideWithValue(page),
      userRepositoryProvider.overrideWithValue(user),
      siteThemeProvider.overrideWith(_SiteTheme.new),
      pushControllerProvider.overrideWith(_Push.new),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: Consumer(
        builder: (_, ref, _) => MaterialApp(
          theme: gfThemeData(Brightness.light),
          darkTheme: gfThemeData(Brightness.dark),
          themeMode: ref.watch(themeModeProvider),
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: withOrigin
              ? Builder(
                  builder: (context) => Scaffold(
                    body: TextButton(
                      key: const Key('open-settings'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SettingsPage(
                            initialSection: section,
                            autoEditProfile: autoEditProfile,
                          ),
                        ),
                      ),
                      child: const Text('Original profile'),
                    ),
                  ),
                )
              : SettingsPage(
                  initialSection: section,
                  autoEditProfile: autoEditProfile,
                ),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  if (withOrigin) {
    await tester.tap(find.byKey(const Key('open-settings')));
    await tester.pumpAndSettle();
  }
  return (container: container, page: page, user: user);
}

void main() {
  testWidgets(
    'account security keeps an owner-specific pending activation notice across visits',
    (tester) async {
      for (final pending in [true, false]) {
        await tester.pumpWidget(const SizedBox());
        final harness = await _mount(
          tester,
          signedIn: true,
          section: 'account',
          language: 'en',
          needsVerification: pending,
        );
        final notice = find.byKey(const ValueKey('account-activation-pending'));
        expect(notice, pending ? findsOneWidget : findsNothing);
        if (pending) {
          expect(
            find.descendant(
              of: notice,
              matching: find.text('alice@example.com'),
            ),
            findsOneWidget,
          );
        }
        if (pending) {
          harness.page.needsVerification = false;
          await tester
              .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
              .onRefresh();
          await tester.pumpAndSettle();
          expect(notice, findsNothing);
        }
        expect(tester.takeException(), isNull);
      }
    },
  );

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('account change closes profile link drafts', (tester) async {
    final harness = await _mount(
      tester,
      signedIn: true,
      section: 'profile',
      withOrigin: true,
    );
    final links = find.byKey(const Key('profile-website-row'));
    await tester.scrollUntilVisible(
      links,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(links);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('profile-website')),
      'https://old-draft.example',
    );
    await harness.container.read(tokenStorageProvider).clear();
    harness.container.read(offlineCacheEpochProvider.notifier).invalidate();
    await tester.pumpAndSettle();
    expect(find.text('https://old-draft.example'), findsNothing);
    expect(find.byKey(const Key('profile-links-done')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('security controls survive a failed identity read', (
    tester,
  ) async {
    await _mount(tester, signedIn: true, section: 'account', pageFails: true);
    final l = AppLocalizations.of(tester.element(find.byType(SettingsPage)));
    expect(find.text(l.settingsTotpEnable), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('当前设备'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('当前设备'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('profile card retries a failed identity read', (tester) async {
    final harness = await _mount(tester, signedIn: true, pageFails: true);
    final card = find.byKey(const Key('settings-profile-card'));
    expect(harness.page.requests, 1);
    harness.page.fail = false;
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(harness.page.requests, 2);
    expect(
      find.descendant(of: card, matching: find.text('Alice')),
      findsOneWidget,
    );
  });

  testWidgets('settings audit index has one editor and account destination', (
    tester,
  ) async {
    await _mount(tester, signedIn: true);
    expect(find.byKey(const Key('settings-profile-card')), findsOneWidget);
    expect(find.byKey(const Key('settings-category-account')), findsOneWidget);
    expect(find.byKey(const Key('settings-category-privacy')), findsOneWidget);
    for (final old in ['profile', 'binding', 'security']) {
      expect(find.byKey(ValueKey('settings-category-$old')), findsNothing);
    }
  });
  testWidgets('settings audit appearance has no duplicate device entries', (
    tester,
  ) async {
    await _mount(tester, section: 'appearance');
    expect(find.byKey(const Key('settings-text-size')), findsNothing);
    expect(find.text('桌面小组件'), findsNothing);
  });
  testWidgets('settings audit privacy groups visibility blocks and anonymity', (
    tester,
  ) async {
    await _mount(tester, signedIn: true, section: 'privacy-controls');
    expect(find.text('个人主页可见范围'), findsOneWidget);
    expect(find.text('已屏蔽用户'), findsOneWidget);
    expect(find.text('匿名身份'), findsOneWidget);
  });

  testWidgets('wide settings keeps its directory and opens sections in place', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1120, 900);
    addTearDown(tester.view.reset);
    final harness = await _mount(tester, signedIn: true, viewport: null);
    final page = find.byType(SettingsPage);
    final state = tester.state(page);
    expect(find.byKey(const ValueKey('settings-directory')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-theme-system')), findsOneWidget);
    final account = find.byKey(const ValueKey('settings-category-account'));
    await tester.ensureVisible(account);
    await tester.tap(account);
    await tester.pumpAndSettle();
    expect(tester.state(page), same(state));
    expect(find.byKey(const ValueKey('settings-directory')), findsOneWidget);
    expect(find.text('alice@example.com'), findsOneWidget);
    expect(harness.page.requests, 1);
    final accountBounds = tester.getRect(
      find.byKey(const ValueKey('settings-detail')),
    );
    expect(accountBounds.left, greaterThanOrEqualTo(260));
    final appearance = find.byKey(
      const ValueKey('settings-category-appearance'),
    );
    await tester.drag(
      find.byKey(const ValueKey('settings-directory')),
      const Offset(0, 900),
    );
    await tester.pumpAndSettle();
    await tester.tap(appearance);
    await tester.pumpAndSettle();
    expect(tester.state(page), same(state));
    expect(find.byKey(const ValueKey('settings-theme-system')), findsOneWidget);
    expect(harness.page.requests, 1);
    for (final width in [834.0, 390.0, 1120.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();
      expect(tester.state(page), same(state));
      expect(
        find.byKey(const ValueKey('settings-theme-system')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('settings-directory')),
        width >= 800 ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'embedded text preview stays scrollable while changing size',
    (tester) async {
      tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
        left: 62,
        right: 62,
        bottom: 20,
      );
      await _mount(tester, section: 'textSize', viewport: const Size(874, 358));

      final slider = find.byKey(const ValueKey('text-size-reading'));
      final preview = find.byKey(const ValueKey('text-size-preview-scroll'));
      final gesture = await tester.startGesture(tester.getCenter(slider));
      await gesture.moveBy(const Offset(220, 0));
      await tester.pumpAndSettle();
      expect(find.text('140%'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await gesture.up();
      final body = find.byKey(const ValueKey('text-size-preview-body'));
      final top = tester.getTopLeft(body).dy;
      await tester.drag(preview, const Offset(0, 110));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(body).dy, greaterThan(top));
      expect(tester.takeException(), isNull);

      // Rotating replaces the short preview with the pinned header variant.
      tester.view.resetPadding();
      tester.view.resetViewPadding();
      tester.view.physicalSize = const Size(402, 874);
      await tester.pumpAndSettle();
      await tester.drag(preview, const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(find.text('140%'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('wide settings keeps its directory around device subpages', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1120, 900);
    addTearDown(tester.view.reset);
    final harness = await _mount(tester, section: 'textSize', viewport: null);
    final page = find.byType(SettingsPage);
    final state = tester.state(page);
    expect(find.byKey(const ValueKey('settings-directory')), findsOneWidget);
    expect(find.byType(TextSizeSettingsPage), findsOneWidget);
    expect(harness.page.requests, 0);
    for (final width in [834.0, 390.0, 1120.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();
      expect(tester.state(page), same(state));
      expect(find.byType(TextSizeSettingsPage), findsOneWidget);
      expect(
        find.byKey(const ValueKey('settings-directory')),
        width >= 800 ? findsOneWidget : findsNothing,
      );
      expect(harness.page.requests, 0);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets(
    'wide settings profile editing survives split view and keyboard',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1120, 900);
      addTearDown(tester.view.reset);
      final harness = await _mount(
        tester,
        signedIn: true,
        section: 'profile',
        autoEditProfile: true,
        viewport: null,
      );
      final input = find.byKey(const ValueKey('profile-nickname'));
      final editor = tester.state(input);
      await tester.enterText(input, 'Unsaved iPad profile');
      for (final width in [834.0, 390.0, 1120.0]) {
        tester.view.physicalSize = Size(width, 900);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(tester.state(input), same(editor));
        expect(find.text('Unsaved iPad profile'), findsOneWidget);
        expect(harness.user.saveAttempts, 0);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'iPad settings directory scrolls independently and retains selection',
    (tester) async {
      final harness = await _mount(
        tester,
        signedIn: true,
        viewport: const Size(1120, 620),
      );
      final directory = find.byKey(const ValueKey('settings-directory'));
      expect(tester.getSize(directory).width, greaterThanOrEqualTo(288));
      expect(
        find.descendant(of: directory, matching: find.byType(Scrollbar)),
        findsOneWidget,
      );
      final scrollbar = tester.widget<Scrollbar>(
        find.descendant(of: directory, matching: find.byType(Scrollbar)),
      );
      expect(scrollbar.controller!.hasClients, isTrue);
      final security = find.byKey(const ValueKey('settings-category-data'));
      await tester.scrollUntilVisible(
        security,
        180,
        scrollable: find.descendant(
          of: directory,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(scrollbar.controller!.offset, greaterThan(0));
      final detailScroll = tester.widget<GfScrollToTop>(
        find.descendant(
          of: find.byKey(const ValueKey('settings-detail')),
          matching: find.byType(GfScrollToTop),
        ),
      );
      expect(
        detailScroll.controller!.scrollController,
        isNot(same(scrollbar.controller)),
      );
      await tester.tap(security);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings-detail-title')),
        findsOneWidget,
      );
      expect(harness.user.requests, 0);
      final state = tester.state(find.byType(SettingsPage));
      for (final viewport in [
        const Size(834, 1120),
        const Size(620, 834),
        const Size(1120, 620),
      ]) {
        tester.view.physicalSize = viewport;
        await tester.pumpAndSettle();
        expect(tester.state(find.byType(SettingsPage)), same(state));
        expect(find.byType(StorageSettingsPanel), findsOneWidget);
        expect(harness.user.requests, 0);
        expect(tester.takeException(), isNull);
      }
    },
  );

  // issue #1124: profile visibility is an account privacy setting, so it
  // lives in the account section ("Account, security & privacy" from the
  // profile menu) rather than on the settings index.
  testWidgets('settings index no longer lists profile visibility', (
    tester,
  ) async {
    await _mount(tester, signedIn: true, language: 'en');
    expect(
      find.byKey(const ValueKey('settings-category-profile-privacy')),
      findsNothing,
    );
    expect(find.text('Profile visibility'), findsNothing);
  });

  testWidgets('privacy section lists profile visibility', (tester) async {
    await _mount(
      tester,
      signedIn: true,
      section: 'privacy-controls',
      language: 'en',
    );
    final entry = find.byKey(
      const ValueKey('settings-account-profile-privacy'),
    );
    await tester.scrollUntilVisible(
      entry,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Privacy'), findsOneWidget);
    expect(
      find.descendant(of: entry, matching: find.text('Profile visibility')),
      findsOneWidget,
    );
  });

  for (final brightness in Brightness.values) {
    for (final signedIn in [false, true]) {
      testWidgets(
        'settings icons are bundled in $brightness signedIn=$signedIn',
        (tester) async {
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          await _mount(tester, signedIn: signedIn);
          final row = find.byKey(const ValueKey('settings-category-data'));
          await tester.scrollUntilVisible(
            row,
            200,
            scrollable: find.byType(Scrollable).first,
          );
          final symbols = find.byType(GfSymbol);
          expect(symbols, findsWidgets);
          // Exercise the actual package bundle: a named GfSymbol can reserve space
          // while its missing SVG silently leaves the settings glyph invisible.
          for (final symbol in tester.widgetList<GfSymbol>(symbols)) {
            final asset = 'packages/ui_kit/assets/icons/${symbol.name}.svg';
            final svg = await rootBundle.loadString(asset, cache: false);
            expect(svg, contains('<svg'), reason: asset);
            expect(
              svg,
              contains(
                RegExp(
                  r'<(?:path|polyline|polygon|rect|circle|ellipse|line)\b',
                ),
              ),
              reason: asset,
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  Finder input(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label,
  );
  Finder dialogAction(String label) => find.descendant(
    of: find.byType(GfAlertDialog),
    matching: find.widgetWithText(GfButton, label),
  );

  testWidgets('landscape keyboard keeps both email dialog fields in view', (
    tester,
  ) async {
    await _mount(
      tester,
      signedIn: true,
      section: 'account',
      language: 'en',
      viewport: const Size(874, 402),
    );
    tester.view
      ..viewPadding = const FakeViewPadding(left: 62, right: 62, bottom: 20)
      ..padding = const FakeViewPadding(left: 62, right: 62, bottom: 20);
    await tester.pumpAndSettle();
    final email = find.text('Email').first;
    await tester.ensureVisible(email);
    await tester.pumpAndSettle();
    await tester.tap(email);
    await tester.pumpAndSettle();
    final field = input('New email');
    tester.view.physicalSize = const Size(874, 358);
    await tester.pumpAndSettle();
    final initial = tester.getRect(
      find
          .ancestor(of: field, matching: find.byType(SingleChildScrollView))
          .first,
    );
    expect(
      tester.getBottomRight(input('Current password')).dy,
      lessThanOrEqualTo(initial.bottom + .1),
    );
    await tester.enterText(field, 'next@example.com');
    final editor = tester.state<EditableTextState>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    );
    tester.view
      ..physicalSize = const Size(874, 402)
      ..padding = const FakeViewPadding(left: 62, right: 62)
      ..viewInsets = const FakeViewPadding(bottom: 224);
    await tester.pumpAndSettle();
    expect(editor.widget.focusNode.hasFocus, isTrue);
    final area = tester.getRect(
      find
          .ancestor(of: field, matching: find.byType(SingleChildScrollView))
          .first,
    );
    for (final f in [field, input('Current password')]) {
      final rect = tester.getRect(f);
      expect(rect.top, greaterThanOrEqualTo(area.top - .1));
      expect(rect.bottom, lessThanOrEqualTo(area.bottom + .1));
    }
    expect(dialogAction('Save').hitTestable(), findsOneWidget);
    await tester.tap(dialogAction('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(GfAlertDialog), findsNothing);
  });

  testWidgets('email validation stays beside the entered address', (
    tester,
  ) async {
    final h = await _mount(
      tester,
      signedIn: true,
      section: 'account',
      language: 'en',
    );
    await tester.tap(find.text('Email').first);
    await tester.pumpAndSettle();
    await tester.enterText(input('New email'), 'next@example.com');
    await tester.tap(dialogAction('Save'));
    await tester.pumpAndSettle();

    expect(find.byType(GfAlertDialog), findsOneWidget);
    expect(input('New email'), findsOneWidget);
    expect(
      tester.widget<TextField>(input('New email')).controller!.text,
      'next@example.com',
    );
    expect(find.text('Please fill in all fields'), findsOneWidget);
    expect(h.user.emailWrites, isEmpty);
  });

  testWidgets(
    'email save failure retains input and retry waits for acknowledgement',
    (tester) async {
      final h = await _mount(
        tester,
        signedIn: true,
        section: 'account',
        language: 'en',
      );
      h.user.credentialFailures.add('email');
      await tester.tap(find.text('Email').first);
      await tester.pumpAndSettle();
      await tester.enterText(input('New email'), 'next@example.com');
      await tester.enterText(input('Current password'), ' private password ');
      await tester.tap(dialogAction('Save'));
      await tester.pumpAndSettle();

      expect(find.byType(GfAlertDialog), findsOneWidget);
      expect(
        tester.widget<TextField>(input('New email')).controller!.text,
        'next@example.com',
      );
      expect(
        tester.widget<TextField>(input('Current password')).controller!.text,
        ' private password ',
      );
      expect(find.textContaining('Email update failed:'), findsOneWidget);
      expect(h.user.emailWrites.single.password, ' private password ');

      h.user.credentialFailures.clear();
      h.user.emailPending = Completer<bool>();
      final submit = tester.widget<GfButton>(dialogAction('Save')).onPressed!;
      submit();
      submit();
      await tester.pump();
      expect(h.user.emailWrites.length, 2);
      expect(tester.widget<GfButton>(dialogAction('Save')).onPressed, isNull);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(GfAlertDialog), findsOneWidget);
      h.user.emailPending!.complete(true);
      await tester.pumpAndSettle();
      expect(find.byType(GfAlertDialog), findsNothing);
    },
  );

  testWidgets(
    'TOTP setup and enable failures keep their current inputs for retry',
    (tester) async {
      final h = await _mount(
        tester,
        signedIn: true,
        section: 'security',
        language: 'en',
      );
      h.user.credentialFailures.addAll(['setup', 'enable']);
      await tester.tap(find.text('Enable').first);
      await tester.pumpAndSettle();
      await tester.enterText(input('Password'), ' private password ');
      await tester.tap(dialogAction('Next'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(input('Password')).controller!.text,
        ' private password ',
      );
      expect(find.textContaining('TOTP operation failed:'), findsOneWidget);
      expect(h.user.setupPasswords.single, ' private password ');
      h.user.credentialFailures.remove('setup');
      await tester.tap(dialogAction('Next'));
      await tester.pumpAndSettle();
      expect(find.text('TEST-SECRET'), findsOneWidget);
      await tester.enterText(input('Enter the 6-digit code'), '123456');
      await tester.tap(dialogAction('Enable'));
      await tester.pumpAndSettle();

      expect(find.text('TEST-SECRET'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(input('Enter the 6-digit code'))
            .controller!
            .text,
        '123456',
      );
      expect(find.textContaining('TOTP operation failed:'), findsOneWidget);
      h.user.credentialFailures.remove('enable');
      await tester.tap(dialogAction('Enable'));
      await tester.pumpAndSettle();
      expect(find.text('recovery-1'), findsOneWidget);
      expect(h.user.enabledCodes, ['123456', '123456']);
    },
  );

  testWidgets('TOTP disable failure keeps the code and can retry in place', (
    tester,
  ) async {
    final h = await _mount(
      tester,
      signedIn: true,
      section: 'security',
      language: 'en',
    );
    h.user.totpEnabled = true;
    h.user.credentialFailures.add('disable');
    await tester.tap(find.text('Enable').first);
    await tester.pumpAndSettle();
    await tester.enterText(input('Enter the 6-digit code'), '123456');
    await tester.tap(dialogAction('Disable'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(input('Enter the 6-digit code'))
          .controller!
          .text,
      '123456',
    );
    expect(find.textContaining('TOTP operation failed:'), findsOneWidget);
    h.user.credentialFailures.clear();
    await tester.tap(dialogAction('Disable'));
    await tester.pumpAndSettle();
    expect(find.byType(GfAlertDialog), findsNothing);
    expect(h.user.disabledCodes, ['123456', '123456']);
  });

  testWidgets(
    'TOTP disable field masks password-capable input and keeps suggestions off (#1111)',
    (tester) async {
      // Disable accepts a TOTP code or the account password; the field must be
      // obscured so a typed password never enters the keyboard dictionary, and
      // the credential-dialog conditional then keeps suggestions off for it.
      final h = await _mount(
        tester,
        signedIn: true,
        section: 'security',
        language: 'en',
      );
      h.user.totpEnabled = true;
      await tester.tap(find.text('Enable').first);
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(input('Enter the 6-digit code'));
      // Locks the masked-field outcome of the credential-dialog conditional;
      // the plain-text side (e.g. New email) is locked by the email dialog
      // case below.
      expect(field.obscureText, isTrue);
      expect(field.enableSuggestions, isFalse);
    },
  );

  testWidgets('email change with no queue receipt shows resend guidance', (
    tester,
  ) async {
    final h = await _mount(
      tester,
      signedIn: true,
      section: 'account',
      language: 'en',
    );
    h.user.emailReceiptCode = 'user.emailChange.emailRetry';
    await tester.tap(find.text('Email').first);
    await tester.pumpAndSettle();
    await tester.enterText(input('New email'), 'next@example.com');
    await tester.enterText(input('Current password'), 'private password');
    await tester.tap(dialogAction('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.textContaining('resend it from email settings'), findsOneWidget);
    expect(find.textContaining('An activation email was sent'), findsNothing);
  });

  testWidgets('email dialog drops private inputs when the account changes', (
    tester,
  ) async {
    final h = await _mount(
      tester,
      signedIn: true,
      section: 'account',
      language: 'en',
    );
    h.user.emailPending = Completer<bool>();
    await tester.tap(find.text('Email').first);
    await tester.pumpAndSettle();
    // issue #1111: the credential dialog keeps suggestions off only for
    // password-capable fields; the email field must stay a plain text field
    // (revert of the conditional to a hardcoded false fails this assertion).
    expect(
      tester.widget<TextField>(input('New email')).enableSuggestions,
      isTrue,
    );
    expect(
      tester.widget<TextField>(input('Current password')).enableSuggestions,
      isFalse,
    );
    await tester.enterText(input('New email'), 'next@example.com');
    await tester.enterText(input('Current password'), 'private password');
    await tester.tap(dialogAction('Save'));
    await tester.pump();
    h.container.read(offlineCacheEpochProvider.notifier).invalidate();
    await tester.pumpAndSettle();
    expect(input('New email'), findsNothing);
    h.user.emailPending!.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Email change request submitted.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile shortcut opens the complete editor once after loading', (
    tester,
  ) async {
    await _mount(
      tester,
      signedIn: true,
      section: 'profile',
      autoEditProfile: true,
      withOrigin: true,
    );
    expect(find.byKey(const ValueKey('profile-nickname')), findsOneWidget);
    await tester.tap(find.byTooltip('取消'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-nickname')), findsNothing);
    expect(find.byKey(const Key('open-settings')), findsOneWidget);
    expect(find.byType(SettingsPage), findsNothing);
  });

  for (final save in [false, true]) {
    testWidgets(
      'profile shortcut returns to its origin after ${save ? 'save' : 'cancel'}',
      (tester) async {
        final harness = await _mount(
          tester,
          signedIn: true,
          section: 'profile',
          autoEditProfile: true,
          withOrigin: true,
        );
        if (save) {
          harness.user.savePending = Completer<bool>();
          await tester.enterText(
            find.byKey(const ValueKey('profile-nickname')),
            'Saved profile name',
          );
          await tester.pump();
          await tester.tap(find.byKey(const Key('profile-save')));
          await tester.pump();
          expect(harness.user.saveAttempts, 1);
          harness.user.savePending!.complete(true);
        } else {
          await tester.tap(find.byTooltip('取消'));
        }
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('open-settings')), findsOneWidget);
        expect(find.byType(SettingsPage), findsNothing);
      },
    );
  }

  testWidgets('profile deep link returns directly to its origin', (
    tester,
  ) async {
    await _mount(tester, signedIn: true, section: 'profile', withOrigin: true);
    expect(find.byKey(const Key('profile-save')), findsOneWidget);
    await tester.tap(find.byTooltip('取消'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsNothing);
    expect(find.byKey(const Key('open-settings')), findsOneWidget);
  });

  testWidgets('profile shortcut does not pop a route opened above its editor', (
    tester,
  ) async {
    await _mount(
      tester,
      signedIn: true,
      section: 'profile',
      autoEditProfile: true,
      withOrigin: true,
    );
    final editorContext = tester.element(
      find.byKey(const Key('profile-nickname')),
    );
    final editorRoute = ModalRoute.of(editorContext)!;
    final navigator = Navigator.of(editorContext);
    unawaited(
      navigator.push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('New destination')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    navigator.removeRoute(editorRoute);
    await tester.pumpAndSettle();
    expect(find.text('New destination'), findsOneWidget);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsNothing);
    expect(find.byKey(const Key('open-settings')), findsOneWidget);
  });

  testWidgets('invalidated profile shortcut does not pop its settings route', (
    tester,
  ) async {
    final harness = await _mount(
      tester,
      signedIn: true,
      section: 'profile',
      autoEditProfile: true,
      withOrigin: true,
    );
    harness.container.read(offlineCacheEpochProvider.notifier).invalidate();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.byKey(const Key('profile-nickname')), findsNothing);
    expect(find.byKey(const Key('open-settings')), findsNothing);
  });

  testWidgets('failed profile save keeps the editor and entered text', (
    tester,
  ) async {
    final harness = await _mount(tester, signedIn: true, section: 'profile');
    final edit = find.text('编辑资料');
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname')),
      'Kept nickname',
    );
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(harness.user.saveAttempts, 1);
    expect(find.byKey(const ValueKey('profile-nickname')), findsOneWidget);
    expect(find.text('Kept nickname'), findsOneWidget);
  });

  testWidgets('session invalidation removes an unsaved profile editor', (
    tester,
  ) async {
    final harness = await _mount(
      tester,
      signedIn: true,
      section: 'profile',
      autoEditProfile: true,
    );
    await tester.enterText(
      find.byKey(const ValueKey('profile-nickname')),
      'Private previous profile',
    );
    harness.container.read(offlineCacheEpochProvider.notifier).invalidate();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-nickname')), findsNothing);
    expect(find.text('Private previous profile'), findsNothing);
    expect(harness.user.saveAttempts, 0);
  });

  testWidgets(
    'late profile acknowledgement cannot restore an invalidated editor',
    (tester) async {
      final harness = await _mount(
        tester,
        signedIn: true,
        section: 'profile',
        autoEditProfile: true,
      );
      harness.user.savePending = Completer<bool>();
      await tester.enterText(
        find.byKey(const ValueKey('profile-nickname')),
        'Previous account pending',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('profile-save')));
      await tester.pump();
      expect(harness.user.saveAttempts, 1);
      harness.container.read(offlineCacheEpochProvider.notifier).invalidate();
      await tester.pumpAndSettle();
      harness.user.savePending!.complete(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('profile-nickname')), findsNothing);
      expect(find.text('Previous account pending'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('guests reach appearance without fetching account data', (
    tester,
  ) async {
    final harness = await _mount(tester, section: 'appearance');
    expect(harness.page.requests, 0);
    expect(harness.user.requests, 0);
    expect(find.text('跟随系统'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('appearance switches the navigation between dock and bar', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final handle = tester.ensureSemantics();
    try {
      final harness = await _mount(
        tester,
        section: 'appearance',
        language: 'en',
      );
      Matcher chosen(bool selected) =>
          isSemantics(isButton: true, isSelected: selected);
      final dock = find.text('Floating dock');
      final bar = find.text('Classic bar');
      final preview = find.byKey(const ValueKey('settings-navigation-preview'));
      await tester.ensureVisible(bar);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(dock), chosen(true));
      expect(tester.getSemantics(bar), chosen(false));
      expect(
        find.descendant(
          of: preview,
          matching: find.byType(GfNavigationSurface),
        ),
        findsOneWidget,
      );

      await tester.tap(bar);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      // The preview carries the real navigation through the change.
      expect(
        find.descendant(
          of: preview,
          matching: find.byType(GfNavigationMorphSurface),
        ),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      expect(
        harness.container.read(navigationStyleProvider),
        GfNavigationStyle.bar,
      );
      expect(
        find.descendant(
          of: preview,
          matching: find.byType(GfNavigationBarSurface),
        ),
        findsOneWidget,
      );
      expect(tester.getSemantics(bar), chosen(true));
      expect(tester.getSemantics(dock), chosen(false));
      expect(
        (await SharedPreferences.getInstance()).getString('navigation_style'),
        'bar',
      );
    } finally {
      handle.dispose();
    }
  });

  testWidgets('settings index opens the single text-size destination', (
    tester,
  ) async {
    await _mount(tester, language: 'en');
    final row = find.byKey(const ValueKey('settings-category-textSize'));
    expect(row, findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byType(TextSizeSettingsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('guest index exposes language, appearance and sign-in', (
    tester,
  ) async {
    final harness = await _mount(tester);
    expect(find.text('登录账号'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('settings-category-profile')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('settings-category-language')));
    await tester.pumpAndSettle();
    for (final label in ['简体中文', 'English', '日本語', 'Deutsch']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(harness.page.requests, 0);
    expect(harness.user.requests, 0);
  });

  testWidgets(
    'theme choices expose radio semantics and follow system brightness',
    (tester) async {
      final handle = tester.ensureSemantics();

      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final harness = await _mount(
        tester,
        section: 'appearance',
        language: 'en',
      );
      final system = find.byKey(const ValueKey('settings-theme-system'));
      expect(find.bySemanticsLabel('Follow system'), findsOneWidget);
      expect(
        tester
            .getSemantics(system)
            .getSemanticsData()
            .flagsCollection
            .isChecked,
        CheckedState.isTrue,
      );
      expect(Theme.of(tester.element(system)).brightness, Brightness.dark);
      await tester.tap(find.byKey(const ValueKey('settings-theme-light')));
      await tester.pumpAndSettle();
      expect(harness.container.read(themeModeProvider), ThemeMode.light);
      expect(Theme.of(tester.element(system)).brightness, Brightness.light);
      await tester.tap(system);
      await tester.pumpAndSettle();
      expect(harness.container.read(themeModeProvider), ThemeMode.system);
      expect(Theme.of(tester.element(system)).brightness, Brightness.dark);
      handle.dispose();
    },
  );

  testWidgets(
    'keyboard opens a category, selects a theme and returns to the index',
    (tester) async {
      final harness = await _mount(tester, language: 'en');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab); // Back
      await tester.sendKeyEvent(LogicalKeyboardKey.tab); // Appearance
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings-theme-system')),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab); // Back
      await tester.sendKeyEvent(LogicalKeyboardKey.tab); // Radio group
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(harness.container.read(themeModeProvider), ThemeMode.light);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings-category-appearance')),
        findsOneWidget,
      );
      expect(harness.page.requests, 0);
    },
  );

  for (final malformed in [false, true]) {
    testWidgets(
      'account refresh retains loaded identity after ${malformed ? 'malformed payload' : 'network failure'}',
      (tester) async {
        final harness = await _mount(
          tester,
          signedIn: true,
          section: 'account',
        );
        harness.page.fail = !malformed;
        harness.page.malformed = malformed;
        await tester
            .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
            .onRefresh();
        await tester.pumpAndSettle();
        expect(harness.page.requests, 2);
        expect(find.text('alice@example.com'), findsOneWidget);
        expect(find.byType(GfSettingsSkeleton), findsNothing);
        await tester.pump(const Duration(seconds: 4));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('session refresh retains previously loaded sessions on failure', (
    tester,
  ) async {
    final harness = await _mount(tester, signedIn: true, section: 'security');
    harness.user.fail = true;
    await tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
    expect(harness.user.requests, 2);
    expect(harness.page.requests, 2);
    await tester.scrollUntilVisible(
      find.text('当前设备'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('当前设备'), findsOneWidget);
    expect(find.byTooltip('吊销此会话'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'delayed token read cannot restore a previous session after a boundary',
    (tester) async {
      final storage = _DelayedTokenStorage();
      final harness = await _mount(
        tester,
        tokenStorage: storage,
        section: 'account',
        settle: false,
      );
      harness.container.read(offlineCacheEpochProvider.notifier).invalidate();
      await tester.pumpAndSettle();
      storage.initialRead.complete('expired-token');
      await tester.pumpAndSettle();
      expect(harness.page.requests, 0);
      expect(harness.user.requests, 0);
      expect(find.text('alice@example.com'), findsNothing);
      expect(find.text('登录账号'), findsOneWidget);
    },
  );

  testWidgets(
    'account boundary clears private content and rejects its pending refresh',
    (tester) async {
      final storage = MemoryTokenStorage();
      final harness = await _mount(
        tester,
        tokenStorage: storage,
        signedIn: true,
        section: 'account',
      );
      expect(find.text('alice@example.com'), findsOneWidget);
      final pending = Completer<PagePayload>();
      harness.page.pending = pending;
      final refreshing = tester
          .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
          .onRefresh();
      await storage.clear();
      harness.container.read(offlineCacheEpochProvider.notifier).invalidate();
      await tester.pumpAndSettle();
      expect(find.text('alice@example.com'), findsNothing);
      pending.complete(PagePayload.fromJson(settingsPayloadJson()));
      await refreshing;
      await tester.pumpAndSettle();
      expect(find.text('alice@example.com'), findsNothing);
      expect(find.text('登录账号'), findsOneWidget);
      harness.page.pending = null;
      harness.page.email = 'next@example.com';
      await storage.write('next-session');
      harness.container.read(offlineCacheEpochProvider.notifier).invalidate();
      await tester.pumpAndSettle();
      expect(find.text('alice@example.com'), findsNothing);
      expect(find.text('next@example.com'), findsOneWidget);
    },
  );

  testWidgets('session boundary clears the previous session list', (
    tester,
  ) async {
    final storage = MemoryTokenStorage();
    final harness = await _mount(
      tester,
      tokenStorage: storage,
      signedIn: true,
      section: 'security',
    );
    expect(find.text('当前设备'), findsOneWidget);
    await storage.clear();
    harness.container.read(offlineCacheEpochProvider.notifier).invalidate();
    await tester.pumpAndSettle();
    expect(find.text('当前设备'), findsNothing);
    expect(find.text('登录账号'), findsOneWidget);
  });

  for (final width in [320.0, 390.0, 768.0, 1024.0]) {
    for (final language in ['zh', 'en', 'ja', 'de']) {
      testWidgets(
        'all settings categories fit $width pixels, $language and 200% text',
        (tester) async {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final harness = await _mount(
            tester,
            signedIn: true,
            language: language,
            scale: 2,
            viewport: null,
          );
          expect(find.byType(GfTabBar), findsNothing);
          expect(harness.page.requests, 1);
          expect(harness.user.requests, 0);
          expect(tester.takeException(), isNull);
          final l10n = AppLocalizations.of(
            tester.element(find.byType(SettingsPage)),
          );
          final logout = find.widgetWithText(GfButton, l10n.settingsLogout);
          await tester.scrollUntilVisible(
            logout,
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(logout);
          await tester.pumpAndSettle();
          expect(find.text(l10n.settingsLogoutConfirm), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.tap(dialogAction(l10n.commonCancel));
          await tester.pumpAndSettle();
          expect(find.byType(GfAlertDialog), findsNothing);
          expect(harness.page.requests, 1);
          expect(harness.user.requests, 0);
          for (final section in [
            'appearance',
            'account',
            'privacy',
            'notifications',
            'data',
          ]) {
            final category = find.byKey(ValueKey('settings-category-$section'));
            // Categories now span device and account groups. Start each lookup
            // from the top so an earlier device row can also be constructed.
            final position = tester
                .state<ScrollableState>(find.byType(Scrollable).first)
                .position;
            position.jumpTo(position.minScrollExtent);
            await tester.pump();
            // Settings can extend beyond the lazy list's built children at
            // large text sizes; scroll to construct the next category first.
            await tester.scrollUntilVisible(
              category,
              180,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            await tester.tap(category);
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '$section initial viewport',
            );
            await tester.drag(
              find.byType(ListView).last,
              const Offset(0, -2000),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '$section scrolled viewport',
            );
            await tester.tap(
              find.byTooltip(
                AppLocalizations.of(
                  tester.element(find.byType(SettingsPage).last),
                ).commonBack,
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester
                  .widget<SettingsPage>(find.byType(SettingsPage))
                  .initialSection,
              isNull,
            );
          }
        },
      );
    }
  }
}
