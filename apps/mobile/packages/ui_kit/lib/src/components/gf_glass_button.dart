import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../theme/gf_theme.dart';
import '../twemoji/twemoji_text.dart';
import 'gf_motion.dart';
import 'gf_symbol.dart';
import 'surfaces/gf_glass_surface.dart';
import 'surfaces/gf_navigation_surface.dart';

// How far a press swells the glass shell on each side (gel spring).
const double _pressSwell = 3.0;

/// A capsule of floating-layer glass that acts as a button: the compose
/// action, its menu items, and close button.
///
/// Shares the dock's Liquid Glass material ([GfNavigationSurface] ->
/// [GfGlassSurface]) and its tactile gel-spring physics: pressing swells the
/// glass shell by +3dp around steady content that dips subtly, without
/// scheduling any pointer-move repaints (fixing D-03). Without glass (high
/// contrast, reduced motion, accessible navigation, `off`, or Tier C), the
/// surface skips `BackdropFilter` entirely (fixing D-02).
class GfGlassButton extends StatefulWidget {
  const GfGlassButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.tone = GfGlassTone.regular,
    this.tooltip,
    this.autofocus = false,
    this.padding = EdgeInsets.zero,
    this.minSize = const Size.square(56),
    this.enableHaptics = true,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final GfGlassTone tone;

  /// Long-press label and accessibility label of icon-only buttons.
  final String? tooltip;
  final bool autofocus;
  final EdgeInsetsGeometry padding;
  final Size minSize;

  /// Triggers [HapticFeedback.selectionClick] upon activation when enabled.
  final bool enableHaptics;

  @override
  State<GfGlassButton> createState() => _GfGlassButtonState();
}

class _GfGlassButtonState extends State<GfGlassButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press;
  bool _focused = false;
  int _pointers = 0;

  bool get _enabled => widget.onPressed != null;

  @override
  void initState() {
    super.initState();
    _press = AnimationController.unbounded(vsync: this);
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  void _springTo(double target, double stiffness, double dampingRatio) {
    if (GfMotion.reducedOf(context)) {
      _press.value = target;
      return;
    }
    _press
        .animateWith(
          SpringSimulation(
            SpringDescription.withDampingRatio(
              mass: 1,
              stiffness: stiffness,
              ratio: dampingRatio,
            ),
            _press.value,
            target,
            _press.velocity,
          ),
        )
        .then((_) {
          if (mounted) _press.value = target;
        });
  }

  void _down(PointerDownEvent _) {
    if (!_enabled) return;
    _pointers++;
    _springTo(1, 520, 0.62);
  }

  void _up(PointerEvent _) {
    if (_pointers == 0) return;
    _pointers--;
    if (_pointers == 0) _springTo(0, 300, 0.80);
  }

  void _activate() {
    if (!_enabled) return;
    if (widget.enableHaptics) {
      HapticFeedback.selectionClick();
    }
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final bool prominent = widget.tone == GfGlassTone.prominent;
    final bool glass = GfNavigationSurface.usesGlass(context);
    final Color foreground = !_enabled
        ? colors.textDisabled
        : prominent
        ? colors.primaryContent
        : colors.textPrimary;
    final bool round = widget.minSize.width == widget.minSize.height;
    final Widget content = IconTheme.merge(
      data: IconThemeData(color: foreground),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: foreground),
        child: Padding(padding: widget.padding, child: widget.child),
      ),
    );
    Widget button = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: widget.minSize.width,
        minHeight: widget.minSize.height,
      ),
      child: AnimatedBuilder(
        animation: _press,
        builder: (BuildContext context, Widget? child) {
          final double press = _press.value;
          // The swell only paints: layout and hit testing see the rest box.
          final double swell = glass ? press * _pressSwell : 0.0;
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned.fill(
                left: -swell,
                top: -swell,
                right: -swell,
                bottom: -swell,
                child: RepaintBoundary(
                  child: CustomPaint(
                    foregroundPainter: _GlassTouchPainter(
                      colors: colors,
                      prominent: prominent,
                      press: press.clamp(0.0, 1.0),
                      focused: _focused,
                    ),
                    child: GfNavigationSurface(tone: widget.tone),
                  ),
                ),
              ),
              Transform.scale(
                scale: 1 - (round ? 0.06 : 0.03) * press,
                child: child,
              ),
            ],
          );
        },
        child: Opacity(opacity: _enabled ? 1 : 0.6, child: content),
      ),
    );
    button = Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _enabled ? _activate : null,
        child: button,
      ),
    );
    button = FocusableActionDetector(
      enabled: _enabled,
      autofocus: widget.autofocus,
      mouseCursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onShowFocusHighlight: (bool value) => setState(() => _focused = value),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _activate();
            return null;
          },
        ),
      },
      child: button,
    );
    button = Semantics(button: true, enabled: _enabled, child: button);
    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip, child: button);
    }
    return MergeSemantics(child: button);
  }
}

/// Pill-shaped Liquid Glass action button (`regular`, `tinted`, or `clear`)
/// with gel press spring, [HapticFeedback.selectionClick], and orthogonal
/// blur/motion accessibility fallbacks.
class GfGlassPillButton extends StatefulWidget {
  const GfGlassPillButton({
    super.key,
    required this.onPressed,
    this.label,
    this.symbol,
    this.leading,
    this.child,
    this.variant = GfGlassVariant.regular,
    this.clarity,
    this.tier,
    this.tooltip,
    this.autofocus = false,
    this.minHeight = GfControl.touch,
    this.padding = const EdgeInsets.symmetric(
      horizontal: GfSpace.lg,
      vertical: GfSpace.sm,
    ),
    this.enableHaptics = true,
  }) : assert(
         label != null || child != null || symbol != null || leading != null,
         'GfGlassPillButton requires at least a label, symbol, leading, or child.',
       );

  final VoidCallback? onPressed;
  final String? label;
  final String? symbol;
  final Widget? leading;
  final Widget? child;
  final GfGlassVariant variant;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final String? tooltip;
  final bool autofocus;
  final double minHeight;
  final EdgeInsetsGeometry padding;
  final bool enableHaptics;

  @override
  State<GfGlassPillButton> createState() => _GfGlassPillButtonState();
}

class _GfGlassPillButtonState extends State<GfGlassPillButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press;
  bool _focused = false;
  int _pointers = 0;

  bool get _enabled => widget.onPressed != null;

  @override
  void initState() {
    super.initState();
    _press = AnimationController.unbounded(vsync: this);
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  void _springTo(double target, double stiffness, double dampingRatio) {
    if (!GfGlassSurface.usesFluidMotion(context)) {
      _press.value = target;
      return;
    }
    _press
        .animateWith(
          SpringSimulation(
            SpringDescription.withDampingRatio(
              mass: 1,
              stiffness: stiffness,
              ratio: dampingRatio,
            ),
            _press.value,
            target,
            _press.velocity,
          ),
        )
        .then((_) {
          if (mounted) _press.value = target;
        });
  }

  void _down(PointerDownEvent _) {
    if (!_enabled) return;
    _pointers++;
    _springTo(1, 520, 0.62);
  }

  void _up(PointerEvent _) {
    if (_pointers == 0) return;
    _pointers--;
    if (_pointers == 0) _springTo(0, 300, 0.80);
  }

  void _activate() {
    if (!_enabled) return;
    if (widget.enableHaptics) {
      HapticFeedback.selectionClick();
    }
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfGlassThemeExtension glassTheme = GfTheme.glassOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    // Muting an already translucent label twice on an active tint makes
    // disabled actions look actionable but leaves the title unreadable.
    final variant = _enabled ? widget.variant : GfGlassVariant.regular;
    final clarity = _enabled ? widget.clarity : GfGlassClarity.off;
    final bool fluid = GfGlassSurface.usesFluidMotion(context);
    final bool optical = GfGlassSurface.usesOpticalBlur(
      context,
      clarity: clarity,
      tier: widget.tier,
    );
    final foreground = _enabled
        ? glassTheme.resolveForeground(variant, colors)
        : colors.textSecondary;

    final Widget innerBody =
        widget.child ??
        Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (widget.leading != null) ...<Widget>[
              widget.leading!,
              if (widget.label != null) const SizedBox(width: GfSpace.xs),
            ] else if (widget.symbol != null) ...<Widget>[
              GfSymbol(widget.symbol!, size: GfIconSize.md, color: foreground),
              if (widget.label != null) const SizedBox(width: GfSpace.xs),
            ],
            if (widget.label != null)
              Flexible(
                child: GfText(
                  widget.label!,
                  textAlign: TextAlign.center,
                  style: typography.bodyStrong.copyWith(
                    fontSize: 15,
                    height: 20 / 15,
                    color: foreground,
                  ),
                ),
              ),
          ],
        );

    final Widget content = IconTheme.merge(
      data: IconThemeData(color: foreground, size: GfIconSize.md),
      child: DefaultTextStyle.merge(
        style: typography.bodyStrong.copyWith(
          fontSize: 15,
          height: 20 / 15,
          color: foreground,
        ),
        child: Padding(padding: widget.padding, child: innerBody),
      ),
    );

    final double minH = math.max(GfControl.touch, widget.minHeight);

    Widget button = ConstrainedBox(
      constraints: BoxConstraints(minWidth: minH, minHeight: minH),
      child: AnimatedBuilder(
        animation: _press,
        builder: (BuildContext context, Widget? child) {
          final double press = _press.value;
          final double swell = (fluid && optical) ? press * _pressSwell : 0.0;
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: <Widget>[
              Positioned.fill(
                left: -swell,
                top: -swell,
                right: -swell,
                bottom: -swell,
                child: RepaintBoundary(
                  child: CustomPaint(
                    foregroundPainter: _GlassTouchPainter(
                      colors: colors,
                      prominent: variant == GfGlassVariant.tinted,
                      press: press.clamp(0.0, 1.0),
                      focused: _focused,
                    ),
                    child: GfGlassSurface(
                      variant: variant,
                      shape: GfGlassShape.capsule,
                      clarity: clarity,
                      tier: widget.tier,
                      elevation: _enabled && variant != GfGlassVariant.clear,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              Transform.scale(
                scale: fluid ? 1.0 - 0.03 * press : 1.0,
                child: child,
              ),
            ],
          );
        },
        child: content,
      ),
    );

    button = Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _enabled ? _activate : null,
        child: button,
      ),
    );
    button = FocusableActionDetector(
      enabled: _enabled,
      autofocus: widget.autofocus,
      mouseCursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onShowFocusHighlight: (bool value) => setState(() => _focused = value),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _activate();
            return null;
          },
        ),
      },
      child: button,
    );
    button = Semantics(button: true, enabled: _enabled, child: button);
    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip, child: button);
    }
    return MergeSemantics(child: button);
  }
}

/// Paints the press tint overlay and keyboard focus ring with zero dead
/// pointer-move repaint listeners (fixing D-03).
class _GlassTouchPainter extends CustomPainter {
  const _GlassTouchPainter({
    required this.colors,
    required this.prominent,
    required this.press,
    required this.focused,
  });

  final GfColors colors;
  final bool prominent;
  final double press;
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) {
    if (!focused && press <= 0) return;
    final Rect bounds = Offset.zero & size;
    final RRect capsule = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(size.shortestSide / 2),
    );
    if (focused) {
      canvas.drawRRect(
        capsule.inflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = colors.primary,
      );
    }
    if (press > 0) {
      canvas.drawRRect(
        capsule,
        Paint()
          ..color = (prominent ? Colors.black : colors.baseContent).withValues(
            alpha: (colors.isDark ? 0.12 : 0.08) * press,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_GlassTouchPainter oldDelegate) =>
      oldDelegate.colors != colors ||
      oldDelegate.prominent != prominent ||
      oldDelegate.press != press ||
      oldDelegate.focused != focused;
}
