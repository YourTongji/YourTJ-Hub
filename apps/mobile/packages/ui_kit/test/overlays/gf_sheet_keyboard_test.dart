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

  const portrait = Size(669, 951);
  const landscape = Size(951, 669);
  const horizontal = Rect.fromLTRB(0, 455.5, 669, 495.5);
  const vertical = Rect.fromLTRB(455.5, 0, 495.5, 669);

  Future<(BuildContext, ValueNotifier<Rect?>)> pumpDuo(
    WidgetTester tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = portrait;
    addTearDown(tester.view.reset);
    final division = ValueNotifier<Rect?>(null);
    addTearDown(division.dispose);
    late BuildContext page;
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        builder: (context, child) => ValueListenableBuilder<Rect?>(
          valueListenable: division,
          builder: (context, fold, _) {
            final size = MediaQuery.sizeOf(context);
            return FoldableLayoutScope(
              metrics: FoldableLayoutMetrics.fromContext(
                context,
                nativeWindow: GfNativeWindowSnapshot(
                  size: size,
                  userInterfaceIdiom: GfUserInterfaceIdiom.phone,
                  safeArea: MediaQuery.viewPaddingOf(context),
                  divisionRects: [?fold],
                ),
              ),
              // The dev notice occupies space above the app navigator.
              child: Padding(
                padding: const EdgeInsets.only(top: 44),
                child: child,
              ),
            );
          },
        ),
        home: Builder(
          builder: (context) {
            page = context;
            return const Scaffold();
          },
        ),
      ),
    );
    return (page, division);
  }

  for (final height in <double?>[600, null]) {
    testWidgets(
      'open sheet follows Duo fold and keyboard without losing the editor (height=$height)',
      (tester) async {
        final (page, division) = await pumpDuo(tester);
        showGfBottomSheet<void>(
          page,
          height: height,
          keyboardAware: true,
          builder: (_) =>
              const Column(children: [TextField(), Spacer(), Text('Apply')]),
        );
        await tester.pumpAndSettle();
        Rect panel() => tester.getRect(find.byType(GfBottomSheet));
        expect(panel().width, 640);
        expect(panel().overlaps(horizontal), isTrue);
        await tester.enterText(find.byType(TextField), 'draft');
        final editor = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        editor.widget.controller.selection = const TextSelection.collapsed(
          offset: 2,
        );
        division.value = horizontal;
        await tester.pumpAndSettle();
        expect(panel().top, greaterThanOrEqualTo(horizontal.bottom));
        expect(panel().bottom, portrait.height);
        for (final inset in [120.0, 320.0, 412.0]) {
          tester.view.viewInsets = FakeViewPadding(bottom: inset);
          await tester.pump(const Duration(milliseconds: 16));
          expect(panel().top, greaterThanOrEqualTo(44));
          expect(panel().bottom, lessThanOrEqualTo(horizontal.top));
          expect(panel().height, greaterThan(300));
        }
        tester.view
          ..physicalSize = landscape
          ..padding = const FakeViewPadding(right: 84)
          ..viewPadding = const FakeViewPadding(right: 84)
          ..viewInsets = const FakeViewPadding(bottom: 227);
        division.value = vertical;
        await tester.pumpAndSettle();
        expect(panel().right, lessThanOrEqualTo(vertical.left));
        expect(panel().width, greaterThanOrEqualTo(400));
        expect(panel().bottom, lessThanOrEqualTo(landscape.height - 227));
        tester.view
          ..padding = const FakeViewPadding(left: 84)
          ..viewPadding = const FakeViewPadding(left: 84);
        await tester.pumpAndSettle();
        expect(panel().left, greaterThanOrEqualTo(vertical.right));
        expect(panel().width, greaterThanOrEqualTo(400));
        division.value = null;
        await tester.pumpAndSettle();
        expect(panel().width, 640);
        expect(
          tester.state<EditableTextState>(find.byType(EditableText)),
          same(editor),
        );
        expect(editor.widget.focusNode.hasFocus, isTrue);
        expect(editor.widget.controller.text, 'draft');
        expect(
          editor.widget.controller.selection,
          const TextSelection.collapsed(offset: 2),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('the unused side of a rotated sheet still dismisses it', (
    tester,
  ) async {
    final (page, division) = await pumpDuo(tester);
    showGfBottomSheet<void>(
      page,
      placement: GfOverlayPlacement.leading,
      builder: (_) => const SizedBox(height: 260),
    );
    await tester.pumpAndSettle();
    tester.view.physicalSize = landscape;
    division.value = vertical;
    await tester.pumpAndSettle();
    final panel = find.byType(GfBottomSheet);
    expect(tester.getRect(panel).right, lessThanOrEqualTo(vertical.left));
    await tester.tapAt(const Offset(640, 537));
    await tester.pumpAndSettle();
    expect(panel, findsNothing);
  });
}
