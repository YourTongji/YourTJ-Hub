import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';

/// Reauthentication requested by the existing content deletion rate guard.
Future<String?> showContentPasswordDialog(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  var enteredPassword = '';
  return showGfAlertDialog<String>(
    context,
    barrierDismissible: true,
    builder: (context) => GfAlertDialog(
      title: GfText(l10n.contentPassword),
      content: GfInput(
        labelText: l10n.contentPassword,
        onChanged: (value) => enteredPassword = value,
        obscureText: true,
        autofocus: true,
        autofillHints: const [AutofillHints.password],
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        GfDialogAction(
          onPressed: () => Navigator.pop(context),
          child: GfText(l10n.commonCancel),
        ),
        GfDialogAction(
          filled: true,
          onPressed: () => Navigator.pop(context, enteredPassword),
          child: GfText(l10n.commonConfirm),
        ),
      ],
    ),
  );
}
