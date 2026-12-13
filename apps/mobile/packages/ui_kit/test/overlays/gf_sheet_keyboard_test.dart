import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

void main() {
  for (final wide in [false, true]) {
    testWidgets(
      'keyboard-aware sheet follows each inset without a second animation wide=$wide',
      (tester) async {
        final size = wide ? const Size(874, 402) : const Size(678, 422);
        final safe = wide
            ? const FakeViewPadding(left: 62, right: 62, bottom: 20)
            : const FakeViewPadding(right: 84, bottom: 34);
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = size
          ..viewPadding = safe
          ..padding = safe;
        addTearDown(tester.view.reset);
        late BuildContext page;
        await tester.pumpWidget(
          MaterialApp(
            theme: gfThemeData(Brightness.light),
            home: Builder(
              builder: (context) {
                page = context;
                return const Scaffold();
              },
            ),
          ),
        );
        showGfBottomSheet<void>(
          page,
          height: 600,
          keyboardAware: true,
          builder: (_) => const SizedBox.expand(key: Key('sheet-content')),
        );
        await tester.pumpAndSettle();
        final content = find.byKey(const Key('sheet-content'));
        for (final inset in [130.0, 224.0, 140.0, 0.0]) {
          tester.view
            ..padding = FakeViewPadding(
              left: safe.left,
              right: safe.right,
              bottom: inset == 0 ? safe.bottom : 0,
            )
            ..viewInsets = FakeViewPadding(bottom: inset);
          await tester.pump(const Duration(milliseconds: 16));
          final area = tester.getRect(content);
          expect(area.bottom, lessThanOrEqualTo(size.height - inset + .1));
          if (inset > 0) {
            expect(area.height, greaterThanOrEqualTo(size.height - inset - 32));
          }
          expect(tester.takeException(), isNull);
        }
        await tester.pumpAndSettle();
      },
    );
  }
}
