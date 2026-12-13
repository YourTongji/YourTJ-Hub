import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../layout/foldable_layout_metrics.dart';
import '../../theme/gf_theme.dart';
import '../gf_glass_icon_button.dart';
import '../surfaces/gf_glass_surface.dart';

/// Unified floating Liquid Glass bottom input bar (matching PRD §2.1 & §7.2
/// 3-piece detached orb + full-pill composer layout).
///
/// - Renders detached circular left/right [GfGlassIconButton] orbs alongside a
///   center full-pill [GfGlassSurface.regular] input capsule, all sharing the
///   enclosing `GfGlassGroup` backdrop capture.
/// - Automatically compacts vertical chrome padding and caps multiline height
///   when [FoldableLayoutMetrics.isLandscapeKeyboardCrunch] is active on iPhone
///   Duo unfolded landscape, protecting the `>= 280–320 pt` reading viewport.
/// - Maintains `>= 12dp` edge margin so thumb-edge holds never conflict with
///   system swipe-back gestures or the Duo vertical rail.
class GfFloatingComposer extends StatefulWidget {
  const GfFloatingComposer({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText,
    this.enabled = true,
    this.canSend = true,
    this.clearOnSend = true,
    this.maxLines = 4,
    this.compactMaxLines = 2,
    this.header,
    this.footer,
    this.leadingOrb,
    this.onLeadingAction,
    this.leadingSymbol = 'plus',
    this.leadingTooltip = 'Attach',
    this.innerTrailing,
    this.trailingOrb,
    this.onSend,
    this.sendSymbol = 'arrow-up',
    this.sendTooltip = 'Send',
    this.onSecondaryTrailingAction,
    this.secondaryTrailingSymbol = 'plus',
    this.secondaryTrailingTooltip = 'More',
    this.horizontalPadding = 12.0,
    this.metrics,
    this.keyboardCrunchOverride,
    this.clarity,
    this.tier,
    this.enableHaptics = true,
    this.onChanged,
  });

  static const Key containerKey = ValueKey<String>(
    'gf-floating-composer-container',
  );
  static const Key pillKey = ValueKey<String>('gf-floating-composer-pill');
  static const Key leadingOrbKey = ValueKey<String>(
    'gf-floating-composer-leading-orb',
  );
  static const Key trailingOrbKey = ValueKey<String>(
    'gf-floating-composer-trailing-orb',
  );

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hintText;
  final bool enabled;
  final bool canSend;
  final bool clearOnSend;
  final int maxLines;
  final int compactMaxLines;

  /// Optional strip rendered above the 3-piece row (e.g., reply quote or draft
  /// attachments).
  final Widget? header;

  /// Optional accessory drawer rendered beneath the 3-piece row (e.g., emoji or
  /// sticker panel).
  final Widget? footer;

  /// Optional custom detached left orb widget.
  final Widget? leadingOrb;
  final VoidCallback? onLeadingAction;
  final String leadingSymbol;
  final String leadingTooltip;

  /// Optional inline control inside the right end of the text capsule (e.g.,
  /// emoji/keyboard toggle).
  final Widget? innerTrailing;

  /// Optional custom detached right orb widget.
  final Widget? trailingOrb;
  final ValueChanged<String>? onSend;
  final String sendSymbol;
  final String sendTooltip;

  /// Optional secondary right orb action shown when the input text is empty
  /// instead of a disabled send orb.
  final VoidCallback? onSecondaryTrailingAction;
  final String secondaryTrailingSymbol;
  final String secondaryTrailingTooltip;

  /// Outer horizontal margin (`>= 12dp` recommended for edge-gesture safety).
  final double horizontalPadding;
  final FoldableLayoutMetrics? metrics;
  final bool? keyboardCrunchOverride;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;
  final bool enableHaptics;
  final ValueChanged<String>? onChanged;

  /// Whether [context] is in compact Duo landscape keyboard-crunch mode.
  static bool isCompactFor(
    BuildContext context, {
    FoldableLayoutMetrics? metrics,
  }) {
    final FoldableLayoutMetrics resolved =
        metrics ?? FoldableLayoutMetrics.of(context);
    return resolved.isLandscapeKeyboardCrunch(context);
  }

  @override
  State<GfFloatingComposer> createState() => _GfFloatingComposerState();
}

class _GfFloatingComposerState extends State<GfFloatingComposer> {
  TextEditingController? _ownedController;
  FocusNode? _ownedFocus;

  TextEditingController get _controller =>
      widget.controller ?? (_ownedController ??= TextEditingController());

  FocusNode get _focusNode => widget.focusNode ?? (_ownedFocus ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _controller.addListener(_handleTextChanged);
  }

  @override
  void didUpdateWidget(GfFloatingComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownedController)?.removeListener(
        _handleTextChanged,
      );
      if (oldWidget.controller == null && widget.controller != null) {
        _ownedController?.dispose();
        _ownedController = null;
      }
      _controller.addListener(_handleTextChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleTextChanged);
    _ownedController?.dispose();
    _ownedFocus?.dispose();
    super.dispose();
  }

  void _handleTextChanged() {
    if (mounted) setState(() {});
  }

  void _submit() {
    if (!widget.enabled || !widget.canSend || widget.onSend == null) return;
    final String trimmed = _controller.text.trim();
    if (trimmed.isEmpty) return;
    if (widget.enableHaptics) HapticFeedback.selectionClick();
    final TextEditingValue before = _controller.value;
    widget.onSend!(trimmed);
    if (widget.clearOnSend && _controller.value == before) {
      _controller.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final GfTypography typography = GfTheme.typographyOf(context);
    final bool compact =
        widget.keyboardCrunchOverride ??
        GfFloatingComposer.isCompactFor(context, metrics: widget.metrics);
    final bool hasText = _controller.text.trim().isNotEmpty;
    final bool canSubmit =
        widget.enabled && widget.canSend && hasText && widget.onSend != null;
    final double verticalPad = compact ? 4.0 : 8.0;
    final double fieldVerticalPad = compact ? 9.0 : 11.0;

    final Widget? resolvedLeadingOrb =
        widget.leadingOrb ??
        (widget.onLeadingAction != null
            ? GfGlassIconButton.regular(
                symbol: widget.leadingSymbol,
                tooltip: widget.leadingTooltip,
                onPressed: widget.enabled ? widget.onLeadingAction : null,
                size: GfControl.touch,
                clarity: widget.clarity,
                tier: widget.tier,
                enableHaptics: widget.enableHaptics,
              )
            : null);

    Widget? resolvedTrailingOrb = widget.trailingOrb;
    if (resolvedTrailingOrb == null) {
      if (!hasText && widget.onSecondaryTrailingAction != null) {
        resolvedTrailingOrb = GfGlassIconButton.regular(
          symbol: widget.secondaryTrailingSymbol,
          tooltip: widget.secondaryTrailingTooltip,
          onPressed: widget.enabled ? widget.onSecondaryTrailingAction : null,
          size: GfControl.touch,
          clarity: widget.clarity,
          tier: widget.tier,
          enableHaptics: widget.enableHaptics,
        );
      } else if (widget.onSend != null) {
        resolvedTrailingOrb = GfGlassIconButton(
          symbol: widget.sendSymbol,
          tooltip: widget.sendTooltip,
          onPressed: canSubmit ? _submit : null,
          variant: canSubmit ? GfGlassVariant.tinted : GfGlassVariant.regular,
          size: GfControl.touch,
          clarity: widget.clarity,
          tier: widget.tier,
          enableHaptics: widget.enableHaptics,
        );
      }
    }

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.enter, control: true): _submit,
        const SingleActivator(LogicalKeyboardKey.enter, meta: true): _submit,
        const SingleActivator(LogicalKeyboardKey.escape): _focusNode.unfocus,
      },
      child: Padding(
        key: GfFloatingComposer.containerKey,
        padding: EdgeInsets.symmetric(
          horizontal: widget.horizontalPadding,
          vertical: verticalPad,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (widget.header != null) ...<Widget>[
              widget.header!,
              SizedBox(height: compact ? 4.0 : 6.0),
            ],
            // Cap the field at the remaining height in short windows. The
            // TextField scrolls the caret into view within that height.
            Flexible(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  if (resolvedLeadingOrb != null) ...<Widget>[
                    KeyedSubtree(
                      key: GfFloatingComposer.leadingOrbKey,
                      child: resolvedLeadingOrb,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: GfGlassSurface.regular(
                      key: GfFloatingComposer.pillKey,
                      shape: GfGlassShape.superellipse,
                      borderRadius: BorderRadius.circular(GfRadius.xl),
                      clarity: widget.clarity,
                      tier: widget.tier,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              focusNode: _focusNode,
                              enabled: widget.enabled,
                              minLines: 1,
                              maxLines: compact
                                  ? widget.compactMaxLines
                                  : widget.maxLines,
                              textInputAction: TextInputAction.newline,
                              onChanged: widget.onChanged,
                              style: typography.body.copyWith(
                                color: widget.enabled
                                    ? colors.textPrimary
                                    : colors.textDisabled,
                              ),
                              cursorColor: colors.primary,
                              decoration: InputDecoration(
                                hintText: widget.hintText,
                                hintStyle: typography.body.copyWith(
                                  color: colors.textPlaceholder,
                                ),
                                filled: false,
                                isDense: true,
                                constraints: const BoxConstraints(
                                  minHeight: GfControl.touch,
                                ),
                                contentPadding: EdgeInsets.fromLTRB(
                                  16,
                                  fieldVerticalPad,
                                  widget.innerTrailing != null ? 4 : 16,
                                  fieldVerticalPad,
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                              ),
                            ),
                          ),
                          if (widget.innerTrailing != null)
                            widget.innerTrailing!,
                        ],
                      ),
                    ),
                  ),
                  if (resolvedTrailingOrb != null) ...<Widget>[
                    const SizedBox(width: 8),
                    KeyedSubtree(
                      key: GfFloatingComposer.trailingOrbKey,
                      child: resolvedTrailingOrb,
                    ),
                  ],
                ],
              ),
            ),
            if (widget.footer != null) widget.footer!,
          ],
        ),
      ),
    );
  }
}
