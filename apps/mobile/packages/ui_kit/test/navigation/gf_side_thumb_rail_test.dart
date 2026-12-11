import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/components/gf_bottom_navigation.dart';
import 'package:ui_kit/src/components/gf_glass_icon_button.dart';
import 'package:ui_kit/src/components/gf_side_thumb_rail.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_group.dart';
import 'package:ui_kit/src/components/surfaces/gf_glass_lens.dart';
import 'package:ui_kit/src/layout/foldable_layout_metrics.dart';

import '../helpers.dart';

const List<GfBottomNavigationItem> _items = <GfBottomNavigationItem>[
  GfBottomNavigationItem(
    label: '首页',
    symbol: 'house',
    selectedSymbol: 'house-filled',
  ),
  GfBottomNavigationItem(
    label: '校园',
    symbol: 'graduation-cap',
    selectedSymbol: 'graduation-cap-filled',
  ),
  GfBottomNavigationItem(
    label: '通知',
    symbol: 'bell',
    selectedSymbol: 'bell-filled',
    badge: true,
    badgeCount: 12,
    badgeSemanticLabel: '未读',
  ),
  GfBottomNavigationItem(
    label: '私信',
    symbol: 'message-circle',
    selectedSymbol: 'message-circle-filled',
  ),
];

void main() {
  testWidgets(
    'vertical drag-scrub moves vertical lens, triggers haptics, and supports top/compose orbs',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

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

      int currentIndex = 0;
      int topActionTaps = 0;
      int composeTaps = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.light(),
          home: Scaffold(
            body: GfGlassGroup(
              child: StatefulBuilder(
                builder: (BuildContext context, StateSetter setState) {
                  return GfSideThumbRail(
                    items: _items,
                    currentIndex: currentIndex,
                    onSelected: (int index) =>
                        setState(() => currentIndex = index),
                    onTopAction: () => topActionTaps++,
                    topActionTooltip: 'More',
                    composeAction: GfGlassIconButton.tinted(
                      symbol: 'plus',
                      tooltip: 'Compose',
                      onPressed: () => composeTaps++,
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(GfSideThumbRail.capsuleKey), findsOneWidget);
      expect(find.byKey(GfSideThumbRail.topActionKey), findsOneWidget);
      expect(find.byKey(GfSideThumbRail.composeActionKey), findsOneWidget);
      expect(find.byType(GfGlassLens), findsOneWidget);
      expect(find.text('12'), findsOneWidget);

      // Zero Glass-on-Glass inside the vertical rail capsule.
      expect(
        find.descendant(
          of: find.byKey(GfSideThumbRail.capsuleKey),
          matching: find.byType(BackdropFilter),
        ),
        findsOneWidget,
      );

      final double startLensTop = tester
          .getRect(find.byKey(GfSideThumbRail.lensKey))
          .top;

      // Vertical drag scrub from item 0 down to item 3.
      final Offset start = tester.getCenter(
        find.byKey(GfSideThumbRail.itemKey(0)),
      );
      final Offset end = tester.getCenter(
        find.byKey(GfSideThumbRail.itemKey(3)),
      );
      final TestGesture gesture = await tester.startGesture(start);
      await tester.pump();
      await gesture.moveTo(Offset.lerp(start, end, 0.5)!);
      await tester.pump();
      await gesture.moveTo(end);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(currentIndex, 3);
      expect(
        tester.getRect(find.byKey(GfSideThumbRail.lensKey)).top,
        greaterThan(startLensTop),
      );
      expect(haptics, contains('HapticFeedbackType.selectionClick'));

      await tester.tap(find.byTooltip('More'));
      await tester.tap(find.byTooltip('Compose'));
      await tester.pumpAndSettle();
      expect(topActionTaps, 1);
      expect(composeTaps, 1);
    },
  );

  testWidgets('mirrors trailing vs leading edge and respects top-right HUD occlusions', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(951, 669);
    addTearDown(tester.view.reset);

    final trailingMetrics = FoldableLayoutMetrics.resolve(
      size: const Size(951, 669),
      nativeWindow: const GfNativeWindowSnapshot(
        size: Size(951, 669),
        safeArea: EdgeInsets.only(right: 84),
        occlusionRects: <Rect>[Rect.fromLTWH(867, 0, 84, 140)],
        verticalBarEdge: GfVerticalBarEdge.trailing,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FoldableLayoutScope(
            metrics: trailingMetrics,
            child: GfSideThumbRail(
              items: _items,
              currentIndex: 0,
              onSelected: (_) {},
              onTopAction: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Rect trailingCapsule = tester.getRect(
      find.byKey(GfSideThumbRail.capsuleKey),
    );
    final Rect topAction = tester.getRect(
      find.byKey(GfSideThumbRail.topActionKey),
    );
    // Anchored at right edge with 12dp buffer.
    expect(trailingCapsule.right, closeTo(951 - 12, 0.5));
    expect(trailingCapsule.width, GfSideThumbRail.capsuleWidth);
    // Top action sits strictly below the 140pt radial HUD occlusion.
    expect(topAction.top, greaterThanOrEqualTo(148));

    // Mirror to leading edge via user override / native verticalBarEdge.
    final leadingMetrics = FoldableLayoutMetrics.resolve(
      size: const Size(951, 669),
      userRailEdgeOverride: GfVerticalBarEdge.leading,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FoldableLayoutScope(
            metrics: leadingMetrics,
            child: GfSideThumbRail(
              items: _items,
              currentIndex: 0,
              onSelected: (_) {},
              onTopAction: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Rect leadingCapsule = tester.getRect(
      find.byKey(GfSideThumbRail.capsuleKey),
    );
    expect(leadingCapsule.left, closeTo(12, 0.5));
  });

  testWidgets('dims smoothly and ignores taps during Duo landscape keyboard crunch', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(951, 669);
    addTearDown(tester.view.reset);

    int tappedIndex = -1;
    Widget buildWithInsets(double bottomInset) {
      return MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(951, 669),
            viewInsets: EdgeInsets.only(bottom: bottomInset),
          ),
          child: Scaffold(
            resizeToAvoidBottomInset: false,
            body: GfSideThumbRail(
              items: _items,
              currentIndex: 0,
              onSelected: (int idx) => tappedIndex = idx,
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildWithInsets(0));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedOpacity>(find.byKey(GfSideThumbRail.dimmerKey)).opacity,
      1.0,
    );

    await tester.pumpWidget(buildWithInsets(260));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedOpacity>(find.byKey(GfSideThumbRail.dimmerKey)).opacity,
      GfSideThumbRail.keyboardCrunchOpacity,
    );
    // Rail stays mounted beneath keyboard, but taps do not fire while dimmed.
    expect(find.byKey(GfSideThumbRail.capsuleKey), findsOneWidget);
    await tester.tap(
      find.byKey(GfSideThumbRail.itemKey(2)),
      warnIfMissed: false,
    );
    expect(tappedIndex, -1);
  });

  testWidgets('honors Light/Dark, Tier C / clarity off, and Reduce Motion', (
    tester,
  ) async {
    await forEachBrightness(tester, (tester, brightness) async {
      int selected = 0;
      await tester.pumpWidget(
        gfApp(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(951, 669),
              disableAnimations: true,
            ),
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return GfSideThumbRail(
                  items: _items,
                  currentIndex: selected,
                  clarity: GfGlassClarity.off,
                  tier: GfOpticalTier.tierC,
                  onSelected: (int idx) => setState(() => selected = idx),
                );
              },
            ),
          ),
          brightness: brightness,
        ),
      );
      await tester.pump();
      expect(find.byType(BackdropFilter), findsNothing);
      await tester.tap(find.byKey(GfSideThumbRail.itemKey(2)));
      await tester.pump();
      expect(selected, 2);
      expect(tester.takeException(), isNull);
    });
  });
}
