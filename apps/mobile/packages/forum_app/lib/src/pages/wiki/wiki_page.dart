import '../../widgets/image_viewer_labels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:core/core.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../asset_url.dart';
import '../../format.dart';
import '../../images/image_save.dart';
import '../../link_navigation.dart';
import '../../providers.dart';
import '../../reading_preferences.dart';
import '../../server_messages.dart';
import '../../widgets/rich_content/gf_html_content.dart';
import '../../widgets/status_views.dart';

/// 对 wiki 路径逐段做 URL 编码(与 web wiki-path.ts wikiHref 一致):
/// 路由参数按段解码、页面请求按段编码,中文/空格等字符不破坏路由匹配。
String encodeWikiPath(String path) =>
    path.split('/').map(Uri.encodeComponent).join('/');

/// 容错解码 wiki 锚点:`Uri.fragment` 保留 percent-encoded 态(裸 Unicode
/// 也会被 SDK 归一化为编码态),scrollToAnchor 需要解码后的真实标题 id;
/// `Uri.decodeComponent` 对非法转义(如 `%zz`)抛 ArgumentError,此处
/// 解码失败时原样返回,交由滚动找不到 id 时静默降级。
String decodeWikiAnchor(String anchor) {
  if (!anchor.contains('%')) return anchor;
  try {
    return Uri.decodeComponent(anchor);
  } on ArgumentError {
    return anchor;
  }
}

/// wiki 页面详情(web WikiPage.vue 的移动端形态)。
///
/// 正文经页面级数据通道返回的是**服务端渲染的 HTML**(goldmark →
/// `wiki_pages.rendered_html`,web 端 `v-html` 直接注入),因此用
/// [HtmlWidget] 渲染而非 markdown_widget;标题 id 由 goldmark headingid
/// 生成且与 `toc` 严格一致,目录跳转使用 HtmlWidget 的锚点滚动。
class WikiPage extends ConsumerStatefulWidget {
  const WikiPage({super.key, required this.wikiPath, this.initialAnchor = ''});

  static const Key duoSplitKey = ValueKey<String>('wiki-duo-split-view');
  static const Key sidebarToggleKey = ValueKey<String>('wiki-sidebar-toggle');
  static const Key floatingActionBarKey = ValueKey<String>(
    'wiki-floating-glass-bar',
  );
  static const Key tocPopoverButtonKey = ValueKey<String>(
    'wiki-toc-popover-button',
  );

  /// 已解码的 wiki 路径(如 `guide/getting-started`),不含前导 `/wiki/`。
  final String wikiPath;
  final String initialAnchor;

  @override
  ConsumerState<WikiPage> createState() => _WikiPageState();
}

class _WikiPageState extends ConsumerState<WikiPage> {
  AsyncValue<WikiPageDetail> _detail = const AsyncValue.loading();
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scrollEdgeIntensity = ValueNotifier<double>(0.0);
  final GlobalKey<HtmlWidgetState> _htmlKey = GlobalKey<HtmlWidgetState>();
  final GlobalKey _readerKey = GlobalKey();
  bool _sidebarCollapsed = false;
  String? _activeTocId;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrollEdge);
    _load();
  }

  void _updateScrollEdge() {
    if (!_scrollController.hasClients) return;
    final double next = (_scrollController.offset / 24.0).clamp(0.0, 1.0);
    if ((_scrollEdgeIntensity.value - next).abs() > 0.02) {
      _scrollEdgeIntensity.value = next;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateScrollEdge);
    _scrollEdgeIntensity.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final int epoch = ref.read(offlineCacheEpochProvider);
    setState(() => _detail = const AsyncValue.loading());
    try {
      final PagePayload payload = await ref
          .read(pageRepositoryProvider)
          .fetch('/wiki/${encodeWikiPath(widget.wikiPath)}');
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      final Object? pageJson = payload.props['page'];
      if (pageJson is! Map) {
        setState(
          () => _detail = AsyncValue.error(
            AppLocalizations.of(context).commonParseFailed,
            StackTrace.current,
          ),
        );
        return;
      }
      setState(
        () => _detail = AsyncValue.data(
          WikiPageDetail.fromJson(Map<String, dynamic>.from(pageJson)),
        ),
      );
      if (widget.initialAnchor.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _htmlKey.currentState?.scrollToAnchor(widget.initialAnchor);
          }
        });
      }
    } catch (e, st) {
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      setState(() => _detail = AsyncValue.error(e, st));
    }
  }

  Future<void> _openTocPopover(
    BuildContext anchorContext,
    List<WikiTocItem> items,
  ) async {
    final String? selected = await showGfPopoverMenu<String>(
      context,
      anchorContext: anchorContext,
      initialValue: _activeTocId,
      minWidth: 220,
      maxWidth: 300,
      items: <GfPopoverMenuItem<String>>[
        for (final WikiTocItem item in items)
          GfPopoverMenuItem<String>(
            value: item.id,
            label: item.text,
            symbol: item.level <= 2 ? 'heading' : null,
            selected: item.id == _activeTocId,
          ),
      ],
    );
    if (!mounted || selected == null || selected.isEmpty) return;
    setState(() => _activeTocId = selected);
    // 目录条目 id 与正文标题锚点一致(goldmark headingid)。
    _htmlKey.currentState?.scrollToAnchor(selected);
  }

  Widget _tocList(List<WikiTocItem> items) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    return ListView(
      key: const Key('wiki-toc-sidebar'),
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: GfText(
            l10n.wikiToc,
            style: GfTheme.typographyOf(context).heading,
          ),
        ),
        for (final WikiTocItem item in items)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            child: TextButton(
              style: TextButton.styleFrom(
                alignment: Alignment.centerLeft,
                backgroundColor: item.id == _activeTocId
                    ? colors.primarySoft
                    : Colors.transparent,
                foregroundColor: item.id == _activeTocId
                    ? colors.primary
                    : colors.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(GfRadius.md),
                ),
                padding: EdgeInsets.fromLTRB(
                  12 + ((item.level - 1) * 8).toDouble(),
                  10,
                  12,
                  10,
                ),
              ),
              onPressed: () {
                setState(() => _activeTocId = item.id);
                _htmlKey.currentState?.scrollToAnchor(item.id);
              },
              child: GfText(item.text, softWrap: true),
            ),
          ),
      ],
    );
  }

  Future<void> _openEdit(String url) async {
    final Uri? uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // 无可用浏览器/应用时静默;用户仍可在 GitHub 编辑入口外自行访问。
    }
  }

  /// Keep same-page anchors inside the HTML renderer. Only the configured
  /// origin owns native Wiki routes; repository assets are actual file URLs.
  Future<bool> _handleLinkTap(String url) async {
    final source = Uri.tryParse(url.trim());
    if (source == null || url.contains('\\')) return true;
    if (!source.hasScheme &&
        !source.hasAuthority &&
        source.path.isEmpty &&
        !source.hasQuery &&
        source.hasFragment) {
      return false;
    }
    final base = Uri.parse(ref.read(apiClientProvider).baseUrl);
    final pageUri = base.resolve('/wiki/${encodeWikiPath(widget.wikiPath)}');
    final uri = pageUri.resolveUri(source);
    if ((uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return true;
    }
    final sameOrigin =
        uri.scheme == base.scheme &&
        uri.host == base.host &&
        uri.port == base.port;
    final segments = uri.pathSegments;
    try {
      if (sameOrigin && segments.isNotEmpty && segments.first == 'wiki') {
        if (segments.length > 1 && segments[1] == '_assets') {
          if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
              mounted) {
            showGfToast(
              context,
              AppLocalizations.of(context).wikiLinkOpenFailed,
              error: true,
            );
          }
        } else {
          final target = segments.skip(1).join('/');
          final path = target.isEmpty
              ? '/wiki'
              : '/wiki/${encodeWikiPath(target)}';
          final query = uri.hasQuery ? '?${uri.query}' : '';
          final anchor = uri.fragment.isEmpty
              ? ''
              : '#${Uri.encodeComponent(decodeWikiAnchor(uri.fragment))}';
          if (mounted) context.push('$path$query$anchor');
        }
      } else {
        // 正文里「标签与目标不符」的链接按 suspicious（对齐 Web linkRisk）：
        // 白名单与会话信任都不豁免，始终弹确认层（issue #1200 review）。
        final Set<String> mislabeled = mislabeledLinkTargetsInHtml(
          _detail.valueOrNull?.content ?? '',
          base: base,
        );
        final String target = uri.toString();
        await LinkNavigation.open(
          context,
          target,
          baseUrl: base.toString(),
          risk: mislabeled.contains(target)
              ? LinkRisk.suspicious
              : LinkRisk.normalExternal,
        );
      }
    } catch (_) {
      if (mounted) {
        showGfToast(
          context,
          AppLocalizations.of(context).wikiLinkOpenFailed,
          error: true,
        );
      }
    }
    return true;
  }

  void _openImageViewer(String url) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (viewerContext) => Scaffold(
          backgroundColor: const Color(0xFF000000),
          body: SafeArea(
            child: GfImageViewer(
              labels: AppLocalizations.of(viewerContext).imageViewerLabels,
              images: <String>[url],
              onSaveImage: (String imageUrl) =>
                  saveImageFromUrl(context, imageUrl),
              saveImageLabel: AppLocalizations.of(context).imageSave,
              onShareImage: (String imageUrl) =>
                  shareImageFromUrl(context, imageUrl),
              shareImageLabel: AppLocalizations.of(context).topicShare,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    // valueOrNull:AsyncValue.error 时直接读 .value 会重抛错误。
    final WikiPageDetail? page = _detail.valueOrNull;
    final Widget scaffold = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final FoldableLayoutMetrics baseMetrics =
            FoldableLayoutScope.maybeOf(context) ??
            FoldableLayoutMetrics.fromContext(
              context,
              sizeOverride: constraints.biggest,
            );
        final bool canSplitLayout =
            page != null &&
            page.toc.isNotEmpty &&
            baseMetrics.supportsSplitView &&
            baseMetrics.textScale <= 1.5;
        final bool showingSidebar = canSplitLayout && !_sidebarCollapsed;
        final FoldableLayoutMetrics effectiveMetrics = showingSidebar
            ? baseMetrics
            : FoldableLayoutMetrics(
                size: baseMetrics.size,
                safeArea: baseMetrics.safeArea,
                windowClass: baseMetrics.windowClass,
                textScale: baseMetrics.textScale,
                supportsSplitView: false,
                usesSideThumbRail: false,
                railEdge: baseMetrics.railEdge,
                railWidth: 0,
                occlusionRects: baseMetrics.occlusionRects,
                divisionRects: baseMetrics.divisionRects,
                hingeRect: baseMetrics.hingeRect,
                radialHudTopRightInset: baseMetrics.radialHudTopRightInset,
                opticalTier: baseMetrics.opticalTier,
                usesOpticalBlur: baseMetrics.usesOpticalBlur,
                usesFluidMotion: baseMetrics.usesFluidMotion,
                clarity: baseMetrics.clarity,
                opticalEnvironment: baseMetrics.opticalEnvironment,
                nativeWindow: baseMetrics.nativeWindow,
              );

        return Scaffold(
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(56),
            child: ValueListenableBuilder<double>(
              valueListenable: _scrollEdgeIntensity,
              builder: (BuildContext context, double intensity, Widget? _) =>
                  GfAppBar(
                    style: GfAppBarStyle.floatingGlass,
                    scrollEdgeIntensity: intensity,
                    title: GfText(
                      page?.title ?? l10n.wikiTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    actions: <Widget>[
                      if (canSplitLayout)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Center(
                            child: GfGlassIconButton.regular(
                              key: WikiPage.sidebarToggleKey,
                              symbol: _sidebarCollapsed
                                  ? 'list'
                                  : 'chevron-left',
                              tooltip: _sidebarCollapsed
                                  ? l10n.courseCopySummaryExpand
                                  : l10n.courseCopySummaryCollapse,
                              size: 40,
                              onPressed: () => setState(
                                () => _sidebarCollapsed = !_sidebarCollapsed,
                              ),
                            ),
                          ),
                        ),
                      if (page != null &&
                          page.canEdit &&
                          page.editUrl.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Center(
                            child: GfGlassIconButton.regular(
                              symbol: 'external-link',
                              tooltip: l10n.wikiEditOnGithub,
                              size: 40,
                              onPressed: () => _openEdit(page.editUrl),
                            ),
                          ),
                        ),
                    ],
                  ),
            ),
          ),
          body: _detail.when(
            loading: () => const _WikiPageSkeleton(),
            error: (Object e, StackTrace _) => GfErrorRetry(
              message: resolveErrorMessage(l10n, e),
              onRetry: _load,
            ),
            data: (WikiPageDetail loaded) {
              final Widget reader = _WikiProse(
                key: _readerKey,
                page: loaded,
                // Wiki bodies honour the same reader preference as posts.
                profile: GfRichContentTypography.of(
                  context,
                  userScale: ref.watch(contentFontScaleProvider),
                ),
                baseUrl: Uri.parse(
                  ref.read(apiClientProvider).baseUrl,
                ).resolve('/wiki/${encodeWikiPath(widget.wikiPath)}'),
                scrollController: _scrollController,
                htmlKey: _htmlKey,
                constrainMeasure: baseMetrics.supportsSplitView,
                onLinkTap: _handleLinkTap,
                onImageTap: _openImageViewer,
              );

              final useRail = showingSidebar && baseMetrics.usesSideThumbRail;
              return Stack(
                children: <Widget>[
                  GfAdaptiveSplitView(
                    key: WikiPage.duoSplitKey,
                    preset: GfSplitPreset.wiki,
                    metrics: effectiveMetrics,
                    showDetailOnSinglePane: true,
                    master: _tocList(loaded.toc),
                    detail: reader,
                    railSlot: SafeArea(
                      left: false,
                      right: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 12, 10, 20),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            GfGlassIconButton.regular(
                              key: WikiPage.floatingActionBarKey,
                              symbol: 'search',
                              tooltip: l10n.commonSearch,
                              onPressed: () =>
                                  context.push('/search?scope=wiki'),
                            ),
                            const SizedBox(height: 10),
                            GfGlassIconButton.regular(
                              symbol: 'arrow-up',
                              tooltip: l10n.commonBackToTop,
                              onPressed: () {
                                if (_scrollController.hasClients) {
                                  _scrollController.animateTo(
                                    0,
                                    duration: GfMotion.duration(
                                      context,
                                      GfMotion.layout,
                                    ),
                                    curve: GfMotion.enterCurve,
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!useRail)
                    Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: SafeArea(
                      minimum: baseMetrics.singlePaneInsets(
                        constraints.maxWidth,
                      ),
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Center(
                          child: GfGlassSurface.regular(
                            key: WikiPage.floatingActionBarKey,
                            shape: GfGlassShape.capsule,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                if (loaded.toc.isNotEmpty && !showingSidebar)
                                  Builder(
                                    builder: (BuildContext anchorContext) =>
                                        TextButton.icon(
                                          key: WikiPage.tocPopoverButtonKey,
                                          style: TextButton.styleFrom(
                                            foregroundColor: colors.textPrimary,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 10,
                                            ),
                                          ),
                                          icon: const GfSymbol(
                                            'list',
                                            size: 18,
                                          ),
                                          label: GfText(l10n.wikiToc),
                                          onPressed: () => _openTocPopover(
                                            anchorContext,
                                            loaded.toc,
                                          ),
                                        ),
                                  ),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: colors.textPrimary,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                  ),
                                  icon: const GfSymbol('search', size: 18),
                                  label: GfText(l10n.commonSearch),
                                  onPressed: () =>
                                      context.push('/search?scope=wiki'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
    return GfStatusBarScrollToTop(
      scrollController: _scrollController,
      child: scaffold,
    );
  }
}

/// 正文阅读面(web `.gf-card` + `.gf-prose-post` 的移动端形态):
/// 服务端渲染 HTML 配 Gf 排版,底部 meta 脚注。
class _WikiProse extends StatelessWidget {
  const _WikiProse({
    super.key,
    required this.page,
    required this.profile,
    required this.baseUrl,
    required this.scrollController,
    required this.htmlKey,
    this.constrainMeasure = false,
    required this.onLinkTap,
    required this.onImageTap,
  });

  final WikiPageDetail page;
  final GfRichContentTypography profile;
  final Uri baseUrl;
  final ScrollController scrollController;
  final GlobalKey<HtmlWidgetState> htmlKey;
  final bool constrainMeasure;
  final Future<bool> Function(String url) onLinkTap;
  final void Function(String url) onImageTap;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final GfRadii radii = GfTheme.radiiOf(context);
    final Color faint = colors.textSecondary;

    final Widget body;
    if (page.content.trim().isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: GfText(
            l10n.commonEmpty,
            style: typography.small.copyWith(color: colors.textSecondary),
          ),
        ),
      );
    } else {
      // 服务端 rendered HTML 仍是唯一数据源(保留 heading id/TOC/相对 URL),
      // 排版、代码块与表格策略来自共享 rich content profile。
      body = GfHtmlContent(
        html: page.content,
        profile: profile,
        htmlKey: htmlKey,
        baseUrl: baseUrl,
        factoryBuilder: () => _WikiHtmlFactory(baseUrl),
        onTapUrl: onLinkTap,
        customWidgetBuilder: (element) {
          if (element.localName != 'img') return null;
          final String? src = element.attributes['src'];
          // data: URI 交给 fwfh 内置 data-image 渲染,不当作网络图处理。
          if (src == null || src.isEmpty || src.startsWith('data:')) {
            return null;
          }
          final String resolved = resolveApiAssetUrl(src);
          final String? alt = element.attributes['alt'];
          return Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            alignment: Alignment.center,
            child: GestureDetector(
              onTap: () => onImageTap(resolved),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: colors.line),
                  borderRadius: BorderRadius.circular(radii.box),
                ),
                clipBehavior: Clip.antiAlias,
                child: GfNetworkImage(
                  resolved,
                  fit: BoxFit.contain,
                  cacheWidth:
                      (MediaQuery.sizeOf(context).width *
                              MediaQuery.devicePixelRatioOf(context))
                          .round(),
                  semanticLabel: alt,
                ),
              ),
            ),
          );
        },
      );
    }

    final Widget panel = GfPanel(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            body,
            const SizedBox(height: 14),
            GfDivider(),
            const SizedBox(height: 12),
            Wrap(
              spacing: 18,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                _MetaItem(
                  symbol: 'clock',
                  text: formatDateTime(page.updatedAt),
                  faint: faint,
                ),
                _MetaItem(
                  symbol: 'eye',
                  text: l10n.wikiViewCount(page.viewCount),
                  faint: faint,
                ),
                _MetaItem(
                  symbol: 'heart',
                  text: formatNumber(page.likeCount),
                  faint: faint,
                ),
              ],
            ),
          ],
        ),
      ),
    );

    return ListView(
      key: const Key('wiki-page-scroll'),
      controller: scrollController,
      padding: EdgeInsets.only(bottom: 84 + MediaQuery.paddingOf(context).bottom),
      children: <Widget>[
        if (constrainMeasure)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: panel,
            ),
          )
        else
          panel,
      ],
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.symbol,
    required this.text,
    required this.faint,
  });

  final String symbol;
  final String text;
  final Color faint;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        GfSymbol(symbol, size: 13, color: faint),
        const SizedBox(width: 4),
        GfText(
          text,
          style: GfTheme.typographyOf(context).caption.copyWith(color: faint),
        ),
      ],
    );
  }
}

/// 详情加载骨架:标题行 + 正文段落块 + 脚注分隔线。
class _WikiPageSkeleton extends StatelessWidget {
  const _WikiPageSkeleton();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: const <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                GfSkeleton(width: 200, height: 22, radius: 6),
                SizedBox(height: 16),
                GfSkeleton(height: 14, radius: 5),
                SizedBox(height: 8),
                GfSkeleton(height: 14, radius: 5),
                SizedBox(height: 8),
                GfSkeleton(width: 240, height: 14, radius: 5),
                SizedBox(height: 18),
                GfSkeleton(width: 140, height: 18, radius: 5),
                SizedBox(height: 12),
                GfSkeleton(height: 14, radius: 5),
                SizedBox(height: 8),
                GfSkeleton(height: 14, radius: 5),
                SizedBox(height: 8),
                GfSkeleton(width: 220, height: 14, radius: 5),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// With a base URL, HTML links arrive as absolute URLs, but scrollToAnchor
/// still dispatches a bare fragment. Both forms must resolve the decoded ID.
class _WikiHtmlFactory extends GfHtmlWidgetFactory {
  _WikiHtmlFactory(this.pageUri);
  final Uri pageUri;

  @override
  Future<bool> onTapUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri != null &&
        uri.hasFragment &&
        (url.startsWith('#') || uri.removeFragment() == pageUri)) {
      return onTapAnchorWrapper(decodeWikiAnchor(uri.fragment));
    }
    return super.onTapUrl(url);
  }
}
