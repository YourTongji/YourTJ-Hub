import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../navigation/reading_window.dart';
import '../../server_messages.dart';
import '../../widgets/profile_image_crop.dart';

/// Upload failures stay in the editor and preserve the selected crop for retry.
class ProfileImageEditor extends StatefulWidget {
  const ProfileImageEditor({
    super.key,
    required this.source,
    required this.cover,
    required this.onSave,
    this.confirmLabel,
    this.savingLabel,
    this.coverPreviewAspectRatio = 3,
  }) : assert(coverPreviewAspectRatio > 0 && coverPreviewAspectRatio <= 5);
  final ProfileCropSource source;
  final bool cover;
  final Future<void> Function(Uint8List bytes) onSave;
  final String? confirmLabel;
  final String? savingLabel;

  /// The final profile viewport inside the unchanged 5:1 exported image.
  final double coverPreviewAspectRatio;
  @override
  State<ProfileImageEditor> createState() => _ProfileImageEditorState();
}

class _ProfileImageEditorState extends State<ProfileImageEditor> {
  double _zoom = 1, _startZoom = 1;
  // Both crop aspect ratios are fixed. Store pan in viewport widths so
  // a resize preserves the same source pixels, including after a zoom.
  Offset _pan = Offset.zero, _startPan = Offset.zero, _startFocal = Offset.zero;
  Size _viewport = Size.zero;
  bool _saving = false;
  Object? _error;
  ProfileCropGeometry get _geometry => ProfileCropGeometry(
    source: Size(
      widget.source.width.toDouble(),
      widget.source.height.toDouble(),
    ),
    viewport: _viewport,
    zoom: _zoom,
    offset: _pan * _viewport.width,
  );

  Future<void> _save() async {
    if (_saving || _viewport.isEmpty) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final bytes = await compute(
        exportProfileCrop,
        ProfileCropExport(
          widget.source,
          _geometry.selection,
          cover: widget.cover,
        ),
      );
      if (!mounted) return;
      await widget.onSave(bytes);
      if (mounted) {
        setState(() => _saving = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.pop(context, true);
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => ReadingPageWindow(
    maxContentWidth: double.infinity,
    child: Builder(builder: _buildEditor),
  );

  Widget _buildEditor(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Hide the actions during a resize that leaves no drawable pane.
    if (MediaQuery.sizeOf(context).width -
            MediaQuery.paddingOf(context).horizontal <=
        2 * GfSpace.xxl) {
      _viewport = Size.zero;
      return PopScope(canPop: !_saving, child: const SizedBox.shrink());
    }
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: GfTheme.colorsOf(context).base100,
        appBar: GfAppBar(
          title: GfText(
            widget.cover ? l10n.settingsCover : l10n.settingsAvatar,
          ),
          leading: IconButton(
            icon: const GfSymbol('x'),
            tooltip: l10n.commonCancel,
            onPressed: _saving ? null : () => Navigator.pop(context),
          ),
          actions: [
            TextButton(
              onPressed: _saving ? null : _save,
              child: GfText(
                _saving
                    ? (widget.savingLabel ?? l10n.settingsAvatarUploading)
                    : (widget.confirmLabel ?? l10n.commonSave),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              const minSide = 160.0;
              const maxSide = 560.0;
              const minToolWidth = 216.0;
              final compact = constraints.maxHeight < 480;
              final gap = compact ? GfSpace.md : GfSpace.xxl;
              final width = math.max(
                0.0,
                constraints.maxWidth - 2 * GfSpace.xxl,
              );
              final maxWidth = math.min(width, maxSide);
              // Reserve the hint, zoom slider and reset row before sizing
              // the square. Wrapping text and errors can still scroll.
              final verticalTools = 4 * gap + 3 * kMinInteractiveDimension;
              final stackedSide = math.min(
                maxWidth,
                math.max(minSide, constraints.maxHeight - verticalTools),
              );
              final besideTools = math.min(
                (constraints.maxHeight - 2 * gap).clamp(minSide, maxSide),
                width - GfSpace.xxl - minToolWidth,
              );
              final hint = GfText(
                l10n.settingsCropHint,
                textAlign: TextAlign.center,
              );
              final coverHint = widget.cover
                  ? Padding(
                      padding: const EdgeInsets.only(top: GfSpace.md),
                      child: GfText(
                        l10n.settingsCoverSafeArea,
                        textAlign: TextAlign.center,
                      ),
                    )
                  : null;
              final window = FoldableLayoutMetrics.of(context);
              final fold = window.hingeRect;
              final native = window.nativeWindow;
              if (fold != null &&
                  window.hasHorizontalHinge &&
                  native != null &&
                  native.size == window.size &&
                  native.divisionRects.contains(fold)) {
                // The bottom safe area is already consumed. The app bar and
                // any dev notice reduce the space left above the division.
                final below =
                    native.size.height - native.safeArea.bottom - fold.bottom;
                final above = constraints.maxHeight - below - fold.height;
                if (above >= minSide + 2 * GfSpace.sm && below >= minSide) {
                  final previewWidth = math.min(
                    maxWidth,
                    (above - 2 * GfSpace.sm) * (widget.cover ? 5 : 1),
                  );
                  return Column(
                    children: [
                      Expanded(
                        child: Center(child: _preview(l10n, previewWidth)),
                      ),
                      SizedBox(height: fold.height),
                      SizedBox(
                        height: below,
                        width: maxWidth,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            vertical: GfSpace.lg,
                          ),
                          child: Column(
                            children: [
                              hint,
                              ?coverHint,
                              const SizedBox(height: GfSpace.md),
                              ..._controls(l10n),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                }
              }
              // Let wide, short windows use their width for the controls.
              // A landscape cover already leaves space beneath the preview.
              final sideBySide = !widget.cover && besideTools > stackedSide;
              final content = sideBySide
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _preview(l10n, besideTools),
                        const SizedBox(width: GfSpace.xxl),
                        Flexible(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 336),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                hint,
                                SizedBox(height: gap),
                                ..._controls(l10n),
                              ],
                            ),
                          ),
                        ),
                      ],
                    )
                  : SizedBox(
                      width: maxWidth,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          hint,
                          SizedBox(height: gap),
                          _preview(l10n, widget.cover ? maxWidth : stackedSide),
                          ?coverHint,
                          SizedBox(height: gap),
                          ..._controls(l10n),
                        ],
                      ),
                    );
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: GfSpace.xxl,
                  vertical: gap,
                ),
                child: Center(child: content),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _preview(AppLocalizations l10n, double width) {
    if (width <= 0) {
      _viewport = Size.zero;
      return const SizedBox.shrink();
    }
    _viewport = Size(width, width / (widget.cover ? 5 : 1));
    Offset relative(Offset focal) =>
        (focal - _viewport.center(Offset.zero)) / width;
    final geometry = _geometry;
    final rect = geometry.destination;
    return Semantics(
      label: l10n.settingsCropPreview,
      image: true,
      child: GestureDetector(
        key: const Key('profile-image-crop'),
        onScaleStart: _saving
            ? null
            : (details) {
                _startZoom = _zoom;
                _startPan = _pan;
                _startFocal = relative(details.localFocalPoint);
              },
        onScaleUpdate: _saving
            ? null
            : (details) => setState(() {
                _zoom = (_startZoom * details.scale).clamp(1, 4);
                final focal = relative(details.localFocalPoint);
                _pan = (_startPan - _startFocal) * (_zoom / _startZoom) + focal;
                _pan = _geometry.offset / _viewport.width;
              }),
        child: ClipRect(
          child: SizedBox.fromSize(
            size: _viewport,
            child: Stack(
              children: [
                Positioned.fromRect(
                  rect: rect,
                  child: Image.memory(
                    widget.source.bytes,
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                  ),
                ),
                if (widget.cover)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Row(
                        children: [
                          Expanded(
                            child: ColoredBox(
                              color: Colors.black26,
                              child: SizedBox.expand(),
                            ),
                          ),
                          SizedBox(
                            key: const Key('profile-cover-visible-region'),
                            width:
                                width *
                                (widget.coverPreviewAspectRatio / 5).clamp(
                                  0.0,
                                  1.0,
                                ),
                          ),
                          Expanded(
                            child: ColoredBox(
                              color: Colors.black26,
                              child: SizedBox.expand(),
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
    );
  }

  List<Widget> _controls(AppLocalizations l10n) => [
    Row(
      children: [
        const GfSymbol('minus'),
        Expanded(
          child: Slider(
            value: _zoom,
            min: 1,
            max: 4,
            label: '${_zoom.toStringAsFixed(1)}×',
            semanticFormatterCallback: (value) =>
                '${l10n.settingsCropZoom} ${value.toStringAsFixed(1)}×',
            onChanged: _saving
                ? null
                : (value) => setState(() {
                    if (_viewport.isEmpty) return;
                    _pan *= value / _zoom;
                    _zoom = value;
                    _pan = _geometry.offset / _viewport.width;
                  }),
          ),
        ),
        const GfSymbol('plus'),
      ],
    ),
    TextButton.icon(
      onPressed: _saving
          ? null
          : () => setState(() {
              _zoom = 1;
              _pan = Offset.zero;
            }),
      icon: const GfSymbol('undo-2'),
      label: GfText(l10n.settingsCropReset),
    ),
    if (_saving) const LinearProgressIndicator(),
    if (_error != null)
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: GfText(
          resolveErrorMessage(l10n, _error!),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
          textAlign: TextAlign.center,
        ),
      ),
  ];
}
