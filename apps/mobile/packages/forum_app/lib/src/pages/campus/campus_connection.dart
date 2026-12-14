import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../widgets/activation_email_action.dart';
import '../admin/admin_page.dart';
import '../settings/campus_cache_clear_tile.dart';
import 'campus_helpers.dart';
import 'campus_state.dart';

class CampusConnection extends ConsumerStatefulWidget {
  const CampusConnection({
    super.key,
    this.compact = false,
    this.onConfirmed,
    this.minSummaryHeight = 0,
  });
  final bool compact;

  /// Space for the identity and privacy notice before tabletop actions.
  final double minSummaryHeight;
  final VoidCallback? onConfirmed;
  @override
  ConsumerState<CampusConnection> createState() => _CampusConnectionState();
}

class _CampusConnectionState extends ConsumerState<CampusConnection> {
  final _cancel = CancelToken();
  @override
  void dispose() {
    _cancel.cancel();
    super.dispose();
  }

  bool _opening = false;
  Object? _error;
  Future<void> _authorize(String mode) async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _error = null;
    });
    final epoch = ref.read(offlineCacheEpochProvider);
    try {
      final uri = await ref
          .read(campusRepositoryProvider)
          .start(mode, cancelToken: _cancel);
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      // Cover the shell as well as its branch navigator: school credentials
      // must never share the screen with the retained campus dock.
      await Navigator.of(context, rootNavigator: true).push<bool>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => AdminPage(
            target: MobileWebTarget.campus,
            campusAuthorizationUrl: uri,
          ),
        ),
      );
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      await ref.read(campusControllerProvider.notifier).refresh();
    } catch (e) {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        setState(() => _error = e);
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _unbind(CampusBinding binding) async {
    final l = AppLocalizations.of(context);
    final epoch = ref.read(offlineCacheEpochProvider);
    final accepted = await showGfAlertDialog<bool>(
      context,
      builder: (context) => GfAlertDialog(
        title: GfText(l.campusUnbind),
        content: GfText(l.campusUnbindBody),
        actions: [
          GfButton(
            label: l.commonCancel,
            variant: GfButtonVariant.ghost,
            onPressed: () => Navigator.pop(context, false),
          ),
          GfButton(
            label: l.campusUnbind,
            variant: GfButtonVariant.danger,
            onPressed: () => Navigator.pop(context, true),
          ),
        ],
      ),
    );
    if (!mounted ||
        accepted != true ||
        epoch != ref.read(offlineCacheEpochProvider)) {
      return;
    }
    final controller = ref.read(campusControllerProvider.notifier);
    await controller.change(
      (cancel) =>
          controller.repository.unbind(binding.revision, cancelToken: cancel),
      widgetState: 'unbound',
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(offlineCacheEpochProvider, (_, _) {
      setState(() => _error = null);
    });
    final l = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final type = GfTheme.typographyOf(context);
    final state = ref.watch(campusControllerProvider);
    final binding = state.status?.binding;
    final candidate = state.status?.candidate;
    final busy = state.busy || _opening;
    final error = _error ?? state.error;
    final activationRequired =
        error is ApiException &&
        error.messageCode == 'permission.emailRequired';
    Widget errorBanner() => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.toneSoft(GfTone.error),
          borderRadius: BorderRadius.circular(GfRadius.md),
        ),
        child: GfText(
          campusError(l, error!),
          style: type.small.copyWith(color: colors.error),
        ),
      ),
    );
    if (widget.compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (candidate != null) ...[
            GfText(l.campusConfirmBody),
            const SizedBox(height: 8),
            GfText(candidate.maskedId, style: type.heading),
            const SizedBox(height: 12),
            GfButton(
              label: candidate.mode == 'reauthorize'
                  ? l.campusConfirmUpdate
                  : l.campusConfirmBinding,
              onPressed: busy
                  ? null
                  : () async {
                      final c = ref.read(campusControllerProvider.notifier);
                      final ok = await c.change(
                        (cancel) => c.repository.confirm(cancelToken: cancel),
                      );
                      if (mounted && ok) widget.onConfirmed?.call();
                    },
            ),
          ] else if (state.status?.enabled == false)
            GfText(l.campusDisabled)
          else if (binding == null)
            GfButton(
              label: l.campusBind,
              onPressed: busy ? null : () => _authorize('bind'),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GfText(l.campusAuthRequired),
            ),
            GfButton(
              label: l.campusReauthorize,
              onPressed: busy ? null : () => _authorize('reauthorize'),
            ),
          ],
          if (error != null) errorBanner(),
          if (activationRequired) ...[
            const SizedBox(height: 12),
            const ActivationEmailAction(),
          ],
        ],
      );
    }

    final status = binding == null
        ? null
        : GfSettingRow(
            symbol: 'graduation-cap',
            title: binding.maskedId,
            description: state.needsAuthorization ? l.campusAuthRequired : null,
          );
    final separate = status != null && widget.minSummaryHeight > 0;
    final List<Widget> connectionRows = [
      if (!separate) ?status,
      if (candidate != null)
        Padding(
          padding: const EdgeInsets.all(GfSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GfText(
                l.campusConfirmBody,
                style: type.small.copyWith(color: colors.textSecondary),
              ),
              const SizedBox(height: 6),
              GfText(candidate.maskedId, style: type.heading),
              const SizedBox(height: 12),
              GfButton(
                label: candidate.mode == 'reauthorize'
                    ? l.campusConfirmUpdate
                    : l.campusConfirmBinding,
                expanded: true,
                onPressed: busy
                    ? null
                    : () async {
                        final c = ref.read(campusControllerProvider.notifier);
                        final ok = await c.change(
                          (cancel) => c.repository.confirm(cancelToken: cancel),
                        );
                        if (mounted && ok) widget.onConfirmed?.call();
                      },
              ),
            ],
          ),
        )
      else if (state.status?.enabled == false)
        Padding(
          padding: const EdgeInsets.all(GfSpace.lg),
          child: GfText(
            l.campusDisabled,
            style: type.small.copyWith(color: colors.textSecondary),
          ),
        )
      else if (binding == null)
        Padding(
          padding: const EdgeInsets.all(GfSpace.lg),
          child: GfButton(
            label: l.campusBind,
            expanded: true,
            onPressed: busy ? null : () => _authorize('bind'),
          ),
        )
      else
        Padding(
          padding: const EdgeInsets.all(GfSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GfButton(
                label: l.campusReauthorize,
                expanded: true,
                onPressed: busy ? null : () => _authorize('reauthorize'),
              ),
              const SizedBox(height: 8),
              GfButton(
                label: l.campusReplace,
                variant: GfButtonVariant.secondary,
                expanded: true,
                onPressed: busy ? null : () => _authorize('replace'),
              ),
              const SizedBox(height: 8),
              GfButton(
                label: l.campusUnbind,
                variant: GfButtonVariant.dangerSoft,
                expanded: true,
                onPressed: busy ? null : () => _unbind(binding),
              ),
            ],
          ),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (separate)
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.minSummaryHeight),
            child: GfListSection(
              margin: EdgeInsets.zero,
              header: l.campusConnection,
              footer: l.campusPrivacy,
              children: [status],
            ),
          ),
        GfListSection(
          margin: EdgeInsets.zero,
          header: separate ? null : l.campusConnection,
          footer: separate ? null : l.campusPrivacy,
          children: connectionRows,
        ),
        const SizedBox(height: GfSpace.section),
        GfListSection(
          margin: EdgeInsets.zero,
          footer: binding != null ? l.campusUpstreamGaps : null,
          children: const [CampusCacheClearTile()],
        ),
        if (error != null) errorBanner(),
        if (activationRequired) ...[
          const SizedBox(height: 12),
          const ActivationEmailAction(),
        ],
      ],
    );
  }
}
