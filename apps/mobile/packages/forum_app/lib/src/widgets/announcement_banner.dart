import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../l10n/app_localizations.dart';
import '../link_navigation.dart';
import '../providers.dart';
import 'feed_disclosure.dart';
import 'rich_content/gf_html_content.dart';

/// 首页公告栏：轻量信息条，保留展开、折叠与多公告导航。
class AnnouncementBanner extends ConsumerStatefulWidget {
  const AnnouncementBanner({
    super.key,
    required this.announcement,
    this.collapsed,
    this.onCollapsedChanged,
  });

  final AnnouncementPayload announcement;

  /// Optional shared state supplied by the host feed. When omitted, the
  /// banner keeps its own state for standalone uses and tests.
  final bool? collapsed;
  final ValueChanged<bool>? onCollapsedChanged;

  @override
  ConsumerState<AnnouncementBanner> createState() => _AnnouncementBannerState();

  /// Displayable items; the banner renders nothing when this is empty.
  static List<AnnouncementItemPayload> itemsOf(
    AnnouncementPayload announcement,
  ) {
    if (!announcement.enabled) return const [];
    final items = (announcement.items ?? const <AnnouncementItemPayload>[])
        .where(
          (item) => item.title.trim().isNotEmpty || item.html.trim().isNotEmpty,
        )
        .toList();
    if (items.isEmpty && announcement.html.trim().isNotEmpty) {
      items.add(
        AnnouncementItemPayload(
          id: 'legacy',
          title: '',
          html: announcement.html,
        ),
      );
    }
    return items;
  }
}

class _AnnouncementBannerState extends ConsumerState<AnnouncementBanner>
    with AutomaticKeepAliveClientMixin<AnnouncementBanner> {
  Timer? _timer;
  int _current = 0;
  bool _isCollapsed = false;

  bool get _collapsed => widget.collapsed ?? _isCollapsed;

  void _setCollapsed(bool value) {
    if (widget.collapsed != null) {
      widget.onCollapsedChanged?.call(value);
      return;
    }
    setState(() => _isCollapsed = value);
  }

  @override
  bool get wantKeepAlive => true;

  List<AnnouncementItemPayload> get _items =>
      AnnouncementBanner.itemsOf(widget.announcement);

  @override
  void initState() {
    super.initState();
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    if (_items.length > 1) {
      _timer = Timer.periodic(const Duration(seconds: 5), (_) {
        if (!mounted ||
            MediaQuery.accessibleNavigationOf(context) ||
            MediaQuery.disableAnimationsOf(context)) {
          return;
        }
        setState(() => _current = (_current + 1) % _items.length);
      });
    }
  }

  @override
  void didUpdateWidget(covariant AnnouncementBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.announcement != widget.announcement) {
      _current = 0;
      _restart();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// 公告正文的链接与帖子正文走同一套跳转规则（issue #1381）：同站链接应用内
  /// 跳转，映射不到的同站链接与外链一样外开系统浏览器（外链先过确认层）。
  Future<bool> _open(String url) async {
    await LinkNavigation.open(
      context,
      url,
      baseUrl: ref.read(apiClientProvider).baseUrl,
    );
    return true;
  }

  String _snippetFor(AnnouncementItemPayload item) {
    final title = item.title.trim();
    final bodyText = _stripHtml(item.html);
    if (title.isNotEmpty && bodyText.isNotEmpty) {
      return '$title：$bodyText';
    }
    if (title.isNotEmpty) return title;
    return bodyText;
  }

  static String _stripHtml(String html) {
    if (html.isEmpty) return '';
    return html
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    // The banner lives inside a lazy ListView. Keep its interaction state
    // alive while it is scrolled out of the viewport.
    super.build(context);
    final items = _items;
    if (items.isEmpty) return const SizedBox.shrink();
    if (_current >= items.length) _current = 0;
    final item = items[_current];
    final colors = GfTheme.colorsOf(context);
    final type = GfTheme.typographyOf(context);
    final l10n = AppLocalizations.of(context);

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 3),
      decoration: BoxDecoration(
        color: colors.surfaceTonal,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          onHorizontalDragEnd: (details) {
            if (items.length <= 1) return;
            final velocity = details.primaryVelocity ?? 0;
            if (velocity < -120) {
              setState(() => _current = (_current + 1) % items.length);
              _restart();
            } else if (velocity > 120) {
              setState(
                () => _current = (_current - 1 + items.length) % items.length,
              );
              _restart();
            }
          },
          child: feedDisclosure(
            context,
            child: _collapsed
                ? _buildCollapsed(context, item, colors, l10n)
                : _buildExpanded(context, item, items, colors, type, l10n),
          ),
        ),
      ),
    );
  }

  Widget _buildCollapsed(
    BuildContext context,
    AnnouncementItemPayload item,
    GfColors colors,
    AppLocalizations l10n,
  ) {
    final snippet = _snippetFor(item);
    final showLabel = MediaQuery.textScalerOf(context).scale(13) <= 18;
    return InkWell(
      key: const Key('announcement-collapsed-tap'),
      onTap: () => _setCollapsed(false),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          children: [
            Semantics(
              label: showLabel ? null : l10n.announcementLabel,
              excludeSemantics: true,
              child: GfSymbol('bell', size: 16, color: colors.primary),
            ),
            if (showLabel) ...[
              const SizedBox(width: 6),
              GfText(
                l10n.announcementLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: gfHairline(context),
                height: 11,
                color: colors.separator,
              ),
            ],
            const SizedBox(width: 8),
            Expanded(
              child: GfText(
                snippet,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Semantics(
              label: l10n.announcementExpand,
              button: true,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: GfSymbol(
                  'chevron-down',
                  size: 14,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExpanded(
    BuildContext context,
    AnnouncementItemPayload item,
    List<AnnouncementItemPayload> items,
    GfColors colors,
    GfTypography type,
    AppLocalizations l10n,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 44,
            child: Center(
              child: ExcludeSemantics(
                child: GfSymbol('bell', size: 16, color: colors.primary),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          GfText(
                            l10n.announcementLabel,
                            style: type.caption.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colors.primary,
                            ),
                          ),
                          if (item.title.trim().isNotEmpty)
                            GfText(
                              item.title.trim(),
                              style: type.bodyStrong.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: l10n.announcementCollapse,
                      child: InkWell(
                        key: const Key('announcement-collapse-btn'),
                        onTap: () => _setCollapsed(true),
                        borderRadius: BorderRadius.circular(GfRadius.xs),
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (MediaQuery.textScalerOf(context).scale(13) <=
                                  18) ...[
                                GfText(
                                  l10n.announcementCollapseAction,
                                  style: type.caption.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 2),
                              ],
                              RotatedBox(
                                quarterTurns: 2,
                                child: GfSymbol(
                                  'chevron-down',
                                  size: 16,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                if (item.html.trim().isNotEmpty)
                  HtmlWidget(
                    item.html,
                    baseUrl: Uri.parse(ref.read(apiClientProvider).baseUrl),
                    textStyle: type.body.copyWith(
                      fontSize: 15,
                      height: 1.5,
                      color: colors.textPrimary,
                    ),
                    customStylesBuilder: (element) =>
                        switch (element.localName) {
                          'a' => gfHtmlLinkStyles(colors),
                          'p' => {'margin': '0 0 4px'},
                          _ => null,
                        },
                    onTapUrl: _open,
                  ),
                if (items.length > 1) ...[
                  const SizedBox(height: 8),
                  _pageControls(context, items.length, colors, l10n),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pageControls(
    BuildContext context,
    int count,
    GfColors colors,
    AppLocalizations l10n,
  ) {
    void select(int index) {
      setState(() => _current = index % count);
      _restart();
    }

    final material = MaterialLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              // Slide the visible range with the selection. Smaller
              // edge dots indicate more pages without shrinking hit targets.
              final visible = (box.maxWidth ~/ 44).clamp(0, count);
              final first = (_current - visible ~/ 2).clamp(0, count - visible);
              final last = first + visible;
              return Row(
                children: [
                  for (var i = first; i < last; i++)
                    Semantics(
                      selected: i == _current,
                      button: true,
                      label: l10n.announcementItem(i + 1),
                      child: InkWell(
                        key: Key('announcement-dot-$i'),
                        onTap: () => select(i),
                        customBorder: const CircleBorder(),
                        child: SizedBox.square(
                          dimension: 44,
                          child: Center(
                            child: AnimatedContainer(
                              duration: GfMotion.duration(
                                context,
                                GfMotion.selection,
                              ),
                              curve: GfMotion.layoutCurve,
                              width: i == _current
                                  ? 18
                                  : (i == first && first > 0 ||
                                        i == last - 1 && last < count)
                                  ? 4
                                  : 7,
                              height: 6,
                              decoration: BoxDecoration(
                                color: i == _current
                                    ? colors.primary
                                    : colors.baseContent.withValues(alpha: .26),
                                borderRadius: BorderRadius.circular(3),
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
        ),
        GfIconButton(
          key: const Key('announcement-prev-btn'),
          symbol: 'chevron-left',
          tooltip: material.previousPageTooltip,
          onPressed: () => select(_current - 1),
        ),
        GfIconButton(
          key: const Key('announcement-next-btn'),
          symbol: 'chevron-right',
          tooltip: material.nextPageTooltip,
          onPressed: () => select(_current + 1),
        ),
      ],
    );
  }
}
