import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/private_notes.dart';
import 'package:forum_app/src/report_content.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/folded_duo.dart';

void main() {
  for (final (kind, title) in const [
    ('note', '私有备注'),
    ('post', '举报内容'),
    ('chat_message', '举报私信'),
  ]) {
    testWidgets(
      'short keyboards show the $kind context, field and counter together',
      (tester) async {
        final note = kind == 'note';
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = duoCoverLandscapeNoticeSize
          ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
          ..padding = const FakeViewPadding(right: 84, bottom: 34);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              locale: const Locale('zh'),
              theme: gfThemeData(Brightness.light),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              // In portrait the dev notice uses 44 points above the
              // navigator. Its MediaQuery still describes the native window.
              builder: (context, child) => Padding(
                padding: EdgeInsets.only(
                  top: MediaQuery.orientationOf(context) == Orientation.portrait
                      ? 44 + MediaQuery.paddingOf(context).top
                      : 0,
                ),
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: child!,
                ),
              ),
              home: Scaffold(
                body: note
                    ? const PrivateNotesScope(
                        ownerId: 1,
                        notes: {},
                        child: PrivateNoteButton(userId: 2, username: 'alice'),
                      )
                    : Builder(
                        builder: (context) => TextButton(
                          onPressed: () => showContentReport(
                            context,
                            targetType: kind,
                            targetId: 12,
                          ),
                          child: const Text('Open'),
                        ),
                      ),
              ),
            ),
          ),
        );
        await tester.tap(
          note ? find.byType(PrivateNoteButton) : find.text('Open'),
        );
        await tester.pumpAndSettle();
        final field = find.byType(TextField);
        // No field should need a programmatic scroll just to start
        // typing with the development row on a landscape 18 Pro.
        tester.view
          ..physicalSize = const Size(874, 358)
          ..viewPadding = const FakeViewPadding(left: 62, right: 62, bottom: 20)
          ..padding = const FakeViewPadding(left: 62, right: 62, bottom: 20);
        await tester.pumpAndSettle();
        expect(field.hitTestable(), findsOneWidget);
        final initial = tester.getRect(
          find
              .ancestor(of: field, matching: find.byType(SingleChildScrollView))
              .first,
        );
        expect(
          tester.getBottomRight(field).dy,
          lessThanOrEqualTo(initial.bottom + .1),
        );
        await tester.enterText(field, '测试文字');
        final editor = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        // The narrow cover stacks actions below the form. Landscape
        // moves them beside it, then folding back restores the stack.
        const duo = FakeViewPadding(right: 84, bottom: 34);
        const pro = FakeViewPadding(left: 62, right: 62, bottom: 20);
        for (final (size, safe, inset) in const [
          (duoCoverSize, duo, 304.0),
          // A few points less content width also covers the extra line
          // produced by the iOS system font on the Duo cover.
          (Size(375, 678), FakeViewPadding(bottom: 34), 304.0),
          (duoCoverLandscapeNoticeSize, duo, 230.0),
          (Size(874, 402), pro, 224.0),
          (Size(402, 874), FakeViewPadding(top: 62, bottom: 34), 328.0),
          (duoCoverSize, duo, 304.0),
        ]) {
          tester.view
            ..physicalSize = size
            ..viewPadding = safe
            ..padding = FakeViewPadding(
              left: safe.left,
              top: safe.top,
              right: safe.right,
            )
            ..viewInsets = FakeViewPadding(bottom: inset);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(
            tester.state<EditableTextState>(find.byType(EditableText)),
            same(editor),
          );
          expect(editor.widget.focusNode.hasFocus, isTrue);
          for (final node in [
            find.text(title).first,
            if (note)
              find.textContaining('仅自己可见')
            else
              find.byType(GfDropdownButtonFormField<String>),
            if (kind == 'chat_message') find.textContaining('提交后，站点管理员'),
            find.text(note ? '4/64' : '4/300'),
            field,
            find.text('取消'),
          ]) {
            final scroll = find
                .ancestor(
                  of: node,
                  matching: find.byType(SingleChildScrollView),
                )
                .first;
            final item = tester.getRect(node);
            final area = tester.getRect(scroll);
            expect(area.bottom, lessThanOrEqualTo(size.height - inset));
            expect(area.right, lessThanOrEqualTo(size.width - safe.right));
            expect(
              item.top,
              greaterThanOrEqualTo(area.top - .1),
              reason: '$node in $area on $size',
            );
            expect(
              item.bottom,
              lessThanOrEqualTo(area.bottom + .1),
              reason: '$node in $area on $size',
            );
          }
        }
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        expect(field, findsNothing);
      },
    );
  }
}
