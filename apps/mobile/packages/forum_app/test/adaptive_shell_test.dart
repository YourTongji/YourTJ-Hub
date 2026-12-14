import 'dart:ui' show Tristate, SemanticsAction;
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/router.dart';
import 'package:forum_app/src/navigation/reading_window.dart';
import 'package:forum_app/src/navigation/reading_chrome.dart';
import 'package:forum_app/src/widgets/account_drawer.dart';
import 'package:forum_app/src/widgets/root_surface.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/page_fixtures.dart';
import 'pages_behavior_test.dart' show MemTokenStorage, NoopCache;

class _ReadingPage extends StatefulWidget {
  const _ReadingPage(this.name);
  final String name;
  @override
  State<_ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<_ReadingPage> {
  final scroll = ScrollController();
  int bodyPresses = 0;
  final input = TextEditingController();
  @override
  void dispose() {
    scroll.dispose();
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RootSurface(
    title: widget.name,
    body: (top, bottom) => Listener(
      onPointerDown: (_) => bodyPresses++,
      child: ListView(
        key: ValueKey('body-${widget.name}'),
        controller: scroll,
        padding: EdgeInsets.only(top: top, bottom: bottom),
        children: [
          TextField(controller: input),
          for (var i = 0; i < 50; i++)
            SizedBox(height: 60, child: Text('row $i')),
        ],
      ),
    ),
  );
}

Future<void> _checkHeldNames(WidgetTester tester, AppLocalizations l10n) async {
  final messages = find.byKey(const ValueKey('gf-bottom-navigation-target-3'));
  final gesture = await tester.startGesture(tester.getCenter(messages));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
  final labels = find.descendant(
    of: find.byKey(const ValueKey('gf-dock-magnifier')),
    matching: find.byType(Text),
  );
  expect(labels, findsNWidgets(4));
  for (final entry in labels.evaluate()) {
    final paragraph = entry.renderObject! as RenderParagraph;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: 'Held label must be complete: ${paragraph.text.toPlainText()}',
    );
  }
  expect(
    find.descendant(
      of: find.byKey(const ValueKey('gf-dock-menu-preview')),
      matching: find.text(l10n.navMessagesCompact),
    ),
    findsOneWidget,
  );
  await gesture.cancel();
  await tester.pumpAndSettle();
  expect(tester.getSemantics(messages).label, contains(l10n.navMessages));
  expect(tester.takeException(), isNull);
}

void main() {
  for (final locale in ['zh', 'en', 'ja', 'de']) {
    testWidgets('adaptive shell keeps reading state and safe insets ($locale)', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
      tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 34);
      addTearDown(tester.view.reset);
      var textScale = 2.0;
      final container = ProviderContainer(
        overrides: [
          tokenStorageProvider.overrideWithValue(MemTokenStorage()),
          currentUserProvider.overrideWith((_) async => null),
          offlineTopicCacheProvider.overrideWithValue(NoopCache()),
          offlineChatCacheProvider.overrideWithValue(NoopCache()),
          accountLayoutProvider.overrideWith(
            (_) async => LayoutPayload.fromJson(minimalLayoutJson()),
          ),
        ],
      );
      addTearDown(container.dispose);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/search',
            builder: (_, _) => const Scaffold(body: Text('Search page')),
          ),
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => GfShell(navigationShell: shell),
            branches: [
              for (final path in [
                '/',
                '/campus',
                '/notifications',
                '/messages',
              ])
                StatefulShellBranch(
                  routes: [
                    GoRoute(path: path, builder: (_, _) => _ReadingPage(path)),
                  ],
                ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            theme: gfThemeData(Brightness.light),
            locale: Locale(locale),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: true,
              ),
              child: child!,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<_ReadingPageState>(find.byType(_ReadingPage));
      final navigationRect = tester.getRect(find.byType(GfBottomNavigation));
      final composeRect = tester.getRect(
        find.byTooltip(
          AppLocalizations.of(
            tester.element(find.byType(_ReadingPage)),
          ).navPublish,
        ),
      );
      expect(
        composeRect.bottom,
        lessThanOrEqualTo(navigationRect.top - 8),
        reason: 'compose action must clear the measured bottom navigation',
      );
      // Outside the glass capsule, the backdrop must shield painted-over
      // rows. Hiding the bar reveals the very same scroll position and row.
      final point = Offset(18, navigationRect.top + 20);
      await tester.tapAt(point);
      expect(state.bodyPresses, 0);
      final chrome = container.read(readingChromeProvider);
      chrome.update(chrome.travel * .6, 180);
      await tester.pumpAndSettle();
      final partiallyHidden = tester.getRect(find.byType(GfBottomNavigation));
      expect(partiallyHidden.top, greaterThan(navigationRect.top));
      await tester.tapAt(Offset(18, partiallyHidden.top + 5));
      expect(
        state.bodyPresses,
        0,
        reason: 'the moving dock still covers the feed',
      );
      chrome.update(240, 240);
      await tester.pumpAndSettle();
      await tester.tapAt(point);
      expect(state.bodyPresses, 1);
      chrome.show();
      await tester.pumpAndSettle();
      state.input.text = 'Retained work';
      state.scroll.jumpTo(300);
      await tester.pumpAndSettle();
      expect(find.byType(GfBottomNavigation), findsOneWidget);

      for (final width in [600.0, 768.0, 1024.0, 1440.0]) {
        tester.view.physicalSize = Size(width, 420);
        await tester.pumpAndSettle();
        expect(find.byType(ReadingNavigationRail), findsOneWidget);
        expect(find.byType(GfBottomNavigation), findsNothing);
        expect(
          tester.getRect(find.byType(ReadingNavigationRail)).right,
          closeTo(tester.getRect(find.byType(_ReadingPage)).left, 1),
          reason: 'persistent navigation must touch its content workspace',
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('body-/'))).width,
          lessThanOrEqualTo(1120),
        );
        if (width >= 1024) {
          expect(
            tester.getSize(find.byKey(const ValueKey('body-/'))).width,
            greaterThan(720),
          );
        }
        expect(tester.state(find.byType(_ReadingPage)), same(state));
        expect(state.input.text, 'Retained work');
        expect(state.scroll.offset, 300);
        expect(tester.takeException(), isNull);
      }
      tester.view.physicalSize = const Size(1440, 200);
      await tester.pumpAndSettle();
      container.read(readingChromeProvider).show();
      await tester.drag(
        find.byType(ReadingNavigationRail),
        const Offset(0, -100),
      );
      await tester.pumpAndSettle();
      expect(
        container.read(readingChromeProvider).hidden,
        isFalse,
        reason:
            'Scrolling persistent destinations must not hide reading controls',
      );
      expect(state.scroll.offset, 300);
      tester.view.physicalSize = const Size(1440, 420);
      tester.view.padding = const FakeViewPadding(
        top: 44,
        bottom: 34,
        right: 44,
      );
      tester.view.viewPadding = const FakeViewPadding(
        top: 44,
        bottom: 34,
        right: 44,
      );
      await tester.pumpAndSettle();
      final l10n = AppLocalizations.of(tester.element(find.byType(GfShell)));
      await tester.drag(
        find.byType(ReadingNavigationRail),
        const Offset(0, 900),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip(l10n.navHome));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(ReadingNavigationRail),
          matching: find.text(l10n.navCampus),
        ),
        findsOneWidget,
        reason: 'wide navigation must identify destinations without a tooltip',
      );
      for (final text
          in find
              .descendant(
                of: find.byType(ReadingNavigationRail),
                matching: find.byType(Text),
              )
              .evaluate()) {
        final paragraph = text.renderObject! as RenderParagraph;
        expect(paragraph.didExceedMaxLines, isFalse);
        for (final box in paragraph.getBoxesForSelection(
          TextSelection(
            baseOffset: 0,
            extentOffset: (text.widget as Text).data!.length,
          ),
        )) {
          expect(box.left, greaterThanOrEqualTo(-1));
          expect(
            box.right,
            lessThanOrEqualTo(paragraph.size.width + 1),
            reason: 'navigation names must wrap inside the visible rail',
          );
        }
      }
      final semantics = tester.ensureSemantics();
      await tester.pumpAndSettle();
      final campusNode = tester.getSemantics(
        find.byKey(const ValueKey('rail-destination-1')),
      );
      expect(campusNode.label, contains(l10n.navCampus));
      expect(campusNode.flagsCollection.isButton, isTrue);
      expect(
        campusNode.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      final homeNode = tester.getSemantics(
        find.byKey(const ValueKey('rail-destination-0')),
      );
      expect(homeNode.flagsCollection.isSelected, Tristate.isTrue);
      semantics.dispose();
      final readingBounds = tester.getRect(
        find.byKey(const ValueKey('body-/')),
      );
      await tester.tap(find.byTooltip(l10n.navPublish));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const ValueKey('compose-menu'))).right,
        closeTo(readingBounds.right - 16, 1),
      );
      // Enlarged labels can make the menu taller than this short window.
      await tester.ensureVisible(find.byTooltip(l10n.commonClose));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.commonClose));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('compose-menu')), findsNothing);
      tester.view.viewInsets = const FakeViewPadding(bottom: 160);
      await tester.pumpAndSettle();
      expect(find.byType(ReadingNavigationRail), findsOneWidget);
      expect(tester.state(find.byType(_ReadingPage)), same(state));
      expect(state.input.text, 'Retained work');
      expect(tester.takeException(), isNull);
      tester.view.viewInsets = const FakeViewPadding();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.navCampus));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/campus');
      expect(
        tester.getSize(find.byKey(const ValueKey('body-/campus'))).width,
        greaterThan(720),
      );
      final railLeft = tester.getRect(find.byType(ReadingNavigationRail)).left;
      await tester.ensureVisible(find.byTooltip(l10n.notificationsTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.notificationsTitle));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(ReadingNavigationRail)).left,
        railLeft,
        reason: 'switching destinations must not move persistent navigation',
      );
      await tester.drag(
        find.byType(ReadingNavigationRail),
        const Offset(0, 900),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip(l10n.navHome));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.navHome));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/');
      expect(state.scroll.offset, 300);
      tester.view.physicalSize = const Size(320, 640);
      await tester.pumpAndSettle();
      expect(find.byType(ReadingNavigationRail), findsNothing);
      expect(find.byType(GfBottomNavigation), findsOneWidget);
      expect(tester.state(find.byType(_ReadingPage)), same(state));
      expect(tester.takeException(), isNull);
      await _checkHeldNames(tester, l10n);
      textScale = 1;
      tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
        top: 62,
        bottom: 34,
      );
      tester.view.physicalSize = const Size(402, 874);
      await tester.pumpAndSettle();
      await _checkHeldNames(tester, l10n);
      tester.view.physicalSize = const Size(1366, 1024);
      await tester.pumpAndSettle();
      final rail = find.byType(ReadingNavigationRail);
      expect(tester.getSize(rail).width, greaterThanOrEqualTo(200));
      final homeLabel = find.descendant(
        of: rail,
        matching: find.text(l10n.navHome),
      );
      final homeIcon = find.descendant(
        of: find.byKey(const ValueKey('rail-destination-0')),
        matching: find.byType(GfSymbol),
      );
      expect(
        tester.getCenter(homeIcon).dy,
        closeTo(tester.getCenter(homeLabel).dy, 1),
      );
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/campus');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/search');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(
        router.state.uri.path,
        '/search',
        reason: 'a pushed page must own keyboard input',
      );
      router.pop();
      await tester.pumpAndSettle();
      showDialog<void>(
        context: tester.element(find.byType(_ReadingPage).last),
        builder: (_) => const AlertDialog(content: Text('Keyboard guard')),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(
        router.state.uri.path,
        '/campus',
        reason: 'a modal must own keyboard input',
      );
      expect(find.text('Keyboard guard'), findsOneWidget);
      Navigator.of(
        tester.element(find.text('Keyboard guard')),
        rootNavigator: true,
      ).pop();
      await tester.pumpAndSettle();
      expect(state.input.text, 'Retained work');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
}
