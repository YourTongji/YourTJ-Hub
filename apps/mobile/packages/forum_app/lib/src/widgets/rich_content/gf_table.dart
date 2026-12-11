import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

/// Horizontal scroll gesture conflict guard for wide rich-content blocks
/// (tables, code blocks, wide math) inside split panes, swipeable tabs, and
/// iOS edge back-swipe routes.
///
/// Claims horizontal drags eagerly whenever the nested horizontal scroll view
/// can move in the drag direction — including dragging rightward while scrolled
/// past the leading edge (`pixels > 0`) — and yields cleanly to outer
/// navigation/back-swipe gestures ONLY when content does not overflow or is
/// already resting at the leading edge (`pixels <= minScrollExtent`) while the
/// user pulls toward the trailing side (rightward in LTR).
class GfHorizontalScrollGestureGuard extends StatefulWidget {
  const GfHorizontalScrollGestureGuard({
    super.key,
    required this.child,
    this.scrollViewKey,
  });

  final Widget child;
  final Key? scrollViewKey;

  @override
  State<GfHorizontalScrollGestureGuard> createState() =>
      _GfHorizontalScrollGestureGuardState();
}

class _GfHorizontalScrollGestureGuardState
    extends State<GfHorizontalScrollGestureGuard> {
  final GlobalKey _hostKey = GlobalKey();
  ScrollPosition? _cachedPosition;
  Drag? _activeDrag;
  ScrollHoldController? _activeHold;

  ScrollPosition? _resolvePosition() {
    if (_cachedPosition != null && _cachedPosition!.hasPixels) {
      try {
        // Verify the position is still attached to a mounted context.
        final ScrollContext ctx = _cachedPosition!.context;
        if (ctx is State && (ctx as State).mounted) {
          return _cachedPosition;
        }
      } catch (_) {
        _cachedPosition = null;
      }
    }
    final BuildContext? root = _hostKey.currentContext;
    if (root == null) return null;
    ScrollPosition? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is ScrollableState) {
        final ScrollableState scrollable = element.state as ScrollableState;
        if (scrollable.widget.axis == Axis.horizontal) {
          found = scrollable.position;
          return;
        }
      }
      element.visitChildren(visit);
    }

    (root as Element).visitChildren(visit);
    _cachedPosition = found;
    return found;
  }

  bool _shouldClaimHorizontalDrag(double dx, TextDirection direction) {
    final ScrollPosition? position = _resolvePosition();
    if (position == null || !position.hasContentDimensions) return false;
    if (position.maxScrollExtent <= position.minScrollExtent + 0.5) {
      return false;
    }
    final bool pullingPastLeading = direction == TextDirection.rtl
        ? dx < 0 && position.pixels <= position.minScrollExtent + 0.5
        : dx > 0 && position.pixels <= position.minScrollExtent + 0.5;
    if (pullingPastLeading) return false;
    return true;
  }

  void _handleDragDown(DragDownDetails details) {
    final ScrollPosition? position = _resolvePosition();
    if (position == null) return;
    _activeHold = position.hold(_disposeHold);
  }

  void _handleDragStart(DragStartDetails details) {
    final ScrollPosition? position = _resolvePosition();
    if (position == null) return;
    _activeDrag = position.drag(details, _disposeDrag);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _activeDrag?.update(details);
  }

  void _handleDragEnd(DragEndDetails details) {
    _activeDrag?.end(details);
  }

  void _handleDragCancel() {
    _activeHold?.cancel();
    _activeDrag?.cancel();
  }

  void _disposeHold() {
    _activeHold = null;
  }

  void _disposeDrag() {
    _activeDrag = null;
  }

  @override
  void dispose() {
    _activeHold?.cancel();
    _activeDrag?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextDirection direction = Directionality.of(context);
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification notification) {
        if (notification.metrics.axis == Axis.horizontal) {
          _resolvePosition();
        }
        return false;
      },
      child: RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        gestures: <Type, GestureRecognizerFactory>{
          _BoundaryGuardedHorizontalDragRecognizer:
              GestureRecognizerFactoryWithHandlers<
                _BoundaryGuardedHorizontalDragRecognizer
              >(
                () => _BoundaryGuardedHorizontalDragRecognizer(
                  debugOwner: this,
                  shouldClaim: (double dx) =>
                      _shouldClaimHorizontalDrag(dx, direction),
                ),
                (_BoundaryGuardedHorizontalDragRecognizer instance) {
                  instance.shouldClaim = (double dx) =>
                      _shouldClaimHorizontalDrag(dx, direction);
                  instance
                    ..onDown = _handleDragDown
                    ..onStart = _handleDragStart
                    ..onUpdate = _handleDragUpdate
                    ..onEnd = _handleDragEnd
                    ..onCancel = _handleDragCancel;
                },
              ),
        },
        child: KeyedSubtree(
          key: _hostKey,
          child: ScrollConfiguration(
            behavior: _GuardDrivenScrollBehavior(
              ScrollConfiguration.of(context),
            ),
            child: GfHorizontalScrollView(
              scrollViewKey: widget.scrollViewKey,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class _GuardDrivenScrollBehavior extends ScrollBehavior {
  const _GuardDrivenScrollBehavior(this.delegate);

  final ScrollBehavior delegate;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const _GuardDrivenScrollPhysics();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => delegate.buildScrollbar(context, child, details);

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => delegate.buildOverscrollIndicator(context, child, details);
}

/// Clamping physics with `allowUserScrolling == false` so the inner
/// [SingleChildScrollView] does not register a duplicate competing horizontal
/// drag recognizer while still honoring [ScrollPosition.drag] and fling
/// deceleration driven by [GfHorizontalScrollGestureGuard].
class _GuardDrivenScrollPhysics extends ClampingScrollPhysics {
  const _GuardDrivenScrollPhysics({super.parent});

  @override
  _GuardDrivenScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      _GuardDrivenScrollPhysics(parent: buildParent(ancestor));

  @override
  bool get allowUserScrolling => false;
}

/// Custom [HorizontalDragGestureRecognizer] that eagerly claims the gesture
/// arena when horizontal scroll is available in the drag direction, and
/// rejects immediately at the leading boundary so outer back-swipe / split-pane
/// gestures can proceed without fighting wide content.
class _BoundaryGuardedHorizontalDragRecognizer
    extends HorizontalDragGestureRecognizer {
  _BoundaryGuardedHorizontalDragRecognizer({
    super.debugOwner,
    required this.shouldClaim,
  });

  bool Function(double dx) shouldClaim;
  final Map<int, Offset> _pointerDownPositions = <int, Offset>{};
  bool _decided = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _decided = false;
    _pointerDownPositions[event.pointer] = event.position;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (!_decided && event is PointerMoveEvent) {
      final Offset? start = _pointerDownPositions[event.pointer];
      if (start != null) {
        final Offset delta = event.position - start;
        final double absDx = delta.dx.abs();
        final double absDy = delta.dy.abs();
        if (absDx >= 4.0 && absDx > absDy) {
          _decided = true;
          if (shouldClaim(delta.dx)) {
            resolve(GestureDisposition.accepted);
          } else {
            resolve(GestureDisposition.rejected);
            return;
          }
        }
      }
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pointerDownPositions.remove(event.pointer);
      _decided = false;
    }
    super.handleEvent(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointerDownPositions.clear();
    _decided = false;
    super.didStopTrackingLastPointer(pointer);
  }
}

/// Table viewport for the Markdown renderer.
///
/// A table keeps its natural (intrinsic) column widths and scrolls inside its
/// own region, so a wide table never widens the page. Narrow tables still fill
/// the content width. Scrolling lives here — not on the page — and is guarded
/// by [GfHorizontalScrollGestureGuard] so dragging a wide table never
/// accidentally triggers split-pane or back-swipe navigation gestures.
class GfTableViewport extends StatelessWidget {
  const GfTableViewport({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) =>
        constraints.maxWidth.isFinite
        ? GfHorizontalScrollGestureGuard(
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: child,
            ),
          )
        // Unbounded width means an ancestor already scrolls horizontally;
        // there is nothing to size against, so the table passes through.
        : child,
  );
}

/// Formats a [Color] as CSS (`#rrggbb` / `#rrggbbaa`).
///
/// flutter_widget_from_html follows CSS4 for 8-digit hex values, so the alpha
/// channel must come last — an `#aarrggbb` string shifts every channel.
String gfCssColor(Color color) {
  final int value = color.toARGB32();
  final int alpha = (value >> 24) & 0xFF;
  final String rgb = (value & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
  return alpha == 0xFF
      ? '#$rgb'
      : '#$rgb${alpha.toRadixString(16).padLeft(2, '0')}';
}

/// Shared styles for a server-rendered `<table>`.
///
/// `max-width: 100%` is load-bearing: flutter_widget_from_html only wraps a
/// table in its own horizontal scroll view when the resolved max width is
/// finite (`tag_table.dart`), which is exactly the "wide table scrolls in
/// place, page stays fixed" behaviour the rich-content policy requires.
Map<String, String> gfHtmlTableStyles({
  required GfRichContentTypography profile,
  required GfColors colors,
  required GfBorders borders,
}) => <String, String>{
  'max-width': '100%',
  'border-collapse': 'collapse',
  'border': '${borders.width}px solid ${gfCssColor(colors.line)}',
  'margin': '${profile.blockSpacing}px 0',
};

/// Shared styles for server-rendered `<th>` / `<td>`.
///
/// Alignment is intentionally left alone: goldmark emits GFM alignment as an
/// inline `text-align` style, which the HTML renderer already honours.
Map<String, String> gfHtmlTableCellStyles({
  required GfRichContentTypography profile,
  required GfColors colors,
  required GfBorders borders,
  required bool header,
}) {
  final EdgeInsets padding = profile.tableCellPadding;
  return <String, String>{
    'padding':
        '${padding.top}px ${padding.right}px '
        '${padding.bottom}px ${padding.left}px',
    'border': '${borders.width}px solid ${gfCssColor(colors.line)}',
    'color': gfCssColor(colors.baseContent),
    'font-size':
        '${header ? profile.tableHeader.fontSize : profile.tableBody.fontSize}px',
    'font-weight': header ? '600' : '400',
    'background-color': header
        ? gfCssColor(colors.base200)
        : gfCssColor(colors.base100),
  };
}
