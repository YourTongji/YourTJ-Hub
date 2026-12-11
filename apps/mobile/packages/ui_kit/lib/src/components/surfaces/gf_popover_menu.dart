import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../layout/foldable_layout_metrics.dart';
import '../../theme/gf_theme.dart';
import '../gf_motion.dart';
import 'gf_glass_surface.dart';
import 'gf_menu_surface.dart';
import 'gf_overlay_positioning.dart';

/// Action descriptor for [GfPopoverMenu] and [showGfPopoverMenu].
@immutable
class GfPopoverMenuItem<T> {
  const GfPopoverMenuItem({
    required this.value,
    required this.label,
    this.symbol,
    this.leading,
    this.destructive = false,
    this.selected = false,
    this.enabled = true,
  });

  final T value;
  final String label;
  final String? symbol;
  final Widget? leading;
  final bool destructive;
  final bool selected;
  final bool enabled;
}

/// Floating Liquid Glass dropdown popover card (`24dp` superellipse corners,
/// `>= 44dp` touch rows, leading icons, active checkmark, destructive crimson
/// styling, OLED smoked lift + Fresnel rim).
class GfPopoverMenu<T> extends StatelessWidget {
  const GfPopoverMenu({
    super.key,
    required this.items,
    required this.onSelected,
    this.initialValue,
    this.minWidth = 188,
    this.maxWidth = 280,
    this.clarity,
    this.tier,
    this.showDividers = false,
    this.enableHaptics = true,
  });

  final List<GfPopoverMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final T? initialValue;
  final double minWidth;
  final double maxWidth;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final bool showDividers;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final double dividerHeight = gfPhysicalHairline(context);

    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: minWidth, maxWidth: maxWidth),
      child: GfMenuSurface(
        clarity: clarity,
        tier: tier,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < items.length; i++) ...<Widget>[
                if (showDividers && i > 0)
                  Divider(
                    height: dividerHeight,
                    thickness: dividerHeight,
                    indent: GfSpace.md,
                    endIndent: GfSpace.md,
                    color: colors.separator,
                  ),
                GfMenuItem(
                  label: items[i].label,
                  symbol: items[i].symbol,
                  leading: items[i].leading,
                  selected:
                      items[i].selected ||
                      (initialValue != null && items[i].value == initialValue),
                  variant: items[i].destructive
                      ? GfMenuItemVariant.danger
                      : GfMenuItemVariant.normal,
                  enableHaptics: enableHaptics,
                  onTap: items[i].enabled
                      ? () => onSelected(items[i].value)
                      : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Presents an anchored Liquid Glass [GfPopoverMenu] using the shared
/// 4-quadrant & hinge-avoidance solver ([GfOverlayAnchorGeometry.solvePopoverRect]).
///
/// - Blooms from the trigger's center (`0.86 -> 1.0` scale + fade; pure `150ms`
///   fade under Reduce Motion).
/// - Automatically dismisses if the viewport size or folding hinge geometry
///   changes while open.
Future<T?> showGfPopoverMenu<T>(
  BuildContext context, {
  required List<GfPopoverMenuItem<T>> items,
  BuildContext? anchorContext,
  Rect? anchorRect,
  T? initialValue,
  double minWidth = 188,
  double maxWidth = 280,
  bool showDividers = false,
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
    builder: (BuildContext routeContext) => GfPopoverMenu<T>(
      items: items,
      initialValue: initialValue,
      minWidth: minWidth,
      maxWidth: maxWidth,
      showDividers: showDividers,
      clarity: clarity,
      tier: tier,
      onSelected: (T value) => Navigator.of(routeContext).pop(value),
    ),
  );
}

/// Button trigger that opens an anchored Liquid Glass [GfPopoverMenu].
class GfPopoverMenuButton<T> extends StatelessWidget {
  const GfPopoverMenuButton({
    super.key,
    required this.itemBuilder,
    required this.child,
    this.onSelected,
    this.initialValue,
    this.tooltip,
    this.enabled = true,
    this.minWidth = 188,
    this.maxWidth = 280,
    this.clarity,
    this.tier,
    this.useRootNavigator = true,
  });

  final List<GfPopoverMenuItem<T>> Function(BuildContext context) itemBuilder;
  final Widget child;
  final ValueChanged<T>? onSelected;
  final T? initialValue;
  final String? tooltip;
  final bool enabled;
  final double minWidth;
  final double maxWidth;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final bool useRootNavigator;

  Future<void> _open(BuildContext context) async {
    if (!enabled) return;
    final List<GfPopoverMenuItem<T>> items = itemBuilder(context);
    if (items.isEmpty) return;
    final T? selected = await showGfPopoverMenu<T>(
      context,
      items: items,
      anchorContext: context,
      initialValue: initialValue,
      minWidth: minWidth,
      maxWidth: maxWidth,
      clarity: clarity,
      tier: tier,
      useRootNavigator: useRootNavigator,
    );
    if (selected != null) {
      onSelected?.call(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget trigger = Builder(
      builder: (BuildContext buttonContext) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? () => _open(buttonContext) : null,
        child: child,
      ),
    );
    if (tooltip != null) {
      trigger = Tooltip(message: tooltip!, child: trigger);
    }
    return trigger;
  }
}

/// Low-level route presenter shared by [showGfPopoverMenu], [showGfMenu], and
/// [showGfContextMenu].
///
/// Lays out [builder] in a single pass with [CustomSingleChildLayout] so
/// [GfOverlayAnchorGeometry.solvePopoverRect] receives the menu's exact
/// measured dimensions, computes the hinge-safe 4-quadrant rect, and animates
/// scale+fade directly out of the trigger's `transformOrigin`.
Future<T?> showGfAnchoredGlassPopover<T>({
  required BuildContext context,
  required Rect anchorRect,
  required WidgetBuilder builder,
  bool useRootNavigator = true,
  bool barrierDismissible = true,
  double anchorGap = 8.0,
  double margin = 12.0,
}) {
  final NavigatorState navigator = Navigator.of(
    context,
    rootNavigator: useRootNavigator,
  );
  final GfColors colors = GfTheme.colorsOf(context);
  final Color barrier = GfOverlayAnchorGeometry.barrierScrim(colors);
  final Duration duration = GfGlassSurface.usesFluidMotion(context)
      ? GfMotion.layout
      : const Duration(milliseconds: 150);

  return navigator.push<T>(
    RawDialogRoute<T>(
      barrierDismissible: barrierDismissible,
      barrierColor: barrier,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: duration,
      pageBuilder: (
        BuildContext routeContext,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
      ) {
        return _AnchoredPopoverHost(
          anchorRect: anchorRect,
          animation: animation,
          anchorGap: anchorGap,
          margin: margin,
          child: Builder(builder: builder),
        );
      },
      transitionBuilder: (_, _, _, Widget child) => child,
    ),
  );
}

class _AnchoredPopoverHost extends StatefulWidget {
  const _AnchoredPopoverHost({
    required this.anchorRect,
    required this.animation,
    required this.anchorGap,
    required this.margin,
    required this.child,
  });

  final Rect anchorRect;
  final Animation<double> animation;
  final double anchorGap;
  final double margin;
  final Widget child;

  @override
  State<_AnchoredPopoverHost> createState() => _AnchoredPopoverHostState();
}

class _AnchoredPopoverHostState extends State<_AnchoredPopoverHost> {
  Size? _initialViewport;
  Rect? _initialHinge;
  bool _dismissing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Size viewport = MediaQuery.sizeOf(context);
    final Rect? hinge = FoldableLayoutMetrics.of(context).hingeRect;
    if (_initialViewport == null) {
      _initialViewport = viewport;
      _initialHinge = hinge;
      return;
    }
    final bool sizeChanged =
        (viewport.width - _initialViewport!.width).abs() > 2.0 ||
        (viewport.height - _initialViewport!.height).abs() > 2.0;
    final bool hingeChanged = hinge != _initialHinge;
    if ((sizeChanged || hingeChanged) && !_dismissing) {
      _dismissing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).maybePop();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final FoldableLayoutMetrics metrics = FoldableLayoutMetrics.of(context);
    final bool fluid = GfGlassSurface.usesFluidMotion(context);

    // Estimate alignment toward anchor before final measurement; refined per
    // frame in layout delegate.
    final GfPopoverPlacement hint = GfOverlayAnchorGeometry.solvePopoverRect(
      viewportSize: media.size,
      anchorRect: widget.anchorRect,
      menuSize: const Size(220, 180),
      safeArea: media.viewPadding,
      viewInsets: media.viewInsets,
      hingeRect: metrics.hingeRect,
      occlusionRects: metrics.occlusionRects,
      radialHudTopRightInset: metrics.radialHudTopRightInset,
      margin: widget.margin,
      anchorGap: widget.anchorGap,
    );

    final CurvedAnimation curved = CurvedAnimation(
      parent: widget.animation,
      curve: fluid ? GfMotion.enterCurve : Curves.linear,
      reverseCurve: fluid ? GfMotion.exitCurve.flipped : Curves.linear,
    );

    final Widget animated = AnimatedBuilder(
      animation: curved,
      builder: (BuildContext ctx, Widget? child) {
        final double t = curved.value.clamp(0.0, 1.0);
        Widget content = Opacity(opacity: t, child: child);
        if (fluid) {
          final double scale = 0.86 + 0.14 * t;
          content = Transform.scale(
            scale: scale,
            alignment: hint.transformOrigin,
            child: content,
          );
        }
        return content;
      },
      child: widget.child,
    );

    return CustomSingleChildLayout(
      delegate: _AnchoredPopoverLayoutDelegate(
        anchorRect: widget.anchorRect,
        safeArea: media.viewPadding,
        viewInsets: media.viewInsets,
        hingeRect: metrics.hingeRect,
        occlusionRects: metrics.occlusionRects,
        radialHudTopRightInset: metrics.radialHudTopRightInset,
        margin: widget.margin,
        anchorGap: widget.anchorGap,
      ),
      child: animated,
    );
  }
}

class _AnchoredPopoverLayoutDelegate extends SingleChildLayoutDelegate {
  const _AnchoredPopoverLayoutDelegate({
    required this.anchorRect,
    required this.safeArea,
    required this.viewInsets,
    required this.hingeRect,
    required this.occlusionRects,
    required this.radialHudTopRightInset,
    required this.margin,
    required this.anchorGap,
  });

  final Rect anchorRect;
  final EdgeInsets safeArea;
  final EdgeInsets viewInsets;
  final Rect? hingeRect;
  final List<Rect> occlusionRects;
  final double radialHudTopRightInset;
  final double margin;
  final double anchorGap;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final Size viewport = constraints.biggest;
    final GfPopoverPlacement probe = GfOverlayAnchorGeometry.solvePopoverRect(
      viewportSize: viewport,
      anchorRect: anchorRect,
      menuSize: Size(viewport.width, viewport.height),
      safeArea: safeArea,
      viewInsets: viewInsets,
      hingeRect: hingeRect,
      occlusionRects: occlusionRects,
      radialHudTopRightInset: radialHudTopRightInset,
      margin: margin,
      anchorGap: anchorGap,
    );
    return BoxConstraints(
      maxWidth: math.max(1.0, probe.safePane.width),
      maxHeight: math.max(1.0, probe.safePane.height),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final GfPopoverPlacement placement =
        GfOverlayAnchorGeometry.solvePopoverRect(
          viewportSize: size,
          anchorRect: anchorRect,
          menuSize: childSize,
          safeArea: safeArea,
          viewInsets: viewInsets,
          hingeRect: hingeRect,
          occlusionRects: occlusionRects,
          radialHudTopRightInset: radialHudTopRightInset,
          margin: margin,
          anchorGap: anchorGap,
        );
    return placement.rect.topLeft;
  }

  @override
  bool shouldRelayout(_AnchoredPopoverLayoutDelegate oldDelegate) =>
      oldDelegate.anchorRect != anchorRect ||
      oldDelegate.safeArea != safeArea ||
      oldDelegate.viewInsets != viewInsets ||
      oldDelegate.hingeRect != hingeRect ||
      oldDelegate.radialHudTopRightInset != radialHudTopRightInset ||
      oldDelegate.margin != margin ||
      oldDelegate.anchorGap != anchorGap;
}
