import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import 'schedule_export_service.dart';

/// Floating right-edge Liquid Glass action corridor rendered inside the `9.5%`
/// `railSlot` of [GfAdaptiveSplitView] (`preset: GfSplitPreset.schedule`) on
/// `DuoInnerLandscape`.
///
/// Clears both the top-right radial HUD and bottom thumb-arc safe area.
class ScheduleSideActions extends StatelessWidget {
  const ScheduleSideActions({
    super.key,
    required this.onAddCustomEvent,
    required this.onExportAction,
    this.outdated = false,
    this.onSyncLatest,
  });

  static const Key railActionsKey = ValueKey<String>('schedule-side-actions');

  final VoidCallback onAddCustomEvent;
  final ValueChanged<ScheduleExportAction> onExportAction;
  final bool outdated;
  final VoidCallback? onSyncLatest;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    return SafeArea(
      left: false,
      right: false,
      child: Padding(
        key: railActionsKey,
        padding: EdgeInsets.fromLTRB(
          10,
          12,
          10,
          16 + (padding.bottom > 0 ? 0 : 8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            if (outdated && onSyncLatest != null) ...<Widget>[
              GfGlassIconButton.tinted(
                symbol: 'refresh-cw',
                tooltip: l10n.scheduleSyncLatest,
                onPressed: onSyncLatest,
              ),
              const SizedBox(height: 10),
            ],
            GfGlassIconButton.regular(
              symbol: 'plus',
              tooltip: l10n.scheduleAddCustomEvent,
              onPressed: onAddCustomEvent,
            ),
            const SizedBox(height: 10),
            Builder(
              builder: (BuildContext anchorContext) =>
                  GfGlassIconButton.regular(
                    symbol: 'share-2',
                    tooltip: l10n.scheduleExportPng,
                    onPressed: () => showScheduleExportPopover(
                      context: context,
                      anchorContext: anchorContext,
                      onExportAction: onExportAction,
                    ),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Anchored Liquid Glass export menu (PNG screenshot / UTF-8 BOM CSV).
Future<void> showScheduleExportPopover({
  required BuildContext context,
  required BuildContext anchorContext,
  required ValueChanged<ScheduleExportAction> onExportAction,
}) async {
  final AppLocalizations l10n = AppLocalizations.of(context);
  final ScheduleExportAction? selected =
      await showGfPopoverMenu<ScheduleExportAction>(
        context,
        anchorContext: anchorContext,
        items: <GfPopoverMenuItem<ScheduleExportAction>>[
          GfPopoverMenuItem<ScheduleExportAction>(
            value: ScheduleExportAction.png,
            label: l10n.scheduleExportPng,
            symbol: 'image',
          ),
          GfPopoverMenuItem<ScheduleExportAction>(
            value: ScheduleExportAction.csv,
            label: l10n.scheduleExportCsv,
            symbol: 'file-text',
          ),
        ],
      );
  if (selected != null) onExportAction(selected);
}

/// Floating Liquid Glass action & conflict status bar shown at the bottom of
/// compact/portrait schedule views, clearing the bottom safe area & dock and
/// auto-hiding while the software keyboard is active.
class ScheduleFloatingStatusBar extends StatelessWidget {
  const ScheduleFloatingStatusBar({
    super.key,
    required this.conflictCount,
    required this.onTapConflicts,
    required this.onAddCustomEvent,
    required this.onExportAction,
  });

  static const Key barKey = ValueKey<String>('schedule-floating-status-bar');

  final int conflictCount;
  final VoidCallback onTapConflicts;
  final VoidCallback onAddCustomEvent;
  final ValueChanged<ScheduleExportAction> onExportAction;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final EdgeInsets safe = MediaQuery.paddingOf(context);
    final bool hasConflicts = conflictCount > 0;
    return Padding(
      key: barKey,
      padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + safe.bottom),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (hasConflicts) ...<Widget>[
            Flexible(
              child: GfFloatingStatusPill(
                label: '${l10n.scheduleConflictBadge} · $conflictCount',
                symbol: 'circle-alert',
                tone: GfTone.error,
                onPressed: onTapConflicts,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: GfGlassPillButton(
              variant: GfGlassVariant.tinted,
              tooltip: l10n.scheduleAddCustomEvent,
              onPressed: onAddCustomEvent,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const GfSymbol('plus', size: GfIconSize.md),
                  const SizedBox(width: GfSpace.xs),
                  Flexible(
                    child: GfText(
                      l10n.scheduleAddCustomEvent,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Builder(
            builder: (BuildContext anchorContext) => GfGlassIconButton.regular(
              symbol: 'share-2',
              tooltip: l10n.scheduleExportCsv,
              onPressed: () => showScheduleExportPopover(
                context: context,
                anchorContext: anchorContext,
                onExportAction: onExportAction,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
