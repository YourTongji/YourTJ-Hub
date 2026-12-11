import 'dart:math' as math;
import 'package:core/core.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';

/// Content-management filter for an own-profile stream, or null when the
/// stream has none (issue #1372 H3). Activity mixes topics, replies, likes
/// and follows, so it has no single filter to open on.
String? profileStreamContentType(String streamKey) => switch (streamKey) {
  'topics' => 'topic',
  _ => null,
};

/// Own-profile entry above a content stream: opens content management, where
/// the same items gain multi-select deletion and review state, on the
/// matching filter. [onReturn] lets the stream reload what was changed there.
class ProfileStreamManageBar extends StatelessWidget {
  const ProfileStreamManageBar({
    super.key,
    required this.contentType,
    required this.onReturn,
  });

  final String contentType;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 0),
    child: Align(
      alignment: AlignmentDirectional.centerEnd,
      child: GfButton(
        variant: GfButtonVariant.ghost,
        size: GfButtonSize.small,
        icon: const GfSymbol('sliders-horizontal', size: 16),
        label: AppLocalizations.of(context).profileStreamManage,
        onPressed: () async {
          await context.push(
            Uri(
              path: '/my-content',
              queryParameters: {'type': contentType},
            ).toString(),
          );
          if (context.mounted) onReturn();
        },
      ),
    ),
  );
}

class ProfileTabsHeader extends SliverPersistentHeaderDelegate {
  const ProfileTabsHeader({required this.height, required this.child});
  final double height;
  final Widget child;
  @override
  double get minExtent => height + 1;
  @override
  double get maxExtent => height + 1;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => Material(
    color: GfTheme.colorsOf(context).base100,
    child: Column(
      children: [
        Expanded(child: child),
        GfDivider(color: GfTheme.colorsOf(context).separator),
      ],
    ),
  );
  @override
  bool shouldRebuild(covariant ProfileTabsHeader oldDelegate) => true;
}

class ProfileTabs extends StatefulWidget {
  const ProfileTabs({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
    this.locks = const {},
  });

  static double heightFor(TextScaler textScaler) =>
      math.max(48.0, textScaler.scale(15) * 1.4 + 20);

  final List<TabItemPayload> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  /// Tab key → why that section is not public to everyone (issue #1124).
  /// Listed tabs carry a lock badge; long press and screen readers get the
  /// reason.
  final Map<String, String> locks;

  @override
  State<ProfileTabs> createState() => _ProfileTabsState();
}

class _ProfileTabsState extends State<ProfileTabs>
    with SingleTickerProviderStateMixin {
  static const _animationDuration = GfMotion.layout;
  static const _animationCurve = GfLogarithmicEaseOutCurve();

  /// Extra room before the label so a lock badge never touches the text.
  static const _lockGap = 4.0;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _animationDuration,
    value: 1,
  )..addStatusListener(_handleAnimationStatus);
  ValueListenable<GfTabSwipeProgress>? _swipeProgressNotifier;
  GfTabSwipeProgress _dragProgress = const GfTabSwipeProgress(
    originIndex: 0,
    offset: 0,
  );
  List<double> _fromShares = [];
  List<double> _displayedShares = [];
  List<double> _fromTapFractions = [];
  List<double> _displayedActiveFractions = [];
  Offset? _fromSegmentShares;
  Offset? _displayedSegmentShares;
  double? _fromIndicatorCenterShare;
  double? _fromIndicatorWidthShare;
  double? _displayedIndicatorCenterShare;
  double? _displayedIndicatorWidthShare;
  bool _disableAnimations = false;
  bool _tapSelection = false;

  void _handleAnimationStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _fromIndicatorCenterShare = null;
    _fromIndicatorWidthShare = null;
    if (_tapSelection) {
      _tapSelection = false;
      _controller.duration = _animationDuration;
      _fromTapFractions = [];
    }
  }

  void _onSwipeProgressChanged() {
    final previous = _dragProgress;
    _dragProgress = _swipeProgressNotifier!.value;
    final progress = _dragProgress;
    if (progress.offset == 0 &&
        previous.offset != 0 &&
        progress.originIndex == widget.index) {
      _fromShares = List.of(_displayedShares);
      _fromSegmentShares = _displayedSegmentShares;
      _fromIndicatorCenterShare = _displayedIndicatorCenterShare;
      _fromIndicatorWidthShare = _displayedIndicatorWidthShare;
      if (_disableAnimations) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    } else if (progress.targetIndex != null || progress.offset != 0) {
      _tapSelection = false;
      _controller.duration = _animationDuration;
      _fromTapFractions = [];
      _controller.stop();
      _fromShares = [];
      _fromSegmentShares = null;
    }
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final progress = GfTabSwipeProgressScope.maybeOf(context);
    if (progress != _swipeProgressNotifier) {
      _swipeProgressNotifier?.removeListener(_onSwipeProgressChanged);
      _swipeProgressNotifier = progress;
      _swipeProgressNotifier?.addListener(_onSwipeProgressChanged);
      _dragProgress =
          progress?.value ??
          const GfTabSwipeProgress(originIndex: 0, offset: 0);
    }
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations && !_disableAnimations) {
      _fromShares = List.of(_displayedShares);
      _fromSegmentShares = _displayedSegmentShares;
      _controller.value = 1;
    }
    _disableAnimations = disableAnimations;
  }

  @override
  void didUpdateWidget(covariant ProfileTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index == oldWidget.index) return;
    _fromShares = List.of(_displayedShares);
    _fromSegmentShares = _displayedSegmentShares;
    _fromIndicatorCenterShare = _displayedIndicatorCenterShare;
    _fromIndicatorWidthShare = _displayedIndicatorWidthShare;
    if (_disableAnimations) {
      _controller.value = 1;
      _tapSelection = false;
      _controller.duration = _animationDuration;
    } else {
      _controller.duration = _tapSelection
          ? GfMotion.duration(context, GfMotion.selection)
          : _animationDuration;
      _controller.forward(from: 0);
    }
  }

  void _selectTab(int index) {
    if (index == widget.index) return;
    _tapSelection = true;
    _fromTapFractions = _displayedActiveFractions.length == widget.tabs.length
        ? List.of(_displayedActiveFractions)
        : [
            for (var i = 0; i < widget.tabs.length; i++)
              i == widget.index ? 1 : 0,
          ];
    final selectTab = GfTabSwipeProgressScope.onTabSelectedOf(context);
    if (selectTab == null) {
      widget.onChanged(index);
    } else {
      selectTab(index);
    }
  }

  @override
  void dispose() {
    _swipeProgressNotifier?.removeListener(_onSwipeProgressChanged);
    _controller.dispose();
    super.dispose();
  }

  String _iconFor(String key) => switch (key) {
    'timeline' => 'activity',
    'topics' => 'file-text',
    'replies' => 'message-circle',
    'reposts' => 'repeat-2',
    'likes' => 'heart',
    'bookmarks' => 'bookmark',
    'badges' => 'award',
    'following' => 'user-round-check',
    'followers' => 'users-round',
    _ => 'circle-user-round',
  };

  /// The tab icon, with a lock badge on its corner for restricted sections.
  /// The badge overlays the glyph, so tab widths and label motion stay as is.
  Widget _glyph(BuildContext context, String key, Color? color) {
    final icon = GfSymbol(_iconFor(key), size: 20, color: color);
    if (!widget.locks.containsKey(key)) return icon;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        icon,
        PositionedDirectional(
          end: -5,
          bottom: -3,
          child: DecoratedBox(
            key: ValueKey('profile-tab-lock-$key'),
            // A ring in the bar color cuts the badge out of the glyph.
            decoration: BoxDecoration(
              color: GfTheme.colorsOf(context).base100,
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: const EdgeInsets.all(1.5),
              child: GfSymbol('lock-filled', size: 10, color: color),
            ),
          ),
        ),
      ],
    );
  }

  String _describe(TabItemPayload tab) {
    final label = tab.label ?? tab.key;
    final lock = widget.locks[tab.key];
    return lock == null ? label : '$label\n$lock';
  }

  double _labelWidth(BuildContext context, String label) {
    final style = DefaultTextStyle.of(
      context,
    ).style.copyWith(fontSize: 15, fontWeight: FontWeight.w700);
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = widget.index < 0 ? 0 : widget.index;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final colors = GfTheme.colorsOf(context);
          final animationDuration = _disableAnimations
              ? Duration.zero
              : _tapSelection
              ? GfMotion.duration(context, GfMotion.content)
              : _animationDuration;
          final animationCurve = _tapSelection
              ? GfMotion.enterCurve
              : _animationCurve;
          final labelWidths = [
            for (final tab in widget.tabs)
              _labelWidth(context, tab.label ?? tab.key),
          ];
          final labelInsets = [
            for (final tab in widget.tabs)
              widget.locks.containsKey(tab.key) ? 6 + _lockGap : 6.0,
          ];
          final expandedWidths = [
            for (int i = 0; i < widget.tabs.length; i++)
              math.max(48.0, labelWidths[i] + labelInsets[i] + 36),
          ];
          final drag = _dragProgress;
          final dragTarget =
              drag.targetIndex ?? drag.originIndex + drag.offset.sign.toInt();
          final bool dragAnimating =
              (drag.offset != 0 || drag.targetIndex != null) &&
              drag.originIndex >= 0 &&
              drag.originIndex < widget.tabs.length &&
              dragTarget >= 0 &&
              dragTarget < widget.tabs.length;
          final double dragFraction = dragAnimating
              ? drag.offset.abs().clamp(0.0, 1.0)
              : 0;
          final tapProgress = _tapSelection
              ? animationCurve.transform(_controller.value)
              : 1.0;
          double activeFraction(int index) {
            if (dragAnimating) {
              if (index == drag.originIndex) return 1 - dragFraction;
              return index == dragTarget ? dragFraction : 0;
            }
            if (_tapSelection &&
                _fromTapFractions.length == widget.tabs.length) {
              final target = index == selectedIndex ? 1.0 : 0.0;
              return _fromTapFractions[index] +
                  (target - _fromTapFractions[index]) * tapProgress;
            }
            return index == selectedIndex ? 1 : 0;
          }

          _displayedActiveFractions = [
            for (var i = 0; i < widget.tabs.length; i++) activeFraction(i),
          ];
          final layoutIndex = dragAnimating ? drag.originIndex : selectedIndex;

          final rowWidth = math.max(
            constraints.maxWidth,
            widget.tabs.length <= 2
                ? expandedWidths.reduce((a, b) => a > b ? a : b) *
                      widget.tabs.length
                : math.max(
                        expandedWidths[layoutIndex],
                        dragAnimating ? expandedWidths[dragTarget] : 0,
                      ) +
                      48.0 * (widget.tabs.length - 1),
          );
          List<double> widthsForSelection(int activeIndex) =>
              widget.tabs.length <= 2
              ? List<double>.filled(
                  widget.tabs.length,
                  rowWidth / widget.tabs.length,
                )
              : [
                  for (int i = 0; i < widget.tabs.length; i++)
                    i == activeIndex
                        ? expandedWidths[i]
                        : (rowWidth - expandedWidths[activeIndex]) /
                              (widget.tabs.length - 1),
                ];
          final targetWidths = widthsForSelection(layoutIndex);
          final destinationWidths = dragAnimating
              ? widthsForSelection(dragTarget)
              : targetWidths;
          final targetShares = [
            for (final width in targetWidths) width / rowWidth,
          ];
          var targetSegmentLeft = 0.0;
          for (int i = 0; i < layoutIndex; i++) {
            targetSegmentLeft += targetShares[i];
          }
          final targetSegment = Offset(
            targetSegmentLeft,
            targetShares[selectedIndex],
          );
          if (_fromShares.length != targetShares.length ||
              _fromSegmentShares == null) {
            _fromShares = List.of(targetShares);
            _fromSegmentShares = targetSegment;
          }

          final progress = _disableAnimations
              ? 1.0
              : animationCurve.transform(_controller.value);
          final shares = [
            for (int i = 0; i < targetShares.length; i++)
              _fromShares[i] + (targetShares[i] - _fromShares[i]) * progress,
          ];
          final baseWidths = [for (final share in shares) share * rowWidth];
          final widths = [
            for (int i = 0; i < baseWidths.length; i++)
              baseWidths[i] +
                  (destinationWidths[i] - baseWidths[i]) * dragFraction,
          ];
          _displayedShares = [for (final width in widths) width / rowWidth];
          final fromSegment = _fromSegmentShares!;
          final activeSegmentShares = Offset(
            fromSegment.dx + (targetSegment.dx - fromSegment.dx) * progress,
            fromSegment.dy + (targetSegment.dy - fromSegment.dy) * progress,
          );
          _displayedSegmentShares = activeSegmentShares;
          final activeLeft = activeSegmentShares.dx * rowWidth;
          final activeWidth = activeSegmentShares.dy * rowWidth;
          final baseIndicatorWidth = math.min(
            64.0,
            math.max(40.0, activeWidth * .72),
          );
          var indicatorCenter = activeLeft + activeWidth / 2;
          var indicatorWidth = baseIndicatorWidth;
          // Elastic travel like GfTabBar: the edge facing the destination
          // leads on a decelerating curve, the trailing edge follows on an
          // accelerating one, so the line stretches one way and then
          // catches up instead of growing from both sides.
          (double, double) elastic(
            double fromLeft,
            double fromRight,
            double toLeft,
            double toRight,
            double t,
          ) {
            final double lead = math.sin(t * math.pi / 2);
            final double trail = 1 - math.cos(t * math.pi / 2);
            final bool forward = toLeft + toRight >= fromLeft + fromRight;
            final double left =
                fromLeft + (toLeft - fromLeft) * (forward ? trail : lead);
            final double right =
                fromRight + (toRight - fromRight) * (forward ? lead : trail);
            return ((left + right) / 2, right - left);
          }

          if (dragAnimating) {
            final double targetCenter =
                destinationWidths
                    .take(dragTarget)
                    .fold(0.0, (sum, width) => sum + width) +
                destinationWidths[dragTarget] / 2;
            final double targetWidth = math.min(
              64.0,
              math.max(40.0, destinationWidths[dragTarget] * .72),
            );
            (indicatorCenter, indicatorWidth) = elastic(
              indicatorCenter - baseIndicatorWidth / 2,
              indicatorCenter + baseIndicatorWidth / 2,
              targetCenter - targetWidth / 2,
              targetCenter + targetWidth / 2,
              dragFraction.clamp(0.0, 1.0),
            );
          } else if (_fromIndicatorCenterShare != null &&
              _fromIndicatorWidthShare != null) {
            final double targetCenter =
                (targetSegment.dx + targetSegment.dy / 2) * rowWidth;
            final double targetWidth = math.min(
              64.0,
              math.max(40.0, targetSegment.dy * rowWidth * .72),
            );
            final double fromCenter = _fromIndicatorCenterShare! * rowWidth;
            final double fromWidth = _fromIndicatorWidthShare! * rowWidth;
            (indicatorCenter, indicatorWidth) = elastic(
              fromCenter - fromWidth / 2,
              fromCenter + fromWidth / 2,
              targetCenter - targetWidth / 2,
              targetCenter + targetWidth / 2,
              progress.clamp(0.0, 1.0),
            );
          }
          _displayedIndicatorCenterShare = indicatorCenter / rowWidth;
          _displayedIndicatorWidthShare = indicatorWidth / rowWidth;
          final indicatorLeft = indicatorCenter - indicatorWidth / 2;
          final height = ProfileTabs.heightFor(
            MediaQuery.textScalerOf(context),
          );

          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: rowWidth,
              height: height,
              child: Stack(
                children: [
                  Row(
                    children: [
                      for (int i = 0; i < widget.tabs.length; i++)
                        SizedBox(
                          key: ValueKey('profile-tab-segment-$i'),
                          width: widths[i],
                          height: height,
                          child: Tooltip(
                            message: _describe(widget.tabs[i]),
                            excludeFromSemantics: true,
                            child: Semantics(
                              selected: i == selectedIndex,
                              button: true,
                              label: _describe(widget.tabs[i]),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(
                                  GfRadius.sm,
                                ),
                                onTap: () => _selectTab(i),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.max,
                                    children: [
                                      AnimatedScale(
                                        scale: .9 + .1 * activeFraction(i),
                                        duration: dragAnimating || _tapSelection
                                            ? Duration.zero
                                            : animationDuration,
                                        curve: animationCurve,
                                        child: _glyph(
                                          context,
                                          widget.tabs[i].key,
                                          Color.lerp(
                                            colors.iconMuted,
                                            colors.baseContent,
                                            activeFraction(i),
                                          ),
                                        ),
                                      ),
                                      Flexible(
                                        fit: FlexFit.loose,
                                        child: AnimatedContainer(
                                          duration:
                                              dragAnimating || _tapSelection
                                              ? Duration.zero
                                              : animationDuration,
                                          curve: animationCurve,
                                          width:
                                              (labelWidths[i] +
                                                  labelInsets[i]) *
                                              activeFraction(i),
                                          child: ClipRect(
                                            child: AnimatedOpacity(
                                              duration:
                                                  dragAnimating || _tapSelection
                                                  ? Duration.zero
                                                  : animationDuration,
                                              curve: animationCurve,
                                              opacity: activeFraction(i),
                                              child: Padding(
                                                padding: EdgeInsets.only(
                                                  left: labelInsets[i],
                                                ),
                                                child: Transform.translate(
                                                  offset: Offset(
                                                    8 * (1 - activeFraction(i)),
                                                    0,
                                                  ),
                                                  child: ExcludeSemantics(
                                                    child: GfText(
                                                      widget.tabs[i].label ??
                                                          widget.tabs[i].key,
                                                      maxLines: 1,
                                                      softWrap: false,
                                                      style:
                                                          DefaultTextStyle.of(
                                                            context,
                                                          ).style.copyWith(
                                                            fontSize: 15,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: colors
                                                                .textPrimary,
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
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Positioned(
                    left: indicatorLeft,
                    bottom: 0,
                    width: indicatorWidth,
                    height: 2.5,
                    child: DecoratedBox(
                      key: const ValueKey('profile-tab-indicator'),
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(2.5),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
