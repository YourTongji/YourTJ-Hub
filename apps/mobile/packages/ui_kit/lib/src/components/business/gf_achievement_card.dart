import 'package:flutter/material.dart';

import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../atoms/gf_badge_medallion.dart';

/// An earned badge with centered artwork and a readable, naturally sized title.
/// The full description remains accessible when its visual preview is clipped.
class GfAchievementCard extends StatelessWidget {
  static const double medallionSize = GfBadgeMedallion.defaultSize;

  const GfAchievementCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String title;
  final String description;
  final Widget icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final type = GfTheme.typographyOf(context);
    const radius = BorderRadius.all(Radius.circular(GfRadius.lg));
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: Material(
          color: colors.surfaceTonal,
          shape: const RoundedRectangleBorder(borderRadius: radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: GfSpace.lg,
                vertical: GfSpace.lg + 2,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExcludeSemantics(
                    child: Center(
                      child: GfBadgeMedallion(
                        icon: icon,
                        color: color,
                        size: medallionSize,
                      ),
                    ),
                  ),
                  const SizedBox(height: GfSpace.md),
                  GfText(
                    title,
                    textAlign: TextAlign.center,
                    style: type.small.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  if (description.trim().isNotEmpty) ...[
                    const SizedBox(height: GfSpace.xs + 2),
                    GfText(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: type.caption.copyWith(color: colors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
