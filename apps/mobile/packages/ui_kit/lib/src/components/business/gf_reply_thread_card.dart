import 'package:flutter/material.dart';

import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../atoms/gf_avatar.dart';
import '../atoms/gf_decorated_name.dart';
import '../gf_symbol.dart';

/// X-style vertical avatar-connector thread card for profile Replies.
///
/// Renders an upper parent node (parent post or topic opening context) linked
/// by a centered 2px vertical rail directly beneath the 38px parent avatar down
/// to the lower user reply node and compact engagement bar.
class GfReplyThreadCard extends StatelessWidget {
  const GfReplyThreadCard({
    super.key,
    required this.replyAuthorName,
    required this.replyAvatarUrl,
    required this.replyExcerpt,
    required this.replyTime,
    this.replyAuthorUsername = '',
    this.replyAvatarFrameColors = const [],
    this.replyAvatarFrameAssetUrl = '',
    this.replyAvatarFrameScale = 1.25,
    this.replyNicknameColors = const [],
    this.parentAuthorName = '',
    this.parentAuthorUsername = '',
    this.parentAvatarUrl = '',
    this.parentAvatarFrameColors = const [],
    this.parentAvatarFrameAssetUrl = '',
    this.parentAvatarFrameScale = 1.25,
    this.parentNicknameColors = const [],
    this.parentTime = '',
    this.parentExcerpt = '',
    this.topicTitle = '',
    this.replyingToLabel = '',
    this.fallbackContextLabel = '',
    this.topicReplyCount = 0,
    this.topicViewCount = 0,
    this.likeCount,
    this.liked,
    this.bookmarked,
    this.likeLabel = '',
    this.bookmarkLabel = '',
    this.replyActionLabel = '',
    this.interactionBusy = false,
    this.onTap,
    this.onParentTap,
    this.onParentAuthorTap,
    this.onReplyAuthorTap,
    this.onLike,
    this.onBookmark,
  });

  static const double avatarSize = 38;
  static const double avatarColumnWidth = 44;
  static const double connectorWidth = 2;
  static const double minConnectorHeight = 16;

  final String replyAuthorName;
  final String replyAuthorUsername;
  final String replyAvatarUrl;
  final List<Color> replyAvatarFrameColors;
  final String replyAvatarFrameAssetUrl;
  final double replyAvatarFrameScale;
  final List<Color> replyNicknameColors;
  final String replyExcerpt;
  final String replyTime;

  final String parentAuthorName;
  final String parentAuthorUsername;
  final String parentAvatarUrl;
  final List<Color> parentAvatarFrameColors;
  final String parentAvatarFrameAssetUrl;
  final double parentAvatarFrameScale;
  final List<Color> parentNicknameColors;
  final String parentTime;
  final String parentExcerpt;
  final String topicTitle;
  final String replyingToLabel;
  final String fallbackContextLabel;
  final int topicReplyCount;
  final int topicViewCount;

  final int? likeCount;
  final bool? liked;
  final bool? bookmarked;
  final String likeLabel;
  final String bookmarkLabel;
  final String replyActionLabel;
  final bool interactionBusy;

  final VoidCallback? onTap;
  final VoidCallback? onParentTap;
  final VoidCallback? onParentAuthorTap;
  final VoidCallback? onReplyAuthorTap;
  final VoidCallback? onLike;
  final VoidCallback? onBookmark;

  bool get _hasParentIdentity =>
      parentAuthorName.trim().isNotEmpty || topicTitle.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final secondaryStyle = TextStyle(
      fontSize: 13,
      height: 1.35,
      color: colors.textSecondary,
    );
    final hasActions =
        onTap != null ||
        (onLike != null && liked != null) ||
        (onBookmark != null && bookmarked != null);

    return Material(
      color: colors.canvas,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 10, 14, hasActions ? 2 : 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Upper parent node + dynamic-height vertical connector rail
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: avatarColumnWidth,
                          child: Column(
                            children: [
                              _ParentAvatarNode(
                                hasParentIdentity: _hasParentIdentity,
                                avatarUrl: parentAvatarUrl,
                                authorName: parentAuthorName,
                                frameColors: parentAvatarFrameColors,
                                frameAssetUrl: parentAvatarFrameAssetUrl,
                                frameScale: parentAvatarFrameScale,
                                onTap: onParentAuthorTap ?? onParentTap,
                              ),
                              Expanded(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    minHeight: minConnectorHeight,
                                  ),
                                  child: Center(
                                    child: SizedBox(
                                      key: const ValueKey(
                                        'reply-thread-connector',
                                      ),
                                      width: connectorWidth,
                                      height: double.infinity,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: colors.baseContent.withValues(
                                            alpha: colors.isDark ? 0.24 : 0.18,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            1,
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
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: onParentTap ?? onTap,
                            borderRadius: BorderRadius.circular(GfRadius.xs),
                            child: Padding(
                              padding: const EdgeInsets.only(
                                top: 2,
                                bottom: 10,
                              ),
                              child: _ParentContent(
                                hasParentIdentity: _hasParentIdentity,
                                parentAuthorName: parentAuthorName,
                                parentAuthorUsername: parentAuthorUsername,
                                parentNicknameColors: parentNicknameColors,
                                parentTime: parentTime,
                                topicTitle: topicTitle,
                                replyingToLabel: replyingToLabel,
                                parentExcerpt: parentExcerpt,
                                fallbackContextLabel: fallbackContextLabel,
                                topicReplyCount: topicReplyCount,
                                topicViewCount: topicViewCount,
                                secondaryStyle: secondaryStyle,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Lower user reply node
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: avatarColumnWidth,
                        child: _AvatarTapBox(
                          label: replyAuthorName,
                          onTap: onReplyAuthorTap,
                          child: GfAvatar(
                            key: const ValueKey('reply-thread-user-avatar'),
                            src: replyAvatarUrl,
                            size: avatarSize,
                            frameColors: replyAvatarFrameColors,
                            frameAssetUrl: replyAvatarFrameAssetUrl,
                            frameScale: replyAvatarFrameScale,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: _AuthorMetaLine(
                                name: replyAuthorName,
                                username: replyAuthorUsername,
                                nicknameColors: replyNicknameColors,
                                time: replyTime,
                                secondaryStyle: secondaryStyle,
                              ),
                            ),
                            if (replyExcerpt.trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: GfText(
                                  replyExcerpt.trim(),
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    height: 1.42,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                            if (hasActions)
                              _ReplyActionBar(
                                onOpenThread: onTap,
                                replyActionLabel: replyActionLabel,
                                liked: liked,
                                bookmarked: bookmarked,
                                likeCount: likeCount,
                                likeLabel: likeLabel,
                                bookmarkLabel: bookmarkLabel,
                                busy: interactionBusy,
                                onLike: onLike,
                                onBookmark: onBookmark,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: gfHairline(context),
            child: ColoredBox(color: colors.separator),
          ),
        ],
      ),
    );
  }
}

class _AvatarTapBox extends StatelessWidget {
  const _AvatarTapBox({
    required this.child,
    required this.label,
    this.onTap,
  });

  final Widget child;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = SizedBox.square(
      dimension: GfReplyThreadCard.avatarColumnWidth,
      child: Center(child: child),
    );
    if (onTap == null) return box;
    return Semantics(
      button: true,
      label: label.isEmpty ? null : label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: box,
      ),
    );
  }
}

class _ParentAvatarNode extends StatelessWidget {
  const _ParentAvatarNode({
    required this.hasParentIdentity,
    required this.avatarUrl,
    required this.authorName,
    required this.frameColors,
    required this.frameAssetUrl,
    required this.frameScale,
    this.onTap,
  });

  final bool hasParentIdentity;
  final String avatarUrl;
  final String authorName;
  final List<Color> frameColors;
  final String frameAssetUrl;
  final double frameScale;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final Widget visual = hasParentIdentity
        ? GfAvatar(
            key: const ValueKey('reply-thread-parent-avatar'),
            src: avatarUrl,
            size: GfReplyThreadCard.avatarSize,
            frameColors: frameColors,
            frameAssetUrl: frameAssetUrl,
            frameScale: frameScale,
          )
        : Container(
            key: const ValueKey('reply-thread-parent-fallback-badge'),
            width: GfReplyThreadCard.avatarSize,
            height: GfReplyThreadCard.avatarSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.surfaceTonal,
              border: Border.all(color: colors.separator),
            ),
            child: Center(
              child: GfSymbol(
                'message-circle',
                size: 18,
                color: colors.textSecondary,
              ),
            ),
          );
    return _AvatarTapBox(label: authorName, onTap: onTap, child: visual);
  }
}

class _AuthorMetaLine extends StatelessWidget {
  const _AuthorMetaLine({
    required this.name,
    required this.username,
    required this.nicknameColors,
    required this.time,
    required this.secondaryStyle,
  });

  final String name;
  final String username;
  final List<Color> nicknameColors;
  final String time;
  final TextStyle secondaryStyle;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final handle = username.trim();
    return Wrap(
      spacing: 5,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (name.trim().isNotEmpty)
          GfDecoratedName(
            name.trim(),
            colors: nicknameColors,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.35,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        if (handle.isNotEmpty)
          GfText(
            '@$handle',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: secondaryStyle,
          ),
        if (time.trim().isNotEmpty)
          GfText(
            '· ${time.trim()}',
            maxLines: 1,
            softWrap: false,
            style: secondaryStyle,
          ),
      ],
    );
  }
}

class _ParentContent extends StatelessWidget {
  const _ParentContent({
    required this.hasParentIdentity,
    required this.parentAuthorName,
    required this.parentAuthorUsername,
    required this.parentNicknameColors,
    required this.parentTime,
    required this.topicTitle,
    required this.replyingToLabel,
    required this.parentExcerpt,
    required this.fallbackContextLabel,
    required this.topicReplyCount,
    required this.topicViewCount,
    required this.secondaryStyle,
  });

  final bool hasParentIdentity;
  final String parentAuthorName;
  final String parentAuthorUsername;
  final List<Color> parentNicknameColors;
  final String parentTime;
  final String topicTitle;
  final String replyingToLabel;
  final String parentExcerpt;
  final String fallbackContextLabel;
  final int topicReplyCount;
  final int topicViewCount;
  final TextStyle secondaryStyle;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    if (!hasParentIdentity) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: GfText(
          fallbackContextLabel,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: secondaryStyle.copyWith(fontWeight: FontWeight.w500),
        ),
      );
    }

    final cleanTitle = topicTitle.trim();
    final cleanExcerpt = parentExcerpt.trim();
    final cleanReplyingTo = replyingToLabel.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (parentAuthorName.trim().isNotEmpty)
          _AuthorMetaLine(
            name: parentAuthorName,
            username: parentAuthorUsername,
            nicknameColors: parentNicknameColors,
            time: parentTime,
            secondaryStyle: secondaryStyle,
          ),
        if (cleanReplyingTo.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: GfText(
              cleanReplyingTo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: secondaryStyle.copyWith(color: colors.primary),
            ),
          ),
        if (cleanTitle.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(
              top: parentAuthorName.trim().isEmpty && cleanReplyingTo.isEmpty
                  ? 0
                  : 3,
            ),
            child: GfText(
              cleanTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.35,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.15,
                color: colors.textPrimary,
              ),
            ),
          ),
        if (cleanExcerpt.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: GfText(
              cleanExcerpt,
              maxLines: cleanTitle.isEmpty ? 3 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: cleanTitle.isEmpty
                    ? colors.textPrimary
                    : colors.textSecondary,
              ),
            ),
          ),
        if (topicReplyCount > 0 || topicViewCount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 14,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (topicReplyCount > 0)
                  _TinyStat(
                    symbol: 'message-circle',
                    count: topicReplyCount,
                    color: colors.textSecondary,
                  ),
                if (topicViewCount > 0)
                  _TinyStat(
                    symbol: 'eye',
                    count: topicViewCount,
                    color: colors.textSecondary,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _TinyStat extends StatelessWidget {
  const _TinyStat({
    required this.symbol,
    required this.count,
    required this.color,
  });

  final String symbol;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GfSymbol(symbol, size: 13, color: color),
        const SizedBox(width: 4),
        GfText(
          '$count',
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontSize: 12,
            height: 1.2,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _ReplyActionBar extends StatelessWidget {
  const _ReplyActionBar({
    required this.onOpenThread,
    required this.replyActionLabel,
    required this.liked,
    required this.bookmarked,
    required this.likeCount,
    required this.likeLabel,
    required this.bookmarkLabel,
    required this.busy,
    required this.onLike,
    required this.onBookmark,
  });

  final VoidCallback? onOpenThread;
  final String replyActionLabel;
  final bool? liked;
  final bool? bookmarked;
  final int? likeCount;
  final String likeLabel;
  final String bookmarkLabel;
  final bool busy;
  final VoidCallback? onLike;
  final VoidCallback? onBookmark;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final isLiked = liked == true;
    final isBookmarked = bookmarked == true;
    return Row(
      children: [
        if (onOpenThread != null)
          IconButton(
            tooltip: replyActionLabel.isEmpty ? null : replyActionLabel,
            onPressed: onOpenThread,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: GfSymbol(
              'message-circle',
              size: 16,
              color: colors.textSecondary,
            ),
          ),
        if (onLike != null && liked != null)
          Tooltip(
            message: likeLabel,
            child: TextButton.icon(
              onPressed: busy ? null : onLike,
              icon: GfSymbol(
                isLiked ? 'heart-filled' : 'heart',
                size: 16,
                color: isLiked ? colors.error : colors.textSecondary,
              ),
              label: GfText(
                '${likeCount ?? 0}',
                semanticsLabel: '${likeCount ?? 0}',
                style: TextStyle(
                  fontSize: 12.5,
                  color: isLiked ? colors.error : colors.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              style: TextButton.styleFrom(
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: isLiked ? colors.error : colors.textSecondary,
              ),
            ),
          )
        else if (likeCount != null && likeCount! > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: _TinyStat(
              symbol: 'heart',
              count: likeCount!,
              color: colors.textSecondary,
            ),
          ),
        if (onBookmark != null && bookmarked != null)
          IconButton(
            tooltip: bookmarkLabel.isEmpty ? null : bookmarkLabel,
            onPressed: busy ? null : onBookmark,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: GfSymbol(
              isBookmarked ? 'bookmark-filled' : 'bookmark',
              size: 16,
              color: isBookmarked ? colors.primary : colors.textSecondary,
            ),
          ),
      ],
    );
  }
}
