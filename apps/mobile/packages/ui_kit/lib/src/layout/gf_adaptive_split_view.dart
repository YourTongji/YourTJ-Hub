import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/gf_theme.dart';
import 'foldable_layout_metrics.dart';

/// Keeps a single column on the wider usable side of a vertical fold.
///
/// Larger type can turn off a split while the system division is still
/// active. Use the real parent width even when the page requests compact
/// metrics, and leave the outer safe area to the child.
class GfFoldSafeArea extends StatelessWidget {
  const GfFoldSafeArea({
    super.key,
    required this.metrics,
    this.enabled = true,
    required this.child,
  });

  final FoldableLayoutMetrics metrics;
  final bool enabled;
  final Widget child;

  EdgeInsets _insets(double width) {
    final window = metrics.nativeWindow;
    if (!enabled || window == null) return EdgeInsets.zero;
    final gap = metrics.verticalDivisionForWidth(
      width,
      minLeading: 0,
      minTrailing: 0,
    );
    if (gap == null) return EdgeInsets.zero;
    final safe = (width - window.size.width).abs() < .5
        ? window.safeArea
        : EdgeInsets.zero;
    return gap.left - safe.left >= width - gap.right - safe.right
        ? EdgeInsets.only(right: width - gap.left)
        : EdgeInsets.only(left: gap.right);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final media = MediaQuery.of(context);
      final width = bounds.maxWidth;
      final insets = _insets(width);
      // Keep the route and editing state mounted as the fold appears.
      return Padding(
        padding: insets,
        child: MediaQuery(
          data: insets == EdgeInsets.zero
              ? media
              : media
                    .removePadding(
                      removeLeft: insets.left > 0,
                      removeRight: insets.right > 0,
                    )
                    .copyWith(
                      size: Size(width - insets.horizontal, media.size.height),
                    ),
          child: child,
        ),
      );
    },
  );
}

/// Canonical asymmetric 3-zone / 2-zone split ratio presets from PRD §3.3 & §7.2.
///
/// Each preset intentionally avoids splitting on the 50% physical hinge line on
/// iPhone Duo unfolded landscape (`951×669 pt`), allocating a `9.5%` (~88dp)
/// vertical rail corridor alongside the master and detail panes.
enum GfSplitPreset {
  /// Forum home / category feed + topic detail: `35.5% / 55% / 9.5%`.
  forum(
    masterFraction: 0.355,
    detailFraction: 0.550,
    railFraction: 0.095,
    minMasterWidth: 280.0,
    minDetailWidth: 340.0,
  ),

  /// Messages directory + active conversation: `35.5% / 55% / 9.5%`.
  chat(
    masterFraction: 0.355,
    detailFraction: 0.550,
    railFraction: 0.095,
    minMasterWidth: 280.0,
    minDetailWidth: 340.0,
  ),

  /// Course PK 7-day timetable grid + candidate/conflict inspector:
  /// `56% / 34.5% / 9.5%` (~60/40 content area).
  schedule(
    masterFraction: 0.560,
    detailFraction: 0.345,
    railFraction: 0.095,
    minMasterWidth: 360.0,
    minDetailWidth: 280.0,
  ),

  /// Wiki table of contents / namespace tree + prose reader:
  /// `28% / 62.5% / 9.5%` (~30/70 content area).
  wiki(
    masterFraction: 0.280,
    detailFraction: 0.625,
    railFraction: 0.095,
    minMasterWidth: 240.0,
    minDetailWidth: 360.0,
  ),

  /// Global search filters + live preview results:
  /// `32% / 58.5% / 9.5%` (~35/65 content area).
  search(
    masterFraction: 0.320,
    detailFraction: 0.585,
    railFraction: 0.095,
    minMasterWidth: 260.0,
    minDetailWidth: 340.0,
  ),

  /// Post publisher editor + full-height live Markdown preview:
  /// `46% / 44.5% / 9.5%` (~50/50 content area, nudged clear of 50% hinge).
  publish(
    masterFraction: 0.460,
    detailFraction: 0.445,
    railFraction: 0.095,
    minMasterWidth: 300.0,
    minDetailWidth: 300.0,
  );

  const GfSplitPreset({
    required this.masterFraction,
    required this.detailFraction,
    required this.railFraction,
    required this.minMasterWidth,
    required this.minDetailWidth,
  });

  final double masterFraction;
  final double detailFraction;
  final double railFraction;
  final double minMasterWidth;
  final double minDetailWidth;

  /// Master share of the `master + detail` content area (`90.5%` on Duo),
  /// used when no floating side-thumb rail corridor is present (e.g. iPad).
  double get masterShareOfContent =>
      masterFraction / (masterFraction + detailFraction);
}

/// Identifies which pane of a [GfAdaptiveSplitView] owns a descendant subtree.
enum GfSplitPaneRole { single, master, detail }

/// Resolved horizontal split geometry for a [GfAdaptiveSplitView].
@immutable
class GfSplitGeometry {
  const GfSplitGeometry({
    required this.isSplit,
    required this.totalWidth,
    required this.masterWidth,
    required this.detailWidth,
    required this.dividerX,
    required this.hingeGapWidth,
    required this.leadingRailPadding,
    required this.trailingRailPadding,
    required this.alignedToHinge,
  });

  final bool isSplit;
  final double totalWidth;
  final double masterWidth;
  final double detailWidth;
  final double dividerX;
  final double hingeGapWidth;
  final double leadingRailPadding;
  final double trailingRailPadding;
  final bool alignedToHinge;

  /// Computes canonical split widths with automatic hinge-avoidance nudging so
  /// the split seam never cuts across an active vertical [FoldableLayoutMetrics.hingeRect].
  static GfSplitGeometry resolve({
    required double totalWidth,
    required FoldableLayoutMetrics metrics,
    required GfSplitPreset preset,
    double? masterFractionOverride,
    double hingeClearance = 12.0,
    bool reserveRailSpace = true,
  }) {
    if (!metrics.supportsSplitView || !totalWidth.isFinite || totalWidth <= 0) {
      return GfSplitGeometry(
        isSplit: false,
        totalWidth: math.max(0.0, totalWidth),
        masterWidth: math.max(0.0, totalWidth),
        detailWidth: 0.0,
        dividerX: math.max(0.0, totalWidth),
        hingeGapWidth: 0.0,
        leadingRailPadding: 0.0,
        trailingRailPadding: 0.0,
        alignedToHinge: false,
      );
    }

    final double railCorridor = reserveRailSpace && metrics.usesSideThumbRail
        ? metrics.railWidth
        : 0.0;
    final double leadingRailPadding =
        metrics.railEdge == GfVerticalBarEdge.leading ? railCorridor : 0.0;
    final double trailingRailPadding =
        metrics.railEdge == GfVerticalBarEdge.trailing ? railCorridor : 0.0;

    final double baseFraction =
        masterFractionOverride ??
        (railCorridor > 0
            ? preset.masterFraction
            : preset.masterShareOfContent);

    final double minMasterBound = math.min(
      leadingRailPadding + preset.minMasterWidth,
      totalWidth * 0.45,
    );
    final double maxMasterBound = math.max(
      minMasterBound,
      totalWidth - trailingRailPadding - preset.minDetailWidth,
    );

    double masterWidth = (leadingRailPadding + totalWidth * baseFraction).clamp(
      minMasterBound,
      maxMasterBound,
    );
    double hingeGapWidth = 0.0;
    bool alignedToHinge = false;

    final division = metrics.verticalDivisionForWidth(
      totalWidth,
      minLeading: leadingRailPadding + preset.minMasterWidth,
      minTrailing: trailingRailPadding + preset.minDetailWidth,
    );
    final Rect? hinge = metrics.hingeRect;
    final bool hasVerticalHinge =
        hinge != null &&
        hinge.height >= hinge.width &&
        hinge.left > 0 &&
        hinge.right < totalWidth;

    if (division != null) {
      // An active reserved band can cut through a pane even when the usual
      // asymmetric seam clears it. Keep both panes out of the whole band.
      masterWidth = division.left;
      hingeGapWidth = division.width;
      alignedToHinge = true;
    } else if (hasVerticalHinge) {
      final double safeClearance = math.max(0.0, hingeClearance);
      final double dangerLeft = (hinge.left - safeClearance).clamp(
        0.0,
        totalWidth,
      );
      final double dangerRight = (hinge.right + safeClearance).clamp(
        0.0,
        totalWidth,
      );
      final bool crossesHinge =
          masterWidth >= dangerLeft && masterWidth <= dangerRight;

      if (crossesHinge) {
        alignedToHinge = true;
        final bool preferLeft = masterWidth <= hinge.center.dx;
        final bool leftFits =
            dangerLeft >= minMasterBound && dangerLeft <= maxMasterBound;
        final bool rightFits =
            dangerRight >= minMasterBound && dangerRight <= maxMasterBound;

        if (preferLeft && leftFits) {
          masterWidth = dangerLeft;
        } else if (!preferLeft && rightFits) {
          masterWidth = dangerRight;
        } else if (leftFits) {
          masterWidth = dangerLeft;
        } else if (rightFits) {
          masterWidth = dangerRight;
        } else {
          // Neither single-side nudge fits both min widths: keep master to the
          // left of the hinge and reserve a blank hinge gap across the fold.
          masterWidth = dangerLeft;
          hingeGapWidth = (dangerRight - dangerLeft).clamp(
            0.0,
            math.max(0.0, totalWidth - masterWidth),
          );
        }
      }
    }

    final double detailWidth = math.max(
      0.0,
      totalWidth - masterWidth - hingeGapWidth,
    );

    return GfSplitGeometry(
      isSplit: true,
      totalWidth: totalWidth,
      masterWidth: masterWidth,
      detailWidth: detailWidth,
      dividerX: masterWidth,
      hingeGapWidth: hingeGapWidth,
      leadingRailPadding: leadingRailPadding,
      trailingRailPadding: trailingRailPadding,
      alignedToHinge: alignedToHinge,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GfSplitGeometry &&
        other.isSplit == isSplit &&
        other.totalWidth == totalWidth &&
        other.masterWidth == masterWidth &&
        other.detailWidth == detailWidth &&
        other.dividerX == dividerX &&
        other.hingeGapWidth == hingeGapWidth &&
        other.leadingRailPadding == leadingRailPadding &&
        other.trailingRailPadding == trailingRailPadding &&
        other.alignedToHinge == alignedToHinge;
  }

  @override
  int get hashCode => Object.hash(
    isSplit,
    totalWidth,
    masterWidth,
    detailWidth,
    dividerX,
    hingeGapWidth,
    leadingRailPadding,
    trailingRailPadding,
    alignedToHinge,
  );
}

/// Inherited marker published inside each pane of a [GfAdaptiveSplitView] so
/// nested windows/pages avoid double gutters and can inspect rail clearance.
class GfAdaptiveSplitPaneScope extends InheritedWidget {
  const GfAdaptiveSplitPaneScope({
    super.key,
    required this.isSplit,
    required this.role,
    required this.railPadding,
    required this.geometry,
    required super.child,
  });

  final bool isSplit;
  final GfSplitPaneRole role;
  final EdgeInsets railPadding;
  final GfSplitGeometry geometry;

  static GfAdaptiveSplitPaneScope? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<GfAdaptiveSplitPaneScope>();
  }

  static bool isInside(BuildContext context) => maybeOf(context) != null;

  static EdgeInsets railPaddingOf(BuildContext context) =>
      maybeOf(context)?.railPadding ?? EdgeInsets.zero;

  @override
  bool updateShouldNotify(GfAdaptiveSplitPaneScope oldWidget) =>
      isSplit != oldWidget.isSplit ||
      role != oldWidget.role ||
      railPadding != oldWidget.railPadding ||
      geometry != oldWidget.geometry;
}

/// Canonical reusable 3-zone / 2-zone adaptive split view backed by
/// [FoldableLayoutMetrics] and [GfSplitPreset].
///
/// - On `compactSlab`, `duoCover`, and `duoInnerPortrait`, renders a single
///   pane (`master` or `detail` based on [showDetailOnSinglePane]).
/// - On `duoInnerLandscape` and `largeTablet`, renders an asymmetric split
///   with subtle tonal separation (`base100` master vs `canvasGrouped` detail),
///   a crisp 1-physical-pixel divider, automatic hinge-avoidance nudging,
///   smooth width transitions, and optional floating [railSlot] overlay.
class GfAdaptiveSplitView extends StatefulWidget {
  const GfAdaptiveSplitView({
    super.key,
    required this.master,
    this.detail,
    this.emptyDetail,
    this.preset = GfSplitPreset.forum,
    this.masterFractionOverride,
    this.railSlot,
    this.metrics,
    this.showDetailOnSinglePane = false,
    this.animateTransitions = true,
    this.transitionDuration = const Duration(milliseconds: 280),
    this.masterBackgroundColor,
    this.detailBackgroundColor,
    this.dividerColor,
    this.hingeClearance = 12.0,
    this.applyRailPaddingToContent = true,
    this.reserveRailSpace = true,
  });

  static const Key masterPaneKey = ValueKey<String>('gf-split-master-pane');
  static const Key detailPaneKey = ValueKey<String>('gf-split-detail-pane');
  static const Key dividerKey = ValueKey<String>('gf-split-divider');
  static const Key railSlotKey = ValueKey<String>('gf-split-rail-slot');

  final Widget master;
  final Widget? detail;
  final Widget? emptyDetail;
  final GfSplitPreset preset;
  final double? masterFractionOverride;
  final Widget? railSlot;
  final FoldableLayoutMetrics? metrics;
  final bool showDetailOnSinglePane;
  final bool animateTransitions;
  final Duration transitionDuration;
  final Color? masterBackgroundColor;
  final Color? detailBackgroundColor;
  final Color? dividerColor;
  final double hingeClearance;
  final bool applyRailPaddingToContent;
  final bool reserveRailSpace;

  @override
  State<GfAdaptiveSplitView> createState() => _GfAdaptiveSplitViewState();
}

class _GfAdaptiveSplitViewState extends State<GfAdaptiveSplitView> {
  GfSplitGeometry? _previousGeometry;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final Color resolvedMasterBg =
        widget.masterBackgroundColor ?? colors.base100;
    final Color resolvedDetailBg =
        widget.detailBackgroundColor ?? colors.canvasGrouped;
    final Color resolvedDividerColor = widget.dividerColor ?? colors.separator;
    final double dividerWidth = gfPhysicalHairline(context);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final FoldableLayoutMetrics effectiveMetrics =
            widget.metrics ??
            FoldableLayoutScope.maybeOf(context) ??
            FoldableLayoutMetrics.fromContext(
              context,
              sizeOverride: constraints.biggest,
            );

        final GfSplitGeometry geometry = GfSplitGeometry.resolve(
          totalWidth: constraints.maxWidth,
          metrics: effectiveMetrics,
          preset: widget.preset,
          masterFractionOverride: widget.masterFractionOverride,
          hingeClearance: widget.hingeClearance,
          reserveRailSpace: widget.reserveRailSpace,
        );

        final bool showingSingleDetail =
            !geometry.isSplit &&
            widget.showDetailOnSinglePane &&
            widget.detail != null;
        // Animate preset changes inside a stable workspace. During a resize
        // the old full-width master can otherwise crush the newly mounted
        // reader to a few pixels before the first animation frame.
        final previous = _previousGeometry;
        _previousGeometry = geometry;
        final Duration effectiveDuration =
            geometry.isSplit &&
                previous != null &&
                previous.isSplit &&
                previous.totalWidth == geometry.totalWidth &&
                previous.leadingRailPadding == geometry.leadingRailPadding &&
                previous.trailingRailPadding == geometry.trailingRailPadding &&
                previous.hingeGapWidth == geometry.hingeGapWidth &&
                widget.animateTransitions &&
                effectiveMetrics.usesFluidMotion
            ? widget.transitionDuration
            : Duration.zero;

        final EdgeInsets masterRailPadding = geometry.isSplit
            ? EdgeInsets.only(left: geometry.leadingRailPadding)
            : EdgeInsets.zero;
        final EdgeInsets detailRailPadding = EdgeInsets.only(
          right: geometry.trailingRailPadding,
        );

        // Keep the same widget path through folds. Each pane inherits only
        // the exterior safe edge that remains outside the rail corridor.
        final Widget masterBody = GfAdaptiveSplitPaneScope(
          isSplit: geometry.isSplit,
          role: geometry.isSplit
              ? GfSplitPaneRole.master
              : GfSplitPaneRole.single,
          railPadding: masterRailPadding,
          geometry: geometry,
          child: Padding(
            padding: widget.applyRailPaddingToContent
                ? masterRailPadding
                : EdgeInsets.zero,
            child: MediaQuery.removePadding(
              context: context,
              removeLeft:
                  widget.applyRailPaddingToContent &&
                  masterRailPadding.left > 0,
              removeRight: geometry.isSplit,
              child: GfFoldSafeArea(
                metrics: effectiveMetrics,
                enabled: !geometry.isSplit,
                child: ClipRect(child: widget.master),
              ),
            ),
          ),
        );

        final Widget resolvedDetailChild =
            widget.detail ?? widget.emptyDetail ?? const SizedBox.shrink();
        final Widget detailBody = GfAdaptiveSplitPaneScope(
          isSplit: geometry.isSplit,
          role: geometry.isSplit
              ? GfSplitPaneRole.detail
              : GfSplitPaneRole.single,
          railPadding: detailRailPadding,
          geometry: geometry,
          child: Padding(
            padding: widget.applyRailPaddingToContent
                ? detailRailPadding
                : EdgeInsets.zero,
            child: MediaQuery.removePadding(
              context: context,
              removeLeft: geometry.isSplit,
              removeRight:
                  widget.applyRailPaddingToContent &&
                  detailRailPadding.right > 0,
              child: GfFoldSafeArea(
                metrics: effectiveMetrics,
                enabled: !geometry.isSplit,
                child: ClipRect(child: resolvedDetailChild),
              ),
            ),
          ),
        );

        return Stack(
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Offstage keeps the directory controller and selection alive.
                Offstage(
                  offstage: showingSingleDetail,
                  child: ExcludeFocus(
                    excluding: showingSingleDetail,
                    child: TickerMode(
                      enabled: !showingSingleDetail,
                      child: AnimatedContainer(
                        key: GfAdaptiveSplitView.masterPaneKey,
                        duration: effectiveDuration,
                        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                        width: geometry.isSplit
                            ? geometry.masterWidth
                            : constraints.maxWidth,
                        color: resolvedMasterBg,
                        child: masterBody,
                      ),
                    ),
                  ),
                ),
                if (geometry.isSplit && geometry.hingeGapWidth > 0)
                  SizedBox(
                    width: geometry.hingeGapWidth,
                    child: ColoredBox(color: resolvedDetailBg),
                  ),
                if (geometry.isSplit || showingSingleDetail)
                  Expanded(
                    key: const ValueKey('gf-split-detail-slot'),
                    child: ColoredBox(
                      key: GfAdaptiveSplitView.detailPaneKey,
                      color: resolvedDetailBg,
                      child: detailBody,
                    ),
                  ),
              ],
            ),
            if (geometry.isSplit && geometry.hingeGapWidth == 0)
              AnimatedPositioned(
                key: GfAdaptiveSplitView.dividerKey,
                duration: effectiveDuration,
                curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                left: geometry.dividerX,
                top: 0,
                bottom: 0,
                width: dividerWidth,
                child: IgnorePointer(
                  child: ColoredBox(color: resolvedDividerColor),
                ),
              ),
            if (geometry.isSplit &&
                widget.railSlot != null &&
                effectiveMetrics.usesSideThumbRail)
              Positioned(
                key: GfAdaptiveSplitView.railSlotKey,
                left: effectiveMetrics.railEdge == GfVerticalBarEdge.leading
                    ? 0
                    : null,
                right: effectiveMetrics.railEdge == GfVerticalBarEdge.trailing
                    ? 0
                    : null,
                top: 0,
                bottom: 0,
                width: effectiveMetrics.railWidth,
                child: MediaQuery.removePadding(
                  context: context,
                  removeLeft: true,
                  removeRight: true,
                  child: widget.railSlot!,
                ),
              ),
          ],
        );
      },
    );
  }
}
