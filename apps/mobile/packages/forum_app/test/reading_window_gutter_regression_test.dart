import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/src/navigation/reading_window.dart';
import 'package:forum_app/src/navigation/window_reserved_regions.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/folded_duo.dart';

Iterable<DecoratedBox> _verticalBorderBoxes(
  WidgetTester tester,
  Finder scope,
) {
  return tester
      .widgetList<DecoratedBox>(
        find.descendant(of: scope, matching: find.byType(DecoratedBox)),
      )
      .where((box) {
        final decoration = box.decoration;
        if (decoration is! BoxDecoration) return false;
        final border = decoration.border;
        if (border is! Border) return false;
        return border.left != BorderSide.none ||
            border.right != BorderSide.none;
      });
}

void main() {
  testWidgets(
    'D-08: ReadingPageWindow omits vertical side borders on narrow phones and DuoCover',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      for (final size in const [
        Size(390, 844), // CompactSlab
        duoCoverSize, // DuoCover
        Size(720, 900), // Exact maxContentWidth boundary
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(Brightness.light),
            home: const ReadingPageWindow(
              maxContentWidth: 720,
              child: SizedBox.expand(key: Key('narrow-content')),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          _verticalBorderBoxes(tester, find.byType(ReadingPageWindow)),
          isEmpty,
          reason:
              'ReadingPageWindow must not paint vertical edge borders at $size',
        );
        expect(
          tester.getSize(find.byKey(const Key('narrow-content'))).width,
          size.width,
        );
      }
    },
  );

  testWidgets(
    'D-08: ReadingPageWindow paints vertical borders when wide gutters exist',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: const ReadingPageWindow(
            maxContentWidth: 720,
            child: SizedBox.expand(key: Key('wide-content')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        _verticalBorderBoxes(tester, find.byType(ReadingPageWindow)).length,
        1,
      );
      expect(
        tester.getSize(find.byKey(const Key('wide-content'))).width,
        720,
      );
    },
  );

  testWidgets(
    'D-08: ReadingWindow omits vertical edge borders in full-bleed Duo side-pocket mode',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = duoLandscapeSize;
      tester.view.padding = const FakeViewPadding(right: 84, bottom: 20);
      tester.view.viewPadding = const FakeViewPadding(right: 84, bottom: 20);
      addTearDown(tester.view.reset);

      const reserved = WindowReservedRegions(
        size: duoLandscapeSize,
        safeArea: EdgeInsets.only(right: 84, bottom: 20),
        occlusions: [Rect.fromLTWH(867, 0, 84, 150)],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: ReadingWindow(
            reservedRegions: reserved,
            maxContentWidth: 1120,
            navigationRailWidth: 88,
            rail: const SizedBox.expand(key: Key('duo-rail')),
            bottomNavigation: const SizedBox.shrink(),
            child: const SizedBox.expand(key: Key('duo-content')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        _verticalBorderBoxes(tester, find.byType(ReadingWindow)),
        isEmpty,
        reason:
            'Full-bleed Duo edge workspace without horizontal gutter must not paint vertical edge borders',
      );
      expect(
        tester.getSize(find.byKey(const Key('duo-content'))).width,
        951,
      );
    },
  );

  testWidgets(
    'D-09: ReadingPageWindow inside ReadingWindow avoids double nested gutters and borders',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: ReadingWindow(
            maxContentWidth: 1120,
            navigationRailWidth: 88,
            rail: const SizedBox.expand(key: Key('rail')),
            bottomNavigation: const SizedBox.shrink(),
            child: const ReadingPageWindow(
              maxContentWidth: 720,
              child: SizedBox.expand(key: Key('nested-content')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The inner ReadingPageWindow must not add its own vertical borders or
      // shrink the already-bounded ReadingWindow column into a second gutter.
      expect(
        _verticalBorderBoxes(tester, find.byType(ReadingPageWindow)),
        isEmpty,
      );
      final innerWidth = tester
          .getSize(find.byKey(const Key('nested-content')))
          .width;
      expect(
        innerWidth,
        greaterThan(720),
        reason: 'Nested ReadingPageWindow should not re-clamp to 720 inside ReadingWindow(1120)',
      );
    },
  );

  testWidgets(
    'D-09: nested ReadingPageWindow inside ReadingPageWindow avoids double gutters',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1280, 800);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: const ReadingPageWindow(
            maxContentWidth: 1120,
            child: ReadingPageWindow(
              maxContentWidth: 720,
              child: SizedBox.expand(key: Key('double-nested')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Exactly 1 set of vertical borders (from the outer ReadingPageWindow).
      expect(
        _verticalBorderBoxes(
          tester,
          find.byType(ReadingPageWindow).first,
        ).length,
        1,
      );
      expect(
        tester.getSize(find.byKey(const Key('double-nested'))).width,
        1120,
      );
    },
  );
}
