import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import '../../l10n/app_localizations.dart';
import '../app_locale.dart';

Future<void> showAppLanguagePicker(BuildContext context) =>
    showGfBottomSheet<void>(
      context,
      showDragHandle: true,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final l10n = AppLocalizations.of(context);
          final colors = GfTheme.colorsOf(context);
          final selected =
              ref.watch(appLocaleProvider)?.languageCode ?? 'system';
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: GfSpace.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GfSheetHeader(title: l10n.settingsAppLanguage),
                GfListSection(
                  children: [
                    for (final entry in {
                      'system': l10n.settingsLanguageSystem,
                      ...appLanguageNames,
                    }.entries)
                      Semantics(
                        selected: selected == entry.key,
                        child: GfSettingRow(
                          title: entry.value,
                          trailing: selected == entry.key
                              ? GfSymbol(
                                  'check',
                                  size: 18,
                                  color: colors.primary,
                                )
                              : const SizedBox.shrink(),
                          onTap: () {
                            ref
                                .read(appLocaleProvider.notifier)
                                .setLocale(normalizeAppLocale(entry.key));
                            Navigator.pop(context);
                          },
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
