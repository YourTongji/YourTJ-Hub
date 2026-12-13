import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';

/// Shared by both forum lists. A standalone category route can sit outside
/// the shell's Scaffold, so this pane supplies its own material text style.
class TopicSelectionPrompt extends StatelessWidget {
  const TopicSelectionPrompt({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    return Material(
      color: colors.canvasGrouped,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GfGlassSurface.regular(
                shape: GfGlassShape.circle,
                elevation: false,
                padding: const EdgeInsets.all(16),
                child: GfSymbol(
                  'message-circle',
                  size: 28,
                  color: colors.iconMuted,
                ),
              ),
              const SizedBox(height: 12),
              GfText(
                AppLocalizations.of(context).topicSelectionPrompt,
                textAlign: TextAlign.center,
                style: GfTheme.typographyOf(
                  context,
                ).bodyStrong.copyWith(color: colors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
