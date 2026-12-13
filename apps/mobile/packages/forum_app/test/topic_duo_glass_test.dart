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

Map<String, dynamic> _topicWithReplyJson() {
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
  (props['permissions'] as Map<String, dynamic>)['canPost'] = true;
  return json;
}

Future<void> _pumpTopic(
  WidgetTester tester, {
  required Size size,
  WindowReservedRegions? reserved,
  EdgeInsets padding = EdgeInsets.zero,
  EdgeInsets viewInsets = EdgeInsets.zero,
  GfGlassClarity clarity = GfGlassClarity.balanced,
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
      GoRoute(path: '/login', builder: (_, _) => const Scaffold()),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(client),
        pageRepositoryProvider.overrideWithValue(
          _TopicTestPages(client, _topicWithReplyJson()),
        ),
        currentUserProvider.overrideWith(
          (_) async => const CurrentUser(id: 99, username: 'me'),
        ),
        tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
        offlineTopicCacheProvider.overrideWithValue(NoopOfflineCache()),
        writingStoreProvider.overrideWithValue(WritingStore()),
        glassClarityProvider.overrideWith(() => _FixedClarityNotifier(clarity)),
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

  testWidgets('Duo topic reading viewport ends above floating actions', (
    tester,
  ) async {
    await _pumpTopic(
      tester,
      size: const Size(528, 590),
      padding: const EdgeInsets.only(bottom: 20),
    );
    final dock = tester.getRect(find.byType(GfFloatingControls));
    final reader = tester.getRect(find.byKey(const Key('topic-replies-pane')));
    expect(reader.bottom, lessThanOrEqualTo(dock.top));
    expect(dock.top - reader.bottom, lessThanOrEqualTo(16));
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
    final initialBottom = tester.getRect(reader).bottom;
    expect(initialBottom, lessThanOrEqualTo(tester.getRect(input).top));
    await tester.enterText(
      find.descendant(of: input, matching: find.byType(EditableText)),
      '一行\n两行\n三行',
    );
    await tester.pumpAndSettle();
    expect(tester.getRect(reader).bottom, lessThan(initialBottom));
    expect(
      tester.getRect(reader).bottom,
      lessThanOrEqualTo(tester.getRect(input).top),
    );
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
