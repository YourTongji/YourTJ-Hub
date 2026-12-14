import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

enum _Style { duoCover, duoPortrait, leadingRail, trailingRail, dock, bar }

extension on _Style {
  bool get rail => this == _Style.leadingRail || this == _Style.trailingRail;

  Size get size => switch (this) {
    _Style.duoCover => const Size(466, 678),
    _Style.duoPortrait => const Size(669, 951),
    _Style.leadingRail || _Style.trailingRail => const Size(951, 669),
    _ => const Size(402, 874),
  };

  Finder tab(int index) => find.byKey(switch (this) {
    _Style.duoCover || _Style.duoPortrait => GfFloatingTabDock.itemKey(index),
    _Style.leadingRail || _Style.trailingRail => GfSideThumbRail.itemKey(index),
    _ => ValueKey('gf-bottom-navigation-target-$index'),
  });
}

Finder get _viewer => find.byKey(const ValueKey('gf-dock-menu-preview'));

Future<void> _mount(
  WidgetTester tester,
  _Style style,
  List<int> selected, {
  Brightness brightness = Brightness.light,
  bool reduceMotion = false,
  double textScale = 1,
  bool haptics = true,
  bool longMenu = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = style.size;
  addTearDown(tester.view.reset);
  final items = [
    const GfBottomNavigationItem(
      label: '首页',
      symbol: 'house',
      selectedSymbol: 'house-filled',
    ),
    GfBottomNavigationItem(
      label: '校园',
      symbol: 'graduation-cap',
      selectedSymbol: 'graduation-cap-filled',
      menu: () => [
        GfDockMenuEntry(
          label: '课表',
          symbol: 'calendar-days',
          onSelected: () => selected.add(10),
        ),
        if (longMenu)
          for (int i = 1; i < 8; i++)
            GfDockMenuEntry(
              label: '其他 $i',
              symbol: 'sun',
              onSelected: () => selected.add(10 + i),
            ),
      ],
      menuHint: '长按打开快捷入口',
    ),
    const GfBottomNavigationItem(
      label: '通知',
      symbol: 'bell',
      selectedSymbol: 'bell-filled',
      badge: true,
      badgeCount: 120,
      badgeSemanticLabel: '未读',
    ),
    const GfBottomNavigationItem(
      label: '私信',
      symbol: 'mail',
      selectedSymbol: 'mail-filled',
    ),
  ];
  await tester.pumpWidget(
    MaterialApp(
      theme: gfThemeData(brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: switch (style) {
            _Style.leadingRail || _Style.trailingRail => GfSideThumbRail(
              items: items,
              currentIndex: 0,
              onSelected: selected.add,
              edgeOverride: style == _Style.leadingRail
                  ? GfVerticalBarEdge.leading
                  : GfVerticalBarEdge.trailing,
              enableHaptics: haptics,
            ),
            _Style.duoCover || _Style.duoPortrait => GfFloatingTabDock(
              items: items,
              currentIndex: 0,
              onSelected: selected.add,
              showLabels: false,
              enableHaptics: haptics,
            ),
            _ => GfBottomNavigation(
              items: items,
              currentIndex: 0,
              onSelected: selected.add,
              showLabels: false,
              style: style == _Style.bar
                  ? GfNavigationStyle.bar
                  : GfNavigationStyle.dock,
            ),
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<TestGesture> _hold(WidgetTester tester, Finder finder) async {
  final gesture = await tester.startGesture(tester.getCenter(finder));
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
  return gesture;
}

Finder get _magnifier => find.byKey(const ValueKey('gf-dock-magnifier'));
Finder get _panel => find.byKey(const ValueKey('gf-dock-menu-panel'));

void main() {
  testWidgets(
    'a slide keeps the current destination and announces only the preview',
    (tester) async {
      const style = _Style.duoCover;
      final selected = <int>[];
      await _mount(tester, style, selected);
      final gesture = await _hold(tester, style.tab(2));
      final home = find.descendant(
        of: _magnifier,
        matching: find.byWidgetPredicate(
          (widget) => widget is GfSymbol && widget.name == 'house-filled',
        ),
      );
      expect(home, findsOneWidget);
      final livePreview = find.ancestor(
        of: _magnifier,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.liveRegion == true,
        ),
      );
      expect(
        tester.getSemantics(livePreview),
        isSemantics(label: '通知, 未读: 120', isLiveRegion: true),
      );
      await gesture.moveTo(tester.getCenter(style.tab(3)));
      await tester.pumpAndSettle();
      expect(home, findsOneWidget);
      expect(
        tester.getSemantics(livePreview),
        isSemantics(label: '私信', isLiveRegion: true),
      );
      expect(selected, isEmpty);
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(selected, isEmpty);
    },
  );

  testWidgets('the bar magnifier excludes the home indicator inset', (
    tester,
  ) async {
    const style = _Style.bar;
    tester.view
      ..padding = const FakeViewPadding(bottom: 34)
      ..viewPadding = const FakeViewPadding(bottom: 34);
    final selected = <int>[];
    await _mount(tester, style, selected);
    final source = tester.getRect(style.tab(2));
    final gesture = await _hold(tester, style.tab(2));
    final frame = tester.getRect(_magnifier);
    expect(frame.bottom, lessThanOrEqualTo(source.bottom));
    expect(tester.getCenter(_viewer).dy, lessThanOrEqualTo(source.center.dy));
    expect(frame.contains(source.center), isTrue);
    await gesture.moveTo(tester.getCenter(style.tab(3)));
    await tester.pumpAndSettle();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(selected, [3]);
  });

  for (final style in _Style.values) {
    testWidgets('$style magnifies unread glyph and follows a held slide', (
      tester,
    ) async {
      final selected = <int>[];
      await _mount(tester, style, selected);
      final source = tester.getRect(style.tab(2));
      final gesture = await _hold(tester, style.tab(2));
      expect(_viewer, findsOneWidget);
      expect(
        find.descendant(of: _viewer, matching: find.text('通知')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _viewer, matching: find.text('99+')),
        findsOneWidget,
      );
      Rect countBounds(Finder scope) => tester.getRect(
        find.descendant(
          of: scope,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox && widget.decoration is ShapeDecoration,
          ),
        ),
      );
      final name = find.descendant(of: _viewer, matching: find.text('通知'));
      expect(
        countBounds(_viewer).bottom + 4,
        lessThanOrEqualTo(tester.getRect(name).top),
      );
      if (style.rail) {
        expect(countBounds(style.tab(2)).right, lessThan(source.right));
      }
      final glyph = find.descendant(
        of: _viewer,
        matching: find.byType(GfSymbol),
      );
      expect(tester.getSize(glyph).shortestSide, greaterThanOrEqualTo(36));
      final bounds = tester.getRect(_viewer);
      expect(bounds.overlaps(source), isTrue);
      expect(bounds.contains(source.center), isTrue);
      expect(_panel, findsNothing);
      final expanded = tester.getRect(_magnifier);
      for (final label in ['首页', '校园', '通知', '私信']) {
        final name = find.descendant(
          of: _magnifier,
          matching: find.text(label),
        );
        expect(name, findsOneWidget);
        expect(expanded.contains(tester.getCenter(name)), isTrue);
      }
      if (style.rail) {
        expect(expanded.width, greaterThan(GfSideThumbRail.capsuleWidth));
        expect(expanded.center.dx, closeTo(source.center.dx, 10));
        expect(
          expanded.bottom,
          closeTo(tester.getRect(style.tab(3)).bottom, 16),
        );
      } else {
        expect(expanded.height, greaterThan(source.height));
      }
      await gesture.moveTo(tester.getCenter(style.tab(3)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: _viewer, matching: find.text('私信')),
        findsOneWidget,
      );
      expect(selected, isEmpty);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_viewer, findsNothing);
      expect(selected, [3]);
    });

    testWidgets(
      '$style reveals shortcuts on an inward drag from the enlarged destination',
      (tester) async {
        final selected = <int>[];
        await _mount(
          tester,
          style,
          selected,
          brightness: Brightness.dark,
          textScale: 1.8,
        );
        final gesture = await _hold(tester, style.tab(1));
        expect(
          find.descendant(of: _viewer, matching: find.text('校园')),
          findsOneWidget,
        );
        expect(_panel, findsNothing);
        await gesture.moveBy(
          style.rail
              ? Offset(style == _Style.leadingRail ? 80 : -80, 0)
              : const Offset(0, -80),
        );
        await tester.pumpAndSettle();
        final shortcut = find.text('课表');
        expect(
          tester.getRect(shortcut).overlaps(tester.getRect(_viewer)),
          isFalse,
        );
        await gesture.moveTo(tester.getCenter(shortcut));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(selected, [10]);
        expect(_viewer, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'a diagonal reach to the first shortcut can graze the neighboring tab',
    (tester) async {
      const style = _Style.trailingRail;
      final selected = <int>[];
      await _mount(tester, style, selected, longMenu: true);
      final start = tester.getCenter(style.tab(1));
      final gesture = await _hold(tester, style.tab(1));
      final end = start - const Offset(176, 168);
      for (int step = 1; step <= 32; step++) {
        await gesture.moveTo(Offset.lerp(start, end, step / 32)!);
        await tester.pump(const Duration(milliseconds: 12));
      }
      expect(find.text('课表'), findsOneWidget);
      await gesture.moveTo(tester.getCenter(find.text('课表')));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selected, [10]);
    },
  );

  testWidgets('a steady upward slide never jumps back to the previous tab', (
    tester,
  ) async {
    const style = _Style.trailingRail;
    final selected = <int>[];
    tester.view
      ..padding = const FakeViewPadding(bottom: 34)
      ..viewPadding = const FakeViewPadding(bottom: 34);
    await _mount(tester, style, selected);
    final start = tester.getCenter(style.tab(3));
    final gesture = await _hold(tester, style.tab(3));
    final top = tester.getRect(_magnifier).top;
    const labels = ['首页', '校园', '通知', '私信'];
    final seen = <int>[];
    for (var y = start.dy; y >= top + 8; y -= 3) {
      await gesture.moveTo(Offset(start.dx, y));
      await tester.pump(const Duration(milliseconds: 12));
      final index = labels.indexWhere(
        (label) => find
            .descendant(of: _viewer, matching: find.text(label))
            .evaluate()
            .isNotEmpty,
      );
      if (seen.isEmpty || seen.last != index) seen.add(index);
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(seen, [3, 2, 1, 0]);
    expect(selected, isEmpty);
  });

  testWidgets('lifting at the outer edge cannot select an unpreviewed tab', (
    tester,
  ) async {
    const style = _Style.trailingRail;
    final selected = <int>[];
    await _mount(tester, style, selected);
    final gesture = await _hold(tester, style.tab(0));
    await gesture.moveTo(
      Offset(
        tester.getTopRight(_magnifier).dx - 3,
        tester.getCenter(style.tab(3)).dy,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: _viewer, matching: find.text('首页')),
      findsOneWidget,
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(selected, isEmpty);
    expect(_magnifier, findsNothing);
  });

  testWidgets(
    'a stationary hold near the bottom of a rail slot stays on its source',
    (tester) async {
      const style = _Style.trailingRail;
      final selected = <int>[];
      await _mount(tester, style, selected);
      final source = tester.getRect(style.tab(0));
      final gesture = await tester.startGesture(
        source.bottomCenter - const Offset(0, 3),
      );
      await tester.pump(const Duration(milliseconds: 360));
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selected, isEmpty);
      expect(_panel, findsNothing);
    },
  );

  testWidgets(
    'expanded labels use the app text decoration in the root overlay',
    (tester) async {
      const style = _Style.trailingRail;
      await _mount(tester, style, []);
      final gesture = await _hold(tester, style.tab(1));
      final text = tester.widget<RichText>(
        find.descendant(of: _viewer, matching: find.byType(RichText)),
      );
      expect(text.text.style?.decoration, isNot(TextDecoration.underline));
      await gesture.up();
      await tester.pumpAndSettle();
    },
  );

  testWidgets('cancelling an unopened shortcut never leaves a modal behind', (
    tester,
  ) async {
    const style = _Style.trailingRail;
    final selected = <int>[];
    await _mount(tester, style, selected);
    final gesture = await _hold(tester, style.tab(1));
    expect(_magnifier, findsOneWidget);
    expect(_panel, findsNothing);
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(_magnifier, findsNothing);
    expect(_panel, findsNothing);
    expect(selected, isEmpty);
  });

  testWidgets('large labels grow without crossing an adjacent unread badge', (
    tester,
  ) async {
    const style = _Style.trailingRail;
    await _mount(tester, style, [], textScale: 2);
    final gesture = await _hold(tester, style.tab(1));
    final label = find.descendant(of: _viewer, matching: find.text('校园'));
    final badge = find.descendant(of: _magnifier, matching: find.text('99+'));
    expect(tester.getRect(label).height, greaterThan(22));
    expect(tester.getRect(label).bottom, lessThan(tester.getRect(badge).top));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'retreating from shortcuts onto a different tab resumes scrubbing',
    (tester) async {
      const style = _Style.trailingRail;
      final selected = <int>[];
      await _mount(tester, style, selected);
      final gesture = await _hold(tester, style.tab(1));
      await gesture.moveBy(const Offset(-80, 0));
      await tester.pumpAndSettle();
      expect(_panel, findsOneWidget);
      await gesture.moveTo(tester.getCenter(style.tab(2)));
      await tester.pumpAndSettle();
      expect(_magnifier, findsOneWidget);
      expect(_panel, findsNothing);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selected, [2]);
    },
  );

  for (final end in ['cancel', 'same tab', 'off target', 'resize', 'escape']) {
    testWidgets('$end closes the viewer without navigating', (tester) async {
      const style = _Style.trailingRail;
      final selected = <int>[];
      await _mount(tester, style, selected);
      final gesture = await _hold(tester, style.tab(0));
      expect(_viewer, findsOneWidget);
      if (end != 'same tab') {
        await gesture.moveTo(tester.getCenter(style.tab(2)));
        await tester.pumpAndSettle();
      }
      switch (end) {
        case 'cancel':
          await gesture.cancel();
        case 'resize':
          tester.view.physicalSize = _Style.duoPortrait.size;
          await tester.pumpAndSettle();
          await gesture.up();
        case 'escape':
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          await gesture.up();
        case 'off target':
          await gesture.moveTo(const Offset(200, 100));
          await gesture.up();
        default:
          await gesture.up();
      }
      await tester.pumpAndSettle();
      expect(selected, isEmpty);
      expect(_viewer, findsNothing);
    });
  }

  testWidgets('releasing the viewer never swallows a subsequent tap', (
    tester,
  ) async {
    const style = _Style.trailingRail;
    final selected = <int>[];
    await _mount(tester, style, selected);
    final gesture = await _hold(tester, style.tab(3));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tap(style.tab(1));
    await tester.pumpAndSettle();
    expect(selected, [1]);
  });

  testWidgets(
    'a held shortcut detours to another destination and back safely',
    (tester) async {
      const style = _Style.duoCover;
      final selected = <int>[];
      await _mount(tester, style, selected);
      final gesture = await _hold(tester, style.tab(1));
      await gesture.moveTo(tester.getCenter(style.tab(2)));
      await tester.pumpAndSettle();
      expect(find.text('课表'), findsNothing);
      expect(find.text('通知'), findsOneWidget);
      await gesture.moveTo(tester.getCenter(style.tab(1)));
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('课表'), findsOneWidget);
      await tester.tap(find.text('课表'));
      await tester.pumpAndSettle();
      expect(selected, [10]);
    },
  );

  testWidgets(
    'reduced motion opens at full size without a duplicate tooltip or haptics',
    (tester) async {
      const style = _Style.duoPortrait;
      final selected = <int>[];
      final haptics = <String>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add('${call.arguments}');
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await _mount(tester, style, selected, reduceMotion: true, haptics: false);
      final gesture = await tester.startGesture(tester.getCenter(style.tab(0)));
      await tester.pump(const Duration(milliseconds: 350));
      final first = tester.getRect(_viewer);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getRect(_viewer), first);
      expect(find.text('首页'), findsOneWidget);
      await gesture.moveTo(tester.getCenter(style.tab(2)));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(selected, [2]);
      expect(_viewer, findsNothing);
      expect(haptics, isEmpty);
    },
  );
}
