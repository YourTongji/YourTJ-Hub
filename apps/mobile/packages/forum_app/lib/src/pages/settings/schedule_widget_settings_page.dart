import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../app_config.dart';
import '../../campus_widget/schedule_widget_projection.dart';
import '../../current_user.dart';
import '../../offline/campus_snapshot_store.dart';
import '../../providers.dart';
import 'schedule_widget_transparency.dart';

const _privacyKey = 'schedule_widget_privacy_ack';

/// Home-screen widgets show course details outside the app. Ask once before
/// the first refresh or in-app placement; later calls resolve immediately.
Future<bool> confirmScheduleWidgetPrivacy(BuildContext context) async {
  final preferences = await SharedPreferences.getInstance();
  if (preferences.getBool(_privacyKey) == true) return true;
  if (!context.mounted) return false;
  final l = AppLocalizations.of(context);
  final accepted = await showGfAlertDialog<bool>(
    context,
    builder: (context) => GfAlertDialog(
      title: GfText(l.scheduleWidgetSettingsTitle),
      content: GfText(l.scheduleWidgetPrivacyDescription),
      actions: [
        GfButton(
          label: l.commonCancel,
          variant: GfButtonVariant.ghost,
          onPressed: () => Navigator.pop(context, false),
        ),
        GfButton(
          label: l.commonConfirm,
          onPressed: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  if (accepted == true) await preferences.setBool(_privacyKey, true);
  return accepted == true;
}

class ScheduleWidgetSettingsPage extends ConsumerStatefulWidget {
  const ScheduleWidgetSettingsPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  ConsumerState<ScheduleWidgetSettingsPage> createState() =>
      _ScheduleWidgetSettingsPageState();
}

class _ScheduleWidgetSettingsPageState
    extends ConsumerState<ScheduleWidgetSettingsPage> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ackPrivacy());
  }

  Future<bool> _ackPrivacy() => confirmScheduleWidgetPrivacy(context);

  Future<void> _refresh() async {
    if (_busy || !await _ackPrivacy() || !mounted || _busy) return;
    final store = ref.read(campusSnapshotStoreProvider);
    final bridge = ref.read(scheduleWidgetBridgeProvider);
    final storeFence = store.generation;
    final bridgeFence = bridge.generation;
    final epoch = ref.read(offlineCacheEpochProvider);
    bool current() =>
        mounted &&
        storeFence == store.generation &&
        bridgeFence == bridge.generation &&
        epoch == ref.read(offlineCacheEpochProvider);
    setState(() => _busy = true);
    try {
      final user = await ref.read(currentUserProvider.future);
      if (user == null) throw StateError('No signed-in account');
      final scope = CampusCacheScope(
        site: Uri.parse(
          AppConfig.apiBaseUrl.isNotEmpty
              ? AppConfig.apiBaseUrl
              : GfApiClient.defaultBaseUrl,
        ).origin,
        accountId: user.id,
      );
      if (!current()) return;
      final snapshot = await store.read(scope);
      if (snapshot == null) throw StateError('No offline campus snapshot');
      CampusCalendarRules? calendarRules;
      try {
        calendarRules =
            (await ref.read(campusRepositoryProvider).calendarRules()).rules;
      } catch (_) {
        // Keep today's authoritative data and leave unresolved future days unknown.
      }
      if (!current()) return;
      await bridge.write(
        ScheduleWidgetProjection.fromSnapshot(
          snapshot,
          scope,
          calendarRules: calendarRules,
        ),
      );
      if (mounted) {
        showGfToast(
          context,
          AppLocalizations.of(context).scheduleWidgetRefresh,
        );
      }
    } catch (error) {
      if (mounted) showGfToast(context, '$error', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clear() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(scheduleWidgetBridgeProvider).clear();
      if (mounted) {
        showGfToast(
          context,
          AppLocalizations.of(context).scheduleWidgetCleared,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    return Scaffold(
      backgroundColor: colors.canvasGrouped,
      appBar: widget.embedded
          ? null
          : GfAppBar(
              title: GfText(l.scheduleWidgetSettingsTitle),
              backgroundColor: colors.canvasGrouped,
              showDivider: false,
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          GfSpace.gutter,
          GfSpace.md,
          GfSpace.gutter,
          GfSpace.xxxl,
        ),
        children: [
          const GfListSection(
            margin: EdgeInsets.zero,
            children: [ScheduleWidgetTransparency()],
          ),
          const SizedBox(height: GfSpace.section),
          GfListSection(
            dividerIndent: GfListSection.iconRowIndent,
            footer: l.scheduleWidgetPrivacyDescription,
            margin: EdgeInsets.zero,
            children: [
              GfSettingRow(
                symbol: 'refresh-cw',
                title: l.scheduleWidgetRefresh,
                onTap: _busy ? null : _refresh,
              ),
              GfSettingRow(
                symbol: 'trash-2',
                title: l.scheduleWidgetClear,
                destructive: true,
                onTap: _busy ? null : _clear,
              ),
            ],
          ),
          const SizedBox(height: GfSpace.section),
          GfListSection(
            header: l.scheduleWidgetDiagnostics,
            margin: EdgeInsets.zero,
            children: [
              Padding(
                padding: const EdgeInsets.all(GfSpace.lg),
                child: GfText(
                  l.scheduleWidgetDiagnosticsDescription,
                  style: typography.small.copyWith(color: colors.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
