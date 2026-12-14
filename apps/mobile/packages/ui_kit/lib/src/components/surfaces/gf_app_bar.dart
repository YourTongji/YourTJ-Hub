import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../layout/foldable_layout_metrics.dart';
import '../../layout/gf_adaptive_split_view.dart';
import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_glass_icon_button.dart';
import '../gf_symbol.dart';
import 'gf_scroll_edge_blur.dart';

/// Visual chrome treatment for [GfAppBar].
enum GfAppBarStyle {
  /// Full-bleed transparent header with soft progressive [GfScrollEdgeBlur]
  /// and detached circular [GfGlassIconButton] controls (PRD §7.2 default).
  floatingGlass,

  /// Crisp translucent/hard scroll-edge header with a structural hairline
  /// divider (e.g. PK timetable grid and dense tabular views).
  hardEdge,

  /// Legacy opaque canvas bar retained for explicit opt-out.
  solid,
}

/// Compact, centered navigation shared with the unified mobile design.
///
/// Supports progressive scroll-edge Liquid Glass ([GfAppBarStyle.floatingGlass]
/// and [GfAppBarStyle.hardEdge]), detached circular [GfGlassIconButton] back
/// orbs, and automatic top-right horizontal clearance for iPhone Duo's radial
/// status HUD ([FoldableLayoutMetrics.radialHudTopRightInset]) while remaining
/// 100% backward compatible with existing [AppBar]-shaped callers.
class GfAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GfAppBar({
    super.key,
    required this.title,
    this.leading,
    this.actions = const <Widget>[],
    this.automaticallyImplyLeading = true,
    this.centerTitle = true,
    this.bottom,
    this.showDivider = true,
    this.backgroundColor,
    this.leadingWidth,
    this.style = GfAppBarStyle.floatingGlass,
    this.scrollEdgeIntensity = 1.0,
    this.useGlassBackButton = true,
    this.respectRadialHudInset = true,
    this.clarity,
    this.tier,
  }) : assert(scrollEdgeIntensity >= 0.0 && scrollEdgeIntensity <= 1.0);

  static const Key scrollEdgeKey = ValueKey<String>('gf-app-bar-scroll-edge');
  static const Key backButtonKey = ValueKey<String>('gf-app-bar-back-orb');
  static const Key radialHudClearanceKey = ValueKey<String>(
    'gf-app-bar-radial-hud-clearance',
  );

  /// Hairline under the bar in [GfAppBarStyle.solid] mode; off for pages whose
  /// first block is a cover or grouped canvas.
  final bool showDivider;

  /// Explicit solid background color override. Passing a non-transparent color
  /// renders a solid header matching legacy callers.
  final Color? backgroundColor;

  /// Width reserved for [leading]; text actions such as Cancel need more
  /// than the default 56px.
  final double? leadingWidth;

  final Widget title;
  final Widget? leading;
  final List<Widget> actions;
  final bool automaticallyImplyLeading;
  final bool centerTitle;
  final PreferredSizeWidget? bottom;

  /// Chrome surface style (`floatingGlass`, `hardEdge`, or `solid`).
  final GfAppBarStyle style;

  /// Progressive scroll-edge opacity (`0.0` transparent at scroll top,
  /// `1.0` full scroll-edge blur once scrolled).
  final double scrollEdgeIntensity;

  /// Renders the implied back action as a circular [GfGlassIconButton.regular]
  /// orb when using a glass [style].
  final bool useGlassBackButton;

  /// Automatically shifts trailing [actions] left to clear Duo's top-right
  /// radial status HUD ([FoldableLayoutMetrics.radialHudTopRightInset]).
  final bool respectRadialHudInset;

  /// Optional clarity override forwarded to [GfScrollEdgeBlur] and glass orbs.
  final GfGlassClarity? clarity;

  /// Optional hardware tier override forwarded to [GfScrollEdgeBlur] and orbs.
  final GfOpticalTier? tier;

  @override
  Size get preferredSize =>
      Size.fromHeight(56 + (bottom?.preferredSize.height ?? 0));

  /// A window-wide title is centered over the leading pane during a fold.
  /// A toolbar already inside a pane keeps its own center.
  static double? foldedTitleWidth(
    BuildContext context, {
    required double leadingInset,
  }) {
    final window = FoldableLayoutScope.maybeOf(context);
    if (window == null ||
        !window.hasVerticalHinge ||
        GfAdaptiveSplitPaneScope.maybeOf(context)?.isSplit == true) {
      return null;
    }
    final media = MediaQuery.of(context);
    final division = window.verticalDivisionForWidth(
      media.size.width - media.padding.horizontal,
      minLeading: 2 * leadingInset + kMinInteractiveDimension,
      minTrailing: kMinInteractiveDimension,
    );
    if (division == null) return null;
    return division.left - 2 * leadingInset;
  }

  /// Horizontal room still required at the trailing end of a title row.
  /// Native frames are window-relative. A status strip already covered by the
  /// top safe area or a development notice does not intersect the toolbar.
  static double headerTrailingInset(BuildContext context) {
    final pane = GfAdaptiveSplitPaneScope.maybeOf(context);
    if (pane?.role == GfSplitPaneRole.master) return 0;

    final metrics = FoldableLayoutMetrics.of(context);
    final media = MediaQuery.of(context);
    // The preview host consumes the top padding but deliberately preserves
    // the native window size. Don't charge this strip to the toolbar again.
    final top = math.max(
      metrics.safeArea.top,
      math.max(0.0, metrics.size.height - media.size.height) +
          media.padding.top,
    );
    var requiredInset = 0.0;
    for (final rect in metrics.occlusionRects) {
      if (rect.bottom <= top ||
          rect.top >= top + kToolbarHeight ||
          !FoldableLayoutMetrics.isTrailingOcclusion(
            rect,
            metrics.size.width,
          )) {
        continue;
      }
      requiredInset = math.max(requiredInset, metrics.size.width - rect.left);
    }
    if ((top == 0 || requiredInset > 0) &&
        FoldableLayoutMetrics.usesPortraitHudFallback(
          metrics.size,
          metrics.windowClass,
          metrics.nativeWindow,
        )) {
      requiredInset = math.max(
        requiredInset,
        FoldableLayoutMetrics.duoPortraitRadialHudFallbackInset,
      );
    }
    // The cover shell has already narrowed the MediaQuery to the safe
    // column. Do not reserve that same strip again for toolbar actions.
    final trimmedRight = (metrics.size.width - media.size.width).clamp(
      0.0,
      metrics.safeArea.right,
    );
    final consumed =
        math.max(trimmedRight, media.padding.right) +
        (pane?.railPadding.right ?? 0);
    return (requiredInset - consumed).clamp(0.0, media.size.width * .5);
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final bool showDefaultBack =
        leading == null &&
        automaticallyImplyLeading &&
        Navigator.canPop(context);
    final bool effectiveSolid =
        style == GfAppBarStyle.solid ||
        (backgroundColor != null && backgroundColor!.a > 0);
    final double hudClearance = respectRadialHudInset
        ? headerTrailingInset(context)
        : 0;
    final List<Widget> resolvedActions = hudClearance > 0 && actions.isNotEmpty
        ? <Widget>[
            ...actions,
            SizedBox(key: radialHudClearanceKey, width: hudClearance),
          ]
        : actions;

    Widget? resolvedLeading = leading;
    if (resolvedLeading == null && showDefaultBack) {
      final String backTooltip = MaterialLocalizations.of(
        context,
      ).backButtonTooltip;
      if (!effectiveSolid && useGlassBackButton) {
        resolvedLeading = Center(
          child: GfGlassIconButton.regular(
            key: backButtonKey,
            symbol: 'chevron-left',
            tooltip: backTooltip,
            onPressed: () => Navigator.maybePop(context),
            size: 40,
            clarity: clarity,
            tier: tier,
          ),
        );
      } else {
        resolvedLeading = IconButton(
          tooltip: backTooltip,
          onPressed: () => Navigator.maybePop(context),
          icon: const GfSymbol('chevron-left'),
        );
      }
    }

    final Widget? flexibleSpace = effectiveSolid
        ? null
        : GfScrollEdgeBlur(
            key: scrollEdgeKey,
            edge: GfScrollEdgePosition.top,
            style: style == GfAppBarStyle.hardEdge
                ? GfScrollEdgeStyle.hard
                : GfScrollEdgeStyle.soft,
            intensity: scrollEdgeIntensity,
            clarity: clarity,
            tier: tier,
          );

    final foldedWidth = foldedTitleWidth(
      context,
      leadingInset:
          (resolvedLeading == null ? 0 : leadingWidth ?? kToolbarHeight) +
          (AppBarTheme.of(context).titleSpacing ??
              NavigationToolbar.kMiddleSpacing),
    );
    return AppBar(
      title: SizedBox(
        width: foldedWidth,
        child: Align(
          alignment: centerTitle
              ? Alignment.center
              : AlignmentDirectional.centerStart,
          widthFactor: 1,
          heightFactor: 1,
          child: title,
        ),
      ),
      leading: resolvedLeading,
      automaticallyImplyLeading: false,
      centerTitle: centerTitle && foldedWidth == null,
      actions: resolvedActions,
      backgroundColor: effectiveSolid
          ? (backgroundColor ?? colors.canvas)
          : Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      flexibleSpace: flexibleSpace,
      titleTextStyle: GfTheme.typographyOf(context).title3,
      toolbarHeight: 56,
      leadingWidth: leadingWidth,
      bottom: bottom,
      shape: effectiveSolid && showDivider
          ? Border(
              bottom: BorderSide(
                color: colors.separator,
                width: gfHairline(context),
              ),
            )
          : null,
    );
  }
}

/// Text action for navigation bars: Cancel, Done, Save. [emphasized] marks
/// the confirming action with primary semibold text.
class GfNavTextAction extends StatelessWidget {
  const GfNavTextAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.emphasized = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: emphasized ? colors.primary : colors.textPrimary,
        disabledForegroundColor: colors.textDisabled,
        padding: const EdgeInsets.symmetric(horizontal: GfSpace.md),
        minimumSize: const Size(GfControl.touch, GfControl.touch),
        textStyle: GfTheme.typographyOf(context).body.copyWith(
          fontWeight: emphasized ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      child: GfText(label, maxLines: 1),
    );
  }
}
