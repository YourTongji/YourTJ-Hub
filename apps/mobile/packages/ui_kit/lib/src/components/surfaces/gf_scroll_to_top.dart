import 'package:flutter/material.dart';

import '../../theme/gf_theme.dart';
import '../gf_motion.dart';
import '../gf_symbol.dart';

/// External handle for a [GfScrollToTop] surface.
///
/// It lets a navigation shell implement the familiar "tap the active tab to
/// return to the beginning" behaviour without owning the page's scroll view.
class GfScrollToTopController extends ChangeNotifier {
  Future<void> Function()? _scrollToTop;
  Object? _attachment;
  ScrollController? _scrollController;
  bool _disposed = false;

  bool get isAttached => _scrollToTop != null;
  ScrollController? get scrollController => _scrollController;

  Future<void> scrollToTop() async {
    await _scrollToTop?.call();
  }

  void _attach(
    Object attachment,
    ScrollController scrollController,
    Future<void> Function() callback,
  ) {
    _attachment = attachment;
    _scrollController = scrollController;
    _scrollToTop = callback;
    _scheduleNotification();
  }

  void _detach(Object attachment) {
    if (!identical(_attachment, attachment)) return;
    _attachment = null;
    _scrollController = null;
    _scrollToTop = null;
    _scheduleNotification();
  }

  void _scheduleNotification() {
    if (_disposed || !hasListeners) return;
    // Attach/detach runs while a descendant is mounting or unmounting. Defer
    // AnimatedBuilder updates until the current tree mutation has completed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

typedef GfScrollViewBuilder =
    Widget Function(BuildContext context, ScrollController controller);

/// Owns a page scroll controller and reveals a quiet return-to-top action.
///
/// The button only appears after [threshold], never changes scroll position
/// without an explicit user action, and avoids animated motion when the
/// platform requests reduced motion.
class GfScrollToTop extends StatefulWidget {
  const GfScrollToTop({
    super.key,
    required this.builder,
    required this.semanticLabel,
    this.controller,
    this.showButton = true,
    this.threshold = 300,
    this.bottomInset = 16,
    this.rightInset = 16,
  });

  final GfScrollViewBuilder builder;
  final GfScrollToTopController? controller;
  final bool showButton;
  final double threshold;
  final double bottomInset;
  final double rightInset;
  final String semanticLabel;

  @override
  State<GfScrollToTop> createState() => _GfScrollToTopState();
}

class _GfScrollToTopState extends State<GfScrollToTop> {
  final Object _attachment = Object();
  late final ScrollController _scrollController;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController()..addListener(_handleScroll);
    widget.controller?._attach(_attachment, _scrollController, _scrollToTop);
  }

  @override
  void didUpdateWidget(covariant GfScrollToTop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(_attachment);
      widget.controller?._attach(_attachment, _scrollController, _scrollToTop);
    }
    if (!widget.showButton && _visible) {
      _visible = false;
    }
  }

  @override
  void dispose() {
    widget.controller?._detach(_attachment);
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final bool visible =
        widget.showButton && _scrollController.offset > widget.threshold;
    if (visible != _visible && mounted) {
      setState(() => _visible = visible);
    }
  }

  Future<void> _scrollToTop() async {
    if (!_scrollController.hasClients) return;
    final double top = _scrollController.position.minScrollExtent;
    await GfMotion.scrollTo(context, _scrollController, top);
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.builder(context, _scrollController),
        Positioned(
          right: widget.rightInset,
          bottom: widget.bottomInset,
          child: AnimatedSwitcher(
            duration: GfMotion.duration(context, GfMotion.selection),
            switchInCurve: GfMotion.enterCurve,
            switchOutCurve: GfMotion.enterCurve,
            transitionBuilder: (Widget child, Animation<double> animation) {
              return FadeTransition(opacity: animation, child: child);
            },
            child: !_visible
                ? const SizedBox.shrink(key: ValueKey<String>('hidden'))
                : DecoratedBox(
                    key: const ValueKey<String>('visible'),
                    decoration: BoxDecoration(
                      color: colors.surfaceRaised,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.separator,
                        width: gfHairline(context),
                      ),
                      boxShadow: colors.elevation(GfElevation.mid),
                    ),
                    child: IconButton(
                      onPressed: _scrollToTop,
                      tooltip: widget.semanticLabel,
                      icon: GfSymbol(
                        'arrow-up',
                        size: 21,
                        color: colors.primary,
                      ),
                      iconSize: 21,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 44,
                        height: 44,
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
