import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:core/core.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../providers.dart';
import '../../images/image_upload.dart';
import 'sticker_image.dart';
import 'sticker_library_state.dart';
import 'sticker_strings.dart';
import 'sticker_preview.dart';

enum _StickerUploadSource { photos, files }

/// The same personal library is reachable from settings and the input panel.
class StickerLibraryPage extends ConsumerWidget {
  const StickerLibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Page-local retries contain private files and uploaded URLs. Replacing the
    // account/site collection must dispose those drafts and pending UI writes.
    final collection = ref.watch(stickerCollectionProvider);
    return _StickerLibrarySession(key: ObjectKey(collection));
  }
}

class _StickerLibrarySession extends ConsumerStatefulWidget {
  const _StickerLibrarySession({super.key});

  @override
  ConsumerState<_StickerLibrarySession> createState() =>
      _StickerLibraryPageState();
}

class _StickerLibraryPageState extends ConsumerState<_StickerLibrarySession> {
  final Set<String> _selected = {};
  bool _selecting = false;
  bool _uploading = false;
  XFile? _retryFile;
  String? _retryUploadUrl;
  String? _uploadError;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) ref.read(stickerCollectionProvider).loadMine(refresh: true);
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    final collection = ref.read(stickerCollectionProvider);
    try {
      await action();
    } catch (error) {
      if (!mounted || !collection.active) return;
      final strings = StickerStrings(context);
      showGfToast(context, strings.failure(error), error: true);
    }
    if (mounted && collection.active) {
      setState(() => _selected.retainAll(collection.mine.map((e) => e.name)));
    }
  }

  Future<XFile?> _pickUpload(StickerCollection collection) async {
    final strings = StickerStrings(context);
    final source = await showGfActionSheet<_StickerUploadSource>(
      context,
      items: [
        GfPopupMenuItem(
          value: _StickerUploadSource.photos,
          child: Row(
            children: [
              GfSymbol('image', size: 22),
              const SizedBox(width: 12),
              Expanded(child: GfText(strings.fromPhotos)),
            ],
          ),
        ),
        GfPopupMenuItem(
          value: _StickerUploadSource.files,
          child: Row(
            children: [
              GfSymbol('folder', size: 22),
              const SizedBox(width: 12),
              Expanded(child: GfText(strings.fromFiles)),
            ],
          ),
        ),
      ],
    );
    if (source == null || !mounted || !collection.active) return null;
    if (source == _StickerUploadSource.photos) {
      // Do not apply the post-photo compression settings to animated stickers.
      return ref
          .read(imagePickerProvider)
          .pickImage(source: ImageSource.gallery, requestFullMetadata: false);
    }
    return openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Images and GIFs',
          extensions: ['png', 'jpg', 'jpeg', 'webp', 'gif'],
          uniformTypeIdentifiers: ['public.image'],
        ),
      ],
    );
  }

  Future<void> _upload({bool retry = false}) async {
    if (_uploading) return;
    final collection = ref.read(stickerCollectionProvider);
    final strings = StickerStrings(context);
    if (collection.mine.length >= 200) {
      showGfToast(context, strings.limit, error: true);
      return;
    }
    final files = ref.read(fileRepositoryProvider);
    setState(() {
      _uploading = true;
      _uploadError = null;
    });
    try {
      final file = retry ? _retryFile : await _pickUpload(collection);
      if (file == null || !mounted || !collection.active) return;
      if (!retry) _retryUploadUrl = null;
      _retryFile = file;
      if (await file.length() > 4 * 1024 * 1024) {
        if (mounted) {
          setState(() {
            _uploadError = strings.tooLarge;
            _retryFile = null;
          });
        }
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted || !collection.active) return;
      final url =
          _retryUploadUrl ??
          await files.uploadImage(bytes: bytes, filename: file.name);
      _retryUploadUrl = url;
      if (!mounted || !collection.active) return;
      await collection.save(
        fileName: url,
        displayName: String.fromCharCodes(
          file.name.replaceFirst(RegExp(r'\.[^.]+$'), '').runes.take(64),
        ),
      );
      _retryFile = null;
      _retryUploadUrl = null;
    } catch (error) {
      if (mounted && collection.active) {
        setState(() => _uploadError = strings.failure(error));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _rename(StickerItemPayload item) async {
    final collection = ref.read(stickerCollectionProvider);
    await showGfAlertDialog<void>(
      context,
      barrierDismissible: true,
      builder: (_) => _StickerRenameDialog(item: item, collection: collection),
    );
  }

  Future<void> _confirmRemove(Set<String> names) async {
    final collection = ref.read(stickerCollectionProvider);
    final strings = StickerStrings(context);
    final confirmed = await showGfAlertDialog<bool>(
      context,
      builder: (context) => StickerSessionSurface(
        collection: collection,
        child: GfAlertDialog(
          title: GfText(strings.removeTitle),
          content: GfText(strings.removeHint),
          actions: [
            GfButton(
              label: MaterialLocalizations.of(context).cancelButtonLabel,
              variant: GfButtonVariant.ghost,
              onPressed: () => Navigator.pop(context, false),
            ),
            GfButton(
              label: strings.remove,
              variant: GfButtonVariant.danger,
              onPressed: () => Navigator.pop(context, true),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true && mounted && collection.active) {
      await _run(() => collection.remove(names));
    }
  }

  Future<void> _actions(StickerItemPayload item) async {
    final collection = ref.read(stickerCollectionProvider);
    final strings = StickerStrings(context);
    final action = await showGfActionSheet<String>(
      context,
      surfaceBuilder: (_, child) =>
          StickerSessionSurface(collection: collection, child: child),
      items: [
        if (item.isAvailable) ...[
          GfPopupMenuItem(
            value: 'preview',
            child: Row(
              children: [
                GfSymbol('maximize', size: 22),
                const SizedBox(width: 12),
                Expanded(child: GfText(strings.viewLarger)),
              ],
            ),
          ),
          GfPopupMenuItem(
            value: 'rename',
            child: Row(
              children: [
                GfSymbol('pen-line', size: 22),
                const SizedBox(width: 12),
                Expanded(child: GfText(strings.rename)),
              ],
            ),
          ),
        ],
        GfPopupMenuItem(
          value: 'remove',
          destructive: true,
          child: Row(
            children: [
              GfSymbol('trash-2', size: 22),
              const SizedBox(width: 12),
              Expanded(child: GfText(strings.remove)),
            ],
          ),
        ),
      ],
    );
    if (!mounted || !collection.active) return;
    switch (action) {
      case 'preview':
        await showStickerPreview(context, item.url, collection: collection);
      case 'rename':
        await _rename(item);
      case 'remove':
        await _confirmRemove({item.name});
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = StickerStrings(context);
    final collection = ref.watch(stickerCollectionProvider);
    final busy = collection.busy || _uploading;
    final status = collection.loadingMine && !collection.mineLoaded
        ? const Center(child: GfProgressIndicator())
        : collection.mineError != null
        ? _status(
            stickerApiUnsupported(collection.mineError)
                ? strings.unsupported
                : strings.failed,
            retry: () => collection.loadMine(refresh: true),
          )
        : collection.mine.isEmpty
        ? _status(strings.emptyMine)
        : null;
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(
        GfSpace.sm,
        GfSpace.sm,
        GfSpace.sm,
        GfSpace.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(GfSpace.md + 2),
            decoration: BoxDecoration(
              color: colors.surfaceTonal,
              borderRadius: BorderRadius.circular(GfRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GfText(
                  strings.reorderHint,
                  style: typography.caption.copyWith(
                    height: 1.5,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: GfSpace.xs + 2),
                GfText(
                  strings.uploadHint,
                  style: typography.caption.copyWith(
                    height: 1.5,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: GfSpace.md),
          GfButton(
            label: strings.add,
            icon: const GfSymbol('plus', size: 20),
            variant: GfButtonVariant.tonal,
            expanded: true,
            onPressed: busy || stickerApiUnsupported(collection.mineError)
                ? null
                : _upload,
          ),
          if (_uploading) ...[
            const SizedBox(height: GfSpace.sm),
            const LinearProgressIndicator(),
          ],
          if (_uploadError != null) ...[
            const SizedBox(height: GfSpace.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: GfSpace.md,
                vertical: GfSpace.sm,
              ),
              decoration: BoxDecoration(
                color: colors.toneSoft(GfTone.error),
                borderRadius: BorderRadius.circular(GfRadius.md),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GfText(
                      _uploadError!,
                      style: typography.caption.copyWith(color: colors.error),
                    ),
                  ),
                  if (_retryFile != null) ...[
                    const SizedBox(width: GfSpace.sm),
                    GfButton(
                      label: strings.retry,
                      variant: GfButtonVariant.ghost,
                      size: GfButtonSize.small,
                      onPressed: busy ? null : () => _upload(retry: true),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
    return Scaffold(
      appBar: GfAppBar(
        title: GfText(strings.title),
        actions: [
          TextButton(
            onPressed: collection.mine.isEmpty || busy
                ? null
                : () => setState(() {
                    _selecting = !_selecting;
                    _selected.clear();
                  }),
            child: GfText(_selecting ? strings.done : strings.select),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => collection.loadMine(refresh: true),
                child: ReorderableListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
                  header: Column(
                    children: [
                      header,
                      if (collection.busy)
                        const LinearProgressIndicator(minHeight: 2),
                    ],
                  ),
                  footer: status == null
                      ? null
                      : Padding(
                          padding: const EdgeInsets.all(24),
                          child: status,
                        ),
                  buildDefaultDragHandles: false,
                  itemCount: status == null ? collection.mine.length : 0,
                  onReorderItem: (from, to) {
                    if (!busy && !_selecting) {
                      _run(() => collection.reorder(from, to));
                    }
                  },
                  itemBuilder: (context, index) {
                    final item = collection.mine[index];
                    return ListTile(
                      key: ValueKey(item.name),
                      leading: IgnorePointer(
                        child: Opacity(
                          opacity: item.isAvailable ? 1 : 0.4,
                          child: StickerImage(
                            name: item.name,
                            url: item.url,
                            label: strings.displayLabel(item),
                            collectible: false,
                            excludeSemantics: true,
                            size: 48,
                          ),
                        ),
                      ),
                      title: GfText(
                        strings.displayLabel(item),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: item.isAvailable
                          ? null
                          : GfText(
                              item.reviewStatus == 'pending'
                                  ? strings.reviewPending
                                  : item.reviewStatus == 'rejected'
                                  ? strings.reviewRejected
                                  : strings.unavailable,
                              style: TextStyle(
                                fontSize: 13,
                                color: GfTheme.colorsOf(context).iconMuted,
                              ),
                            ),
                      onTap: busy || (!_selecting && !item.isAvailable)
                          ? null
                          : () {
                              if (_selecting) {
                                setState(
                                  () => _selected.contains(item.name)
                                      ? _selected.remove(item.name)
                                      : _selected.add(item.name),
                                );
                              } else {
                                showStickerPreview(
                                  context,
                                  item.url,
                                  collection: collection,
                                );
                              }
                            },
                      trailing: _selecting
                          ? Checkbox(
                              value: _selected.contains(item.name),
                              onChanged: busy
                                  ? null
                                  : (value) => setState(
                                      () => value!
                                          ? _selected.add(item.name)
                                          : _selected.remove(item.name),
                                    ),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  constraints: const BoxConstraints.tightFor(
                                    width: 48,
                                    height: 48,
                                  ),
                                  tooltip: strings.actions(
                                    strings.displayLabel(item),
                                  ),
                                  icon: const GfSymbol('ellipsis', size: 22),
                                  onPressed: busy ? null : () => _actions(item),
                                ),
                                ReorderableDragStartListener(
                                  index: index,
                                  enabled: !busy,
                                  child: const SizedBox(
                                    width: 48,
                                    height: 48,
                                    child: Center(
                                      child: GfSymbol(
                                        'grip-vertical',
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    );
                  },
                ),
              ),
            ),
            if (_selecting)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceRaised,
                  border: Border(
                    top: BorderSide(
                      color: colors.separator,
                      width: gfHairline(context),
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    GfSpace.gutter,
                    GfSpace.sm + 2,
                    GfSpace.gutter,
                    GfSpace.gutter,
                  ),
                  child: GfButton(
                    label: '${strings.remove} (${_selected.length})',
                    icon: const GfSymbol('trash-2', size: 20),
                    variant: GfButtonVariant.danger,
                    expanded: true,
                    onPressed: _selected.isEmpty || busy
                        ? null
                        : () => _confirmRemove({..._selected}),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _status(String message, {VoidCallback? retry}) => GfEmpty(
    message: message == StickerStrings(context).emptyMine
        ? StickerStrings(context).mine
        : StickerStrings(context).unavailable,
    description: message,
    symbol: message == StickerStrings(context).emptyMine
        ? 'sticker-smile'
        : 'smile',
    action: retry == null
        ? null
        : GfButton(
            label: StickerStrings(context).retry,
            variant: GfButtonVariant.outline,
            onPressed: retry,
          ),
  );
}

/// Keep a failed rename editable, and discard its private label with its owner.
class _StickerRenameDialog extends ConsumerStatefulWidget {
  const _StickerRenameDialog({required this.item, required this.collection});
  final StickerItemPayload item;
  final StickerCollection collection;

  @override
  ConsumerState<_StickerRenameDialog> createState() =>
      _StickerRenameDialogState();
}

class _StickerRenameDialogState extends ConsumerState<_StickerRenameDialog> {
  TextEditingController? _controller;
  bool _saving = false;
  bool _closing = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= TextEditingController(
      text: StickerStrings(context).displayLabel(widget.item),
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !widget.collection.active) return;
    final strings = StickerStrings(context);
    final name = _controller!.text.trim();
    if (name == strings.displayLabel(widget.item)) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.collection.save(
        stickerName: widget.item.name,
        displayName: name,
      );
      if (mounted && widget.collection.active) Navigator.pop(context);
    } catch (error) {
      if (mounted && widget.collection.active) {
        setState(() => _error = strings.failure(error));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!identical(ref.watch(stickerCollectionProvider), widget.collection) ||
        !widget.collection.active) {
      if (!_closing) {
        _closing = true;
        final route = ModalRoute.of(context);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (route?.isActive == true) route!.navigator?.removeRoute(route);
        });
      }
      return const SizedBox.shrink();
    }
    final strings = StickerStrings(context);
    return PopScope(
      canPop: !_saving,
      child: GfAlertDialog(
        title: GfText(strings.rename),
        content: GfInput(
          controller: _controller,
          autofocus: true,
          enabled: !_saving,
          maxLength: 64,
          labelText: strings.name,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(errorText: _error, errorMaxLines: 4),
        ),
        actions: [
          GfButton(
            label: MaterialLocalizations.of(context).cancelButtonLabel,
            variant: GfButtonVariant.ghost,
            onPressed: _saving ? null : () => Navigator.pop(context),
          ),
          GfButton(
            label: strings.done,
            loading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}
