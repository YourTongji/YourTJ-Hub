import 'image_viewer_labels.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:html/parser.dart' show parseFragment;
import 'package:markdown_widget/markdown_widget.dart';
import 'package:ui_kit/ui_kit.dart';

import 'package:core/core.dart';

import '../../l10n/app_localizations.dart';
import '../asset_url.dart';
import '../reading_preferences.dart';
import '../images/image_save.dart';
import '../link_navigation.dart';
import '../providers.dart';
import 'rich_content/gf_code_block.dart';
import 'rich_content/gf_math.dart';
import 'rich_content/gf_table.dart';
import 'stickers/sticker_image.dart';
import 'stickers/resolved_sticker_content.dart';
import 'stickers/sticker_strings.dart';
import 'link_preview_card.dart';

// 既有引用方（页面与测试）仍从这里拿卡片实现，避免为一次拆分改所有 import。
export 'link_preview_card.dart'
    show GfLinkPreviewCard, LinkPreviewPlatformLabels;
import 'share/share_image_readiness.dart';

/// Body text comes from [GfRichContentTypography] so post bodies, publish
/// previews and the desktop-style fallbacks cannot drift apart. [userScale] is
/// the reader preference and stays at its 100% default for chrome that is not
/// rich content; rich content renderers pass the persisted value instead.
TextStyle readingBodyStyle(BuildContext context, [double userScale = 1]) =>
    GfRichContentTypography.of(context, userScale: userScale).body;

/// 帖子 markdown 渲染视图。
///
/// 基于 markdown_widget,渲染样式对齐 web 端 prose.css 语义:
/// - 引用:左 4px line 线 + base-200 底 + 弱化文字
/// - 代码块:base-200 底 + line 边框 + 圆角
/// - 行内代码:error 色 + base-200 底
/// - 表格:line 边框
/// - 图片:object-contain + max-height min(360, 70vh) + 圆角边框
/// 图片点击打开 [GfImageViewer] 全屏查看(web MarkdownImageViewer.vue 语义)。
///
/// 帖子 content 是 raw markdown(表情包 token 未展开,服务端只展开
/// renderedContent HTML 链路):渲染前把 `[:sticker:name:]` 重写为标准图片
/// 语法保留表情语义，独立预览并排除普通图片画廊;库未就绪时先用原文渲染,拉取完成
/// 后异步刷新,未知/停用 token 保持原文。
class GfMarkdownView extends ConsumerStatefulWidget {
  const GfMarkdownView({
    super.key,
    required this.data,
    this.images,
    this.mentions = const <PostMention>[],
    this.selectable = false,
    this.onTap,
    this.stickerSize,
    this.screenshot = false,
    this.colors,
    this.compact = false,
    this.leadingSpan,
  });

  final String data;
  final List<PostMention> mentions;

  /// 已知图片列表(取自 markdown 的图片引用);为 null 时从内容提取。
  final List<String>? images;

  final bool selectable;

  /// 点击正文的快捷操作。仅在 [selectable] 为 true 时生效；手势位于选择区域
  /// 内部，因此长按仍由选择区域接管，链接和图片继续优先处理自己的点击。
  final VoidCallback? onTap;

  /// Null sizes each sticker from its surrounding text
  /// ([StickerImage.inlineScale]); callers may pin a fixed size instead.
  final double? stickerSize;

  /// Uses stable raw Markdown links rather than deferred network link cards.
  final bool screenshot;

  /// Palette override for share cards; ordinary reading uses the app theme.
  final GfColors? colors;
  final bool compact;

  /// Optional inline span prepended before the first paragraph (e.g.
  /// Xiaohongshu-style `Reply Target: `) without mutating [data] or shifting
  /// [mentions] offsets. Falls back to a tight line above non-paragraph blocks.
  final InlineSpan? leadingSpan;

  @override
  ConsumerState<GfMarkdownView> createState() => _GfMarkdownViewState();
}

class _GfMarkdownViewState extends ConsumerState<GfMarkdownView> {
  late Widget _markdownBody;
  Future<List<LinkPreviewPayload>>? _linkPreviews;
  String _linkPreviewSelectionSource = '';
  int _linkPreviewGeneration = 0;

  Map<String, String> _stickerUrls = const {};

  /// 标签与目标不符的链接目标（issue #1200 review）：按源文本记忆，避免每次
  /// 重建都重新解析 Markdown AST。
  String _mislabeledSource = '';
  Set<String> _mislabeledTargets = const <String>{};

  /// Reader preference the cached body was built with; the persisted setting
  /// must reach every renderer branch, including this cached one.
  double _contentScale = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _contentScale = ref.read(contentFontScaleProvider);
    _markdownBody = _buildMarkdownBody(_contentScale);
  }

  @override
  void didUpdateWidget(covariant GfMarkdownView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data ||
        oldWidget.selectable != widget.selectable ||
        oldWidget.stickerSize != widget.stickerSize ||
        oldWidget.screenshot != widget.screenshot ||
        oldWidget.colors != widget.colors ||
        oldWidget.compact != widget.compact ||
        oldWidget.leadingSpan != widget.leadingSpan ||
        !listEquals(oldWidget.images, widget.images) ||
        !listEquals(oldWidget.mentions, widget.mentions)) {
      if (oldWidget.data != widget.data) {
        _linkPreviews = null;
        _linkPreviewSelectionSource = '';
        _linkPreviewGeneration++;
        _mislabeledSource = '';
        _mislabeledTargets = const <String>{};
      }
      _contentScale = ref.read(contentFontScaleProvider);
      _markdownBody = _buildMarkdownBody(_contentScale);
    }
  }

  List<String> _extractImages(String data) {
    // Local storage uploads intentionally return `/file/img/...`; keep both
    // relative and absolute destinations so the viewer mirrors the renderer.
    final RegExp re = RegExp(r'!\[([^\]]*)\]\(([^)\s]+)\)');
    return re.allMatches(data).map((m) => m.group(2)!).toList(growable: false);
  }

  Future<List<LinkPreviewPayload>> _loadLinkPreviews(
    List<String> urls,
    int generation,
  ) async {
    final previews = await ref
        .read(linkPreviewRepositoryProvider)
        .resolve(urls);
    if (!mounted || generation != _linkPreviewGeneration) return previews;

    // These are the text values GfLinkPreviewCard can expose through GfText.
    // Reserve them in the shared selection registry before the FutureBuilder
    // mounts the card, so late PUA characters cannot collide with an Emoji
    // placeholder allocated by an earlier Markdown block.
    final AppLocalizations? l10n = Localizations.of<AppLocalizations>(
      context,
      AppLocalizations,
    );
    final String source = previews
        .expand(
          (preview) => <String>[
            preview.siteName ?? '',
            preview.displayHost ?? '',
            preview.title ?? '',
            preview.description ?? '',
            if (preview.campus) l10n?.linkPreviewCampusFallbackTitle ?? '',
            if (preview.campus)
              l10n?.linkPreviewCampusFallbackDescription ?? '',
            // 平台卡片的来源行、类型徽标与作者行也都是可见文本，同样要预先登记。
            ...LinkPreviewPlatformLabels.of(l10n, preview).visible,
          ],
        )
        .join('\n');
    if (source == _linkPreviewSelectionSource) return previews;

    setState(() {
      _linkPreviewSelectionSource = source;
      _markdownBody = _buildMarkdownBody(_contentScale);
    });
    // GfSelectionArea must receive the expanded reservation before
    // FutureBuilder exposes the returned preview widgets to the selection
    // scope. Otherwise a descendant's late source registration can make its
    // Emoji placeholder ambiguous and disable copying.
    await WidgetsBinding.instance.endOfFrame;
    return previews;
  }

  void _openViewer(BuildContext context, List<String> urls, int index) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (viewerContext) => Scaffold(
          backgroundColor: const Color(0xFF000000),
          body: SafeArea(
            child: GfGlassGroup(
              isolated: true,
              child: GfImageViewer(
                labels: AppLocalizations.of(viewerContext).imageViewerLabels,
                images: urls,
                initialIndex: index,
                onSaveImage: (String url) => saveImageFromUrl(context, url),
                saveImageLabel: AppLocalizations.of(context).imageSave,
                onShareImage: (String url) => shareImageFromUrl(context, url),
                shareImageLabel: AppLocalizations.of(context).topicShare,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMarkdownBody(double userScale) {
    final GfColors colors = widget.colors ?? GfTheme.colorsOf(context);
    final readiness = widget.screenshot
        ? ShareImageReadiness.maybeOf(context)
        : null;
    final GfBorders borders = GfTheme.bordersOf(context);
    // One profile drives every rich-content branch, including link previews.
    final profile = GfRichContentTypography.of(
      context,
      userScale: userScale,
      // Table embeds and screenshot exports keep the compact profile.
      compact: widget.compact || widget.screenshot,
    );
    final paragraphStyle = profile.body;
    final paragraphMargin = profile.paragraphSpacing;
    // Only token expansion receives these private image sources. Image alt,
    // titles and even a matching public asset URL remain ordinary user input.
    final stickerImages = <String, ({String name, String url})>{};
    final stickerSources = <String, String>{};
    if (_stickerUrls.isNotEmpty && containsStickerToken(widget.data)) {
      final random = Random.secure();
      final nonce = List.generate(
        4,
        (_) => random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0'),
      ).join();
      for (final entry in _stickerUrls.entries) {
        final source = 'gf-sticker-render:$nonce/${stickerImages.length}';
        stickerImages[source] = (name: entry.key, url: entry.value);
        stickerSources[entry.key] = source;
      }
    }
    final String screenshotSource = widget.screenshot
        ? widget.data.replaceAllMapped(stickerTokenPattern, (match) {
            final name = match.group(1)!;
            return _stickerUrls.containsKey(name)
                ? match[0]!
                : '[${StickerStrings(context).unavailable}]';
          })
        : widget.data;
    final String data = expandStickerTokens(
      expandPostMentions(screenshotSource, widget.mentions),
      stickerSources,
    );
    // 顶层块之间多出的空行渲染为空行占位，与服务端 HTML 同一规则（DQ-1）。
    final String blankMarker = blankLineMarker(data);
    final String rendered = markBlankLines(data, blankMarker);
    // Expressions never belong to a photo gallery, including supplied lists.
    final ordinary = _extractImages(
      data,
    ).where((source) => !stickerImages.containsKey(source)).toList();
    final List<String> sourceUrls = widget.images == null
        ? ordinary
        : widget.images!.where(ordinary.contains).toList();
    final List<String> resolvedUrls = sourceUrls
        .map(resolveApiAssetUrl)
        .toList(growable: false);
    final MediaQueryData media = MediaQuery.of(context);

    // web prose.css 图片高度上限:min(360px, 70vh)。
    final double maxImageHeight = media.size.height * 0.7 < 360
        ? media.size.height * 0.7
        : 360;
    final int imageCacheWidth = (media.size.width * media.devicePixelRatio)
        .round();

    // 图片:contain + 高度约束 + 圆角边框(prose.css img)。指定了相对宽度的图片
    // 不套高度上限，与 Web 一致（docs/decisions/0131-relative-image-width.md）。
    Widget buildImage(
      String url,
      Map<String, String> attributes, {
      bool sized = false,
    }) {
      final String resolvedUrl = resolveApiAssetUrl(url);
      readiness?.begin(resolvedUrl);
      var hasFrame = false;
      return GestureDetector(
        onTap: widget.screenshot
            ? null
            : () {
                final int index = sourceUrls.indexOf(url);
                _openViewer(
                  context,
                  resolvedUrls.isEmpty ? [resolvedUrl] : resolvedUrls,
                  index < 0 ? 0 : index,
                );
              },
        onLongPress: widget.screenshot
            ? null
            : () async {
                final bool save = await showGfImageSaveSheet(
                  context,
                  saveImageLabel: AppLocalizations.of(context).imageSave,
                );
                if (!mounted || !save) return;
                await saveImageFromUrl(context, resolvedUrl);
              },
        child: ConstrainedBox(
          constraints: sized
              ? const BoxConstraints()
              : BoxConstraints(maxHeight: maxImageHeight),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: colors.line, width: borders.width),
              borderRadius: BorderRadius.circular(GfRadius.sm),
            ),
            clipBehavior: Clip.antiAlias,
            child: GfNetworkImage(
              resolvedUrl,
              fit: BoxFit.contain,
              cacheWidth: imageCacheWidth,
              frameBuilder: (_, child, frame, _) {
                hasFrame = frame != null;
                if (frame != null) readiness?.finish(resolvedUrl);
                return child;
              },
              loadingBuilder: (_, child, progress) {
                if (readiness?.isFrozen(resolvedUrl) == true ||
                    (widget.screenshot && !hasFrame)) {
                  return SizedBox(
                    height: 80,
                    child: Center(
                      child: GfSymbol('image-off', color: colors.iconMuted),
                    ),
                  );
                }
                return child;
              },
              // 失败时交给宿主兜底（可重试/在浏览器打开），readiness 仍按原语义收口。
              onImageError: (_) => readiness?.finish(resolvedUrl),
            ),
          ),
        ),
      );
    }

    // 公式在交给 Markdown 解析前换成占位（见 core ProtectedMath），链接、图片地址与
    // 代码里的占位还原为原文，正文文字里的占位渲染为公式。
    MarkdownConfig config(ProtectedMath math, ListConfig li) => MarkdownConfig(
      configs: <WidgetConfig>[
        PConfig(textStyle: paragraphStyle),
        // 列表缩进与行距同属 profile,避免各链路各写一套数字。
        li,
        // 正文链接无下划线、主题色（对齐 web prose.css）；外链图标与按压高亮
        // 目前只有 Web 侧，移动端见 docs/product/forum.md 的 Planned 段。
        LinkConfig(
          style: TextStyle(color: colors.primary),
          onTap: (String target) {
            final String url = math.restore(target);
            // 标签与目标不符的链接按 suspicious 处理（对齐 Web linkRisk）：
            // 白名单与会话信任都不豁免，始终弹确认层（issue #1200）。
            // 按 widget.data 而非展开后的 data 记忆：贴纸 token 展开会插入每次
            // 重建都变的随机 source，用它做键会让缓存永远失效。
            if (_mislabeledSource != widget.data) {
              _mislabeledSource = widget.data;
              _mislabeledTargets = mislabeledLinkTargets(widget.data);
            }
            unawaited(
              LinkNavigation.open(
                context,
                url,
                baseUrl: ref.read(apiClientProvider).baseUrl,
                risk: _mislabeledTargets.contains(url)
                    ? LinkRisk.suspicious
                    : LinkRisk.normalExternal,
              ),
            );
          },
        ),
        H1Config(style: profile.h1),
        H2Config(style: profile.h2),
        H3Config(style: profile.h3),
        H4Config(style: profile.h4),
        H5Config(style: profile.h5),
        H6Config(style: profile.h6),
        ImgConfig(
          builder: (String url, Map<String, String> attributes) =>
              buildImage(math.restore(url), attributes),
        ),
        // 引用:左线 + 底(prose.css blockquote)。
        BlockquoteConfig(
          sideColor: colors.line,
          textColor: profile.quote.color ?? colors.baseContent,
          sideWith: profile.quoteSide,
          padding: profile.quotePadding,
          margin: EdgeInsets.symmetric(vertical: profile.blockSpacing),
        ),
        // 代码块:base-200 底 + line 边框 + 圆角(prose.css pre)。
        // 代码块整体交给共享组件:自带底/边框/语言标签/复制/横向滚动,
        // 与 Wiki、课评 HTML 路径是同一个 widget。
        PreConfig(
          builder: (String code, String language) => GfCodeBlock(
            profile: profile,
            code: math.restore(code),
            language: math.restore(language),
          ),
        ),
        // 行内代码:error 色 + base-200 底(prose.css code)。
        CodeConfig(
          style: profile.inlineCode.copyWith(backgroundColor: colors.base200),
        ),
        // 表格:line 边框 + 紧凑 padding(prose.css table)。
        // 表格自然列宽,超宽时在自身区域内横滚;整页不出现横向滚动。
        TableConfig(
          border: TableBorder.all(color: colors.line, width: borders.width),
          headerStyle: profile.tableHeader,
          bodyStyle: profile.tableBody,
          headPadding: profile.tableCellPadding,
          bodyPadding: profile.tableCellPadding,
          wrapper: (Widget child) => GfTableViewport(child: child),
        ),
      ],
    );

    Widget buildMarkdown(String markdown, {InlineSpan? leadingSpan}) {
      if (leadingSpan != null && markdown.trim().isEmpty) {
        return Padding(
          padding: EdgeInsets.symmetric(vertical: paragraphMargin),
          child: GfText.rich(
            TextSpan(
              style: paragraphStyle,
              children: <InlineSpan>[leadingSpan],
            ),
          ),
        );
      }
      final ProtectedMath math = ProtectedMath.of(markdown);
      late final numberedConfig = config(
        math,
        _readingListConfig(profile, media.textScaler, numbered: true),
      );
      // Reset per-pass flags whenever visitor processes the first top-level
      // block (`index == 0`). `WidgetVisitor.visit` wraps each top-level block
      // in a `ConcreteElementNode`, so unwrap `children.first` when checking
      // whether the first block is an inline-eligible `ParagraphNode`.
      bool handledFirstSpan = false;
      bool inlinedLeading = false;
      bool renderedFirstBlock = false;
      return MarkdownWidget(
        data: math.source,
        // The shared selection area below owns selection across every Markdown
        // block; GfText joins its registrar and Twemoji restoration scope.
        selectable: false,
        shrinkWrap: true,
        markdownGenerator: MarkdownGenerator(
          linesMargin: EdgeInsets.symmetric(vertical: paragraphMargin),
          onNodeAccepted: leadingSpan == null
              ? null
              : (SpanNode node, int index) {
                  if (index == 0) {
                    handledFirstSpan = false;
                    inlinedLeading = false;
                    renderedFirstBlock = false;
                  }
                },
          generators: [
            SpanNodeGeneratorWithTag(
              tag: MarkdownTag.li.name,
              generator: (_, config, visitor) =>
                  _ReadingListItem(config, visitor, numberedConfig),
            ),
            SpanNodeGeneratorWithTag(
              tag: MarkdownTag.p.name,
              generator: (element, config, visitor) {
                if (element.textContent == blankMarker) {
                  return _BlankLineSpanNode(config.p);
                }
                final images = sizedImageRow(element);
                if (images != null &&
                    !images.any((a) => stickerImages.containsKey(a['src']))) {
                  return _ImageRowSpanNode(
                    images: images,
                    buildImage: (url, attributes, {sized = false}) =>
                        buildImage(math.restore(url), attributes, sized: sized),
                  );
                }
                return ParagraphNode(config.p);
              },
            ),
            SpanNodeGeneratorWithTag(
              tag: MarkdownTag.img.name,
              generator: (element, config, visitor) {
                final sticker = stickerImages[element.attributes['src']];
                if (sticker == null) {
                  return ImageNode(element.attributes, config, visitor);
                }
                return _StickerSpanNode(
                  name: sticker.name,
                  url: sticker.url,
                  fallbackFontSize: paragraphStyle.fontSize ?? 16,
                  size: widget.stickerSize,
                );
              },
            ),
            if (!math.isEmpty)
              SpanNodeGeneratorWithTag(
                tag: MarkdownTag.code.name,
                generator: (element, config, visitor) =>
                    CodeNode(math.restore(element.textContent), config.code),
              ),
          ],
          textGenerator: math.isEmpty
              ? null
              : (node, config, visitor) {
                  final String? text = markdownTextOf(node);
                  final List<MathPiece>? pieces = text == null
                      ? null
                      : math.split(text);
                  return pieces == null
                      ? null
                      : _MathTextNode(pieces, config.p.textStyle);
                },
          spanNodeBuilder: leadingSpan == null
              ? null
              : (SpanNode span) {
                  final InlineSpan built = span.build();
                  if (!handledFirstSpan) {
                    handledFirstSpan = true;
                    final SpanNode inner =
                        span is ConcreteElementNode && span.children.isNotEmpty
                        ? span.children.first
                        : span;
                    if (inner is ParagraphNode &&
                        inner.children.any((SpanNode c) => c is! ImageNode)) {
                      inlinedLeading = true;
                      return TextSpan(
                        style: inner.style ?? paragraphStyle,
                        children: <InlineSpan>[leadingSpan, built],
                      );
                    }
                  }
                  return built is TextSpan
                      ? built
                      : TextSpan(children: <InlineSpan>[built]);
                },
          richTextBuilder: (InlineSpan span) {
            if (leadingSpan != null && !renderedFirstBlock) {
              renderedFirstBlock = true;
              if (!inlinedLeading) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    GfText.rich(
                      TextSpan(
                        style: paragraphStyle,
                        children: <InlineSpan>[leadingSpan],
                      ),
                    ),
                    const SizedBox(height: 2),
                    _markdownBlock(span),
                  ],
                );
              }
            }
            return _markdownBlock(span);
          },
        ),
        // Embedded in the page scroll view: never repeat its safe-area insets.
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        config: config(math, _readingListConfig(profile, media.textScaler)),
      );
    }

    Widget withMarkdownSelection(Widget child) {
      if (!widget.selectable || widget.screenshot) return child;

      // Include decoded numeric entities so every code unit a rendered leaf
      // can expose is reserved before Twemoji placeholder allocation. Avoid
      // parsing Markdown without entity syntax on the common path.
      final String entityText = data.contains('&#')
          ? parseFragment(data).text ?? ''
          : '';
      final String leadingText = widget.leadingSpan?.toPlainText() ?? '';
      return GfSelectionArea(
        selectionSource:
            '$leadingText$data$entityText$_linkPreviewSelectionSource',
        onTap: widget.onTap,
        child: child,
      );
    }

    final List<LinkPreviewMarkdownBlock> blocks = splitLinkPreviewMarkdown(
      rendered,
    );
    final List<String> previewUrls = blocks
        .where((LinkPreviewMarkdownBlock block) => block.isPreview)
        .map((LinkPreviewMarkdownBlock block) => block.url!)
        .toList(growable: false);
    if (previewUrls.isEmpty || widget.screenshot) {
      return withMarkdownSelection(
        buildMarkdown(rendered, leadingSpan: widget.leadingSpan),
      );
    }

    Future<List<LinkPreviewPayload>> loadPreviews() => _linkPreviews ??=
        _loadLinkPreviews(previewUrls, _linkPreviewGeneration);

    final bool leadingAbovePreview =
        widget.leadingSpan != null &&
        blocks.isNotEmpty &&
        blocks.first.isPreview;
    return withMarkdownSelection(
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (leadingAbovePreview)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: GfText.rich(
                TextSpan(
                  style: paragraphStyle,
                  children: <InlineSpan>[widget.leadingSpan!],
                ),
              ),
            ),
          for (int i = 0; i < blocks.length; i++)
            if (blocks[i].isPreview)
              _DeferredLinkPreview(
                url: blocks[i].url!,
                sourceRevision: _linkPreviewGeneration,
                fallback: buildMarkdown(blocks[i].markdown),
                load: loadPreviews,
              )
            else
              buildMarkdown(
                blocks[i].markdown,
                leadingSpan: !leadingAbovePreview && i == 0
                    ? widget.leadingSpan
                    : null,
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ResolvedStickerContent(
    content: widget.data,
    resolve: !widget.screenshot,
    builder: (urls) {
      final double contentScale = ref.watch(contentFontScaleProvider);
      if (!mapEquals(_stickerUrls, urls) || contentScale != _contentScale) {
        _stickerUrls = urls;
        _contentScale = contentScale;
        _markdownBody = _buildMarkdownBody(contentScale);
      }
      return _markdownBody;
    },
  );
}

// markdown_widget assigns the parent after creating a list item, so the
// marker kind is known only when the node is built. Let the package handle
// numbering, continuation lines, nested content and checkboxes as usual.
class _ReadingListItem extends ListNode {
  _ReadingListItem(super.config, super.visitor, this.numbered);

  final MarkdownConfig numbered;

  @override
  MarkdownConfig get config =>
      isOrdered && !isCheckbox ? numbered : super.config;
}

// A list marker shares the first line's centre. Keep multi-digit numbers
// together even when the marker needs to fit a narrow nested column.
ListConfig _readingListConfig(
  GfRichContentTypography profile,
  TextScaler scaler, {
  bool numbered = false,
}) {
  final style = profile.body;
  final size = scaler.scale(style.fontSize!);
  final bulletSize = (size * .32).clamp(5.0, 10.0);
  return ListConfig(
    // Leave a 20-point run for two digits plus a 4-point trailing gap.
    marginLeft: numbered ? max(24.0, profile.listIndent) : profile.listIndent,
    marginBottom: profile.listSpacing,
    marker: (ordered, depth, index) => SelectionContainer.disabled(
      child: SizedBox(
        height: size * style.height!,
        child: Center(
          child: ordered
              ? Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: GfText('${index + 1}.', style: style, maxLines: 1),
                  ),
                )
              : SizedBox.square(
                  dimension: bulletSize,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: depth % 3 == 2
                          ? BoxShape.rectangle
                          : BoxShape.circle,
                      color: depth % 3 == 1 ? null : style.color,
                      border: Border.all(color: style.color!),
                    ),
                  ),
                ),
        ),
      ),
    ),
  );
}

// markdown_widget represents a block as a WidgetSpan around another rich
// paragraph. RichText also scales its inline widgets, so each list/quote
// ancestor would magnify the already scaled text again. Lay those blocks out
// directly, keeping inline media, math, links and emoji in their text run.
Widget _markdownBlock(InlineSpan span) {
  var node = span;
  while (node is TextSpan &&
      node.text == null &&
      node.style == null &&
      node.children?.length == 1) {
    node = node.children!.single;
  }
  if (node is WidgetSpan && node.alignment == PlaceholderAlignment.bottom) {
    return node.child;
  }
  if (node is! TextSpan || node.text != null || node.style != null) {
    return GfText.rich(span);
  }
  final children = node.children;
  if (children == null || !children.any(_isMarkdownBlock)) {
    return GfText.rich(span);
  }
  final blocks = <Widget>[];
  var run = <InlineSpan>[];
  void flush() {
    if (run.isEmpty) return;
    blocks.add(GfText.rich(TextSpan(children: run)));
    run = <InlineSpan>[];
  }

  for (final child in children) {
    if (!_isMarkdownBlock(child)) {
      run.add(child);
      continue;
    }
    // The renderer inserts a newline immediately before a nested list.
    if (run.lastOrNull case TextSpan(text: '\n')) run.removeLast();
    flush();
    blocks.add((child as WidgetSpan).child);
  }
  flush();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: blocks,
  );
}

// Only split the library's list/heading and quote wrappers and our block
// renderers. Images and stickers can sit between words in the same line.
bool _isMarkdownBlock(InlineSpan span) =>
    span is WidgetSpan &&
    (span.child is Padding ||
        span.child is Container ||
        span.child is GfTableViewport ||
        span.child is GfCodeBlock);

class _DeferredLinkPreview extends StatefulWidget {
  const _DeferredLinkPreview({
    required this.url,
    required this.sourceRevision,
    required this.fallback,
    required this.load,
  });

  final String url;
  final int sourceRevision;
  final Widget fallback;
  final Future<List<LinkPreviewPayload>> Function() load;

  @override
  State<_DeferredLinkPreview> createState() => _DeferredLinkPreviewState();
}

class _DeferredLinkPreviewState extends State<_DeferredLinkPreview> {
  Future<List<LinkPreviewPayload>>? _future;
  Timer? _retry;
  ScrollPosition? _scrollPosition;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadWhenVisible());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ScrollPosition? nextPosition = Scrollable.maybeOf(context)?.position;
    if (identical(nextPosition, _scrollPosition)) return;
    _scrollPosition?.removeListener(_loadWhenVisible);
    _scrollPosition = nextPosition;
    _scrollPosition?.addListener(_loadWhenVisible);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadWhenVisible());
  }

  @override
  void didUpdateWidget(covariant _DeferredLinkPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url == widget.url &&
        oldWidget.sourceRevision == widget.sourceRevision) {
      return;
    }
    _retry?.cancel();
    _future = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadWhenVisible());
  }

  void _loadWhenVisible() {
    if (!mounted || _future != null) return;
    final RenderObject? renderObject = context.findRenderObject();
    if (renderObject is! RenderBox ||
        !renderObject.attached ||
        !renderObject.hasSize) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadWhenVisible());
      return;
    }
    final double top = renderObject.localToGlobal(Offset.zero).dy;
    final double bottom = top + renderObject.size.height;
    final double viewportHeight = MediaQuery.sizeOf(context).height;
    if (bottom < -160 || top > viewportHeight + 160) return;
    if (Scrollable.recommendDeferredLoadingForContext(context)) {
      _retry = Timer(const Duration(milliseconds: 160), _loadWhenVisible);
      return;
    }
    final future = widget.load();
    setState(() {
      _future = future;
    });
  }

  @override
  void dispose() {
    _retry?.cancel();
    _scrollPosition?.removeListener(_loadWhenVisible);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Future<List<LinkPreviewPayload>>? future = _future;
    if (future == null) return widget.fallback;
    return FutureBuilder<List<LinkPreviewPayload>>(
      future: future,
      builder:
          (
            BuildContext context,
            AsyncSnapshot<List<LinkPreviewPayload>> snapshot,
          ) {
            LinkPreviewPayload? preview;
            for (final LinkPreviewPayload item
                in snapshot.data ?? const <LinkPreviewPayload>[]) {
              if (item.requestedUrl == widget.url && item.isReady) {
                preview = item;
                break;
              }
            }
            return preview == null
                ? widget.fallback
                : GfLinkPreviewCard(preview: preview);
          },
    );
  }
}

/// One empty body line for a visible blank line: an empty span keeps the
/// paragraph's line height and margins without selectable or spoken text.
class _BlankLineSpanNode extends ElementNode {
  _BlankLineSpanNode(this.pConfig);

  final PConfig pConfig;

  @override
  InlineSpan build() => TextSpan(text: '', style: style);

  @override
  TextStyle? get style => pConfig.textStyle.merge(parentStyle);
}

/// Places a token-generated sticker on the text line: centred on it and sized
/// from the nearest styled ancestor (body, heading, quote).
class _StickerSpanNode extends SpanNode {
  _StickerSpanNode({
    required this.name,
    required this.url,
    required this.fallbackFontSize,
    this.size,
  });

  final String name;
  final String url;
  final double fallbackFontSize;
  final double? size;

  @override
  InlineSpan build() {
    final double fontSize = parentStyle?.fontSize ?? fallbackFontSize;
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: StickerImage(
        name: name,
        url: url,
        size: size ?? fontSize * StickerImage.inlineScale,
      ),
    );
  }
}

/// 只含图片且至少一张带 `#w=` 的段落：居中换行排布，与 Web prose.css 并排规则一致。
/// 未指定宽度的图片独占一行；多张指定宽度的图片之间留 8 逻辑像素间距。
class _ImageRowSpanNode extends SpanNode {
  _ImageRowSpanNode({required this.images, required this.buildImage});

  final List<Map<String, String>> images;
  final Widget Function(
    String url,
    Map<String, String> attributes, {
    bool sized,
  })
  buildImage;

  @override
  InlineSpan build() {
    final bool spaced =
        images.where((a) => imageWidthOf(a['src'] ?? '') != null).length > 1;
    return WidgetSpan(
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.center,
          runSpacing: 8,
          children: <Widget>[
            for (final Map<String, String> attributes in images)
              _imageItem(attributes, spaced),
          ],
        ),
      ),
    );
  }

  Widget _imageItem(Map<String, String> attributes, bool spaced) {
    final String url = attributes['src'] ?? '';
    final int? width = imageWidthOf(url);
    if (width == null) return Align(child: buildImage(url, attributes));
    return _FractionalImageWidth(
      factor: width / 100,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: spaced ? 4 : 0),
        child: buildImage(url, attributes, sized: true),
      ),
    );
  }
}

/// 取可用宽度的 [factor]，不小于 [imageMinRenderedWidth]（也不超过可用宽度）。
/// 不用 LayoutBuilder：WidgetSpan 里的子组件可能被询问内在尺寸。
class _FractionalImageWidth extends SingleChildRenderObjectWidget {
  const _FractionalImageWidth({required this.factor, required super.child});

  final double factor;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFractionalImageWidth(factor);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderFractionalImageWidth renderObject,
  ) => renderObject.factor = factor;
}

class _RenderFractionalImageWidth extends RenderProxyBox {
  _RenderFractionalImageWidth(this._factor);

  double _factor;
  set factor(double value) {
    if (value == _factor) return;
    _factor = value;
    markNeedsLayout();
  }

  BoxConstraints _childConstraints(BoxConstraints constraints) {
    if (!constraints.hasBoundedWidth) return constraints;
    final double available = constraints.maxWidth;
    return constraints.tighten(
      width: min(available, max(available * _factor, imageMinRenderedWidth)),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    child?.getDryLayout(_childConstraints(constraints)) ?? Size.zero,
  );

  @override
  void performLayout() {
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child!.layout(_childConstraints(constraints), parentUsesSize: true);
    size = constraints.constrain(child!.size);
  }
}

/// 正文文字里的公式占位：行内公式按基线坐在文字行上，独立公式独占一行
/// （紧邻的空白去掉，避免多出空行）。
class _MathTextNode extends SpanNode {
  _MathTextNode(this.pieces, this.textStyle);

  final List<MathPiece> pieces;
  final TextStyle textStyle;

  @override
  InlineSpan build() {
    final TextStyle style = textStyle.merge(parentStyle);
    final List<InlineSpan> children = <InlineSpan>[];
    for (var i = 0; i < pieces.length; i++) {
      final MathPiece piece = pieces[i];
      final MathSegment? segment = piece.math;
      if (segment == null) {
        var text = piece.text;
        if (i > 0 && pieces[i - 1].math?.display == true) {
          text = text.trimLeft();
        }
        if (i + 1 < pieces.length && pieces[i + 1].math?.display == true) {
          text = text.trimRight();
        }
        if (text.isNotEmpty) children.add(TextSpan(text: text));
        continue;
      }
      children.add(
        WidgetSpan(
          alignment: segment.display
              ? PlaceholderAlignment.middle
              : PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: GfMath(
            tex: segment.text,
            display: segment.display,
            source: piece.text,
            style: style,
          ),
        ),
      );
    }
    return TextSpan(style: style, children: children);
  }
}
