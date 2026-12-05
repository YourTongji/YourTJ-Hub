import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../offline/drift_cache.dart';
import '../../storage/device_storage.dart';
import '../../storage/storage_providers.dart';
import '../../storage/storage_strings.dart';

class StorageSettingsPanel extends ConsumerStatefulWidget {
  const StorageSettingsPanel({
    super.key,
    this.controller,
    this.signedIn = false,
  });
  final ScrollController? controller;
  final bool signedIn;
  @override
  ConsumerState<StorageSettingsPanel> createState() =>
      _StorageSettingsPanelState();
}

class _StorageSettingsPanelState extends ConsumerState<StorageSettingsPanel> {
  DeviceStorageUsage? _usage;
  bool _loading = true, _busy = false, _failed = false;
  final _selected = {
    CacheCategory.forum,
    CacheCategory.chat,
    CacheCategory.media,
  };
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final usage = await ref.read(deviceStorageProvider).usage();
      if (mounted) {
        setState(() {
          _usage = usage;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _confirm({
    required String title,
    required String content,
    bool danger = false,
  }) async =>
      await showGfAlertDialog<bool>(
        context,
        builder: (ctx) => GfAlertDialog(
          title: GfText(title),
          content: SingleChildScrollView(child: GfText(content)),
          actions: [
            GfButton(
              label: StorageStrings(context).cancel,
              variant: GfButtonVariant.ghost,
              onPressed: () => Navigator.pop(ctx, false),
            ),
            GfButton(
              label: StorageStrings(context).confirm,
              variant: danger
                  ? GfButtonVariant.danger
                  : GfButtonVariant.primary,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _clear({bool retry = false}) async {
    if (_busy) return;
    final s = StorageStrings(context);
    if (!retry &&
        !await _confirm(
          title: s.clearConfirm,
          content:
              '${_selected.map(s.category).join('、')}\n\n${s.preserve}${_selected.contains(CacheCategory.campus) ? '\n\n${s.campusHint}' : ''}',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final service = ref.read(deviceStorageProvider);
      final result = retry
          ? await service.resume()
          : await service.clear(Set.of(_selected));
      if (!mounted) return;
      showGfToast(
        context,
        result.succeeded ? s.cleared : s.failed,
        error: !result.succeeded,
      );
      await _load();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (_busy || _usage == null) return;
    final s = StorageStrings(context), u = _usage!;
    if (!await _confirm(
      title: s.reset,
      content: [
        s.workSummary(
          u.drafts,
          u.chatDrafts,
          u.plans,
          u.unsyncedPlans,
          u.recoveryPlans,
        ),
        if (u.legacyPlans > 0) s.recovery(u.legacyPlans),
        s.resetHint,
        s.resetConfirm,
      ].join('\n\n'),
      danger: true,
    )) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(deviceStorageProvider).reset();
      if (!mounted) return;
      showGfToast(context, s.resetDone);
      context.go('/settings');
      await _load();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = StorageStrings(context), u = _usage;
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    final muted = typography.caption.copyWith(color: colors.textSecondary);
    return ListView(
      controller: widget.controller,
      padding: const EdgeInsets.fromLTRB(
        GfSpace.gutter,
        GfSpace.md,
        GfSpace.gutter,
        GfSpace.xxxl,
      ),
      children: [
        GfListSection(
          header: s.total,
          footer: s.accounting,
          margin: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.all(GfSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_loading)
                    GfText(
                      s.calculating,
                      style: typography.body.copyWith(
                        color: colors.textSecondary,
                      ),
                    )
                  else if (u != null)
                    GfText(
                      storageSize(u.physicalCacheBytes),
                      style: typography.display.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  if (_failed) ...[
                    const SizedBox(height: GfSpace.md),
                    GfStatusMessage(message: s.unavailable),
                    const SizedBox(height: GfSpace.sm),
                    GfButton(
                      label: s.retry,
                      variant: GfButtonVariant.secondary,
                      size: GfButtonSize.small,
                      onPressed: _busy ? null : _load,
                    ),
                  ],
                  if (u != null && u.pending.isNotEmpty) ...[
                    const SizedBox(height: GfSpace.md),
                    GfStatusMessage(message: s.failed),
                    const SizedBox(height: GfSpace.sm),
                    GfButton(
                      label: s.retry,
                      variant: GfButtonVariant.secondary,
                      size: GfButtonSize.small,
                      onPressed: _busy ? null : () => _clear(retry: true),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: GfSpace.section),
        GfListSection(
          header: s.cache,
          footer: s.preserve,
          margin: EdgeInsets.zero,
          children: [
            for (final category in CacheCategory.values)
              _StorageCategoryRow(
                title: s.category(category),
                description: category == CacheCategory.campus
                    ? s.campusHint
                    : null,
                sizeLabel: u == null
                    ? '—'
                    : storageSize(u.cacheBytes[category] ?? 0),
                selected: _selected.contains(category),
                enabled: !_busy,
                onChanged: (value) => setState(() {
                  value
                      ? _selected.add(category)
                      : _selected.remove(category);
                }),
              ),
          ],
        ),
        const SizedBox(height: GfSpace.md),
        GfButton(
          label: _busy ? s.calculating : s.clear,
          variant: GfButtonVariant.tonal,
          size: GfButtonSize.large,
          expanded: true,
          loading: _busy,
          onPressed: _busy || _selected.isEmpty || _loading ? null : _clear,
        ),
        const SizedBox(height: GfSpace.section),
        GfListSection(
          header: s.localWork,
          footer: s.excluded,
          margin: EdgeInsets.zero,
          children: [
            if (u != null)
              Padding(
                padding: const EdgeInsets.all(GfSpace.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: GfText(
                            s.workSummary(
                              u.drafts,
                              u.chatDrafts,
                              u.plans,
                              u.unsyncedPlans,
                              u.recoveryPlans,
                            ),
                            style: typography.small,
                          ),
                        ),
                        const SizedBox(width: GfSpace.md),
                        GfText(
                          storageSize(u.workBytes),
                          style: typography.subhead.copyWith(
                            color: colors.textSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    if (u.legacyPlans > 0) ...[
                      const SizedBox(height: GfSpace.xs),
                      GfText(s.recovery(u.legacyPlans), style: muted),
                    ],
                  ],
                ),
              ),
            if (widget.signedIn)
              GfSettingRow(
                symbol: 'file-text',
                title: s.drafts,
                onTap: _busy ? null : () => context.push('/drafts'),
              ),
            GfSettingRow(
              symbol: 'calendar-days',
              title: s.plans,
              onTap: _busy ? null : () => context.push('/schedule'),
            ),
          ],
        ),
        const SizedBox(height: GfSpace.section),
        GfListSection(
          header: s.reset,
          footer: s.resetHint,
          margin: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.all(GfSpace.md),
              child: GfButton(
                label: s.reset,
                variant: GfButtonVariant.dangerSoft,
                size: GfButtonSize.large,
                expanded: true,
                onPressed: _busy || u == null ? null : _reset,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StorageCategoryRow extends StatelessWidget {
  const _StorageCategoryRow({
    required this.title,
    this.description,
    required this.sizeLabel,
    required this.selected,
    required this.enabled,
    required this.onChanged,
  });

  final String title;
  final String? description;
  final String sizeLabel;
  final bool selected;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    return MergeSemantics(
      child: InkWell(
        onTap: enabled ? () => onChanged(!selected) : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: GfControl.row),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              GfSpace.sm,
              GfSpace.sm,
              GfSpace.lg,
              GfSpace.sm,
            ),
            child: Row(
              children: [
                Checkbox(
                  value: selected,
                  onChanged: enabled
                      ? (value) => onChanged(value == true)
                      : null,
                ),
                const SizedBox(width: GfSpace.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GfText(title, style: typography.body),
                      if (description != null) ...[
                        const SizedBox(height: GfSpace.xxs),
                        GfText(
                          description!,
                          style: typography.caption.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: GfSpace.md),
                GfText(
                  sizeLabel,
                  style: typography.subhead.copyWith(
                    color: colors.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
