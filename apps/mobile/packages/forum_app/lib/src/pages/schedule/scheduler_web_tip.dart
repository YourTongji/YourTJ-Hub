import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../l10n/app_localizations.dart';
import '../../app_config.dart';

/// Public destination; no native credential is passed to the browser.
final fullSchedulerUri = Uri.parse(
  AppConfig.apiBaseUrl.isEmpty ? 'https://f.yourtj.de' : AppConfig.apiBaseUrl,
).resolve('/schedule');

class SchedulerWebTip extends StatelessWidget {
  const SchedulerWebTip({super.key, this.onOpen});
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: Tooltip(
        message: l10n.schedulerWebTitle,
        child: GfButton(
          icon: const GfSymbol('external-link', size: 16),
          label: l10n.scheduleOpenWebShort,
          variant: GfButtonVariant.ghost,
          size: GfButtonSize.small,
          onPressed:
              onOpen ??
              () async {
                try {
                  if (await launchUrl(
                    fullSchedulerUri,
                    mode: LaunchMode.externalApplication,
                  )) {
                    return;
                  }
                } catch (_) {
                  /* Report a failed browser handoff below. */
                }
                if (context.mounted) {
                  showGfToast(context, l10n.commonRetry, error: true);
                }
              },
        ),
      ),
    );
  }
}
