import 'dart:async';

import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:forum_app/src/widgets/stickers/sticker_card.dart';
import 'package:forum_app/src/widgets/stickers/sticker_image.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown_widget/markdown_widget.dart';
import 'package:ui_kit/ui_kit.dart';

import 'package:core/core.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/link_navigation.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/reading_preferences.dart';
import 'package:forum_app/src/widgets/rich_content/gf_code_block.dart';
import 'package:forum_app/src/widgets/rich_content/gf_math.dart';
import 'package:forum_app/src/widgets/rich_content/gf_table.dart';
import 'package:forum_app/src/widgets/markdown_view.dart';

/// 内存版 TokenStorage(贴纸库 fake 的离线 client 用)。
class _MemoryTokenStorage implements TokenStorage {
  String? _token;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}

/// 固定返回 smile 表情的贴纸库替身(不发真实网络)。
class _FakeStickerRepository extends StickerRepository {
  _FakeStickerRepository()
    : super(
        GfApiClient(
          dio: Dio(BaseOptions(baseUrl: 'http://test')),
          tokenStorage: _MemoryTokenStorage(),
        ),
      );

  @override
  Future<List<StickerItemPayload>> list() async => const <StickerItemPayload>[
    StickerItemPayload(name: 'smile', url: '/file/img/stickers/smile.png'),
  ];
  @override
  Future<List<StickerItemPayload>> resolve(List<String> names) async => [];
}

class _FakeLinkPreviewRepository extends LinkPreviewRepository {
  _FakeLinkPreviewRepository(this.previews, {this.response})
    : super(
        GfApiClient(
          dio: Dio(BaseOptions(baseUrl: 'http://test')),
          tokenStorage: _MemoryTokenStorage(),
        ),
      );

  final List<LinkPreviewPayload> previews;
  final Completer<List<LinkPreviewPayload>>? response;
  List<String>? requestedUrls;

  @override
  Future<List<LinkPreviewPayload>> resolve(List<String> urls) async {
    requestedUrls = List<String>.of(urls);
    return response?.future ?? previews;
  }
}

Widget _wrap(Widget child) => MaterialApp(
  theme: gfThemeData(Brightness.light),
  home: Scaffold(body: Column(children: [child])),
);

Offset _textOffsetToPosition(RenderParagraph paragraph, int offset) {
  const caret = Rect.fromLTWH(0, 0, 2, 20);
  final localOffset =
      paragraph.getOffsetForCaret(TextPosition(offset: offset), caret) +
      Offset(0, paragraph.preferredLineHeight);
  return paragraph.localToGlobal(localOffset) + const Offset(0, -2);
}

RenderParagraph _paragraphContaining(WidgetTester tester, String text) {
  final richText = find.byWidgetPredicate(
    (widget) =>
        widget is RichText &&
        widget.text.toPlainText(includePlaceholders: false).contains(text),
  );
  return tester.renderObject<RenderParagraph>(richText.first);
}

bool _isTwemojiAsset(Widget widget) {
  if (widget is! Image) return false;
  final image = widget.image;
  final provider = image is ResizeImage ? image.imageProvider : image;
  return provider is AssetImage &&
      provider.package == 'ui_kit' &&
      provider.assetName.contains('twemoji-public/twemoji/72x72/');
}

/// Flattens every [TextSpan] of a rendered rich text so style assertions can
/// look at the actual token spans instead of the outer wrapper.
List<TextSpan> _textSpans(InlineSpan span) {
  final spans = <TextSpan>[];
  void walk(InlineSpan node) {
    if (node is! TextSpan) return;
    spans.add(node);
    for (final child in node.children ?? const <InlineSpan>[]) {
      walk(child);
    }
  }

  walk(span);
  return spans;
}

TapGestureRecognizer? _linkRecognizer(InlineSpan span) {
  if (span is TextSpan && span.recognizer is TapGestureRecognizer) {
    return span.recognizer! as TapGestureRecognizer;
  }
  if (span is! TextSpan) return null;
  for (final InlineSpan child in span.children ?? const <InlineSpan>[]) {
    final TapGestureRecognizer? recognizer = _linkRecognizer(child);
    if (recognizer != null) return recognizer;
  }
  return null;
}

// The photo is painted inside a framed tap target. The image itself
// may be a loading placeholder that never receives pointer events.
Finder _photoAction(Finder photo) => find
    .ancestor(
      of: find.ancestor(of: photo, matching: find.byType(GfNetworkImage)),
      matching: find.byType(GestureDetector),
    )
    .first
    .hitTestable();

void main() {
  testWidgets('nested lists keep a readable line at double text size', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        child: _wrap(
          const GfMarkdownView(
            data:
                '- a\n  - b\n    - 深层项目保持足够的阅读宽度\n\n'
                '10. 有序项目\n11. 另一项',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final nested = _paragraphContaining(tester, '深层项目');
    final left = nested.localToGlobal(Offset.zero).dx;
    expect(left, closeTo(3 * GfRichContentTypography.listIndentFor(2), 1));
    expect(nested.constraints.maxWidth, greaterThanOrEqualTo(272));
    final number = _paragraphContaining(tester, '10.');
    final line = _paragraphContaining(tester, '有序项目');
    expect(
      number.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 3),
      ),
      hasLength(1),
    );
    expect(line.localToGlobal(Offset.zero).dx, closeTo(24, 1));
    final paintedWidth =
        number.localToGlobal(Offset(number.size.width, 0)).dx -
        number.localToGlobal(Offset.zero).dx;
    expect(paintedWidth, greaterThanOrEqualTo(19));
    expect(
      number.localToGlobal(Offset(number.size.width, 0)).dx,
      lessThan(line.localToGlobal(Offset.zero).dx),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('stickers sit on the text line at a multiple of its size', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final library = StickerLibrary(_FakeStickerRepository());
    addTearDown(library.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [stickerLibraryProvider.overrideWithValue(library)],
        child: _wrap(
          const GfMarkdownView(
            data:
                '## 标题 [:sticker:smile:]\n\n'
                '> 看看这些表情 [:sticker:smile:][:sticker:smile:][:sticker:smile:]',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final stickers = find.byType(StickerImage);
    expect(stickers, findsNWidgets(4));
    final boxes = [
      for (final element in stickers.evaluate())
        tester.getRect(find.byWidget(element.widget)),
    ];
    // Headings scale their sticker with the heading text.
    expect(boxes.first.height, greaterThan(boxes[1].height));
    final quoted = boxes.skip(1).toList();
    final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
      find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText().contains('看看这些表情'),
      ),
    );
    final TextBox glyph = paragraph
        .getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 2),
        )
        .first;
    final double textCenter = paragraph
        .localToGlobal(Offset(0, (glyph.top + glyph.bottom) / 2))
        .dy;
    for (final box in quoted) {
      // Global rects carry rounding from the line offset.
      expect(
        box.height,
        moreOrLessEquals(
          GfRichContentTypography.readingBodySize * StickerImage.inlineScale,
        ),
      );
      // One line with the text, centred on it.
      expect(box.top, quoted.first.top);
      expect((box.center.dy - textCenter).abs(), lessThan(2));
      expect(box.left, greaterThanOrEqualTo(0));
      expect(box.right, lessThanOrEqualTo(320));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('extra blank lines render capped empty lines', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final library = StickerLibrary(_FakeStickerRepository());
    addTearDown(library.dispose);
    Future<double> gap(String data) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [stickerLibraryProvider.overrideWithValue(library)],
          child: _wrap(GfMarkdownView(key: ValueKey<String>(data), data: data)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('GFBLANKLINE'), findsNothing);
      return tester.getTopLeft(find.text('乙')).dy -
          tester.getBottomLeft(find.text('甲')).dy;
    }

    final double paragraph = await gap('甲\n\n乙');
    final double oneLine = await gap('甲\n\n\n乙') - paragraph;
    final double lineHeight = tester
        .renderObject<RenderParagraph>(find.text('甲'))
        .preferredLineHeight;
    // One empty line is a body line plus the paragraph rhythm around it.
    expect(oneLine, moreOrLessEquals(lineHeight + paragraph, epsilon: 1));
    expect(
      await gap('甲\n\n\n\n\n\n\n\n\n乙') - paragraph,
      moreOrLessEquals(oneLine * maxRenderedBlankLines, epsilon: 1),
    );
    // Blank lines inside code stay literal code.
    await gap('甲\n\n```\na\n\n\nb\n```\n\n乙');
    expect(find.byType(GfCodeBlock), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('sized images drop the height cap that plain images keep', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final library = StickerLibrary(_FakeStickerRepository());
    addTearDown(library.dispose);
    // A 1:6 portrait image: at half the body width it is far taller than the
    // min(360, 70vh) cap plain images keep.
    final tall = MemoryImage(
      Uint8List.fromList(img.encodePng(img.Image(width: 10, height: 60))),
    );
    Future<double> height(String data) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [stickerLibraryProvider.overrideWithValue(library)],
          child: GfMediaScope(
            identity: 'tall-image-test',
            factory:
                (
                  url, {
                  int? width,
                  int? height,
                  Set<String>? allowedOrigins,
                  ResizeImagePolicy policy = ResizeImagePolicy.exact,
                }) => tall,
            child: _wrap(
              SingleChildScrollView(
                child: GfMarkdownView(key: ValueKey<String>(data), data: data),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(tall, tester.element(find.byType(GfMarkdownView))),
      );
      await tester.pump();
      await tester.pump();
      return tester
          .getSize(
            find
                .ancestor(
                  of: find.byType(GfNetworkImage),
                  matching: find.byType(Container),
                )
                .first,
          )
          .height;
    }

    expect(
      await height('![a](https://img.test/a.png)'),
      lessThanOrEqualTo(360),
    );
    final double sized = await height('![a](https://img.test/a.png#w=50)');
    expect(sized, greaterThan(800));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('sized images follow their relative width and share a row', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final library = StickerLibrary(_FakeStickerRepository());
    addTearDown(library.dispose);
    Future<List<Rect>> images(String data) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [stickerLibraryProvider.overrideWithValue(library)],
          child: _wrap(GfMarkdownView(key: ValueKey<String>(data), data: data)),
        ),
      );
      await tester.pump();
      // The bordered frame around each image (ConstrainedBox > Container).
      final frames = find.ancestor(
        of: find.byType(GfNetworkImage),
        matching: find.byType(Container),
      );
      return frames
          .evaluate()
          .map((e) => tester.getRect(find.byWidget(e.widget)))
          .toList();
    }

    final pair = await images(
      '![a](https://img.test/a.png#w=50) ![b](https://img.test/b.png#w=50)',
    );
    final double body = tester.getSize(find.byType(GfMarkdownView)).width;
    expect(pair, hasLength(2));
    // Two halves sit on one line with an 8px gutter, like the web flex row.
    expect(pair[0].top, pair[1].top);
    expect(pair[0].width, moreOrLessEquals(body / 2 - 8, epsilon: 0.5));
    expect(pair[1].left - pair[0].right, moreOrLessEquals(8, epsilon: 0.5));

    // A lone quarter-width image never drops below the readable minimum.
    final quarter = await images('![a](https://img.test/a.png#w=25)');
    expect(quarter.single.width, imageMinRenderedWidth);
    expect(quarter.single.center.dx, moreOrLessEquals(body / 2, epsilon: 0.5));

    // Without a width fragment the image keeps the original inline layout.
    await images('![a](https://img.test/a.png)');
    expect(find.byType(Wrap), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('math renders like the web instead of raw delimiters', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final library = StickerLibrary(_FakeStickerRepository());
    addTearDown(library.dispose);
    Future<void> show(String data) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [stickerLibraryProvider.overrideWithValue(library)],
          child: _wrap(GfMarkdownView(key: ValueKey<String>(data), data: data)),
        ),
      );
      await tester.pump();
    }

    String plain() => tester
        .widgetList<RichText>(find.byType(RichText))
        .map((r) => r.text.toPlainText(includePlaceholders: false))
        .join('\n');

    // Inline math sits in the sentence; underscores and asterisks stay TeX.
    await show(r'速度 $v_1 * t_2$ 与 \(x^2\) 之和');
    expect(find.byType(Math), findsNWidgets(2));
    expect(plain(), contains('速度 '));
    expect(plain(), isNot(contains(r'$')));
    expect(plain(), isNot(contains('GFMATH')));

    // Display math fills its own line, environments KaTeX knows still render.
    await show(
      'before\n\n\$\$\\frac{a}{b}\$\$\n\n'
      r'\begin{align}a&=b\\c&=d\end{align}'
      '\n\nafter',
    );
    expect(find.byType(Math), findsNWidgets(2));
    final double body = tester.getSize(find.byType(GfMarkdownView)).width;
    expect(
      tester.getSize(find.byType(GfMath).first).width,
      moreOrLessEquals(body, epsilon: 0.5),
    );
    expect(plain(), isNot(contains(r'\begin')));

    // Code keeps the literal source; prices are not math.
    await show('`\$x\$` costs \$5 and \$10\n\n```\n\$\$y\$\$\n```');
    expect(find.byType(Math), findsNothing);
    expect(plain(), contains(r'$x$'));
    expect(plain(), contains(r'costs $5 and $10'));
    expect(find.textContaining(r'$$y$$', findRichText: true), findsOneWidget);

    // A fence info string that looks like math stays the author's text.
    await show('```\$x\$\ncode\n```');
    expect(
      tester.widget<GfCodeBlock>(find.byType(GfCodeBlock)).language,
      r'$x$',
    );
    expect(plain(), isNot(contains('GFMATH')));

    // Math inside a table cell lays out with the table's natural widths.
    await show('| a | b |\n|---|---|\n| \$x^2\$ | \$\\sqrt{y}\$ |');
    expect(find.byType(Math), findsNWidgets(2));

    // Unsupported TeX falls back to the original text instead of disappearing.
    await show(r'bad $\frac{a}$ end');
    expect(
      find.textContaining(r'$\frac{a}$', findRichText: true),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('server mention mapping opens native user page', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            body: GfMarkdownView(
              data: '😀 @alice_smith `@alice_smith`',
              mentions: [
                PostMention(
                  username: 'alice_smith',
                  userId: 42,
                  start: 3,
                  end: 15,
                ),
              ],
            ),
          ),
        ),
        GoRoute(
          path: '/u/:id',
          builder: (_, state) =>
              Scaffold(body: Text('profile ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: gfThemeData(Brightness.light),
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final links = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((text) => _linkRecognizer(text.text))
        .whereType<TapGestureRecognizer>()
        .toList();
    expect(links, hasLength(1));
    links.single.onTap!();
    await tester.pumpAndSettle();
    expect(find.text('profile 42'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets(
    'wide preview covers contain the image while phone thumbnails crop',
    (tester) async {
      for (final width in [320.0, 700.0]) {
        await tester.binding.setSurfaceSize(Size(width, 640));
        await tester.pumpWidget(
          ProviderScope(
            child: _wrap(
              const GfLinkPreviewCard(
                preview: LinkPreviewPayload(
                  requestedUrl: 'https://example.com',
                  kind: 'external',
                  status: 'ready',
                  url: 'https://example.com',
                  displayHost: 'example.com',
                  title: 'A wide image stays complete',
                  imageUrl: 'https://image.test/cover.png',
                ),
              ),
            ),
          ),
        );
        final cover = tester.widget<Image>(find.byType(Image).first);
        expect(cover.fit, width >= 640 ? BoxFit.contain : BoxFit.cover);
        await tester.pumpWidget(const SizedBox.shrink());
      }
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'standalone URL resolves once and renders a responsive preview card',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const String url = 'https://example.com/article';
      final repository = _FakeLinkPreviewRepository(const <LinkPreviewPayload>[
        LinkPreviewPayload(
          requestedUrl: url,
          kind: 'external',
          status: 'ready',
          url: url,
          displayHost: 'example.com',
          siteName: 'Example',
          title: 'Example title that remains readable on a narrow screen',
          description: 'A short description.',
        ),
      ]);

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            linkPreviewRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            theme: gfThemeData(Brightness.dark),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2),
              ),
              child: const Scaffold(body: GfMarkdownView(data: url)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.requestedUrls, <String>[url]);
      expect(find.textContaining('Example title'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );

  testWidgets(
    'campus cards localize fallback copy when the server sends no name',
    (tester) async {
      // 校园网卡片由服务端按部署配置本地渲染：配置没给名字时 title / description
      // 都为空，兜底文案必须由客户端 l10n 出（服务端不留任何中文）。修复前这里
      // 会走到 `preview.title!`，直接抛 null。
      const String url = 'https://agent.tongji.edu.cn/chat';
      final repository = _FakeLinkPreviewRepository(const <LinkPreviewPayload>[
        LinkPreviewPayload(
          requestedUrl: url,
          kind: 'external',
          status: 'ready',
          url: url,
          displayHost: 'agent.tongji.edu.cn',
          siteName: 'agent.tongji.edu.cn',
          campus: true,
        ),
      ]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            linkPreviewRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: GfMarkdownView(data: url)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.requestedUrls, <String>[url]);
      expect(find.text('校园网'), findsOneWidget);
      expect(find.text('需校园网络访问'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );

  testWidgets('configured campus names win over the localized fallback', (
    tester,
  ) async {
    const String url = 'https://1.tongji.edu.cn/';
    final repository = _FakeLinkPreviewRepository(const <LinkPreviewPayload>[
      LinkPreviewPayload(
        requestedUrl: url,
        kind: 'external',
        status: 'ready',
        url: url,
        displayHost: '1.tongji.edu.cn',
        siteName: '1.tongji.edu.cn',
        title: '同济大学教学管理系统',
        campus: true,
      ),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          linkPreviewRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: GfMarkdownView(data: url)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 服务端给了名字就用名字，客户端不得覆盖；描述仍补本地化提示。
    expect(find.text('同济大学教学管理系统'), findsOneWidget);
    expect(find.text('校园网'), findsNothing);
    expect(find.text('需校园网络访问'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('platform cards localize source, type badge and uploader', (
    tester,
  ) async {
    // 服务端只给平台标识与作者原文，展示名与称呼都由客户端按语言渲染（issue
    // #1201）。B 站卡片的来源行必须是本地化的「哔哩哔哩」，而不是由页面 og
    // 决定的文本；真实 host 仍保留，离开前能看到去哪。窄屏是最紧的一档：来源行
    // 要同时容纳平台名与类型徽标，溢出会直接让这条用例失败。
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const String url = 'https://www.bilibili.com/video/BV1B7411m7LV';
    final repository = _FakeLinkPreviewRepository(const <LinkPreviewPayload>[
      LinkPreviewPayload(
        requestedUrl: url,
        kind: 'external',
        status: 'ready',
        url: url,
        displayHost: 'www.bilibili.com',
        siteName: '哔哩哔哩',
        title: '四月番毒奶安利！四月看这八部动画就够了！！',
        description: '点个关注再走啦~',
        platform: 'bilibili',
        resourceType: 'video',
        author: '瓶子君152',
      ),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          linkPreviewRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: GfMarkdownView(data: url)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('哔哩哔哩'), findsOneWidget);
    expect(find.text('视频'), findsOneWidget);
    expect(find.text('UP主：瓶子君152'), findsOneWidget);
    expect(find.text('www.bilibili.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('apple music song cards label the artist, not an album', (
    tester,
  ) async {
    // 歌曲卡片列出艺术家，专辑名只作为描述行出现：歌曲不得被标成专辑
    // （issue #1201 AC-2）。
    const String url =
        'https://music.apple.com/cn/song/better-together/1440857786';
    final repository = _FakeLinkPreviewRepository(const <LinkPreviewPayload>[
      LinkPreviewPayload(
        requestedUrl: url,
        kind: 'external',
        status: 'ready',
        url: url,
        displayHost: 'music.apple.com',
        siteName: 'Apple Music - 网页播放器',
        title: 'Better Together',
        description: 'In Between Dreams (Bonus Track Version)',
        imageUrl: 'https://is1-ssl.mzstatic.com/image/thumb/x/600x600bb.jpg',
        platform: 'apple_music',
        resourceType: 'song',
        author: 'Jack Johnson',
      ),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          linkPreviewRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: GfMarkdownView(data: url)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 来源行按平台标识渲染，忽略页面自己的 og:site_name。
    expect(find.text('Apple Music'), findsOneWidget);
    expect(find.text('歌曲'), findsOneWidget);
    expect(find.text('艺术家：Jack Johnson'), findsOneWidget);
    expect(find.text('Apple Music - 网页播放器'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('generic cards keep the page source and add no platform chrome', (
    tester,
  ) async {
    const String url = 'https://example.com/article';
    final repository = _FakeLinkPreviewRepository(const <LinkPreviewPayload>[
      LinkPreviewPayload(
        requestedUrl: url,
        kind: 'external',
        status: 'ready',
        url: url,
        displayHost: 'example.com',
        siteName: 'Example',
        title: 'Example title',
      ),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          linkPreviewRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: GfMarkdownView(data: url)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Example'), findsOneWidget);
    expect(find.textContaining('UP主：'), findsNothing);
    expect(find.textContaining('艺术家：'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('failed preview keeps the original link readable', (
    tester,
  ) async {
    const String url = 'https://example.com/unavailable';
    final repository = _FakeLinkPreviewRepository(const <LinkPreviewPayload>[
      LinkPreviewPayload(
        requestedUrl: url,
        kind: 'external',
        status: 'unavailable',
      ),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          linkPreviewRepositoryProvider.overrideWithValue(repository),
        ],
        child: _wrap(const GfMarkdownView(data: url)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining(url), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('offscreen previews wait until they approach the viewport', (
    tester,
  ) async {
    const String url = 'https://example.com/deferred';
    final repository = _FakeLinkPreviewRepository(const <LinkPreviewPayload>[
      LinkPreviewPayload(
        requestedUrl: url,
        kind: 'external',
        status: 'ready',
        url: url,
        displayHost: 'example.com',
        title: 'Deferred preview',
      ),
    ]);
    final ScrollController controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          linkPreviewRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              controller: controller,
              child: const Column(
                children: <Widget>[
                  SizedBox(height: 1200),
                  GfMarkdownView(data: url),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(repository.requestedUrls, isNull);

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(repository.requestedUrls, <String>[url]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('ordinary external Markdown links use the confirmation dialog', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() async {
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      await tester.binding.setSurfaceSize(null);
    });
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: GfMarkdownView(data: '[Docs](https://example.com)'),
          ),
        ),
      ),
    );
    final RichText link = tester.widget<RichText>(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is RichText && widget.text.toPlainText().contains('Docs'),
      ),
    );
    _linkRecognizer(link.text)?.onTap?.call();
    await tester.pumpAndSettle();
    expect(find.text('Leaving YourTJ'), findsOneWidget);
    expect(find.text('https://example.com'), findsOneWidget);
    await tester.ensureVisible(find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets(
    'whitelisted targets still confirm when the label is mislabeled',
    (tester) async {
      // 白名单只豁免 normalExternal（issue #1200）：帖子正文是最高流量面，
      // 「标签与目标不符」的链接即使目标命中白名单也必须弹确认层。
      LinkNavigation.applyTrustedDomains(const <String>['github.com']);
      addTearDown(() => LinkNavigation.applyTrustedDomains(const <String>[]));
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: GfMarkdownView(
                data: '[https://bank.example](https://github.com/x)',
              ),
            ),
          ),
        ),
      );
      final RichText link = tester.widget<RichText>(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is RichText &&
              widget.text.toPlainText().contains('bank.example'),
        ),
      );
      _linkRecognizer(link.text)?.onTap?.call();
      await tester.pumpAndSettle();
      expect(find.text('Leaving YourTJ'), findsOneWidget);
      // suspicious 不提供「本次浏览期间不再询问」。
      expect(find.byType(CheckboxListTile), findsNothing);
      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );

  testWidgets('userinfo links are rejected without opening the guard', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: GfMarkdownView(data: '[Docs](https://user@example.com)'),
          ),
        ),
      ),
    );
    final RichText link = tester.widget<RichText>(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is RichText && widget.text.toPlainText().contains('Docs'),
      ),
    );
    _linkRecognizer(link.text)?.onTap?.call();
    await tester.pumpAndSettle();
    expect(find.text('Leaving YourTJ'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('reading paragraphs and inline code use a legible type scale', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: const Scaffold(body: GfMarkdownView(data: 'Body with `code`')),
        ),
      ),
    );
    final config = tester
        .widget<MarkdownWidget>(find.byType(MarkdownWidget))
        .config!;
    // Reading text comes from the shared rich-content profile: the body is the
    // design baseline (17), headings are relative ratios, code is one step
    // smaller. The reader preference multiplies these values at 100% by default.
    final profile = GfRichContentTypography.standard(
      typography: GfTypography.standard(GfColors.light.baseContent),
      colors: GfColors.light,
    );
    expect(config.p.textStyle.fontSize, profile.body.fontSize);
    expect(config.p.textStyle.fontSize, 17);
    expect(config.code.style.fontSize, profile.inlineCode.fontSize);
    expect(config.code.style.fontSize, 16);
    expect(config.h1.style.fontSize, profile.h1.fontSize);
    expect(config.h2.style.fontSize, profile.h2.fontSize);
    expect(config.h3.style.fontSize, profile.h3.fontSize);
    expect(config.h4.style.fontSize, profile.h4.fontSize);
    expect(config.table.bodyStyle!.fontSize, profile.tableBody.fontSize);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('short replies have compact block spacing and readable text', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: _wrap(
          const GfMarkdownView(data: 'First paragraph\n\nSecond paragraph'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(GfMarkdownView)).height,
      lessThanOrEqualTo(72),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets(
    'selectable markdown copies across headings paragraphs and lists',
    (tester) async {
      const markdown = '''
# 标题 🐦‍🔥

第一段 mixed English 中文 😀 text。

第二段 keeps 🇺🇸, ordinary text, and &#xE000; together.

- 列表项一 👩🏽‍🚀
- 列表项二 with more text
''';
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: GfMarkdownView(data: markdown, selectable: true),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byWidgetPredicate(_isTwemojiAsset), findsNWidgets(4));
      expect(find.byType(GfSelectionArea), findsOneWidget);
      expect(find.byType(SelectableRegion), findsOneWidget);
      final heading = _paragraphContaining(tester, '标题');
      final lastListItem = _paragraphContaining(tester, '列表项二');
      final gesture = await tester.startGesture(
        _textOffsetToPosition(heading, 0),
        kind: PointerDeviceKind.mouse,
      );
      addTearDown(gesture.removePointer);
      await tester.pump();
      await gesture.moveTo(
        _textOffsetToPosition(
          lastListItem,
          lastListItem.text.toPlainText(includePlaceholders: false).length,
        ),
      );
      await gesture.up();
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(copied, contains('标题'));
      expect(copied, contains('第一段'));
      expect(copied, contains('第二段'));
      expect(copied, contains('列表项一'));
      expect(copied, contains('列表项二'));
      expect(copied, contains('🐦‍🔥'));
      expect(copied, contains('😀'));
      expect(copied, contains('🇺🇸'));
      expect(copied, contains('👩🏽‍🚀'));
      expect(copied, contains('\uE000'));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets(
    'async link preview PUA text does not disable cross-node Emoji copy',
    (tester) async {
      const url = 'https://example.com/async-preview';
      const markdown = '# 前文 🐦‍🔥\n\n$url\n\n后文 😀';
      final response = Completer<List<LinkPreviewPayload>>();
      final repository = _FakeLinkPreviewRepository(
        const <LinkPreviewPayload>[],
        response: response,
      );
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            linkPreviewRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: GfMarkdownView(data: markdown, selectable: true),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(repository.requestedUrls, <String>[url]);
      expect(find.byType(GfLinkPreviewCard), findsNothing);

      Future<void> selectAllAndCopy() async {
        final region = tester.state<SelectableRegionState>(
          find.byType(SelectableRegion),
        );
        region.selectAll(SelectionChangedCause.keyboard);
        await tester.pump();
        final selectionArea = tester.widget<SelectionArea>(
          find.byType(SelectionArea),
        );
        final toolbar =
            selectionArea.contextMenuBuilder!(
                  tester.element(find.byType(SelectionArea)),
                  region,
                )
                as AdaptiveTextSelectionToolbar;
        toolbar.buttonItems!
            .singleWhere((item) => item.type == ContextMenuButtonType.copy)
            .onPressed!();
        await tester.pump();
      }

      await selectAllAndCopy();
      expect(copied, contains('前文 🐦‍🔥'));
      expect(copied, contains(url));
      expect(copied, contains('后文 😀'));

      response.complete(const <LinkPreviewPayload>[
        LinkPreviewPayload(
          requestedUrl: url,
          kind: 'external',
          status: 'ready',
          url: url,
          displayHost: 'example.com',
          siteName: '站点 \uE000 🐦‍🔥',
          title: '标题 \uE000 🐦‍🔥',
          description: '说明 \uE000 😀',
        ),
      ]);
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.byType(GfLinkPreviewCard), findsOneWidget);
      expect(find.byType(GfSelectionArea), findsOneWidget);
      expect(find.byType(SelectableRegion), findsOneWidget);
      copied = null;
      await selectAllAndCopy();

      expect(copied, isNotNull);
      expect(copied, contains('前文 🐦‍🔥'));
      expect(copied, contains('站点 \uE000 🐦‍🔥'));
      expect(copied, contains('标题 \uE000 🐦‍🔥'));
      expect(copied, contains('说明 \uE000 😀'));
      expect(copied, contains('后文 😀'));
      expect(copied, isNot(contains('\uD800')));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.linux),
  );

  testWidgets('embedded markdown does not repeat device safe-area spacing', (
    tester,
  ) async {
    Future<double> measure(EdgeInsets insets) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(padding: insets),
              child: const Scaffold(
                body: Column(children: [GfMarkdownView(data: 'A short reply')]),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester.getSize(find.byType(GfMarkdownView)).height;
    }

    final baseline = await measure(EdgeInsets.zero);
    final withInsets = await measure(
      const EdgeInsets.only(top: 62, bottom: 34),
    );
    expect(withInsets, baseline);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('父级重建复用 markdown 解析树，内容变化时才重建', (tester) async {
    late StateSetter rebuild;
    String markdown = '**第一版**';

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                rebuild = setState;
                return GfMarkdownView(data: markdown);
              },
            ),
          ),
        ),
      ),
    );

    final MarkdownWidget first = tester.widget<MarkdownWidget>(
      find.byType(MarkdownWidget),
    );

    rebuild(() {});
    await tester.pump();

    final MarkdownWidget afterParentRebuild = tester.widget<MarkdownWidget>(
      find.byType(MarkdownWidget),
    );
    expect(identical(first, afterParentRebuild), isTrue);

    rebuild(() => markdown = '**第二版**');
    await tester.pump();

    final MarkdownWidget afterContentChange = tester.widget<MarkdownWidget>(
      find.byType(MarkdownWidget),
    );
    expect(identical(first, afterContentChange), isFalse);
    expect(find.text('第二版'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('表情包 token 在贴纸库就绪后展开为图片', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          stickerLibraryProvider.overrideWithValue(
            StickerLibrary(_FakeStickerRepository()),
          ),
        ],
        child: _wrap(const GfMarkdownView(data: '你好 [:sticker:smile:]')),
      ),
    );

    // 首帧:贴纸库尚未就绪,token 保持原文(未加载映射为空,未知语义保持原文)。
    expect(
      tester.widget<MarkdownWidget>(find.byType(MarkdownWidget)).data,
      '你好 [:sticker:smile:]',
    );

    // 库拉取完成后异步刷新:token 重写为标准图片语法并渲染图片组件。
    await tester.pump();
    expect(
      tester.widget<MarkdownWidget>(find.byType(MarkdownWidget)).data,
      startsWith('你好 ![sticker:smile](gf-sticker-render:'),
    );
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(StickerImage), findsOneWidget);
    expect(
      tester.getSize(find.byType(StickerImage)),
      const Size.square(
        GfRichContentTypography.readingBodySize * StickerImage.inlineScale,
      ),
    );
    expect(
      tester.widget<StickerImage>(find.byType(StickerImage)).url,
      '/file/img/stickers/smile.png',
    );
    // Stickers open their own card, never the photo viewer.
    await tester.tap(find.byType(StickerImage));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(StickerCard), findsOneWidget);
    expect(find.byType(GfImageViewer), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('未知表情 token 始终保持原文', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          stickerLibraryProvider.overrideWithValue(
            StickerLibrary(_FakeStickerRepository()),
          ),
        ],
        child: _wrap(const GfMarkdownView(data: '前 [:sticker:ghost:] 后')),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(
      tester.widget<MarkdownWidget>(find.byType(MarkdownWidget)).data,
      '前 [:sticker:ghost:] 后',
    );
    expect(find.byType(Image), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });
  testWidgets(
    'ordinary sticker-prefixed image alt never grants sticker behavior',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stickerLibraryProvider.overrideWithValue(
              StickerLibrary(_FakeStickerRepository()),
            ),
          ],
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: GfMarkdownView(
                data:
                    '[:sticker:smile:]\n\n![sticker:smile](/file/img/stickers/smile.png)\n\n![sticker:unknown](/file/img/photo.png)',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(StickerImage), findsOneWidget);
      final photos = find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is ResizeImage,
      );
      expect(photos, findsNWidgets(2));
      await tester.tap(_photoAction(photos.last));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final viewer = tester.widget<GfImageViewer>(find.byType(GfImageViewer));
      expect(viewer.images, hasLength(2));
      expect(viewer.images.first, endsWith('/file/img/stickers/smile.png'));
      expect(viewer.images.last, endsWith('/file/img/photo.png'));
      expect(viewer.initialIndex, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );
  testWidgets(
    'ordinary photo viewer excludes stickers including supplied gallery entries',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            stickerLibraryProvider.overrideWithValue(
              StickerLibrary(_FakeStickerRepository()),
            ),
          ],
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: GfMarkdownView(
                data: '[:sticker:smile:]\n\n![photo](/file/img/photo.png)',
                images: ['/file/img/stickers/smile.png', '/file/img/photo.png'],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final photo = find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is ResizeImage,
      );
      expect(photo, findsOneWidget);
      await tester.tap(_photoAction(photo));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final viewer = tester.widget<GfImageViewer>(find.byType(GfImageViewer));
      expect(viewer.images, hasLength(1));
      expect(viewer.images.single, endsWith('/file/img/photo.png'));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );

  testWidgets('fenced code is highlighted, scrolls on its own and copies', (
    tester,
  ) async {
    const code = 'final int answer = 42;\nfinal int doubled = answer * 2;';
    final clipboard = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        clipboard.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: _wrap(const GfMarkdownView(data: '```dart\n$code\n```')),
      ),
    );
    await tester.pumpAndSettle();

    final block = find.byType(GfCodeBlock);
    expect(block, findsOneWidget);
    expect(
      find.descendant(of: block, matching: find.byType(GfHorizontalScrollView)),
      findsOneWidget,
    );
    // Token colors come from the highlight theme, not from one flat body color.
    final rendered = tester.widget<RichText>(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('final int answer'),
      ),
    );
    final tokenColors = _textSpans(
      rendered.text,
    ).map((span) => span.style?.color).whereType<Color>().toSet();
    expect(tokenColors.length, greaterThan(1));
    expect(find.text('DART'), findsOneWidget);

    await tester.tap(
      find.descendant(of: block, matching: find.byType(IconButton)),
    );
    await tester.pumpAndSettle();
    final copied = clipboard.where(
      (call) => call.method == 'Clipboard.setData',
    );
    expect(copied, hasLength(1));
    expect((copied.single.arguments as Map<Object?, Object?>)['text'], code);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('an unknown fenced language still renders as plain code', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: _wrap(
          const GfMarkdownView(data: '```klingon\nplain 🔥 body\n```'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(GfCodeBlock), findsOneWidget);
    expect(find.text('KLINGON'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (Widget widget) =>
            widget is RichText &&
            widget.text.toPlainText().contains('plain 🔥 body'),
      ),
      findsOneWidget,
    );
    // 未高亮的代码块走 `GfText(source, style: 代码样式)` 分支，同样不出图。
    expect(find.byWidgetPredicate(_isTwemojiAsset), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('wide tables scroll inside their own viewport', (tester) async {
    const table =
        '| a | b | c | d | e | f | g | h |\n'
        '| --- | --- | --- | --- | --- | --- | --- | --- |\n'
        '| 1111111111 | 2222222222 | 3333333333 | 4444444444 '
        '| 5555555555 | 6666666666 | 7777777777 | 8888888888 |';
    await tester.pumpWidget(
      ProviderScope(
        child: _wrap(
          const SizedBox(width: 320, child: GfMarkdownView(data: table)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final viewport = find.byType(GfTableViewport);
    expect(viewport, findsOneWidget);
    expect(
      find.descendant(
        of: viewport,
        matching: find.byType(GfHorizontalScrollView),
      ),
      findsOneWidget,
    );
    // The table scrolls in place: the viewport itself never exceeds the width
    // the page gave it.
    expect(tester.getSize(viewport).width, lessThanOrEqualTo(320));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('reader preference scales rich content on top of the baseline', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: Column(
                children: <Widget>[
                  GfMarkdownView(
                    data: 'Body',
                    key: ValueKey(ref.watch(contentFontScaleProvider)),
                  ),
                  TextButton(
                    onPressed: () => ref
                        .read(contentFontScaleProvider.notifier)
                        .setScale(1.4),
                    child: const Text('scale'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('scale'));
    await tester.pumpAndSettle();

    final config = tester
        .widget<MarkdownWidget>(find.byType(MarkdownWidget))
        .config!;
    expect(config.p.textStyle.fontSize, closeTo(17 * 1.4, .001));
    // Headings grow with the body but keep less of their extra emphasis.
    final double emphasis = GfRichContentTypography.headingEmphasisFor(
      renderedScale: 1.4,
      width: 800,
    );
    expect(
      config.h1.style.fontSize,
      closeTo(17 * (1 + .45 * emphasis) * 1.4, .001),
    );
    expect(config.h1.style.fontSize, lessThan(17 * 1.45 * 1.4));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('inline and fenced code keep emoji as source text', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: GfMarkdownView(
              data: '正文 🐦‍🔥 和 `代码 🐦‍🔥`\n\n```\n块 🐦‍🔥\n```',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // 只有正文里的 emoji 变成 Twemoji 图片；行内代码与围栏代码保持原始
    // Unicode（对齐 Web 渲染器的 skip-code 行为，MADR 0089）。
    expect(find.byWidgetPredicate(_isTwemojiAsset), findsOneWidget);
    final plainTexts = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((richText) => richText.text.toPlainText())
        .toList();
    expect(plainTexts.any((text) => text.contains('代码 🐦‍🔥')), isTrue);
    expect(plainTexts.any((text) => text.contains('块 🐦‍🔥')), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('inline code inside a link keeps emoji as source text', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: _wrap(
          const GfMarkdownView(
            data:
                '[链接 🐦‍🔥](https://example.com) 与 '
                '[`代码 🔥`](https://example.com)',
          ),
        ),
      ),
    );
    await tester.pump();

    // 链接会把子 span 重建成带点击识别器的普通 TextSpan；行内代码仍须保持
    // 原始 Unicode（MADR 0089 skip-code），链接里的正文 emoji 照常出图。
    expect(find.byWidgetPredicate(_isTwemojiAsset), findsOneWidget);
    final plainTexts = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((richText) => richText.text.toPlainText())
        .toList();
    expect(plainTexts.any((text) => text.contains('代码 🔥')), isTrue);
    // 链接会重建标签的 span 以挂点击识别器；行内代码的 span 仍须可点击。
    expect(
      tester
          .widgetList<RichText>(find.byType(RichText))
          .map((richText) => richText.text)
          .where((span) => span.toPlainText().contains('代码 🔥'))
          .any((span) => _linkRecognizer(span) != null),
      isTrue,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });
}
