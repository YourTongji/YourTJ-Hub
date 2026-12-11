import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../layout/foldable_layout_metrics.dart';
import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_motion.dart';
import '../gf_symbol.dart';
import 'gf_glass_group.dart';
import 'gf_glass_surface.dart';
import 'gf_overlay_positioning.dart';

final Expando<_ToastEntry> _activeToasts = Expando<_ToastEntry>();

/// Placement anchor for [showGfToast].
enum GfToastPosition {
  /// Floats below the top safe area / Dynamic Island while clearing Duo's
  /// top-right radial status HUD.
  top,

  /// Floats above the bottom safe area / dock / software keyboard.
  bottom,
}

class _ToastMessage {
  const _ToastMessage(
    this.text, {
    required this.error,
    this.tone,
    this.duration,
    this.position = GfToastPosition.top,
    this.clarity,
    this.tier,
  });

  final String text;
  final bool error;
  final GfTone? tone;
  final Duration? duration;
  final GfToastPosition position;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
}

class _ToastEntry {
  _ToastEntry(_ToastMessage message) : message = ValueNotifier(message);
  final ValueNotifier<_ToastMessage> message;
  late final OverlayEntry entry;
}

/// Floating Liquid Glass toast capsule ([GfGlassSurface.regular], full capsule
/// geometry, OLED smoked lift + Fresnel rim, semantic icon + dismiss control).
class GfToast extends StatelessWidget {
  const GfToast({
    super.key,
    required this.message,
    this.error = false,
    this.tone,
    this.onDismiss,
    this.clarity,
    this.tier,
  });

  final String message;
  final bool error;
  final GfTone? tone;
  final VoidCallback? onDismiss;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTone resolvedTone =
        tone ?? (error ? GfTone.error : GfTone.success);
    final Color accent = colors.tone(resolvedTone);
    final String symbol = switch (resolvedTone) {
      GfTone.error => 'circle-alert',
      GfTone.warning => 'triangle-alert',
      GfTone.info || GfTone.primary || GfTone.neutral => 'info',
      GfTone.success => 'circle-check',
    };

    return GfGlassGroup(
      isolated: true,
      clarity: clarity,
      tier: tier,
      child: GfGlassSurface.regular(
        shape: GfGlassShape.capsule,
        elevation: true,
        clarity: clarity,
        tier: tier,
        child: Material(
          type: MaterialType.transparency,
          child: Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(
                left: GfSpace.lg,
                top: 4,
                bottom: 4,
                right: 4,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  GfSymbol(symbol, color: accent, size: GfIconSize.md),
                  const SizedBox(width: 10),
                  Flexible(
                    child: GfText(
                      message,
                      style: GfTheme.typographyOf(context).subhead.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (onDismiss != null)
                    IconButton(
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).closeButtonTooltip,
                      onPressed: onDismiss,
                      icon: GfSymbol(
                        'x',
                        size: GfIconSize.sm,
                        color: colors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One live Liquid Glass feedback capsule per overlay. Replacements reuse the
/// same route-free host; closing finishes its exit before removal. A new
/// message cancels closing and announces updates when assistive navigation is
/// enabled.
void showGfToast(
  BuildContext context,
  String message, {
  bool error = false,
  GfTone? tone,
  Duration? duration,
  GfToastPosition position = GfToastPosition.top,
  GfGlassClarity? clarity,
  GfOpticalTier? tier,
}) {
  final OverlayState overlay = Overlay.of(context, rootOverlay: true);
  final _ToastMessage next = _ToastMessage(
    message,
    error: error,
    tone: tone,
    duration: duration,
    position: position,
    clarity: clarity,
    tier: tier,
  );
  _announceIfAccessible(context, message);

  final _ToastEntry? previous = _activeToasts[overlay];
  if (previous != null) {
    previous.message.value = next;
    return;
  }
  final _ToastEntry handle = _ToastEntry(next);
  final CapturedThemes themes = InheritedTheme.capture(
    from: context,
    to: overlay.context,
  );

  void remove(_ToastMessage expected) {
    if (_activeToasts[overlay] != handle || handle.message.value != expected) {
      return;
    }
    _activeToasts[overlay] = null;
    handle.entry.remove();
    handle.entry.dispose();
    handle.message.dispose();
  }

  handle.entry = OverlayEntry(
    builder: (_) => themes.wrap(
      ValueListenableBuilder<_ToastMessage>(
        valueListenable: handle.message,
        builder: (_, _ToastMessage current, _) =>
            _FeedbackBanner(message: current, onDismiss: remove),
      ),
    ),
  );
  _activeToasts[overlay] = handle;
  overlay.insert(handle.entry);
}

void _announceIfAccessible(BuildContext context, String message) {
  if (!MediaQuery.accessibleNavigationOf(context)) return;
  final TextDirection direction =
      Directionality.maybeOf(context) ?? TextDirection.ltr;
  try {
    final view = View.maybeOf(context);
    if (view != null) {
      unawaited(SemanticsService.sendAnnouncement(view, message, direction));
    }
  } catch (_) {
    // Ignore announcement failures in headless/test hosts.
  }
}

class _FeedbackBanner extends StatefulWidget {
  const _FeedbackBanner({required this.message, required this.onDismiss});
  final _ToastMessage message;
  final ValueChanged<_ToastMessage> onDismiss;

  @override
  State<_FeedbackBanner> createState() => _FeedbackBannerState();
}

class _FeedbackBannerState extends State<_FeedbackBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _timer;
  bool _started = false;
  bool _closing = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: GfMotion.layout,
      reverseDuration: GfMotion.selection,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _restart();
    }
    if (GfMotion.reducedOf(context)) {
      _controller.value = _closing ? 0 : 1;
      if (_closing) {
        final int generation = _generation;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _closing && generation == _generation) {
            widget.onDismiss(widget.message);
          }
        });
      }
    }
  }

  @override
  void didUpdateWidget(_FeedbackBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message) _restart();
  }

  void _restart() {
    _generation++;
    _closing = false;
    _timer?.cancel();
    final Duration ttl =
        widget.message.duration ??
        Duration(seconds: widget.message.error ? 7 : 4);
    _timer = Timer(ttl, _dismiss);
    if (GfMotion.reducedOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  Future<void> _dismiss() async {
    if (_closing) return;
    _timer?.cancel();
    final int generation = _generation;
    setState(() => _closing = true);
    if (!GfMotion.reducedOf(context)) {
      try {
        await _controller.reverse().orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (mounted && generation == _generation) widget.onDismiss(widget.message);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final FoldableLayoutMetrics metrics = FoldableLayoutMetrics.of(context);
    final bool isBottom = widget.message.position == GfToastPosition.bottom;

    // Clear top-right Duo radial HUD & active vertical hinges cleanly.
    final double hudRightClearance = !isBottom &&
            metrics.radialHudTopRightInset > 0
        ? math.max(12.0, metrics.radialHudTopRightInset + 8.0)
        : 12.0;

    final Rect safeRect = metrics.hasVerticalHinge
        ? GfOverlayAnchorGeometry.solveModalSafeRect(
            viewportSize: media.size,
            safeArea: media.viewPadding,
            viewInsets: isBottom ? media.viewInsets : EdgeInsets.zero,
            hingeRect: metrics.hingeRect,
            margin: 12,
          )
        : Rect.fromLTRB(
            math.max(12.0, media.padding.left + 12.0),
            math.max(8.0, media.padding.top + 8.0),
            math.max(
              13.0,
              media.size.width - math.max(media.padding.right + 12.0, hudRightClearance),
            ),
            math.max(
              9.0,
              media.size.height -
                  math.max(media.padding.bottom, media.viewInsets.bottom) -
                  12.0,
            ),
          );

    final double leftPad = safeRect.left;
    final double rightPad = math.max(12.0, media.size.width - safeRect.right);
    final double topPad = isBottom ? 0.0 : safeRect.top;
    final double bottomPad = isBottom
        ? math.max(16.0, media.size.height - safeRect.bottom)
        : 0.0;

    return Positioned(
      top: isBottom ? null : 0,
      bottom: isBottom ? 0 : null,
      left: 0,
      right: 0,
      child: Padding(
        padding: EdgeInsets.fromLTRB(leftPad, topPad, rightPad, bottomPad),
        child: Align(
          alignment: isBottom ? Alignment.bottomCenter : Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.min(560.0, math.max(120.0, safeRect.width)),
            ),
            child: IgnorePointer(
              ignoring: _closing,
              child: GfFadeTransition(
                animation: _controller,
                offset: Offset(0, isBottom ? GfMotion.rise : -GfMotion.rise),
                child: AnimatedSwitcher(
                  duration: GfMotion.duration(context, GfMotion.content),
                  switchInCurve: GfMotion.enterCurve,
                  switchOutCurve: GfMotion.enterCurve,
                  layoutBuilder: (Widget? current, List<Widget> previous) =>
                      Stack(
                        alignment: isBottom
                            ? Alignment.bottomCenter
                            : Alignment.topCenter,
                        children: <Widget>[
                          for (final Widget child in previous)
                            ExcludeSemantics(
                              child: IgnorePointer(child: child),
                            ),
                          ?current,
                        ],
                      ),
                  child: GfToast(
                    key: ObjectKey(widget.message),
                    message: widget.message.text,
                    error: widget.message.error,
                    tone: widget.message.tone,
                    clarity: widget.message.clarity,
                    tier: widget.message.tier,
                    onDismiss: _dismiss,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
