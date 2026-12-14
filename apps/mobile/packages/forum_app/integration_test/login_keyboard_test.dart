import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/auth/login_page.dart';
import 'package:forum_app/src/pages/auth/sign_in_methods_sheet.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/reading_preferences.dart';
import 'package:forum_app/src/theme/glass_preferences_provider.dart';
import 'package:forum_app/src/updates/preview_status.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import '../test/fixtures/login_stub.dart';
import '../test/pages_behavior_test.dart' show NoopCache;
import '../test/pages_smoke_test.dart' show MemoryTokenStorage;

/// Run with the software keyboard enabled. No credentials are submitted.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('login keeps native input active in ${brightness.name}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final dio = Dio()..httpClientAdapter = LoginStubAdapter();
      addTearDown(() => dio.close(force: true));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dioProvider.overrideWithValue(dio),
            authDioProvider.overrideWithValue(dio),
            tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
            offlineTopicCacheProvider.overrideWithValue(NoopCache()),
            offlineChatCacheProvider.overrideWithValue(NoopCache()),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: gfThemeData(brightness),
            builder: (_, child) => AppTextScaleScope(
              child: AppFoldableGlassScope(
                child: PreviewStatusHost(
                  fetchStatus: () async => null,
                  child: child!,
                ),
              ),
            ),
            home: LoginPage(passkeyAvailability: () async => true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      var prepared = false;
      Future<void> capture(String name) async {
        await tester.pump(const Duration(milliseconds: 350));
        expect(tester.takeException(), isNull);
        final window = MediaQueryData.fromView(tester.view);
        if (name != 'methods') {
          final themeButton = find.byWidgetPredicate(
            (widget) =>
                widget is GfGlassIconButton &&
                (widget.symbol == 'sun' || widget.symbol == 'moon'),
          );
          expect(themeButton.hitTestable(), findsOneWidget);
          final right = tester.getTopRight(themeButton).dx;
          expect(
            right,
            lessThanOrEqualTo(window.size.width - window.padding.right),
          );
          expect(right, greaterThan(window.size.width * .60));
        }
        final label = 'login-${brightness.name}-$name';
        debugPrint(
          'LOGIN_IME $label size=${window.size} inset=${window.viewInsets.bottom}',
        );
        final available = window.size.height - window.viewInsets.bottom;
        if ((name == 'initial' || name == 'captcha' || name == 'confirm') &&
            available >= 400 &&
            MediaQuery.textScalerOf(
                  tester.element(find.byType(LoginPage)),
                ).scale(16) <=
                16) {
          final l10n = AppLocalizations.of(
            tester.element(find.byType(LoginPage)),
          );
          final label = name == 'confirm'
              ? l10n.authRegisterTitle
              : l10n.authLoginTitle;
          final submit = find.byWidgetPredicate(
            (w) => w is GfButton && w.label == label,
          );
          expect(submit.hitTestable(), findsOneWidget);
          expect(
            tester.getBottomLeft(submit).dy,
            lessThanOrEqualTo(available - window.padding.bottom),
          );
        }
        if (!const bool.fromEnvironment('YOURTJ_TEST_SCREENSHOTS')) return;
        if (!prepared && Platform.isAndroid) {
          await binding.convertFlutterSurfaceToImage();
          prepared = true;
        }
        await binding.takeScreenshot(label);
        await tester.pump(const Duration(milliseconds: 550));
      }

      Future<void> keyboard(bool visible) async {
        final deadline = DateTime.now().add(const Duration(seconds: 10));
        while ((tester.view.viewInsets.bottom > 0) != visible &&
            DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 80));
        }
        // Wait beyond the first frame of the IME animation to catch a
        // keyboard which briefly opens and closes after an editor rebuild.
        await tester.pump(const Duration(milliseconds: 650));
        expect(tester.view.viewInsets.bottom > 0, visible);
        expect(find.byType(LoginPage), findsOneWidget);
      }

      await capture('initial');
      final fields = find.byType(EditableText);
      for (var i = 0; i < 2; i++) {
        final field = fields.at(i);
        final state = tester.state<EditableTextState>(field);
        final input = find.ancestor(of: field, matching: find.byType(GfInput));
        if (field.hitTestable().evaluate().isEmpty) {
          await Scrollable.ensureVisible(tester.element(input), alignment: .5);
          await tester.pump();
        }
        await tester.tap(field);
        await keyboard(true);
        expect(tester.state<EditableTextState>(field), same(state));
        expect(state.widget.focusNode.hasPrimaryFocus, isTrue);
        final window = MediaQueryData.fromView(tester.view);
        expect(
          tester.getBottomLeft(input).dy,
          lessThanOrEqualTo(window.size.height - window.viewInsets.bottom),
        );
        // Wide controls may sit alongside the editor. Check the actual
        // scrolling viewport and each control's hit area in either layout.
        final viewport = find
            .ancestor(of: input, matching: find.byType(SingleChildScrollView))
            .first;
        final bounds = tester.getRect(input);
        expect(
          bounds.top,
          greaterThanOrEqualTo(tester.getTopLeft(viewport).dy),
        );
        for (final control in find.byType(GfGlassIconButton).evaluate()) {
          expect(
            tester.getRect(find.byWidget(control.widget)).overlaps(bounds),
            isFalse,
          );
        }
        expect(field.hitTestable(), findsOneWidget);
        // A focus change can trigger another caret scroll after the keyboard
        // has settled. Check the whole group when the viewport can fit it.
        if (i == 1) {
          final l10n = AppLocalizations.of(
            tester.element(find.byType(LoginPage)),
          );
          final submit = find.widgetWithText(GfButton, l10n.authLoginTitle);
          final area = tester.getRect(viewport);
          final top = tester.getTopLeft(find.byType(GfInput).first).dy;
          final bottom = tester.getBottomRight(submit).dy;
          if (bottom - top <= area.height) {
            expect(top, greaterThanOrEqualTo(area.top - 0.5));
            expect(bottom, lessThanOrEqualTo(area.bottom + 0.5));
          }
        }
        if (i == 0) await tester.enterText(field, 'campus-reader');
        await capture(i == 0 ? 'username' : 'password');
      }
      expect(
        tester.widget<EditableText>(fields.first).controller.text,
        'campus-reader',
      );
      // Dispatch the keyboard's Next action through the live input client.
      // No credentials are sent, and Done is not invoked on the final field.
      tester
          .state<EditableTextState>(fields.at(1))
          .performAction(TextInputAction.next);
      await tester.pump(const Duration(milliseconds: 850));
      await keyboard(true);
      expect(find.byKey(const Key('login-captcha')), findsOneWidget);
      expect(
        tester.widget<EditableText>(fields.at(2)).focusNode.hasPrimaryFocus,
        isTrue,
      );
      expect(fields.at(2).hitTestable(), findsOneWidget);
      await capture('captcha');
      FocusManager.instance.primaryFocus?.unfocus();
      await keyboard(false);
      await capture('dismissed');

      Future<void> tapVisible(Finder target) async {
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      final l10n = AppLocalizations.of(tester.element(find.byType(LoginPage)));
      await tapVisible(find.byKey(const Key('login-more-methods')));
      expect(find.byType(SignInMethodsSheet), findsOneWidget);
      await capture('methods');
      Navigator.of(tester.element(find.byType(SignInMethodsSheet))).pop();
      await tester.pumpAndSettle();
      await tapVisible(find.text(l10n.loginModeRegister).first);
      expect(fields, findsAtLeastNWidgets(4));
      await capture('register');
      final confirm = fields.at(3);
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await keyboard(true);
      await capture('confirm');
      expect(confirm.hitTestable(), findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      await keyboard(false);
      await tapVisible(find.text(l10n.loginModeLogin).first);
      await tapVisible(find.text(l10n.authForgotPassword));
      expect(find.text(l10n.authForgotTitle), findsWidgets);
      await capture('reset');
      await tester.tap(fields.first);
      await keyboard(true);
      await capture('reset-input');
      expect(fields.first.hitTestable(), findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      await keyboard(false);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
}
