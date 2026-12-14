import 'dart:convert';
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/auth/login_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:image/image.dart' as img;
import 'package:ui_kit/ui_kit.dart';
import 'fixtures/page_fixtures.dart';
import 'pages_behavior_test.dart' show NoopCache;
import 'pages_smoke_test.dart' show MemoryTokenStorage;

/// Serves the login page props; auth requests never leave the harness.
class _LoginOptions implements HttpClientAdapter {
  int loginKeyRequests = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions request,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (request.path == '/api/login-public-key') {
      loginKeyRequests++;
      throw DioException.connectionError(
        requestOptions: request,
        reason: 'offline',
      );
    }
    Object payload;
    switch (request.path) {
      case '/api/auth/passkey/status':
        payload = {
          'code': 0,
          'result': {'enabled': false},
        };
      case '/api/get-captcha':
        payload = {
          'code': 0,
          'result': {
            'captchaId': 'sample',
            'captchaImg': base64Encode(
              img.encodePng(img.Image(width: 60, height: 24)),
            ),
          },
        };
      case '/login':
        payload = {
          'component': 'auth.login',
          'props': {
            'initialMode': 'login',
            'redirectUrl': '/',
            'githubUrl': '/api/auth/github',
            'googleReady': false,
            'tongjiReady': false,
            'tongjiUrl': '/api/auth/tongji',
            'allowedDomains': <String>[],
            'termsOfServiceEnabled': false,
            'privacyPolicyEnabled': false,
          },
          'layout': minimalLayoutJson(),
          'url': '/login',
          'version': '1',
          'meta': {'title': 'Login'},
        };
      default:
        throw StateError('Unexpected test request: ${request.path}');
    }
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

void main() {
  const passwordToggleKey = Key('login-password-visibility');
  const confirmToggleKey = Key('register-confirm-password-visibility');

  Future<_LoginOptions> pumpLogin(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final storage = MemoryTokenStorage();
    final options = _LoginOptions();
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
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const LoginPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return options;
  }

  Finder fieldByLabel(String label) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.labelText == label,
  );

  Finder toggleSymbol(Key key) =>
      find.descendant(of: find.byKey(key), matching: find.byType(GfSymbol));

  AppLocalizations l10nOf(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(LoginPage)));

  testWidgets('Chinese password login keeps the form usable when offline', (
    tester,
  ) async {
    final options = await pumpLogin(tester, locale: const Locale('zh'));
    final l10n = l10nOf(tester);
    final username = fieldByLabel(l10n.authUsernameOrEmail);
    final password = fieldByLabel(l10n.authPassword);
    final submit = find.widgetWithText(GfButton, l10n.authLoginTitle);
    await tester.enterText(username, 'sample-reader');
    await tester.enterText(password, 'sample-input');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(options.loginKeyRequests, 1);
    final status = find.byType(GfStatusMessage);
    expect(tester.widget<GfStatusMessage>(status).message, '登录异常，请稍后重试');
    await tester.ensureVisible(status);
    expect(find.text('登录异常，请稍后重试').hitTestable(), findsOneWidget);
    expect(
      tester.widget<TextField>(username).controller!.text,
      'sample-reader',
    );
    expect(tester.widget<TextField>(password).controller!.text, 'sample-input');
    expect(tester.widget<TextField>(password).obscureText, isTrue);

    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(options.loginKeyRequests, 2);
  });

  testWidgets(
    'login password starts obscured behind a labelled reveal toggle',
    (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      await pumpLogin(tester);
      final l10n = l10nOf(tester);

      final password = fieldByLabel(l10n.authPassword);
      expect(password, findsOneWidget);
      final field = tester.widget<TextField>(password);
      expect(field.obscureText, isTrue);
      expect(field.enableSuggestions, isFalse);

      final toggle = find.byKey(passwordToggleKey);
      expect(toggle, findsOneWidget);
      expect(
        tester.widget<GfSymbol>(toggleSymbol(passwordToggleKey)).name,
        'eye',
      );
      final semantics = tester
          .getSemantics(find.byTooltip(l10n.authShowPassword))
          .getSemanticsData();
      expect(semantics.label, l10n.authShowPassword);
      expect(semantics.flagsCollection.isButton, isTrue);
      expect(semantics.flagsCollection.isEnabled, Tristate.isTrue);
      expect(semantics.hasAction(SemanticsAction.tap), isTrue);
      expect(semantics.flagsCollection.isToggled, Tristate.isFalse);
      semanticsHandle.dispose();
    },
  );

  testWidgets('reveal toggle shows the password and keeps text, focus, caret', (
    tester,
  ) async {
    final semanticsHandle = tester.ensureSemantics();
    await pumpLogin(tester);
    final l10n = l10nOf(tester);

    final password = fieldByLabel(l10n.authPassword);
    await tester.enterText(password, 'correct horse battery staple');
    await tester.pump();

    final field = tester.widget<TextField>(password);
    final controller = field.controller!;
    final focusNode = field.focusNode!;
    final selection = controller.selection;
    expect(focusNode.hasFocus, isTrue);

    await tester.tap(find.byKey(passwordToggleKey));
    await tester.pumpAndSettle();

    final revealedField = tester.widget<TextField>(password);
    expect(revealedField.obscureText, isFalse);
    // Revealing a password must not turn on IME suggestions: Flutter's
    // Android engine still uses a password-class input type when obscuring is
    // toggled off.
    expect(revealedField.enableSuggestions, isFalse);
    expect(controller.text, 'correct horse battery staple');
    expect(controller.selection, selection);
    expect(focusNode.hasFocus, isTrue);
    expect(
      tester.widget<GfSymbol>(toggleSymbol(passwordToggleKey)).name,
      'eye-off',
    );
    final semantics = tester
        .getSemantics(find.byTooltip(l10n.authHidePassword))
        .getSemanticsData();
    expect(semantics.label, l10n.authHidePassword);
    expect(semantics.flagsCollection.isToggled, Tristate.isTrue);
    semanticsHandle.dispose();
  });

  testWidgets('reveal toggle stays reachable by keyboard traversal', (
    tester,
  ) async {
    final semanticsHandle = tester.ensureSemantics();
    await pumpLogin(tester);
    final l10n = l10nOf(tester);

    final password = fieldByLabel(l10n.authPassword);
    await tester.enterText(password, 'secret');
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    final semantics = tester
        .getSemantics(find.byTooltip(l10n.authShowPassword))
        .getSemanticsData();
    expect(semantics.flagsCollection.isFocused, Tristate.isTrue);
    semanticsHandle.dispose();
  });

  testWidgets('toggling back obscures the password again', (tester) async {
    await pumpLogin(tester);
    final l10n = l10nOf(tester);

    final password = fieldByLabel(l10n.authPassword);
    await tester.enterText(password, 'hunter2');
    await tester.tap(find.byKey(passwordToggleKey));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(password).obscureText, isFalse);
    expect(tester.widget<TextField>(password).enableSuggestions, isFalse);

    await tester.tap(find.byKey(passwordToggleKey));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(password);
    expect(field.obscureText, isTrue);
    expect(field.enableSuggestions, isFalse);
    expect(field.controller!.text, 'hunter2');
    expect(find.byTooltip(l10n.authShowPassword), findsOneWidget);
  });

  testWidgets('reveal toggle keeps a 44px minimum tap target', (tester) async {
    await pumpLogin(tester);

    final size = tester.getSize(find.byKey(passwordToggleKey));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
  });

  testWidgets('register confirm password can be revealed the same way', (
    tester,
  ) async {
    await pumpLogin(tester);
    final l10n = l10nOf(tester);

    await tester.tap(find.text(l10n.loginModeRegister).first);
    await tester.pumpAndSettle();

    final confirm = fieldByLabel(l10n.authConfirmPassword);
    expect(confirm, findsOneWidget);
    expect(tester.widget<TextField>(confirm).obscureText, isTrue);

    await tester.enterText(confirm, 'second secret');
    await tester.tap(find.byKey(confirmToggleKey));
    await tester.pumpAndSettle();

    final revealedField = tester.widget<TextField>(confirm);
    expect(revealedField.obscureText, isFalse);
    expect(revealedField.enableSuggestions, isFalse);
    expect(revealedField.controller!.text, 'second secret');
  });
}
