import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_quill/flutter_quill.dart' show QuillEditor;
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/asset_url.dart';
import 'package:forum_app/src/pages/courses/review_form_sheet.dart';
import 'package:ui_kit/ui_kit.dart';

import 'pages_smoke_test.dart' show MemoryTokenStorage;

void main() {
  Future<BuildContext> pumpSheet(
    WidgetTester tester, {
    required Size size,
    required double textScale,
    List<Override> overrides = const <Override>[],
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    late BuildContext page;
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                page = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );
    showGfBottomSheet<void>(
      page,
      height: 600,
      keyboardAware: true,
      builder: (_) => CourseReviewFormSheet(
        pageContext: page,
        offerings: const <CourseOfferingPayload>[],
        repository: CourseRepository(
          GfApiClient(
            dio: Dio(),
            tokenStorage: MemoryTokenStorage(),
            baseUrl: 'http://fake.local',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return page;
  }

  for (final (pro, scale) in [
    (false, 1.0),
    (true, 1.0),
    (true, 2.0),
    (false, 2.0),
  ]) {
    testWidgets(
      'landscape review keeps the writing area and actions above the keyboard pro=$pro scale=$scale',
      (tester) async {
        final size = pro ? const Size(874, 402) : const Size(678, 422);
        final safe = pro
            ? const FakeViewPadding(left: 62, right: 62, bottom: 20)
            : const FakeViewPadding(right: 84, bottom: 34);
        tester.view
          ..padding = safe
          ..viewPadding = safe;
        await pumpSheet(tester, size: size, textScale: scale);
        final editor = find.byType(QuillEditor);
        final l10n = AppLocalizations.of(tester.element(editor));
        final state = tester.state(editor);
        final before = tester.widget<QuillEditor>(editor);
        before.focusNode.requestFocus();
        before.controller.replaceText(
          0,
          0,
          '分享经验',
          const TextSelection.collapsed(offset: 4),
        );
        await tester.pumpAndSettle();
        final inset = pro ? 224.0 : 230.0;
        for (final height in [
          for (double h = 12; h < inset; h += 8) h,
          inset,
        ]) {
          tester.view
            ..padding = FakeViewPadding(left: safe.left, right: safe.right)
            ..viewInsets = FakeViewPadding(bottom: height);
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull);
          expect(tester.state(editor), same(state));
          final after = tester.widget<QuillEditor>(editor);
          expect(after.focusNode.hasFocus, isTrue);
          expect(after.controller.document.toPlainText(), contains('分享经验'));
          expect(after.controller.selection.extentOffset, 4);
          final box = tester.getRect(editor);
          expect(
            box.height,
            greaterThanOrEqualTo(44),
            reason: 'keyboard $height at $box',
          );
          expect(box.bottom, lessThanOrEqualTo(size.height - height));
          expect(find.text(l10n.commonCancel).hitTestable(), findsOneWidget);
          expect(find.text(l10n.reviewSubmit).hitTestable(), findsOneWidget);
          expect(
            find.byTooltip(l10n.commonHideKeyboard).hitTestable(),
            findsOneWidget,
          );
        }
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(l10n.commonHideKeyboard));
        tester.view
          ..viewInsets = FakeViewPadding.zero
          ..padding = safe;
        await tester.pumpAndSettle();
        expect(find.text('匿名发布').hitTestable(), findsOneWidget);
        expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
        expect(tester.state(editor), same(state));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  }

  testWidgets('anonymous identity shows the full label at 320dp/200%', (
    tester,
  ) async {
    await pumpSheet(tester, size: const Size(320, 568), textScale: 2);

    // 主文案与说明分行完整展示，不再被截成「匿名发布（…」。
    expect(find.text('匿名发布'), findsOneWidget);
    expect(find.text('对公众隐藏身份'), findsOneWidget);
    expect(
      tester.renderObject<RenderParagraph>(find.text('匿名发布')).didExceedMaxLines,
      isFalse,
    );
    expect(
      tester
          .renderObject<RenderParagraph>(find.text('对公众隐藏身份'))
          .didExceedMaxLines,
      isFalse,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('non-anonymous identity previews the publisher avatar and name', (
    tester,
  ) async {
    await pumpSheet(
      tester,
      size: const Size(390, 844),
      textScale: 1,
      overrides: <Override>[
        reviewPublisherProvider.overrideWith(
          (ref) => (name: '张三', avatarUrl: '/static/pic/9.webp'),
        ),
      ],
    );

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('以 张三 发布'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is GfNetworkImage &&
            widget.url == resolveApiAssetUrl('/static/pic/9.webp'),
      ),
      findsOneWidget,
    );
    expect(find.text('对公众隐藏身份'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('compact identity keeps the primary label at 200% keyboard', (
    tester,
  ) async {
    await pumpSheet(tester, size: const Size(320, 568), textScale: 2);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();

    // 键盘把面板压到 360 以下时退回单行横向滚动：主文案仍完整存在。
    expect(find.text('匿名发布'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
