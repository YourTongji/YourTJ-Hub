import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ui_kit/ui_kit.dart';

import 'window_reserved_regions.dart';

/// Uses visible labels in ordinary rails and tooltips in a narrow side pocket;
/// accessibility exposes the same named, selectable actions in both layouts.
class ReadingNavigationRail extends StatefulWidget {
  const ReadingNavigationRail({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    this.useGlassThumbRail = false,
  }) : assert(
         items.length == 4,
         'WindowReservedRegions.navigationClearance assumes four 48-pixel destinations',
       );
  final List<GfBottomNavigationItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  /// When `true` in edge/Duo side-pocket mode, renders [GfSideThumbRail] with
  /// interactive vertical [GfGlassLens] drag/scrub instead of legacy buttons.
  final bool useGlassThumbRail;

  static double widthFor(
    BuildContext context,
    List<GfBottomNavigationItem> items,
  ) {
    final textScale = MediaQuery.textScalerOf(context).scale(17) / 17;
    final usableWidth =
        MediaQuery.sizeOf(context).width -
        MediaQuery.paddingOf(context).horizontal;
    if (usableWidth >= 1100 && textScale <= 1.4) {
      return 220;
    }
    var width = 72.0;
    for (final item in items) {
      final painter = TextPainter(
        text: TextSpan(
          text: item.label,
          style: GfTheme.typographyOf(
            context,
          ).caption.copyWith(fontWeight: FontWeight.w600),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      if (painter.width + 24 > width) width = painter.width + 24;
      painter.dispose();
    }
    // Longer labels wrap without taking the compact content's usable width.
    // Leave room for the floating surface's outer margins without shrinking
    // the localized labels or their touch targets.
    return width.clamp(72, 160) + 16;
  }

  @override
  State<ReadingNavigationRail> createState() => _ReadingNavigationRailState();
}

class _ReadingNavigationRailState extends State<ReadingNavigationRail> {
  final _surfaceKey = GlobalKey();
  // One per destination, however many the shell provides.
  final _targets = <GlobalKey>[];

  GlobalKey _target(int index) {
    while (_targets.length <= index) {
      _targets.add(GlobalKey());
    }
    return _targets[index];
  }

  GfDockMenuHandle? _menu;

  void _openMenu(int index) {
    if (_menu != null) return;
    final entries = widget.items[index].menu?.call();
    final source = _target(index).currentContext?.findRenderObject();
    final surface = _surfaceKey.currentContext?.findRenderObject();
    if (entries == null ||
        entries.isEmpty ||
        source is! RenderBox ||
        surface is! RenderBox) {
      return;
    }
    HapticFeedback.mediumImpact();
    final menu = _menu = showGfDockMenu(
      context,
      entries: entries,
      source: source.localToGlobal(Offset.zero) & source.size,
      dock: RRect.fromRectAndRadius(
        surface.localToGlobal(Offset.zero) & surface.size,
        const Radius.circular(28),
      ),
      label: widget.items[index].label,
      placement: GfDockMenuPlacement.beside,
    );
    menu.closed.whenComplete(() {
      if (identical(_menu, menu)) _menu = null;
    });
  }

  @override
  void dispose() {
    final menu = _menu;
    if (menu != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => menu.close());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = ReadingWindowScope.edgeNavigationOf(context);
        if (edge && widget.useGlassThumbRail) {
          return GfSideThumbRail(
            items: widget.items,
            currentIndex: widget.currentIndex,
            onSelected: widget.onSelected,
            outerEdgeMargin: 4,
            bottomMargin: 8,
          );
        }
        final extended = !edge && constraints.maxWidth >= 200;
        return Padding(
          padding: const EdgeInsets.all(8),
          child: Align(
            alignment: edge ? Alignment.bottomCenter : Alignment.topCenter,
            child: SizedBox(
              width: edge ? 56 : null,
              child: Stack(
                key: _surfaceKey,
                children: [
                  const Positioned.fill(
                    child: GfNavigationSurface(
                      borderRadius: BorderRadius.all(Radius.circular(28)),
                    ),
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: ListView(
                      shrinkWrap: true,
                      padding: edge
                          ? const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 8,
                            )
                          : const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 12,
                            ),
                      children: [
                        if (extended)
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 8, 16, 28),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: GfLogo(size: 36),
                            ),
                          ),
                        for (var i = 0; i < widget.items.length; i++)
                          Padding(
                            padding: EdgeInsets.only(bottom: edge ? 0 : 8),
                            child: MergeSemantics(
                              key: ValueKey('rail-destination-$i'),
                              child: Semantics(
                                label: widget.items[i].semanticsLabel,
                                button: true,
                                enabled: true,
                                selected: widget.currentIndex == i,
                                onTap: () => widget.onSelected(i),
                                onLongPress: widget.items[i].menu == null
                                    ? null
                                    : () => _openMenu(i),
                                hint: widget.items[i].menuHint,
                                child: GfDockMenuPress(
                                  enabled: widget.items[i].menu != null,
                                  onOpen: () => _openMenu(i),
                                  onMove: (position) => _menu?.track(position),
                                  onRelease: (position) =>
                                      _menu?.release(position),
                                  onCancel: () => _menu?.cancel(),
                                  child: TooltipVisibility(
                                    visible: widget.items[i].menu == null,
                                    child: Tooltip(
                                      message: widget.items[i].label,
                                      excludeFromSemantics: true,
                                      child: ExcludeSemantics(
                                        child: TextButton(
                                          key: _target(i),
                                          onPressed: () => widget.onSelected(i),
                                          style: TextButton.styleFrom(
                                            minimumSize: const Size(48, 48),
                                            padding: EdgeInsets.symmetric(
                                              horizontal: extended ? 16 : 4,
                                              vertical: edge
                                                  ? 0
                                                  : (extended ? 16 : 12),
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    GfRadius.lg,
                                                  ),
                                            ),
                                            foregroundColor:
                                                widget.currentIndex == i
                                                ? colors.primary
                                                : colors.iconMuted,
                                            backgroundColor:
                                                widget.currentIndex == i
                                                ? colors.primary.withValues(
                                                    alpha: .08,
                                                  )
                                                : Colors.transparent,
                                          ),
                                          child: Flex(
                                            direction: extended
                                                ? Axis.horizontal
                                                : Axis.vertical,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              GfBadgedGlyph(
                                                size: extended ? 26 : 24,
                                                visible: widget.items[i].badge,
                                                count:
                                                    widget.items[i].badgeCount,
                                                glyph: GfSymbol(
                                                  widget.currentIndex == i
                                                      ? widget
                                                            .items[i]
                                                            .selectedSymbol
                                                      : widget.items[i].symbol,
                                                  size: extended ? 26 : 24,
                                                  color:
                                                      widget.currentIndex == i
                                                      ? colors.primary
                                                      : colors.iconMuted,
                                                ),
                                              ),
                                              if (!edge)
                                                SizedBox(
                                                  width: extended ? 16 : 0,
                                                  height: extended ? 0 : 6,
                                                ),
                                              if (!edge)
                                                Flexible(
                                                  fit: extended
                                                      ? FlexFit.tight
                                                      : FlexFit.loose,
                                                  child: Text(
                                                    widget.items[i].label,
                                                    textAlign: extended
                                                        ? TextAlign.start
                                                        : TextAlign.center,
                                                    style:
                                                        (extended
                                                                ? GfTheme.typographyOf(
                                                                    context,
                                                                  ).title3
                                                                : GfTheme.typographyOf(
                                                                    context,
                                                                  ).caption)
                                                            .copyWith(
                                                              fontWeight:
                                                                  widget.currentIndex ==
                                                                      i
                                                                  ? FontWeight
                                                                        .w700
                                                                  : FontWeight
                                                                        .w400,
                                                            ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Bounds pushed reading and form pages without replacing their route or state.
class ReadingPageWindow extends StatelessWidget {
  const ReadingPageWindow({
    super.key,
    required this.child,
    this.maxContentWidth = 720,
  });

  final Widget child;
  final double maxContentWidth;

  @override
  Widget build(BuildContext context) {
    if (ReadingPageWindowScope.isBoundedOf(context)) {
      return ReadingPageWindowScope(child: child);
    }
    final colors = GfTheme.colorsOf(context);
    return ReadingPageWindowScope(
      child: ColoredBox(
        color: colors.base200,
        child: SafeArea(
          top: false,
          bottom: false,
          child: LayoutBuilder(
            builder: (context, outerConstraints) {
              final hasHorizontalGutter =
                  outerConstraints.maxWidth > maxContentWidth + 1;
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContentWidth),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.base100,
                      border: hasHorizontalGutter
                          ? Border.symmetric(
                              vertical: BorderSide(color: colors.line),
                            )
                          : null,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) => MediaQuery(
                        // Page layout uses the column, while dialogs still open in
                        // the full root overlay with its original system insets.
                        data: MediaQuery.of(context).copyWith(
                          size: Size(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          ),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Window geometry only; the retained branch navigator never changes parents
/// when the window crosses a breakpoint or a software keyboard opens.
class ReadingWindow extends StatelessWidget {
  const ReadingWindow({
    super.key,
    this.reservedRegions,
    required this.child,
    required this.rail,
    required this.bottomNavigation,
    this.duoThumbRail,
    this.duoPortraitBottomNavigation,
    this.enableDuoAdaptiveShell = false,
    this.maxContentWidth = 720,
    this.navigationRailWidth = 72,
  });

  final WindowReservedRegions? reservedRegions;
  final Widget child;
  final Widget rail;
  final Widget bottomNavigation;
  final Widget? duoThumbRail;
  final Widget? duoPortraitBottomNavigation;
  final bool enableDuoAdaptiveShell;
  final double maxContentWidth;
  final double navigationRailWidth;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: GfTheme.colorsOf(context).base200,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final media = MediaQuery.of(context);
        final available = constraints.maxWidth - media.padding.horizontal;
        final keyboardOpen = media.viewInsets.bottom > 0;
        final FoldableLayoutMetrics layoutMetrics = FoldableLayoutMetrics.of(
          context,
        );
        // The keyboard hides side-pocket navigation, just like the bottom
        // dock. It must not turn that workspace into an ordinary left rail
        // and take width away from the retained page or chat directory.
        final edgeFrame = reservedRegions?.navigationFrame(
          media.copyWith(viewInsets: EdgeInsets.zero),
          constraints.biggest,
          // The root router fills the window, or its bottom-aligned remainder
          // below PreviewStatusHost. Translate native frames past that notice.
          topInset: media.size.height - constraints.maxHeight,
        );
        final bool duoErgonomicPortrait =
            enableDuoAdaptiveShell &&
            edgeFrame == null &&
            duoPortraitBottomNavigation != null &&
            layoutMetrics.windowClass == GfWindowClass.duoInnerPortrait &&
            constraints.maxHeight >= 500 &&
            layoutMetrics.textScale <= 1.4;
        final bool duoErgonomicLandscape =
            enableDuoAdaptiveShell &&
            edgeFrame == null &&
            duoThumbRail != null &&
            layoutMetrics.windowClass == GfWindowClass.duoInnerLandscape &&
            constraints.maxHeight >= 500 &&
            layoutMetrics.textScale <= 1.4;
        final bool wide =
            !duoErgonomicPortrait &&
            (duoErgonomicLandscape || available >= 600);
        final bool usesEdgeOverlay = edgeFrame != null || duoErgonomicLandscape;
        final hasRail = usesEdgeOverlay || wide;
        final colors = GfTheme.colorsOf(context);
        final railWidth = wide && !usesEdgeOverlay ? navigationRailWidth : 0.0;
        final outerMargin = wide && !usesEdgeOverlay
            ? ((available - railWidth - 1120) / 2).clamp(0.0, double.infinity)
            : 0.0;
        final hasEdgeBorder = !usesEdgeOverlay
            ? wide
            : constraints.maxWidth > maxContentWidth + 1;
        final Widget activeBottomNav = duoErgonomicPortrait
            ? duoPortraitBottomNavigation!
            : bottomNavigation;
        return ReadingWindowScope(
          hasRail: hasRail,
          edgeNavigation: usesEdgeOverlay,
          edgeContentBottomInset: edgeFrame == null || keyboardOpen
              ? 0
              : constraints.maxHeight -
                    edgeFrame.bottom +
                    WindowReservedRegions.navigationClearance,
          navigationWidth: available,
          // Keep the same retained route subtree for every navigation placement.
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.only(
                    left:
                        (!usesEdgeOverlay ? media.padding.left : 0) +
                        outerMargin +
                        railWidth,
                    right:
                        (!usesEdgeOverlay ? media.padding.right : 0) +
                        outerMargin,
                  ),
                  child: MediaQuery.removePadding(
                    context: context,
                    removeLeft: !usesEdgeOverlay,
                    removeRight: !usesEdgeOverlay,
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: maxContentWidth),
                        decoration: BoxDecoration(
                          color: colors.base100,
                          border: hasEdgeBorder
                              ? Border.symmetric(
                                  vertical: BorderSide(color: colors.line),
                                )
                              : null,
                        ),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: LayoutBuilder(
                                builder: (context, contentConstraints) =>
                                    MediaQuery(
                                      data: MediaQuery.of(context).copyWith(
                                        size: Size(
                                          contentConstraints.maxWidth,
                                          contentConstraints.maxHeight,
                                        ),
                                      ),
                                      child: child,
                                    ),
                              ),
                            ),
                            if (!hasRail && media.viewInsets.bottom == 0)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: activeBottomNav,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (duoErgonomicLandscape)
                Positioned(
                  left: layoutMetrics.railEdge == GfVerticalBarEdge.leading
                      ? 0
                      : null,
                  right: layoutMetrics.railEdge == GfVerticalBarEdge.trailing
                      ? 0
                      : null,
                  top: 0,
                  bottom: 0,
                  width: layoutMetrics.railWidth,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (_) => true,
                    child: duoThumbRail!,
                  ),
                )
              else if (hasRail && !(edgeFrame != null && keyboardOpen))
                Positioned.fromRect(
                  rect:
                      edgeFrame ??
                      Rect.fromLTWH(
                        media.padding.left + outerMargin,
                        0,
                        railWidth,
                        constraints.maxHeight,
                      ),
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (_) => true,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeLeft: true,
                      removeRight: true,
                      removeTop: edgeFrame != null,
                      removeBottom: edgeFrame != null,
                      child: SafeArea(child: rail),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class ReadingWindowScope extends InheritedWidget {
  const ReadingWindowScope({
    super.key,
    required this.hasRail,
    required this.navigationWidth,
    this.edgeNavigation = false,
    this.edgeContentBottomInset = 0,
    required super.child,
  });
  final bool hasRail;
  final bool edgeNavigation;
  final double edgeContentBottomInset;
  static ReadingWindowScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReadingWindowScope>();
  static double edgeContentBottomInsetOf(BuildContext context) =>
      maybeOf(context)?.edgeContentBottomInset ?? 0;
  static bool edgeNavigationOf(BuildContext context) =>
      maybeOf(context)?.edgeNavigation ?? false;
  final double navigationWidth;
  static bool hasRailOf(BuildContext context) =>
      maybeOf(context)?.hasRail ?? false;
  static double navigationWidthOf(BuildContext context) =>
      maybeOf(context)?.navigationWidth ?? MediaQuery.sizeOf(context).width;
  @override
  bool updateShouldNotify(ReadingWindowScope oldWidget) =>
      hasRail != oldWidget.hasRail ||
      edgeNavigation != oldWidget.edgeNavigation ||
      edgeContentBottomInset != oldWidget.edgeContentBottomInset ||
      navigationWidth != oldWidget.navigationWidth;
}

/// Marks a subtree that is already framed by a reading window or split pane,
/// preventing nested [ReadingPageWindow] instances from adding a second gutter.
class ReadingPageWindowScope extends InheritedWidget {
  const ReadingPageWindowScope({super.key, required super.child});

  static bool isBoundedOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ReadingPageWindowScope>() !=
          null ||
      ReadingWindowScope.maybeOf(context) != null ||
      GfAdaptiveSplitPaneScope.isInside(context);

  @override
  bool updateShouldNotify(ReadingPageWindowScope oldWidget) => false;
}
