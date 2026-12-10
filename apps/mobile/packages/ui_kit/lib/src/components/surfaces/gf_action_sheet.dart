import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../layout/foldable_layout_metrics.dart';
import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_motion.dart';
import '../gf_symbol.dart';
import 'gf_glass_group.dart';
import 'gf_glass_surface.dart';
import 'gf_overlay_positioning.dart';

/// Action descriptor for [GfActionSheet] / [showGfGlassActionSheet].
@immutable
class GfActionSheetAction<T> {
  const GfActionSheetAction({
    required this.value,
    required this.label,
    this.symbol,
    this.leading,
    this.destructive = false,
    this.enabled = true,
    this.selected = false,
  });

  final T value;
  final String label;
  final String? symbol;
  final Widget? leading;
  final bool destructive;
  final bool enabled;
  final bool selected;
}

/// Translucent Liquid Glass action sheet with vibrant backdrop bleed,
/// 1-physical-pixel [gfPhysicalHairline] dividers, destructive crimson styling,
/// and an optional detached Liquid Glass cancel pill.
///
/// Shares one isolated [GfGlassGroup] across the primary action group card and
/// the detached cancel pill so Impeller captures the backdrop once per frame
/// with zero glass-on-glass nesting.
class GfActionSheet<T> extends StatelessWidget {
  const GfActionSheet({
    super.key,
    required this.actions,
    required this.onSelected,
    this.title,
    this.message,
    this.cancelLabel,
    this.onCancel,
    this.clarity,
    this.tier,
    this.enableHaptics = true,
  });

  final List<GfActionSheetAction<T>> actions;
  final ValueChanged<T> onSelected;
  final Widget? title;
  final Widget? message;
  final String? cancelLabel;
  final VoidCallback? onCancel;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final double dividerHeight = gfPhysicalHairline(context);
    final double innerRadius = GfRadius.concentric(GfRadius.xl, GfSpace.sm);

    final Widget divider = Divider(
      height: dividerHeight,
      thickness: dividerHeight,
      color: colors.separator,
    );

    final List<Widget> cardRows = <Widget>[];
    if (title != null || message != null) {
      cardRows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(
            GfSpace.xl,
            GfSpace.lg,
            GfSpace.xl,
            GfSpace.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (title != null)
                DefaultTextStyle.merge(
                  textAlign: TextAlign.center,
                  style: typography.title3.copyWith(color: colors.textPrimary),
                  child: title!,
                ),
              if (message != null) ...<Widget>[
                if (title != null) const SizedBox(height: GfSpace.xs),
                DefaultTextStyle.merge(
                  textAlign: TextAlign.center,
                  style: typography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                  child: message!,
                ),
              ],
            ],
          ),
        ),
      );
      if (actions.isNotEmpty) cardRows.add(divider);
    }

    for (int i = 0; i < actions.length; i++) {
      final GfActionSheetAction<T> action = actions[i];
      if (i > 0) cardRows.add(divider);
      final Color fg = !action.enabled
          ? colors.textDisabled
          : action.destructive
          ? colors.error
          : action.selected
          ? colors.primary
          : colors.textPrimary;

      final Widget? leading =
          action.leading ??
          (action.symbol == null
              ? null
              : GfSymbol(
                  action.symbol!,
                  size: GfIconSize.md,
                  color: !action.enabled
                      ? colors.textDisabled
                      : action.destructive
                      ? colors.error
                      : action.selected
                      ? colors.primary
                      : colors.textSecondary,
                ));

      cardRows.add(
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: action.enabled
                ? () {
                    if (enableHaptics) {
                      HapticFeedback.selectionClick();
                    }
                    onSelected(action.value);
                  }
                : null,
            borderRadius: BorderRadius.circular(innerRadius),
            child: Container(
              constraints: const BoxConstraints(minHeight: GfControl.row),
              padding: const EdgeInsets.symmetric(
                horizontal: GfSpace.xl,
                vertical: GfSpace.md,
              ),
              color: action.selected
                  ? colors.primarySoft.withValues(alpha: 0.65)
                  : null,
              child: Row(
                children: <Widget>[
                  if (leading != null) ...<Widget>[
                    leading,
                    const SizedBox(width: GfSpace.md),
                  ],
                  Expanded(
                    child: GfText(
                      action.label,
                      style: typography.body.copyWith(
                        color: fg,
                        fontWeight: action.selected || action.destructive
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (action.selected) ...<Widget>[
                    const SizedBox(width: GfSpace.sm),
                    GfSymbol(
                      'check',
                      size: GfIconSize.md,
                      color: colors.primary,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return GfGlassGroup(
      isolated: true,
      clarity: clarity,
      tier: tier,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Flexible(
            child: GfGlassSurface.regular(
              shape: GfGlassShape.superellipse,
              borderRadius: const BorderRadius.all(Radius.circular(GfRadius.xl)),
              useSheetBlur: true,
              elevation: true,
              clarity: clarity,
              tier: tier,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: cardRows,
                ),
              ),
            ),
          ),
          if (cancelLabel != null) ...<Widget>[
            const SizedBox(height: GfSpace.sm),
            GfGlassSurface.regular(
              shape: GfGlassShape.capsule,
              useSheetBlur: true,
              elevation: true,
              clarity: clarity,
              tier: tier,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: () {
                    if (enableHaptics) {
                      HapticFeedback.selectionClick();
                    }
                    if (onCancel != null) {
                      onCancel!();
                    } else {
                      Navigator.maybePop(context);
                    }
                  },
                  customBorder: const StadiumBorder(),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: GfControl.row,
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(
                      horizontal: GfSpace.xl,
                      vertical: GfSpace.md,
                    ),
                    child: GfText(
                      cancelLabel!,
                      style: typography.bodyStrong.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Presents a standalone Liquid Glass [GfActionSheet] with detached cancel pill
/// and automatic hinge-safe positioning on Duo / tablet viewports.
Future<T?> showGfGlassActionSheet<T>(
  BuildContext context, {
  required List<GfActionSheetAction<T>> actions,
  Widget? title,
  Widget? message,
  String? cancelLabel,
  bool barrierDismissible = true,
  GfOverlayPlacement placement = GfOverlayPlacement.auto,
  Offset? anchorOrigin,
  GfGlassClarity? clarity,
  GfOpticalTier? tier,
}) {
  final NavigatorState navigator = Navigator.of(context, rootNavigator: true);
  final GfColors colors = GfTheme.colorsOf(context);
  final Color barrier = GfOverlayAnchorGeometry.barrierScrim(colors);

  return navigator.push<T>(
    RawDialogRoute<T>(
      barrierDismissible: barrierDismissible,
      barrierColor: barrier,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: GfMotion.duration(context, GfMotion.overlay),
      pageBuilder: (BuildContext routeContext, _, _) {
        final MediaQueryData media = MediaQuery.of(routeContext);
        final FoldableLayoutMetrics metrics = FoldableLayoutMetrics.of(
          routeContext,
        );
        final bool wide =
            media.size.width >= 760 ||
            metrics.windowClass == GfWindowClass.duoInnerLandscape ||
            metrics.windowClass == GfWindowClass.largeTablet;
        final Rect safeRect = GfOverlayAnchorGeometry.solveModalSafeRect(
          viewportSize: media.size,
          safeArea: media.viewPadding,
          viewInsets: media.viewInsets,
          hingeRect: metrics.hingeRect,
          placement: placement,
          preferredOrigin: anchorOrigin,
          margin: wide ? 24 : 12,
        );

        return Padding(
          padding: EdgeInsets.fromLTRB(
            safeRect.left,
            safeRect.top,
            math.max(0.0, media.size.width - safeRect.right),
            math.max(0.0, media.size.height - safeRect.bottom),
          ),
          child: Align(
            alignment: wide ? Alignment.center : Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.min(440.0, safeRect.width),
                maxHeight: safeRect.height,
              ),
              child: GfActionSheet<T>(
                actions: actions,
                title: title,
                message: message,
                cancelLabel: cancelLabel,
                clarity: clarity,
                tier: tier,
                onSelected: (T value) => Navigator.of(routeContext).pop(value),
                onCancel: () => Navigator.of(routeContext).pop(),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (
        BuildContext transitionContext,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        Widget child,
      ) {
        if (!GfGlassSurface.usesFluidMotion(transitionContext)) {
          return FadeTransition(opacity: animation, child: child);
        }
        final CurvedAnimation curved = CurvedAnimation(
          parent: animation,
          curve: GfMotion.enterCurve,
          reverseCurve: GfMotion.exitCurve.flipped,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}
