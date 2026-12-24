import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/src/navigation/reading_window.dart';
import 'package:ui_kit/ui_kit.dart';

void main() {
  testWidgets('navigation uses usable width and consumes each side once', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const railWidth = 88.0;
    const maxContentWidth = 720.0;
    late MediaQueryData contentMedia;
    late bool hasRail;
    final app = MaterialApp(
      theme: gfThemeData(Brightness.light),
      home: ReadingWindow(
        navigationRailWidth: railWidth,
        maxContentWidth: maxContentWidth,
        rail: const SizedBox.expand(key: Key('rail')),
        bottomNavigation: const SizedBox(height: 56, key: Key('bottom')),
        child: Builder(
          builder: (context) {
            contentMedia = MediaQuery.of(context);
            hasRail = ReadingWindowScope.hasRailOf(context);
            return const SafeArea(child: SizedBox.expand(key: Key('content')));
          },
        ),
      ),
    );

    // Expected inner widths for mirrored safe areas. The rail layouts have
    // a one-pixel border on each side of the 644- or 720-pixel column.
    for (final scenario in [
      (width: 640.0, left: 0.0, right: 96.0, rail: false, content: 544.0),
      (width: 640.0, left: 96.0, right: 0.0, rail: false, content: 544.0),
      (width: 840.0, left: 32.0, right: 76.0, rail: true, content: 642.0),
      (width: 840.0, left: 76.0, right: 32.0, rail: true, content: 642.0),
      (width: 1440.0, left: 40.0, right: 80.0, rail: true, content: 718.0),
    ]) {
      tester.view.physicalSize = Size(scenario.width, 700);
      final insets = FakeViewPadding(
        top: 24,
        bottom: 20,
        left: scenario.left,
        right: scenario.right,
      );
      tester.view.padding = insets;
      tester.view.viewPadding = insets;
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();

      expect(hasRail, scenario.rail);
      expect(
        find.byKey(const Key('rail')),
        scenario.rail ? findsOneWidget : findsNothing,
      );
      expect(
        find.byKey(const Key('bottom')),
        scenario.rail ? findsNothing : findsOneWidget,
      );

      // Each horizontal inset is consumed exactly once: the content subtree
      // sees no residual left/right padding, while vertical insets survive.
      expect(contentMedia.padding.left, 0);
      expect(contentMedia.padding.right, 0);
      expect(contentMedia.viewPadding.left, 0);
      expect(contentMedia.viewPadding.right, 0);
      expect(contentMedia.padding.top, 24);
      expect(contentMedia.padding.bottom, 20);

      final rect = tester.getRect(find.byKey(const Key('content')));
      // Staying inside the bounds alone would allow the insets to be
      // subtracted twice or the content to collapse.
      expect(rect.left, greaterThanOrEqualTo(scenario.left));
      expect(rect.right, lessThanOrEqualTo(scenario.width - scenario.right));
      expect(rect.width, closeTo(scenario.content, 0.01), reason: '$scenario');

      if (scenario.rail) {
        final railRect = tester.getRect(find.byKey(const Key('rail')));
        expect(railRect.width, closeTo(railWidth, 0.01), reason: '$scenario');
        expect(railRect.left, greaterThanOrEqualTo(scenario.left));
        expect(
          railRect.right,
          lessThanOrEqualTo(scenario.width - scenario.right),
        );
        // The rail and content share the usable width without overlapping.
        expect(railRect.overlaps(rect), isFalse);
        expect(rect.left, greaterThanOrEqualTo(railRect.right));
      } else {
        // Without a rail the content starts at the usable edge.
        expect(rect.left, closeTo(scenario.left, 0.01));
      }
      expect(tester.takeException(), isNull);
    }
  });
}
