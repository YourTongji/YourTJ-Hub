import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../layout/foldable_layout_metrics.dart';
import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_icon_button.dart';
import '../gf_motion.dart';
import 'gf_glass_group.dart';
import 'gf_glass_surface.dart';
import 'gf_overlay_positioning.dart';

/// Unified Liquid Glass bottom sheet surface.
///
/// Wraps content in an isolated [GfGlassGroup] (`isolated: true`) and a single
/// [GfGlassSurface.regular] (`useSheetBlur: true`) with concentric outer corners
/// (`28dp`), centered top grabber pill, OLED smoked lift + 1-physical-px
/// Fresnel rim, and transparent [Material] host so inputs/list tiles stay
/// translucent with zero glass-on-glass stacking.
class GfBottomSheet extends StatelessWidget {
  const GfBottomSheet({
    super.key,
    required this.child,
    this.showDragHandle = true,
    this.floating = false,
    this.height,
    this.clarity,
    this.tier,
  });

  final Widget child;
  final bool showDragHandle;

  /// When `true` (wide / Duo / tablet presentation), rounds all four corners
  /// concentrically (`28dp`); when `false` (compact bottom sheet), rounds top
  /// corners only and paints behind the home indicator.
  final bool floating;

  final double? height;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final BorderRadius radius = floating
        ? const BorderRadius.all(Radius.circular(GfRadius.xl))
        : const BorderRadius.vertical(top: Radius.circular(GfRadius.xl));

    Widget body = SizedBox(
      width: double.infinity,
      height: height,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showDragHandle)
            ExcludeSemantics(
              child: SizedBox(
                height: 28,
                child: Center(
                  child: Container(
                    width: 36,
                    height: 5,
                    decoration: BoxDecoration(
                      color: colors.fillStrong,
                      borderRadius: BorderRadius.circular(GfRadius.full),
                    ),
                  ),
                ),
              ),
            ),
          if (height != null)
            Expanded(child: child)
          else
            Flexible(child: child),
        ],
      ),
    );

    if (!floating) {
      body = SafeArea(top: false, child: body);
    }

    return GfGlassGroup(
      isolated: true,
      clarity: clarity,
      tier: tier,
      child: GfGlassSurface.regular(
        shape: GfGlassShape.superellipse,
        borderRadius: radius,
        useSheetBlur: true,
        elevation: true,
        clarity: clarity,
        tier: tier,
        child: Material(type: MaterialType.transparency, child: body),
      ),
    );
  }
}

/// Shows a unified Liquid Glass compact bottom sheet or hinge-safe floating
/// glass sheet card on wide/Duo/tablet viewports, returning the value passed to
/// `Navigator.pop`.
///
/// Short sheets fit their content; long sheets must provide a scrollable body.
/// [height] includes the optional handle and is constrained to the viewport.
/// This boundary owns safe areas, hinge avoidance, and (when [keyboardAware])
/// keyboard avoidance: the panel is clamped to the space above the keyboard so
/// forms stay visible even on the compact `466×678 pt` iPhone Duo cover screen.
Future<T?> showGfBottomSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  double? height,
  bool keyboardAware = false,
  GfOverlayPlacement placement = GfOverlayPlacement.auto,
  Offset? anchorOrigin,
  GfGlassClarity? clarity,
  GfOpticalTier? tier,
}) {
  final NavigatorState navigator = Navigator.of(context, rootNavigator: true);
  final MaterialLocalizations localizations = MaterialLocalizations.of(context);
  final GfColors colors = GfTheme.colorsOf(context);
  final Color barrierColor = GfOverlayAnchorGeometry.barrierScrim(colors);
  final Size rootSize = MediaQuery.sizeOf(navigator.context);
  final FoldableLayoutMetrics callerMetrics = FoldableLayoutMetrics.of(context);

  final bool useWideCard =
      rootSize.width >= 760 ||
      callerMetrics.windowClass == GfWindowClass.duoInnerLandscape ||
      callerMetrics.windowClass == GfWindowClass.largeTablet;

  if (useWideCard) {
    return navigator.push<T>(
      DialogRoute<T>(
        context: context,
        barrierDismissible: barrierDismissible,
        barrierColor: barrierColor,
        animationStyle: GfMotion.dialogStyle(context),
        builder: (BuildContext panelContext) {
          final MediaQueryData media = MediaQuery.of(panelContext);
          final FoldableLayoutMetrics metrics = FoldableLayoutMetrics.of(
            panelContext,
          );
          final EdgeInsets activeInsets = keyboardAware
              ? media.viewInsets
              : EdgeInsets.zero;

          // Give the editor the first 256dp above a landscape keyboard.
          // Reduce the outer gap continuously, keeping the hinge and safe area.
          final double margin = activeInsets.bottom == 0
              ? GfSpace.xxl
              : ((media.size.height - activeInsets.vertical - 256) / 2).clamp(
                  GfSpace.sm,
                  GfSpace.xxl,
                );
          final Rect safeRect = GfOverlayAnchorGeometry.solveModalSafeRect(
            viewportSize: media.size,
            safeArea: media.viewPadding,
            viewInsets: activeInsets,
            hingeRect: metrics.hingeRect,
            placement: placement,
            preferredOrigin: anchorOrigin,
            margin: margin,
          );

          final double padLeft = math.max(24.0, safeRect.left);
          final double padTop = math.max(margin, safeRect.top);
          final double padRight = math.max(
            24.0,
            media.size.width - safeRect.right,
          );
          final double padBottom = math.max(
            margin + activeInsets.bottom,
            media.size.height - safeRect.bottom,
          );

          final Alignment cardAlignment = switch (placement) {
            GfOverlayPlacement.leading => Alignment.centerLeft,
            GfOverlayPlacement.trailing => Alignment.centerRight,
            GfOverlayPlacement.auto || GfOverlayPlacement.center =>
              Alignment.center,
          };

          // viewInsets already tracks the keyboard animation frame by frame.
          // Tweening each new value would leave the actions behind the keys.
          return AnimatedPadding(
            duration: keyboardAware
                ? Duration.zero
                : GfMotion.duration(panelContext, GfMotion.content),
            curve: GfMotion.enterCurve,
            padding: EdgeInsets.fromLTRB(padLeft, padTop, padRight, padBottom),
            child: LayoutBuilder(
              builder: (BuildContext ctx, BoxConstraints constraints) {
                final double maxCardWidth = metrics.hingeRect != null
                    ? math.min(560.0, constraints.maxWidth)
                    : math.min(640.0, constraints.maxWidth);
                return Align(
                  alignment: cardAlignment,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: maxCardWidth,
                      maxHeight: constraints.maxHeight,
                    ),
                    child: GfBottomSheet(
                      floating: true,
                      showDragHandle: showDragHandle ?? false,
                      height: height == null
                          ? null
                          : math.min(height, constraints.maxHeight),
                      clarity: clarity,
                      tier: tier,
                      child: Builder(builder: builder),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  // The mobile shell paints its bottom navigation as a sibling overlay of
  // branch Navigators. Present sheets on the app Navigator so the sheet and
  // its scrim own the complete viewport, including the shell chrome.
  return navigator.push<T>(
    ModalBottomSheetRoute<T>(
      sheetAnimationStyle: GfMotion.sheetStyle(context),
      // Inherit the navigator's live theme instead of a snapshot of the caller.
      // Appearance controls can therefore repaint their still-open sheet.
      capturedThemes: null,
      isDismissible: barrierDismissible,
      enableDrag: enableDrag,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 640),
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      showDragHandle: false,
      modalBarrierColor: barrierColor,
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint: localizations.scrimOnTapHint(
        localizations.bottomSheetLabel,
      ),
      builder: (BuildContext sheetContext) {
        final double insets = keyboardAware
            ? MediaQuery.viewInsetsOf(sheetContext).bottom
            : 0;
        final double availableHeight = math.max(
          0.0,
          MediaQuery.sizeOf(sheetContext).height - insets,
        );
        final double? panelHeight = height == null
            ? null
            : math.min(height, availableHeight);
        return Padding(
          padding: EdgeInsets.only(bottom: insets),
          child: GfBottomSheet(
            floating: false,
            showDragHandle: showDragHandle ?? enableDrag,
            height: panelHeight,
            clarity: clarity,
            tier: tier,
            child: Builder(builder: builder),
          ),
        );
      },
    ),
  );
}

/// Title row for bottom sheets: a 20px title with optional description on
/// the leading side and a tonal close action, matching dialog titles.
class GfSheetHeader extends StatelessWidget {
  const GfSheetHeader({
    super.key,
    required this.title,
    this.description,
    this.onClose,
    this.closeLabel,
    this.trailing,
  });

  final String title;
  final String? description;

  /// Shows a tonal close button when set.
  final VoidCallback? onClose;
  final String? closeLabel;

  /// Replaces the close button (e.g. a Done text action).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final Widget? action =
        trailing ??
        (onClose == null
            ? null
            : GfIconButton(
                symbol: 'x',
                tooltip:
                    closeLabel ??
                    MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: onClose,
                iconSize: 18,
                variant: GfIconButtonVariant.tonal,
              ));
    return Padding(
      padding: EdgeInsets.fromLTRB(
        GfSpace.xl,
        0,
        action == null ? GfSpace.xl : GfSpace.md,
        GfSpace.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: GfText(title, style: typography.title2),
                  ),
                  if (description != null) ...[
                    const SizedBox(height: GfSpace.xxs),
                    GfText(
                      description!,
                      style: typography.subhead.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (action != null) ...[const SizedBox(width: GfSpace.sm), action],
        ],
      ),
    );
  }
}
