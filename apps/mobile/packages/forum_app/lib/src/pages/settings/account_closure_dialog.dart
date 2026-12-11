import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';

class AccountClosureDialog extends StatefulWidget {
  const AccountClosureDialog({super.key});
  @override
  State<AccountClosureDialog> createState() => _AccountClosureDialogState();
}

class _AccountClosureDialogState extends State<AccountClosureDialog> {
  final _password = TextEditingController();
  String _mode = 'anonymize';
  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    return Dialog(
      backgroundColor: colors.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(GfRadius.xl),
        side: colors.isDark
            ? BorderSide(color: colors.separator, width: gfHairline(context))
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: GfSpace.xxl,
        vertical: GfSpace.xxl,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: GfAlertDialog(
          title: GfText(l10n.settingsCloseAccount),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GfText(l10n.settingsCloseAccountWarning),
              const SizedBox(height: GfSpace.lg),
              GfDropdownButtonFormField<String>(
                initialValue: _mode,
                isExpanded: true,
                itemHeight: null,
                borderRadius: BorderRadius.circular(GfRadius.lg),
                icon: const GfSymbol('chevron-down', size: 20),
                items: [
                  DropdownMenuItem(
                    value: 'anonymize',
                    child: GfText(l10n.settingsCloseKeepContent),
                  ),
                  DropdownMenuItem(
                    value: 'delete',
                    child: GfText(l10n.settingsCloseDeleteContent),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _mode = value);
                },
              ),
              const SizedBox(height: GfSpace.lg),
              GfInput(
                controller: _password,
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                labelText: l10n.authPassword,
              ),
            ],
          ),
          actions: [
            GfButton(
              label: l10n.commonCancel,
              variant: GfButtonVariant.ghost,
              onPressed: () => Navigator.pop(context),
            ),
            GfButton(
              label: l10n.settingsCloseAccount,
              variant: GfButtonVariant.danger,
              onPressed: _password.text.isEmpty
                  ? null
                  : () => Navigator.pop(context, (
                      mode: _mode,
                      password: _password.text,
                    )),
            ),
          ],
        ),
      ),
    );
  }
}
