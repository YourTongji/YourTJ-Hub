import '../atoms/gf_decorated_name.dart';
import 'package:flutter/material.dart';

import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../atoms/gf_avatar.dart';
import '../atoms/gf_loading_indicator.dart';
import '../gf_symbol.dart';

/// A person in a relationship list, with identity and bio on one reading axis.
class GfConnectionRow extends StatelessWidget {
  const GfConnectionRow({
    super.key,
    required this.name,
    required this.username,
    required this.avatarUrl,
    this.avatarFrameColors = const [],
    this.avatarFrameAssetUrl = '',
    this.avatarFrameScale = 1.25,
    this.nicknameColors = const [],
    required this.bio,
    this.action,
    this.onTap,
  });
  final String name, username, avatarUrl, bio;
  final List<Color> avatarFrameColors, nicknameColors;
  final Widget? action;
  final VoidCallback? onTap;

  final String avatarFrameAssetUrl;
  final double avatarFrameScale;
  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GfDecoratedName(
          name,
          colors: nicknameColors,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: typography.bodyStrong.copyWith(
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
        GfText(
          '@$username',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: typography.subhead.copyWith(color: colors.textSecondary),
        ),
      ],
    );
    return Material(
      color: colors.canvas,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GfSpace.gutter,
            vertical: GfSpace.md + 2,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GfAvatar(
                frameColors: avatarFrameColors,
                frameAssetUrl: avatarFrameAssetUrl,
                frameScale: avatarFrameScale,
                src: avatarUrl,
                size: 48,
              ),
              const SizedBox(width: GfSpace.md),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final stackAction =
                        constraints.maxWidth < 240 ||
                        MediaQuery.textScalerOf(context).scale(15) > 20;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (stackAction)
                          identity
                        else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: identity),
                              if (action != null) ...[
                                const SizedBox(width: GfSpace.md),
                                action!,
                              ],
                            ],
                          ),
                        if (bio.trim().isNotEmpty) ...[
                          const SizedBox(height: GfSpace.xs),
                          GfText(
                            bio.trim(),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: typography.small.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                        if (stackAction && action != null) ...[
                          const SizedBox(height: GfSpace.sm),
                          action!,
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact relationship action; callers own mutation, rollback and auth.
class GfFollowButton extends StatelessWidget {
  const GfFollowButton({
    super.key,
    required this.following,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.symbol,
  });
  final bool following, busy;
  final String label;
  // 可选前置图标：互关时用与其他状态不同的符号区分（issue #1320）。
  final String? symbol;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    return OutlinedButton(
      onPressed: busy ? null : onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(96, GfControl.touch),
        padding: const EdgeInsets.symmetric(
          horizontal: GfSpace.lg,
          vertical: GfSpace.sm,
        ),
        shape: const StadiumBorder(),
        backgroundColor: following ? Colors.transparent : colors.baseContent,
        foregroundColor: following ? colors.textPrimary : colors.base100,
        side: BorderSide(
          color: following ? colors.outline : Colors.transparent,
        ),
        textStyle: typography.subhead.copyWith(
          height: 1.2,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy) ...[
            SizedBox(
              width: 16,
              height: 16,
              child: GfProgressIndicator(
                strokeWidth: 2,
                color: following ? colors.baseContent : colors.base100,
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (symbol != null) ...[
            GfSymbol(
              symbol!,
              size: 16,
              color: following ? colors.baseContent : colors.base100,
            ),
            const SizedBox(width: 6),
          ],
          Flexible(child: GfText(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}
