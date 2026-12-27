import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/report_content.dart';
import 'package:forum_app/src/user_blocks.dart';

import 'fixtures/folded_duo.dart';

class Tokens implements TokenStorage {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String value) async {}
  @override
  Future<void> clear() async {}
}

GfApiClient client() => GfApiClient(dio: Dio(), tokenStorage: Tokens());

class Reports extends PostRepository {
  Reports() : super(client());
  final sent = <Map<String, Object>>[];
  @override
  Future<bool> report({
    required String targetType,
    required int targetId,
    required String reason,
    required String note,
  }) async {
    sent.add({
      'targetType': targetType,
      'targetId': targetId,
      'reason': reason,
      'note': note,
    });
    return true;
  }
}

class Blocks extends UserRepository {
  Blocks() : super(client());
  bool blocked = false;
  final writes = <bool>[];
  @override
  Future<UserBlocksPayload> getUserBlocks() async => UserBlocksPayload(
    ownerId: 1,
    blocks: [
      if (blocked) const BlockedUserPayload(targetUserId: 2, username: 'alice'),
    ],
  );
  @override
  Future<void> setUserBlock(int targetUserId, bool value) async {
    writes.add(value);
    blocked = value;
  }
}

Widget app(Widget child) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);
void main() {
  testWidgets(
    'landscape reporting keeps the note and submit above the keyboard',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = duoCoverLandscapeNoticeSize
        ..viewPadding = const FakeViewPadding(left: 84, bottom: 34)
        ..padding = const FakeViewPadding(left: 84, bottom: 34);
      addTearDown(tester.view.reset);
      final repository = Reports();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [postRepositoryProvider.overrideWithValue(repository)],
          child: app(
            Builder(
              builder: (context) => Center(
                child: TextButton(
                  onPressed: () => showContentReport(
                    context,
                    targetType: 'chat_message',
                    targetId: 12,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'First line\nSecond line');
      tester.view
        ..padding = const FakeViewPadding(left: 84)
        ..viewInsets = const FakeViewPadding(bottom: 230);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final input = tester.state<EditableTextState>(find.byType(EditableText));
      expect(input.widget.focusNode.hasFocus, isTrue);
      final caret = input.renderEditable;
      final cursor = caret.getLocalRectForCaret(
        input.widget.controller.selection.extent,
      );
      final point = caret.localToGlobal(cursor.center);
      final send = find.widgetWithText(FilledButton, 'Submit');
      final viewport = find.ancestor(
        of: find.byType(TextField),
        matching: find.byType(SingleChildScrollView),
      );
      expect(tester.getRect(viewport).contains(point), isTrue);
      expect(point.dx, greaterThan(84));
      final action = tester.getRect(send);
      // The action strip may move beside the form. It must never cover the
      // input viewport or trap the caret behind the keyboard.
      expect(tester.getRect(viewport).overlaps(action), isFalse);
      expect(point.dy, lessThan(192));
      expect(tester.getBottomRight(send).dy, lessThanOrEqualTo(192));
      expect(send.hitTestable(), findsOneWidget);
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(repository.sent.single['note'], 'First line\nSecond line');
    },
  );

  for (final target in ['post', 'chat_message']) {
    testWidgets('$target sends a valid reason and preserves the explanation', (
      tester,
    ) async {
      final repository = Reports();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [postRepositoryProvider.overrideWithValue(repository)],
          child: app(
            Builder(
              builder: (context) => TextButton(
                onPressed: () => showContentReport(
                  context,
                  targetType: target,
                  targetId: 12,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      if (target == 'chat_message') {
        expect(find.textContaining('rest of the conversation'), findsOneWidget);
      }
      await tester.enterText(find.byType(TextField), '这条消息持续骚扰我');
      await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
      await tester.pumpAndSettle();
      expect(repository.sent, [
        {
          'targetType': target,
          'targetId': 12,
          'reason': 'abuse',
          'note': '这条消息持续骚扰我',
        },
      ]);
    });
  }
  testWidgets('blocking requires confirmation and can be reversed', (
    tester,
  ) async {
    final repository = Blocks();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProvider.overrideWith(
            (ref) async => const CurrentUser(id: 1, username: 'owner'),
          ),
          userRepositoryProvider.overrideWithValue(repository),
        ],
        child: app(const UserBlockButton(userId: 2)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Block user'));
    await tester.pumpAndSettle();
    expect(repository.writes, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Block user'));
    await tester.pumpAndSettle();
    expect(repository.writes, [true]);
    await tester.tap(find.byTooltip('Unblock user'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Unblock user'));
    await tester.pumpAndSettle();
    expect(repository.writes, [true, false]);
  });
}
