import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/src/navigation/reading_window.dart';
import 'package:forum_app/src/realtime/realtime_updates.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import 'chat_visible_read_test.dart' show pumpChat;
import 'pages_behavior_test.dart' show makeChatMessage;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  final posture = ValueVariant<String>({'flat', 'folded'});
  testWidgets(
    'iPhone Duo landscape renders 3-zone GfSplitPreset.chat split avoiding hinge',
    (WidgetTester tester) async {
      const Size duoLandscape = Size(951, 669);
      final folded = posture.currentValue == 'folded';
      const hinge = Rect.fromLTRB(455.5, 0, 495.5, 669);
      final FoldableLayoutMetrics metrics = FoldableLayoutMetrics.resolve(
        size: duoLandscape,
        nativeWindow: GfNativeWindowSnapshot(
          size: duoLandscape,
          safeArea: const EdgeInsets.only(right: 84, bottom: 20),
          divisionRects: folded ? const [hinge] : const [],
        ),
      );
      await pumpChat(
        tester,
        surfaceSize: duoLandscape,
        targetUserId: 2,
        messages: List.generate(12, (i) => makeChatMessage(i + 1)),
        pageWrapper: (Widget page) => FoldableLayoutScope(
          metrics: metrics,
          child: ReadingWindowScope(
            hasRail: true,
            edgeNavigation: true,
            navigationWidth: duoLandscape.width,
            child: page,
          ),
        ),
      );

      expect(find.byType(GfAdaptiveSplitView), findsOneWidget);
      expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsOneWidget);
      expect(find.byKey(GfAdaptiveSplitView.detailPaneKey), findsOneWidget);

      final Rect masterRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.masterPaneKey),
      );
      final detailRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.detailPaneKey),
      );
      if (folded) {
        expect(masterRect.right, hinge.left);
        expect(detailRect.left, hinge.right);
      } else {
        expect(masterRect.width, closeTo(duoLandscape.width * 0.355, 12));
        expect(masterRect.right, lessThan(duoLandscape.width / 2 - 12));
        expect(detailRect.left, masterRect.right);
      }

      // WeChat 8.0.81 Duo master chrome: circular glass new-message orb + glass search pill.
      expect(
        find.byKey(const ValueKey<String>('messages-header-new-orb')),
        findsOneWidget,
      );
      expect(find.byType(GfGlassSearchPill), findsOneWidget);
      expect(find.byType(GfConversationRow), findsNWidgets(2));

      // Active conversation header uses floatingGlass style with soft scroll-edge blur.
      final GfAppBar appBar = tester.widget<GfAppBar>(find.byType(GfAppBar));
      expect(appBar.style, GfAppBarStyle.floatingGlass);
      expect(find.byType(GfScrollEdgeBlur), findsWidgets);
      expect(tester.takeException(), isNull);
    },
    variant: posture,
  );

  testWidgets(
    '5-posture matrix switches cleanly between single-pane and Duo/Tablet split',
    (WidgetTester tester) async {
      await pumpChat(
        tester,
        surfaceSize: const Size(390, 844),
        targetUserId: 2,
        messages: [makeChatMessage(1)],
      );

      // CompactSlab (390×844): single pane.
      expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsNothing);
      expect(find.byType(GfConversationRow), findsNothing);

      // DuoCover (466×678): single pane.
      await tester.binding.setSurfaceSize(const Size(466, 678));
      await tester.pumpAndSettle();
      expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsNothing);

      // DuoInnerPortrait (669×951): single pane.
      await tester.binding.setSurfaceSize(const Size(669, 951));
      await tester.pumpAndSettle();
      expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsNothing);

      // DuoInnerLandscape (951×669): split view active.
      await tester.binding.setSurfaceSize(const Size(951, 669));
      await tester.pumpAndSettle();
      expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsOneWidget);
      expect(find.byType(GfConversationRow), findsNWidgets(2));

      // LargeTablet (1100×800): split view active.
      await tester.binding.setSurfaceSize(const Size(1100, 800));
      await tester.pumpAndSettle();
      expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsOneWidget);
      expect(find.byType(GfConversationRow), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'landscape keyboard crunch preserves split columns, compacts composer, and keeps draft/scroll intact',
    (WidgetTester tester) async {
      const Size duoLandscape = Size(951, 669);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = duoLandscape;
      addTearDown(tester.view.reset);

      await pumpChat(
        tester,
        surfaceSize: duoLandscape,
        targetUserId: 2,
        messages: List.generate(40, (i) => makeChatMessage(i + 1)),
      );

      final Finder composerField = find.descendant(
        of: find.byType(GfChatInput),
        matching: find.byType(TextField),
      );
      await tester.enterText(composerField, 'Keep draft during keyboard crunch');
      await tester.pumpAndSettle();
      final TextEditingController controller = tester
          .widget<TextField>(composerField)
          .controller!;
      final ScrollController scroll = tester
          .widget<ListView>(find.byType(ListView).last)
          .controller!;
      expect(tester.widget<TextField>(composerField).maxLines, 4);

      final editable = find.descendant(
        of: composerField,
        matching: find.byType(EditableText),
      );
      final activeInput = tester.state<EditableTextState>(editable);
      const caret = TextSelection.collapsed(offset: 7);
      controller.selection = caret;
      await tester.pump();
      void expectActiveInput() {
        expect(tester.state<EditableTextState>(editable), same(activeInput));
        expect(activeInput.widget.focusNode.hasFocus, isTrue);
        expect(controller.selection, caret);
        expect(tester.testTextInput.hasAnyClients, isTrue);
      }

      expectActiveInput();
      // Open landscape keyboard (260pt height).
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.pumpAndSettle();

      expectActiveInput();
      // Split columns never collapse under keyboard crunch.
      expect(find.byKey(GfAdaptiveSplitView.masterPaneKey), findsOneWidget);
      expect(find.byKey(GfAdaptiveSplitView.detailPaneKey), findsOneWidget);
      // Composer compacts to 2 lines to protect reading viewport.
      expect(tester.widget<TextField>(composerField).maxLines, 2);
      // Viewport remains generous (>= 240pt net visible thread).
      final Rect threadRect = tester.getRect(find.byType(ListView).last);
      expect(threadRect.height, greaterThanOrEqualTo(240.0));
      // Controller identity and draft text preserved.
      expect(
        tester.widget<TextField>(composerField).controller,
        same(controller),
      );
      expect(controller.text, 'Keep draft during keyboard crunch');
      expect(
        tester.widget<ListView>(find.byType(ListView).last).controller,
        same(scroll),
      );

      // Close keyboard and verify smooth recovery.
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expectActiveInput();
      expect(tester.widget<TextField>(composerField).maxLines, 4);
      expect(controller.text, 'Keep draft during keyboard crunch');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'long-press bubble opens GfContextMenu, unread pill uses GfFloatingStatusPill, multi-select uses glass bar',
    (WidgetTester tester) async {
      final app = await pumpChat(
        tester,
        surfaceSize: const Size(951, 669),
        targetUserId: 2,
        messages: List.generate(30, (i) => makeChatMessage(i + 1)),
      );

      // Long-press message bubble -> Liquid Glass GfContextMenu.
      await tester.longPress(find.text('消息 30'));
      await tester.pumpAndSettle();
      expect(find.byType(GfContextMenu<String>), findsOneWidget);
      expect(find.text('Reply'), findsOneWidget);
      expect(find.text('Copy entire message'), findsOneWidget);
      expect(find.text('Forward'), findsOneWidget);
      expect(find.text('Select messages'), findsOneWidget);
      expect(find.text('Report message'), findsOneWidget);

      // Enter multi-select mode -> glass bottom action bar.
      await tester.tap(find.text('Select messages'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chat-selection-glass-bar')),
        findsOneWidget,
      );
      expect(find.byType(GfGlassPillButton), findsOneWidget);

      // Exit multi-select via cancel orb.
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('chat-selection-glass-bar')),
        findsNothing,
      );

      // Scroll up and simulate incoming unread message -> GfFloatingStatusPill.
      await tester.drag(find.byType(ListView).last, const Offset(0, 600));
      await tester.pumpAndSettle();
      app.container.read(realtimeHealthyProvider.notifier).setHealthy(true);
      app.repo.messages.add(makeChatMessage(31));
      app.container.read(realtimeInvalidationsProvider.notifier).chat(1);
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();

      final Finder unreadPill = find.byKey(const Key('chat-new-messages'));
      expect(unreadPill, findsOneWidget);
      expect(
        tester.widget<Widget>(unreadPill),
        isA<GfFloatingStatusPill>(),
      );
      await tester.tap(unreadPill);
      await tester.pumpAndSettle();
      expect(unreadPill, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final Brightness brightness in Brightness.values) {
    testWidgets('Duo chat split renders cleanly in $brightness and Tier C', (
      WidgetTester tester,
    ) async {
      await pumpChat(
        tester,
        surfaceSize: const Size(951, 669),
        brightness: brightness,
        targetUserId: 2,
        messages: [makeChatMessage(1), makeChatMessage(2).copyWith(isSelf: true)],
        pageWrapper: (Widget page) => MediaQuery(
          data: const MediaQueryData(
            size: Size(951, 669),
            highContrast: true,
          ),
          child: page,
        ),
      );
      expect(find.byType(GfAdaptiveSplitView), findsOneWidget);
      expect(find.byType(GfChatInput), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
