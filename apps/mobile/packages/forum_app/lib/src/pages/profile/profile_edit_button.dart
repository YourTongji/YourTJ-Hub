import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../../l10n/app_localizations.dart';

class ProfileEditButton extends StatelessWidget {
  const ProfileEditButton({super.key, required this.onPressed, this.label});
  final VoidCallback onPressed;
  final String? label;
  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final typography = GfTheme.typographyOf(context);
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(88, 36),
        padding: const EdgeInsets.symmetric(
          horizontal: GfSpace.lg,
          vertical: GfSpace.xs + 2,
        ),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: const StadiumBorder(),
        foregroundColor: colors.textPrimary,
        side: BorderSide(color: colors.outline),
        textStyle: typography.subhead.copyWith(fontWeight: FontWeight.w700),
      ),
      onPressed: onPressed,
      child: GfText(
        label ?? AppLocalizations.of(context).settingsEditProfile,
        textAlign: TextAlign.center,
      ),
    );
  }
}
