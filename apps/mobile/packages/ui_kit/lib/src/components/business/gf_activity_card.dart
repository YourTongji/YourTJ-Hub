import 'package:flutter/material.dart';
import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_icon_tile.dart';

/// A compact activity entry: action mark, readable preview, then timestamp.
class GfActivityCard extends StatelessWidget {
  const GfActivityCard({
    super.key,
    required this.symbol,
    required this.title,
    required this.time,
    this.color,
    this.onTap,
  });
  final String symbol;
  final String title;
  final String time;
  final Color? color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GfSpace.gutter,
        GfSpace.sm + 2,
        GfSpace.gutter,
        0,
      ),
      child: Material(
        color: colors.surfaceTonal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GfRadius.lg),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(GfSpace.md + 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GfIconTile(symbol, color: color, size: 34),
                const SizedBox(width: GfSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GfText(
                        title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: typography.bodyStrong.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: GfSpace.xs + 1),
                      GfText(
                        time,
                        style: typography.caption.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
