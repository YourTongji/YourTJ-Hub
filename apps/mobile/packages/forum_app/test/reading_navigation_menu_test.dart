import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/src/navigation/reading_window.dart';
import 'package:forum_app/src/navigation/window_reserved_regions.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/folded_duo.dart';

Finder _destination(int index) =>
    find.byKey(ValueKey('rail-destination-$index'));
Finder _row(int index) => find.byKey(ValueKey('gf-dock-menu-row-$index'));

void main() {
  testWidgets(
    'a 224pt pocket clears the HUD exactly once, including while held',
    (tester) async {
      const size = duoCoverSize;
      const safe = EdgeInsets.only(right: 84, bottom: 34);
      const hud = [Rect.fromLTWH(382, 0, 84, 420)];
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
        right: 84,
        bottom: 34,
      );
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(
            Brightness.light,
          ).copyWith(platform: TargetPlatform.iOS),
          home: FoldableLayoutScope(
            metrics: FoldableLayoutMetrics.resolve(
              size: size,
              safeArea: safe,
              nativeWindow: const GfNativeWindowSnapshot(
                size: size,
                safeArea: safe,
                occlusionRects: hud,
              ),
            ),
            child: ReadingWindow(
              reservedRegions: const WindowReservedRegions(
                size: size,
                safeArea: safe,
                occlusions: hud,
              ),
              enableDuoAdaptiveShell: true,
              rail: ReadingNavigationRail(
                items: _items([]),
                currentIndex: 0,
                onSelected: (_) {},
                useGlassThumbRail: true,
              ),
              bottomNavigation: const SizedBox.shrink(),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final capsule = tester.getRect(find.byKey(GfSideThumbRail.capsuleKey));
      expect(capsule.center.dx, closeTo(424, 4));
      expect(capsule.bottom, 636);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(GfSideThumbRail.itemKey(0))),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      for (final name in ['gf-dock-magnifier', 'gf-dock-menu-preview']) {
        final rect = tester.getRect(find.byKey(ValueKey(name)));
        expect(rect.top, greaterThanOrEqualTo(420));
        expect(rect.right, lessThanOrEqualTo(size.width));
        expect(rect.bottom, lessThanOrEqualTo(644));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('folded portrait keeps the dock clear at larger text sizes', (
    tester,
  ) async {
    const size = duoInnerPortraitSize;
    const fold = duoPortraitDivision;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final items = _items([]);
    final selected = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        home: FoldableLayoutScope(
          metrics: FoldableLayoutMetrics.resolve(
            size: size,
            textScale: 1.6,
            nativeWindow: const GfNativeWindowSnapshot(
              size: size,
              safeArea: EdgeInsets.zero,
              divisionRects: [fold],
            ),
          ),
          child: ReadingWindow(
            enableDuoAdaptiveShell: true,
            rail: ReadingNavigationRail(
              currentIndex: 0,
              items: items,
              onSelected: selected.add,
            ),
            duoPortraitBottomNavigation: GfFloatingTabDock(
              items: items,
              currentIndex: 0,
              showLabels: false,
              onSelected: selected.add,
            ),
            bottomNavigation: const SizedBox.shrink(),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GfFloatingTabDock), findsOneWidget);
    for (var i = 0; i < items.length; i++) {
      final target = find.byKey(GfFloatingTabDock.itemKey(i));
      expect(tester.getRect(target).top, greaterThan(fold.bottom));
      expect(target.hitTestable(), findsOneWidget);
    }
    await tester.tap(find.byKey(GfFloatingTabDock.itemKey(3)));
    await tester.pumpAndSettle();
    expect(selected, [3]);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'short landscape rail keeps every destination visible at $scale',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(874, 402);
        tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
          left: 62,
          right: 62,
          bottom: 20,
        );
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final items = _items([]);
        final selected = <int>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(Brightness.light),
            home: Builder(
              builder: (context) => Padding(
                padding: const EdgeInsets.only(top: 44),
                child: ReadingWindow(
                  enableDuoAdaptiveShell: true,
                  navigationRailWidth: ReadingNavigationRail.widthFor(
                    context,
                    items,
                  ),
                  rail: ReadingNavigationRail(
                    currentIndex: 0,
                    items: items,
                    useGlassThumbRail: true,
                    onSelected: selected.add,
                  ),
                  bottomNavigation: const SizedBox.shrink(),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (var i = 0; i < items.length; i++) {
          final target = _destination(i);
          final box = tester.getRect(target);
          expect(box.top, greaterThanOrEqualTo(44));
          expect(box.bottom, lessThanOrEqualTo(382), reason: '$i at $box');
          expect(box.shortestSide, greaterThanOrEqualTo(48));
          expect(target.hitTestable(), findsOneWidget);
          expect(tester.getSemantics(target).label, contains(items[i].label));
        }
        final gesture = await tester.startGesture(
          tester.getCenter(_destination(1)),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('gf-dock-magnifier')), findsOneWidget);
        await gesture.moveTo(tester.getCenter(_destination(3)));
        await tester.pumpAndSettle();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(selected, [3]);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final brightness in Brightness.values) {
    for (final side in ['wide', 'left pocket', 'right pocket']) {
      testWidgets('$side shortcuts slide into content ($brightness)', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(side == 'wide' ? 1000 : 520, 740);
        addTearDown(tester.view.reset);
        final padding = EdgeInsets.fromLTRB(
          side == 'left pocket' ? 96 : 0,
          24,
          side == 'right pocket' ? 96 : 0,
          20,
        );
        final picked = <int>[];
        final selected = <int>[];
        final items = _items(picked);
        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(
              brightness,
            ).copyWith(platform: TargetPlatform.iOS),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(padding: padding, viewPadding: padding),
              child: child!,
            ),
            home: Builder(
              builder: (context) => ReadingWindow(
                reservedRegions: side == 'wide'
                    ? null
                    : WindowReservedRegions(
                        size: MediaQuery.sizeOf(context),
                        safeArea: padding,
                        occlusions: const [],
                      ),
                navigationRailWidth: ReadingNavigationRail.widthFor(
                  context,
                  items,
                ),
                rail: ReadingNavigationRail(
                  items: items,
                  currentIndex: 0,
                  onSelected: selected.add,
                ),
                bottomNavigation: const SizedBox.shrink(),
                child: const Center(child: Text('Reading content')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final source = tester.getRect(_destination(1));
        final gesture = await tester.startGesture(source.center);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(_row(0), findsNothing);
        await gesture.moveBy(Offset(side == 'right pocket' ? -80 : 120, 0));
        await tester.pumpAndSettle();
        expect(_row(0), findsOneWidget);
        expect(
          find.byKey(const ValueKey('gf-dock-menu-preview')),
          findsOneWidget,
        );
        final panel = tester.getRect(
          find.byKey(const ValueKey('gf-dock-menu-panel')),
        );
        expect(panel.left, greaterThanOrEqualTo(padding.left + 16));
        expect(
          panel.right,
          lessThanOrEqualTo(
            tester.view.physicalSize.width - padding.right - 16,
          ),
        );
        expect(panel.top, greaterThanOrEqualTo(padding.top + 16));
        expect(panel.bottom, lessThanOrEqualTo(740 - padding.bottom - 16));
        if (side == 'right pocket') {
          expect(panel.right, lessThan(source.left));
        } else {
          expect(panel.left, greaterThan(source.right));
        }
        await gesture.moveTo(tester.getCenter(_row(2)));
        await tester.pump(const Duration(milliseconds: 150));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(picked, [2]);
        expect(selected, isEmpty);
        expect(_row(0), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final width in [96.0, 220.0]) {
    testWidgets('wide rail ($width) magnifies and scrubs to a visible tab', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.reset);
      final selected = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: ReadingNavigationRail(
                items: _items([]),
                currentIndex: 0,
                onSelected: selected.add,
              ),
            ),
          ),
        ),
      );
      final rail = tester.getRect(find.byType(GfNavigationSurface));
      final gesture = await tester.startGesture(
        tester.getCenter(_destination(0)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      final expanded = tester.getRect(
        find.byKey(const ValueKey('gf-dock-magnifier')),
      );
      expect(expanded.top, lessThanOrEqualTo(rail.top));
      expect(expanded.bottom, greaterThanOrEqualTo(rail.bottom));
      final viewer = find.byKey(const ValueKey('gf-dock-menu-preview'));
      expect(
        find.descendant(of: viewer, matching: find.text('Home')),
        findsOneWidget,
      );
      expect(
        tester.getRect(viewer).overlaps(tester.getRect(_destination(0))),
        isTrue,
      );
      await gesture.moveTo(tester.getCenter(_destination(2)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: viewer,
          matching: find.text(width == 96 ? 'Alerts' : 'Notifications'),
        ),
        findsOneWidget,
      );
      expect(selected, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selected, [2]);
      expect(viewer, findsNothing);
    });
  }

  testWidgets(
    'rail exposes shortcuts to screen readers without a second tooltip',
    (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1000, 740);
      addTearDown(tester.view.reset);
      final picked = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 96,
              child: ReadingNavigationRail(
                items: _items(picked),
                currentIndex: 0,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      final node = tester.getSemantics(_destination(1));
      expect(node.hint, 'Long press for shortcuts');
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.longPress),
        isTrue,
      );
      tester.semantics.longPress(find.semantics.byLabel('Campus'));
      await tester.pumpAndSettle();
      expect(_row(0), findsOneWidget);
      expect(find.text('Campus'), findsOneWidget);
      await tester.tap(_row(0));
      await tester.pumpAndSettle();
      expect(picked, [0]);
      semantics.dispose();
    },
  );

  testWidgets('removing the source rail cancels its held menu', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 740);
    addTearDown(tester.view.reset);
    var visible = true;
    late StateSetter update;
    final picked = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 96,
                child: visible
                    ? ReadingNavigationRail(
                        items: _items(picked),
                        currentIndex: 0,
                        onSelected: (_) {},
                      )
                    : const SizedBox.shrink(),
              ),
            );
          },
        ),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(_destination(1)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await gesture.moveBy(const Offset(80, 0));
    await tester.pumpAndSettle();
    await gesture.moveTo(tester.getCenter(_row(0)));
    update(() => visible = false);
    await tester.pumpAndSettle();
    expect(_row(0), findsNothing);
    await gesture.up();
    expect(picked, isEmpty);
    expect(tester.takeException(), isNull);
  });
}

List<GfBottomNavigationItem> _items(List<int> picked) => [
  for (final (index, label, symbol) in [
    (0, 'Home', 'house'),
    (1, 'Campus', 'graduation-cap'),
    (2, 'Notifications', 'bell'),
    (3, 'Messages', 'message-circle'),
  ])
    GfBottomNavigationItem(
      label: label,
      compactLabel: index == 2 ? 'Alerts' : null,
      symbol: symbol,
      selectedSymbol: '$symbol-filled',
      menuHint: index == 1 ? 'Long press for shortcuts' : null,
      menu: index != 1
          ? null
          : () => [
              for (var entry = 0; entry < 8; entry++)
                GfDockMenuEntry(
                  label: 'Section $entry',
                  symbol: 'sun',
                  onSelected: () => picked.add(entry),
                ),
            ],
    ),
];
