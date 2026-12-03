import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../schedule/schedule_sync.dart';

class ScheduleSyncPanel extends ConsumerWidget {
  const ScheduleSyncPanel({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(scheduleSyncControllerProvider);
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final type = GfTheme.typographyOf(context);
    BoxDecoration tonalCard(BuildContext context) => BoxDecoration(
      color: colors.surfaceTonal,
      borderRadius: BorderRadius.circular(GfRadius.lg),
      border: colors.isDark
          ? Border.all(color: colors.separator, width: gfHairline(context))
          : null,
    );
    return ListenableBuilder(
      listenable: Listenable.merge([
        sync.conflicts,
        sync.drafts,
        sync.needsAdoption,
        sync.blocked,
      ]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sync.needsAdoption.value)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(GfSpace.lg),
              decoration: tonalCard(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GfText(
                    l.planSyncAdoptHint,
                    style: type.small.copyWith(color: colors.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  GfButton(
                    label: l.planSyncAdopt,
                    variant: GfButtonVariant.tonal,
                    size: GfButtonSize.small,
                    onPressed: sync.adoptLocal,
                  ),
                ],
              ),
            ),
          if (sync.blocked.value)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.toneSoft(GfTone.error),
                borderRadius: BorderRadius.circular(GfRadius.md),
              ),
              child: GfText(
                sync.blockedReason.value == 'rejected'
                    ? l.planSyncRejected
                    : l.planSyncCapacity,
                style: type.small.copyWith(color: colors.error),
              ),
            ),
          for (final conflict in sync.conflicts.value)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ConflictCard(
                key: ValueKey('${conflict.id}:${conflict.remote?.revision}'),
                sync: sync,
                conflict: conflict,
              ),
            ),
          if (sync.drafts.value.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(GfSpace.lg),
              decoration: tonalCard(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GfText(l.planSyncDrafts, style: type.title3),
                  const SizedBox(height: 4),
                  GfText(
                    l.planSyncDraftHint,
                    style: type.caption.copyWith(color: colors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in sync.drafts.value.entries)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          GfText(entry.value.name, style: type.bodyStrong),
                          GfButton(
                            label: l.planSyncRestore,
                            variant: GfButtonVariant.tonal,
                            size: GfButtonSize.small,
                            onPressed: () => sync.restoreDraft(entry.key),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ConflictCard extends StatefulWidget {
  const _ConflictCard({super.key, required this.sync, required this.conflict});
  final ScheduleSyncController sync;
  final PlanSyncConflict conflict;
  @override
  State<_ConflictCard> createState() => _ConflictCardState();
}

class _ConflictCardState extends State<_ConflictCard> {
  final _choices = <String, String>{};
  bool _busy = false;
  String _describe(Object? value, AppLocalizations l) {
    if (value == null) return l.planSyncDeleted;
    if (value is List) return value.map((v) => _describe(v, l)).join(', ');
    if (value is Map) {
      if (value['course'] is Map) {
        return '${(value['course'] as Map)['courseName']}: ${_describe(value['selected'], l)}';
      }
      if (value['courses'] is Map) {
        return [
          value['name'],
          ...(value['courses'] as Map).values.map((v) => _describe(v, l)),
          ...(value['events'] as Map).values.map((v) => _describe(v, l)),
        ].join('\n');
      }
      return [
        value['label'],
        value['day'],
        value['sections'],
        value['weeks'],
      ].where((v) => v != null).map((v) => _describe(v, l)).join(' · ');
    }
    return '$value';
  }

  String _label(List<String> path, AppLocalizations l) {
    if (path.isEmpty) return l.planSyncPlan;
    if (path.first == 'courses') return '${l.planSyncCourse} ${path[1]}';
    return switch (path.last) {
      'name' => l.planSyncName,
      'createdAt' => l.planSyncCreatedAt,
      'label' => l.planSyncLabel,
      'day' => l.planSyncDay,
      'sections' => l.planSyncSections,
      'weeks' => l.planSyncWeeks,
      _ => l.planSyncEvent,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context), c = widget.conflict;
    final colors = GfTheme.colorsOf(context);
    final type = GfTheme.typographyOf(context);
    return Container(
      padding: const EdgeInsets.all(GfSpace.lg),
      decoration: BoxDecoration(
        color: colors.surfaceTonal,
        borderRadius: BorderRadius.circular(GfRadius.lg),
        border: colors.isDark
            ? Border.all(color: colors.separator, width: gfHairline(context))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GfText(
            '${l.planSyncTitle} · ${c.local?.name ?? c.remote?.plan.name ?? c.base?.name ?? ''}',
            style: type.title3,
          ),
          const SizedBox(height: 4),
          GfText(
            l.planSyncBody,
            style: type.small.copyWith(color: colors.textSecondary),
          ),
          for (final field in c.fields) ...[
            const SizedBox(height: 12),
            GfText(_label(field.path, l), style: type.bodyStrong),
            const SizedBox(height: 6),
            for (final side in ['local', 'remote'])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: _choices[jsonEncode(field.path)] == side
                      ? colors.primarySoft
                      : colors.surfaceGrouped,
                  borderRadius: BorderRadius.circular(GfRadius.md),
                  clipBehavior: Clip.antiAlias,
                  child: GfSettingRow(
                    title: side == 'local' ? l.planSyncLocal : l.planSyncRemote,
                    description: _describe(
                      side == 'local' ? field.local : field.remote,
                      l,
                    ),
                    onTap: _busy
                        ? null
                        : () => setState(
                            () => _choices[jsonEncode(field.path)] = side,
                          ),
                    trailing: Checkbox(
                      value: _choices[jsonEncode(field.path)] == side,
                      activeColor: colors.primary,
                      checkColor: colors.primaryContent,
                      onChanged: _busy
                          ? null
                          : (_) => setState(
                              () => _choices[jsonEncode(field.path)] = side,
                            ),
                    ),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 10),
          GfButton(
            label: l.planSyncApply,
            loading: _busy,
            expanded: true,
            onPressed:
                _busy ||
                    c.fields.any(
                      (f) => !_choices.containsKey(jsonEncode(f.path)),
                    )
                ? null
                : () async {
                    setState(() => _busy = true);
                    await widget.sync.resolveConflict(c.id, _choices);
                    if (mounted) setState(() => _busy = false);
                  },
          ),
        ],
      ),
    );
  }
}
