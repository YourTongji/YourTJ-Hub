import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

void main() {
  testWidgets(
    'alert preserves the field and actions above a landscape keyboard',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = const Size(678, 466)
        ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
        ..padding = const FakeViewPadding(right: 84, bottom: 34);
      addTearDown(tester.view.reset);

      late BuildContext host;
      await tester.pumpWidget(
        MaterialApp(
          theme: gfThemeData(Brightness.light),
          builder: (_, child) => Column(
            children: [
              // The development notice sits above the navigator.
              const SizedBox(height: 44),
              Expanded(child: child!),
            ],
          ),
          home: Builder(
            builder: (context) {
              host = context;
              return const Scaffold();
            },
          ),
        ),
      );
      final result = showGfAlertDialog<bool>(
        host,
        builder: (context) => GfAlertDialog(
          title: const Text('Report'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 64),
              TextField(maxLength: 300, maxLines: 3),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Submit'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byType(EditableText);
      await tester.enterText(field, 'Details');
      final before = tester.state<EditableTextState>(field);
      tester.view
        ..padding = const FakeViewPadding(right: 84)
        ..viewInsets = const FakeViewPadding(bottom: 230);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.state<EditableTextState>(field), same(before));
      expect(before.widget.focusNode.hasFocus, isTrue);
      expect(before.widget.controller.text, 'Details');
      final submit = find.byType(FilledButton);
      expect(submit.hitTestable(), findsOneWidget);
      expect(tester.getBottomRight(submit).dy, lessThanOrEqualTo(466 - 230));
      final viewport = find.ancestor(
        of: find.byType(TextField),
        matching: find.byType(SingleChildScrollView),
      );
      expect(tester.getSize(viewport).height, greaterThanOrEqualTo(72));
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(await result, isTrue);
    },
  );

  testWidgets('short stacked alerts let every action scroll into reach', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(678, 422)
      ..viewPadding = const FakeViewPadding(left: 84, bottom: 34)
      ..padding = const FakeViewPadding(left: 84)
      ..viewInsets = const FakeViewPadding(bottom: 230);
    addTearDown(tester.view.reset);
    late BuildContext host;
    await tester.pumpWidget(
      MaterialApp(
        theme: gfThemeData(Brightness.light),
        home: Builder(
          builder: (context) {
            host = context;
            return const Scaffold();
          },
        ),
      ),
    );
    final result = showGfAlertDialog<String>(
      host,
      builder: (context) => GfAlertDialog(
        content: const Text('Draft'),
        actions: [
          for (final label in ['Cancel', 'Discard', 'Save'])
            GfDialogAction(
              onPressed: () => Navigator.pop(context, label),
              child: Text(label),
            ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Draft').hitTestable(), findsOneWidget);
    expect(find.text('Save').hitTestable(), findsOneWidget);
    final cancel = find.text('Cancel');
    await tester.ensureVisible(cancel);
    await tester.pumpAndSettle();
    await tester.tap(cancel);
    await tester.pumpAndSettle();
    expect(await result, 'Cancel');
  });
}
