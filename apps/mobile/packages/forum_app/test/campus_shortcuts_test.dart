import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/widgets/campus_shortcuts.dart';
import 'package:ui_kit/ui_kit.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'campus shortcut tiles stay equal height and borderless (${brightness.name})',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(brightness),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: CampusShortcuts(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final colors = GfTheme.colorsOf(
          tester.element(find.byType(CampusShortcuts)),
        );
        final tiles = find.descendant(
          of: find.byType(CampusShortcuts),
          matching: find.byType(Material),
        );
        expect(tiles, findsNWidgets(3));

        final heights = [
          for (var i = 0; i < 3; i++) tester.getRect(tiles.at(i)).height,
        ];
        expect(heights[0], closeTo(heights[1], 0.5));
        expect(heights[1], closeTo(heights[2], 0.5));

        for (var i = 0; i < 3; i++) {
          final tile = tester.widget<Material>(tiles.at(i));
          expect(tile.color, colors.surfaceTonal);
          final shape = tile.shape! as RoundedRectangleBorder;
          expect(shape.side, BorderSide.none);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
