import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/local/writing_store.dart';
import 'package:forum_app/src/navigation/window_reserved_regions.dart';
import 'package:forum_app/src/pages/topic/mention_panel.dart';
import 'package:forum_app/src/pages/topic/mention_session.dart';
import 'package:forum_app/src/pages/topic/topic_page.dart';
import 'package:forum_app/src/pages/topic/topic_side_actions.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/theme/glass_preferences_provider.dart';
import 'package:forum_app/src/widgets/status_views.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';
// ignore: depend_on_referenced_packages
import 'package:visibility_detector/visibility_detector.dart';

import 'fixtures/page_fixtures.dart';
import 'pages_smoke_test.dart' show MemoryTokenStorage, NoopOfflineCache;

class _TopicTestPages extends PageRepository {
  _TopicTestPages(super.client, this.payload);

  final Map<String, dynamic> payload;

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async =>
      parsePayload(payload);
}

class _FixedClarityNotifier extends GlassClarityNotifier {
  _FixedClarityNotifier(this._clarity);
  final GfGlassClarity _clarity;

  @override
  GfGlassClarity build() => _clarity;
}

Map<String, dynamic> _topicWithReplyJson({required bool guest}) {
  final json = topicDetailPayloadJson();
  final props = json['props'] as Map<String, dynamic>;
  final stream = props['postStream'] as Map<String, dynamic>;
  final first = (stream['posts'] as List).first as Map<String, dynamic>;
  stream['posts'] = <Map<String, dynamic>>[
    first,
    <String, dynamic>{
      ...first,
      'id': 9002,
      'postNo': 2,
      'content': '这是一条可长按的评论内容',
      'renderedContent': '<p>这是一条可长按的评论内容</p>',
      'author': <String, dynamic>{
        'id': 2,
        'username': 'alice',
        'nickname': '爱丽丝',
        'avatarUrl': '',
      },
      'isOwnPost': false,
    },
  ];
  stream['maxPostNo'] = 2;
  stream['total'] = 2;
  (props['topic'] as Map<String, dynamic>)['replyCount'] = 1;
  (props['permissions'] as Map<String, dynamic>)['canPost'] = !guest;
  final layout = json['layout'] as Map<String, dynamic>;
  (layout['viewer'] as Map<String, dynamic>)['isAuthenticated'] = !guest;
  return json;
}

class _FoldSnapshot extends NativeWindowSnapshotNotifier {
  _FoldSnapshot(this.window);
  final GfNativeWindowSnapshot window;

  @override
  GfNativeWindowSnapshot build() => window;
}

Future<void> _pumpTopic(
  WidgetTester tester, {
  required Size size,
  WindowReservedRegions? reserved,
  bool guest = false,
  EdgeInsets padding = EdgeInsets.zero,
  EdgeInsets viewInsets = EdgeInsets.zero,
  GfGlassClarity clarity = GfGlassClarity.balanced,
  GfNativeWindowSnapshot? nativeWindow,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(
    left: padding.left,
    top: padding.top,
    right: padding.right,
    bottom: padding.bottom,
  );
  tester.view.viewPadding = tester.view.padding;
  tester.view.viewInsets = FakeViewPadding(
    left: viewInsets.left,
    top: viewInsets.top,
    right: viewInsets.right,
    bottom: viewInsets.bottom,
  );
  addTearDown(tester.view.reset);

  final client = GfApiClient(
    dio: Dio(),
    tokenStorage: MemoryTokenStorage(),
    baseUrl: 'http://fake',
  );
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const TopicPage(topicId: 100)),
      GoRoute(
        path: '/login',
        builder: (_, _) =>
            Scaffold(appBar: AppBar(title: const Text('Sign in'))),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(client),
        pageRepositoryProvider.overrideWithValue(
          _TopicTestPages(client, _topicWithReplyJson(guest: guest)),
        ),
        currentUserProvider.overrideWith(
          (_) async => guest ? null : const CurrentUser(id: 99, username: 'me'),
        ),
        tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
        offlineTopicCacheProvider.overrideWithValue(NoopOfflineCache()),
        writingStoreProvider.overrideWithValue(WritingStore()),
        glassClarityProvider.overrideWith(() => _FixedClarityNotifier(clarity)),
        if (nativeWindow != null)
          nativeWindowSnapshotProvider.overrideWith(
            () => _FoldSnapshot(nativeWindow),
          ),
        if (reserved != null)
          windowReservedRegionsProvider.overrideWith(
            (_) => Stream<WindowReservedRegions>.value(reserved),
          ),
      ],
      child: MaterialApp.router(
        theme: gfThemeData(Brightness.light),
        routerConfig: router,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => AppFoldableGlassScope(child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  testWidgets(
    'expanded topic and replies respect both edges of the active fold',
    (tester) async {
      const native = GfNativeWindowSnapshot(
        size: Size(951, 669),
        safeArea: EdgeInsets.only(left: 84, bottom: 34),
        userInterfaceIdiom: GfUserInterfaceIdiom.phone,
        divisionRects: [Rect.fromLTRB(455.5, 0, 495.5, 669)],
      );
      await _pumpTopic(
        tester,
        size: native.size,
        padding: native.safeArea,
        nativeWindow: native,
      );
      final body = tester.getRect(find.byKey(const Key('topic-content-pane')));
      final replies = tester.getRect(
        find.byKey(const Key('topic-replies-pane')),
      );
      final composer = tester.getRect(
        find.byKey(const Key('topic-composer-pane')),
      );
      expect(body.left, native.safeArea.left);
      expect(body.right, native.divisionRects.single.left);
      expect(replies.left, native.divisionRects.single.right);
      expect(composer.left, replies.left);
      expect(tester.takeException(), isNull);
    },
  );

  for (final leftHUD in [false, true]) {
    testWidgets(
      'large-text topic and input share the safe pane (HUD on left: $leftHUD)',
      (tester) async {
        const gap = Rect.fromLTRB(455.5, 0, 495.5, 669);
        final window = GfNativeWindowSnapshot(
          size: const Size(951, 669),
          safeArea: EdgeInsets.only(
            left: leftHUD ? 84 : 0,
            right: leftHUD ? 0 : 84,
            bottom: 34,
          ),
          userInterfaceIdiom: GfUserInterfaceIdiom.phone,
          divisionRects: const [gap],
        );
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _pumpTopic(
          tester,
          size: window.size,
          padding: window.safeArea,
          nativeWindow: window,
        );
        final replies = find.byKey(const Key('topic-replies-pane'));
        final composer = find.byKey(const Key('topic-composer-pane'));
        expect(find.byKey(const Key('topic-content-pane')), findsNothing);
        for (final pane in [replies, composer]) {
          final rect = tester.getRect(pane);
          expect(rect.overlaps(gap), isFalse, reason: '$rect across $gap');
          expect(rect.center.dx > gap.center.dx, leftHUD);
          expect(rect.left, greaterThanOrEqualTo(window.safeArea.left));
          expect(
            rect.right,
            lessThanOrEqualTo(window.size.width - window.safeArea.right),
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('topic scrolls beside the pill and clears it at the last reply', (
    tester,
  ) async {
    await _pumpTopic(
      tester,
      size: const Size(528, 390),
      padding: const EdgeInsets.only(bottom: 20),
    );
    final dock = tester.getRect(find.byType(GfFloatingControls));
    final scroll = find.descendant(
      of: find.byKey(const Key('topic-replies-pane')),
      matching: find.byType(CustomScrollView),
    );
    final controller = tester.widget<CustomScrollView>(scroll).controller!;
    expect(tester.getRect(scroll).bottom, 390);
    expect(dock.bottom, lessThanOrEqualTo(390 - 20));
    final edge = find.byWidgetPredicate(
      (widget) =>
          widget is GfScrollEdgeBlur &&
          widget.edge == GfScrollEdgePosition.bottom,
    );
    expect(edge, findsOneWidget);
    expect(tester.getRect(edge), const Rect.fromLTWH(0, 370, 528, 20));
    expect(
      find.descendant(of: edge, matching: find.byType(BackdropFilter)),
      findsNothing,
    );
    await tester.dragFrom(dock.center, const Offset(0, -75));
    await tester.pumpAndSettle();
    expect(controller.offset, 0, reason: 'The pill intercepts its own touches');
    final gutter = Offset(dock.left / 2, dock.center.dy);
    await tester.dragFrom(gutter, const Offset(0, -75));
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));
    expect(tester.getRect(find.byType(GfFloatingControls)), dock);

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    final lastReply = find.text('这是一条可长按的评论内容');
    expect(lastReply.hitTestable(), findsOneWidget);
    expect(tester.getRect(lastReply).bottom, lessThan(dock.top));
    final footer = tester.getRect(find.byType(GfListFooter));
    expect(dock.top - footer.bottom, inInclusiveRange(0, 16));
    await tester.tap(find.text('1 / 2'));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(GfPostPositionRail)).bottom,
      lessThan(dock.top),
    );
    expect(tester.takeException(), isNull);
  });

  const coverPocket = WindowReservedRegions(
    size: Size(466, 678),
    safeArea: EdgeInsets.only(right: 84, bottom: 34),
    occlusions: [Rect.fromLTWH(382, 0, 84, 208)],
  );
  const innerPocket = WindowReservedRegions(
    size: Size(951, 669),
    safeArea: EdgeInsets.only(right: 84, bottom: 20),
    occlusions: [Rect.fromLTWH(867, 0, 84, 140)],
  );

  testWidgets('guest taps the center of the Duo reply bar to sign in', (
    tester,
  ) async {
    await _pumpTopic(
      tester,
      size: coverPocket.size,
      padding: coverPocket.safeArea,
      reserved: coverPocket,
      guest: true,
    );
    final bar = find.byKey(const Key('topic-composer-pane'));
    await tester.tapAt(tester.getCenter(bar));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    tester.element(find.text('Sign in')).pop();
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
    expect(bar, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (pocket, ime, keepRail) in [
    (coverPocket, 265.0, false),
    (innerPocket, 227.0, true),
  ]) {
    testWidgets('quick reply stays focused above the IME on ${pocket.size}', (
      tester,
    ) async {
      await _pumpTopic(
        tester,
        size: pocket.size,
        padding: pocket.safeArea,
        reserved: pocket,
      );
      final field = find.descendant(
        of: find.byType(GfFloatingComposer),
        matching: find.byType(EditableText),
      );
      await tester.enterText(field, '保留这条回复');
      final editor = tester.widget<EditableText>(field);
      editor.controller.selection = const TextSelection.collapsed(offset: 2);
      await tester.pumpAndSettle();
      final value = editor.controller.value;
      final reader = find.byKey(const Key('topic-replies-pane'));
      tester.view.padding = const FakeViewPadding(right: 84);
      tester.view.viewInsets = FakeViewPadding(bottom: ime);
      await tester.pumpAndSettle();
      expect(
        find.byType(TopicSideActions),
        keepRail ? findsOneWidget : findsNothing,
      );
      expect(field, findsOneWidget);
      expect(editor.focusNode.hasPrimaryFocus, isTrue);
      expect(tester.widget<EditableText>(field).controller.value, value);
      expect(
        tester.getRect(field).bottom,
        lessThanOrEqualTo(pocket.size.height - ime),
      );
      expect(
        tester.getRect(reader).bottom,
        lessThanOrEqualTo(tester.getRect(field).top),
      );

      // Fold/rotate before the native geometry for the new window arrives.
      tester.view.physicalSize = const Size(678, 422);
      tester.view.viewInsets = const FakeViewPadding(bottom: 245);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasPrimaryFocus, isTrue);
      expect(tester.widget<EditableText>(field).controller.value, value);
      expect(tester.getRect(field).bottom, lessThanOrEqualTo(177));
      await tester.enterText(field, '往返通勤\n第一行\n第二行\n第三行\n第四行\n草稿末尾');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.getRect(field).bottom, lessThanOrEqualTo(177));
      final l10n = AppLocalizations.of(tester.element(field));
      await tester.tap(find.byTooltip(l10n.commonHideKeyboard));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(find.byType(GfFloatingControls), findsOneWidget);
      await tester.tap(find.byTooltip(l10n.topicJoinDiscussion));
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        endsWith('草稿末尾'),
      );

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('expanding a quick reply keeps the draft and insertion point', (
    tester,
  ) async {
    await _pumpTopic(
      tester,
      size: coverPocket.size,
      padding: coverPocket.safeArea,
      reserved: coverPocket,
    );
    final field = find.byType(EditableText);
    await tester.enterText(field, '这条回复保留插入位置');
    final editor = tester.widget<EditableText>(field);
    editor.controller.selection = const TextSelection.collapsed(offset: 4);
    final value = editor.controller.value;
    tester.view.padding = const FakeViewPadding(right: 84);
    tester.view.viewInsets = const FakeViewPadding(bottom: 265);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(GfFloatingComposer.leadingOrbKey));
    await tester.pumpAndSettle();
    expect(find.byType(GfPostComposer), findsOneWidget);
    final full = tester.widget<EditableText>(field);
    expect(full.controller.value, value);
    expect(full.focusNode.hasPrimaryFocus, isTrue);
    expect(tester.getRect(field).bottom, lessThanOrEqualTo(413));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Duo cover grows the reply area without covering the reader', (
    tester,
  ) async {
    await _pumpTopic(
      tester,
      size: const Size(466, 678),
      padding: const EdgeInsets.only(right: 84, bottom: 20),
      reserved: const WindowReservedRegions(
        size: Size(466, 678),
        safeArea: EdgeInsets.only(right: 84, bottom: 20),
        occlusions: [Rect.fromLTWH(382, 0, 84, 120)],
      ),
    );
    final input = find.byType(GfFloatingComposer);
    final reader = find.byKey(const Key('topic-replies-pane'));
    final field = find.descendant(
      of: input,
      matching: find.byType(EditableText),
    );
    expect(tester.getRect(reader).bottom, 678);
    await tester.tap(field);
    await tester.pumpAndSettle();
    final oneLine = tester.getRect(reader).bottom;
    expect(oneLine, lessThanOrEqualTo(tester.getRect(input).top));
    await tester.enterText(field, '一行\n两行\n三行');
    await tester.pumpAndSettle();
    expect(tester.getRect(reader).bottom, lessThan(oneLine));
    expect(
      tester.getRect(reader).bottom,
      lessThanOrEqualTo(tester.getRect(input).top),
    );
    tester.widget<EditableText>(field).focusNode.unfocus();
    await tester.pumpAndSettle();
    expect(tester.getRect(reader).bottom, 678);
    expect(tester.widget<EditableText>(field).controller.text, '一行\n两行\n三行');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'TopicPage uses floatingGlass GfAppBar, Liquid Glass TopicSideActions orbs, and baseline GfFloatingComposer on Duo landscape',
    (tester) async {
      await _pumpTopic(
        tester,
        size: const Size(951, 669),
        padding: const EdgeInsets.only(right: 84, bottom: 20),
        reserved: const WindowReservedRegions(
          size: Size(951, 669),
          safeArea: EdgeInsets.only(right: 84, bottom: 20),
          occlusions: [Rect.fromLTWH(867, 0, 84, 120)],
        ),
      );

      // GfAppBar uses progressive floatingGlass style with scroll edge blur.
      final appBar = tester.widget<GfAppBar>(find.byType(GfAppBar));
      expect(appBar.style, GfAppBarStyle.floatingGlass);
      expect(find.byKey(GfAppBar.scrollEdgeKey), findsOneWidget);

      // TopicSideActions uses detached circular GfGlassIconButton orbs + single
      // GfGlassSurface interaction pill (zero Glass-on-Glass nesting).
      expect(find.byType(TopicSideActions), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(TopicSideActions),
          matching: find.byType(GfGlassIconButton),
        ),
        findsNWidgets(2), // back orb (regular) + quick reply orb (tinted)
      );
      expect(find.byType(GfFloatingControls), findsNothing);

      // Lightweight GfFloatingComposer sits in the comments pane baseline-aligned.
      expect(
        find.byKey(const Key('topic-side-floating-composer')),
        findsOneWidget,
      );
      expect(find.byType(GfFloatingComposer), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final (size, padding, ime) in [
    (const Size(874, 402), const EdgeInsets.symmetric(horizontal: 62), 224.0),
    (const Size(678, 422), const EdgeInsets.only(right: 84), 230.0),
  ]) {
    testWidgets('reply editor reserves the full reading width at $size', (
      tester,
    ) async {
      await _pumpTopic(tester, size: size, padding: padding);
      final pane = find.byKey(const Key('topic-replies-pane'));
      final scroll = find.descendant(
        of: pane,
        matching: find.byType(CustomScrollView),
      );
      final reader = tester.widget<CustomScrollView>(scroll).controller!;
      reader.jumpTo(42);
      await tester.pumpAndSettle();
      final offset = reader.offset;
      expect(offset, greaterThan(0));
      tester
          .widget<GfFloatingControls>(find.byType(GfFloatingControls))
          .onOpenReply!();
      await tester.pumpAndSettle();
      final editor = find.byType(GfPostComposer);
      final input = find.descendant(
        of: editor,
        matching: find.byType(EditableText),
      );
      final state = tester.state<EditableTextState>(input);
      expect(
        tester.getRect(pane).bottom,
        lessThanOrEqualTo(tester.getRect(editor).top),
      );
      tester.view.viewInsets = FakeViewPadding(bottom: ime);
      await tester.pumpAndSettle();
      await tester.enterText(input, '@');
      await tester.pumpAndSettle();
      expect(pane, findsNothing, reason: 'No space for a readable row');
      await tester.enterText(input, '@alice ');
      await tester.pumpAndSettle();
      expect(pane, findsNothing);
      expect(input.hitTestable(), findsOneWidget);
      expect(tester.state(input), same(state));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(
        tester.getRect(pane).bottom,
        lessThanOrEqualTo(tester.getRect(editor).top),
      );
      expect(tester.widget<CustomScrollView>(scroll).controller, same(reader));
      expect(reader.offset, closeTo(offset, 1));
      expect(tester.state(input), same(state));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'cover keyboard leaves room for the quoted reply and its target',
    (tester) async {
      // Height below the DEV row on a 466 × 678 cover.
      await _pumpTopic(
        tester,
        size: const Size(466, 634),
        padding: const EdgeInsets.only(right: 84),
      );
      await tester.ensureVisible(find.text('爱丽丝'));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('爱丽丝'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('引用'));
      await tester.pumpAndSettle();
      final composer = find.byType(GfPostComposer);
      final field = find.descendant(
        of: composer,
        matching: find.byType(EditableText),
      );
      final inputState = tester.state(field);
      final label = tester.widget<GfPostComposer>(composer).targetLabel!;
      tester.view.viewInsets = const FakeViewPadding(bottom: 304);
      await tester.pumpAndSettle();
      final target = find.descendant(of: composer, matching: find.text(label));
      final frame = tester.getRect(composer);
      expect(tester.getRect(target).top, greaterThanOrEqualTo(frame.top));
      expect(target.hitTestable(), findsOneWidget);
      expect(tester.getRect(field).top, greaterThanOrEqualTo(frame.top));
      expect(frame.bottom, lessThanOrEqualTo(634 - 304));
      expect(find.text('发送').hitTestable(), findsOneWidget);
      const suggestions = ValueKey<String>('mention-candidates-glass');
      await tester.enterText(field, '@');
      await tester.pumpAndSettle();
      expect(find.byKey(suggestions), findsOneWidget);
      expect(field.hitTestable(), findsOneWidget);
      await tester.enterText(field, '周六的开放时间一样吗？');
      await tester.pumpAndSettle();
      expect(find.byKey(suggestions), findsNothing);
      expect(target.hitTestable(), findsOneWidget);
      expect(tester.state(field), same(inputState));
      expect(tester.takeException(), isNull);
    },
  );

  for (final (size, padding, keyboard) in [
    // Landscape cover below the DEV row, and a phone with a gesture inset.
    (const Size(678, 422), const EdgeInsets.only(right: 84), 193.0),
    (const Size(874, 402), const EdgeInsets.symmetric(horizontal: 62), 224.0),
    (const Size(874, 358), const EdgeInsets.symmetric(horizontal: 62), 224.0),
  ]) {
    testWidgets(
      'short keyboard keeps mention choices and reply editable at $size',
      (tester) async {
        await _pumpTopic(tester, size: Size(size.width, 844), padding: padding);
        await tester.ensureVisible(find.text('爱丽丝'));
        await tester.pumpAndSettle();
        await tester.longPress(find.text('爱丽丝'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('引用'));
        await tester.pumpAndSettle();
        final composer = find.byType(GfPostComposer);
        final field = find.descendant(
          of: composer,
          matching: find.byType(EditableText),
        );
        final editor = tester.state<EditableTextState>(field);
        final label = tester.widget<GfPostComposer>(composer).targetLabel!;
        final target = find.descendant(
          of: composer,
          matching: find.text(label),
        );
        tester.view.physicalSize = size;
        tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
        await tester.pumpAndSettle();
        await tester.enterText(field, '请问 @');
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final list = find.byKey(
          const ValueKey<String>('mention-candidates-glass'),
        );
        final first = find.descendant(of: list, matching: find.text('@alice'));
        final frame = tester.getRect(composer);
        expect(tester.getRect(field).top, greaterThanOrEqualTo(frame.top));
        expect(field.hitTestable(), findsOneWidget);
        expect(target.hitTestable(), findsOneWidget);
        expect(tester.getRect(list).overlaps(frame), isFalse);
        expect(
          tester.getSize(list).height,
          greaterThanOrEqualTo(kMentionRowHeight),
        );
        expect(first.hitTestable(), findsOneWidget);
        expect(find.text('发送').hitTestable(), findsOneWidget);
        expect(frame.bottom, lessThanOrEqualTo(size.height - keyboard));
        await tester.tap(first);
        await tester.pumpAndSettle();
        expect(list, findsNothing);
        expect(tester.state(field), same(editor));
        expect(editor.widget.focusNode.hasFocus, isTrue);
        final draft = editor.widget.controller;
        expect(draft.text, '请问 @alice ');
        expect(
          draft.selection,
          TextSelection.collapsed(offset: draft.text.length),
        );
        expect(target.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Long-pressing a comment opens WeChat-style GfContextMenu and Copy / Quote actions work',
    (tester) async {
      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await _pumpTopic(tester, size: const Size(390, 844));

      // Long-press on the comment tile header opens Liquid Glass GfContextMenu
      // (while long-press directly on Markdown glyphs retains text selection).
      await tester.longPress(find.text('爱丽丝'));
      await tester.pumpAndSettle();
      expect(find.byType(GfContextMenu<String>), findsOneWidget);
      expect(find.text('回复'), findsWidgets);
      expect(find.text('引用'), findsOneWidget);
      expect(find.text('分享'), findsOneWidget);

      // Tap Quote -> opens composer with Markdown blockquote prefilled.
      await tester.tap(find.text('引用'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('topic-reply-composer')), findsOneWidget);
      final composer = tester.widget<GfPostComposer>(
        find.byType(GfPostComposer),
      );
      expect(composer.controller.text, contains('> 这是一条可长按的评论内容'));

      // Close composer, long-press again, tap Copy -> copies post text.
      await tester.tap(find.byKey(const Key('reply-collapse')));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('爱丽丝'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('复制'));
      await tester.pumpAndSettle();
      expect(copiedText, '这是一条可长按的评论内容');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'MentionCandidatesPanel uses GfGlassSurface.regular and honors Tier C clarity off fallback',
    (tester) async {
      final session = MentionSessionController(
        searchUsers: (_) async => const <MentionUser>[],
      );
      addTearDown(session.dispose);
      session.updateContext(
        local: const <MentionUser>[
          MentionUser(
            id: 2,
            username: 'alice',
            nickname: '爱丽丝',
            avatarUrl: '',
            tag: MentionTag.topicAuthor,
          ),
        ],
        currentUserId: 1,
      );
      session.handleValue('@a');

      const messages = MentionPanelMessages(
        listboxLabel: 'Mention',
        loading: 'Loading',
        noResults: 'None',
        searchFailed: 'Failed',
        keepTyping: 'Keep typing',
        tagReplyTarget: 'Reply',
        tagTopicAuthor: 'Author',
        tagParticipant: 'Participant',
        agentLabel: 'Bot',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: FoldableLayoutScope(
            metrics: FoldableLayoutMetrics.resolve(
              size: const Size(390, 844),
              userClarity: GfGlassClarity.off,
            ),
            child: GfGlassGroup(
              clarity: GfGlassClarity.off,
              tier: GfOpticalTier.tierC,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: MentionCandidatesPanel(
                    session: session,
                    messages: messages,
                    onSelect: (_, _) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('mention-candidates-glass')),
        findsOneWidget,
      );
      expect(find.byType(GfGlassSurface), findsOneWidget);
      // With clarity == off (Reduce Transparency), zero BackdropFilter is built.
      expect(find.byType(BackdropFilter), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
