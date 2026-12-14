import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';

/// How much of the reading chrome is on screen, from 0 (hidden) to 1.
///
/// [animate] marks settling changes; finger-tracked changes apply directly.
@immutable
class ChromeReveal {
  const ChromeReveal(
    this.value, {
    required this.navigation,
    this.animate = false,
  });

  final double value;
  // The bottom dock and its adjacent action stay together while the title
  // scrolls out above a multi-row toolbar.
  final double navigation;
  final bool animate;
}

/// Chrome follows the finger like X's feed: it slides out over [travel]
/// pixels of downward scroll, any upward scroll pulls it back, and a partial
/// state settles once scrolling stops. Bounce and horizontal gestures are
/// ignored. Moving chrome never changes a scroll view's viewport or pixel
/// offset.
class ReadingChrome extends ChangeNotifier {
  /// Scroll distance that hides chrome completely. The current surface sets
  /// it to its header height so the header moves 1:1 with the content.
  double get travel => _travel;
  double _travel = 64;
  set travel(double value) {
    final height = math.max(48.0, value);
    if (_travel == height) return;
    final current = _reveal.value;
    // Preserve the resting row, not the fraction of the old toolbar that
    // happened to be visible when e.g. a category request completed.
    final pinned = _filterFraction < 1 && current.value == _filterFraction;
    _travel = height;
    _set(pinned ? _filterFraction : current.value, animate: false);
  }

  /// A complete title can leave before the filters. Single-row headers have
  /// no intermediate resting position.
  double get _filterFraction =>
      travel >= kToolbarHeight + kMinInteractiveDimension
      ? (travel - kToolbarHeight) / travel
      : 1;

  /// Reveal at the start of the current drag; settling follows the net
  /// movement of the gesture, not a last-frame jitter.
  double? _gestureStart;

  final ValueNotifier<ChromeReveal> _reveal = ValueNotifier(
    const ChromeReveal(1, navigation: 1),
  );
  double _collapsedHeader = 0;
  int _direction = 0;

  /// Continuous position for widgets that move with the scroll.
  ValueListenable<ChromeReveal> get reveal => _reveal;

  /// Only whole rows drive alignment of inactive tabs.
  double get collapsedHeader => _collapsedHeader;

  bool get hidden => _reveal.value.navigation < .5;

  void show() {
    _direction = 0;
    _gestureStart = null;
    _set(1, animate: true);
  }

  /// Marks the start of a reader's drag.
  void begin() => _gestureStart = _reveal.value.value;

  void update(
    double delta,
    double pixels, {
    double maxScrollExtent = double.infinity,
    bool locked = false,
  }) {
    if (locked || pixels <= 0) {
      show();
      return;
    }
    // Count only movement inside the scroll range. A spring returning from
    // bottom overscroll otherwise looks like an intentional reverse drag.
    final previous = (pixels - delta).clamp(0.0, maxScrollExtent);
    final movement = pixels.clamp(0.0, maxScrollExtent) - previous;
    if (movement == 0) return;
    _direction = movement > 0 ? 1 : -1;
    // Near the top the header stays tied to the content it covers.
    final double floor = (1 - pixels / travel).clamp(0.0, 1.0);
    _set(
      (_reveal.value.value - movement / travel).clamp(floor, 1.0),
      animate: false,
    );
  }

  /// Finishes a partial reveal. A quick fling decides by its [velocity]
  /// (positive scrolls toward the end); otherwise the gesture's net movement
  /// wins, falling back to the last direction when no drag was tracked.
  void settle(double pixels, {double velocity = 0}) {
    final double value = _reveal.value.value;
    final double? start = _gestureStart;
    _gestureStart = null;
    if (value == 0 || value == 1) return;
    final bool show;
    if (velocity.abs() > 600) {
      show = velocity < 0;
    } else if (start != null && (value - start).abs() > .02) {
      show = value > start;
    } else {
      show = _direction < 0;
    }
    // Don't uncover empty top padding or snap a tall header back over the
    // first post when there is enough room to leave just the filters pinned.
    final target = show || pixels < kToolbarHeight
        ? 1.0
        : pixels < travel
        ? _filterFraction
        : 0.0;
    _set(target, animate: true);
  }

  void _set(double value, {required bool animate}) {
    final ChromeReveal current = _reveal.value;
    final navigation = (value / _filterFraction).clamp(0.0, 1.0);
    if (current.value != value ||
        current.navigation != navigation ||
        current.animate != animate) {
      _reveal.value = ChromeReveal(
        value,
        navigation: navigation,
        animate: animate,
      );
    }
    // At zero reveal a resize changes only the retained pages' offset.
    final collapsed = hidden
        ? travel
        : value < 1 && value <= _filterFraction && _filterFraction < 1
        ? kToolbarHeight
        : 0.0;
    if (_collapsedHeader == collapsed) return;
    _collapsedHeader = collapsed;
    notifyListeners();
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }
}

final readingChromeProvider = ChangeNotifierProvider<ReadingChrome>(
  (ref) => ReadingChrome(),
);

/// Settles chrome quickly with the shared enter curve; tracking is instant.
Duration readingChromeDuration(BuildContext context, ChromeReveal reveal) =>
    reveal.animate
    ? GfMotion.duration(context, GfMotion.content)
    : Duration.zero;

/// Slides [child] out by its own height in [direction] as chrome hides.
class ReadingChromeSlide extends ConsumerWidget {
  const ReadingChromeSlide({
    super.key,
    required this.direction,
    required this.child,
  });

  /// -1 slides up (headers), 1 slides down (bottom bars).
  final double direction;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ValueListenableBuilder<ChromeReveal>(
        valueListenable: ref.watch(readingChromeProvider).reveal,
        child: child,
        builder: (context, reveal, child) => AnimatedSlide(
          offset: Offset(
            0,
            direction *
                (1 - (direction > 0 ? reveal.navigation : reveal.value)),
          ),
          duration: readingChromeDuration(context, reveal),
          curve: GfMotion.enterCurve,
          child: child,
        ),
      );
}

/// Lines a retained tab page up with hidden chrome, like a collapsed app bar.
///
/// Page insets never change, so while chrome is hidden an off-screen page
/// scrolls its reserved header band away; swiping to it then shows content
/// instead of a blank gap. The page on screen never moves, and returning
/// chrome restores the offsets this widget changed. Off-screen and outgoing
/// pages also keep their scroll events from driving the shared chrome.
class ChromeAlignedPage extends StatefulWidget {
  const ChromeAlignedPage({
    super.key,
    required this.collapsedHeader,
    required this.current,
    required this.child,
  });

  final double collapsedHeader;
  final bool current;
  final Widget child;

  @override
  State<ChromeAlignedPage> createState() => _ChromeAlignedPageState();
}

class _ChromeAlignedPageState extends State<ChromeAlignedPage> {
  ScrollableState? _scrollable;
  ScrollPosition? _position;
  double? _restoreTo;
  double? _alignedTo;

  // TabPageTransition and the shell disable tickers for off-screen pages.
  bool get _offstage => !TickerMode.valuesOf(context).enabled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant ChromeAlignedPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (!_offstage) return;
    widget.collapsedHeader > 0 ? _align() : _restore();
  }

  /// The tracked position while its Scrollable still owns it. A feed that
  /// swaps its list for a loader or error disposes the position without
  /// another notification, so a detached one is forgotten here.
  ScrollPosition? get _livePosition {
    final ScrollableState? scrollable = _scrollable;
    final ScrollPosition? position = _position;
    if (scrollable != null &&
        position != null &&
        scrollable.mounted &&
        identical(scrollable.position, position)) {
      return position;
    }
    _scrollable = null;
    _position = null;
    _restoreTo = null;
    return null;
  }

  void _align() {
    final ScrollPosition? position = _livePosition;
    if (position == null || !position.hasContentDimensions) return;
    // An untouched tab can transition from the full header to just the
    // title row. Remember the reader's offset across both adjustments.
    if (position.pixels != _alignedTo) _restoreTo = null;
    final original = _restoreTo ?? position.pixels;
    final target = math.min(
      math.max(original, widget.collapsedHeader),
      position.maxScrollExtent,
    );
    if (position.pixels == target) return;
    _restoreTo = original;
    _alignedTo = target;
    position.jumpTo(target);
  }

  void _restore() {
    final ScrollPosition? position = _livePosition;
    final double? from = _restoreTo;
    _restoreTo = null;
    if (position == null || from == null || !position.hasContentDimensions) {
      return;
    }
    // Only undo this widget's own move; a page the reader scrolled stays.
    if (position.pixels == _alignedTo) {
      position.jumpTo(
        from.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    }
  }

  void _track(BuildContext? context, int depth, Axis axis) {
    if (context == null || depth != 0 || axis != Axis.vertical) return;
    final ScrollableState? scrollable = Scrollable.maybeOf(context);
    final ScrollPosition? position = scrollable?.position;
    if (position == null || identical(position, _position)) return;
    _scrollable = scrollable;
    _position = position;
    _restoreTo = null;
    // A freshly laid out page has not been seen yet, so it starts aligned
    // whether it enters mid-swipe or becomes current first.
    if (widget.collapsedHeader > 0) _align();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          _track(
            notification.context,
            notification.depth,
            notification.metrics.axis,
          );
          return false;
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            _track(
              notification.context,
              notification.depth,
              notification.metrics.axis,
            );
            if (notification is ScrollStartNotification &&
                notification.dragDetails != null) {
              _restoreTo = null;
            }
            return !widget.current || _offstage;
          },
          child: widget.child,
        ),
      );
}
