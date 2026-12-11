import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../server_messages.dart';
import '../../theme/glass_preferences_provider.dart';
import '../../widgets/app_refresh_indicator.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/status_views.dart';
import '../../widgets/topic_list.dart';
import '../topic/topic_page.dart';

/// 分类页(web CategoryPage.vue 的移动端形态)。
class CategoryPage extends ConsumerStatefulWidget {
  const CategoryPage({super.key, required this.slug, required this.categoryId});

  final String slug;
  final int categoryId;

  @override
  ConsumerState<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends ConsumerState<CategoryPage> {
  AsyncValue<CategoryPageProps> _page = const AsyncValue.loading();
  final List<TopicPayload> _topics = <TopicPayload>[];
  final GfScrollToTopController _scrollToTopController =
      GfScrollToTopController();
  final GlobalKey _masterKey = GlobalKey();
  final Map<int, GlobalKey> _embeddedTopicKeys = <int, GlobalKey>{};
  bool _loadingMore = false;
  GfTopicFeedMode _feedMode = GfTopicFeedMode.card;
  bool _pinnedExpanded = false;
  int? _selectedTopicId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  GlobalKey _topicKeyFor(int topicId) {
    _embeddedTopicKeys.removeWhere((id, _) => id != topicId);
    return _embeddedTopicKeys.putIfAbsent(topicId, GlobalKey.new);
  }

  void _selectSplitTopic(TopicPayload topic) {
    if (_selectedTopicId == topic.id) return;
    setState(() => _selectedTopicId = topic.id);
  }

  void _toggleFeedMode() {
    setState(() {
      _feedMode = _feedMode == GfTopicFeedMode.card
          ? GfTopicFeedMode.list
          : GfTopicFeedMode.card;
    });
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _page = const AsyncValue.loading());
    try {
      final PagePayload payload = await ref
          .read(pageRepositoryProvider)
          .category(widget.slug, widget.categoryId);
      if (!mounted) return;
      final props = parsePageProps<CategoryPageProps>(payload);
      if (props == null) {
        setState(
          () => _page = AsyncValue.error(
            AppLocalizations.of(context).commonParseFailed,
            StackTrace.current,
          ),
        );
        return;
      }
      setState(() {
        _page = AsyncValue.data(props);
        _topics.clear();
        _topics.addAll(props.topics);
      });
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _page = AsyncValue.error(e, st));
    }
  }

  Future<void> _loadMore() async {
    final CategoryPageProps? props = _page.value;
    if (props == null || !props.pagination.hasNext || _loadingMore) return;
    final String nextUrl = props.pagination.nextUrl;
    if (nextUrl.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      // 真实分页:按后端 nextUrl 请求下一页(页面级数据通道)。
      final PagePayload payload = await ref
          .read(pageRepositoryProvider)
          .fetch(nextUrl);
      if (!mounted) return;
      final CategoryPageProps? next = parsePageProps<CategoryPageProps>(
        payload,
      );
      if (next != null && next.topics.isNotEmpty) {
        setState(() {
          final seen = _topics.map((topic) => topic.id).toSet();
          _topics.addAll(next.topics.where((topic) => seen.add(topic.id)));
          _page = AsyncValue.data(next);
        });
      }
    } catch (_) {
      // 加载更多失败静默(用户可再次点击)。
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Widget _buildMasterScaffold(
    BuildContext context, {
    required bool useSplit,
    required bool showSideRailSlot,
  }) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: GfAppBar(
        style: GfAppBarStyle.floatingGlass,
        automaticallyImplyLeading: !showSideRailSlot,
        title: GfText(
          _page.valueOrNull?.category.name ?? l10n.categoryTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (!showSideRailSlot)
            GfGlassIconButton.regular(
              tooltip: _feedMode == GfTopicFeedMode.card
                  ? l10n.homeFeedSwitchToList
                  : l10n.homeFeedSwitchToCard,
              symbol: _feedMode == GfTopicFeedMode.card
                  ? 'list-square'
                  : 'layout-grid',
              size: 40,
              iconSize: 19,
              onPressed: _toggleFeedMode,
            ),
        ],
      ),
      body: _page.when(
        loading: () => const GfTopicFeedSkeleton(),
        error: (e, _) => GfErrorRetry(
          message: resolveErrorMessage(l10n, e),
          onRetry: _load,
        ),
        data: (props) {
          final double topInset =
              MediaQuery.paddingOf(context).top + kToolbarHeight;
          final double bottomInset = MediaQuery.paddingOf(context).bottom;
          final bool collapsePinned = props.sort == 'latest';
          final int pinnedCount = collapsePinned
              ? _topics.where((topic) => topic.pinWeight > 0).length
              : 0;
          final Widget? descriptionHeader = props.category.description.isEmpty
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                  padding: const EdgeInsets.fromLTRB(
                    GfSpace.gutter,
                    GfSpace.md,
                    GfSpace.gutter,
                    GfSpace.md,
                  ),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                      horizontal: GfSpace.md + 2,
                      vertical: GfSpace.sm + 2,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceTonal,
                      borderRadius: BorderRadius.circular(GfRadius.md),
                        ),
                        child: GfText(
                          props.category.description,
                      style: GfTheme.typographyOf(context).subhead.copyWith(
                            height: 1.45,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    GfDivider(color: colors.separator),
                  ],
                );
          final Widget feed = GfScrollToTop(
            controller: _scrollToTopController,
            semanticLabel: l10n.commonBackToTop,
            builder: (_, ScrollController controller) => AppRefreshIndicator(
              onRefresh: () => _load(silent: true),
              child: GfTopicList(
                controller: controller,
                padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
                header: descriptionHeader,
                loading: _loadingMore,
                topics: _topics,
                collapsePinned: collapsePinned,
                pinnedExpanded: _pinnedExpanded,
                onPinnedExpandedChanged: (expanded) =>
                    setState(() => _pinnedExpanded = expanded),
                selectedTopicId: useSplit ? _selectedTopicId : null,
                onSelectTopic: useSplit ? _selectSplitTopic : null,
                feedMode: _feedMode,
                stickerLibrary: ref.watch(stickerLibraryProvider),
                hiddenCategoryId: widget.categoryId,
                hasMore: props.pagination.hasNext,
                onLoadMore: _loadMore,
              ),
            ),
          );
          if (pinnedCount <= 1) return feed;
          return Stack(
            children: [
              feed,
              PositionedDirectional(
                end: 14,
                bottom: math.max(12.0, bottomInset) + 8,
                child: GfFloatingStatusPill(
                  key: const ValueKey<String>('category-pinned-status-pill'),
                  collapsible: true,
                  collapsed: !_pinnedExpanded,
                  symbol: 'pin-filled',
                  count: pinnedCount,
                  label: _pinnedExpanded
                      ? l10n.announcementCollapseAction
                      : l10n.homePinnedTopics(pinnedCount),
                  onPressed: () =>
                      setState(() => _pinnedExpanded = !_pinnedExpanded),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDuoRailSlot(
    BuildContext context,
    FoldableLayoutMetrics metrics,
  ) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final double topClearance =
        math.max(MediaQuery.paddingOf(context).top, 16.0) +
        (metrics.windowClass == GfWindowClass.duoInnerLandscape ? 112.0 : 12.0);
    final double bottomClearance =
        math.max(MediaQuery.paddingOf(context).bottom, 16.0) + 12.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, topClearance, 12, bottomClearance),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          GfGlassIconButton.regular(
            key: const ValueKey<String>('category-rail-back'),
            symbol: 'chevron-left',
            tooltip: l10n.commonBack,
            size: 48,
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/');
              }
            },
          ),
          const SizedBox(height: 12),
          GfGlassIconButton.regular(
            key: const ValueKey<String>('category-rail-feed-mode'),
            symbol: _feedMode == GfTopicFeedMode.card
                ? 'list-square'
                : 'layout-grid',
            tooltip: _feedMode == GfTopicFeedMode.card
                ? l10n.homeFeedSwitchToList
                : l10n.homeFeedSwitchToCard,
            size: 48,
            onPressed: _toggleFeedMode,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final FoldableLayoutMetrics ambientMetrics = FoldableLayoutMetrics.of(
      context,
    );
    final GfVerticalBarEdge? railEdgeOverride = ref.watch(
      railEdgeOverrideProvider,
    );
    final GfGlassClarity userClarity = ref.watch(glassClarityProvider);
    final Widget body = LayoutBuilder(
      builder: (context, constraints) {
        final FoldableLayoutMetrics effectiveMetrics =
            (ambientMetrics.size.width - constraints.maxWidth).abs() < 0.5 &&
                (ambientMetrics.size.height - constraints.maxHeight).abs() < 0.5
            ? ambientMetrics
            : FoldableLayoutMetrics.fromContext(
                context,
                sizeOverride: constraints.biggest,
                nativeWindow: ambientMetrics.nativeWindow,
                opticalEnvironment: ambientMetrics.opticalEnvironment,
                userRailEdgeOverride: railEdgeOverride,
                userClarity: userClarity,
              );
        final bool useSplit =
            effectiveMetrics.supportsSplitView &&
            effectiveMetrics.textScale <= 1.4;
        final bool showSideRailSlot =
            useSplit && effectiveMetrics.usesSideThumbRail;
        final Widget master = KeyedSubtree(
          key: _masterKey,
          child: _buildMasterScaffold(
            context,
            useSplit: useSplit,
            showSideRailSlot: showSideRailSlot,
          ),
        );
        final int? selectedId = _selectedTopicId;
        if (useSplit) {
          return GfAdaptiveSplitView(
            preset: GfSplitPreset.forum,
            metrics: effectiveMetrics,
            master: MediaQuery.removePadding(
              context: context,
              removeRight: true,
              child: master,
            ),
            detail: selectedId == null
                ? null
                : MediaQuery.removePadding(
                    context: context,
                    removeLeft: true,
                    child: TopicPage(
                      key: _topicKeyFor(selectedId),
                      topicId: selectedId,
                      embedded: true,
                      onExpandFullScreen: () => context.push('/p/$selectedId'),
                    ),
                  ),
            emptyDetail: _CategorySplitEmptyDetail(l10n: l10n),
            railSlot: showSideRailSlot
                ? _buildDuoRailSlot(context, effectiveMetrics)
                : null,
          );
        }
        if (selectedId != null) {
          return Stack(
            fit: StackFit.expand,
            children: [
              Offstage(offstage: true, child: master),
              TopicPage(
                key: _topicKeyFor(selectedId),
                topicId: selectedId,
                embedded: true,
                onBackOverride: () => setState(() => _selectedTopicId = null),
                onExpandFullScreen: () => context.push('/p/$selectedId'),
              ),
            ],
          );
        }
        return master;
      },
    );
    return GfStatusBarScrollToTop(
      controller: _scrollToTopController,
      child: body,
    );
  }
}

class _CategorySplitEmptyDetail extends StatelessWidget {
  const _CategorySplitEmptyDetail({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    return ColoredBox(
      key: const ValueKey<String>('category-split-empty-detail'),
      color: colors.canvasGrouped,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GfGlassSurface.regular(
              shape: GfGlassShape.circle,
              elevation: false,
              padding: const EdgeInsets.all(16),
              child: GfSymbol(
                'message-circle',
                size: 28,
                color: colors.iconMuted,
              ),
            ),
            const SizedBox(height: 12),
            GfText(
              l10n.topicTitle,
              style: typography.bodyStrong.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
