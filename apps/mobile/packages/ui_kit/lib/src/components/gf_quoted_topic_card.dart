import 'package:flutter/material.dart';

import '../theme/gf_theme.dart';
import '../twemoji/twemoji_text.dart';
import 'atoms/gf_avatar.dart';
import 'atoms/gf_decorated_name.dart';
import 'gf_media_image.dart';
import 'gf_symbol.dart';

/// Display data for a quoted topic embedded inside a feed card, topic detail,
/// or publish composer preview (depth = 1).
class GfQuotedTopicData {
  const GfQuotedTopicData({
    required this.id,
    this.title = '',
    this.description = '',
    this.authorName = '',
    this.authorAvatarUrl = '',
    this.authorNicknameColors = const <Color>[],
    this.authorAvatarFrameColors = const <Color>[],
    this.authorAvatarFrameAssetUrl = '',
    this.authorAvatarFrameScale = 1.25,
    this.activityText = '',
    this.thumbnailUrl = '',
    this.unavailable = false,
    this.unavailableLabel = 'This post is unavailable',
    this.onTap,
  });

  final int id;
  final String title;
  final String description;
  final String authorName;
  final String authorAvatarUrl;
  final List<Color> authorNicknameColors;
  final List<Color> authorAvatarFrameColors;
  final String authorAvatarFrameAssetUrl;
  final double authorAvatarFrameScale;
  final String activityText;
  final String thumbnailUrl;
  final bool unavailable;
  final String unavailableLabel;
  final VoidCallback? onTap;
}

/// Compact rounded quote-embed card modeled after X's inline quote surface:
/// hairline border, subtle tonal fill, mini 18px author header, clamped
/// title/excerpt, optional thumbnail, and a muted tombstone when unavailable.
class GfQuotedTopicCard extends StatelessWidget {
  const GfQuotedTopicCard({
    super.key,
    required this.data,
    this.onRemove,
    this.removeTooltip,
  });

  final GfQuotedTopicData data;
  final VoidCallback? onRemove;
  final String? removeTooltip;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final BorderRadius radius = BorderRadius.circular(GfRadius.md);
    final ShapeBorder shape = RoundedRectangleBorder(
      borderRadius: radius,
      side: BorderSide(color: colors.separator),
    );

    if (data.unavailable) {
      return Material(
        key: Key('gf-quoted-topic-unavailable-${data.id}'),
        color: colors.surfaceTonal,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: <Widget>[
              GfSymbol('eye-off', size: 15, color: colors.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: GfText(
                  data.unavailableLabel,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
              if (onRemove != null) ...<Widget>[
                const SizedBox(width: 4),
                _RemoveButton(onPressed: onRemove!, tooltip: removeTooltip),
              ],
            ],
          ),
        ),
      );
    }

    final bool hasTitle = data.title.trim().isNotEmpty;
    final bool hasDescription = data.description.trim().isNotEmpty;
    final bool hasThumbnail = data.thumbnailUrl.trim().isNotEmpty;

    final Widget content = Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              GfAvatar(
                src: data.authorAvatarUrl,
                size: 18,
                frameColors: data.authorAvatarFrameColors,
                frameAssetUrl: data.authorAvatarFrameAssetUrl,
                frameScale: data.authorAvatarFrameScale,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: GfDecoratedName(
                        data.authorName,
                        colors: data.authorNicknameColors,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ),
                    if (data.activityText.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(width: 4),
                      ExcludeSemantics(
                        child: GfText(
                          '·',
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        flex: 0,
                        child: GfText(
                          data.activityText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 12,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (onRemove != null) ...<Widget>[
                const SizedBox(width: 4),
                _RemoveButton(onPressed: onRemove!, tooltip: removeTooltip),
              ],
            ],
          ),
          if (hasTitle || hasDescription || hasThumbnail) ...<Widget>[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (hasTitle)
                        GfText(
                          data.title,
                          maxLines: hasDescription ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 1.32,
                          ),
                        ),
                      if (hasDescription) ...<Widget>[
                        if (hasTitle) const SizedBox(height: 2),
                        GfText(
                          data.description,
                          maxLines: hasTitle ? 2 : 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary.withValues(
                              alpha: colors.isDark ? 0.8 : 0.76,
                            ),
                            fontSize: 13.5,
                            height: 1.38,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (hasThumbnail) ...<Widget>[
                  const SizedBox(width: 10),
                  _QuotedThumbnail(url: data.thumbnailUrl),
                ],
              ],
            ),
          ],
        ],
      ),
    );

    return Material(
      key: Key('gf-quoted-topic-card-${data.id}'),
      color: colors.surfaceTonal,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: data.onTap != null
          ? InkWell(onTap: data.onTap, borderRadius: radius, child: content)
          : content,
    );
  }
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onPressed, this.tooltip});

  final VoidCallback onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 44),
      style: const ButtonStyle(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: GfSymbol('x', size: 16, color: colors.textSecondary),
    );
  }
}

class _QuotedThumbnail extends StatelessWidget {
  const _QuotedThumbnail({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final BorderRadius radius = BorderRadius.circular(8);
    final int pixelSize = (56 * MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(1, 1000000);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: colors.mediaBorder, width: 0.5),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: colors.surfaceTonal,
          child: SizedBox(
            width: 56,
            height: 56,
            child: Image(
              image: GfMediaScope.imageProvider(
                context,
                url,
                width: pixelSize,
                height: pixelSize,
              ),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Center(
                child: GfSymbol('image-off', size: 18, color: colors.iconMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
