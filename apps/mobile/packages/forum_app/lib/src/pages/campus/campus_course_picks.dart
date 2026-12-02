import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../widgets/status_views.dart';
import '../courses/course_common.dart';

final campusCoursesProvider =
    FutureProvider.autoDispose<CourseListResultPayload>(
      (ref) => ref
          .watch(courseRepositoryProvider)
          .list(size: 3, onlyWithReviews: true),
    );

/// Public course recommendations shared by signed-in and guest landing views.
class CampusCoursePicks extends ConsumerWidget {
  const CampusCoursePicks({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final type = GfTheme.typographyOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            GfText(l.campusCoursesTitle, style: type.title2),
            TextButton(
              onPressed: () => context.push('/courses'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: GfText(
                      l.coursesTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 2),
                  GfSymbol('chevron-right', size: 16, color: colors.primary),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ref
            .watch(campusCoursesProvider)
            .when(
              loading: () => const GfLoading(),
              error: (_, _) => GfErrorRetry(
                message: l.commonRetry,
                onRetry: () => ref.invalidate(campusCoursesProvider),
              ),
              data: (result) => result.list.isEmpty
                  ? GfEmpty(message: l.campusCoursesEmpty)
                  : Material(
                      color: colors.surfaceTonal,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(GfRadius.lg),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < result.list.length; i++) ...[
                            if (i > 0)
                              GfDivider(inset: 16, color: colors.separator),
                            _buildCourseTile(
                              context,
                              result.list[i],
                              l,
                              colors,
                              type,
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
      ],
    );
  }

  Widget _buildCourseTile(
    BuildContext context,
    CourseSummaryPayload course,
    AppLocalizations l,
    GfColors colors,
    GfTypography type,
  ) {
    final double? rating = course.ratingAvg;
    final bool hasRating = rating != null;
    return ListTile(
      key: ValueKey('campus-course-${course.id}'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: GfText(
        course.name,
        style: type.bodyStrong.copyWith(color: colors.textPrimary),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: GfText(
          '${courseTeacherLabel(course, CourseCopy(l))} · ${course.department}',
          style: type.small.copyWith(color: colors.textSecondary),
        ),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: hasRating ? colors.toneSoft(GfTone.warning) : colors.fill,
          borderRadius: BorderRadius.circular(GfRadius.full),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasRating) ...[
              GfSymbol('star-filled', size: 12, color: colors.warning),
              const SizedBox(width: 4),
            ],
            GfText(
              hasRating ? rating.toStringAsFixed(1) : '—',
              style: type.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: hasRating
                    ? colors.toneOnSoft(GfTone.warning)
                    : colors.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
      onTap: () => context.push('/courses/${course.id}'),
    );
  }
}
