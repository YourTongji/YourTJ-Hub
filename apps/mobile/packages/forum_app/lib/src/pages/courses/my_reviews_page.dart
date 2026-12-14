import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:core/core.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../reading_preferences.dart';
import '../../widgets/rich_content/gf_html_content.dart';
import '../../providers.dart';
import '../../server_messages.dart';
import '../../widgets/app_refresh_indicator.dart';
import '../../widgets/status_views.dart';
import 'course_common.dart';
import 'review_form_sheet.dart';
import 'review_delete_dialog.dart';

class MyCourseReviewsPage extends ConsumerStatefulWidget {
  const MyCourseReviewsPage({super.key});
  @override
  ConsumerState<MyCourseReviewsPage> createState() =>
      _MyCourseReviewsPageState();
}

class _MyCourseReviewsPageState extends ConsumerState<MyCourseReviewsPage> {
  List<OwnCourseReviewItem> _items = [];
  String _cursor = '';
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;
  int _sequence = 0;
  final _busy = <int>{};
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scrollEdgeIntensity = ValueNotifier<double>(0.0);
  CourseRepository get _repository => ref.read(courseRepositoryProvider);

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

  Future<void> _load({bool more = false}) async {
    if (more && (_loading || _loadingMore || _cursor.isEmpty)) return;
    final seq = more ? _sequence : ++_sequence;
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() {
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _error = null;
      }
    });
    try {
      final page = await _repository.ownReviews(cursor: more ? _cursor : '');
      if (!mounted ||
          seq != _sequence ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      setState(() {
        final combined = [
          ...(more ? _items : <OwnCourseReviewItem>[]),
          ...page.list,
        ];
        _items = {
          for (final item in combined) item.review.id: item,
        }.values.toList();
        _cursor = page.nextCursor;
      });
    } catch (error) {
      if (!mounted ||
          seq != _sequence ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      if (more) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      } else {
        setState(() => _error = error);
      }
    } finally {
      if (mounted && seq == _sequence) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _edit(OwnCourseReviewItem item) async {
    final epoch = ref.read(offlineCacheEpochProvider);
    final updated = await showGfBottomSheet<ReviewPayload>(
      context,
      height: 600,
      keyboardAware: true,
      barrierDismissible: false,
      enableDrag: false,
      builder: (_) => CourseReviewFormSheet(
        pageContext: context,
        repository: _repository,
        offerings: const [],
        editing: item.review,
      ),
    );
    if (!mounted ||
        updated == null ||
        epoch != ref.read(offlineCacheEpochProvider)) {
      return;
    }
    _sequence++;
    setState(() {
      _loading = false;
      _loadingMore = false;
      _items = [
        for (final value in _items)
          if (value.review.id == updated.id)
            value.withReview(updated)
          else
            value,
      ];
    });
    showGfToast(
      context,
      CourseCopy(AppLocalizations.of(context)).updateSuccess,
    );
  }

  Future<void> _delete(OwnCourseReviewItem item) async {
    final epoch = ref.read(offlineCacheEpochProvider);
    if (!await confirmCourseReviewDeletion(context, item.review) ||
        !mounted ||
        epoch != ref.read(offlineCacheEpochProvider)) {
      return;
    }
    setState(() => _busy.add(item.review.id));
    try {
      await _repository.deleteReview(item.review.id);
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      _sequence++;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _items.removeWhere((value) => value.review.id == item.review.id);
      });
      showGfToast(
        context,
        CourseCopy(AppLocalizations.of(context)).reviewDeleted,
      );
    } catch (error) {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        showGfToast(
          context,
          courseReviewError(AppLocalizations.of(context), error),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busy.remove(item.review.id));
    }
  }

  Future<void> _open(OwnCourseReviewItem item) async {
    await context.push(
      '/courses/${item.courseId}?offeringId=${item.review.offeringId}&reviewId=${item.review.id}',
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final type = GfTheme.typographyOf(context);
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: ValueListenableBuilder<double>(
          valueListenable: _scrollEdgeIntensity,
          builder: (BuildContext context, double intensity, Widget? _) =>
              GfAppBar(
                style: GfAppBarStyle.floatingGlass,
                scrollEdgeIntensity: intensity,
                title: GfText(l10n.myCourseReviewsTitle),
              ),
        ),
      ),
      body: AppRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: GfLoadingIndicator()),
              )
            else if (_error != null)
              GfErrorRetry(
                message: resolveErrorMessage(l10n, _error!),
                onRetry: _load,
              )
            else if (_items.isEmpty)
              GfEmpty(symbol: 'square-pen', message: l10n.myCourseReviewsEmpty)
            else
              for (final item in _items)
                Container(
                  key: ValueKey('own-review-${item.review.id}'),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.surfaceTonal,
                    border: colors.isDark
                        ? Border.all(
                            color: colors.separator,
                            width: gfHairline(context),
                          )
                        : null,
                    borderRadius: BorderRadius.circular(GfRadius.lg),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 与详情页课评卡片同一套头部语义：头像 + 课程名 + 右上溢出。
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          reviewAvatar(item.review, size: 40, context: context),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GfText(
                                  item.courseName.isEmpty
                                      ? '#${item.courseId}'
                                      : item.courseName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.heading,
                                ),
                                const SizedBox(height: 4),
                                GfText(
                                  '${item.courseCode} · ${item.review.createdAt.split('T').first}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.caption.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _overflowMenu(context, l10n, item),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GfSymbol('star', size: 16, color: colors.warning),
                              const SizedBox(width: 6),
                              GfText(
                                item.review.rating == null
                                    ? '—'
                                    : '${item.review.rating} / 5',
                                style: type.small,
                              ),
                            ],
                          ),
                          if (item.review.author.kind == 'anonymous')
                            GfText(
                              CourseCopy(l10n).anonymousLabel,
                              style: type.caption,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // 预览同样来自服务端 contentHtml,只是先摊平成纯文本
                      // 再截断:不再把 `##` / `**` 这类原始标记暴露给用户。
                      GfText(
                        gfPlainTextFromHtml(item.review.contentHtml),
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: GfRichContentTypography.of(
                          context,
                          userScale: ref.watch(contentFontScaleProvider),
                          compact: true,
                        ).body,
                      ),
                      if (!item.canOpenCourse)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: GfText(
                            item.hidden
                                ? l10n.myCourseReviewHidden
                                : l10n.myCourseReviewUnavailable,
                            style: type.caption.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            if (!_loading && _cursor.isNotEmpty)
              GfListFooter(
                progressKey: _cursor,
                loading: _loadingMore,
                hasMore: _cursor.isNotEmpty,
                error: _error == null
                    ? null
                    : resolveErrorMessage(l10n, _error!),
                onLoadMore: () => _load(more: true),
              ),
          ],
        ),
      ),
    );
  }

  /// 卡片右上溢出菜单（与详情页/话题同一范式）：查看课程 / 编辑 / 删除。
  Widget _overflowMenu(
    BuildContext context,
    AppLocalizations l10n,
    OwnCourseReviewItem item,
  ) {
    final GfColors colors = GfTheme.colorsOf(context);
    final bool busy = _busy.contains(item.review.id);
    // 与详情页一致：没有任何可用项时不渲染按钮，避免弹出空菜单。
    final bool hasMenu =
        item.canOpenCourse ||
        item.review.viewer.canEdit ||
        item.review.viewer.canDelete;
    if (!hasMenu) return const SizedBox.shrink();
    return GfPopupMenuButton<String>(
      key: ValueKey<String>('own-review-menu-${item.review.id}'),
      tooltip: l10n.profileMore,
      icon: const GfSymbol('ellipsis', size: 20),
      useRootNavigator: true,
      enabled: !busy,
      onSelected: (String value) {
        switch (value) {
          case 'open':
            _open(item);
          case 'edit':
            _edit(item);
          case 'delete':
            _delete(item);
        }
      },
      itemBuilder: (_) => <PopupMenuEntry<String>>[
        if (item.canOpenCourse)
          GfPopupMenuItem<String>(
            value: 'open',
            child: GfText(l10n.myCourseReviewOpen),
          ),
        if (item.review.viewer.canEdit)
          GfPopupMenuItem<String>(
            value: 'edit',
            child: GfText(l10n.commonEdit),
          ),
        if (item.review.viewer.canDelete)
          GfPopupMenuItem<String>(
            destructive: true,
            value: 'delete',
            child: GfText(
              CourseCopy(l10n).delete,
              style: TextStyle(color: colors.error),
            ),
          ),
      ],
    );
  }
}
