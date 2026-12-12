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

void main() {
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
        countBounds(_viewer).right + 4,
        lessThanOrEqualTo(tester.getRect(name).left),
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
      expect(bounds.overlaps(source), isFalse);
      if (style.rail) {
        expect(
          (bounds.center.dx - style.size.width / 2).abs(),
          lessThan((source.center.dx - style.size.width / 2).abs()),
        );
      } else {
        expect(bounds.bottom, lessThan(source.top));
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

    testWidgets('$style keeps shortcuts beside the enlarged destination', (
      tester,
    ) async {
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
    });
  }

  testWidgets(
    'a diagonal reach to the first shortcut can graze the neighboring tab',
    (tester) async {
      const style = _Style.trailingRail;
      final selected = <int>[];
      await _mount(tester, style, selected, longMenu: true);
      final start = tester.getCenter(style.tab(1));
      final gesture = await _hold(tester, style.tab(1));
      final end = tester.getCenter(find.text('课表'));
      for (int step = 1; step <= 32; step++) {
        await gesture.moveTo(Offset.lerp(start, end, step / 32)!);
        await tester.pump(const Duration(milliseconds: 12));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(selected, [10]);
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
