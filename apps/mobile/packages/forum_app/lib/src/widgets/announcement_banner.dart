import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../l10n/app_localizations.dart';
import '../link_navigation.dart';
import '../providers.dart';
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
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      decoration: BoxDecoration(
        color: colors.surfaceTonal,
        borderRadius: BorderRadius.circular(12),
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
          child: AnimatedSize(
            duration: GfMotion.duration(context, GfMotion.layout),
            curve: GfMotion.layoutCurve,
            alignment: Alignment.topCenter,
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
    return InkWell(
      key: const Key('announcement-collapsed-tap'),
      onTap: () => _setCollapsed(false),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          children: [
            ExcludeSemantics(
              child: GfSymbol('bell', size: 15, color: colors.primary),
            ),
            const SizedBox(width: 6),
            GfText(
              l10n.announcementLabel,
              style: TextStyle(
                fontSize: 12,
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
            const SizedBox(width: 8),
            Expanded(
              child: GfText(
                snippet,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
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
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: ExcludeSemantics(
              child: GfSymbol('bell', size: 16, color: colors.primary),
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
                    GfText(
                      l10n.announcementLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.primary,
                      ),
                    ),
                    if (item.title.trim().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: GfText(
                          item.title.trim(),
                          style: type.bodyStrong.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.1,
                            color: colors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ] else
                      const Spacer(),
                    Semantics(
                      button: true,
                      label: l10n.announcementCollapse,
                      child: InkWell(
                        key: const Key('announcement-collapse-btn'),
                        onTap: () => _setCollapsed(true),
                        borderRadius: BorderRadius.circular(GfRadius.xs),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GfText(
                                l10n.announcementCollapseAction,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 2),
                              RotatedBox(
                                quarterTurns: 2,
                                child: GfSymbol(
                                  'chevron-down',
                                  size: 12,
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
                const SizedBox(height: 6),
                if (item.html.trim().isNotEmpty)
                  HtmlWidget(
                    item.html,
                    baseUrl: Uri.parse(ref.read(apiClientProvider).baseUrl),
                    textStyle: type.body.copyWith(
                      fontSize: 13,
                      height: 1.45,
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
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Semantics(
                          selected: i == _current,
                          label: l10n.announcementItem(i + 1),
                          child: GestureDetector(
                            key: Key('announcement-dot-$i'),
                            onTap: () {
                              setState(() => _current = i);
                              _restart();
                            },
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                right: 6,
                                top: 3,
                                bottom: 3,
                              ),
                              child: AnimatedContainer(
                                duration: GfMotion.duration(
                                  context,
                                  GfMotion.selection,
                                ),
                                curve: GfMotion.layoutCurve,
                                width: i == _current ? 16.0 : 5.0,
                                height: 4.5,
                                decoration: BoxDecoration(
                                  color: i == _current
                                      ? colors.primary
                                      : colors.baseContent.withValues(
                                          alpha: 0.22,
                                        ),
                                  borderRadius: BorderRadius.circular(2.5),
                                ),
                              ),
                            ),
                          ),
                        ),
                      const Spacer(),
                      InkWell(
                        key: const Key('announcement-prev-btn'),
                        onTap: () {
                          setState(
                            () => _current =
                                (_current - 1 + items.length) % items.length,
                          );
                          _restart();
                        },
                        borderRadius: BorderRadius.circular(GfRadius.xs),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: GfSymbol(
                            'chevron-left',
                            size: 13,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        key: const Key('announcement-next-btn'),
                        onTap: () {
                          setState(
                            () => _current = (_current + 1) % items.length,
                          );
                          _restart();
                        },
                        borderRadius: BorderRadius.circular(GfRadius.xs),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: GfSymbol(
                            'chevron-right',
                            size: 13,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
