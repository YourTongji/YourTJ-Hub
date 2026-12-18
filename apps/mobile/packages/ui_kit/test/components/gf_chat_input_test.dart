import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

import '../helpers.dart';

void main() {
  testWidgets(
    'iOS waits for marked text to commit, including shortcuts and a stale tap',
    (tester) async {
      final controller = TextEditingController(text: '你好');
      addTearDown(controller.dispose);
      final sent = <String>[];
      await tester.pumpWidget(
        gfApp(GfChatInput(controller: controller, onSend: sent.add)),
      );
      await tester.showKeyboard(find.byType(TextField));
      await tester.pump();
      final send = find.byKey(const Key('chat-send'));
      final before = tester.widget<IconButton>(send).onPressed!;
      const marked = TextEditingValue(
        text: '你好pengyou',
        selection: TextSelection.collapsed(offset: 9),
        composing: TextRange(start: 2, end: 9),
      );
      tester.testTextInput.updateEditingValue(marked);
      before();
      await tester.pump();
      expect(sent, isEmpty);
      expect(tester.widget<IconButton>(send).onPressed, isNull);
      for (final modifier in [
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.controlLeft,
      ]) {
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(modifier);
        await tester.pump();
        expect(sent, isEmpty);
        expect(controller.value, marked);
      }
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '你好朋友',
          selection: TextSelection.collapsed(offset: 4),
        ),
      );
      await tester.pump();
      expect(sent, isEmpty, reason: 'committing a candidate never auto-sends');
      await tester.tap(send);
      await tester.pump();
      expect(sent, ['你好朋友']);
      expect(controller.text, isEmpty);
      await tester.enterText(find.byType(TextField), 'hello 123');
      await tester.pump();
      await tester.tap(send);
      expect(sent, ['你好朋友', 'hello 123']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'Android predictive composing text remains sendable',
    (tester) async {
      final sent = <String>[];
      final controller = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'hello',
          selection: TextSelection.collapsed(offset: 5),
          composing: TextRange(start: 0, end: 5),
        ),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        gfApp(GfChatInput(controller: controller, onSend: sent.add)),
      );
      await tester.tap(find.byKey(const Key('chat-send')));
      expect(sent, ['hello']);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'external reply focus closes accessories and stays caller owned',
    (tester) async {
      final focus = FocusNode();
      await tester.pumpWidget(
        gfApp(GfChatInput(focusNode: focus, onSend: (_) {})),
      );
      await tester.tap(find.byTooltip('Emoji'));
      await tester.pumpAndSettle();
      expect(find.text('😀'), findsOneWidget);
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('😀'), findsNothing);
      expect(focus.hasFocus, isTrue);
      await tester.pumpWidget(const SizedBox());
      focus.addListener(() {});
      focus.dispose();
    },
  );

  testWidgets('sticker search keyboard keeps draft and send control visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 500);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = TextEditingController(
      text: 'long draft with two stickers',
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      gfApp(
        Column(
          children: [
            const Expanded(child: SizedBox()),
            GfChatInput(
              controller: controller,
              onSend: (_) {},
              previewBuilder: (_) =>
                  const SizedBox(height: 96, child: Text('Preview')),
              accessoryBuilder: (insert) => Column(
                children: [
                  const TextField(key: Key('sticker-search')),
                  Expanded(
                    child: SingleChildScrollView(
                      child: TextButton(
                        onPressed: () => insert('[:sticker:smile:]'),
                        child: const Text('Smile'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.byTooltip('Emoji'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('sticker-search')), 'Smile');
    tester.view.viewInsets = const FakeViewPadding(bottom: 180);
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('chat-input-surface')).hitTestable(),
      findsOneWidget,
    );
    expect(find.byKey(const Key('chat-send')).hitTestable(), findsOneWidget);
    expect(find.byKey(const Key('sticker-search')), findsOneWidget);
  });

  testWidgets('caller can retain the submitted text until acknowledgement', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'pending');
    addTearDown(controller.dispose);
    final sent = <String>[];
    await tester.pumpWidget(
      gfApp(
        GfChatInput(
          controller: controller,
          clearOnSend: false,
          onSend: sent.add,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Send'));
    expect(sent, ['pending']);
    expect(controller.text, 'pending');
  });

  testWidgets('replacement text discards the old selected range', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'old selection');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      gfApp(GfChatInput(controller: controller, onSend: (_) {})),
    );
    controller.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
    controller.text = 'new draft';
    await tester.tap(find.byTooltip('Emoji'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('😀'));
    expect(controller.text, 'new draft😀');
  });

  testWidgets('pointer-opened emoji panel handles hardware Escape', (
    tester,
  ) async {
    await tester.pumpWidget(gfApp(GfChatInput(onSend: (_) {})));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.tap(find.byTooltip('Emoji'));
    await tester.pumpAndSettle();
    expect(find.text('😀'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('😀'), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('send keeps a new draft installed by the accepting callback', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'first');
    addTearDown(controller.dispose);
    final sent = <String>[];
    await tester.pumpWidget(
      gfApp(
        GfChatInput(
          controller: controller,
          onSend: (text) {
            sent.add(text);
            controller.text = 'next draft';
          },
        ),
      ),
    );
    await tester.tap(find.byTooltip('Send'));
    expect(sent, ['first']);
    expect(controller.text, 'next draft');
  });

  testWidgets(
    'composer accepts replacement controller and preserves IME text',
    (tester) async {
      final first = TextEditingController(text: 'old');
      final next = TextEditingController.fromValue(
        const TextEditingValue(
          text: '输入内容',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 2),
        ),
      );
      addTearDown(first.dispose);
      addTearDown(next.dispose);
      await tester.pumpWidget(
        gfApp(GfChatInput(controller: first, onSend: (_) {})),
      );
      await tester.pumpWidget(
        gfApp(GfChatInput(controller: next, onSend: (_) {})),
      );
      await tester.tap(find.byTooltip('Emoji'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('😀'));
      expect(next.text, '输入😀内容');
      expect(first.text, 'old');
      expect(next.value.composing, TextRange.empty);
    },
  );

  testWidgets(
    'emoji controls fit short narrow windows and have touch targets',
    (tester) async {
      tester.view.physicalSize = const Size(320, 500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        gfApp(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 500),
              textScaler: TextScaler.linear(2),
            ),
            child: GfChatInput(onSend: (_) {}),
          ),
        ),
      );
      final toggle = find.byTooltip('Emoji');
      expect(tester.getSize(toggle).shortestSide, greaterThanOrEqualTo(44));
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final emojiButton = find.widgetWithText(TextButton, '😀');
      expect(
        tester.getSize(emojiButton).shortestSide,
        greaterThanOrEqualTo(44),
      );
    },
  );

  testWidgets('emoji replaces selected text and leaves caret after insertion', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'hello world');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      gfApp(GfChatInput(controller: controller, onSend: (_) {})),
    );
    controller.selection = const TextSelection(baseOffset: 6, extentOffset: 11);
    await tester.tap(find.byTooltip('Emoji'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('😀'));
    expect(controller.text, 'hello 😀');
    expect(controller.selection, const TextSelection.collapsed(offset: 8));
    await tester.tap(find.text('👍'));
    expect(controller.text, 'hello 😀👍');
    expect(controller.selection, const TextSelection.collapsed(offset: 10));
  });

  testWidgets(
    'emoji panel releases text focus and keyboard toggle restores it',
    (tester) async {
      await tester.pumpWidget(gfApp(GfChatInput(onSend: (_) {})));
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.tap(find.byTooltip('Emoji'));
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tap(find.byTooltip('Keyboard'));
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      expect(find.text('😀'), findsNothing);
    },
  );

  testWidgets('sticker panel keeps the composer multiline', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      gfApp(
        GfChatInput(
          controller: controller,
          onSend: (_) {},
          accessoryBuilder: (insert) => TextButton(
            key: const Key('insert-sticker'),
            onPressed: () => insert('[:sticker:smile:]'),
            child: const Text('Smile'),
          ),
        ),
      ),
    );
    TextField field() => tester.widget<TextField>(find.byType(TextField));
    expect(field().minLines, 1);
    expect(field().maxLines, 4);

    await tester.tap(find.byTooltip('Emoji'));
    await tester.pumpAndSettle();
    expect(
      field().maxLines,
      4,
      reason: 'the accessory owns focus and height, never input semantics',
    );
    await tester.tap(find.byKey(const Key('insert-sticker')));
    await tester.pumpAndSettle();
    expect(controller.text, '[:sticker:smile:]');

    // Returning to the keyboard accepts a newline right after the sticker.
    await tester.tap(find.byTooltip('Keyboard'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      '${controller.text}\nsecond line',
    );
    await tester.pumpAndSettle();
    expect(controller.text, '[:sticker:smile:]\nsecond line');
    expect(field().maxLines, 4);
  });

  testWidgets('deleting a sticker does not leave a single-line composer', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      gfApp(
        GfChatInput(
          controller: controller,
          onSend: (_) {},
          accessoryBuilder: (insert) => TextButton(
            key: const Key('insert-sticker'),
            onPressed: () => insert('[:sticker:smile:]'),
            child: const Text('Smile'),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Emoji'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('insert-sticker')));
    await tester.pumpAndSettle();
    expect(controller.text, '[:sticker:smile:]');

    // Deleting the sticker must not require leaving the panel to restore
    // multiline input.
    controller.clear();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).maxLines, 4);

    await tester.tap(find.byTooltip('Keyboard'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'first\nsecond');
    await tester.pumpAndSettle();
    expect(controller.text, 'first\nsecond');
  });

  testWidgets('disabled composer cannot change text with emoji', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'draft');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      gfApp(
        GfChatInput(controller: controller, enabled: false, onSend: (_) {}),
      ),
    );
    await tester.tap(find.byTooltip('Emoji'));
    await tester.pumpAndSettle();
    expect(find.text('😀'), findsNothing);
    expect(controller.text, 'draft');
  });

  testWidgets('chat uses one capsule with independent 44 pixel controls', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      gfApp(
        SizedBox(
          width: 360,
          child: GfChatInput(
            controller: controller,
            hintText: 'Message',
            onAttach: () {},
            attachLabel: 'Attach',
            onSend: (_) {},
          ),
        ),
      ),
    );
    final surface = tester.widget<AnimatedContainer>(
      find.byKey(const Key('chat-input-surface')),
    );
    expect(
      (surface.decoration! as BoxDecoration).borderRadius,
      BorderRadius.circular(GfRadius.xl),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.minLines, 1);
    expect(field.maxLines, 4);
    expect(field.decoration!.filled, isFalse);
    final originalHeight = tester
        .getSize(find.byKey(const Key('chat-input-surface')))
        .height;
    for (final label in ['Attach', 'Emoji', 'Send']) {
      expect(tester.getSize(find.byTooltip(label)), const Size(44, 44));
    }
    expect(tester.getRect(find.byType(TextField)).width, greaterThan(150));
    expect(
      tester.widget<IconButton>(find.byKey(const Key('chat-send'))).onPressed,
      isNull,
    );
    await tester.enterText(
      find.byType(TextField),
      'first line\nsecond line\nthird line',
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byKey(const Key('chat-input-surface'))).height,
      greaterThan(originalHeight),
    );
    expect(
      tester.widget<IconButton>(find.byKey(const Key('chat-send'))).onPressed,
      isNotNull,
    );
    expect(controller.text, contains('second line'));
  });

  testWidgets('all chat controls fit 320 pixels with enlarged text', (
    tester,
  ) async {
    await forEachBrightness(tester, (tester, brightness) async {
      await tester.pumpWidget(
        gfApp(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 500),
              textScaler: TextScaler.linear(2),
            ),
            child: SizedBox(
              width: 320,
              child: GfChatInput(
                onAttach: () {},
                attachLabel: 'Bild hinzufügen',
                sendLabel: 'Nachricht senden',
                onSend: (_) {},
              ),
            ),
          ),
          brightness: brightness,
        ),
      );
      await tester.enterText(find.byType(TextField), 'A large text draft');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final composer = tester.getRect(find.byType(GfChatInput));
      for (final key in ['chat-attach', 'chat-accessory-toggle', 'chat-send']) {
        final rect = tester.getRect(find.byKey(Key(key)));
        expect(rect.width, 44);
        expect(rect.height, 44);
        expect(composer.contains(rect.center), isTrue);
      }
    });
  });
}
