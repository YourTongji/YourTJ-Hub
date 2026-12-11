import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_symbol.dart';
import 'gf_glass_group.dart';
import 'gf_glass_surface.dart';
import 'gf_menu_surface.dart';
import 'gf_overlay_positioning.dart';
import 'gf_popover_menu.dart';

/// Presentation style for [GfContextMenu].
enum GfContextMenuLayout {
  /// Compact 4–5 column icon + label action grid (WeChat 8.0.81 / iOS 26–27
  /// long-press message & post menu).
  grid,

  /// Vertical row list with optional hairline dividers.
  list,
}

/// Action descriptor for [GfContextMenu] and [showGfContextMenu].
@immutable
class GfContextMenuAction<T> {
  const GfContextMenuAction({
    required this.value,
    required this.label,
    required this.symbol,
    this.destructive = false,
    this.enabled = true,
    this.color,
  });

  final T value;
  final String label;
  final String symbol;
  final bool destructive;
  final bool enabled;
  final Color? color;
}

/// Floating high-radius (`26dp`) Liquid Glass context menu supporting both
/// WeChat-style 4–5 column action grids and vertical action lists.
///
/// Allocates an isolated [GfGlassGroup] (`isolated: true`) with one single
/// [GfGlassSurface.regular] container (zero nested `BackdropFilter`s).
class GfContextMenu<T> extends StatelessWidget {
  const GfContextMenu({
    super.key,
    required this.actions,
    required this.onSelected,
    this.layout = GfContextMenuLayout.grid,
    this.columns,
    this.maxWidth = 340,
    this.clarity,
    this.tier,
    this.enableHaptics = true,
  });

  final List<GfContextMenuAction<T>> actions;
  final ValueChanged<T> onSelected;
  final GfContextMenuLayout layout;

  /// Grid column count (`4` or `5`; defaults to `5` when `actions.length >= 5`,
  /// otherwise `math.min(4, actions.length)`).
  final int? columns;

  final double maxWidth;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    if (layout == GfContextMenuLayout.list) {
      return ConstrainedBox(
        constraints: BoxConstraints(minWidth: 196, maxWidth: maxWidth),
        child: GfMenuSurface(
          borderRadius: const BorderRadius.all(Radius.circular(26)),
          clarity: clarity,
          tier: tier,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final GfContextMenuAction<T> action in actions)
                  GfMenuItem(
                    label: action.label,
                    symbol: action.symbol,
                    variant: action.destructive
                        ? GfMenuItemVariant.danger
                        : GfMenuItemVariant.normal,
                    enableHaptics: enableHaptics,
                    onTap: action.enabled
                        ? () => onSelected(action.value)
                        : null,
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final int effectiveColumns = (columns ??
            (actions.length >= 5 ? 5 : math.max(1, math.min(4, actions.length))))
        .clamp(1, 5);
    const double outerRadius = 26.0;
    const double gridPadding = GfSpace.sm;
    final double tileRadius = GfRadius.concentric(outerRadius, gridPadding);
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);

    final List<List<GfContextMenuAction<T>>> rows = <List<GfContextMenuAction<T>>>[];
    for (int i = 0; i < actions.length; i += effectiveColumns) {
      rows.add(
        actions.sublist(i, math.min(i + effectiveColumns, actions.length)),
      );
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: GfGlassGroup(
        isolated: true,
        clarity: clarity,
        tier: tier,
        child: GfGlassSurface.regular(
          shape: GfGlassShape.superellipse,
          borderRadius: const BorderRadius.all(Radius.circular(outerRadius)),
          elevation: true,
          clarity: clarity,
          tier: tier,
          padding: const EdgeInsets.all(gridPadding),
          child: Material(
            type: MaterialType.transparency,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (int r = 0; r < rows.length; r++) ...<Widget>[
                    if (r > 0) const SizedBox(height: GfSpace.xs),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        for (int c = 0; c < effectiveColumns; c++)
                          Expanded(
                            child: c < rows[r].length
                                ? _ContextGridTile<T>(
                                    action: rows[r][c],
                                    tileRadius: tileRadius,
                                    colors: colors,
                                    typography: typography,
                                    enableHaptics: enableHaptics,
                                    onSelected: onSelected,
                                  )
                                : const SizedBox.shrink(),
                          ),
                      ],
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

class _ContextGridTile<T> extends StatelessWidget {
  const _ContextGridTile({
    required this.action,
    required this.tileRadius,
    required this.colors,
    required this.typography,
    required this.enableHaptics,
    required this.onSelected,
  });

  final GfContextMenuAction<T> action;
  final double tileRadius;
  final GfColors colors;
  final GfTypography typography;
  final bool enableHaptics;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final Color fg = !action.enabled
        ? colors.textDisabled
        : action.destructive
        ? colors.error
        : (action.color ?? colors.textPrimary);

    return Semantics(
      container: true,
      button: true,
      enabled: action.enabled,
      label: action.label,
      child: InkWell(
        onTap: action.enabled
            ? () {
                if (enableHaptics) {
                  HapticFeedback.selectionClick();
                }
                onSelected(action.value);
              }
            : null,
        borderRadius: BorderRadius.circular(tileRadius),
        child: ExcludeSemantics(
          child: Container(
            constraints: const BoxConstraints(
              minWidth: GfControl.touch,
              minHeight: 60,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: GfSpace.xs,
              vertical: GfSpace.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                GfSymbol(action.symbol, size: GfIconSize.md, color: fg),
                const SizedBox(height: GfSpace.xs),
                GfText(
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: typography.meta.copyWith(color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Presents an anchored Liquid Glass [GfContextMenu] with automatic 4-quadrant
/// flipping, hinge avoidance, soft non-blurring scrim, and fold-change auto
/// dismissal.
Future<T?> showGfContextMenu<T>(
  BuildContext context, {
  required List<GfContextMenuAction<T>> actions,
  BuildContext? anchorContext,
  Rect? anchorRect,
  GfContextMenuLayout layout = GfContextMenuLayout.grid,
  int? columns,
  double maxWidth = 340,
  GfGlassClarity? clarity,
  GfOpticalTier? tier,
  bool useRootNavigator = true,
}) {
  final NavigatorState navigator = Navigator.of(
    context,
    rootNavigator: useRootNavigator,
  );
  final RenderBox overlay =
      navigator.overlay!.context.findRenderObject()! as RenderBox;
  final Rect resolvedAnchor =
      anchorRect ??
      GfOverlayAnchorGeometry.resolveAnchorRect(
        anchorContext: anchorContext ?? context,
        overlay: overlay,
      );

  return showGfAnchoredGlassPopover<T>(
    context: context,
    anchorRect: resolvedAnchor,
    useRootNavigator: useRootNavigator,
    builder: (BuildContext routeContext) => GfContextMenu<T>(
      actions: actions,
      layout: layout,
      columns: columns,
      maxWidth: maxWidth,
      clarity: clarity,
      tier: tier,
      onSelected: (T value) => Navigator.of(routeContext).pop(value),
    ),
  );
}
