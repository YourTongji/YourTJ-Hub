import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../l10n/app_localizations.dart';
import '../navigation/reading_chrome.dart';
import '../navigation/reading_window.dart';
import '../navigation/tab_scroll_registry.dart';
import '../navigation/tab_swipe_surface.dart';
import '../navigation/tab_page_transition.dart';
import 'account_drawer.dart';
import 'compose_menu.dart';

/// Root content scrolls underneath overlay chrome; swipe tabs follow its visibility.
class RootSurface extends ConsumerWidget {
  const RootSurface({
    super.key,
    this.title = '',
    this.titleWidget,
    this.showLogo = false,
    required this.body,
    this.actions = const [],
    this.toolbar,
    this.toolbarHeight = 0,
    this.onAction,
    this.showComposeAction = true,
    this.actionLabel,
    this.actionAccessory,
    this.actionSymbol = 'plus',
    this.swipeTabIndex,
    this.swipeTabCount = 0,
    this.onSwipeTabChanged,
    this.swipePageBuilder,
    this.swipePageKey,
    this.statusBarScrollToTopController,
    this.headerStretch,
    this.contentShift,
  });
  final String title;
  final Widget? titleWidget;
  final bool showLogo;
  final Widget Function(double topInset, double bottomInset) body;
  final List<Widget> actions;
  final Widget? toolbar;
  final double toolbarHeight;
  final VoidCallback? onAction;
  final bool showComposeAction;
  final String? actionLabel;

  /// A secondary control that shares the compose action's safe-area and dock
  /// offset. A single row keeps their hit targets separate during a drag.
  final Widget? actionAccessory;
  final String actionSymbol;
  final int? swipeTabIndex;
  final int swipeTabCount;
  final ValueChanged<int>? onSwipeTabChanged;
  final Widget Function(int index, double topInset, double bottomInset)?
  swipePageBuilder;
  final Object Function(int index)? swipePageKey;
  final GfScrollToTopController? statusBarScrollToTopController;

  /// Extra height the title row takes while a pull stretches it. The side
  /// controls stay at the top and the title rides the middle of the row.
  final ValueListenable<double>? headerStretch;

  /// How far the content moves down to stay under a stretched header.
  final ValueListenable<double>? contentShift;

  /// Also used by a folded detail page that shares the root dock.
  static GfBottomNavigationMetrics navigationMetricsOf(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Mirror the labels of the shell's own bottom bar so the precomputed
    // content insets stay in lockstep with the measured bar height.
    final navigationHeight = GfBottomNavigation.heightFor(
      context,
      labels: GfShellDestination.values.map(
        (destination) => destination.label(l10n),
      ),
      availableWidth: math.max(
        1,
        ReadingWindowScope.navigationWidthOf(context) -
            MediaQuery.paddingOf(context).horizontal,
      ),
      showLabels: shellNavigationShowsLabels,
    );
    return GfBottomNavigation.metricsOf(context, barHeight: navigationHeight);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Only the pieces that depend on hidden chrome listen to it, so a flip
    // mid-scroll never rebuilds the page underneath.
    bool watchHidden(WidgetRef ref) =>
        ref.watch(readingChromeProvider.select((chrome) => chrome.hidden));
    final colors = GfTheme.colorsOf(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final hasRail = ReadingWindowScope.hasRailOf(context);
    final edgeNavigation = ReadingWindowScope.edgeNavigationOf(context);
    final l10n = AppLocalizations.of(context);
    final hudClearance = GfAppBar.headerTrailingInset(context);
    final foldedWidth = GfAppBar.foldedTitleWidth(
      context,
      // Outer padding, avatar button and NavigationToolbar spacing.
      leadingInset: 8 + kMinInteractiveDimension + 4,
    );
    final navMetrics = navigationMetricsOf(context);
    // Insets stay fixed while chrome slides, so content never jumps.
    final top = 56 + toolbarHeight;
    // The hairline is painted inside the header.
    if (TickerMode.valuesOf(context).enabled) {
      ref.read(readingChromeProvider).travel = top;
    }
    final contentBottom = hasRail
        ? math.max(
            24.0 + bottom,
            MediaQuery.paddingOf(context).horizontal > 0
                ? ReadingWindowScope.edgeContentBottomInsetOf(context)
                : 0.0,
          )
        : navMetrics.contentBottomInset;
    final scaffold = Scaffold(
      body: SafeArea(
        bottom: false,
        left: !edgeNavigation,
        right: !edgeNavigation,
        child: ClipRect(
          child: Stack(
            children: [
              Positioned.fill(
                child: _Shifted(
                  shift: contentShift,
                  child:
                      swipeTabIndex != null &&
                          swipeTabCount > 1 &&
                          swipePageBuilder != null
                      ? Consumer(
                          builder: (context, ref, _) => TabPageTransition(
                            index: swipeTabIndex!,
                            length: swipeTabCount,
                            chromeHidden: watchHidden(ref),
                            pageKey: swipePageKey,
                            pageBuilder: (index, chromeHidden) =>
                                ChromeAlignedPage(
                                  topInset: top,
                                  chromeHidden: chromeHidden,
                                  current: index == swipeTabIndex,
                                  child: index == swipeTabIndex
                                      ? body(top, contentBottom)
                                      : swipePageBuilder!(
                                          index,
                                          top,
                                          contentBottom,
                                        ),
                                ),
                          ),
                        )
                      : body(top, contentBottom),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ReadingChromeSlide(
                  direction: -1,
                  child: Consumer(
                    builder: (context, ref, child) {
                      final hidden = watchHidden(ref);
                      return AbsorbPointer(
                        absorbing: hidden,
                        child: ExcludeSemantics(
                          excluding: hidden,
                          child: child,
                        ),
                      );
                    },
                    // Multi-row controls need coverage all the way to their
                    // bottom edge, including gaps between chips and buttons.
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.base100,
                        border: Border(
                          bottom: BorderSide(
                            color: colors.separator,
                            width: gfPhysicalHairline(context),
                          ),
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        bottom: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _StretchingTitleRow(
                              stretch: headerStretch,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: NavigationToolbar(
                                  middleSpacing: 4,
                                  centerMiddle: foldedWidth == null,
                                  leading: _TopSlot(
                                    child: IconButton(
                                      tooltip: l10n.navProfile,
                                      onPressed: () => accountDrawerLayerKey
                                          .currentState
                                          ?.open(),
                                      icon: const AccountAvatar(),
                                    ),
                                  ),
                                  middle: SizedBox(
                                    width: foldedWidth,
                                    child: Center(
                                      widthFactor: 1,
                                      heightFactor: 1,
                                      child:
                                          titleWidget ??
                                          (showLogo || title.isEmpty
                                              ? const GfLogo(size: 32)
                                              : GfText(
                                                  title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: GfTheme.typographyOf(
                                                    context,
                                                  ).title2,
                                                )),
                                    ),
                                  ),
                                  trailing: _TopSlot(
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        ...actions,
                                        if (hudClearance > 0)
                                          SizedBox(width: hudClearance),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (toolbar != null)
                              SizedBox(height: toolbarHeight, child: toolbar),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (showComposeAction || actionAccessory != null)
                ValueListenableBuilder<ChromeReveal>(
                  valueListenable: ref.read(readingChromeProvider).reveal,
                  builder: (context, reveal, child) => AnimatedPositioned(
                    duration: readingChromeDuration(context, reveal),
                    curve: GfMotion.enterCurve,
                    left:
                        16 +
                        (edgeNavigation
                            ? MediaQuery.paddingOf(context).left
                            : 0),
                    right:
                        16 +
                        (edgeNavigation
                            ? MediaQuery.paddingOf(context).right
                            : 0),
                    bottom:
                        (hasRail
                            ? 16
                            : lerpDouble(
                                16,
                                navMetrics.actionBottomInset,
                                reveal.value,
                              )!) +
                        bottom,
                    child: child!,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (actionAccessory != null) ...[
                        Flexible(child: actionAccessory!),
                        if (showComposeAction) const SizedBox(width: 12),
                      ],
                      if (showComposeAction)
                        GfGlassButton(
                          key: const ValueKey('root-compose-action'),
                          tone: GfGlassTone.prominent,
                          tooltip:
                              actionLabel ??
                              AppLocalizations.of(context).navPublish,
                          onPressed:
                              onAction ??
                              () => showComposeMenu(
                                context,
                                bottom:
                                    ref.read(readingChromeProvider).hidden ||
                                        hasRail
                                    ? 16
                                    : navMetrics.actionBottomInset,
                              ),
                          child: GfSymbol(
                            actionSymbol,
                            color: colors.primaryContent,
                            size: 28,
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
    final surface = GfStatusBarScrollToTop(
      controller: statusBarScrollToTopController,
      child: scaffold,
    );
    return swipeTabIndex != null &&
            swipeTabCount > 1 &&
            onSwipeTabChanged != null
        ? TabSwipeSurface(
            index: swipeTabIndex!,
            length: swipeTabCount,
            onChanged: onSwipeTabChanged!,
            child: surface,
          )
        : surface;
  }
}

/// The 56-pixel title row, taller by [stretch] while a pull stretches it.
class _StretchingTitleRow extends StatelessWidget {
  const _StretchingTitleRow({required this.stretch, required this.child});

  final ValueListenable<double>? stretch;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final listenable = stretch;
    if (listenable == null) return SizedBox(height: 56, child: child);
    return ValueListenableBuilder<double>(
      valueListenable: listenable,
      child: child,
      builder: (context, extra, child) =>
          SizedBox(height: 56 + math.max(0, extra), child: child),
    );
  }
}

/// Keeps a side control in the top 56 pixels of a stretched title row.
class _TopSlot extends StatelessWidget {
  const _TopSlot({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    widthFactor: 1,
    child: SizedBox(height: 56, child: Center(widthFactor: 1, child: child)),
  );
}

/// Moves page content down by [shift] without relayout.
class _Shifted extends StatelessWidget {
  const _Shifted({required this.shift, required this.child});

  final ValueListenable<double>? shift;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final listenable = shift;
    if (listenable == null) return child;
    return ValueListenableBuilder<double>(
      valueListenable: listenable,
      child: child,
      builder: (context, offset, child) => Transform.translate(
        offset: Offset(0, math.max(0, offset)),
        child: child,
      ),
    );
  }
}
