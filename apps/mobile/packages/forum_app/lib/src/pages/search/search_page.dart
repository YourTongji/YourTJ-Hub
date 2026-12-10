import 'dart:math' as math;
import 'package:html/parser.dart' show parseFragment;
import '../wiki/wiki_page.dart' show encodeWikiPath;

import '../../widgets/user_decoration.dart';
import '../../private_notes.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:ui_kit/ui_kit.dart';

import 'package:core/core.dart';

import '../../widgets/app_refresh_indicator.dart';
import '../../asset_url.dart';
import '../../server_messages.dart';

import '../../../l10n/app_localizations.dart';
import '../../format.dart';
import '../../layout_breakpoints.dart';
import '../../providers.dart';
import '../../local/writing_store.dart';
import '../../navigation/reading_window.dart';
import '../../navigation/tab_page_transition.dart';
import '../../navigation/tab_swipe_surface.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/status_views.dart';
import '../../widgets/topic_list.dart';

/// 论坛 / 课程 / Wiki 三个搜索范围共享同一个已提交查询。
/// Wiki 沿用现有接口；失败只影响各自的结果分组。
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({
    super.key,
    this.initialScope = 'all',
    this.initialQuery = '',
  });
  final String initialScope;
  final String initialQuery;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final TextEditingController _query = TextEditingController();
  AsyncValue<SearchPageProps>? _result;
  String _scope = 'all';
  WikiSearchResult? _wikiResult;
  String _submittedQuery = '';
  int _page = 1;
  bool _loadingMore = false;
  String? _loadMoreError;
  int _generation = 0;
  CancelToken? _searchCancel;
  CancelToken? _loadMoreCancel;
  List<String> _recent = [];
  int _historyGeneration = 0;
  String? _selectedKey;

  Future<void> _loadHistory() async {
    final generation = ++_historyGeneration;
    final epoch = ref.read(offlineCacheEpochProvider);
    try {
      final owner = await ref.read(writingScopeProvider.future);
      final recent = await ref.read(writingStoreProvider).history(owner);
      if (mounted &&
          generation == _historyGeneration &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        setState(() => _recent = recent);
      }
    } catch (_) {
      /* Search works without local storage. */
    }
  }

  Future<void> _remember(String query) async {
    final epoch = ref.read(offlineCacheEpochProvider);
    try {
      final owner = await ref.read(writingScopeProvider.future);
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      await ref.read(writingStoreProvider).remember(owner, query);
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        await _loadHistory();
      }
    } catch (_) {
      /* History is optional, never block a search. */
    }
  }

  Future<void> _forget(String query) async {
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() => _recent = [..._recent]..remove(query));
    try {
      final owner = await ref.read(writingScopeProvider.future);
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      await ref.read(writingStoreProvider).forget(owner, query);
    } catch (error) {
      // An account switch invalidates the write; the new session reloads.
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    }
    if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
      await _loadHistory();
    }
  }

  Future<void> _clearHistory() async {
    final epoch = ref.read(offlineCacheEpochProvider);
    try {
      final owner = await ref.read(writingScopeProvider.future);
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      await ref.read(writingStoreProvider).clearHistory(owner);
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        _historyGeneration++;
        setState(() => _recent = []);
      }
    } catch (error) {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    }
  }

  void _chooseType(String scope) {
    setState(() => _scope = scope);
    if (_query.text.trim().isNotEmpty) _search();
  }

  final GfScrollToTopController _scrollToTopController =
      GfScrollToTopController();

  @override
  void initState() {
    super.initState();
    _scope = _scopes.contains(widget.initialScope)
        ? widget.initialScope
        : 'all';
    _query.text = widget.initialQuery;
    _loadHistory();
    if (_query.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _search();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant SearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialScope == widget.initialScope &&
        oldWidget.initialQuery == widget.initialQuery) {
      return;
    }
    _clearSearch();
    _query.text = widget.initialQuery;
    if (_query.text.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _search();
        }
      });
    }
  }

  @override
  void dispose() {
    _searchCancel?.cancel('search page disposed');
    _loadMoreCancel?.cancel('search page disposed');
    _query.dispose();
    super.dispose();
  }

  void _clearSearch() {
    // Invalidates initial, refresh and pagination requests already in flight.
    _generation++;
    _searchCancel?.cancel('search cleared');
    _loadMoreCancel?.cancel('search cleared');
    _query.clear();
    setState(() {
      _result = null;
      _submittedQuery = '';
      _wikiResult = null;
      _scope = _scopes.contains(widget.initialScope)
          ? widget.initialScope
          : 'all';
      _page = 1;
      _loadingMore = false;
      _loadMoreError = null;
      _selectedKey = null;
    });
  }

  Future<(SearchPageProps, WikiSearchResult?)> _fetch(
    String query,
    CancelToken cancel,
  ) async {
    final scope = _scope;
    SearchPageProps? forum;
    WikiSearchResult? wiki;
    Object? forumError;
    bool wikiFailed = false;
    final forumRequest = () async {
      if (scope == 'wiki') return;
      try {
        forum = await ref
            .read(topicRepositoryProvider)
            .search(
              query: query,
              scope: scope == 'all' ? '' : scope,
              page: 1,
              cancelToken: cancel,
            );
      } catch (error) {
        forumError = error;
      }
    }();
    final wikiRequest = () async {
      if (scope != 'all' && scope != 'wiki') return;
      try {
        wiki = await ref
            .read(wikiRepositoryProvider)
            .search(query, limit: scope == 'all' ? 3 : 20, cancelToken: cancel);
        wikiFailed = wiki!.searchUnavailable;
      } catch (error) {
        if (scope == 'wiki') rethrow;
        wikiFailed = true;
      }
    }();
    await Future.wait([forumRequest, wikiRequest]);
    if (forumError != null &&
        (scope != 'all' || wiki == null || wikiFailed || wiki!.items.isEmpty)) {
      throw forumError!;
    }
    var props =
        forum ??
        SearchPageProps(
          query: query,
          scope: scope,
          topics: const [],
          users: const [],
          categories: const [],
          courses: const [],
          total: 0,
          usersTotal: 0,
          categoriesTotal: 0,
          coursesTotal: 0,
          totalPages: 1,
          pagination: const PaginationPayload(
            page: 1,
            hasNext: false,
            nextPage: 1,
            nextUrl: '',
          ),
        );
    props = props.copyWith(
      failedScopes: {
        ...?props.failedScopes,
        if (forumError != null ||
            (scope == 'all' && props.searchUnavailable == true)) ...[
          'topics',
          'users',
          'categories',
          'courses',
        ],
        if (wikiFailed && scope == 'all') 'wiki',
      }.toList(),
      searchUnavailable: scope == 'wiki'
          ? wikiFailed
          : props.searchUnavailable == true &&
                (wiki == null || wiki!.items.isEmpty),
    );
    return (props, wiki);
  }

  Future<void> _search({String? query}) async {
    final String q = query ?? _query.text.trim();
    if (q.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _remember(q);
    final epoch = ref.read(offlineCacheEpochProvider);
    final generation = ++_generation;
    _searchCancel?.cancel('search request superseded');
    _loadMoreCancel?.cancel('search query changed');
    final cancel = _searchCancel = CancelToken();
    setState(() {
      _submittedQuery = q;
      _result = const AsyncValue.loading();
      _page = 1;
      _loadingMore = false;
      _loadMoreError = null;
      _selectedKey = null;
    });
    try {
      final (props, wiki) = await _fetch(q, cancel);
      if (mounted &&
          generation == _generation &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        setState(() {
          _result = AsyncValue.data(props);
          _wikiResult = wiki;
        });
      }
    } catch (e, st) {
      if (mounted &&
          generation == _generation &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        setState(() => _result = AsyncValue.error(e, st));
      }
    } finally {
      if (identical(_searchCancel, cancel)) _searchCancel = null;
    }
  }

  Future<void> _loadMore() async {
    final SearchPageProps? props = _result?.value;
    if (props == null ||
        (_scope != 'all' && _scope != 'topics') ||
        _loadingMore ||
        _page >= props.totalPages) {
      return;
    }
    final epoch = ref.read(offlineCacheEpochProvider);
    final generation = _generation;
    final cancel = _loadMoreCancel = CancelToken();
    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });
    try {
      final SearchPageProps next = await ref
          .read(topicRepositoryProvider)
          .search(
            query: props.query,
            // Only topics paginate; keep the other aggregate groups intact.
            scope: 'topics',
            page: _page + 1,
            cancelToken: cancel,
          );
      if (mounted &&
          generation == _generation &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        if (next.searchUnavailable == true ||
            (next.failedScopes?.contains('topics') ?? false)) {
          setState(
            () =>
                _loadMoreError = AppLocalizations.of(context).searchUnavailable,
          );
          return;
        }
        setState(() {
          _page += 1;
          _result = AsyncValue.data(
            props.copyWith(
              topics: <TopicPayload>[...props.topics, ...next.topics],
              total: next.total,
              totalPages: next.totalPages,
              pagination: next.pagination,
            ),
          );
        });
      }
    } catch (error) {
      if (mounted &&
          generation == _generation &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        setState(
          () => _loadMoreError = resolveErrorMessage(
            AppLocalizations.of(context),
            error,
          ),
        );
      }
    } finally {
      if (identical(_loadMoreCancel, cancel)) _loadMoreCancel = null;
      if (mounted &&
          generation == _generation &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        setState(() => _loadingMore = false);
      }
    }
  }

  void _setScope(String scope) {
    if (scope == _scope) return;
    setState(() {
      _scope = scope;
      _selectedKey = null;
    });
    if (_submittedQuery.isNotEmpty) {
      _search(query: _submittedQuery);
    }
  }

  Future<void> _refresh() async {
    final String q = _submittedQuery;
    if (q.isEmpty) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    final generation = ++_generation;
    _searchCancel?.cancel('search refresh superseded');
    _loadMoreCancel?.cancel('search refresh superseded');
    final cancel = _searchCancel = CancelToken();
    setState(() => _loadingMore = false);
    try {
      final (props, wiki) = await _fetch(q, cancel);
      if (mounted &&
          generation == _generation &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        setState(() {
          _page = 1;
          _result = AsyncValue.data(props);
          _wikiResult = wiki;
          _loadMoreError = null;
        });
      }
    } catch (e, st) {
      if (mounted &&
          generation == _generation &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        if (_result?.hasValue == true) {
          showGfToast(
            context,
            AppLocalizations.of(context).refreshFailedRetained,
            error: true,
          );
        } else {
          setState(() => _result = AsyncValue.error(e, st));
        }
      }
    } finally {
      if (identical(_searchCancel, cancel)) _searchCancel = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(offlineCacheEpochProvider, (_, next) {
      _generation++;
      _searchCancel?.cancel('search session changed');
      _loadMoreCancel?.cancel('search session changed');
      _historyGeneration++;
      setState(() {
        _recent = [];
        _result = null;
        _submittedQuery = '';
        _wikiResult = null;
        _scope = _scopes.contains(widget.initialScope)
            ? widget.initialScope
            : 'all';
        _page = 1;
        _loadingMore = false;
        _loadMoreError = null;
        _selectedKey = null;
      });
      _loadHistory();
    });
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final bool canPop = Navigator.canPop(context);

    Widget buildSearchHeader() {
      return Padding(
        padding: EdgeInsetsDirectional.fromSTEB(canPop ? 8 : 16, 8, 16, 8),
        child: Row(
          children: <Widget>[
            if (canPop) ...<Widget>[
              GfGlassIconButton.regular(
                symbol: 'chevron-left',
                size: 40,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.maybePop(context),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: GfGlassSearchPill(
                controller: _query,
                autofocus: true,
                hintText: l10n.searchHint,
                clearLabel: l10n.courseCopyClearSearch,
                onSubmitted: (_) => _search(),
                onClear: _clearSearch,
              ),
            ),
          ],
        ),
      );
    }

    final scaffold = GfGlassGroup(
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide =
                      constraints.maxWidth >= widePageBreakpoint &&
                      MediaQuery.textScalerOf(context).scale(17) <= 25.5;
                  final FoldableLayoutMetrics baseMetrics =
                      FoldableLayoutScope.maybeOf(context) ??
                      FoldableLayoutMetrics.fromContext(
                        context,
                        sizeOverride: constraints.biggest,
                      );
                  final FoldableLayoutMetrics splitMetrics =
                      FoldableLayoutMetrics(
                        size: baseMetrics.size,
                        safeArea: baseMetrics.safeArea,
                        windowClass: baseMetrics.windowClass,
                        textScale: baseMetrics.textScale,
                        supportsSplitView: wide,
                        usesSideThumbRail: baseMetrics.usesSideThumbRail,
                        railEdge: baseMetrics.railEdge,
                        railWidth: baseMetrics.railWidth,
                        occlusionRects: baseMetrics.occlusionRects,
                        divisionRects: baseMetrics.divisionRects,
                        hingeRect: baseMetrics.hingeRect,
                        radialHudTopRightInset:
                            baseMetrics.radialHudTopRightInset,
                        opticalTier: baseMetrics.opticalTier,
                        usesOpticalBlur: baseMetrics.usesOpticalBlur,
                        usesFluidMotion: baseMetrics.usesFluidMotion,
                        clarity: baseMetrics.clarity,
                        opticalEnvironment: baseMetrics.opticalEnvironment,
                        nativeWindow: baseMetrics.nativeWindow,
                      );
                  if (!wide) {
                    return Column(
                      children: <Widget>[
                        buildSearchHeader(),
                        Expanded(
                          child: Stack(
                            children: <Widget>[
                              Positioned.fill(
                                child: _submittedQuery.isEmpty
                                    ? _buildBody(context)
                                    : _buildScopedResults(context, wide: false),
                              ),
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                height: 14,
                                child: IgnorePointer(
                                  child: GfScrollEdgeBlur(
                                    edge: GfScrollEdgePosition.top,
                                    style: GfScrollEdgeStyle.soft,
                                    extent: 14,
                                    baseColor: colors.base100,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  final bool edgeNavigation =
                      ReadingWindowScope.edgeNavigationOf(context);
                  final bool applyRailPadding =
                      !edgeNavigation &&
                      MediaQuery.paddingOf(context).right <
                          splitMetrics.railWidth * 0.5;
                  final _SearchPreviewItem? activePreview =
                      _submittedQuery.isNotEmpty ? _resolvePreview() : null;
                  final Widget masterPane = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _buildSidebar(context, compact: _submittedQuery.isNotEmpty),
                      GfDivider(color: colors.separator),
                      Expanded(
                        child: _submittedQuery.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: GfText(
                                    l10n.searchIdleHint,
                                    textAlign: TextAlign.center,
                                    style: GfTheme.typographyOf(context).small
                                        .copyWith(color: colors.textSecondary),
                                  ),
                                ),
                              )
                            : _buildBody(
                                context,
                                splitActive: true,
                                selectedKey: activePreview?.selectionKey,
                                onSelectPreview: (_SearchPreviewItem item) =>
                                    setState(
                                      () => _selectedKey = item.selectionKey,
                                    ),
                              ),
                      ),
                    ],
                  );
                  final Widget detailPane = Column(
                    children: <Widget>[
                      buildSearchHeader(),
                      Expanded(
                        child: Stack(
                          children: <Widget>[
                            Positioned.fill(
                              child: _submittedQuery.isEmpty
                                  ? _buildBody(context)
                                  : _buildPreviewPane(
                                      context,
                                      activePreview: activePreview,
                                    ),
                            ),
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: 14,
                              child: IgnorePointer(
                                child: GfScrollEdgeBlur(
                                  edge: GfScrollEdgePosition.top,
                                  style: GfScrollEdgeStyle.soft,
                                  extent: 14,
                                  baseColor: colors.canvasGrouped,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                  return GfAdaptiveSplitView(
                    preset: GfSplitPreset.search,
                    metrics: splitMetrics,
                    masterBackgroundColor: colors.base100,
                    detailBackgroundColor: colors.canvasGrouped,
                    applyRailPaddingToContent: applyRailPadding,
                    reserveRailSpace: true,
                    master: masterPane,
                    detail: detailPane,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    return GfStatusBarScrollToTop(
      controller: _scrollToTopController,
      child: scaffold,
    );
  }

  _SearchPreviewItem? _resolvePreview() {
    final SearchPageProps? props = _result?.valueOrNull;
    if (props == null || props.searchUnavailable == true) return null;
    final List<_SearchPreviewItem> ordered = <_SearchPreviewItem>[];
    if (_scope == 'all' || _scope == 'users') {
      for (final UserSearchPayload u in props.users) {
        ordered.add(_UserPreviewItem(u));
      }
    }
    if (_scope == 'all' || _scope == 'topics') {
      for (final TopicPayload t in props.topics) {
        ordered.add(_TopicPreviewItem(t));
      }
    }
    if (_scope == 'all' || _scope == 'categories') {
      for (final CategorySearchPayload c in props.categories) {
        ordered.add(_CategoryPreviewItem(c));
      }
    }
    if (_scope == 'all' || _scope == 'courses') {
      final Iterable<CourseSearchPayload> courses = _scope == 'all'
          ? props.courses.take(3)
          : props.courses;
      for (final CourseSearchPayload c in courses) {
        ordered.add(_CoursePreviewItem(c));
      }
    }
    if (_scope == 'all' || _scope == 'wiki') {
      final Iterable<WikiSearchItem> wikiItems = _scope == 'all'
          ? (_wikiResult?.items ?? const <WikiSearchItem>[]).take(3)
          : (_wikiResult?.items ?? const <WikiSearchItem>[]);
      for (final WikiSearchItem w in wikiItems) {
        ordered.add(_WikiPreviewItem(w));
      }
    }
    if (ordered.isEmpty) return null;
    if (_selectedKey != null) {
      for (final _SearchPreviewItem item in ordered) {
        if (item.selectionKey == _selectedKey) return item;
      }
    }
    return ordered.first;
  }

  Widget _buildPreviewPane(
    BuildContext context, {
    required _SearchPreviewItem? activePreview,
  }) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<SearchPageProps>? result = _result;
    if (result == null || result.isLoading) {
      return const GfTopicFeedSkeleton();
    }
    if (activePreview == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: GfEmpty(
            symbol: 'search',
            message: l10n.searchNoResults(_submittedQuery),
          ),
        ),
      );
    }
    return _SearchResultPreviewPane(item: activePreview);
  }

  Widget _buildSidebar(BuildContext context, {required bool compact}) {
    final l10n = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    // Scope navigation only: the detail pane keeps the empty-state discovery
    // panel so shortcuts are never duplicated.
    return Material(
      key: const ValueKey('search-sidebar'),
      color: colors.base100,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, compact ? 10 : 14, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (!compact) ...<Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
                child: GfText(
                  l10n.searchHint,
                  style: GfTheme.typographyOf(context).title3,
                ),
              ),
            ],
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: GfGlassSegmentedControl<String>(
                key: const ValueKey<String>('search-scope-segmented'),
                expanded: false,
                selected: _scope,
                onSelected: _setScope,
                segments: <GfGlassSegment<String>>[
                  for (final String scope in _scopes)
                    GfGlassSegment<String>(
                      value: scope,
                      label: _scopeLabel(scope, l10n),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Type tabs and results share the app-wide horizontal swipe: the body
  /// follows the finger and the tab indicator tracks the same progress.
  Widget _buildScopedResults(BuildContext context, {required bool wide}) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final int index = _scopes.indexOf(_scope);
    return TabSwipeSurface(
      index: index,
      length: _scopes.length,
      onChanged: (next) => _setScope(_scopes[next]),
      tabSelectionDuration: GfMotion.duration(context, GfMotion.selection),
      child: Column(
        children: <Widget>[
          Offstage(
            offstage: wide,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
              child: GfGlassSurface.regular(
                shape: GfGlassShape.capsule,
                borderRadius: BorderRadius.circular(GfRadius.full),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: GfTabBar(
                  distribute: true,
                  selected: _scope,
                  onSelected: (value) => _setScope(value as String),
                  tabs: <GfTab>[
                    for (final scope in _scopes)
                      GfTab(
                        label: _scopeLabel(scope, l10n),
                        value: scope,
                        symbol: _scopeSymbol(scope),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Offstage(
            offstage: wide,
            child: GfDivider(color: GfTheme.colorsOf(context).separator),
          ),
          Expanded(
            child: TabPageTransition(
              index: index,
              length: _scopes.length,
              retainInactivePages: false,
              // Only the selected type is fetched; a neighbour revealed by a
              // drag shows the loading shape until it becomes current.
              pageBuilder: (page, _) => page == index
                  ? _buildBody(context)
                  : const GfTopicFeedSkeleton(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    bool splitActive = false,
    String? selectedKey,
    ValueChanged<_SearchPreviewItem>? onSelectPreview,
  }) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final AsyncValue<SearchPageProps>? result = _result;
    if (result == null) {
      return ValueListenableBuilder<TextEditingValue>(
        valueListenable: _query,
        builder: (context, value, _) {
          final String typed = value.text.trim();
          if (typed.isEmpty) {
            return _Discovery(
              recent: _recent,
              onCourses: () => _chooseType('courses'),
              onWiki: () => _chooseType('wiki'),
              onRecent: _searchRecent,
              onForget: _forget,
              onClearRecent: _clearHistory,
            );
          }
          final String needle = typed.toLowerCase();
          return _Suggestions(
            query: typed,
            recent: <String>[
              for (final query in _recent)
                if (query != typed && query.toLowerCase().contains(needle))
                  query,
            ],
            onSearch: () => _search(query: typed),
            onCourses: () => _chooseType('courses'),
            onWiki: () => _chooseType('wiki'),
            onRecent: _searchRecent,
          );
        },
      );
    }
    return result.when(
      loading: () => const GfTopicFeedSkeleton(),
      error: (Object e, _) => GfErrorRetry(
        message: resolveErrorMessage(l10n, e),
        onRetry: () => _search(query: _submittedQuery),
      ),
      data: (SearchPageProps props) {
        if (props.searchUnavailable == true) {
          return GfEmpty(
            symbol: 'circle-alert',
            message: l10n.searchUnavailable,
            action: GfButton(
              label: l10n.commonRetry,
              variant: GfButtonVariant.outline,
              onPressed: () => _search(query: _submittedQuery),
            ),
          );
        }
        return GfScrollToTop(
          semanticLabel: l10n.commonBackToTop,
          controller: _scrollToTopController,
          builder: (_, ScrollController controller) => _SearchResults(
            props: props,
            stickerLibrary: ref.watch(stickerLibraryProvider),
            wiki: _wikiResult,
            scope: _scope,
            loadingMore: _loadingMore,
            loadMoreError: _loadMoreError,
            hasMore: _page < props.totalPages,
            onLoadMore: _loadMore,
            onRefresh: _refresh,
            onSeeAll: _setScope,
            onCourses: () => _chooseType('courses'),
            onWiki: () => _chooseType('wiki'),
            controller: controller,
            selectedKey: splitActive ? selectedKey : null,
            onSelectPreview: splitActive ? onSelectPreview : null,
          ),
        );
      },
    );
  }

  void _searchRecent(String query) {
    _query.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    _search(query: query);
  }
}

const List<String> _scopes = <String>[
  'all',
  'topics',
  'users',
  'categories',
  'courses',
  'wiki',
];

String _scopeSymbol(String scope) => switch (scope) {
  'topics' => 'file-text',
  'users' => 'users-round',
  'categories' => 'folder',
  'courses' => 'book-open',
  'wiki' => 'book-open',
  _ => 'layout-grid',
};

String _scopeLabel(String scope, AppLocalizations l10n) => switch (scope) {
  'topics' => l10n.searchTopics,
  'users' => l10n.searchUsers,
  'categories' => l10n.searchCategories,
  'courses' => l10n.coursesTitle,
  'wiki' => l10n.wikiTitle,
  'all' => l10n.searchAll,
  _ => scope,
};

/// In-place scope shortcuts for the discovery and empty states.
class _ElsewhereShortcuts extends StatelessWidget {
  const _ElsewhereShortcuts({required this.onCourses, required this.onWiki});

  final VoidCallback onCourses;
  final VoidCallback onWiki;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: _ElsewhereTile(
              symbol: 'book-open',
              tone: colors.primary,
              label: l10n.searchCourses,
              onTap: onCourses,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _ElsewhereTile(
              symbol: 'book-open',
              tone: colors.warning,
              label: l10n.searchWiki,
              onTap: onWiki,
            ),
          ),
        ],
      ),
    );
  }
}

class _ElsewhereTile extends StatelessWidget {
  const _ElsewhereTile({
    required this.symbol,
    required this.tone,
    required this.label,
    required this.onTap,
  });

  final String symbol;
  final Color tone;
  final String label;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final double tintAlpha = dark ? 0.14 : 0.08;
    // The glyph sits on the tile's own wash over surfaceTonal; keep it readable
    // against that blended surface, matching the category-mark rule.
    final Color tileTone = _readableTone(
      tone,
      surface: colors.surfaceTonal,
      ink: colors.baseContent,
      tintAlpha: tintAlpha,
    );
    return Semantics(
      button: true,
      child: Material(
        color: Color.alphaBlend(
          tileTone.withValues(alpha: tintAlpha),
          colors.surfaceTonal,
        ),
        borderRadius: BorderRadius.circular(GfRadius.lg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  GfSymbol(symbol, size: 19, color: tileTone),
                  const SizedBox(width: 8),
                  Flexible(
                    child: GfText(
                      label,
                      textAlign: TextAlign.center,
                      style: GfTheme.typographyOf(context).caption.copyWith(
                        fontSize: 14.5,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Empty input: destinations first, then the device-local history.
class _Discovery extends StatelessWidget {
  const _Discovery({
    required this.recent,
    required this.onCourses,
    required this.onWiki,
    required this.onRecent,
    required this.onForget,
    required this.onClearRecent,
  });

  final List<String> recent;
  final VoidCallback onCourses;
  final VoidCallback onWiki;
  final ValueChanged<String> onRecent;
  final ValueChanged<String> onForget;
  final VoidCallback onClearRecent;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography type = GfTheme.typographyOf(context);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        top: 4,
        bottom: 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _ElsewhereShortcuts(onCourses: onCourses, onWiki: onWiki),
        ),
        const SizedBox(height: 24),
        if (recent.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GfText(
              l10n.searchIdleHint,
              style: type.small.copyWith(
                fontSize: 13.5,
                height: 1.5,
                color: colors.textSecondary,
              ),
            ),
          )
        else ...<Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 4, 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Semantics(
                    header: true,
                    child: GfText(
                      l10n.searchRecent,
                      style: type.heading.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onClearRecent,
                  style: TextButton.styleFrom(
                    foregroundColor: colors.textSecondary,
                    textStyle: type.caption.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  child: GfText(l10n.searchClearRecent),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 0,
              runSpacing: 0,
              children: <Widget>[
                for (final query in recent)
                  _RecentHistoryPill(
                    key: ValueKey('search-recent-$query'),
                    label: query,
                    removeLabel: l10n.searchRemoveRecent,
                    onTap: () => onRecent(query),
                    onForget: () => onForget(query),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _RecentHistoryPill extends StatelessWidget {
  const _RecentHistoryPill({
    super.key,
    required this.label,
    required this.removeLabel,
    required this.onTap,
    required this.onForget,
  });

  final String label;
  final String removeLabel;
  final VoidCallback onTap;
  final VoidCallback onForget;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    // Keep the painted tonal capsule compact (~32dp) while giving both the
    // query action and the remove button independent, non-overlapping >=44x44
    // hit targets (docs/product/mobile-design-system.md).
    return Material(
      type: MaterialType.transparency,
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Flexible(
              child: InkWell(
                onTap: onTap,
                borderRadius: const BorderRadiusDirectional.horizontal(
                  start: Radius.circular(GfRadius.full),
                ).resolve(Directionality.of(context)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: GfControl.touch,
                    minHeight: GfControl.touch,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surfaceTonal,
                        borderRadius: const BorderRadiusDirectional.horizontal(
                          start: Radius.circular(GfRadius.full),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          6,
                          6,
                          6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            GfSymbol(
                              'history',
                              size: 14,
                              color: colors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: GfText(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.35,
                                  fontWeight: FontWeight.w500,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Tooltip(
              message: removeLabel,
              child: InkWell(
                onTap: onForget,
                customBorder: const CircleBorder(),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: GfControl.touch,
                    minHeight: GfControl.touch,
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(0, 6, 12, 6),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surfaceTonal,
                        borderRadius: const BorderRadiusDirectional.horizontal(
                          end: Radius.circular(GfRadius.full),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          6,
                          6,
                          10,
                          6,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: GfSymbol(
                            'x',
                            size: 14,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Typing before the first submission: explicit destinations for the typed
/// text plus matching history. Nothing is searched until a row is chosen.
class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.query,
    required this.recent,
    required this.onSearch,
    required this.onCourses,
    required this.onWiki,
    required this.onRecent,
  });

  final String query;
  final List<String> recent;
  final VoidCallback onSearch;
  final VoidCallback onCourses;
  final VoidCallback onWiki;
  final ValueChanged<String> onRecent;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.only(
        top: 4,
        bottom: 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: <Widget>[
        _SuggestionRow(
          symbol: 'search',
          label: l10n.searchFor(query),
          strong: true,
          onTap: onSearch,
        ),
        _SuggestionRow(
          symbol: 'book-open',
          label: l10n.searchCoursesFor(query),
          onTap: onCourses,
        ),
        _SuggestionRow(
          symbol: 'book-open',
          label: l10n.searchWikiFor(query),
          onTap: onWiki,
        ),
        if (recent.isNotEmpty) ...<Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
            child: Semantics(
              header: true,
              child: GfText(
                l10n.searchRecent,
                style: GfTheme.typographyOf(context).caption.copyWith(
                  fontWeight: FontWeight.w600,
                  color: GfTheme.colorsOf(context).iconMuted,
                ),
              ),
            ),
          ),
          for (final item in recent)
            _SuggestionRow(
              key: ValueKey('search-suggestion-$item'),
              symbol: 'history',
              label: item,
              onTap: () => onRecent(item),
            ),
        ],
      ],
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    super.key,
    required this.symbol,
    required this.label,
    required this.onTap,
    this.strong = false,
  });

  final String symbol;
  final String label;
  final VoidCallback onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 6),
          child: Row(
            children: <Widget>[
              GfSymbol(
                symbol,
                size: 20,
                color: strong ? colors.baseContent : colors.iconMuted,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: GfText(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GfTheme.typographyOf(context).body.copyWith(
                    fontSize: 16,
                    fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({
    this.stickerLibrary,
    required this.props,
    this.wiki,
    required this.scope,
    required this.loadingMore,
    this.loadMoreError,
    required this.hasMore,
    required this.onLoadMore,
    required this.onRefresh,
    required this.onSeeAll,
    required this.onCourses,
    required this.onWiki,
    this.controller,
    this.selectedKey,
    this.onSelectPreview,
  });

  final SearchPageProps props;
  final StickerLibrary? stickerLibrary;
  final WikiSearchResult? wiki;
  final String scope;
  final bool loadingMore;
  final String? loadMoreError;
  final bool hasMore;
  final VoidCallback onLoadMore;
  final Future<void> Function() onRefresh;
  final ValueChanged<String> onSeeAll;
  final VoidCallback onCourses;
  final VoidCallback onWiki;
  final ScrollController? controller;
  final String? selectedKey;
  final ValueChanged<_SearchPreviewItem>? onSelectPreview;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final bool showUsers =
        (scope == 'all' || scope == 'users') && props.users.isNotEmpty;
    final bool showTopics =
        (scope == 'all' || scope == 'topics') && props.topics.isNotEmpty;
    final bool showCategories =
        (scope == 'all' || scope == 'categories') &&
        props.categories.isNotEmpty;
    final courseItems = scope == 'all'
        ? props.courses.take(3).toList()
        : props.courses;
    final wikiItems = scope == 'all'
        ? (wiki?.items ?? []).take(3).toList()
        : (wiki?.items ?? []);
    final showCourses =
        (scope == 'all' || scope == 'courses') && courseItems.isNotEmpty;
    final showWiki =
        (scope == 'all' || scope == 'wiki') && wikiItems.isNotEmpty;
    final bool hasResults =
        showUsers || showTopics || showCategories || showCourses || showWiki;

    final failed = props.failedScopes ?? const <String>[];
    final sections = <({String scope, int length, int total})>[
      if (showUsers)
        (scope: 'users', length: props.users.length, total: props.usersTotal),
      if (showTopics)
        (scope: 'topics', length: props.topics.length, total: props.total),
      if (showCategories)
        (
          scope: 'categories',
          length: props.categories.length,
          total: props.categoriesTotal,
        ),
      if (showCourses)
        (
          scope: 'courses',
          length: courseItems.length,
          total: props.coursesTotal,
        ),
      if (showWiki)
        (scope: 'wiki', length: wikiItems.length, total: wiki!.total),
    ];
    final showFooter = showTopics && props.totalPages > 1;
    final itemCount =
        (failed.isEmpty ? 0 : 1) +
        (scope == 'courses' && hasResults ? 1 : 0) +
        (hasResults
            ? sections.fold<int>(
                    0,
                    (count, section) => count + 1 + section.length,
                  ) +
                  (showFooter ? 1 : 0)
            : 1);

    // The delegate constructs individual rows, including after topic pages append.
    // No shrink-wrapped grid or whole-section Column expands the viewport cache.
    Widget buildRow(
      int index, {
      Map<String, String> stickerUrlByName = const <String, String>{},
    }) {
      if (failed.isNotEmpty) {
        if (index == 0) return _PartialFailure(scopes: failed);
        index--;
      }
      if (!hasResults) {
        // Name the submitted keyword, not unsent input. Course and Wiki are
        // useful next steps for content searches, not for a people or
        // category filter.
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: GfEmpty(
            symbol: 'search',
            message: l10n.searchNoResults(props.query),
          ),
        );
      }
      for (final (position, section) in sections.indexed) {
        if (index == 0) {
          return _SectionHeader(
            title: _scopeLabel(section.scope, l10n),
            count: l10n.searchResultCount(section.length, section.total),
            first: position == 0,
            onSeeAll: scope == 'all' && section.total > section.length
                ? () => onSeeAll(section.scope)
                : null,
          );
        }
        index--;
        if (index < section.length) {
          final GfColors colors = GfTheme.colorsOf(context);
          Widget wrapSelectable(_SearchPreviewItem item, Widget child) {
            final bool isSelected =
                selectedKey != null && selectedKey == item.selectionKey;
            if (!isSelected) return child;
            return DecoratedBox(
              decoration: BoxDecoration(color: colors.primarySoft),
              child: child,
            );
          }

          return switch (section.scope) {
            'users' => () {
              final UserSearchPayload user = props.users[index];
              final _UserPreviewItem item = _UserPreviewItem(user);
              return wrapSelectable(
                item,
                _UserRow(
                  key: ValueKey('search-user-${user.id}'),
                  user: user,
                  onTap: onSelectPreview == null
                      ? null
                      : () => onSelectPreview!(item),
                ),
              );
            }(),
            'topics' => () {
              final TopicPayload topic = props.topics[index];
              final _TopicPreviewItem item = _TopicPreviewItem(topic);
              final bool isSelected =
                  selectedKey != null && selectedKey == item.selectionKey;
              return _TopicRow(
                key: ValueKey('search-topic-${topic.id}'),
                topic: topic,
                stickerUrlByName: stickerUrlByName,
                selected: isSelected,
                onTap: onSelectPreview == null
                    ? null
                    : () => onSelectPreview!(item),
              );
            }(),
            'courses' => () {
              final CourseSearchPayload course = courseItems[index];
              final _CoursePreviewItem item = _CoursePreviewItem(course);
              return wrapSelectable(
                item,
                _CourseRow(
                  course: course,
                  onTap: onSelectPreview == null
                      ? null
                      : () => onSelectPreview!(item),
                ),
              );
            }(),
            'wiki' => () {
              final WikiSearchItem wikiItem = wikiItems[index];
              final _WikiPreviewItem item = _WikiPreviewItem(wikiItem);
              return wrapSelectable(
                item,
                _WikiRow(
                  item: wikiItem,
                  onTap: onSelectPreview == null
                      ? null
                      : () => onSelectPreview!(item),
                ),
              );
            }(),
            _ => () {
              final CategorySearchPayload category = props.categories[index];
              final _CategoryPreviewItem item = _CategoryPreviewItem(category);
              return wrapSelectable(
                item,
                _CategoryRow(
                  key: ValueKey('search-category-${category.id}'),
                  category: category,
                  onTap: onSelectPreview == null
                      ? null
                      : () => onSelectPreview!(item),
                ),
              );
            }(),
          };
        }
        index -= section.length;
        if (section.scope == 'topics' && showFooter) {
          if (index == 0) {
            return GfListFooter(
              progressKey: props.topics.length,
              loading: loadingMore,
              error: loadMoreError,
              hasMore: hasMore,
              onLoadMore: onLoadMore,
            );
          }
          index--;
        }
      }
      if (scope == 'courses' && index == 0) {
        return ListTile(
          title: GfText(l10n.searchFilterInCatalog),
          trailing: const GfSymbol('chevron-right'),
          onTap: () => context.push(
            Uri(
              path: '/courses',
              queryParameters: {'q': props.query},
            ).toString(),
          ),
        );
      }
      throw RangeError.index(index, sections);
    }

    Widget listFor(Map<String, String> stickerUrlByName) => AppRefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.builder(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.only(
          bottom: 24 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: itemCount,
        itemBuilder: (context, index) => Material(
          color: GfTheme.colorsOf(context).base100,
          child: buildRow(index, stickerUrlByName: stickerUrlByName),
        ),
      ),
    );

    final StickerLibrary? library = stickerLibrary;
    return library == null
        ? listFor(const <String, String>{})
        : TopicStickerExcerpts(
            library: library,
            topics: props.topics,
            builder: listFor,
          );
  }
}

/// Result group label: type and counts on one baseline; "See all" narrows the
/// aggregate view to that type.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    required this.first,
    this.onSeeAll,
  });

  final String title;
  final String count;
  final bool first;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography type = GfTheme.typographyOf(context);
    final Widget heading = Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: <Widget>[
        Semantics(header: true, child: GfText(title, style: type.title3)),
        Padding(
          padding: const EdgeInsets.only(bottom: 1),
          child: GfText(
            count,
            style: type.caption.copyWith(color: colors.iconMuted),
          ),
        ),
      ],
    );
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        16,
        first ? 12 : 24,
        onSeeAll == null ? 16 : 4,
        4,
      ),
      child: onSeeAll == null
          ? Align(alignment: AlignmentDirectional.centerStart, child: heading)
          : Wrap(
              // The heading keeps the remaining width on one line; when a long
              // translation or large text would otherwise ellipsize the action,
              // it wraps below and folds onto two lines instead of truncating.
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                heading,
                TextButton(
                  onPressed: onSeeAll,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 44),
                    foregroundColor: colors.primary,
                    textStyle: type.caption.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: GfText(
                    AppLocalizations.of(context).searchSeeAll,
                    maxLines: 2,
                    softWrap: true,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
    );
  }
}

class _PartialFailure extends StatelessWidget {
  const _PartialFailure({required this.scopes});

  final List<String> scopes;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.toneSoft(GfTone.warning),
          borderRadius: BorderRadius.circular(GfRadius.md),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: <Widget>[
              GfSymbol(
                'circle-alert',
                size: 18,
                color: colors.toneOnSoft(GfTone.warning),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GfText(
                  '${l10n.searchUnavailable}: ${scopes.map((scope) => _scopeLabel(scope, l10n)).join(', ')}',
                  style: GfTheme.typographyOf(
                    context,
                  ).caption.copyWith(fontSize: 13.5, color: colors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  const _UserRow({super.key, required this.user, this.onTap});
  final UserSearchPayload user;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography type = GfTheme.typographyOf(context);
    return InkWell(
      onTap: onTap ?? () => context.push('/u/${user.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GfAvatar(
              frameColors: decorationColors(
                context,
                user.decoration?.avatarFrame,
              ),
              frameAssetUrl: decorationFrameAssetUrl(
                user.decoration?.avatarFrame,
              ),
              frameScale: user.decoration?.avatarFrame?.assetScale ?? 1.25,
              src: resolveApiAssetUrl(user.avatarUrl),
              size: 44,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GfDecoratedName(
                    privateDisplayName(
                      context,
                      user.id,
                      user.username,
                      user.nickname,
                    ),
                    colors: decorationColors(
                      context,
                      user.decoration?.nicknameStyle,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.bodyStrong.copyWith(height: 1.35),
                  ),
                  GfText(
                    '@${user.username}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.caption.copyWith(color: colors.iconMuted),
                  ),
                  if (user.bio.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    GfText(
                      user.bio,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: type.caption.copyWith(
                        fontSize: 14,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({
    super.key,
    required this.topic,
    this.stickerUrlByName = const <String, String>{},
    this.selected = false,
    this.onTap,
  });
  final TopicPayload topic;
  final Map<String, String> stickerUrlByName;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return buildTopicFeedCard(
      context,
      topic,
      stickerUrlByName: stickerUrlByName,
      selected: selected,
      onSelectTopic: onTap == null ? null : (_) => onTap!(),
    );
  }
}

/// Category colors are site-configured. Blend toward the text color until the
/// mark keeps 3:1 contrast with the tinted wash it is drawn on (WCAG non-text
/// contrast). The wash drags the background toward the tone, so a pale color
/// in light mode or a dark one in dark mode is measured against that blended
/// surface, not the bare one.
Color _readableTone(
  Color tone, {
  required Color surface,
  required Color ink,
  double tintAlpha = 0.14,
}) {
  double contrast(Color a, Color b) {
    final double la = a.computeLuminance();
    final double lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  final Color opaque = tone.withValues(alpha: 1);
  for (var step = 0; step <= 10; step++) {
    final Color candidate = Color.lerp(opaque, ink, step / 10)!;
    final Color background = Color.alphaBlend(
      candidate.withValues(alpha: tintAlpha),
      surface,
    );
    if (contrast(candidate, background) >= 3) return candidate;
  }
  return ink;
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({super.key, required this.category, this.onTap});
  final CategorySearchPayload category;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography type = GfTheme.typographyOf(context);
    final Color tone = _readableTone(
      colorFromHex(category.color),
      surface: colors.base100,
      ink: colors.baseContent,
    );
    return InkWell(
      onTap: onTap ?? () => context.push('/c/${category.slug}/${category.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(GfRadius.md),
              ),
              child: GfText(
                category.icon.isEmpty ? '#' : category.icon,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: tone,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GfText(
                    category.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: type.bodyStrong.copyWith(height: 1.35),
                  ),
                  if (category.desc.isNotEmpty)
                    GfText(
                      category.desc,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: type.caption.copyWith(
                        fontSize: 14,
                        color: colors.iconMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseRow extends StatelessWidget {
  const _CourseRow({required this.course, this.onTap});
  final CourseSearchPayload course;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography type = GfTheme.typographyOf(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.surfaceTonal,
          borderRadius: BorderRadius.circular(GfRadius.sm),
        ),
        child: GfSymbol('book-open', size: 19, color: colors.primary),
      ),
      title: GfText(
        course.name,
        style: type.bodyStrong.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
      ),
      subtitle: GfText(
        [
          course.primaryCode,
          course.teacherName ?? '',
          course.department,
        ].where((s) => s.isNotEmpty).join(' · '),
        style: type.caption.copyWith(
          fontSize: 13,
          color: colors.textSecondary,
        ),
      ),
      onTap: onTap ?? () => context.push('/courses/${course.id}'),
    );
  }
}

class _WikiRow extends StatelessWidget {
  const _WikiRow({required this.item, this.onTap});
  final WikiSearchItem item;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography type = GfTheme.typographyOf(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      title: GfText(
        item.title,
        style: type.bodyStrong.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GfText(
            [
              item.namespace,
              item.heading,
            ].where((s) => s.isNotEmpty).join(' · '),
            style: type.caption.copyWith(
              fontSize: 12.5,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          GfText(
            parseFragment(item.snippet).text ?? '',
            style: type.caption.copyWith(
              fontSize: 13.5,
              color: colors.textPrimary.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
      onTap:
          onTap ??
          () => context.push(
            '/wiki/${encodeWikiPath(item.path)}${item.anchors.isEmpty ? '' : '#${Uri.encodeComponent(item.anchors.first)}'}',
          ),
    );
  }
}

sealed class _SearchPreviewItem {
  const _SearchPreviewItem();
  String get selectionKey;
  String get route;
  String get scope;
}

class _TopicPreviewItem extends _SearchPreviewItem {
  const _TopicPreviewItem(this.topic);
  final TopicPayload topic;
  @override
  String get selectionKey => 'topic:${topic.id}';
  @override
  String get route => '/p/${topic.id}';
  @override
  String get scope => 'topics';
}

class _UserPreviewItem extends _SearchPreviewItem {
  const _UserPreviewItem(this.user);
  final UserSearchPayload user;
  @override
  String get selectionKey => 'user:${user.id}';
  @override
  String get route => '/u/${user.id}';
  @override
  String get scope => 'users';
}

class _CategoryPreviewItem extends _SearchPreviewItem {
  const _CategoryPreviewItem(this.category);
  final CategorySearchPayload category;
  @override
  String get selectionKey => 'category:${category.id}';
  @override
  String get route => '/c/${category.slug}/${category.id}';
  @override
  String get scope => 'categories';
}

class _CoursePreviewItem extends _SearchPreviewItem {
  const _CoursePreviewItem(this.course);
  final CourseSearchPayload course;
  @override
  String get selectionKey => 'course:${course.id}';
  @override
  String get route => '/courses/${course.id}';
  @override
  String get scope => 'courses';
}

class _WikiPreviewItem extends _SearchPreviewItem {
  const _WikiPreviewItem(this.item);
  final WikiSearchItem item;
  @override
  String get selectionKey => 'wiki:${item.path}';
  @override
  String get route =>
      '/wiki/${encodeWikiPath(item.path)}${item.anchors.isEmpty ? '' : '#${Uri.encodeComponent(item.anchors.first)}'}';
  @override
  String get scope => 'wiki';
}

class _SearchResultPreviewPane extends StatelessWidget {
  const _SearchResultPreviewPane({required this.item});

  final _SearchPreviewItem item;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography type = GfTheme.typographyOf(context);

    final Widget body = switch (item) {
      _TopicPreviewItem(:final TopicPayload topic) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              GfAvatar(
                src: resolveApiAssetUrl(topic.author.avatarUrl),
                size: 32,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GfText(
                  privateDisplayName(
                    context,
                    topic.author.id,
                    topic.author.username,
                    topic.author.nickname,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.bodyStrong.copyWith(color: colors.textPrimary),
                ),
              ),
              if (topic.lastUpdateTime.isNotEmpty)
                GfText(
                  timeAgo(topic.lastUpdateTime, l10n: l10n),
                  style: type.caption.copyWith(color: colors.textSecondary),
                ),
            ],
          ),
          const SizedBox(height: 14),
          GfText(
            topic.title,
            style: type.title2.copyWith(color: colors.textPrimary, height: 1.3),
          ),
          if (topic.description.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            GfText(
              topic.description,
              style: type.body.copyWith(
                color: colors.textSecondary,
                height: 1.55,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: <Widget>[
              _PreviewStatChip(
                symbol: 'message-circle',
                label: '${topic.replyCount}',
              ),
              _PreviewStatChip(symbol: 'eye', label: '${topic.viewCount}'),
            ],
          ),
        ],
      ),
      _UserPreviewItem(:final UserSearchPayload user) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              GfAvatar(src: resolveApiAssetUrl(user.avatarUrl), size: 56),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    GfDecoratedName(
                      privateDisplayName(
                        context,
                        user.id,
                        user.username,
                        user.nickname,
                      ),
                      colors: decorationColors(
                        context,
                        user.decoration?.nicknameStyle,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.title2.copyWith(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    GfText(
                      '@${user.username}',
                      style: type.caption.copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (user.bio.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            GfText(
              user.bio,
              style: type.body.copyWith(
                color: colors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ],
      ),
      _CategoryPreviewItem(:final CategorySearchPayload category) => () {
        final Color tone = _readableTone(
          colorFromHex(category.color),
          surface: colors.base100,
          ink: colors.baseContent,
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(GfRadius.md),
                  ),
                  child: GfText(
                    category.icon.isEmpty ? '#' : category.icon,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: tone,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: GfText(
                    category.name,
                    style: type.title2.copyWith(color: colors.textPrimary),
                  ),
                ),
              ],
            ),
            if (category.desc.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 14),
              GfText(
                category.desc,
                style: type.body.copyWith(
                  color: colors.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ],
        );
      }(),
      _CoursePreviewItem(:final CourseSearchPayload course) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primarySoft,
                  borderRadius: BorderRadius.circular(GfRadius.md),
                ),
                child: GfSymbol('book-open', size: 22, color: colors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    GfText(
                      course.name,
                      style: type.title2.copyWith(color: colors.textPrimary),
                    ),
                    GfText(
                      course.primaryCode,
                      style: type.caption.copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if ((course.teacherName ?? '').isNotEmpty)
                _PreviewStatChip(
                  symbol: 'user-round',
                  label: course.teacherName!,
                ),
              if (course.department.isNotEmpty)
                _PreviewStatChip(symbol: 'university', label: course.department),
            ],
          ),
        ],
      ),
      _WikiPreviewItem(item: final WikiSearchItem wikiItem) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          GfText(
            [
              wikiItem.namespace,
              wikiItem.heading,
            ].where((s) => s.isNotEmpty).join(' · '),
            style: type.caption.copyWith(
              color: colors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          GfText(
            wikiItem.title,
            style: type.title2.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surfaceTonal,
              borderRadius: BorderRadius.circular(GfRadius.md),
            ),
            child: GfText(
              parseFragment(wikiItem.snippet).text ?? '',
              style: type.body.copyWith(
                color: colors.textSecondary,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    };

    return SingleChildScrollView(
      key: const ValueKey<String>('search-preview-pane'),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: colors.base100,
          borderRadius: BorderRadius.circular(GfRadius.xl),
          border: Border.all(
            color: colors.separator,
            width: gfPhysicalHairline(context),
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colors.primarySoft,
                borderRadius: BorderRadius.circular(GfRadius.full),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  GfSymbol(
                    _scopeSymbol(item.scope),
                    size: 14,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 6),
                  GfText(
                    _scopeLabel(item.scope, l10n),
                    style: type.meta.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            body,
            const SizedBox(height: 20),
            GfGlassPillButton(
              key: const ValueKey<String>('search-preview-open'),
              variant: GfGlassVariant.tinted,
              symbol: 'external-link',
              label: l10n.myCourseReviewOpen,
              onPressed: () => context.push(item.route),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewStatChip extends StatelessWidget {
  const _PreviewStatChip({required this.symbol, required this.label});

  final String symbol;
  final String label;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography type = GfTheme.typographyOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colors.surfaceTonal,
        borderRadius: BorderRadius.circular(GfRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          GfSymbol(symbol, size: 14, color: colors.textSecondary),
          const SizedBox(width: 6),
          GfText(
            label,
            style: type.meta.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
