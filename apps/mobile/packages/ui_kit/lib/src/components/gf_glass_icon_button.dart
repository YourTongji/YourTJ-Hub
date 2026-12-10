import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../theme/gf_theme.dart';
import 'gf_icon_button.dart';
import 'surfaces/gf_glass_surface.dart';

const double _orbPressSwell = 3.0;

/// Circular Liquid Glass icon action orb (`<`, `+`, `...`, Search, Close)
/// with minimum 44×44dp touch target, gel press spring physics, and
/// [HapticFeedback.selectionClick].
///
/// Defaults to [GfGlassVariant.clear] (protective dark scrim + white glyph)
/// for full backward compatibility with cover-image and lightbox call sites;
/// use [GfGlassIconButton.regular] for floating navbar/toolbar orbs and
/// [GfGlassIconButton.tinted] for circular primary CTAs.
class GfGlassIconButton extends StatefulWidget {
  const GfGlassIconButton({
    super.key,
    required this.symbol,
    required this.tooltip,
    required this.onPressed,
    this.onLongPress,
    this.size = 44,
    this.iconSize = GfIconSize.md,
    this.variant = GfGlassVariant.clear,
    this.clarity,
    this.tier,
    this.color,
    this.elevation,
    this.enableHaptics = true,
  }) : assert(size > 0 && size < double.infinity);

  /// Floating navigation/toolbar glass orb (`regular` Liquid Glass + theme
  /// foreground).
  const GfGlassIconButton.regular({
    super.key,
    required this.symbol,
    required this.tooltip,
    required this.onPressed,
    this.onLongPress,
    this.size = 44,
    this.iconSize = GfIconSize.md,
    this.clarity,
    this.tier,
    this.color,
    this.elevation = true,
    this.enableHaptics = true,
  }) : variant = GfGlassVariant.regular,
       assert(size > 0 && size < double.infinity);

  /// Clear media-overlay glass orb (`clear` protective scrim + white glyph).
  const GfGlassIconButton.clear({
    super.key,
    required this.symbol,
    required this.tooltip,
    required this.onPressed,
    this.onLongPress,
    this.size = 44,
    this.iconSize = GfIconSize.md,
    this.clarity,
    this.tier,
    this.color,
    this.elevation = false,
    this.enableHaptics = true,
  }) : variant = GfGlassVariant.clear,
       assert(size > 0 && size < double.infinity);

  /// Brand-tinted primary CTA circular orb (`tinted` glass + primaryContent).
  const GfGlassIconButton.tinted({
    super.key,
    required this.symbol,
    required this.tooltip,
    required this.onPressed,
    this.onLongPress,
    this.size = 44,
    this.iconSize = GfIconSize.md,
    this.clarity,
    this.tier,
    this.color,
    this.elevation = true,
    this.enableHaptics = true,
  }) : variant = GfGlassVariant.tinted,
       assert(size > 0 && size < double.infinity);

  final String symbol;
  final String tooltip;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final double size;
  final double iconSize;
  final GfGlassVariant variant;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final Color? color;
  final bool? elevation;
  final bool enableHaptics;

  @override
  State<GfGlassIconButton> createState() => _GfGlassIconButtonState();
}

class _GfGlassIconButtonState extends State<GfGlassIconButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press;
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

  void _handlePressed() {
    if (widget.enableHaptics) {
      HapticFeedback.selectionClick();
    }
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfGlassThemeExtension glassTheme = GfTheme.glassOf(context);
    final bool fluid = GfGlassSurface.usesFluidMotion(context);
    final double dim = math.max(GfControl.touch, widget.size);
    final Color glyphColor =
        widget.color ?? glassTheme.resolveForeground(widget.variant, colors);

    final Widget iconButton = GfIconButton(
      symbol: widget.symbol,
      tooltip: widget.tooltip,
      onPressed: _enabled ? _handlePressed : null,
      onLongPress: _enabled ? widget.onLongPress : null,
      size: dim,
      iconSize: widget.iconSize,
      color: glyphColor,
    );

    return Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: SizedBox.square(
        dimension: dim,
        child: AnimatedBuilder(
          animation: _press,
          builder: (BuildContext context, Widget? child) {
            final double p = _press.value;
            final double swell = fluid ? p * _orbPressSwell : 0.0;
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned.fill(
                  left: -swell,
                  top: -swell,
                  right: -swell,
                  bottom: -swell,
                  child: GfGlassSurface(
                    variant: widget.variant,
                    shape: GfGlassShape.circle,
                    clarity: widget.clarity,
                    tier: widget.tier,
                    elevation:
                        widget.elevation ??
                        widget.variant != GfGlassVariant.clear,
                    child: const SizedBox.expand(),
                  ),
                ),
                Transform.scale(
                  scale: fluid ? 1.0 - 0.06 * p : 1.0,
                  child: child,
                ),
              ],
            );
          },
          child: iconButton,
        ),
      ),
    );
  }
}

/// Groups 2–3 adjacent icon actions inside one shared capsule [GfGlassSurface]
/// so sibling toolbar controls share a single glass container without visual
/// fragmentation or redundant `BackdropFilter`s.
class GfGlassIconButtonGroup extends StatelessWidget {
  const GfGlassIconButtonGroup({
    super.key,
    required this.children,
    this.axis = Axis.horizontal,
    this.variant = GfGlassVariant.regular,
    this.clarity,
    this.tier,
    this.padding = const EdgeInsets.all(2),
    this.spacing = 2,
  });

  final List<Widget> children;
  final Axis axis;
  final GfGlassVariant variant;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final EdgeInsetsGeometry padding;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final List<Widget> spaced = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      if (i > 0 && spacing > 0) {
        spaced.add(
          axis == Axis.horizontal
              ? SizedBox(width: spacing)
              : SizedBox(height: spacing),
        );
      }
      spaced.add(children[i]);
    }
    return GfGlassSurface(
      variant: variant,
      shape: GfGlassShape.capsule,
      clarity: clarity,
      tier: tier,
      padding: padding,
      child: axis == Axis.horizontal
          ? Row(mainAxisSize: MainAxisSize.min, children: spaced)
          : Column(mainAxisSize: MainAxisSize.min, children: spaced),
    );
  }
}
