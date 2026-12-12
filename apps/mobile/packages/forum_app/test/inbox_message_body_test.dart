import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/widgets/inbox_message_body.dart';

void main() {
  testWidgets('official letter cards and the fallback stay usable at 375px', (
    tester,
  ) async {
    final data =
        jsonDecode(
              File(
                '../../../../packages/api-contract/fixtures/inbox-message-preview.json',
              ).readAsStringSync(),
            )['result']
            as Map<String, dynamic>;
    // Exercise just the block renderer. Do not fetch the fixture's image.
    data['bodyMarkdown'] = '';
    (data['blocks'] as List).add({
      'type': 'future',
      'payload': {'html': 'do not display'},
    });
    final actions = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 375,
              child: InboxMessageBody(
                message: InboxMessageView.fromJson(data),
                attachmentNames: const {'welcome': '校园纪念章'},
                onAction: actions.add,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('校园纪念章'), findsOneWidget);
    expect(find.text('welcome_2026'), findsOneWidget);
    expect(find.text('此版本暂不支持显示这部分内容。'), findsOneWidget);
    expect(find.text('do not display'), findsNothing);
    expect(actions, isEmpty);
    await tester.tap(find.text('查看指南'));
    expect(actions, ['/topics/12']);
    expect(tester.takeException(), isNull);
  });
}
