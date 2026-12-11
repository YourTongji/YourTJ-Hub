import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/src/components/atoms/gf_badged_glyph.dart';
import 'package:ui_kit/src/components/gf_bottom_navigation.dart';
import 'package:ui_kit/src/components/gf_floating_tab_dock.dart';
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
    badgeCount: 7,
    badgeSemanticLabel: '未读',
  ),
  GfBottomNavigationItem(
    label: '私信',
    symbol: 'message-circle',
    selectedSymbol: 'message-circle-filled',
    badge: true,
    badgeSemanticLabel: '有新消息',
  ),
];

void main() {
  testWidgets('tapping and horizontal drag-scrubbing moves lens and fires haptics', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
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
    int trailingTaps = 0;

    await tester.pumpWidget(
      gfApp(
        GfGlassGroup(
          child: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return GfFloatingTabDock(
                items: _items,
                currentIndex: currentIndex,
                onSelected: (int index) => setState(() => currentIndex = index),
                onTrailingAction: () => trailingTaps++,
                trailingTooltip: 'Search',
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(GfFloatingTabDock.capsuleKey), findsOneWidget);
    expect(find.byType(GfGlassLens), findsOneWidget);
    expect(find.byType(GfBadgedGlyph), findsNWidgets(4));
    expect(find.text('7'), findsOneWidget);

    // Zero Glass-on-Glass: only 1 BackdropFilter for the dock capsule + 1 for trailing orb.
    expect(
      find.descendant(
        of: find.byKey(GfFloatingTabDock.capsuleKey),
        matching: find.byType(BackdropFilter),
      ),
      findsOneWidget,
    );

    final double initialLensLeft = tester
        .getRect(find.byKey(GfFloatingTabDock.lensKey))
        .left;

    // Tap third tab.
    await tester.tap(find.byKey(GfFloatingTabDock.itemKey(2)));
    await tester.pumpAndSettle();
    expect(currentIndex, 2);
    expect(
      tester.getRect(find.byKey(GfFloatingTabDock.lensKey)).left,
      greaterThan(initialLensLeft),
    );
    expect(haptics, contains('HapticFeedbackType.selectionClick'));

    // Horizontal drag scrub from item 2 to item 0.
    haptics.clear();
    final Offset start = tester.getCenter(
      find.byKey(GfFloatingTabDock.itemKey(2)),
    );
    final Offset end = tester.getCenter(
      find.byKey(GfFloatingTabDock.itemKey(0)),
    );
    final TestGesture gesture = await tester.startGesture(start);
    await tester.pump();
    await gesture.moveTo(Offset.lerp(start, end, 0.5)!);
    await tester.pump();
    await gesture.moveTo(end);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(currentIndex, 0);
    expect(haptics, contains('HapticFeedbackType.selectionClick'));

    // Detached trailing circular orb.
    expect(
      tester.getSize(find.byKey(GfFloatingTabDock.trailingOrbKey)).shortestSide,
      greaterThanOrEqualTo(44),
    );
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    expect(trailingTaps, 1);
  });

  testWidgets('adapts capsule height for DuoCover (52dp) vs CompactSlab (56dp)', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    tester.view.physicalSize = const Size(466, 678);
    await tester.pumpWidget(
      gfApp(
        GfFloatingTabDock(items: _items, currentIndex: 0, onSelected: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(GfFloatingTabDock.capsuleKey)).height,
      GfFloatingTabDock.compactHeight,
    );

    tester.view.physicalSize = const Size(669, 951);
    await tester.pumpWidget(
      gfApp(
        GfFloatingTabDock(items: _items, currentIndex: 0, onSelected: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(GfFloatingTabDock.capsuleKey)).height,
      GfFloatingTabDock.standardHeight,
    );
  });

  testWidgets('honors Light/Dark modes, Tier C / clarity off, and Reduce Motion', (
    tester,
  ) async {
    await forEachBrightness(tester, (tester, brightness) async {
      int selected = 0;
      await tester.pumpWidget(
        gfApp(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              disableAnimations: true,
            ),
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return GfFloatingTabDock(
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

      final double beforeLeft = tester
          .getRect(find.byKey(GfFloatingTabDock.lensKey))
          .left;
      await tester.tap(find.byKey(GfFloatingTabDock.itemKey(3)));
      // Reduce Motion snaps immediately on the very next frame without spring wait.
      await tester.pump();
      expect(selected, 3);
      expect(
        tester.getRect(find.byKey(GfFloatingTabDock.lensKey)).left,
        greaterThan(beforeLeft),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
