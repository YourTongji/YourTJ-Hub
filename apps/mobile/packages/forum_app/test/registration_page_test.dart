import 'dart:async';
import 'dart:convert';
import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/auth/login_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/server_messages.dart';
import 'package:image/image.dart' as img;
import 'package:ui_kit/ui_kit.dart';
import 'package:go_router/go_router.dart';
import 'fixtures/page_fixtures.dart';
import 'pages_behavior_test.dart' show NoopCache;
import 'pages_smoke_test.dart' show MemoryTokenStorage;
import 'fixtures/folded_duo.dart';

class _Options implements HttpClientAdapter {
  _Options({
    required this.domains,
    required this.policies,
    this.fail = false,
    this.tongji = false,
    this.passwordSignupState,
    this.registrationMessageCode,
    this.registrationSuccessMessageCode,
  });
  String? passwordSignupState;
  final headers = <String?>[];
  final registrationBodies = <Map<String, dynamic>>[];
  @override
  void close({bool force = false}) {}
  final List<String> domains;
  final bool policies;
  final bool tongji;
  final String? registrationMessageCode;
  final String? registrationSuccessMessageCode;
  bool fail;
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
          'result': {'enabled': false},
        }),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    if (request.path == '/api/register') {
      registrationBodies.add(Map<String, dynamic>.from(request.data as Map));
      return ResponseBody.fromString(
        jsonEncode({
          'code': registrationSuccessMessageCode == null ? 1 : 0,
          'result': 'registered',
          'messageCode':
              registrationSuccessMessageCode ?? registrationMessageCode,
        }),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
          if (registrationSuccessMessageCode != null)
            'New-Token': ['registered-session'],
        },
      );
    }
    expect(request.path, '/login');
    if (fail) {
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionError,
      );
    }
    final authorization = request.headers['Authorization'] as String?;
    headers.add(authorization);
    final payload = authorization != null
        ? homePayloadJson()
        : {
            'component': 'auth.login',
            'props': {
              'initialMode': 'login',
              if (passwordSignupState != null)
                'passwordSignupState': passwordSignupState,
              'redirectUrl': '/',
              'githubUrl': '/api/auth/github',
              'githubReady': true,
              'googleReady': false,
              'tongjiReady': tongji,
              'tongjiUrl': '/api/auth/tongji',
              'allowedDomains': domains,
              'termsOfServiceEnabled': policies,
              'privacyPolicyEnabled': policies,
            },
            'layout': minimalLayoutJson(),
            'url': '/login',
            'version': '1',
            'meta': {'title': 'Login'},
          };
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

class _Auth extends AuthController {
  _Auth(GfApiClient client, TokenStorage storage)
    : super(
        authRepository: AuthRepository(client),
        apiClient: client,
        tokenStorage: storage,
      );
  final emails = <String>[];
  int captchaLoads = 0;
  bool? lastPreservePhaseOnError;
  bool? lastSilentOnError;
  Completer<void>? captchaGate;
  Object? captchaError;
  CaptchaPayload? captchaPayload;
  final loginRequests =
      <({String username, String password, String? captchaCode})>[];

  @override
  LoginPhase get phase =>
      loginRequests.isEmpty ? super.phase : LoginPhase.failed;

  @override
  String get error =>
      loginRequests.isEmpty ? super.error : 'Invalid credentials';

  @override
  Future<void> login({
    required String username,
    required String password,
    String? captchaId,
    String? captchaCode,
  }) async {
    loginRequests.add((
      username: username,
      password: password,
      captchaCode: captchaCode,
    ));
    notifyListeners();
  }

  @override
  CaptchaPayload? get captcha => captchaPayload;

  @override
  Future<void> loadCaptcha({
    bool preservePhaseOnError = false,
    bool silentOnError = false,
  }) async {
    captchaLoads++;
    lastPreservePhaseOnError = preservePhaseOnError;
    lastSilentOnError = silentOnError;
    final Completer<void>? gate = captchaGate;
    if (gate != null) await gate.future;
    if (captchaError != null) throw captchaError!;
    captchaPayload = CaptchaPayload(
      captchaId: 'test-captcha',
      captchaImg:
          'data:image/png;base64,${base64Encode(img.encodePng(img.Image(width: 2, height: 2)))}',
    );
    notifyListeners();
  }

  @override
  Future<String?> register({
    required String username,
    required String email,
    required String password,
    String? captchaId,
    String? captchaCode,
    String? locale,
  }) async {
    emails.add(email);
    return null;
  }
}

void main() {
  Future<
    ({
      _Auth auth,
      _Options options,
      ProviderContainer container,
      Future<void> Function(Locale) changeLocale,
    })
  >
  pump(
    WidgetTester tester, {
    List<String> domains = const [],
    bool policies = false,
    String? passwordSignupState,
    bool fail = false,
    bool oldSession = false,
    bool register = true,
    bool tongji = false,
    String? registrationMessageCode,
    String? registrationSuccessMessageCode,
    Locale locale = const Locale('en'),
    double width = 390,
    double textScale = 1,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final storage = MemoryTokenStorage();
    if (oldSession) await storage.write('old-token');
    final staged = MemoryTokenStorage();
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: storage,
      baseUrl: 'http://fake.local',
    );
    final auth = _Auth(client, staged);
    final options = _Options(
      domains: domains,
      policies: policies,
      passwordSignupState: passwordSignupState,
      fail: fail,
      tongji: tongji,
      registrationMessageCode: registrationMessageCode,
      registrationSuccessMessageCode: registrationSuccessMessageCode,
    );
    final container = ProviderContainer(
      overrides: [
        dioProvider.overrideWithValue(Dio()..httpClientAdapter = options),
        authDioProvider.overrideWithValue(Dio()..httpClientAdapter = options),
        tokenStorageProvider.overrideWithValue(storage),
        offlineTopicCacheProvider.overrideWithValue(NoopCache()),
        offlineChatCacheProvider.overrideWithValue(NoopCache()),
      ],
    );
    addTearDown(container.dispose);
    final router = registrationSuccessMessageCode == null
        ? null
        : GoRouter(
            initialLocation: '/login',
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) =>
                    const Scaffold(body: Text('Registration destination')),
              ),
              GoRoute(path: '/login', builder: (_, _) => const LoginPage()),
            ],
          );
    if (router != null) addTearDown(router.dispose);
    Future<void> render(Locale currentLocale) async {
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: router != null
              ? MaterialApp.router(
                  routerConfig: router,
                  theme: gfThemeData(Brightness.light),
                  locale: currentLocale,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                )
              : MaterialApp(
                  theme: gfThemeData(Brightness.light),
                  locale: currentLocale,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(textScale)),
                    child: child!,
                  ),
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home:
                      registrationMessageCode == null &&
                          registrationSuccessMessageCode == null
                      ? LoginPage(
                          authController: auth,
                          authTokenStorage: staged,
                        )
                      : const LoginPage(),
                ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await render(locale);
    if (register) {
      final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
      await tester.tap(find.text(l10n.loginModeRegister).first);
    }
    await tester.pumpAndSettle();
    return (
      auth: auth,
      options: options,
      container: container,
      changeLocale: render,
    );
  }

  for (final register in [false, true]) {
    testWidgets(
      'short screen keeps the primary action visible with register=$register',
      (tester) async {
        await pump(
          tester,
          register: register,
          passwordSignupState: 'open',
          locale: const Locale('zh'),
          width: 382,
        );
        // 678pt cover less the dev strip and either the bottom inset or IME.
        final available = register ? 600.0 : 369.0;
        await tester.binding.setSurfaceSize(Size(382, available));
        await tester.pumpAndSettle();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(LoginPage)),
        );
        final label = register ? l10n.authRegisterTitle : l10n.authLoginTitle;
        final submit = find.byWidgetPredicate(
          (widget) => widget is GfButton && widget.label == label,
        );
        expect(tester.getBottomLeft(submit).dy, lessThanOrEqualTo(available));
        expect(submit.hitTestable(), findsOneWidget);
        expect(tester.getSize(submit).height, greaterThanOrEqualTo(44));
        if (!register) {
          expect(
            find.text(l10n.authForgotPassword).hitTestable(),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'switching fields above a steady landscape keyboard keeps both rows visible',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(
        tester,
        register: false,
        locale: const Locale('zh'),
        width: 874,
      );
      await tester.binding.setSurfaceSize(const Size(874, 402));
      const safe = FakeViewPadding(left: 62, right: 62, bottom: 20);
      tester.view
        ..viewPadding = safe
        ..padding = safe;
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
      final submit = find.widgetWithText(GfButton, l10n.authLoginTitle);
      final fields = find.byType(EditableText);
      final account = find.ancestor(
        of: fields.first,
        matching: find.byType(GfInput),
      );
      final password = fields.at(1);

      await tester.tap(fields.first);
      tester.view
        ..padding = const FakeViewPadding(left: 62, right: 62)
        ..viewInsets = const FakeViewPadding(bottom: 224);
      await tester.pumpAndSettle();
      await tester.enterText(fields.first, 'campus');
      await tester.pumpAndSettle();
      final start = tester.getRect(account);
      expect(start.top, greaterThanOrEqualTo(0));
      expect(tester.getBottomRight(submit).dy, lessThanOrEqualTo(178));

      await tester.tap(password);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(password).focusNode.hasFocus, isTrue);
      expect(tester.getRect(account), start);
      await tester.enterText(password, 'test');
      await tester.pumpAndSettle();
      expect(tester.getRect(account), start);
      expect(tester.getBottomRight(submit).dy, lessThanOrEqualTo(178));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  for (final leading in [true, false]) {
    testWidgets(
      'Duo cover keeps sign-in visible when keyboards change (leading=$leading)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pump(
          tester,
          register: false,
          locale: const Locale('zh'),
          width: 678,
        );
        // The dev strip reserves 44 points of the 466-point landscape cover.
        await tester.binding.setSurfaceSize(duoCoverLandscapeNoticeSize);
        final insets = FakeViewPadding(
          left: leading ? 84 : 0,
          right: leading ? 0 : 84,
        );
        final safe = FakeViewPadding(
          left: insets.left,
          right: insets.right,
          bottom: 34,
        );
        tester.view
          ..viewPadding = safe
          ..padding = safe;
        await tester.pumpAndSettle();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(LoginPage)),
        );
        final submit = find.widgetWithText(GfButton, l10n.authLoginTitle);
        final account = find.byType(GfInput).first;
        final inputs = find.byType(EditableText);
        final password = inputs.at(1);
        final controls = [
          for (final tooltip in [
            l10n.commonBack,
            l10n.settingsAppLanguage,
            l10n.commonUseDarkTheme,
          ])
            find.byTooltip(tooltip),
        ];
        final initial = controls.map(tester.getRect).toList();
        final before = tester.getRect(account);
        final editor = tester.state<EditableTextState>(inputs.first);
        final more = find.byKey(const Key('login-more-methods'));
        expect(tester.getBottomRight(more).dy, lessThanOrEqualTo(422 - 34));
        await tester.tap(inputs.first);
        tester.view.padding = insets;
        for (final keyboard in [230.0, 193.0]) {
          if (keyboard == 193) await tester.tap(password);
          tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
          await tester.pumpAndSettle();
          expect(
            tester.getBottomRight(submit).dy,
            lessThanOrEqualTo(422 - keyboard),
          );
          final row = tester.getRect(account);
          expect(row.left, before.left);
          expect(row.width, before.width);
          expect(row.top, greaterThanOrEqualTo(0));
          expect(controls.map(tester.getRect), orderedEquals(initial));
          for (final rect in initial) {
            expect(rect.overlaps(row), isFalse);
            expect(rect.left, greaterThanOrEqualTo(insets.left));
            expect(rect.right, lessThanOrEqualTo(678 - insets.right));
          }
          expect(tester.state<EditableTextState>(inputs.first), same(editor));
          if (keyboard == 230) {
            expect(editor.widget.focusNode.hasFocus, isTrue);
            await tester.enterText(inputs.first, 'campus');
            await tester.pumpAndSettle();
            expect(tester.getRect(account), row);
          } else {
            expect(
              tester.widget<EditableText>(password).focusNode.hasFocus,
              isTrue,
            );
            expect(editor.widget.controller.text, 'campus');
          }
          expect(tester.testTextInput.isVisible, isTrue);
          expect(tester.takeException(), isNull);
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets(
    'short landscape keeps the complete sign-in button above the home indicator',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(
        tester,
        register: false,
        locale: const Locale('zh'),
        width: 874,
      );
      // 402 points with the 44-point preview status row already reserved.
      await tester.binding.setSurfaceSize(const Size(874, 358));
      const safe = FakeViewPadding(left: 62, right: 62, bottom: 20);
      tester.view
        ..viewPadding = safe
        ..padding = safe;
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
      final submit = find.widgetWithText(GfButton, l10n.authLoginTitle);
      expect(submit.hitTestable(), findsOneWidget);
      expect(tester.getBottomLeft(submit).dy, lessThanOrEqualTo(338));
      final card = find.byKey(const ValueKey('login-auth-card'));
      expect(tester.getSize(card).width, 520);
      expect(tester.getCenter(card).dx, 437);
      final controls = [
        l10n.commonBack,
        l10n.settingsAppLanguage,
        l10n.commonUseDarkTheme,
      ];
      final original = [
        for (final name in controls) tester.getRect(find.byTooltip(name)),
      ];
      for (final name in controls) {
        final control = find.byTooltip(name);
        expect(control.hitTestable(), findsOneWidget);
        expect(tester.getRect(control).overlaps(tester.getRect(card)), isFalse);
      }
      final password = find.byType(EditableText).at(1);
      await tester.tap(password);
      await tester.enterText(password, 'test');
      final editor = tester.state<EditableTextState>(password);
      for (final inset in [224.0, 0.0]) {
        if (inset == 0) FocusManager.instance.primaryFocus?.unfocus();
        tester.view
          ..padding = inset == 0
              ? safe
              : const FakeViewPadding(left: 62, right: 62)
          ..viewInsets = FakeViewPadding(bottom: inset);
        await tester.pumpAndSettle();
        expect(tester.state<EditableTextState>(password), same(editor));
        expect(editor.widget.controller.text, 'test');
        expect(password.hitTestable(), findsOneWidget);
        expect(
          tester.getBottomLeft(submit).dy,
          lessThanOrEqualTo(inset == 0 ? 338 : 358 - inset),
        );
        expect([
          for (final name in controls) tester.getRect(find.byTooltip(name)),
        ], original);
        expect(tester.takeException(), isNull);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  for (final language in ['de', 'en', 'ja', 'zh']) {
    testWidgets(
      'rotating with a smaller keyboard keeps the large password field visible ($language)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pump(
          tester,
          register: false,
          locale: Locale(language),
          width: 402,
          textScale: 33 / 17,
        );
        final l10n = AppLocalizations.of(
          tester.element(find.byType(LoginPage)),
        );
        final submit = find.byWidgetPredicate(
          (widget) => widget is GfButton && widget.label == l10n.authLoginTitle,
        );
        // The primary action should fit on one line without scaling the
        // user's chosen type size down, including CJK translations.
        expect(
          tester
              .getSize(
                find.descendant(
                  of: submit,
                  matching: find.text(l10n.authLoginTitle),
                ),
              )
              .height,
          lessThanOrEqualTo(GfControl.field),
          reason: 'Avoid wrapping at the end of a word on the primary button.',
        );
        // Portrait has a top inset and a dev strip. Both move out of the
        // form's way on rotation but the keyboard also gets shorter.
        await tester.binding.setSurfaceSize(const Size(402, 768));
        await tester.pumpAndSettle();
        final fields = find.byType(EditableText);
        final password = fields.at(1);
        await tester.ensureVisible(fields.first);
        await tester.pumpAndSettle();
        await tester.tap(fields.first);
        tester.view.viewInsets = const FakeViewPadding(bottom: 328);
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        final input = tester.state<EditableTextState>(password);
        expect(input.widget.focusNode.hasFocus, isTrue);
        final field = find.ancestor(
          of: password,
          matching: find.byType(GfInput),
        );
        final controller = input.widget.controller;
        const value = TextEditingValue(
          text: 'test-password',
          selection: TextSelection.collapsed(offset: 5),
        );
        controller.value = value;
        await tester.pumpAndSettle();
        expect(tester.getBottomLeft(submit).dy, lessThanOrEqualTo(440));
        for (final wide in [true, false]) {
          await tester.binding.setSurfaceSize(
            wide ? const Size(874, 402) : const Size(402, 768),
          );
          final padding = wide
              ? const FakeViewPadding(left: 62, right: 62)
              : const FakeViewPadding();
          tester.view
            ..padding = padding
            ..viewPadding = padding
            ..viewInsets = FakeViewPadding(bottom: wide ? 224 : 328);
          await tester.pumpAndSettle();
          expect(tester.state<EditableTextState>(password), same(input));
          expect(input.widget.focusNode.hasFocus, isTrue);
          expect(
            tester.getBottomLeft(field).dy,
            lessThanOrEqualTo(wide ? 178 : 440),
            reason: 'password over keyboard, wide=$wide',
          );
          expect(tester.getTopLeft(field).dy, greaterThanOrEqualTo(0));
          expect(password.hitTestable(), findsOneWidget);
          expect(input.widget.controller.value, value);
          if (wide) {
            expect(
              tester.getBottomLeft(submit).dy,
              lessThanOrEqualTo(178),
              reason:
                  'Keep the action and field visible: ${tester.getRect(field)}, ${tester.getRect(submit)}',
            );
          }
          expect(tester.takeException(), isNull);
        }
        expect(tester.getBottomLeft(submit).dy, lessThanOrEqualTo(440));
        // Restoring portrait also restores the mode selector when the
        // complete heading is too tall but both fields and the action fit.
        final selector = find.bySubtype<GfSegmented<dynamic>>();
        final viewport = find.ancestor(
          of: submit,
          matching: find.byType(SingleChildScrollView),
        );
        expect(
          tester.getTopLeft(selector).dy,
          greaterThanOrEqualTo(tester.getTopLeft(viewport).dy),
        );
        // Deliberately scroll to earlier fields. A focus keeper must not
        // fight a drag when the keyboard geometry is unchanged.
        final scroll = Scrollable.of(
          tester.element(password),
          axis: Axis.vertical,
        ).position;
        final offset = scroll.pixels;
        await tester.dragFrom(tester.getCenter(field), const Offset(0, 180));
        await tester.pumpAndSettle();
        expect(scroll.pixels, lessThan(offset));
        expect(input.widget.focusNode.hasFocus, isTrue);
      },
    );
  }

  testWidgets(
    'dragging from below the password keeps the keyboard and can expose submit',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(
        tester,
        register: false,
        locale: const Locale('zh'),
        width: 402,
        textScale: 53 / 17,
      );
      final password = find.byType(EditableText).at(1);
      await tester.enterText(password, 'secret');
      await tester.pumpAndSettle();
      await tester.binding.setSurfaceSize(const Size(874, 402));
      const safe = FakeViewPadding(left: 62, right: 62);
      tester.view
        ..viewPadding = safe
        ..padding = safe
        ..viewInsets = const FakeViewPadding(bottom: 224);
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
      final submit = find.widgetWithText(GfButton, l10n.authLoginTitle);
      final editor = tester.state<EditableTextState>(password);
      final value = editor.widget.controller.value;
      expect(editor.widget.focusNode.hasFocus, isTrue);
      expect(tester.getBottomRight(submit).dy, greaterThan(178));
      // Start just on the exposed top edge of the button. A scroll must
      // not end the password stage, dismiss the IME, or activate the button.
      final start = tester.getTopLeft(submit) + const Offset(100, 3);
      expect(start.dy, lessThan(178));
      await tester.dragFrom(start, const Offset(0, -126));
      await tester.pumpAndSettle();
      expect(editor.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(editor.widget.controller.value, value);
      expect(find.byKey(const Key('login-captcha')), findsNothing);
      expect(tester.getBottomRight(submit).dy, lessThanOrEqualTo(178));
      expect(submit.hitTestable(), findsOneWidget);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'the sign-in label is readable before focus at maximum iOS text size',
    (tester) async {
      await pump(
        tester,
        register: false,
        locale: const Locale('zh'),
        width: 402,
        textScale: 53 / 17,
      );
      final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
      final label = find.text(l10n.authUsernameOrEmail);
      expect(
        tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
        isFalse,
      );
      expect(tester.testTextInput.isVisible, isFalse);
    },
  );

  for (final (language, alternatives, insets) in [
    ('zh', false, [265.0, 223.0, 290.0, 265.0]),
    ('zh', true, [265.0, 223.0, 290.0, 265.0]),
    ('de', false, [265.0, 95.0]),
  ]) {
    testWidgets(
      'registration keeps complete rows above the cover keyboard ($language, alternatives=$alternatives)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pump(
          tester,
          tongji: alternatives,
          passwordSignupState: 'open',
          locale: Locale(language),
          width: 466,
        );
        // Duo cover below the development status row.
        await tester.binding.setSurfaceSize(duoCoverNoticeSize);
        tester.view
          ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
          ..padding = const FakeViewPadding(right: 84, bottom: 34);
        await tester.pumpAndSettle();
        final fields = find.byType(GfInput);
        final confirm = find.byType(EditableText).at(3);
        final l10n = AppLocalizations.of(
          tester.element(find.byType(LoginPage)),
        );
        final submit = find.widgetWithText(GfButton, l10n.authRegisterTitle);
        final viewport = find
            .ancestor(of: submit, matching: find.byType(SingleChildScrollView))
            .first;
        final last = alternatives
            ? find.byKey(const Key('login-more-methods'))
            : submit;
        await tester.ensureVisible(confirm);
        await tester.pumpAndSettle();
        await tester.tap(confirm);
        final editor = tester.state<EditableTextState>(confirm);
        for (final inset in insets) {
          tester.view
            ..padding = const FakeViewPadding(right: 84)
            ..viewInsets = FakeViewPadding(bottom: inset);
          await tester.pumpAndSettle();
          final view = tester.getRect(viewport);
          final end = tester.getBottomLeft(last).dy;
          // Only show the email row if it fits with both password fields
          // and the complete actions. Never leave part of a label at the top.
          final start = end - tester.getTopLeft(fields.at(1)).dy <= view.height
              ? 1
              : 2;
          expect(tester.state<EditableTextState>(confirm), same(editor));
          expect(editor.widget.focusNode.hasFocus, isTrue);
          expect(
            tester.getTopLeft(fields.at(start)).dy,
            greaterThanOrEqualTo(view.top - .5),
          );
          expect(
            tester.getBottomLeft(fields.at(start - 1)).dy,
            lessThanOrEqualTo(view.top + .5),
          );
          expect(end, lessThanOrEqualTo(view.bottom + .5));
          expect(submit.hitTestable(), findsOneWidget);
          expect(last.hitTestable(), findsOneWidget);
        }
      },
    );
  }

  testWidgets('landscape strong-password sheet keeps confirmation in view', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(
      tester,
      passwordSignupState: 'open',
      locale: const Locale('zh'),
      width: 874,
    );
    await tester.binding.setSurfaceSize(const Size(874, 402));
    tester.view
      ..viewPadding = const FakeViewPadding(left: 62, right: 62, bottom: 20)
      ..padding = const FakeViewPadding(left: 62, right: 62, bottom: 20);
    await tester.pumpAndSettle();
    final confirm = find.byType(EditableText).at(3);
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.enterText(confirm, 'Secret123');
    final input = tester.state<EditableTextState>(confirm);
    final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
    for (final inset in [224.0, 324.5, 343.0, 224.0, 0.0]) {
      tester.view
        ..padding = FakeViewPadding(
          left: 62,
          right: 62,
          bottom: inset == 0 ? 20 : 0,
        )
        ..viewInsets = FakeViewPadding(bottom: inset);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.state<EditableTextState>(confirm), same(input));
      expect(input.widget.focusNode.hasFocus, isTrue);
      expect(input.widget.controller.text, 'Secret123');
      expect(confirm.hitTestable(), findsOneWidget, reason: 'keyboard $inset');
      expect(tester.getTopLeft(confirm).dy, greaterThanOrEqualTo(0));
      expect(tester.getBottomRight(confirm).dy, lessThanOrEqualTo(402 - inset));
      for (final label in [
        l10n.commonBack,
        l10n.settingsAppLanguage,
        l10n.commonUseDarkTheme,
      ]) {
        final button = find.byTooltip(label);
        expect(button.hitTestable(), findsOneWidget);
        expect(
          tester.getRect(button).overlaps(tester.getRect(confirm)),
          isFalse,
        );
      }
    }
    // During interactive changes a host above the route can leave less than
    // one control height for a frame.
    tester.view.viewInsets = const FakeViewPadding(bottom: 366);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.state<EditableTextState>(confirm), same(input));
  });

  for (final register in [false, true]) {
    testWidgets(
      'the last field keeps its button above the cover keyboard with register=$register',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pump(
          tester,
          register: register,
          passwordSignupState: 'open',
          locale: const Locale('zh'),
          width: 382,
        );
        await tester.binding.setSurfaceSize(duoCoverHudNoticeSize);
        await tester.pumpAndSettle();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(LoginPage)),
        );
        final fields = find.byType(EditableText);
        final editor = register ? fields.at(3) : fields.at(1);
        await tester.tap(editor);
        await tester.enterText(editor, 'example');
        tester.view.viewInsets = const FakeViewPadding(bottom: 265);
        await tester.pumpAndSettle();
        if (!register) {
          expect(
            tester.widget<EditableText>(editor).focusNode.hasFocus,
            isTrue,
          );
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pump();
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('login-captcha')), findsOneWidget);
        }
        final last = fields.at(register ? 3 : 2);
        final label = register ? l10n.authRegisterTitle : l10n.authLoginTitle;
        final submit = find.byWidgetPredicate(
          (widget) => widget is GfButton && widget.label == label,
        );
        expect(tester.widget<EditableText>(last).focusNode.hasFocus, isTrue);
        expect(last.hitTestable(), findsOneWidget);
        expect(tester.getBottomLeft(submit).dy, lessThanOrEqualTo(369));
        expect(submit.hitTestable(), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets('changing auth modes starts the new form below the controls', (
    tester,
  ) async {
    await pump(tester, register: false, passwordSignupState: 'open');
    await tester.binding.setSurfaceSize(const Size(382, 412));
    await tester.pumpAndSettle();
    final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
    for (final (action, title) in [
      (l10n.loginModeRegister, l10n.authRegisterTitle),
      (l10n.loginModeLogin, l10n.authLoginTitle),
      (l10n.authForgotPassword, l10n.authForgotTitle),
    ]) {
      final target = find.text(action).first;
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text(title).first).dy,
        greaterThanOrEqualTo(48),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'unavailable password signup still exposes a failed Tongji sign-in and retry',
    (tester) async {
      const channel = MethodChannel('crossingthestreams.io/flutter_appauth');
      var attempts = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        _,
      ) async {
        attempts++;
        throw PlatformException(
          code: 'sso_review_failure',
          message: 'SSO review failure',
        );
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      await pump(tester, passwordSignupState: 'disabled', tongji: true);
      for (var i = 1; i <= 2; i++) {
        await tester.ensureVisible(find.byKey(const Key('login-more-methods')));
        await tester.tap(find.byKey(const Key('login-more-methods')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue with Tongji SSO'));
        await tester.pumpAndSettle();
        expect(attempts, i);
        expect(find.textContaining('SSO review failure'), findsOneWidget);
        expect(find.byKey(const Key('signup-availability')), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  for (final state in [
    'disabled',
    'daily_limit',
    'mail_unavailable',
    'unavailable',
  ]) {
    testWidgets(
      'registration $state is explained before collecting credentials',
      (tester) async {
        final result = await pump(tester, passwordSignupState: state);
        expect(find.byType(TextField), findsNothing);
        expect(find.byKey(const Key('signup-availability')), findsOneWidget);
        expect(result.auth.emails, isEmpty);
        final l = AppLocalizations.of(tester.element(find.byType(LoginPage)));
        await tester.tap(find.text(l.loginModeLogin).first);
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsWidgets);
      },
    );
  }
  Finder input(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );
  Finder submit() => find.byWidgetPredicate(
    (widget) => widget is GfButton && widget.size == GfButtonSize.extraLarge,
  );
  Future<void> fill(
    WidgetTester tester,
    String emailLabel,
    String email,
  ) async {
    await tester.enterText(input('Username'), 'mobile');
    await tester.enterText(input(emailLabel), email);
    await tester.enterText(input('Password'), 'test-password');
    await tester.enterText(input('Confirm password'), 'test-password');
  }

  for (final language in ['zh', 'en', 'ja', 'de']) {
    for (final width in [320.0, 390.0]) {
      testWidgets('$language auth modes at $width and 200% text', (
        tester,
      ) async {
        await pump(
          tester,
          register: false,
          tongji: true,
          policies: true,
          locale: Locale(language),
          width: width,
          textScale: 2,
        );
        final l10n = AppLocalizations.of(
          tester.element(find.byType(LoginPage)),
        );
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(input(l10n.authPassword));
        await tester.tap(input(l10n.authPassword));
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('login-captcha')), findsOneWidget);
        expect(
          tester.getSize(input(l10n.authCaptcha)).width,
          greaterThanOrEqualTo(140),
        );
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text(l10n.loginModeRegister).first);
        await tester.tap(find.text(l10n.loginModeRegister).first);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(input(l10n.authConfirmPassword))
              .autofillHints,
          contains(AutofillHints.newPassword),
        );
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text(l10n.loginModeLogin).first);
        await tester.tap(find.text(l10n.loginModeLogin).first);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(l10n.authForgotPassword));
        await tester.tap(find.text(l10n.authForgotPassword));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final register in [false, true]) {
    testWidgets(
      'Tongji sign-in appears in register=$register when configured',
      (tester) async {
        await pump(tester, register: register, tongji: true);
        // Secondary providers stay folded until the control is opened.
        expect(find.text('Continue with Tongji SSO'), findsNothing);
        await tester.ensureVisible(find.byKey(const Key('login-more-methods')));
        await tester.tap(find.byKey(const Key('login-more-methods')));
        await tester.pumpAndSettle();
        final button = find.widgetWithText(
          OutlinedButton,
          'Continue with Tongji SSO',
        );
        expect(button, findsOneWidget);
        expect(tester.widget<OutlinedButton>(button).onPressed, isNotNull);
        expect(find.textContaining('student-ID@tongji.edu.cn'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('Tongji sign-in stays hidden without campus configuration', (
    tester,
  ) async {
    await pump(tester, register: false);
    await tester.ensureVisible(find.byKey(const Key('login-more-methods')));
    await tester.tap(find.byKey(const Key('login-more-methods')));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Tongji SSO'), findsNothing);
    expect(find.text('Continue with GitHub'), findsOneWidget);
  });

  for (final short in [false, true]) {
    testWidgets(
      'Duo resizing keeps the whole fitting sign-in group visible (short=$short)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pump(tester, register: false, width: 382);
        await tester.binding.setSurfaceSize(duoCoverHudNoticeSize);
        await tester.pumpAndSettle();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(LoginPage)),
        );
        final password = find.byType(EditableText).at(1);
        await tester.tap(password);
        await tester.enterText(password, 'example');
        tester.view.viewInsets = const FakeViewPadding(bottom: 265);
        await tester.pumpAndSettle();
        final editor = tester.state<EditableTextState>(password);

        // A narrow landscape keyboard first scrolls the heading offscreen.
        await tester.binding.setSurfaceSize(duoCoverLandscapeHudNoticeSize);
        tester.view.viewInsets = const FakeViewPadding(bottom: 193);
        await tester.pumpAndSettle();
        if (!short) {
          await tester.binding.setSurfaceSize(duoLandscapeHudNoticeSize);
          tester.view.viewInsets = const FakeViewPadding(bottom: 227);
          await tester.pumpAndSettle();
        }
        final first = short
            ? find.byType(GfInput).first
            : find.widgetWithText(GfButton, l10n.authForgotPassword);
        final submit = find.widgetWithText(GfButton, l10n.authLoginTitle);
        final viewport = tester.getRect(
          find.ancestor(
            of: submit,
            matching: find.byType(SingleChildScrollView),
          ),
        );
        expect(tester.getTopLeft(first).dy, greaterThanOrEqualTo(viewport.top));
        expect(
          tester.getBottomLeft(submit).dy,
          lessThanOrEqualTo(viewport.bottom),
        );
        if (!short) {
          final methods = find.byKey(const Key('login-more-methods'));
          expect(
            tester.getBottomLeft(methods).dy,
            lessThanOrEqualTo(viewport.bottom),
            reason:
                'Header ${tester.getRect(first)}, methods ${tester.getRect(methods)}, viewport $viewport',
          );
        }
        expect(tester.state<EditableTextState>(password), same(editor));
        expect(editor.widget.focusNode.hasFocus, isTrue);
        expect(editor.widget.controller.text, 'example');
        expect(tester.testTextInput.isVisible, isTrue);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets(
    'a focused captcha survives stacking and returning inline on a Duo',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final result = await pump(
        tester,
        register: false,
        locale: const Locale('zh'),
        width: 382,
        textScale: 1.6,
      );
      final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
      await tester.tap(input(l10n.authPassword));
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      final challenge = find.byKey(const Key('login-captcha-refresh'));
      final code = input(l10n.authCaptcha);
      final editable = find.descendant(
        of: code,
        matching: find.byType(EditableText),
      );
      final cursor = tester.state<EditableTextState>(editable);
      const value = TextEditingValue(
        text: 'AB12',
        selection: TextSelection.collapsed(offset: 2),
      );
      tester.testTextInput.updateEditingValue(value);
      await tester.pumpAndSettle();
      for (final unfolded in [false, true, false]) {
        await tester.binding.setSurfaceSize(
          unfolded ? duoLandscapeHudNoticeSize : duoCoverHudNoticeSize,
        );
        tester.view.viewInsets = FakeViewPadding(bottom: unfolded ? 227 : 265);
        await tester.pumpAndSettle();
        expect(tester.state<EditableTextState>(editable), same(cursor));
        expect(cursor.widget.controller.value, value);
        expect(cursor.widget.focusNode.hasFocus, isTrue);
        expect(tester.testTextInput.isVisible, isTrue);
        expect(editable.hitTestable(), findsOneWidget);
        if (unfolded) {
          expect(
            tester.getTopRight(challenge).dx,
            lessThan(tester.getTopLeft(code).dx),
          );
        } else {
          expect(
            tester.getBottomLeft(challenge).dy,
            lessThan(tester.getTopLeft(code).dy),
          );
        }
      }
      expect(result.auth.captchaLoads, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('login captcha starts folded before password interaction', (
    tester,
  ) async {
    await pump(tester, register: false);

    expect(find.byKey(const Key('login-captcha')), findsNothing);
  });

  for (final delayed in [false, true]) {
    testWidgets(
      'explicit username focus wins over ${delayed ? 'delayed' : 'prefetched'} captcha',
      (tester) async {
        final h = await pump(tester, register: false);
        if (delayed) h.auth.captchaGate = Completer<void>();
        await tester.enterText(input('Username or email'), 'mobile');
        await tester.enterText(input('Password'), 'secret');
        await tester.tap(input('Username or email'));
        await tester.pumpAndSettle();
        if (delayed) {
          h.auth.captchaGate!.complete();
          await tester.pumpAndSettle();
        }

        expect(input('Captcha'), findsOneWidget);
        expect(
          tester
              .widget<TextField>(input('Username or email'))
              .focusNode!
              .hasFocus,
          isTrue,
        );
        expect(
          tester.widget<TextField>(input('Captcha')).focusNode!.hasFocus,
          isFalse,
        );
        expect(
          tester.widget<TextField>(input('Username or email')).controller!.text,
          'mobile',
        );
        expect(
          tester.widget<TextField>(input('Password')).controller!.text,
          'secret',
        );
      },
      variant: TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }

  testWidgets(
    'cancelling a touch or dragging back across a gap is not an outside tap',
    (tester) async {
      await pump(tester, register: false);
      final account = input('Username or email');
      final pw = input('Password');
      await tester.enterText(pw, 'secret');
      await tester.pumpAndSettle();
      final rows = find.byType(GfInput);
      Offset gap() =>
          (tester.getBottomLeft(rows.first) + tester.getTopRight(rows.at(1))) /
          2;

      final cancelled = await tester.startGesture(gap());
      await tester.pump();
      await cancelled.cancel();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(pw).focusNode!.hasFocus, isTrue);
      final gesture = await tester.startGesture(gap());
      await gesture.moveBy(const Offset(-50, 0));
      await gesture.moveTo(gap());
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(pw).focusNode!.hasFocus, isTrue);
      expect(find.byKey(const Key('login-captcha')), findsNothing);

      await tester.tap(account);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(account).focusNode!.hasFocus, isTrue);
      expect(find.byKey(const Key('login-captcha')), findsOneWidget);
      await tester.dragFrom(gap(), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(account).focusNode!.hasFocus, isTrue);
      await tester.tapAt(gap());
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'blank outside tap reveals captcha without opening another input',
    (tester) async {
      await pump(tester, register: false);
      await tester.enterText(input('Password'), 'secret');
      await tester.tapAt(const Offset(385, 1080));
      await tester.pumpAndSettle();

      expect(input('Captcha'), findsOneWidget);
      expect(
        tester.widget<TextField>(input('Password')).focusNode!.hasFocus,
        isFalse,
      );
      expect(
        tester.widget<TextField>(input('Captcha')).focusNode!.hasFocus,
        isFalse,
      );
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        tester.widget<TextField>(input('Password')).controller!.text,
        'secret',
      );
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'keyboard next enters password through a secure IME transition',
    (tester) async {
      addTearDown(tester.view.resetViewInsets);
      await pump(tester, register: false);
      await tester.enterText(input('Username or email'), 'mobile');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();

      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding();
      await tester.pump();
      await tester.pump();

      expect(
        tester.widget<TextField>(input('Password')).focusNode!.hasFocus,
        isTrue,
      );
      expect(find.byKey(const Key('login-captcha')), findsNothing);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      await tester.enterText(input('Password'), 'secret');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(input('Captcha')).focusNode!.hasFocus,
        isTrue,
      );
      expect(
        tester.widget<TextField>(input('Password')).controller!.text,
        'secret',
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'dismissing the secure keyboard does not reopen it on captcha',
    (tester) async {
      addTearDown(tester.view.resetViewInsets);
      await pump(tester, register: false);
      await tester.enterText(input('Password'), 'secret');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      tester.testTextInput.hide();
      tester.view.viewInsets = const FakeViewPadding();
      await tester.pumpAndSettle();

      expect(input('Captcha'), findsOneWidget);
      expect(
        tester.widget<TextField>(input('Password')).focusNode!.hasFocus,
        isFalse,
      );
      expect(
        tester.widget<TextField>(input('Captcha')).focusNode!.hasFocus,
        isFalse,
      );
      expect(tester.testTextInput.isVisible, isFalse);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  for (final label in ['Username or email', 'Captcha']) {
    testWidgets(
      'outside tap dismisses the $label keyboard and preserves its input',
      (tester) async {
        await pump(tester, register: false);
        if (label == 'Captcha') {
          await tester.enterText(input('Password'), 'secret');
          await tester.testTextInput.receiveAction(TextInputAction.next);
          await tester.pumpAndSettle();
        }
        await tester.enterText(input(label), 'retained');
        await tester.tap(
          find.byWidgetPredicate(
            (widget) => widget is Image && widget.semanticLabel == 'YourTJ',
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(input(label)).focusNode!.hasFocus,
          isFalse,
        );
        expect(tester.testTextInput.isVisible, isFalse);
        expect(
          tester.widget<TextField>(input(label)).controller!.text,
          'retained',
        );
      },
      variant: TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }

  testWidgets('registration next advances exactly one editable field', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(input('Username'), 'mobile');
    for (final label in ['Email', 'Password', 'Confirm password']) {
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      final editable = tester.widget<EditableText>(
        find.descendant(of: input(label), matching: find.byType(EditableText)),
      );
      expect(
        editable.focusNode.hasFocus,
        isTrue,
        reason: 'Next should focus $label',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'failed login preserves every field and allows a deliberate retry',
    (tester) async {
      final h = await pump(tester, register: false);
      await tester.enterText(input('Username or email'), 'mobile');
      await tester.enterText(input('Password'), 'secret');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      await tester.enterText(input('Captcha'), '1234');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(find.text('Invalid credentials'), findsOneWidget);
      expect(h.auth.loginRequests, [
        (username: 'mobile', password: 'secret', captchaCode: '1234'),
      ]);
      expect(
        tester.widget<TextField>(input('Username or email')).controller!.text,
        'mobile',
      );
      expect(
        tester.widget<TextField>(input('Password')).controller!.text,
        'secret',
      );
      expect(
        tester.widget<TextField>(input('Captcha')).controller!.text,
        '1234',
      );
      expect(tester.testTextInput.isVisible, isFalse);

      await tester.tap(input('Username or email'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(input('Username or email'))
            .focusNode!
            .hasFocus,
        isTrue,
      );
      await tester.enterText(input('Username or email'), 'mobile-fixed');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(input('Captcha')).focusNode!.hasFocus,
        isTrue,
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(h.auth.loginRequests.last.username, 'mobile-fixed');
      expect(h.auth.loginRequests.length, 2);
    },
  );

  testWidgets(
    'switching mode cancels a delayed captcha handoff and keeps credentials',
    (tester) async {
      final h = await pump(tester, register: false);
      h.auth.captchaGate = Completer<void>();
      await tester.enterText(input('Username or email'), 'mobile');
      await tester.enterText(input('Password'), 'secret');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      await tester.tap(find.text('Sign up').first);
      await tester.pumpAndSettle();
      h.auth.captchaGate!.complete();
      await tester.pumpAndSettle();

      expect(input('Captcha'), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        tester.widget<TextField>(input('Username')).controller!.text,
        'mobile',
      );
      expect(
        tester.widget<TextField>(input('Password')).controller!.text,
        'secret',
      );
      await tester.tap(find.text('Sign in').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login-captcha')), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(
        tester.widget<TextField>(input('Username or email')).controller!.text,
        'mobile',
      );
    },
  );

  testWidgets('leaving login cancels a delayed captcha handoff', (
    tester,
  ) async {
    final h = await pump(tester, register: false);
    h.auth.captchaGate = Completer<void>();
    await tester.enterText(input('Password'), 'secret');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    h.auth.captchaGate!.complete();
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('password blur reveals captcha and refocus keeps it visible', (
    tester,
  ) async {
    final h = await pump(tester, register: false);
    final password = input('Password');
    final username = input('Username or email');

    await tester.tap(password);
    await tester.pump();
    expect(find.byKey(const Key('login-captcha')), findsNothing);
    expect(h.auth.captchaLoads, 1);

    await tester.tap(username);
    await tester.pump();
    // Reveal is committed from a post-frame callback so the focus handoff
    // itself is not rebuilt mid-transfer; the next frame contains the image.
    await tester.pump();
    expect(find.byKey(const Key('login-captcha')), findsOneWidget);
    expect(input('Captcha'), findsOneWidget);
    expect(h.auth.captchaLoads, 1);
    expect(h.auth.lastPreservePhaseOnError, isTrue);

    final captcha = input('Captcha');
    await tester.tap(captcha);
    await tester.pump();
    expect(tester.widget<TextField>(captcha).focusNode?.hasFocus, isTrue);

    await tester.tap(password);
    await tester.pump();
    await tester.tap(username);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-captcha')), findsOneWidget);
    expect(h.auth.captchaLoads, 1);
  });

  testWidgets('focus bounce during captcha request stays latched and deduped', (
    tester,
  ) async {
    final h = await pump(tester, register: false);
    h.auth.captchaGate = Completer<void>();

    await tester.tap(input('Password'));
    await tester.pump();
    expect(h.auth.captchaLoads, 1);
    expect(find.byKey(const Key('login-captcha')), findsNothing);

    await tester.tap(input('Username or email'));
    await tester.pump();
    await tester.tap(input('Password'));
    await tester.pump();
    await tester.tap(input('Username or email'));
    await tester.pump();

    expect(find.byKey(const Key('login-captcha')), findsOneWidget);
    expect(h.auth.captchaLoads, 1);

    h.auth.captchaGate!.complete();
    await tester.pumpAndSettle();
    expect(input('Captcha'), findsOneWidget);
  });

  testWidgets(
    'blank-space pointer intent reveals captcha without focus battle',
    (tester) async {
      final h = await pump(tester, register: false);

      await tester.tap(input('Password'));
      await tester.pump();
      expect(find.byKey(const Key('login-captcha')), findsNothing);

      await tester.tapAt(const Offset(385, 1080));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login-captcha')), findsOneWidget);
      expect(h.auth.captchaLoads, 1);
    },
  );

  testWidgets(
    'captcha prefetch failure stays silent and retries when visible',
    (tester) async {
      final h = await pump(tester, register: false);
      h.auth.captchaError = StateError('offline');

      await tester.tap(input('Password'));
      await tester.pump();
      expect(h.auth.captchaLoads, 1);
      expect(find.text('Failed to load captcha'), findsNothing);
      expect(find.byKey(const Key('login-captcha')), findsNothing);

      h.auth.captchaError = null;
      await tester.tap(input('Username or email'));
      await tester.pumpAndSettle();

      expect(h.auth.captchaLoads, 2);
      expect(find.byKey(const Key('login-captcha')), findsOneWidget);
      expect(input('Captcha'), findsOneWidget);
    },
  );

  testWidgets('captcha dark filter changes with theme without refetching', (
    tester,
  ) async {
    final h = await pump(tester, register: false);
    final username = input('Username or email');
    await tester.tap(input('Password'));
    await tester.tap(username);
    await tester.pumpAndSettle();

    expect(find.byType(ColorFiltered), findsNothing);
    expect(h.auth.captchaLoads, 1);
    final String? captchaId = h.auth.captcha?.captchaId;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: h.container,
        child: MaterialApp(
          theme: gfThemeData(Brightness.dark),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LoginPage(
            authController: h.auth,
            authTokenStorage: MemoryTokenStorage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final filter = tester.widget<ColorFiltered>(find.byType(ColorFiltered));
    expect(filter.colorFilter.toString(), contains('255.0'));
    expect(h.auth.captchaLoads, 1);
    expect(h.auth.captcha?.captchaId, captchaId);
  });

  testWidgets(
    'sign-in loads social availability before entering registration',
    (tester) async {
      final h = await pump(tester, register: false, oldSession: true);
      expect(h.options.headers, [null]);
      await tester.ensureVisible(find.byKey(const Key('login-more-methods')));
      await tester.tap(find.byKey(const Key('login-more-methods')));
      await tester.pumpAndSettle();
      final github = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Continue with GitHub'),
      );
      expect(github.onPressed, isNotNull);
      expect(
        find.widgetWithText(OutlinedButton, 'Continue with Google'),
        findsNothing,
      );
    },
  );

  testWidgets('registration options never carry the previous account session', (
    tester,
  ) async {
    final h = await pump(tester, oldSession: true, domains: ['tongji.edu.cn']);
    expect(find.byKey(const Key('register-email-domain')), findsOneWidget);
    expect(h.options.headers, [null]);
  });
  testWidgets(
    'registration joins selected domain and requires published policies',
    (tester) async {
      final h = await pump(
        tester,
        domains: ['tongji.edu.cn', 's.tongji.edu.cn'],
        policies: true,
      );
      await fill(tester, 'Email username', 'student');
      expect(tester.widget<GfButton>(submit()).onPressed, isNull);
      expect(find.text('Privacy policy'), findsOneWidget);
      await tester.tap(find.byKey(const Key('register-email-domain')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('@s.tongji.edu.cn').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.ensureVisible(submit());
      await tester.tap(submit());
      await tester.pumpAndSettle();
      expect(h.auth.emails, ['student@s.tongji.edu.cn']);
      await tester.pump(const Duration(seconds: 4));
    },
  );
  for (final language in ['zh', 'en', 'ja', 'de']) {
    testWidgets(
      '$language registration request and verification toast use the selected language',
      (tester) async {
        final h = await pump(
          tester,
          locale: Locale(language),
          registrationSuccessMessageCode: 'auth.register.emailVerify',
        );
        final l10n = AppLocalizations.of(
          tester.element(find.byType(LoginPage)),
        );
        await tester.enterText(input(l10n.authUsername), 'mobile');
        await tester.enterText(input(l10n.authEmail), 'student@tongji.edu.cn');
        await tester.enterText(input(l10n.authPassword), 'test-password');
        await tester.enterText(
          input(l10n.authConfirmPassword),
          'test-password',
        );
        await tester.ensureVisible(submit());
        await tester.tap(submit());
        await tester.pumpAndSettle();
        expect(h.options.registrationBodies.single['locale'], language);
        expect(find.text(l10n.authRegisterEmailVerify), findsOneWidget);
        expect(find.text(l10n.authRegisterSuccess), findsNothing);
        expect(input(l10n.authEmail), findsNothing);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets('registration retry uses the current language on the same form', (
    tester,
  ) async {
    final h = await pump(
      tester,
      registrationMessageCode: 'auth.register.failed',
    );
    await fill(tester, 'Email', 'student@example.com');
    await tester.ensureVisible(submit());
    await tester.tap(submit());
    await tester.pumpAndSettle();
    expect(h.options.registrationBodies.single['locale'], 'en');

    final form = tester.state(find.byType(LoginPage));
    await h.changeLocale(const Locale('ja', 'JP'));
    expect(tester.state(find.byType(LoginPage)), same(form));
    final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
    expect(l10n.localeName, 'ja');
    expect(
      tester.widget<TextField>(input(l10n.authEmail)).controller!.text,
      'student@example.com',
    );
    await tester.ensureVisible(submit());
    await tester.tap(submit());
    await tester.pumpAndSettle();
    expect(h.options.registrationBodies.map((body) => body['locale']), [
      'en',
      'ja',
    ]);
  });

  testWidgets(
    'created-account mail failure uses actionable copy in four locales',
    (tester) async {
      for (final language in ['zh', 'en', 'ja', 'de']) {
        await pump(
          tester,
          locale: Locale(language),
          registrationSuccessMessageCode: 'auth.register.emailRetry',
        );
        final l = AppLocalizations.of(tester.element(find.byType(LoginPage)));
        await tester.enterText(input(l.authUsername), 'mobile');
        await tester.enterText(input(l.authEmail), 'student@tongji.edu.cn');
        await tester.enterText(input(l.authPassword), 'test-password');
        await tester.enterText(input(l.authConfirmPassword), 'test-password');
        await tester.ensureVisible(submit());
        await tester.tap(submit());
        await tester.pumpAndSettle();
        expect(find.text(l.authRegisterSuccess), findsNothing);
        expect(find.text(l.authRegisterEmailVerify), findsNothing);
        expect(
          find.text(
            resolveErrorMessage(
              l,
              const ApiException(
                fallbackMessage: '',
                messageCode: 'auth.register.emailRetry',
              ),
            ),
          ),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets('registration without verification keeps generic success toast', (
    tester,
  ) async {
    await pump(tester, registrationSuccessMessageCode: 'auth.login.success');
    final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
    await fill(tester, 'Email', 'student@tongji.edu.cn');
    await tester.ensureVisible(submit());
    await tester.tap(submit());
    await tester.pumpAndSettle();
    expect(find.text(l10n.authRegisterSuccess), findsOneWidget);
    expect(find.text(l10n.authRegisterEmailVerify), findsNothing);
  });

  testWidgets(
    'unrestricted registration keeps the full email and rejects mismatched passwords',
    (tester) async {
      final h = await pump(tester);
      await fill(tester, 'Email', 'person@example.test');
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(find.byKey(const Key('register-email-domain')), findsNothing);
      await tester.enterText(input('Confirm password'), 'different');
      await tester.ensureVisible(submit());
      await tester.tap(submit());
      await tester.pumpAndSettle();
      expect(h.auth.emails, isEmpty);
      expect(find.text('The passwords do not match'), findsOneWidget);
      await tester.enterText(input('Confirm password'), 'test-password');
      await tester.ensureVisible(submit());
      await tester.tap(submit());
      await tester.pumpAndSettle();
      expect(h.auth.emails, ['person@example.test']);
      await tester.pump(const Duration(seconds: 4));
    },
  );
  testWidgets('restricted registration accepts a pasted full email', (
    tester,
  ) async {
    final h = await pump(tester, domains: ['tongji.edu.cn']);
    await fill(tester, 'Email username', ' student@TONGJI.edu.cn ');
    await tester.ensureVisible(submit());
    await tester.tap(submit());
    await tester.pumpAndSettle();
    expect(h.auth.emails, ['student@tongji.edu.cn']);
    await tester.pump(const Duration(seconds: 4));
  });

  for (final failure in {
    'auth.register.dailyQuota':
        "Today's registration quota is full. Please try again tomorrow.",
    'auth.register.retryLogin':
        "Your account was created, but automatic sign-in did not finish. Sign in to continue; do not register again.",
    'auth.register.failed': 'Registration failed',
    'common.request.invalidParams': 'Invalid request parameters',
    'unknown.registration.error': 'Failed to load',
  }.entries) {
    testWidgets('registration displays server reason: ${failure.key}', (
      tester,
    ) async {
      await pump(tester, registrationMessageCode: failure.key);
      await fill(tester, 'Email', 'student@tongji.edu.cn');
      await tester.ensureVisible(submit());
      await tester.tap(submit());
      await tester.pumpAndSettle();
      expect(find.text(failure.value), findsOneWidget);
      expect(
        find.text('Registered successfully, please sign in'),
        findsNothing,
      );
      expect(
        find.text(
          'Registration successful. A verification email was sent; check your inbox. No email? Sign in and resend it under Account security.',
        ),
        findsNothing,
      );
      expect(find.text('Unable to register, please retry'), findsNothing);
      expect(input('Confirm password'), findsOneWidget);
    });
  }

  for (final language in ['zh', 'en', 'ja', 'de']) {
    for (final code in ['auth.username.exists', 'auth.email.exists']) {
      testWidgets('$language $code hangs occupied registration on its field', (
        tester,
      ) async {
        // 每种占用码单独 pump。同一 test 里再次 pumpWidget(const LoginPage())
        // 会复用 State，第二次提交仍打到第一次的客户端。
        await pump(
          tester,
          locale: Locale(language),
          registrationMessageCode: code,
        );
        final l10n = AppLocalizations.of(
          tester.element(find.byType(LoginPage)),
        );
        await tester.enterText(input(l10n.authUsername), 'mobile');
        await tester.enterText(input(l10n.authEmail), 'student@tongji.edu.cn');
        await tester.enterText(input(l10n.authPassword), 'password123');
        await tester.enterText(input(l10n.authConfirmPassword), 'password123');
        await tester.ensureVisible(submit());
        await tester.tap(submit());
        await tester.pumpAndSettle();
        final message = resolveErrorMessage(
          l10n,
          ApiException(fallbackMessage: '注册失败', messageCode: code),
        );
        expect(message, isNot('注册失败'));
        expect(message, isNot('Registration failed'));
        final username = tester.widget<TextField>(input(l10n.authUsername));
        final email = tester.widget<TextField>(input(l10n.authEmail));
        if (code == 'auth.username.exists') {
          expect(username.decoration?.errorText, message);
          expect(email.decoration?.errorText, isNull);
        } else {
          expect(email.decoration?.errorText, message);
          expect(username.decoration?.errorText, isNull);
        }
        expect(find.text(message), findsOneWidget);
        expect(find.text('注册失败'), findsNothing);
        expect(find.text('Registration failed'), findsNothing);
      });
    }
  }

  testWidgets('registration failure uses the selected Chinese locale', (
    tester,
  ) async {
    await pump(
      tester,
      locale: const Locale('zh'),
      registrationMessageCode: 'auth.register.failed',
    );
    await tester.enterText(input('用户名'), 'mobile');
    await tester.enterText(input('邮箱'), 'student@tongji.edu.cn');
    await tester.enterText(input('密码'), 'password123');
    await tester.enterText(input('确认密码'), 'password123');
    await tester.ensureVisible(submit());
    await tester.tap(submit());
    await tester.pumpAndSettle();
    expect(find.text('注册失败'), findsOneWidget);
    expect(find.text('Unable to register, please retry'), findsNothing);
  });

  testWidgets('pasted email selects its published domain', (tester) async {
    final h = await pump(tester, domains: ['tongji.edu.cn', 's.tongji.edu.cn']);
    await fill(tester, 'Email username', 'student@s.tongji.edu.cn');
    await tester.ensureVisible(submit());
    await tester.tap(submit());
    await tester.pumpAndSettle();
    expect(h.auth.emails, ['student@s.tongji.edu.cn']);
    await tester.pump(const Duration(seconds: 4));
  });

  for (final email in ['student@example.com', 'student@@tongji.edu.cn', '']) {
    testWidgets('restricted registration rejects invalid address: $email', (
      tester,
    ) async {
      final h = await pump(tester, domains: ['tongji.edu.cn']);
      await fill(tester, 'Email username', email);
      await tester.ensureVisible(submit());
      await tester.tap(submit());
      await tester.pumpAndSettle();
      expect(h.auth.emails, isEmpty);
      expect(find.byKey(const Key('register-email-domain')), findsOneWidget);
    });
  }

  testWidgets('failed registration options can retry without losing the form', (
    tester,
  ) async {
    final h = await pump(tester, fail: true, register: false);
    await tester.enterText(input('Username or email'), 'retained');
    final l = AppLocalizations.of(tester.element(find.byType(LoginPage)));
    await tester.tap(find.text(l.loginModeRegister).first);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    h.options.fail = false;
    await tester.tap(find.text(l.authCheckSignupAvailability));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(input('Username')).controller!.text,
      'retained',
    );
    expect(tester.widget<GfButton>(submit()).onPressed, isNotNull);
  });
}
