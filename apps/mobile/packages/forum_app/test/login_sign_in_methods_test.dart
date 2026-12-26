import 'dart:convert';

import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/apple/apple_sign_in_button.dart';
import 'package:forum_app/src/pages/auth/login_page.dart';
import 'package:forum_app/src/pages/auth/sign_in_methods_sheet.dart';
import 'package:forum_app/src/providers.dart';
import 'package:image/image.dart' as img;
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/page_fixtures.dart';
import 'test_font_helpers.dart';
import 'pages_behavior_test.dart' show NoopCache;
import 'pages_smoke_test.dart' show MemoryTokenStorage;
import 'fixtures/folded_duo.dart';

const Key moreMethodsKey = Key('login-more-methods');
const Key captchaKey = Key('login-captcha');

final Finder _brand = find.byWidgetPredicate(
  (widget) => widget is Image && widget.semanticLabel == 'YourTJ',
);

/// Serves the `/login` page payload with a configurable provider set.
class _LoginOptions implements HttpClientAdapter {
  _LoginOptions({
    required this.tongji,
    required this.google,
    required this.github,
    required this.apple,
    required this.policies,
    required this.passkey,
  });

  final bool tongji;
  final bool google;
  final bool github;
  final bool apple;
  final bool policies;
  final bool passkey;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions request,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (request.path == '/api/auth/passkey/status') {
      return ResponseBody.fromString(
        jsonEncode({
          'code': 0,
          'result': {'enabled': passkey},
        }),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    if (request.path != '/login') {
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        'component': 'auth.login',
        'props': {
          'initialMode': 'login',
          'redirectUrl': '/',
          'githubUrl': github ? '/api/auth/github' : '',
          'githubReady': github,
          'googleReady': google,
          'appleReady': apple,
          'tongjiReady': tongji,
          'tongjiUrl': tongji ? '/api/auth/tongji' : '',
          'allowedDomains': <String>[],
          'termsOfServiceEnabled': policies,
          'privacyPolicyEnabled': policies,
        },
        'layout': minimalLayoutJson(),
        'url': '/login',
        'version': '1',
        'meta': {'title': 'Login'},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

/// Serves a captcha immediately so the revealed row matches the loaded state.
class _CaptchaAuth extends AuthController {
  _CaptchaAuth(GfApiClient client, TokenStorage storage)
    : super(
        authRepository: AuthRepository(client),
        apiClient: client,
        tokenStorage: storage,
      );

  CaptchaPayload? _payload;

  @override
  CaptchaPayload? get captcha => _payload;

  @override
  Future<void> loadCaptcha({
    bool preservePhaseOnError = false,
    bool silentOnError = false,
  }) async {
    _payload = CaptchaPayload(
      captchaId: 'test-captcha',
      captchaImg:
          'data:image/png;base64,'
          '${base64Encode(img.encodePng(img.Image(width: 60, height: 24)))}',
    );
    notifyListeners();
  }
}

class _Harness {
  _Harness(this.tester, this.container, this.l10n);

  final WidgetTester tester;
  final ProviderContainer container;
  final AppLocalizations l10n;

  Finder get control => find.byKey(moreMethodsKey);

  Finder get captcha => find.byKey(captchaKey);

  Rect get controlRect => tester.getRect(control);

  Rect get viewportRect =>
      tester.getRect(find.byType(SingleChildScrollView).first);

  ScrollPosition get scroll => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(SingleChildScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  double get scrollExtent => scroll.maxScrollExtent;

  double get contentHeight => scroll.maxScrollExtent + scroll.viewportDimension;

  Finder input(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );

  /// Types a password and taps outside its region, which is what reveals the
  /// captcha for every user who fills the password field.
  Future<void> revealCaptcha() async {
    await tester.enterText(input(l10n.authPassword), 'secret');
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(2, 300));
    await tester.pumpAndSettle();
  }

  Future<void> openControl() async {
    await tester.ensureVisible(control);
    await tester.pumpAndSettle();
    await tester.tap(control);
    await tester.pumpAndSettle();
  }
}

// The UI kit normally requests the platform font. Use the bundled Latin
// face for both measurement and painting of the controls in these tests.
ThemeData _loginTheme(bool deviceFonts) {
  final theme = gfThemeData(Brightness.light);
  if (!deviceFonts) return theme;
  final type = theme.extension<GfTypography>()!;
  final button = theme.outlinedButtonTheme.style!;
  final label = button.textStyle!.resolve({})!;
  return theme.copyWith(
    extensions: [
      ...theme.extensions.values,
      type.copyWith(subhead: type.subhead.copyWith(fontFamily: 'Roboto')),
    ],
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button.copyWith(
        textStyle: WidgetStatePropertyAll(label.copyWith(fontFamily: 'Roboto')),
      ),
    ),
  );
}

Future<_Harness> _pumpLogin(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double topInset = 0,
  double bottomInset = 0,
  bool deviceFonts = false,
  bool tongji = true,
  bool google = true,
  bool github = true,
  bool apple = false,
  bool policies = true,
  bool passkey = false,
  Locale locale = const Locale('en'),
  double textScale = 1,
  GfNativeWindowSnapshot? nativeWindow,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding(top: topInset, bottom: bottomInset);
  tester.view.viewPadding = tester.view.padding;
  addTearDown(tester.view.reset);
  if (deviceFonts) await loadTestFonts(tester);
  final storage = MemoryTokenStorage();
  final staged = MemoryTokenStorage();
  final client = GfApiClient(
    dio: Dio(),
    tokenStorage: storage,
    baseUrl: 'http://fake.local',
  );
  final adapter = _LoginOptions(
    tongji: tongji,
    google: google,
    github: github,
    apple: apple,
    policies: policies,
    passkey: passkey,
  );
  final container = ProviderContainer(
    overrides: [
      dioProvider.overrideWithValue(Dio()..httpClientAdapter = adapter),
      authDioProvider.overrideWithValue(Dio()..httpClientAdapter = adapter),
      tokenStorageProvider.overrideWithValue(storage),
      offlineTopicCacheProvider.overrideWithValue(NoopCache()),
      offlineChatCacheProvider.overrideWithValue(NoopCache()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: _loginTheme(deviceFonts),
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: nativeWindow == null
              ? child!
              : FoldableLayoutScope(
                  metrics: FoldableLayoutMetrics.fromContext(
                    context,
                    nativeWindow: nativeWindow,
                  ),
                  child: child!,
                ),
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LoginPage(
          // A fresh page per pump: the state owns the loaded login options.
          key: UniqueKey(),
          authController: _CaptchaAuth(client, staged),
          authTokenStorage: staged,
          passkeyAvailability: () async => passkey,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(
    tester,
    container,
    AppLocalizations.of(tester.element(find.byType(LoginPage))),
  );
}

void main() {
  // Real device metrics: bundled Roboto, safe-area insets and the captcha row
  // every password user sees. The control must be reachable without scrolling.
  for (final (String label, Size size, double top, double bottom) in [
    ('a 390x844 phone with iPhone insets', Size(390, 844), 47.0, 34.0),
    ('an iPhone SE 375x667', Size(375, 667), 20.0, 0.0),
    ('a 360x640 phone', Size(360, 640), 24.0, 0.0),
  ]) {
    for (final language in ['zh', 'en', 'ja', 'de']) {
      testWidgets('$label keeps the $language sign-in control reachable', (
        tester,
      ) async {
        final h = await _pumpLogin(
          tester,
          size: size,
          topInset: top,
          bottomInset: bottom,
          deviceFonts: true,
          locale: Locale(language),
        );
        expect(tester.takeException(), isNull);
        await h.revealCaptcha();
        expect(h.captcha, findsOneWidget);

        expect(h.control, findsOneWidget);
        expect(h.controlRect.height, greaterThanOrEqualTo(44));
        expect(h.controlRect.bottom, lessThanOrEqualTo(h.viewportRect.bottom));
        expect(h.control.hitTestable(), findsOneWidget);
        // Only German on the smallest surface keeps a few pixels of card
        // padding below the fold; everything the user acts on is above it.
        final double residual = size == const Size(360, 640) && language == 'de'
            ? 24
            : 0;
        expect(h.scrollExtent, lessThanOrEqualTo(residual));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the synthetic test font only leaves German short of the fold', (
    tester,
  ) async {
    // FlutterTest glyphs are one em wide, roughly twice the bundled Roboto.
    // German wraps to a three-line title and a four-line subtitle there, 78 px
    // more than English; closing that gap would need four-pixel field gaps.
    for (final language in ['zh', 'en', 'ja', 'de']) {
      final h = await _pumpLogin(
        tester,
        topInset: 47,
        bottomInset: 34,
        locale: Locale(language),
      );
      await h.revealCaptcha();
      expect(tester.takeException(), isNull);
      expect(h.control, findsOneWidget);
      if (language == 'de') {
        expect(h.scrollExtent, lessThanOrEqualTo(56));
      } else {
        expect(h.scrollExtent, 0);
        expect(h.control.hitTestable(), findsOneWidget);
      }
    }
  });

  for (final duo in [false, true]) {
    for (final passkey in [false, true]) {
      testWidgets(
        'short landscape shows all login methods (cover=$duo, passkey=$passkey)',
        (tester) async {
          // Both windows have already reserved 44 points for the dev strip.
          final safe = duo
              ? const FakeViewPadding(right: 84, bottom: 34)
              : const FakeViewPadding(left: 62, right: 62, bottom: 20);
          for (final language in ['zh', 'en', 'ja', 'de']) {
            final h = await _pumpLogin(
              tester,
              size: duo ? duoCoverLandscapeNoticeSize : const Size(874, 358),
              passkey: passkey,
              deviceFonts: true,
              locale: Locale(language),
            );
            tester.view
              ..viewPadding = safe
              ..padding = safe;
            await tester.pumpAndSettle();
            final inputs = find.byType(GfInput);
            final submit = find.widgetWithText(GfButton, h.l10n.authLoginTitle);
            final passkeyButton = find.byKey(const Key('login-passkey'));
            void visible(Finder target) {
              final bounds = tester.getRect(target);
              final view = h.viewportRect.inflate(.5);
              expect(
                view.contains(bounds.topLeft) &&
                    view.contains(bounds.bottomRight),
                isTrue,
                reason: '$language $target $bounds outside $view',
              );
              expect(target.hitTestable(), findsOneWidget);
            }

            void checkActions() {
              visible(find.bySubtype<GfSegmented<dynamic>>());
              visible(find.widgetWithText(GfButton, h.l10n.authForgotPassword));
              visible(inputs.first);
              visible(submit);
              visible(h.control);
              expect(passkeyButton, passkey ? findsOneWidget : findsNothing);
              if (passkey) {
                visible(passkeyButton);
                expect(
                  tester.getRect(passkeyButton).overlaps(h.controlRect),
                  isFalse,
                );
              }
            }

            void checkMargins(double minimum) {
              final top =
                  tester.getTopLeft(inputs.first).dy - h.viewportRect.top;
              final bottom =
                  h.viewportRect.bottom - tester.getBottomRight(submit).dy;
              expect(
                top,
                greaterThanOrEqualTo(minimum),
                reason: '$language top $top bottom $bottom',
              );
              expect(
                bottom,
                greaterThanOrEqualTo(minimum),
                reason: '$language top $top bottom $bottom',
              );
              expect(
                tester.getSize(submit).height,
                greaterThanOrEqualTo(GfControl.large),
              );
              expect(
                tester.getSize(inputs.first).height,
                greaterThanOrEqualTo(GfControl.large),
              );
            }

            checkActions();
            await tester.enterText(h.input(h.l10n.authPassword), 'test');
            tester.view
              ..padding = FakeViewPadding(left: safe.left, right: safe.right)
              ..viewInsets = FakeViewPadding(bottom: duo ? 193 : 180);
            await tester.pumpAndSettle();
            checkMargins(3);
            if (duo) visible(find.bySubtype<GfSegmented<dynamic>>());
            await tester.testTextInput.receiveAction(TextInputAction.next);
            await tester.pumpAndSettle();
            for (final target in [
              inputs.first,
              inputs.at(1),
              inputs.at(2),
              submit,
            ]) {
              visible(target);
            }
            checkMargins(6);
            expect(
              h.controlRect.top,
              greaterThanOrEqualTo(h.viewportRect.bottom - .5),
            );
            expect(
              tester.getRect(inputs.at(2)).overlaps(tester.getRect(submit)),
              isFalse,
            );
            FocusManager.instance.primaryFocus?.unfocus();
            tester.view
              ..viewInsets = FakeViewPadding.zero
              ..padding = safe;
            await tester.pumpAndSettle();
            checkActions();
            expect(tester.takeException(), isNull);
          }
        },
        variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      );
    }
  }

  testWidgets(
    'short landscape shows submit alongside an active captcha after rotation',
    (tester) async {
      final h = await _pumpLogin(
        tester,
        size: const Size(874, 358),
        deviceFonts: true,
        passkey: true,
      );
      const sides = FakeViewPadding(left: 62, right: 62);
      Future<void> resize(
        Size size,
        FakeViewPadding safe,
        double keyboard,
      ) async {
        tester.view
          ..physicalSize = size
          ..viewPadding = safe
          ..padding = safe
          ..viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
      }

      await tester.enterText(h.input(h.l10n.authPassword), 'test');
      await resize(const Size(874, 358), sides, 180);
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      final captcha = find.byType(EditableText).at(2);
      final submit = find.widgetWithText(GfButton, h.l10n.authLoginTitle);
      final editor = tester.state<EditableTextState>(captcha);
      const value = TextEditingValue(
        text: '1234',
        selection: TextSelection.collapsed(offset: 2),
      );
      tester.testTextInput.updateEditingValue(value);
      await tester.pumpAndSettle();
      for (final (size, safe, keyboard) in const [
        (Size(402, 768), FakeViewPadding.zero, 324.0),
        (duoCoverLandscapeNoticeSize, FakeViewPadding(right: 84), 193.0),
        (Size(874, 358), sides, 180.0),
      ]) {
        await resize(size, safe, keyboard);
        expect(tester.state<EditableTextState>(captcha), same(editor));
        expect(editor.widget.focusNode.hasPrimaryFocus, isTrue);
        expect(editor.widget.controller.value, value);
        expect(tester.testTextInput.isVisible, isTrue);
        final field = tester.getRect(find.byType(GfInput).at(2));
        final action = tester.getRect(submit);
        expect(h.viewportRect.inflate(.5).contains(field.topLeft), isTrue);
        expect(h.viewportRect.inflate(.5).contains(action.bottomRight), isTrue);
        if (size.width == 874) {
          expect(action.left, greaterThan(field.right));
        } else {
          expect(action.top, greaterThan(field.bottom));
        }
        expect(submit.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  for (final leading in [false, true]) {
    testWidgets(
      'a vertical fold keeps the full login workspace during typing (leading=$leading)',
      (tester) async {
        final safe = EdgeInsets.only(
          left: leading ? 84 : 0,
          right: leading ? 0 : 84,
          bottom: 34,
        );
        final window = GfNativeWindowSnapshot(
          size: duoLandscapeSize,
          safeArea: safe,
          divisionRects: const [duoDivision],
        );
        final h = await _pumpLogin(
          tester,
          size: window.size,
          nativeWindow: window,
          textScale: 33 / 17,
          locale: const Locale('zh'),
        );
        // A dev notice sits above the route. The side status strip is
        // consumed by SafeArea before the adaptive split positions the form.
        tester.view.viewPadding = FakeViewPadding(
          left: safe.left,
          top: 44,
          right: safe.right,
          bottom: safe.bottom,
        );
        tester.view.padding = tester.view.viewPadding;
        await tester.pumpAndSettle();
        final split = find.byKey(const ValueKey('login-adaptive-split'));
        final field = find.byType(EditableText).first;
        final button = find.widgetWithText(GfButton, h.l10n.authLoginTitle);
        final input = find.byType(GfInput).first;
        final initial = tester.getRect(input);
        await tester.enterText(field, 'reader');
        final editor = tester.state<EditableTextState>(field);
        for (final inset in [227.0, 420.0, 0.0]) {
          tester.view
            ..viewInsets = FakeViewPadding(bottom: inset)
            ..padding = FakeViewPadding(
              left: safe.left,
              top: 44,
              right: safe.right,
              bottom: inset == 0 ? safe.bottom : 0,
            );
          await tester.pumpAndSettle();
          final workspace = tester.getRect(split);
          expect(workspace.left, safe.left);
          expect(workspace.right, window.size.width - safe.right);
          expect(tester.getRect(input).left, initial.left);
          expect(tester.getRect(input).width, initial.width);
          expect(tester.getCenter(button).dx, initial.center.dx);
          expect(tester.state<EditableTextState>(field), same(editor));
          expect(editor.widget.focusNode.hasPrimaryFocus, isTrue);
          expect(editor.widget.controller.text, 'reader');
          expect(tester.testTextInput.isVisible, isTrue);
          expect(tester.takeException(), isNull);
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets('tabletop login clears the fold before and during typing', (
    tester,
  ) async {
    const fold = duoPortraitDivision;
    const window = GfNativeWindowSnapshot(
      size: duoInnerPortraitSize,
      safeArea: EdgeInsets.only(top: 82, bottom: 34),
      divisionRects: [fold],
    );
    final h = await _pumpLogin(
      tester,
      size: window.size,
      // The preview notice also occupies 44 points above the route.
      topInset: window.safeArea.top + 44,
      bottomInset: window.safeArea.bottom,
      nativeWindow: window,
      locale: const Locale('zh'),
    );
    final username = find.byType(EditableText).first;
    final password = h.input(h.l10n.authPassword);
    expect(tester.getRect(password).bottom, lessThanOrEqualTo(fold.top));
    final submit = find.widgetWithText(GfButton, h.l10n.authLoginTitle);
    expect(tester.getRect(submit).bottom, lessThanOrEqualTo(fold.top));
    expect(h.controlRect.top, greaterThanOrEqualTo(fold.bottom));
    await tester.tap(h.control);
    await tester.pumpAndSettle();
    expect(find.byType(SignInMethodsSheet), findsOneWidget);
    Navigator.of(tester.element(find.byType(SignInMethodsSheet))).pop();
    await tester.pumpAndSettle();
    await tester.enterText(username, 'reader');
    final editor = tester.state<EditableTextState>(username);
    const selection = TextSelection.collapsed(offset: 3);
    editor.widget.controller.selection = selection;

    for (final inset in [100.0, 360.0, 495.5, 0.0]) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      tester.view.padding = FakeViewPadding(
        top: 126,
        bottom: inset > 0 ? 0 : 34,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.state<EditableTextState>(username), same(editor));
      expect(editor.widget.focusNode.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(editor.widget.controller.selection, selection);
      expect(tester.getRect(username).bottom, lessThanOrEqualTo(fold.top));
      expect(tester.getRect(password).bottom, lessThanOrEqualTo(fold.top));
      expect(h.control, findsOneWidget);
    }
    expect(h.controlRect.top, greaterThanOrEqualTo(fold.bottom));

    await h.revealCaptcha();
    tester.view.viewInsets = const FakeViewPadding(bottom: 495.5);
    tester.view.padding = const FakeViewPadding(top: 126);
    await tester.pumpAndSettle();
    await tester.enterText(h.input(h.l10n.authCaptcha), '1234');
    await tester.pumpAndSettle();
    expect(tester.getRect(h.captcha).bottom, lessThanOrEqualTo(fold.top));
    expect(tester.getRect(submit).bottom, lessThanOrEqualTo(fold.top));
    final forgot = find.widgetWithText(GfButton, h.l10n.authForgotPassword);
    expect(tester.getRect(forgot).top, greaterThanOrEqualTo(126));
  });

  for (final language in ['en', 'de']) {
    testWidgets('large $language labels fit single-line sign-in controls', (
      tester,
    ) async {
      final h = await _pumpLogin(
        tester,
        // Duo cover after the side inset.
        size: duoCoverHudNoticeSize,
        locale: Locale(language),
        deviceFonts: true,
        textScale: 2,
      );
      for (final title in [
        h.l10n.loginModeRegister,
        h.l10n.loginModeLogin,
        h.l10n.authMoreSignInMethods,
      ]) {
        final box = tester.renderObject<RenderBox>(find.text(title).first);
        expect(
          box.getMaxIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(box.constraints.maxWidth),
          reason: title,
        );
      }
    });
  }

  testWidgets('German sign-in segments wrap between words at maximum size', (
    tester,
  ) async {
    final h = await _pumpLogin(
      tester,
      size: const Size(402, 768),
      locale: const Locale('de'),
      deviceFonts: true,
      textScale: 53 / 17,
    );
    for (final title in [h.l10n.loginModeRegister, h.l10n.loginModeLogin]) {
      final box = tester.renderObject<RenderBox>(find.text(title).first);
      expect(
        box.getMinIntrinsicWidth(double.infinity),
        lessThanOrEqualTo(box.constraints.maxWidth),
        reason: title,
      );
    }
  });

  for (final language in ['en', 'de']) {
    testWidgets(
      'large $language sign-in options fit above the portrait keyboard',
      (tester) async {
        final h = await _pumpLogin(
          tester,
          // 18 Pro below the top inset and dev notice.
          size: const Size(402, 768),
          locale: Locale(language),
          textScale: 33 / 17,
          deviceFonts: true,
        );
        final selector = find.bySubtype<GfSegmented<dynamic>>();
        final submit = find.widgetWithText(GfButton, h.l10n.authLoginTitle);
        final fields = find.byType(EditableText);
        for (final field in [fields.first, fields.at(1)]) {
          await tester.tap(field);
          tester.view.viewInsets = const FakeViewPadding(bottom: 328);
          await tester.pumpAndSettle();
          final visible = h.viewportRect;
          expect(
            tester.getTopLeft(selector).dy,
            greaterThanOrEqualTo(visible.top),
          );
          expect(
            tester.getBottomLeft(submit).dy,
            lessThanOrEqualTo(visible.bottom),
          );
          expect(h.controlRect.bottom, lessThanOrEqualTo(visible.bottom + .5));
          expect(h.control.hitTestable(), findsOneWidget);
          expect(
            tester.state<EditableTextState>(field).widget.focusNode.hasFocus,
            isTrue,
          );
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets(
    'large keyboard reveal leaves no clipped heading above the modes',
    (tester) async {
      final h = await _pumpLogin(
        tester,
        // One half-open pane, below the 44-point dev notice.
        size: duoHalfPaneNoticeSize,
        locale: const Locale('zh'),
        textScale: 32 / 17,
        bottomInset: 34,
      );
      final title = find.text(h.l10n.authLoginTitle).first;
      final submit = find.widgetWithText(GfButton, h.l10n.authLoginTitle);
      final selector = find.bySubtype<GfSegmented<dynamic>>();
      final first = find.byType(EditableText).first;
      await tester.tap(first);
      final editor = tester.state<EditableTextState>(first);
      // Start with the split keyboard. Then give the title its row back
      // and make the form short again without changing the input client.
      for (final bottom in [227.0, 190.0, 240.0]) {
        tester.view
          ..padding = FakeViewPadding.zero
          ..viewInsets = FakeViewPadding(bottom: bottom);
        await tester.pumpAndSettle();
        final rect = tester.getRect(title);
        final view = h.viewportRect;
        expect(tester.state<EditableTextState>(first), same(editor));
        expect(editor.widget.focusNode.hasFocus, isTrue);
        expect(
          tester.getBottomRight(submit).dy,
          lessThanOrEqualTo(view.bottom + .5),
        );
        expect(
          tester.getTopLeft(selector).dy,
          greaterThanOrEqualTo(view.top - .5),
        );
        if (bottom == 190) {
          expect(rect.top, greaterThanOrEqualTo(view.top - .5));
        } else {
          expect(rect.bottom, lessThanOrEqualTo(view.top + .5));
        }
      }
    },
  );

  testWidgets('a short form area drops the decorative header', (tester) async {
    final short = await _pumpLogin(
      tester,
      size: const Size(375, 667),
      topInset: 20,
      deviceFonts: true,
    );
    expect(_brand, findsNothing);
    expect(find.text(short.l10n.authLoginSubtitle), findsNothing);
    expect(find.text(short.l10n.authLoginTitle), findsWidgets);

    final tall = await _pumpLogin(
      tester,
      topInset: 47,
      bottomInset: 34,
      deviceFonts: true,
    );
    expect(_brand, findsOneWidget);
    expect(find.text(tall.l10n.authLoginSubtitle), findsOneWidget);

    // The keyboard shrinks the same area, so the header yields to the form.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(_brand, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login and registration share a centered brand', (tester) async {
    final h = await _pumpLogin(
      tester,
      topInset: 47,
      bottomInset: 34,
      deviceFonts: true,
    );
    final Image loginBrand = tester.widget<Image>(_brand);
    final Rect loginBrandRect = tester.getRect(_brand);
    expect(loginBrand.width, 192);
    expect(loginBrand.height, 44);
    expect(
      loginBrandRect.center.dx,
      closeTo(h.viewportRect.center.dx - 2, 0.5),
    );

    await tester.tap(find.text(h.l10n.loginModeRegister).first);
    await tester.pumpAndSettle();

    final Image registrationBrand = tester.widget<Image>(_brand);
    final Rect brandRect = tester.getRect(_brand);
    expect(registrationBrand.width, 192);
    expect(registrationBrand.height, 44);
    expect(brandRect.center.dx, closeTo(loginBrandRect.center.dx, 0.5));
    expect(
      brandRect.center.dy,
      lessThan(tester.view.physicalSize.height * 0.3),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the control opens one sheet with every available provider', (
    tester,
  ) async {
    final h = await _pumpLogin(tester, apple: true);
    expect(
      tester.widget<OutlinedButton>(h.control).focusNode?.hasFocus,
      isFalse,
    );

    await tester.tap(h.control);
    await tester.pumpAndSettle();

    expect(find.byType(SignInMethodsSheet), findsOneWidget);
    expect(find.text(h.l10n.authSignInMethods), findsWidgets);
    expect(find.text(h.l10n.loginTongji), findsOneWidget);
    expect(find.text(h.l10n.loginGoogle), findsOneWidget);
    expect(find.text(h.l10n.loginGithub), findsOneWidget);
    expect(find.text(h.l10n.loginTongjiHint), findsOneWidget);
    expect(find.text(h.l10n.loginTongjiPolicies), findsOneWidget);
    // Apple stays gated to native iOS sign-in.
    expect(
      find.byType(AppleSignInButton),
      defaultTargetPlatform == TargetPlatform.iOS
          ? findsOneWidget
          : findsNothing,
    );
    for (final label in [
      h.l10n.loginTongji,
      h.l10n.loginGoogle,
      h.l10n.loginGithub,
    ]) {
      final target = find.ancestor(
        of: find.text(label),
        matching: find.byType(OutlinedButton),
      );
      expect(target, findsOneWidget);
      final size = tester.getSize(target);
      expect(size.height, greaterThanOrEqualTo(44));
      expect(size.width, greaterThanOrEqualTo(44));
    }
    // Focus leaves the page control and enters the sheet.
    expect(
      tester.widget<OutlinedButton>(h.control).focusNode?.hasFocus,
      isFalse,
    );
    final sheetContext = tester.element(find.byType(SignInMethodsSheet));
    expect(FocusScope.of(sheetContext).hasFocus, isTrue);
  });

  testWidgets('dismissing the sheet restores the form and the control focus', (
    tester,
  ) async {
    final h = await _pumpLogin(tester);
    await h.openControl();
    expect(find.byType(SignInMethodsSheet), findsOneWidget);

    await tester.tapAt(const Offset(195, 40));
    await tester.pumpAndSettle();

    expect(find.byType(SignInMethodsSheet), findsNothing);
    expect(find.text(h.l10n.loginGoogle), findsNothing);
    expect(find.text(h.l10n.authPassword), findsOneWidget);
    expect(h.control, findsOneWidget);
    expect(
      tester.widget<OutlinedButton>(h.control).focusNode?.hasFocus,
      isTrue,
    );
  });

  testWidgets('Escape dismisses the sheet', (tester) async {
    final h = await _pumpLogin(tester);
    await h.openControl();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(SignInMethodsSheet), findsNothing);
  });

  testWidgets('an unconfigured provider never appears', (tester) async {
    final none = await _pumpLogin(
      tester,
      tongji: false,
      google: false,
      github: false,
    );
    expect(none.control, findsNothing);

    final googleOnly = await _pumpLogin(
      tester,
      tongji: false,
      google: true,
      github: false,
    );
    expect(googleOnly.control, findsOneWidget);
    await googleOnly.openControl();
    expect(find.text(googleOnly.l10n.loginGoogle), findsOneWidget);
    expect(find.text(googleOnly.l10n.loginTongji), findsNothing);
    expect(find.text(googleOnly.l10n.loginGithub), findsNothing);
    expect(find.text(googleOnly.l10n.loginTongjiHint), findsNothing);
  });

  testWidgets('a small phone with large text still reaches every provider', (
    tester,
  ) async {
    final h = await _pumpLogin(
      tester,
      size: const Size(320, 568),
      textScale: 2,
    );
    await h.openControl();
    expect(find.byType(SignInMethodsSheet), findsOneWidget);
    expect(find.text(h.l10n.loginTongji), findsOneWidget);
    expect(find.text(h.l10n.loginGoogle), findsOneWidget);
    expect(find.text(h.l10n.loginGithub), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the folded control and its sheet are announced', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final h = await _pumpLogin(tester);

    final SemanticsNode control = tester.semantics.find(h.control);
    expect(control.flagsCollection.isButton, isTrue);
    expect(control.label, contains(h.l10n.authMoreSignInMethods));

    await h.openControl();
    expect(
      tester.semantics.find(find.text(h.l10n.authSignInMethods)).label,
      contains(h.l10n.authSignInMethods),
    );
    expect(find.bySemanticsLabel(h.l10n.loginTongji), findsOneWidget);
    expect(find.bySemanticsLabel(h.l10n.loginGoogle), findsOneWidget);
    handle.dispose();
  });

  testWidgets('choosing a provider closes the sheet with that method', (
    tester,
  ) async {
    SignInMethod? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  selected = await showGfBottomSheet<SignInMethod>(
                    context,
                    builder: (_) => const SignInMethodsSheet(
                      methods: [
                        SignInMethod.tongji,
                        SignInMethod.google,
                        SignInMethod.github,
                      ],
                      termsOfServiceEnabled: false,
                      privacyPolicyEnabled: false,
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(selected, SignInMethod.google);
    expect(find.byType(SignInMethodsSheet), findsNothing);
  });

  group('availableSignInMethods', () {
    LoginPageProps options({
      bool tongji = false,
      bool google = false,
      bool github = false,
      bool apple = false,
    }) => LoginPageProps(
      initialMode: 'login',
      redirectUrl: '/',
      githubUrl: github ? '/api/auth/github' : '',
      githubReady: github,
      googleReady: google,
      appleReady: apple,
      tongjiReady: tongji,
    );

    test('login lists every published provider in display order', () {
      expect(
        availableSignInMethods(
          options(tongji: true, google: true, github: true, apple: true),
          loginMode: true,
          nativeAppleAvailable: true,
        ),
        [
          SignInMethod.apple,
          SignInMethod.tongji,
          SignInMethod.google,
          SignInMethod.github,
        ],
      );
    });

    test('GitHub availability uses readiness, not the Web login URL', () {
      for (final ready in [false, true]) {
        for (final url in ['', '/api/auth/github']) {
          final props = options().copyWith(githubReady: ready, githubUrl: url);
          expect(
            availableSignInMethods(props, loginMode: true),
            ready ? [SignInMethod.github] : isEmpty,
          );
        }
      }
      final legacy = LoginPageProps.fromJson({
        'initialMode': 'login',
        'redirectUrl': '/',
        'githubUrl': '/api/auth/github',
        'googleReady': false,
      });
      expect(availableSignInMethods(legacy, loginMode: true), isEmpty);
    });

    test('Apple needs a configured site and native iOS sign-in', () {
      expect(
        availableSignInMethods(
          options(apple: true),
          loginMode: true,
          nativeAppleAvailable: false,
        ),
        isEmpty,
      );
      expect(
        availableSignInMethods(
          options(apple: true),
          loginMode: true,
          nativeAppleAvailable: true,
        ),
        [SignInMethod.apple],
      );
    });

    test('registration keeps only Tongji', () {
      expect(
        availableSignInMethods(
          options(tongji: true, google: true, github: true, apple: true),
          loginMode: false,
          nativeAppleAvailable: true,
        ),
        [SignInMethod.tongji],
      );
    });
  });
}
