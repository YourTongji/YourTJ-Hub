import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/gf_theme.dart';
import '../twemoji/twemoji_text.dart';
import 'atoms/gf_avatar_stack.dart';
import 'gf_chip.dart';
import 'gf_symbol.dart';

/// Category metadata for [GfTopicRow].
class GfTopicCategory {
  const GfTopicCategory({required this.name, required this.color, this.onTap});

  final String name;
  final Color color;
  final VoidCallback? onTap;
}

/// Why a personalized feed shows a topic. The mark borrows the glyph of the
/// element that justifies the reason, so the line reads as part of the item
/// rather than a caption floating above it.
class GfTopicContext {
  const GfTopicContext({
    required this.label,
    required this.symbol,
    this.newReplies = false,
  });

  final String label;

  /// ReIcon Outline glyph; every reason uses one so the marks stay uniform.
  final String symbol;

  /// The reason is new replies: the mark and the reply count share the accent
  /// the feed already uses for unseen content.
  final bool newReplies;

  Widget mark(BuildContext context, {required double size}) {
    final colors = GfTheme.colorsOf(context);
    return GfSymbol(
      symbol,
      size: size,
      color: newReplies ? colors.primary : colors.iconMuted,
    );
  }
}

enum GfTopicContentType { question, solvedQuestion, moment, article }

/// Above this scale the compact title and excerpt can each wrap.
const double _enlargedTextScaleCeiling = 1.5;

/// Compact reading row with categories sharing the metadata band. Interactive
/// chips keep their 44px targets; narrow windows/large text wrap the metadata.
/// The inset divider is painted and never adds an empty footer to the layout.
class GfTopicRow extends StatelessWidget {
  const GfTopicRow({
    super.key,
    required this.title,
    required this.description,
    required this.categories,
    required this.participantAvatarUrls,
    this.participantFrameColors = const [],
    this.participantFrameAssetUrls = const [],
    this.participantFrameScales = const [],
    required this.activityText,
    required this.replyCount,
    this.onTap,
    this.pinned = false,
    required this.pinnedLabel,
    this.unseen = false,
    this.viewCount,
    this.hot = false,
    this.showDivider = true,
    this.home = false,
    this.contentType,
    this.contentTypeLabel,
    this.feedContext,
    this.descriptionSpan,
  });

  final String title;
  final String description;
  final List<GfTopicCategory> categories;
  final List<String> participantAvatarUrls;
  final List<List<Color>> participantFrameColors;
  final List<String> participantFrameAssetUrls;
  final List<double> participantFrameScales;
  final String activityText;
  final int replyCount;
  final VoidCallback? onTap;
  final bool pinned;

  /// Localized screen-reader label for the pin mark; required so call sites
  /// cannot fall back to an untranslated default.
  final String pinnedLabel;
  final bool unseen;
  final int? viewCount;
  final bool hot;
  final bool showDivider;

  /// Retains the web Home minimum; text can always grow beyond it.
  final bool home;
  final GfTopicContentType? contentType;
  final String? contentTypeLabel;

  /// Personalized-feed reason, shown as a quiet lead-in above the title.
  final GfTopicContext? feedContext;

  /// Prebuilt rich excerpt (page-level sticker resolution). When present it
  /// owns the text and [description] stays empty; the row ignores taps inside
  /// it so the item's own ink target stays the only one.
  final InlineSpan? descriptionSpan;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    final titleStyle = typography.heading;
    final titleSize = titleStyle.fontSize!;
    final enlargedText =
        MediaQuery.textScalerOf(context).scale(titleSize) >
        titleSize * _enlargedTextScaleCeiling;
    final bool hasTitle = title.isNotEmpty;
    final descriptionStyle = typography.small.copyWith(
      color: colors.textPrimary.withValues(alpha: colors.isDark ? .84 : .80),
    );
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: home ? 76 : 44),
        color: colors.canvas,
        child: Stack(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                10,
                16,
                categories.isEmpty ? 10 : 0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (feedContext case final feedContext?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        children: [
                          feedContext.mark(context, size: 14),
                          const SizedBox(width: 6),
                          Expanded(
                            child: GfText(
                              feedContext.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 12,
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (hasTitle || pinned || contentType != null || hot)
                    Row(
                      children: [
                        if (pinned) ...[
                          Semantics(
                            label: pinnedLabel,
                            child: GfSymbol(
                              'pin-filled',
                              size: 16,
                              color: colors.error,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: GfText(
                            title,
                            maxLines: enlargedText ? 2 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: titleStyle,
                          ),
                        ),
                        if (unseen) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: colors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                        if (contentType != null &&
                            contentTypeLabel != null) ...[
                          const SizedBox(width: 6),
                          _typeBadge(context),
                        ],
                        if (hot) ...[
                          const SizedBox(width: 6),
                          GfSymbol('flame', size: 12, color: colors.warning),
                          const SizedBox(width: 2),
                          GfText(
                            'hot',
                            style: TextStyle(
                              color: colors.warning,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  if (description.isNotEmpty || descriptionSpan != null)
                    Padding(
                      padding: EdgeInsets.only(top: hasTitle ? 4 : 0),
                      // Sticker spans carry their own tappable image; the row
                      // owns taps and long presses, so the excerpt must not
                      // compete for them.
                      child: descriptionSpan == null
                          ? GfText(
                              description,
                              maxLines: enlargedText ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: descriptionStyle,
                            )
                          : IgnorePointer(
                              child: GfText.rich(
                                descriptionSpan!,
                                maxLines: enlargedText ? 2 : 1,
                                overflow: TextOverflow.ellipsis,
                                style: descriptionStyle,
                              ),
                            ),
                    ),
                  Padding(
                    padding: EdgeInsets.only(top: categories.isEmpty ? 4 : 0),
                    child: _metadata(context),
                  ),
                ],
              ),
            ),
            if (showDivider)
              PositionedDirectional(
                start: 0,
                end: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: Container(
                    height: gfHairline(context),
                    color: colors.separator,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _typeBadge(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final (symbol, color) = switch (contentType!) {
      GfTopicContentType.question => (
        'circle-help',
        dark ? colors.success : const Color(0xFF047857),
      ),
      GfTopicContentType.solvedQuestion => (
        'circle-check',
        dark ? colors.success : const Color(0xFF047857),
      ),
      GfTopicContentType.moment => (
        'sparkles',
        dark ? const Color(0xFFC084FC) : const Color(0xFF9333EA),
      ),
      GfTopicContentType.article => (
        'book-open',
        dark ? colors.warning : const Color(0xFF92400E),
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(GfRadius.xs),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GfSymbol(symbol, size: 12, color: color),
          const SizedBox(width: 3),
          GfText(
            contentTypeLabel!,
            style: TextStyle(
              color: color,
              fontSize: 11,
              height: 1.25,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metadata(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final style = GfTheme.typographyOf(context).caption.copyWith(
      color: colors.textPrimary.withValues(alpha: .68),
    );
    final avatars = participantAvatarUrls.take(4).toList();
    final metrics = Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (avatars.isNotEmpty)
          GfAvatarStack(
            avatarUrls: avatars,
            frameColors: participantFrameColors,
            frameAssetUrls: participantFrameAssetUrls,
            frameScales: participantFrameScales,
            size: GfAvatarStackSize.sm,
          ),
        GfText(activityText, style: style),
        Builder(
          builder: (context) {
            final replyStyle = feedContext?.newReplies == true
                ? style.copyWith(color: colors.primary)
                : style;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GfSymbol('message-circle', size: 14, color: replyStyle.color),
                const SizedBox(width: 4),
                GfText('$replyCount', style: replyStyle),
              ],
            );
          },
        ),
      ],
    );
    if (categories.isEmpty) return metrics;
    final categoryRail = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < categories.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            GfChip(
              label: categories[i].name,
              color: categories[i].color,
              onTap: categories[i].onTap,
            ),
          ],
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Measure the actual localized/scaled metadata. A fixed-width shortcut
        // clips long German dates or large counts at otherwise ordinary widths.
        // Perf-sensitive: each build runs two TextPainter layouts, but only for
        // rows with categories. ListView builds rows lazily so this stays off
        // the frame-critical path today; revisit here first if list scroll
        // profiling regresses.
        double textWidth(String text) {
          final painter = TextPainter(
            text: TextSpan(
              text: text,
              style: DefaultTextStyle.of(context).style.merge(style),
            ),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width;
        }

        final avatarWidth = avatars.isEmpty
            ? 0
            : 24 + (avatars.length - 1) * 16 + 8;
        final metricsWidth =
            avatarWidth +
            textWidth(activityText) +
            8 +
            18 +
            textWidth('$replyCount');
        final categoryWidth = math.max(
          88.0,
          MediaQuery.textScalerOf(context).scale(64),
        );
        if (metricsWidth + 8 + categoryWidth > constraints.maxWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [metrics, categoryRail],
          );
        }
        return Row(
          children: [
            metrics,
            const SizedBox(width: 8),
            Expanded(child: categoryRail),
          ],
        );
      },
    );
  }
}
