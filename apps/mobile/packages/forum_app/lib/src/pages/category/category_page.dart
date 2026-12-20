import 'dart:math' as math;

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../question_state.dart';
import '../../server_messages.dart';
import '../../theme/glass_preferences_provider.dart';
import '../../widgets/app_refresh_indicator.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/status_views.dart';
import '../../widgets/topic_list.dart';
import '../topic/topic_page.dart';
import '../topic/topic_selection_prompt.dart';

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
  bool _refreshing = false;
  bool _questionsDirty = false;
  String _sort = '';
  int _loadRevision = 0;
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
    final revision = ++_loadRevision;
    final epoch = ref.read(offlineCacheEpochProvider);
    bool current() => revision == _loadRevision &&
        epoch == ref.read(offlineCacheEpochProvider);
    setState(() {
      _loadingMore = false;
      _refreshing = true;
      if (!silent) _page = const AsyncValue.loading();
    });
    try {
      final PagePayload payload = await ref
          .read(pageRepositoryProvider)
          .category(widget.slug, widget.categoryId, sort: _sort);
      if (!mounted || !current()) return;
      final props = parsePageProps<CategoryPageProps>(payload);
      if (props == null || props.category.id != widget.categoryId) {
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
        _questionsDirty = false;
      });
    } catch (e, st) {
      if (!mounted || !current()) return;
      if (silent && _page.hasValue) {
        showGfToast(
          context,
          AppLocalizations.of(context).refreshFailedRetained,
          error: true,
        );
        return;
      }
      setState(() => _page = AsyncValue.error(e, st));
    } finally {
      if (mounted && revision == _loadRevision) {
        setState(() => _refreshing = false);
      }
    }
  }

  Future<void> _loadMore() async {
    if (_refreshing) return;
    if (_questionsDirty) {
      // A question change can move rows across pages, so the retained nextUrl
      // is no longer a safe offset. Retry page one instead of appending.
      await _load(silent: true);
      return;
    }
    final CategoryPageProps? props = _page.value;
    if (props == null || !props.pagination.hasNext || _loadingMore) return;
    final String nextUrl = props.pagination.nextUrl;
    if (nextUrl.isEmpty) return;
    final revision = _loadRevision;
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() => _loadingMore = true);
    try {
      // 真实分页:按后端 nextUrl 请求下一页(页面级数据通道)。
      final PagePayload payload = await ref
          .read(pageRepositoryProvider)
          .fetch(nextUrl);
      if (!mounted ||
          revision != _loadRevision ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      final CategoryPageProps? next = parsePageProps<CategoryPageProps>(
        payload,
      );
      if (next != null &&
          next.sort == props.sort &&
          next.category.id == widget.categoryId) {
        setState(() {
          final seen = _topics.map((topic) => topic.id).toSet();
          _topics.addAll(next.topics.where((topic) => seen.add(topic.id)));
          _page = AsyncValue.data(next);
        });
      }
    } catch (_) {
      // 加载更多失败静默(用户可再次点击)。
    } finally {
      if (mounted && revision == _loadRevision) {
        setState(() => _loadingMore = false);
      }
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
        title: Tooltip(
          message: l10n.commonBackToTop,
          child: Semantics(
            button: true,
            child: InkWell(
              key: const ValueKey('category-title-scroll-to-top'),
              onTap: _scrollToTopController.scrollToTop,
              borderRadius: BorderRadius.circular(GfRadius.md),
              child: Container(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                alignment: Alignment.center,
                child: GfText(
                  _page.valueOrNull?.category.name ?? l10n.categoryTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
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
          final hasFilters = props.tabs.any((tab) => isQuestionFeed(tab.key));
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
          return GfScrollToTop(
            showButton: false,
            controller: _scrollToTopController,
            semanticLabel: l10n.commonBackToTop,
            builder: (_, ScrollController controller) => AppRefreshIndicator(
              onRefresh: () => _load(silent: true),
              child: GfTopicList(
                controller: controller,
                padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
                header: !hasFilters
                    ? descriptionHeader
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ?descriptionHeader,
                          GfTabBar(
                            tabs: [
                              for (final tab in props.tabs)
                                if (tab.key == 'latest' ||
                                    tab.key == 'new' ||
                                    isQuestionFeed(tab.key))
                                  GfTab(
                                    value: tab.key,
                                    label: switch (tab.key) {
                                      'solved' => l10n.questionSolved,
                                      'unsolved' => l10n.questionUnsolved,
                                      'new' => l10n.sortNew,
                                      _ => l10n.sortLatest,
                                    },
                                  ),
                            ],
                            selected: props.sort,
                            onSelected: (value) {
                              if (value == props.sort) return;
                              _sort = value == 'latest' ? '' : value as String;
                              _questionsDirty = false;
                              _load();
                            },
                          ),
                        ],
                      ),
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
    ref.listen(questionChangeProvider, (_, change) {
      if (change == null) return;
      setState(() {
        change.applyTo(_topics, _sort);
        if (isQuestionFeed(_sort)) _questionsDirty = true;
      });
      if (isQuestionFeed(_sort) || _loadingMore || _page.isLoading) {
        _load(silent: true);
      }
    });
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
        return GfAdaptiveSplitView(
          preset: GfSplitPreset.forum,
          metrics: useSplit
              ? effectiveMetrics
              : FoldableLayoutMetrics.resolve(
                  size: Size(
                    math.min(constraints.maxWidth, 720),
                    constraints.maxHeight,
                  ),
                  textScale: effectiveMetrics.textScale,
                  nativeWindow: effectiveMetrics.nativeWindow,
                ),
          showDetailOnSinglePane: selectedId != null,
          master: master,
          detail: selectedId == null
              ? null
              : TopicPage(
                  key: _topicKeyFor(selectedId),
                  topicId: selectedId,
                  embedded: true,
                  onBackOverride: () => setState(() => _selectedTopicId = null),
                  onExpandFullScreen: () => context.push('/p/$selectedId'),
                ),
          emptyDetail: const TopicSelectionPrompt(
            key: ValueKey('category-split-empty-detail'),
          ),
          railSlot: showSideRailSlot
              ? _buildDuoRailSlot(context, effectiveMetrics)
              : null,
        );
      },
    );
    return GfStatusBarScrollToTop(
      controller: _scrollToTopController,
      child: body,
    );
  }
}
