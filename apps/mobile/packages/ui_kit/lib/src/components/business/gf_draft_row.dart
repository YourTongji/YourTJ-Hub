import 'package:flutter/material.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_symbol.dart';

import '../../theme/gf_theme.dart';
import '../atoms/gf_badge.dart';
import '../gf_chip.dart';
import '../gf_topic_row.dart';

/// Draft list row mirroring web DraftsPage.vue mobile layout: `px-4 py-3`,
/// title (16px) + category chips + blocked badge, one-line description,
/// meta row (created / views / replies) and an edit button.
class GfDraftRow extends StatelessWidget {
  const GfDraftRow({
    super.key,
    required this.title,
    required this.description,
    required this.categories,
    required this.blocked,
    required this.meta,
    required this.updatedTime,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.showDelete = false,
    this.deleteLabel = 'Delete',
    this.editLabel = 'Edit',
    this.blockedLabel = 'Blocked',
  });

  final String title;
  final String editLabel;
  final String blockedLabel;
  final String description;
  final List<GfTopicCategory> categories;
  final bool blocked;

  /// One-line meta, e.g. `2026-08-01 · 120 浏览 · 5 回复`.
  final String meta;

  /// Updated time label (web `text-xs`).
  final String updatedTime;

  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool showDelete;
  final String deleteLabel;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GfSpace.gutter,
          vertical: GfSpace.md + 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: GfSpace.sm,
              runSpacing: GfSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                GfText(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: typography.heading.copyWith(color: colors.textPrimary),
                ),
                if (blocked)
                  GfBadge(
                    label: blockedLabel,
                    variant: GfBadgeVariant.error,
                    icon: const GfSymbol('shield-check', size: 12),
                  ),
              ],
            ),
            if (description.isNotEmpty) ...<Widget>[
              const SizedBox(height: GfSpace.xs),
              GfText(
                description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: typography.caption.copyWith(color: colors.textSecondary),
              ),
            ],
            if (categories.isNotEmpty || meta.isNotEmpty) ...<Widget>[
              const SizedBox(height: GfSpace.sm),
              Wrap(
                spacing: GfSpace.xs + 2,
                runSpacing: GfSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  for (final GfTopicCategory category in categories)
                    GfChip(label: category.name, color: category.color),
                  if (meta.isNotEmpty)
                    GfText(
                      meta,
                      style: typography.meta.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: GfSpace.sm),
            Wrap(
              spacing: GfSpace.sm,
              runSpacing: GfSpace.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                GfText(
                  updatedTime,
                  style: typography.meta.copyWith(
                    color: colors.textPlaceholder,
                  ),
                ),
                if (onEdit != null)
                  _DraftRowAction(
                    label: editLabel,
                    symbol: 'square-pen',
                    color: colors.primary,
                    backgroundColor: colors.primarySoft,
                    onPressed: onEdit,
                  ),
                if (showDelete)
                  _DraftRowAction(
                    label: deleteLabel,
                    symbol: 'trash-2',
                    color: colors.error,
                    backgroundColor: colors.toneSoft(GfTone.error),
                    onPressed: onDelete,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DraftRowAction extends StatelessWidget {
  const _DraftRowAction({
    required this.label,
    required this.symbol,
    required this.color,
    required this.backgroundColor,
    required this.onPressed,
  });

  final String label;
  final String symbol;
  final Color color;
  final Color backgroundColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: color,
        disabledForegroundColor: colors.textDisabled,
        backgroundColor: onPressed == null ? colors.fill : backgroundColor,
        shape: const StadiumBorder(),
        minimumSize: const Size(GfControl.touch, GfControl.compact),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(
          horizontal: GfSpace.md,
          vertical: GfSpace.xs + 2,
        ),
        textStyle: typography.meta.copyWith(fontWeight: FontWeight.w600),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          GfSymbol(
            symbol,
            size: 14,
            color: onPressed == null ? colors.textDisabled : color,
          ),
          const SizedBox(width: GfSpace.xs + 1),
          Flexible(child: GfText(label)),
        ],
      ),
    );
  }
}
