import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../reading_preferences.dart';
import '../../widgets/rich_content/gf_html_content.dart';
import 'course_common.dart';
import '../../server_messages.dart';
import '../../widgets/status_views.dart';

class AcademyPageView extends ConsumerStatefulWidget {
  const AcademyPageView({
    super.key,
    this.cardId,
    this.courseId,
    this.keyword = '',
    this.audience,
    this.history = false,
  });
  final int? cardId;
  final int? courseId;
  final String keyword;
  final String? audience;
  final bool history;

  @override
  ConsumerState<AcademyPageView> createState() => _AcademyState();
}

class _AcademyState extends ConsumerState<AcademyPageView> {
  late final _search = TextEditingController(text: widget.keyword);
  late bool _history = widget.history;
  late String? _audience = widget.audience ?? (_detail ? null : 'undergraduate');
  bool get _detail => widget.cardId != null || widget.courseId != null;
  List<AcademyResult> _items = [];
  int _page = 0;
  int _total = 0;
  int? _version;
  int _request = 0;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    final n = ++_request;
    setState(() {
      if (!more) {
        _items = [];
        _page = _total = 0;
        _version = null;
      }
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref
          .read(courseRepositoryProvider)
          .academyCourses(
            audience: _audience,
            history: _history,
            keyword: _detail ? null : _search.text.trim(),
            courseId: widget.courseId,
            cardId: widget.cardId,
            page: _page + 1,
            version: _version,
          );
      if (!mounted || n != _request) return;
      setState(() {
        _items = [..._items, ...data.items];
        _audience ??= data.items.firstOrNull?.audience;
        _total = data.total;
        _page++;
        _version = data.version;
      });
    } catch (e) {
      if (mounted && n == _request) setState(() => _error = e);
    } finally {
      if (mounted && n == _request) setState(() => _loading = false);
    }
  }

  void _open(int id, {String? relatedAudience}) {
    context.push(
      Uri(
        path: '/academy',
        queryParameters: {
          'courseId': '$id',
          'audience': ?(relatedAudience ?? _audience),
          'history': '${_history || relatedAudience != null}',
        },
      ).toString(),
    );
  }

  void _reviews(
    int id,
    String title,
    String scope, {
    int? teacher,
    AcademyClass? section,
  }) {
    showGfBottomSheet<void>(
      context,
      height: 580,
      builder: (_) => _Reviews(
        course: id,
        title: title,
        scope: scope,
        teacher: teacher,
        section: section,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final type = GfTheme.typographyOf(context);
    final colors = GfTheme.colorsOf(context);
    final title = _detail ? l.academyTitle : l.academyCompare;
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(56),
        child: GfAppBar(
          style: GfAppBarStyle.floatingGlass,
          leading: Center(
            child: GfGlassIconButton.regular(
              symbol: 'chevron-left',
              tooltip: l.commonBack,
              size: 40,
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/courses');
                }
              },
            ),
          ),
          title: GfText(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
          children: [
            if (!_detail)
              GfSearchField(
                controller: _search,
                hintText: l.coursesSearchHint,
                clearLabel: l.courseCopyClearSearch,
                maxLength: 100,
                onSubmitted: (_) => _load(),
                onClear: () {
                  _search.clear();
                  _load();
                },
              ),
            Wrap(
              spacing: 4,
              children: [
                for (final value in ['undergraduate', 'graduate'])
                  if (!_detail)
                    GfButton(
                      label: value == 'graduate'
                          ? l.academyGrad
                          : l.academyUndergrad,
                      variant: value == _audience
                          ? GfButtonVariant.primary
                          : GfButtonVariant.ghost,
                      size: GfButtonSize.small,
                      onPressed: () {
                        _audience = value;
                        _load();
                      },
                    ),
                GfButton(
                  label: _history ? l.academyHistory : l.academyCurrent,
                  variant: GfButtonVariant.ghost,
                  size: GfButtonSize.small,
                  onPressed: () {
                    _history = !_history;
                    _load();
                  },
                ),
              ],
            ),
            if (_error != null)
              GfErrorRetry(
                message: resolveErrorMessage(l, _error!),
                onRetry: () => _load(),
              ),
            if (!_loading && _items.isEmpty && _error == null)
              Padding(
                padding: const EdgeInsets.all(20),
                child: GfText(l.academyNone),
              ),
            for (final item in _items) ...[
              GfDivider(color: colors.separator),
              InkWell(
                onTap: _detail ? null : () => _open(item.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GfText(item.title, style: type.heading),
                      const SizedBox(height: 6),
                      GfText(
                        [
                          if (item.creditX10 != null)
                            l.academyCredits(item.creditX10! % 10 == 0 ? item.creditX10! ~/ 10 : item.creditX10! / 10),
                          l.academyTeachers(
                            item.options
                                .where(
                                  (o) => !o.historical && o.scope == 'teacher',
                                )
                                .length,
                          ),
                          l.academyReviews(item.stats.reviews),
                        ].join(' · '),
                        style: type.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      if (!_detail && _search.text.isNotEmpty)
                        GfText(
                          item.options
                              .take(4)
                              .expand((o) => o.members)
                              .map((m) => m.name)
                              .toSet()
                              .join(' · '),
                          style: type.small,
                        ),
                    ],
                  ),
                ),
              ),
              if (_detail) ...[
                Wrap(
                  children: [
                    for (final e in {
                      'all': l.academyAll,
                      'course': l.academyCourse,
                      'reference': l.academyReference,
                    }.entries)
                      GfButton(
                        label: e.value,
                        size: GfButtonSize.small,
                        variant: GfButtonVariant.ghost,
                        onPressed: () => _reviews(item.id, e.value, e.key),
                      ),
                  ],
                ),
                for (final opt in item.options) _option(item, opt, l),
                if (item.related.isNotEmpty)
                  GfText(l.academyRelated, style: type.heading),
                for (final other in item.related)
                  GfButton(
                    label: other.title,
                    variant: GfButtonVariant.ghost,
                    onPressed: () => _open(other.id, relatedAudience: other.audience),
                  ),
              ],
            ],
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            if (!_loading && _error == null && _total > _items.length)
              GfButton(
                label: l.academyMore,
                onPressed: () => _load(more: true),
              ),
          ],
        ),
      ),
    );
  }

  Widget _option(AcademyResult item, AcademyOption opt, AppLocalizations l) {
    final name = opt.members.isEmpty
        ? l.academyUnknown
        : opt.members.map((m) => m.name).join(' · ');
    final score = opt.stats;
    final type = GfTheme.typographyOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GfText(
            [
              name,
              if (opt.scope == 'team') l.academyTeam,
              if (opt.historical) l.academyPast,
            ].join(' · '),
            style: type.heading,
          ),
          GfText(
            [
              score.ratings == 0
                  ? l.coursesNoRating
                  : '★ ${(score.sum / score.ratings).toStringAsFixed(1)}',
              l.academyScore(score.ratings),
              if (score.ratings > 0 && score.ratings < 3) l.academySmall,
            ].join(' · '),
            style: type.small,
          ),
          if (opt.scope != 'unknown')
            Align(
              alignment: Alignment.centerLeft,
              child: GfButton(
                label: l.academyReviews(score.reviews),
                size: GfButtonSize.small,
                variant: GfButtonVariant.ghost,
                onPressed: () => _reviews(
                  item.id,
                  name,
                  opt.scope,
                  teacher: opt.scope == 'teacher' ? opt.members.first.id : null,
                  section: opt.scope == 'team' ? opt.classes.first : null,
                ),
              ),
            ),
          if (opt.classes.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: GfText(l.academyClasses(opt.classCount), style: type.body),
              children: [
                for (final cl in opt.classes)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GfText(
                        [
                          cl.term,
                          cl.code,
                          cl.newCode,
                          cl.classCode,
                          cl.displayCode,
                          cl.campus,
                          cl.faculty,
                          cl.language,
                          cl.assessment,
                        ].where((s) => s.isNotEmpty).toSet().join(' · '),
                        style: type.small,
                      ),
                      if (cl.schedule.isNotEmpty)
                        GfText(cl.schedule, style: type.caption),
                      Wrap(
                        children: [
                          GfButton(
                            label: l.academySection,
                            variant: GfButtonVariant.ghost,
                            size: GfButtonSize.small,
                            onPressed: () => _reviews(
                              item.id,
                              [
                                cl.classCode,
                                cl.displayCode,
                                cl.newCode,
                                cl.code,
                              ].firstWhere(
                                (s) => s.isNotEmpty,
                                orElse: () => l.academySection,
                              ),
                              'section',
                              section: cl,
                            ),
                          ),
                          if (cl.cardId > 0 && cl.offeringId > 0)
                            GfButton(
                              label: l.academyOpen,
                              size: GfButtonSize.small,
                              onPressed: () => context.push(
                                '/courses/${cl.cardId}?offeringId=${cl.offeringId}',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Reviews extends ConsumerStatefulWidget {
  const _Reviews({
    required this.title,
    required this.course,
    required this.scope,
    this.section,
    this.teacher,
  });
  final String title;
  final int course;
  final String scope;
  final AcademyClass? section;
  final int? teacher;
  @override
  ConsumerState<_Reviews> createState() => _ReviewsState();
}

class _ReviewsState extends ConsumerState<_Reviews> {
  final _rows = <ReviewPayload>[];
  String? _cursor;
  int _total = 0;
  Object? _error;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _next();
  }

  Future<void> _next() async {
    if (_busy) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(courseRepositoryProvider)
          .academyReviews(
            courseId: widget.course,
            scope: widget.scope,
            teacherId: widget.teacher,
            sectionId: widget.section?.sectionId,
            batchId: widget.scope == 'team' ? widget.section?.batchId : null,
            cursor: _cursor,
          );
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      setState(() {
        _rows.addAll(page.list);
        _cursor = page.nextCursor;
        _total = page.total;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final type = GfTheme.typographyOf(context);
    return Column(
      children: [
        GfSheetHeader(title: '${widget.title} · ${l.academyReviews(_total)}'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.scope == 'reference') GfText(l.academyReferenceNote),
              for (final r in _rows) ...[
                GfText(
                  [
                    reviewAuthorLabel(r, CourseCopy(l)),
                    r.createdAt.split('T').first,
                    if (r.rating != null) '★ ${r.rating}',
                  ].join(' · '),
                  style: type.caption,
                ),
                const SizedBox(height: 6),
                if (r.contentHtml.isEmpty)
                  GfText(r.content)
                else
                  GfHtmlContent(
                    html: r.contentHtml,
                    profile: GfRichContentTypography.of(context, userScale: ref.watch(contentFontScaleProvider), compact: true),
                    baseUrl: Uri.parse(ref.read(apiClientProvider).baseUrl),
                  ),
                const SizedBox(height: 18),
              ],
              if (_busy) const LinearProgressIndicator(),
              if (_error != null)
                GfErrorRetry(
                  message: resolveErrorMessage(l, _error!),
                  onRetry: _next,
                )
              else if (_cursor != null && !_busy)
                GfButton(label: l.academyMore, onPressed: _next),
            ],
          ),
        ),
      ],
    );
  }
}
