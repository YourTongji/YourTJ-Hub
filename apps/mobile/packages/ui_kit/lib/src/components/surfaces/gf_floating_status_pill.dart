import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_symbol.dart';
import 'gf_glass_surface.dart';

/// Reusable floating Liquid Glass status / collapsible pill (e.g., pinned
/// topics collapse `折叠置顶 ^`, unread jump pill `3 条新回复`, return-to-floor,
/// or offline cache banner).
///
/// Built on [GfGlassSurface.regular] with gel press spring physics,
/// [HapticFeedback.selectionClick], minimum 44dp accessible hit height, and
/// automatic Light / OLED Dark / Tier C fallback.
class GfFloatingStatusPill extends StatefulWidget {
  const GfFloatingStatusPill({
    super.key,
    required this.label,
    this.symbol,
    this.trailingSymbol,
    this.collapsible = false,
    this.collapsed = false,
    this.count,
    this.tone = GfTone.neutral,
    this.onPressed,
    this.onDismiss,
    this.dismissTooltip = 'Close',
    this.clarity,
    this.tier,
    this.enableHaptics = true,
  });

  static const Key surfaceKey = ValueKey<String>(
    'gf-floating-status-pill-surface',
  );
  static const Key dismissKey = ValueKey<String>(
    'gf-floating-status-pill-dismiss',
  );

  final String label;
  final String? symbol;

  /// Optional trailing icon name. When omitted and [collapsible] is `true`,
  /// automatically renders `chevron-down` when [collapsed] and `chevron-up`
  /// when expanded.
  final String? trailingSymbol;
  final bool collapsible;
  final bool collapsed;

  /// Optional tabular count badge shown inline before [label].
  final int? count;
  final GfTone tone;
  final VoidCallback? onPressed;
  final VoidCallback? onDismiss;
  final String dismissTooltip;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final bool enableHaptics;

  @override
  State<GfFloatingStatusPill> createState() => _GfFloatingStatusPillState();
}

class _GfFloatingStatusPillState extends State<GfFloatingStatusPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController.unbounded(
    vsync: this,
  );
  int _pointers = 0;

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
              mass: 1.0,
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

  void _handleDown(PointerDownEvent _) {
    if (widget.onPressed == null) return;
    _pointers++;
    _springTo(1.0, 520.0, 0.62);
  }

  void _handleUp(PointerEvent _) {
    if (_pointers == 0) return;
    _pointers--;
    if (_pointers == 0) _springTo(0.0, 300.0, 0.80);
  }

  void _handleTap() {
    if (widget.onPressed == null) return;
    if (widget.enableHaptics) HapticFeedback.selectionClick();
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final bool fluid = GfGlassSurface.usesFluidMotion(context);
    final Color accentColor = widget.tone == GfTone.neutral
        ? colors.textPrimary
        : colors.tone(widget.tone);
    final String? effectiveTrailing =
        widget.trailingSymbol ??
        (widget.collapsible
            ? (widget.collapsed ? 'chevron-down' : 'chevron-up')
            : null);

    final Widget pillContent = Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (widget.symbol != null) ...<Widget>[
          GfSymbol(widget.symbol!, size: 16, color: accentColor),
          const SizedBox(width: 6),
        ],
        if (widget.count != null && widget.count! > 0) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: colors.toneSoft(
                widget.tone == GfTone.neutral ? GfTone.primary : widget.tone,
              ),
              borderRadius: BorderRadius.circular(GfRadius.full),
            ),
            child: Text(
              '${widget.count}',
              style: typography.meta.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.toneOnSoft(
                  widget.tone == GfTone.neutral ? GfTone.primary : widget.tone,
                ),
                fontFeatures: const <FontFeature>[
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: GfText(
            widget.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: typography.caption.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ),
        if (effectiveTrailing != null) ...<Widget>[
          const SizedBox(width: 4),
          GfSymbol(effectiveTrailing, size: 15, color: colors.textSecondary),
        ],
        if (widget.onDismiss != null) ...<Widget>[
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: widget.dismissTooltip,
            child: GestureDetector(
              key: GfFloatingStatusPill.dismissKey,
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (widget.enableHaptics) HapticFeedback.selectionClick();
                widget.onDismiss!();
              },
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: GfSymbol('x', size: 14, color: colors.textSecondary),
              ),
            ),
          ),
        ],
      ],
    );

    final Widget surface = AnimatedBuilder(
      animation: _press,
      builder: (BuildContext context, Widget? child) {
        final double scale = fluid ? 1.0 - 0.03 * _press.value : 1.0;
        return Transform.scale(scale: scale, child: child);
      },
      child: GfGlassSurface.regular(
        key: GfFloatingStatusPill.surfaceKey,
        shape: GfGlassShape.capsule,
        borderRadius: BorderRadius.circular(GfRadius.full),
        clarity: widget.clarity,
        tier: widget.tier,
        padding: EdgeInsets.fromLTRB(
          14,
          8,
          widget.onDismiss != null ? 8 : 14,
          8,
        ),
        child: pillContent,
      ),
    );

    return Listener(
      onPointerDown: _handleDown,
      onPointerUp: _handleUp,
      onPointerCancel: _handleUp,
      child: Semantics(
        button: widget.onPressed != null,
        label: widget.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed != null ? _handleTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: GfControl.touch),
            child: Align(
              alignment: Alignment.center,
              widthFactor: 1.0,
              child: surface,
            ),
          ),
        ),
      ),
    );
  }
}
