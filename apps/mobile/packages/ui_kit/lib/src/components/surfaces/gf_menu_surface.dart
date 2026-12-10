import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_symbol.dart';
import 'gf_glass_group.dart';
import 'gf_glass_surface.dart';

/// Floating Liquid Glass menu surface with concentric superellipse corners
/// (`24dp`), OLED smoked lift, 1-physical-pixel Fresnel rim, and external
/// shadow.
///
/// Wraps itself in an isolated [GfGlassGroup] by default (`isolateGlassGroup:
/// true`) so overlay menus never share a [BackdropKey] with underlying shell
/// chrome and never trigger glass-on-glass stacking.
class GfMenuSurface extends StatelessWidget {
  const GfMenuSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(6),
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
    this.clarity,
    this.tier,
    this.isolateGlassGroup = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final bool isolateGlassGroup;

  @override
  Widget build(BuildContext context) {
    final Widget surface = Semantics(
      role: SemanticsRole.menu,
      explicitChildNodes: true,
      child: GfGlassSurface.regular(
        shape: GfGlassShape.superellipse,
        borderRadius: borderRadius,
        elevation: true,
        clarity: clarity,
        tier: tier,
        padding: padding,
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
    if (!isolateGlassGroup) return surface;
    return GfGlassGroup(
      isolated: true,
      clarity: clarity,
      tier: tier,
      child: surface,
    );
  }
}

/// Menu actions have a 44-pixel minimum target and grow with their labels.
enum GfMenuItemVariant {
  /// Standard text/icon action.
  normal,

  /// Emphasized brand primary action.
  primary,

  /// Caution / warning action.
  warning,

  /// Destructive crimson action.
  danger,
}

class GfMenuItem extends StatelessWidget {
  const GfMenuItem({
    super.key,
    required this.label,
    this.symbol,
    this.leading,
    this.iconSize = GfIconSize.md,
    this.onTap,
    this.variant = GfMenuItemVariant.normal,
    this.selected = false,
    this.enableHaptics = true,
  });

  final String label;
  final String? symbol;
  final Widget? leading;
  final double iconSize;
  final VoidCallback? onTap;
  final GfMenuItemVariant variant;
  final bool selected;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final double itemRadius = GfRadius.concentric(24, 6);

    final Color variantColor = switch (variant) {
      GfMenuItemVariant.normal =>
        selected ? colors.primary : colors.textPrimary,
      GfMenuItemVariant.primary => colors.primary,
      GfMenuItemVariant.warning => colors.warning,
      GfMenuItemVariant.danger => colors.error,
    };

    final Color color = onTap == null ? colors.textDisabled : variantColor;

    final Widget? leadingIcon =
        leading ??
        (symbol == null
            ? null
            : GfSymbol(
                symbol!,
                size: iconSize,
                color:
                    variant == GfMenuItemVariant.normal &&
                        !selected &&
                        onTap != null
                    ? colors.textSecondary
                    : color,
              ));

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                if (enableHaptics) {
                  HapticFeedback.selectionClick();
                }
                onTap!();
              },
        borderRadius: BorderRadius.circular(itemRadius),
        hoverColor: switch (variant) {
          GfMenuItemVariant.normal => colors.pressed,
          GfMenuItemVariant.primary => colors.info.withValues(alpha: 0.10),
          GfMenuItemVariant.warning => colors.warning.withValues(alpha: 0.10),
          GfMenuItemVariant.danger => colors.error.withValues(alpha: 0.10),
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: GfControl.touch),
          padding: const EdgeInsets.symmetric(
            horizontal: GfSpace.md,
            vertical: 10,
          ),
          decoration: selected
              ? BoxDecoration(
                  color: colors.primarySoft.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(itemRadius),
                )
              : null,
          alignment: Alignment.centerLeft,
          child: Row(
            children: <Widget>[
              if (leadingIcon != null) ...<Widget>[
                leadingIcon,
                const SizedBox(width: GfSpace.md),
              ],
              Expanded(
                child: GfText(
                  label,
                  style: GfTheme.typographyOf(context).body.copyWith(
                    color: color,
                    fontWeight:
                        selected || variant == GfMenuItemVariant.primary
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
              ),
              if (selected) ...<Widget>[
                const SizedBox(width: GfSpace.sm),
                GfSymbol('check', size: GfIconSize.md, color: colors.primary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
