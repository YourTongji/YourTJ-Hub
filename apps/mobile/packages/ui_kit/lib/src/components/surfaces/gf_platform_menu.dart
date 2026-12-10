import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/gf_theme.dart';
import '../gf_symbol.dart';
import 'gf_bottom_sheet.dart';
import 'gf_menu_surface.dart';
import 'gf_overlay_positioning.dart';
import 'gf_popover_menu.dart';

/// A [PopupMenuItem] with an optional leading widget and destructive marker.
class GfPopupMenuItem<T> extends PopupMenuItem<T> {
  const GfPopupMenuItem({
    super.key,
    super.value,
    super.enabled,
    required super.child,
    this.destructive = false,
    this.leading,
  });

  final bool destructive;

  /// Optional icon before [child]. Keep [child] as the label when using this
  /// slot; existing custom rows without [leading] are rendered unchanged.
  final Widget? leading;

  Widget? _content() => leading == null
      ? child
      : Row(
          children: [
            leading!,
            const SizedBox(width: GfSpace.md),
            Expanded(child: child ?? const SizedBox()),
          ],
        );

  @override
  PopupMenuItemState<T, GfPopupMenuItem<T>> createState() =>
      _GfPopupMenuItemState<T>();
}

class _GfPopupMenuItemState<T>
    extends PopupMenuItemState<T, GfPopupMenuItem<T>> {
  @override
  Widget? buildChild() => widget._content();
}

/// Presents an anchored Liquid Glass popover menu rendering [items] inside an
/// isolated [GfMenuSurface] with 4-quadrant & hinge-safe positioning.
Future<T?> showGfMenu<T>({
  required BuildContext context,
  required List<PopupMenuEntry<T>> items,
  BuildContext? anchorContext,
  RelativeRect? position,
  T? initialValue,
  bool useRootNavigator = true,
  GfGlassClarity? clarity,
  GfOpticalTier? tier,
}) {
  final NavigatorState navigator = Navigator.of(
    context,
    rootNavigator: useRootNavigator,
  );
  final RenderBox overlay =
      navigator.overlay!.context.findRenderObject()! as RenderBox;
  final Rect anchorRect = position != null
      ? position.toRect(Offset.zero & overlay.size)
      : GfOverlayAnchorGeometry.resolveAnchorRect(
          anchorContext: anchorContext ?? context,
          overlay: overlay,
        );

  return showGfAnchoredGlassPopover<T>(
    context: context,
    anchorRect: anchorRect,
    useRootNavigator: useRootNavigator,
    builder: (BuildContext routeContext) {
      final GfColors colors = GfTheme.colorsOf(routeContext);
      return ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 168, maxWidth: 300),
        child: GfMenuSurface(
          clarity: clarity,
          tier: tier,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final PopupMenuEntry<T> entry in items)
                  if (entry is PopupMenuItem<T>)
                    _GlassPopupEntryTile<T>(
                      entry: entry,
                      selected:
                          initialValue != null && entry.value == initialValue,
                      colors: colors,
                    )
                  else
                    entry,
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Wraps a [PopupMenuItem] inside [GfMenuSurface] while keeping the original
/// [PopupMenuItem] widget mounted (preserving widget-tree identity and
/// destructive/selected Liquid Glass styling).
class _GlassPopupEntryTile<T> extends StatelessWidget {
  const _GlassPopupEntryTile({
    required this.entry,
    required this.selected,
    required this.colors,
  });

  final PopupMenuItem<T> entry;
  final bool selected;
  final GfColors colors;

  @override
  Widget build(BuildContext context) {
    final bool destructive =
        entry is GfPopupMenuItem<T> && (entry as GfPopupMenuItem<T>).destructive;
    final double itemRadius = GfRadius.concentric(24, 6);

    Widget item = entry;
    if (destructive) {
      item = DefaultTextStyle.merge(
        style: TextStyle(color: colors.error),
        child: IconTheme.merge(
          data: IconThemeData(color: colors.error),
          child: item,
        ),
      );
    }
    if (selected) {
      item = DecoratedBox(
        decoration: BoxDecoration(
          color: colors.primarySoft.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(itemRadius),
        ),
        child: item,
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(itemRadius), child: item);
  }
}

class GfPopupMenuButton<T> extends StatelessWidget {
  const GfPopupMenuButton({
    super.key,
    required this.itemBuilder,
    this.onSelected,
    this.icon,
    this.child,
    this.tooltip,
    this.enabled = true,
    this.useRootNavigator = false,
    this.color,
    this.style,
  });
  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T>? onSelected;
  final Widget? icon;
  final Widget? child;
  final String? tooltip;
  final bool enabled;
  final bool useRootNavigator;
  final Color? color;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
    itemBuilder: itemBuilder,
    onSelected: onSelected,
    icon: icon,
    tooltip: tooltip,
    enabled: enabled,
    useRootNavigator: useRootNavigator,
    color: color,
    style: style,
    child: child,
  );
}

/// Short actions in a Liquid Glass bottom sheet (or hinge-safe floating glass
/// sheet card on wide/Duo viewports) with crisp [gfPhysicalHairline] dividers,
/// destructive crimson styling, and optional detached cancel pill.
Future<T?> showGfActionSheet<T>(
  BuildContext context, {
  required List<PopupMenuEntry<T>> items,
  Widget? title,
  Widget? message,
  String? cancelLabel,
  T? initialValue,
  Widget Function(BuildContext, Widget)? surfaceBuilder,
  GfGlassClarity? clarity,
  GfOpticalTier? tier,
}) {
  return showGfBottomSheet<T>(
    context,
    keyboardAware: true,
    clarity: clarity,
    tier: tier,
    builder: (BuildContext sheetContext) {
      final GfColors colors = GfTheme.colorsOf(sheetContext);
      final double hairline = gfPhysicalHairline(sheetContext);
      final double tileRadius = GfRadius.concentric(GfRadius.xl, GfSpace.sm);
      final List<PopupMenuItem<T>> actionItems = items
          .whereType<PopupMenuItem<T>>()
          .toList();

      final Widget content = ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          GfSpace.sm,
          0,
          GfSpace.sm,
          GfSpace.sm,
        ),
        children: <Widget>[
          if (title != null || message != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                GfSpace.md,
                GfSpace.xs,
                GfSpace.md,
                GfSpace.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (title != null)
                    DefaultTextStyle.merge(
                      style: GfTheme.typographyOf(sheetContext).title3,
                      child: title,
                    ),
                  if (message != null) ...<Widget>[
                    if (title != null) const SizedBox(height: GfSpace.xxs),
                    DefaultTextStyle.merge(
                      style: GfTheme.typographyOf(sheetContext).caption
                          .copyWith(color: colors.textSecondary),
                      child: message,
                    ),
                  ],
                ],
              ),
            ),
          for (int i = 0; i < actionItems.length; i++) ...<Widget>[
            if (i > 0)
              Divider(
                height: hairline,
                thickness: hairline,
                indent: GfSpace.md,
                endIndent: GfSpace.md,
                color: colors.separator,
              ),
            _buildActionTile(
              context: sheetContext,
              item: actionItems[i],
              colors: colors,
              initialValue: initialValue,
              tileRadius: tileRadius,
            ),
          ],
          if (cancelLabel != null) ...<Widget>[
            const SizedBox(height: GfSpace.sm),
            Divider(height: hairline, thickness: hairline, color: colors.separator),
            const SizedBox(height: GfSpace.xs),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(GfRadius.full),
              ),
              minTileHeight: GfControl.row,
              title: Center(
                child: Text(
                  cancelLabel,
                  style: GfTheme.typographyOf(
                    sheetContext,
                  ).bodyStrong.copyWith(color: colors.textPrimary),
                ),
              ),
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.pop(sheetContext);
              },
            ),
          ],
        ],
      );
      return surfaceBuilder?.call(sheetContext, content) ?? content;
    },
  );
}

Widget _buildActionTile<T>({
  required BuildContext context,
  required PopupMenuItem<T> item,
  required GfColors colors,
  required T? initialValue,
  required double tileRadius,
}) {
  final bool destructive =
      item is GfPopupMenuItem<T> && item.destructive;
  final bool selected = initialValue != null && item.value == initialValue;
  return ListTile(
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(tileRadius),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: GfSpace.md),
    minTileHeight: GfControl.row,
    title: DefaultTextStyle.merge(
      style: destructive ? TextStyle(color: colors.error) : const TextStyle(),
      child:
          (item is GfPopupMenuItem<T> ? item._content() : item.child) ??
          const SizedBox(),
    ),
    enabled: item.enabled,
    selected: selected,
    selectedColor: colors.primary,
    selectedTileColor: colors.primarySoft,
    trailing: selected
        ? GfSymbol('check', size: GfIconSize.md, color: colors.primary)
        : null,
    onTap: () {
      HapticFeedback.selectionClick();
      Navigator.pop(context, item.value);
    },
  );
}
