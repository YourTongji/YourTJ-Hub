import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../layout/foldable_layout_metrics.dart';
import '../../theme/gf_theme.dart';
import '../gf_motion.dart';
import 'gf_glass_group.dart';
import 'gf_glass_surface.dart';
import 'gf_overlay_positioning.dart';

/// Shows a unified Liquid Glass alert/confirmation dialog with concentric
/// superellipse geometry (`28dp`), a `frosted` readability bias, hinge-safe
/// positioning on Duo/foldables, and high-contrast Tier C fallback.
///
/// Retains `barrierDismissible = false` by default for explicit confirmation
/// semantics and keeps a [Dialog] host for Flutter focus/IME integration.
Future<T?> showGfAlertDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = false,
  GfOverlayPlacement placement = GfOverlayPlacement.auto,
  Offset? anchorOrigin,
  GfGlassClarity? clarity,
  GfOpticalTier? tier,
}) {
  final GfColors callerColors = GfTheme.colorsOf(context);
  return showDialog<T>(
    context: context,
    animationStyle: GfMotion.dialogStyle(context),
    useRootNavigator: true,
    barrierColor: GfOverlayAnchorGeometry.barrierScrim(callerColors),
    builder: (BuildContext dialogContext) {
      // Apply MADR 0136 frosted clarity bias unless caller explicitly passed a
      // clarity override or ambient clarity is `off`.
      final GfGlassClarity ambientClarity = GfGlassSurface.resolveClarity(
        dialogContext,
        clarity: clarity,
      );
      final GfGlassClarity effectiveClarity =
          clarity ??
          (ambientClarity == GfGlassClarity.off
              ? GfGlassClarity.off
              : GfGlassClarity.frosted);

      return Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        // Follow the IME's own frame-by-frame geometry. A second padding
        // animation can move the caret out of view after Flutter reveals it.
        insetAnimationDuration: Duration.zero,
        insetPadding: GfAlertDialog.dialogInsets(
          dialogContext,
          placement: placement,
          anchorOrigin: anchorOrigin,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: GfGlassGroup(
            isolated: true,
            clarity: effectiveClarity,
            tier: tier,
            child: GfGlassSurface.regular(
              shape: GfGlassShape.superellipse,
              borderRadius: const BorderRadius.all(
                Radius.circular(GfRadius.xl),
              ),
              useSheetBlur: true,
              elevation: true,
              clarity: effectiveClarity,
              tier: tier,
              child: Material(
                type: MaterialType.transparency,
                child: Builder(builder: builder),
              ),
            ),
          ),
        ),
      );
    },
    barrierDismissible: barrierDismissible,
  );
}

/// Two related controls below a notice. A single Flex preserves focus and
/// field state when a short keyboard viewport requires a horizontal layout.
class GfAlertFieldPair extends StatelessWidget {
  const GfAlertFieldPair({
    super.key,
    required this.first,
    required this.second,
    required this.horizontal,
    this.spacing = GfSpace.lg,
  });
  final Widget first;
  final Widget second;
  final bool horizontal;
  final double spacing;

  @override
  Widget build(BuildContext context) => Flex(
    direction: horizontal ? Axis.horizontal : Axis.vertical,
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: horizontal
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.stretch,
    children: [
      Flexible(child: first),
      SizedBox.square(dimension: horizontal ? GfSpace.sm : spacing),
      Flexible(child: second),
    ],
  );
}

/// Alert content inside one Liquid Glass dialog surface. Content scrolls
/// independently of the action row; long or enlarged actions stack instead of
/// being squeezed.
class GfAlertDialog extends StatelessWidget {
  const GfAlertDialog({
    super.key,
    this.title,
    this.content,
    this.actions = const <Widget>[],
  });

  final Widget? title;
  final Widget? content;
  final List<Widget> actions;

  static const double _shortHeight = 360;

  /// Reserve the extra line height of two labels and their two inputs before
  /// spending space on section gaps. A larger font alone doesn't put actions
  /// beside the form: that layout still needs a short, wide viewport.
  static bool usesCompactSpacing(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final extra = math.max(
      0.0,
      MediaQuery.textScalerOf(context).scale(16) - 16,
    );
    return constraints.maxHeight < _shortHeight + 4 * extra;
  }

  /// A host can reserve space above the navigator (e.g. the dev notice).
  /// Window height alone overestimates the space left above a keyboard.
  static EdgeInsets windowInsets(MediaQueryData media) => EdgeInsets.symmetric(
    horizontal: GfSpace.lg,
    vertical: media.viewInsets.vertical > 0 || media.size.height < 320
        ? GfSpace.sm
        : GfSpace.xxl,
  );

  /// Shared by glass and solid dialog hosts. Dialog adds the keyboard
  /// itself, so its insetPadding only supplies the remaining clearance.
  static EdgeInsets dialogInsets(
    BuildContext context, {
    GfOverlayPlacement placement = GfOverlayPlacement.auto,
    Offset? anchorOrigin,
  }) {
    final media = MediaQuery.of(context);
    final metrics = FoldableLayoutMetrics.of(context);
    final keyboard = media.viewInsets;
    final margins = windowInsets(media);
    // DialogRoute can already consume the side status strip. Choose the
    // wider pane in window coordinates, paying that inset just once.
    final native = metrics.nativeWindow;
    final sideInsets = metrics.hasVerticalHinge && native?.size == media.size
        ? native!.safeArea
        : media.viewPadding;
    final safe = media.viewPadding.copyWith(
      left: math.max(media.viewPadding.left, sideInsets.left),
      right: math.max(media.viewPadding.right, sideInsets.right),
    );
    final rect = GfOverlayAnchorGeometry.solveModalSafeRect(
      viewportSize: media.size,
      safeArea: safe,
      viewInsets: keyboard,
      hingeRect: metrics.hingeRect,
      placement: placement,
      preferredOrigin: anchorOrigin,
      margin: math.min(margins.left, margins.top),
    );
    final used = safe - media.viewPadding;
    return EdgeInsets.fromLTRB(
      math.max(margins.left, rect.left - keyboard.left - used.left),
      math.max(margins.top, rect.top - keyboard.top),
      math.max(
        margins.right,
        media.size.width - rect.right - keyboard.right - used.right,
      ),
      math.max(
        margins.bottom,
        media.size.height - rect.bottom - keyboard.bottom,
      ),
    );
  }

  /// Whether an alert with actions places them next to the form. Forms
  /// that need to reflow use the same constraints as the alert itself.
  static bool usesSideActions(BoxConstraints constraints) =>
      constraints.maxHeight < _shortHeight && constraints.maxWidth >= 464;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _buildDialog);

  Widget _buildDialog(BuildContext context, BoxConstraints constraints) {
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    final compact = usesCompactSpacing(context, constraints);
    // A shallow landscape form needs room even before the keyboard opens.
    // Keep the editor and both scroll positions as the actions move.
    final beside = actions.isNotEmpty && usesSideActions(constraints);
    final padding = compact
        ? EdgeInsets.symmetric(
            horizontal: beside ? GfSpace.xxl : GfSpace.lg,
            vertical: GfSpace.sm,
          )
        : const EdgeInsets.fromLTRB(
            GfSpace.xxl,
            GfSpace.xxl,
            GfSpace.xxl,
            GfSpace.xl,
          );
    final gap = compact ? GfSpace.sm : GfSpace.xxl;
    final available = math.max(
      0.0,
      constraints.maxHeight - padding.vertical - gap,
    );
    // Keep room for a focused field. Tall action stacks scroll independently
    // instead of pushing the content and cancel button out of reach.
    final reserve = title == null && content == null
        ? 0.0
        : math.min(64.0, available / 2);
    // In the usual landscape keyboard height the title fits above the
    // actions. This leaves the full other column for the form and its hints.
    // At smaller heights the actions take priority over the title.
    final titleBeside =
        beside &&
        title != null &&
        content != null &&
        actions.length <= 2 &&
        constraints.maxHeight - padding.vertical >= 136;
    final heading = title == null
        ? null
        : Semantics(
            namesRoute: true,
            child: DefaultTextStyle.merge(
              style: typography.title2.copyWith(color: colors.textPrimary),
              textAlign: titleBeside ? TextAlign.center : null,
              child: title!,
            ),
          );
    final fields = InputDecorationTheme.of(context);
    return Padding(
      padding: padding,
      child: Flex(
        direction: beside ? Axis.horizontal : Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: beside
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (heading != null && !titleBeside) ...[
                    heading,
                    if (content != null) const SizedBox(height: GfSpace.sm),
                  ],
                  if (content != null)
                    InputDecorationTheme(
                      data: compact
                          ? fields.copyWith(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: GfSpace.lg,
                                vertical: GfSpace.sm,
                              ),
                            )
                          : fields,
                      child: DefaultTextStyle.merge(
                        style: typography.small.copyWith(
                          color: colors.textSecondary,
                        ),
                        child: content!,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (actions.isNotEmpty) ...[
            SizedBox.square(dimension: gap),
            ConstrainedBox(
              constraints: beside
                  ? BoxConstraints.tightFor(
                      // Leave a little more width for the heading when it
                      // shares this column with the buttons.
                      width: constraints.maxWidth * (titleBeside ? .28 : .26),
                    )
                  : BoxConstraints(maxHeight: available - reserve),
              child: SingleChildScrollView(
                primary: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (titleBeside && heading != null) ...[
                      heading,
                      const SizedBox(height: GfSpace.sm),
                    ],
                    _actions(stack: beside),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _actions({required bool stack}) {
    // One or two actions share the width in a bottom row. A side column
    // or a longer action list puts the confirming action first.
    if (!stack && actions.length <= 2) {
      return Row(
        children: [
          for (int i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: GfSpace.md),
            Expanded(child: actions[i]),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = actions.length - 1; i >= 0; i--) ...[
          if (i < actions.length - 1) const SizedBox(height: GfSpace.sm),
          actions[i],
        ],
      ],
    );
  }
}

/// Concentric capsule dialog action with explicit destructive/primary/tonal
/// roles and high-contrast outline fallback.
class GfDialogAction extends StatelessWidget {
  const GfDialogAction({
    super.key,
    required this.onPressed,
    required this.child,
    this.destructive = false,
    this.filled = false,
    this.enableHaptics = true,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool destructive;
  final bool filled;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final bool highContrast = MediaQuery.highContrastOf(context);
    final (Color background, Color foreground) = switch ((
      filled,
      destructive,
    )) {
      (true, true) => (colors.error, colors.errorContent),
      (true, false) => (colors.primary, colors.primaryContent),
      (false, true) => (colors.surfaceTonal, colors.error),
      (false, false) => (colors.surfaceTonal, colors.textPrimary),
    };
    return FilledButton(
      onPressed: onPressed == null
          ? null
          : () {
              if (enableHaptics) {
                HapticFeedback.selectionClick();
              }
              onPressed!();
            },
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: colors.fill,
        disabledForegroundColor: colors.textDisabled,
        minimumSize: const Size(64, GfControl.large),
        padding: const EdgeInsets.symmetric(horizontal: GfSpace.lg),
        shape: StadiumBorder(
          side: (!filled && highContrast)
              ? BorderSide(color: colors.outline, width: 1.5)
              : BorderSide.none,
        ),
      ),
      child: child,
    );
  }
}
