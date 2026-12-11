import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/components/business/gf_chat_input.dart';
import 'package:ui_kit/src/components/business/gf_floating_composer.dart';
import 'package:ui_kit/src/components/gf_glass_search_pill.dart';
import 'package:ui_kit/src/components/gf_symbol.dart';
import 'package:ui_kit/src/components/surfaces/gf_floating_status_pill.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_group.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_surface.dart';
import 'package:ui_kit/src/layout/foldable_layout_metrics.dart';

import '../helpers.dart';

void main() {
  group('GfFloatingStatusPill', () {
    testWidgets('supports collapsible chevron, count badge, haptics, and dismiss', (
      tester,
    ) async {
      final List<String> haptics = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (
            MethodCall call,
          ) async {
            if (call.method == 'HapticFeedback.vibrate') {
              haptics.add('${call.arguments}');
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      bool collapsed = false;
      bool dismissed = false;

      await forEachBrightness(tester, (tester, brightness) async {
        collapsed = false;
        dismissed = false;
        await tester.pumpWidget(
          gfApp(
            StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return GfFloatingStatusPill(
                  label: '折叠置顶',
                  symbol: 'pin',
                  count: 3,
                  collapsible: true,
                  collapsed: collapsed,
                  onPressed: () => setState(() => collapsed = !collapsed),
                  onDismiss: () => dismissed = true,
                );
              },
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('折叠置顶'), findsOneWidget);
        expect(find.text('3'), findsOneWidget);
        expect(
          tester.getSize(find.byType(GfFloatingStatusPill)).height,
          greaterThanOrEqualTo(44),
        );
        expect(
          find.byWidgetPredicate(
            (Widget w) => w is GfSymbol && w.name == 'chevron-up',
          ),
          findsOneWidget,
        );

        await tester.tap(find.text('折叠置顶'));
        await tester.pumpAndSettle();
        expect(collapsed, isTrue);
        expect(haptics, contains('HapticFeedbackType.selectionClick'));
        expect(
          find.byWidgetPredicate(
            (Widget w) => w is GfSymbol && w.name == 'chevron-down',
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(GfFloatingStatusPill.dismissKey));
        await tester.pumpAndSettle();
        expect(dismissed, isTrue);
      });
    });

    testWidgets('drops BackdropFilter in Tier C / clarity off', (tester) async {
      await tester.pumpWidget(
        gfApp(
          const GfFloatingStatusPill(
            label: '离线缓存',
            clarity: GfGlassClarity.off,
            tier: GfOpticalTier.tierC,
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('GfGlassSearchPill', () {
    testWidgets('morphs from compact orb/pill to expanded input capsule with badge and clear', (
      tester,
    ) async {
      bool expanded = false;
      String latestQuery = '';
      bool cleared = false;
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await forEachBrightness(tester, (tester, brightness) async {
        expanded = false;
        latestQuery = '';
        cleared = false;
        controller.clear();

        await tester.pumpWidget(
          gfApp(
            SizedBox(
              width: 340,
              child: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  return GfGlassSearchPill(
                    hintText: '搜索帖子、课程或维基',
                    expanded: expanded,
                    compactOrb: true,
                    controller: controller,
                    scopeBadge: '全部',
                    onExpand: () => setState(() => expanded = true),
                    onChanged: (String v) => latestQuery = v,
                    onClear: () => cleared = true,
                  );
                },
              ),
            ),
            brightness: brightness,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(TextField), findsNothing);
        expect(
          tester.getSize(find.byKey(GfGlassSearchPill.surfaceKey)),
          const Size(44, 44),
        );

        await tester.tap(find.byKey(GfGlassSearchPill.surfaceKey));
        await tester.pumpAndSettle();
        expect(expanded, isTrue);
        expect(find.byType(TextField), findsOneWidget);
        expect(find.byKey(GfGlassSearchPill.badgeKey), findsOneWidget);
        expect(find.text('全部'), findsOneWidget);

        await tester.enterText(find.byType(TextField), '高数');
        await tester.pumpAndSettle();
        expect(latestQuery, '高数');
        expect(find.byKey(GfGlassSearchPill.clearButtonKey), findsOneWidget);

        await tester.tap(find.byKey(GfGlassSearchPill.clearButtonKey));
        await tester.pumpAndSettle();
        expect(controller.text, isEmpty);
        expect(cleared, isTrue);
      });
    });

    testWidgets('honors Tier C and Reduce Motion without BackdropFilter', (
      tester,
    ) async {
      await tester.pumpWidget(
        gfApp(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: GfGlassSearchPill(
              hintText: '搜索',
              expanded: true,
              clarity: GfGlassClarity.off,
              tier: GfOpticalTier.tierC,
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });

  group('GfFloatingComposer & GfChatInput Liquid Glass', () {
    testWidgets(
      'GfFloatingComposer renders detached orbs + full-pill glass and compacts in keyboard crunch',
      (tester) async {
        final List<String> sent = <String>[];
        int attachTaps = 0;
        final controller = TextEditingController();
        addTearDown(controller.dispose);

        await forEachBrightness(tester, (tester, brightness) async {
          sent.clear();
          attachTaps = 0;
          controller.clear();

          await tester.pumpWidget(
            gfApp(
              MediaQuery(
                data: const MediaQueryData(
                  size: Size(951, 669),
                  viewInsets: EdgeInsets.zero,
                ),
                child: GfGlassGroup(
                  child: SizedBox(
                    width: 480,
                    child: GfFloatingComposer(
                      controller: controller,
                      hintText: '回复楼主...',
                      onLeadingAction: () => attachTaps++,
                      onSend: sent.add,
                    ),
                  ),
                ),
              ),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(GfFloatingComposer.leadingOrbKey), findsOneWidget);
          expect(find.byKey(GfFloatingComposer.pillKey), findsOneWidget);
          expect(find.byKey(GfFloatingComposer.trailingOrbKey), findsOneWidget);
          expect(
            tester.widget<TextField>(find.byType(TextField)).maxLines,
            4,
          );

          await tester.tap(find.byTooltip('Attach'));
          await tester.pumpAndSettle();
          expect(attachTaps, 1);

          await tester.enterText(find.byType(TextField), '同济你好');
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Send'));
          await tester.pumpAndSettle();
          expect(sent, <String>['同济你好']);
          expect(controller.text, isEmpty);
        });

        // Keyboard crunch on DuoInnerLandscape (viewInsets.bottom > 120) compacts maxLines to 2.
        await tester.pumpWidget(
          gfApp(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(951, 669),
                viewInsets: EdgeInsets.only(bottom: 280),
              ),
              child: SizedBox(
                width: 480,
                child: GfFloatingComposer(
                  hintText: '回复...',
                  onSend: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).maxLines,
          2,
        );
      },
    );

    testWidgets(
      'GfChatInput composes with Liquid Glass surfaces and degrades cleanly on Tier C',
      (tester) async {
        await tester.pumpWidget(
          gfApp(
            MediaQuery(
              data: const MediaQueryData(
                size: Size(951, 669),
                viewInsets: EdgeInsets.only(bottom: 260),
              ),
              child: SizedBox(
                width: 480,
                child: GfChatInput(
                  onAttach: () {},
                  attachLabel: 'Attach',
                  onSend: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(GfGlassSurface), findsNWidgets(3));
        expect(tester.widget<TextField>(find.byType(TextField)).maxLines, 2);

        // Tier C / clarity off skips BackdropFilter entirely.
        await tester.pumpWidget(
          gfApp(
            SizedBox(
              width: 360,
              child: GfChatInput(
                onAttach: () {},
                attachLabel: 'Attach',
                clarity: GfGlassClarity.off,
                tier: GfOpticalTier.tierC,
                onSend: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(BackdropFilter), findsNothing);
      },
    );
  });
}
