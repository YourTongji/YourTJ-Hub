import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/gf_theme.dart';
import '../twemoji/twemoji_text.dart';
import 'gf_symbol.dart';
import 'surfaces/gf_glass_surface.dart';

/// Morphing Liquid Glass search trigger / input pill.
///
/// Supports two smoothly morphing postures:
/// - **Collapsed (`expanded == false`)**: either a detached circular `44dp`
///   search orb ([compactOrb] = `true`) or a compact floating pill showing the
///   search glyph + [hintText].
/// - **Expanded (`expanded == true`)**: full-width floating Liquid Glass search
///   capsule with embedded high-contrast [TextField], clear (`x`) button, and
///   optional trailing [scopeBadge] / [latencyLabel] pill (non-blurred tonal
///   surface to honor Zero Glass-on-Glass).
class GfGlassSearchPill extends StatefulWidget {
  const GfGlassSearchPill({
    super.key,
    required this.hintText,
    this.clearLabel = 'Clear',
    this.expanded = true,
    this.compactOrb = false,
    this.controller,
    this.focusNode,
    this.autofocus = false,
    this.readOnly = false,
    this.maxLength,
    this.scopeBadge,
    this.latencyLabel,
    this.onExpand,
    this.onTap,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.clarity,
    this.tier,
    this.enableHaptics = true,
  });

  static const Key surfaceKey = ValueKey<String>('gf-glass-search-pill-surface');
  static const Key clearButtonKey = ValueKey<String>(
    'gf-glass-search-pill-clear',
  );
  static const Key badgeKey = ValueKey<String>('gf-glass-search-pill-badge');

  final String hintText;
  final String clearLabel;

  /// Controls whether the pill renders as an active full-width input capsule
  /// (`true`) or a compact trigger orb/pill (`false`).
  final bool expanded;

  /// When [expanded] is `false`, renders a circular `44×44dp` search orb
  /// instead of a labeled pill.
  final bool compactOrb;

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool readOnly;
  final int? maxLength;

  /// Optional scope tag shown inside the expanded capsule (e.g., `Wiki`, `全部`).
  final String? scopeBadge;

  /// Optional search latency tag shown inside the expanded capsule (e.g., `12ms`).
  final String? latencyLabel;

  /// Invoked when the collapsed orb/pill is tapped.
  final VoidCallback? onExpand;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final bool enableHaptics;

  @override
  State<GfGlassSearchPill> createState() => _GfGlassSearchPillState();
}

class _GfGlassSearchPillState extends State<GfGlassSearchPill> {
  TextEditingController? _ownedController;
  FocusNode? _ownedFocus;

  TextEditingController get _controller =>
      widget.controller ?? (_ownedController ??= TextEditingController());

  FocusNode get _focusNode => widget.focusNode ?? (_ownedFocus ??= FocusNode());

  @override
  void dispose() {
    _ownedController?.dispose();
    _ownedFocus?.dispose();
    super.dispose();
  }

  void _handleCollapsedTap() {
    if (widget.enableHaptics) HapticFeedback.lightImpact();
    widget.onExpand?.call();
    widget.onTap?.call();
  }

  void _handleClear() {
    if (widget.enableHaptics) HapticFeedback.selectionClick();
    _controller.clear();
    _focusNode.requestFocus();
    if (widget.onClear != null) {
      widget.onClear!();
    } else {
      widget.onChanged?.call('');
    }
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final bool fluid = GfGlassSurface.usesFluidMotion(context);
    final Duration morphDuration = fluid
        ? const Duration(milliseconds: 240)
        : Duration.zero;
    const Curve morphCurve = Cubic(0.22, 1.0, 0.36, 1.0);

    if (!widget.expanded) {
      final Widget collapsedBody = widget.compactOrb
          ? Center(
              child: GfSymbol('search', size: 20, color: colors.textPrimary),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  GfSymbol('search', size: 18, color: colors.textSecondary),
                  const SizedBox(width: 8),
                  Flexible(
                    child: GfText(
                      widget.hintText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: typography.subhead.copyWith(
                        color: colors.textPlaceholder,
                      ),
                    ),
                  ),
                ],
              ),
            );

      return Align(
        alignment: AlignmentDirectional.centerEnd,
        widthFactor: 1.0,
        child: Semantics(
          button: true,
          label: widget.hintText,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _handleCollapsedTap,
            child: AnimatedContainer(
              duration: morphDuration,
              curve: morphCurve,
              width: widget.compactOrb ? GfControl.touch : null,
              height: GfControl.touch,
              constraints: const BoxConstraints(
                minWidth: GfControl.touch,
                minHeight: GfControl.touch,
              ),
              child: GfGlassSurface.regular(
                key: GfGlassSearchPill.surfaceKey,
                shape: widget.compactOrb
                    ? GfGlassShape.circle
                    : GfGlassShape.capsule,
                borderRadius: widget.compactOrb
                    ? null
                    : BorderRadius.circular(GfRadius.full),
                clarity: widget.clarity,
                tier: widget.tier,
                child: collapsedBody,
              ),
            ),
          ),
        ),
      );
    }

    final String? badgeText = widget.scopeBadge ?? widget.latencyLabel;

    return AnimatedContainer(
      duration: morphDuration,
      curve: morphCurve,
      constraints: const BoxConstraints(minHeight: GfControl.touch),
      child: GfGlassSurface.regular(
        key: GfGlassSearchPill.surfaceKey,
        shape: GfGlassShape.capsule,
        borderRadius: BorderRadius.circular(GfRadius.full),
        clarity: widget.clarity,
        tier: widget.tier,
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (BuildContext context, TextEditingValue value, Widget? _) {
            return Row(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(left: 14, right: 6),
                  child: GfSymbol(
                    'search',
                    size: 18,
                    color: colors.textSecondary,
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    readOnly: widget.readOnly,
                    onTap: widget.onTap,
                    maxLength: widget.maxLength,
                    autofocus: widget.autofocus,
                    autocorrect: false,
                    textInputAction: TextInputAction.search,
                    textAlignVertical: TextAlignVertical.center,
                    onChanged: widget.onChanged,
                    onSubmitted: widget.onSubmitted,
                    style: typography.body.copyWith(color: colors.textPrimary),
                    cursorColor: colors.primary,
                    decoration: InputDecoration(
                      hintText: widget.hintText,
                      counterText: '',
                      hintStyle: typography.body.copyWith(
                        color: colors.textPlaceholder,
                      ),
                      filled: false,
                      isDense: true,
                      constraints: const BoxConstraints(
                        minHeight: GfControl.touch,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                if (badgeText != null && badgeText.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, right: 4),
                    child: Container(
                      key: GfGlassSearchPill.badgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceTonalStrong,
                        borderRadius: BorderRadius.circular(GfRadius.full),
                      ),
                      child: GfText(
                        badgeText,
                        maxLines: 1,
                        style: typography.meta.copyWith(
                          color: colors.textSecondary,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (value.text.isNotEmpty)
                  IconButton(
                    key: GfGlassSearchPill.clearButtonKey,
                    tooltip: widget.clearLabel,
                    onPressed: _handleClear,
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(GfControl.touch),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: EdgeInsets.zero,
                    ),
                    icon: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: colors.textPlaceholder,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: GfSymbol('x', size: 12, color: colors.canvas),
                    ),
                  )
                else
                  const SizedBox(width: 10),
              ],
            );
          },
        ),
      ),
    );
  }
}
