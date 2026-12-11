import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import 'package:core/core.dart';

import '../../widgets/app_refresh_indicator.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../server_messages.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/status_views.dart';
import '../../widgets/topic_list.dart';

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
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _load();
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

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: GfAppBar(
        title: GfText(
          _page.valueOrNull?.category.name ??
              AppLocalizations.of(context).categoryTitle,
        ),
      ),
      body: _page.when(
        loading: () => const GfTopicFeedSkeleton(),
        error: (e, _) => GfErrorRetry(
          message: resolveErrorMessage(AppLocalizations.of(context), e),
          onRetry: _load,
        ),
        data: (props) {
          final GfColors colors = GfTheme.colorsOf(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (props.category.description.isNotEmpty) ...[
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
              Expanded(
                child: GfScrollToTop(
                  controller: _scrollToTopController,
                  semanticLabel: AppLocalizations.of(context).commonBackToTop,
                  builder: (_, ScrollController controller) =>
                      AppRefreshIndicator(
                        onRefresh: () => _load(silent: true),
                        child: GfTopicList(
                          controller: controller,
                          loading: _loadingMore,
                          topics: _topics,
                          collapsePinned: props.sort == 'latest',
                          feedMode: GfTopicFeedMode.card,
                          stickerLibrary: ref.watch(stickerLibraryProvider),
                          hiddenCategoryId: widget.categoryId,
                          hasMore: props.pagination.hasNext,
                          onLoadMore: _loadMore,
                        ),
                      ),
                ),
              ),
            ],
          );
        },
      ),
    );
    return GfStatusBarScrollToTop(
      controller: _scrollToTopController,
      child: scaffold,
    );
  }
}
