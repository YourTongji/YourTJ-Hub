import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../layout/foldable_layout_metrics.dart';
import '../../theme/gf_theme.dart';
import '../../twemoji/twemoji_text.dart';
import '../gf_motion.dart';
import '../gf_symbol.dart';
import '../surfaces/gf_glass_surface.dart';
import 'gf_composer_panel.dart';
import 'gf_inline_content.dart';

/// A selection-aware composer with mutually exclusive keyboard/emoji surfaces.
/// Mobile return inserts a newline; hardware Ctrl/Cmd+Enter sends.
class GfChatInput extends StatefulWidget {
  const GfChatInput({
    super.key,
    required this.onSend,
    this.controller,
    this.focusNode,
    this.hintText,
    this.sendLabel,
    this.enterHint,
    this.emojiLabel = 'Emoji',
    this.keyboardLabel = 'Keyboard',
    this.enabled = true,
    this.canSend = true,
    this.clearOnSend = true,
    this.accessoryBuilder,
    this.accessoryMinHeight = 0,
    this.previewBuilder,
    this.onAttach,
    this.attachLabel,
    this.floatingGlass = true,
    this.clarity,
    this.tier,
  });

  /// On iOS a live marked range can still contain phonetic input awaiting
  /// candidate selection. Android keyboards also mark ordinary predictive words.
  static bool hasIOSMarkedText(TextEditingValue value) =>
      defaultTargetPlatform == TargetPlatform.iOS &&
      value.isComposingRangeValid &&
      !value.composing.isCollapsed;

  final ValueChanged<String> onSend;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hintText;
  final String? sendLabel;
  final String? enterHint;
  final String emojiLabel;
  final String keyboardLabel;
  final bool enabled;

  /// Keep drafting available while the caller prepares the conversation.
  final bool canSend;

  /// Let an owning draft controller clear only after server acknowledgement.
  final bool clearOnSend;

  /// App-owned stickers use the same selection-preserving insertion callback.
  final Widget Function(ValueChanged<String> insert)? accessoryBuilder;

  /// Content height the accessory needs; see [GfComposerPanel.minHeight].
  final double accessoryMinHeight;

  /// Optional app-owned rendering of the current draft above the input.
  final Widget Function(String text)? previewBuilder;
  final VoidCallback? onAttach;
  final String? attachLabel;

  /// Renders the 3-piece detached orb + full-pill Liquid Glass floating
  /// composer chrome (defaults to `true`). Set `false` for legacy flat solid
  /// bar styling.
  final bool floatingGlass;
  final GfGlassClarity? clarity;
  final GfOpticalTier? tier;

  @override
  State<GfChatInput> createState() => _GfChatInputState();
}

class _GfChatInputState extends State<GfChatInput> with WidgetsBindingObserver {
  static const List<String> _emojis = <String>[
    '😀',
    '😄',
    '😂',
    '😊',
    '😍',
    '🤔',
    '😭',
    '😡',
    '👍',
    '👎',
    '👏',
    '🙏',
    '🎉',
    '❤️',
    '🔥',
    '✨',
  ];

  static const double _fieldFontSize = 16;
  static const double _fieldLineHeight = 1.4;

  /// Vertical content padding (11 top + 11 bottom) of the field decoration.
  static const double _fieldVerticalPadding = 22;

  late TextEditingController _controller =
      widget.controller ?? TextEditingController();
  late FocusNode _inputFocus = widget.focusNode ?? FocusNode();
  final FocusNode _accessoryFocus = FocusNode();
  TextSelection? _lastSelection;
  bool _emojiOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_handleTextChanged);
    _inputFocus.addListener(_handleFocusChanged);
    _rememberSelection();
  }

  @override
  void didChangeMetrics() {
    if (mounted) setState(() {});
  }

  void _handleFocusChanged() {
    if (mounted) {
      setState(() {
        if (_inputFocus.hasFocus) _emojiOpen = false;
      });
    }
  }

  void _rememberSelection() {
    final selection = _controller.selection;
    if (selection.isValid && selection.end <= _controller.text.length) {
      _lastSelection = selection;
    } else {
      _lastSelection = null;
    }
  }

  void _handleTextChanged() {
    _rememberSelection();
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant GfChatInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_handleTextChanged);
      if (oldWidget.controller == null) _controller.dispose();
      _controller = widget.controller ?? TextEditingController();
      _lastSelection = null;
      _rememberSelection();
      _controller.addListener(_handleTextChanged);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      _inputFocus.removeListener(_handleFocusChanged);
      if (oldWidget.focusNode == null) _inputFocus.dispose();
      _inputFocus = widget.focusNode ?? FocusNode();
      _inputFocus.addListener(_handleFocusChanged);
    }
    if (!widget.enabled) _emojiOpen = false;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_handleTextChanged);
    if (widget.controller == null) _controller.dispose();
    _inputFocus.removeListener(_handleFocusChanged);
    if (widget.focusNode == null) _inputFocus.dispose();
    _accessoryFocus.dispose();
    super.dispose();
  }

  bool get _ready =>
      widget.enabled &&
      widget.canSend &&
      !GfChatInput.hasIOSMarkedText(_controller.value) &&
      _controller.text.trim().isNotEmpty;

  void _send() {
    // Keyboard shortcuts and a tap queued before the next frame bypass the
    // button's enabled state. Recheck the live value without touching the IME.
    if (!_ready) return;
    final submittedValue = _controller.value;
    widget.onSend(submittedValue.text.trim());
    // A synchronous caller may install another draft after accepting the send.
    if (widget.clearOnSend && _controller.value == submittedValue) {
      _controller.clear();
    }
  }

  void _toggleInputSurface() {
    if (!widget.enabled) return;
    if (_emojiOpen) {
      setState(() => _emojiOpen = false);
      _inputFocus.requestFocus();
    } else {
      _rememberSelection();
      _inputFocus.unfocus();
      setState(() => _emojiOpen = true);
      _accessoryFocus.requestFocus();
    }
  }

  /// The accessory panel may shrink the editor's rendered height, but never its
  /// multiline input configuration: a single-line field silently drops newline
  /// insertion, which must stay available while a sticker panel is open.
  double _collapsedFieldHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(_fieldFontSize) *
          GfInlineContentController.lineScale(_controller, _fieldLineHeight) +
      _fieldVerticalPadding;

  void _insertEmoji(String emoji) {
    if (!widget.enabled) return;
    final text = _controller.text;
    final selection = _lastSelection;
    final start = (selection?.start ?? text.length).clamp(0, text.length);
    final end = (selection?.end ?? text.length).clamp(start, text.length);
    _controller.value = TextEditingValue(
      text: text.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
      // Opening an accessory commits the visible IME composition, never drops it.
      composing: TextRange.empty,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final ready = _ready;
    final media = MediaQuery.of(context);
    final view = View.of(context);
    // Scaffold may consume the bottom inset. Read the actual keyboard here
    // so compaction never inserts a wrapper above the focused field.
    final keyboard = math.max(
      view.viewInsets.bottom / view.devicePixelRatio,
      media.viewInsets.bottom,
    );
    final height = media.size.height > 0
        ? media.size.height
        : view.physicalSize.height / view.devicePixelRatio;
    final available =
        height - keyboard - media.viewPadding.vertical - kToolbarHeight;
    final bool compactCrunch = FoldableLayoutMetrics.of(
      context,
    ).isLandscapeKeyboardCrunchForInset(keyboard);
    final bool useGlass = widget.floatingGlass;
    final Widget attachButton = IconButton(
      key: const Key('chat-attach'),
      tooltip: widget.attachLabel,
      icon: const GfSymbol('plus', size: 24),
      onPressed: widget.enabled ? widget.onAttach : null,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        backgroundColor: useGlass ? Colors.transparent : colors.surfaceTonal,
        foregroundColor: colors.textPrimary,
        disabledForegroundColor: colors.textDisabled,
        shape: const CircleBorder(),
        padding: EdgeInsets.zero,
      ),
    );
    final Widget inputSurface = AnimatedContainer(
      key: const Key('chat-input-surface'),
      duration: GfMotion.duration(context, GfMotion.press),
      curve: GfMotion.enterCurve,
      decoration: BoxDecoration(
        color: useGlass ? Colors.transparent : colors.surfaceTonal,
        borderRadius: BorderRadius.circular(GfRadius.xl),
        border: Border.all(
          color: _inputFocus.hasFocus
              ? colors.primary.withValues(alpha: .32)
              : Colors.transparent,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: ConstrainedBox(
              constraints: _emojiOpen
                  ? BoxConstraints(maxHeight: _collapsedFieldHeight(context))
                  : const BoxConstraints(),
              child: TextField(
                controller: _controller,
                focusNode: _inputFocus,
                enabled: widget.enabled,
                textInputAction: TextInputAction.newline,
                minLines: 1,
                maxLines: compactCrunch ? 2 : 4,
                strutStyle: GfInlineContentController.strutFor(_controller),
                style: TextStyle(
                  fontSize: _fieldFontSize,
                  height: _fieldLineHeight,
                  color: widget.enabled
                      ? colors.textPrimary
                      : colors.textDisabled,
                ),
                cursorColor: colors.primary,
                decoration: InputDecoration(
                  hintText: widget.hintText,
                  hintStyle: TextStyle(color: colors.textPlaceholder),
                  filled: false,
                  isDense: true,
                  constraints: const BoxConstraints(minHeight: 44),
                  contentPadding: EdgeInsets.fromLTRB(
                    16,
                    compactCrunch ? 9 : 11,
                    4,
                    compactCrunch ? 9 : 11,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                ),
                onTap: () {
                  if (_emojiOpen) {
                    setState(() => _emojiOpen = false);
                  }
                },
              ),
            ),
          ),
          IconButton(
            key: const Key('chat-accessory-toggle'),
            icon: GfSymbol(_emojiOpen ? 'keyboard' : 'smile', size: 23),
            onPressed: widget.enabled ? _toggleInputSurface : null,
            tooltip: _emojiOpen ? widget.keyboardLabel : widget.emojiLabel,
            style: IconButton.styleFrom(
              fixedSize: const Size.square(44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.zero,
              foregroundColor: colors.textSecondary,
              disabledForegroundColor: colors.textDisabled,
              shape: const CircleBorder(),
            ),
          ),
        ],
      ),
    );
    final Widget sendButton = IconButton(
      key: const Key('chat-send'),
      tooltip: widget.sendLabel ?? 'Send',
      onPressed: ready ? _send : null,
      icon: const GfSymbol('arrow-up', size: 23),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.zero,
        shape: const CircleBorder(),
        backgroundColor: useGlass ? Colors.transparent : colors.primary,
        foregroundColor: colors.primaryContent,
        disabledBackgroundColor: useGlass ? Colors.transparent : colors.fill,
        disabledForegroundColor: colors.textDisabled,
      ),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: (available * .85).clamp(0.0, double.infinity),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => PopScope(
          canPop: !_emojiOpen,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _emojiOpen) setState(() => _emojiOpen = false);
          },
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.enter, control: true):
                  _send,
              const SingleActivator(LogicalKeyboardKey.enter, meta: true):
                  _send,
              const SingleActivator(LogicalKeyboardKey.escape): () {
                if (_emojiOpen) setState(() => _emojiOpen = false);
                _inputFocus.unfocus();
              },
            },
            child: Focus(
              focusNode: _accessoryFocus,
              skipTraversal: true,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: compactCrunch ? 4 : 8,
                ),
                decoration: useGlass
                    ? BoxDecoration(
                        color: _emojiOpen ? colors.canvas : Colors.transparent,
                      )
                    : BoxDecoration(
                        color: colors.canvas,
                        border: Border(
                          top: BorderSide(
                            color: colors.separator,
                            width: gfHairline(context),
                          ),
                        ),
                      ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.previewBuilder != null)
                      Flexible(
                        child: SingleChildScrollView(
                          child: widget.previewBuilder!(_controller.text),
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (widget.onAttach != null) ...[
                          if (useGlass)
                            SizedBox.square(
                              dimension: 44,
                              child: GfGlassSurface.regular(
                                shape: GfGlassShape.circle,
                                clarity: widget.clarity,
                                tier: widget.tier,
                                child: attachButton,
                              ),
                            )
                          else
                            attachButton,
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: useGlass
                              ? GfGlassSurface.regular(
                                  shape: GfGlassShape.superellipse,
                                  borderRadius: BorderRadius.circular(
                                    GfRadius.xl,
                                  ),
                                  clarity: widget.clarity,
                                  tier: widget.tier,
                                  child: inputSurface,
                                )
                              : inputSurface,
                        ),
                        const SizedBox(width: 8),
                        if (useGlass)
                          SizedBox.square(
                            dimension: 44,
                            child: GfGlassSurface(
                              variant: ready
                                  ? GfGlassVariant.tinted
                                  : GfGlassVariant.regular,
                              shape: GfGlassShape.circle,
                              clarity: widget.clarity,
                              tier: widget.tier,
                              child: sendButton,
                            ),
                          )
                        else
                          sendButton,
                      ],
                    ),
                    if (_emojiOpen)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: constraints.maxHeight * .5,
                        ),
                        child: GfComposerPanel(
                          minHeight: widget.accessoryMinHeight,
                          child:
                              widget.accessoryBuilder?.call(_insertEmoji) ??
                              GridView.extent(
                                maxCrossAxisExtent: 64,
                                childAspectRatio: 1,
                                padding: const EdgeInsets.only(top: 8),
                                children: [
                                  for (final emoji in _emojis)
                                    TextButton(
                                      onPressed: () => _insertEmoji(emoji),
                                      style: TextButton.styleFrom(
                                        minimumSize: const Size(48, 48),
                                        padding: EdgeInsets.zero,
                                      ),
                                      child: GfText(
                                        emoji,
                                        style: const TextStyle(fontSize: 24),
                                      ),
                                    ),
                                ],
                              ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
