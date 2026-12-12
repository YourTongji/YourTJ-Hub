import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../theme/gf_theme.dart';
import '../twemoji/twemoji_text.dart';
import 'gf_symbol.dart';
import 'surfaces/gf_glass_lens.dart';
import 'surfaces/gf_glass_surface.dart';

/// Descriptor for one option inside [GfGlassSegmentedControl].
@immutable
class GfGlassSegment<T> {
  const GfGlassSegment({
    required this.value,
    required this.label,
    this.symbol,
  });

  final T value;
  final String label;
  final String? symbol;
}

/// Floating Liquid Glass segmented control combining a single capsule
/// [GfGlassSurface] track with an interactive spring-driven [GfGlassLens]
/// active indicator and [HapticFeedback.selectionClick].
///
/// Respects Zero Glass-on-Glass: the outer track holds the sole backdrop filter
/// while [GfGlassLens] paints a concentric luminous pill inside with zero
/// nested blur passes.
class GfGlassSegmentedControl<T> extends StatefulWidget {
  const GfGlassSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelected,
    this.clarity,
    this.tier,
    this.expanded = true,
    this.minHeight = GfControl.touch,
    this.enableHaptics = true,
    this.labelPadding = GfSpace.md,
  }) : assert(segments.length >= 2, 'GfGlassSegmentedControl needs >= 2 items');

  final List<GfGlassSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onSelected;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final bool expanded;
  final double minHeight;
  final bool enableHaptics;

  /// Horizontal inset inside each segment, independent of its touch target.
  final double labelPadding;

  @override
  State<GfGlassSegmentedControl<T>> createState() =>
      _GfGlassSegmentedControlState<T>();
}

class _GfGlassSegmentedControlState<T> extends State<GfGlassSegmentedControl<T>>
    with TickerProviderStateMixin {
  static const double _trackInset = 4.0;

  late final AnimationController _position;
  late final AnimationController _lift;

  @override
  void initState() {
    super.initState();
    _position = AnimationController.unbounded(
      vsync: this,
      value: _selectedIndex.toDouble(),
    );
    _lift = AnimationController.unbounded(vsync: this, value: 0.0);
  }

  int get _selectedIndex {
    final int idx = widget.segments.indexWhere(
      (GfGlassSegment<T> s) => s.value == widget.selected,
    );
    return idx < 0 ? 0 : idx;
  }

  @override
  void didUpdateWidget(GfGlassSegmentedControl<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final double target = _selectedIndex.toDouble();
    if ((_position.value - target).abs() > 0.001) {
      _springPosition(target);
    }
  }

  void _springPosition(double target) {
    if (!GfGlassSurface.usesFluidMotion(context)) {
      _position.value = target;
      return;
    }
    _position
        .animateWith(
          SpringSimulation(
            SpringDescription.withDampingRatio(
              mass: 1,
              stiffness: 280,
              ratio: 0.78,
            ),
            _position.value,
            target,
            _position.velocity,
          ),
        )
        .then((_) {
          if (mounted) _position.value = target;
        });
  }

  void _springLift(double target) {
    if (!GfGlassSurface.usesFluidMotion(context)) {
      _lift.value = target;
      return;
    }
    _lift
        .animateWith(
          SpringSimulation(
            SpringDescription.withDampingRatio(
              mass: 1,
              stiffness: target > 0.5 ? 520 : 300,
              ratio: target > 0.5 ? 0.62 : 0.80,
            ),
            _lift.value,
            target,
            _lift.velocity,
          ),
        )
        .then((_) {
          if (mounted) _lift.value = target;
        });
  }

  void _select(T value) {
    if (value == widget.selected) return;
    if (widget.enableHaptics) {
      HapticFeedback.selectionClick();
    }
    widget.onSelected(value);
  }

  @override
  void dispose() {
    _position.dispose();
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final int count = widget.segments.length;
    final double targetHeight = math.max(GfControl.touch, widget.minHeight);

    return GfGlassSurface(
      variant: GfGlassVariant.regular,
      shape: GfGlassShape.capsule,
      clarity: widget.clarity,
      tier: widget.tier,
      padding: const EdgeInsets.all(_trackInset),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final bool stretch = widget.expanded && constraints.hasBoundedWidth;
          final double? totalWidth = stretch ? constraints.maxWidth : null;
          final double slotHeight = math.max(
            GfControl.compact,
            targetHeight - _trackInset * 2,
          );

          final Widget row = Row(
            mainAxisSize: stretch ? MainAxisSize.max : MainAxisSize.min,
            children: <Widget>[
              for (int i = 0; i < count; i++)
                _buildSegment(
                  segment: widget.segments[i],
                  selected: widget.segments[i].value == widget.selected,
                  stretch: stretch,
                  minHeight: slotHeight,
                  colors: colors,
                  typography: typography,
                ),
            ],
          );

          if (!stretch || totalWidth == null || totalWidth <= 0) {
            return SizedBox(height: slotHeight, child: row);
          }

          final double slotWidth = totalWidth / count;

          return Listener(
            onPointerDown: (_) => _springLift(1.0),
            onPointerUp: (_) => _springLift(0.0),
            onPointerCancel: (_) => _springLift(0.0),
            child: SizedBox(
              height: slotHeight,
              child: Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  AnimatedBuilder(
                    animation: Listenable.merge(<Listenable>[_position, _lift]),
                    builder: (BuildContext context, Widget? child) {
                      final double visualIndex = rtl
                          ? (count - 1) - _position.value
                          : _position.value;
                      final double clampedLeft = (visualIndex * slotWidth)
                          .clamp(0.0, math.max(0.0, totalWidth - slotWidth));
                      return Positioned(
                        left: clampedLeft,
                        top: 0,
                        width: slotWidth,
                        height: slotHeight,
                        child: child!,
                      );
                    },
                    child: GfGlassLens(
                      axis: Axis.horizontal,
                      liftListenable: _lift,
                      clarity: widget.clarity,
                      tier: widget.tier,
                      magnifyScale: 1.04,
                    ),
                  ),
                  Positioned.fill(child: row),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSegment({
    required GfGlassSegment<T> segment,
    required bool selected,
    required bool stretch,
    required double minHeight,
    required GfColors colors,
    required GfTypography typography,
  }) {
    final Color fg = selected ? colors.primary : colors.textSecondary;
    Widget item = Semantics(
      button: true,
      selected: selected,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () => _select(segment.value),
          customBorder: const StadiumBorder(),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            padding: EdgeInsets.symmetric(horizontal: widget.labelPadding),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (segment.symbol != null) ...<Widget>[
                  GfSymbol(segment.symbol!, size: GfIconSize.sm, color: fg),
                  const SizedBox(width: GfSpace.xs),
                ],
                Flexible(
                  child: GfText(
                    segment.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: typography.subhead.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (!stretch && selected) {
      item = Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Positioned.fill(
            child: GfGlassLens(
              axis: Axis.horizontal,
              clarity: widget.clarity,
              tier: widget.tier,
            ),
          ),
          item,
        ],
      );
    }

    return Flexible(
      fit: stretch ? FlexFit.tight : FlexFit.loose,
      child: item,
    );
  }
}
