import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/navigation/reading_window.dart';
import 'package:forum_app/src/pages/campus/campus_page.dart';
import 'package:forum_app/src/pages/campus/campus_settings_page.dart';
import 'package:ui_kit/ui_kit.dart';

import 'campus_native_test.dart' show campusTestApp;
import 'fixtures/campus_fixtures.dart';
import 'fixtures/folded_duo.dart';

void main() {
  testWidgets(
    'D-12 regression: tapping campus settings wraps CampusSettingsPage in ReadingPageWindow',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(campusTestApp(FakeCampusRepository()));
      await tester.pumpAndSettle();

      final AppLocalizations l = AppLocalizations.of(
        tester.element(find.byType(CampusPage)),
      );
      await tester.tap(find.byTooltip(l.campusSettings));
      await tester.pumpAndSettle();

      expect(find.byType(CampusSettingsPage), findsOneWidget);
      expect(find.byType(ReadingPageWindow), findsWidgets);

      final Scaffold settingsScaffold = tester.widget<Scaffold>(
        find.descendant(
          of: find.byType(CampusSettingsPage),
          matching: find.byType(Scaffold),
        ),
      );
      expect(settingsScaffold.appBar, isA<GfAppBar>());
      final double scaffoldWidth = tester
          .getSize(
            find.descendant(
              of: find.byType(CampusSettingsPage),
              matching: find.byType(Scaffold),
            ),
          )
          .width;
      expect(scaffoldWidth, lessThanOrEqualTo(720.0));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'D-12 regression: direct CampusSettingsPage is bounded by ReadingPageWindow on wide screens',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        campusTestApp(
          FakeCampusRepository(),
          child: const CampusSettingsPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CampusSettingsPage), findsOneWidget);
      expect(find.byType(ReadingPageWindow), findsOneWidget);
      final double scaffoldWidth = tester
          .getSize(
            find.descendant(
              of: find.byType(CampusSettingsPage),
              matching: find.byType(Scaffold),
            ),
          )
          .width;
      expect(scaffoldWidth, lessThanOrEqualTo(720.0));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'CampusPage uses GfAdaptiveSplitView + glass quick pills on DuoInnerLandscape',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(campusTestApp(FakeCampusRepository()));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('campus-adaptive-split')), findsOneWidget);
      expect(find.byKey(const Key('campus-module-directory')), findsOneWidget);
      expect(find.byKey(const Key('campus-quick-action-pills')), findsOneWidget);
      expect(find.byType(GfGlassPillButton), findsWidgets);
      expect(find.byType(GfScrollEdgeBlur), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('large text clears the division in campus', (tester) async {
    final metrics = setUpFoldedDuo(tester, textScale: 1.3);
    await tester.pumpWidget(
      campusTestApp(
        FakeCampusRepository(),
        scale: metrics.textScale,
        child: FoldableLayoutScope(metrics: metrics, child: const CampusPage()),
      ),
    );
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byType(GfTabBar));
    expect(bar.right, lessThanOrEqualTo(duoDivision.left));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'CampusPage collapses cleanly to single column inside 50/50 Duo Split View container',
    (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 669);
      addTearDown(tester.view.reset);

      // Simulate iPhone Duo 50/50 Split View container (470pt inside 951pt display):
      // LayoutBuilder-driven FoldableLayoutMetrics must collapse to single-column.
      await tester.pumpWidget(
        campusTestApp(
          FakeCampusRepository(),
          child: const Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: 470, height: 669, child: CampusPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('campus-adaptive-split')), findsNothing);
      expect(find.byKey(const Key('campus-module-directory')), findsNothing);
      expect(find.byType(GfTabBar), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );
}
