import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../l10n/app_localizations.dart';

/// Campus tools that open their own pages, shared by the landing shortcuts
/// and the dock's long-press menu so each keeps one glyph everywhere.
List<(String symbol, String label, String route)> campusTools(
  AppLocalizations l10n,
) => [
  ('book-open', l10n.campusCourseReviews, '/courses'),
  ('calendar-days', l10n.scheduleTitle, '/schedule'),
  // Wiki pages are documents; the Wiki home marks them the same way.
  ('file-text', l10n.wikiTitle, '/wiki'),
];

/// Real campus destinations at the top of the campus landing page.
class CampusShortcuts extends StatelessWidget {
  const CampusShortcuts({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final tones = [colors.primary, colors.success, colors.warning];
    final entries = [
      for (final (index, (symbol, label, route)) in campusTools(l10n).indexed)
        (symbol, label, route, tones[index]),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 320 ||
            MediaQuery.textScalerOf(context).scale(16) > 22;
        Widget buildTile(
          String symbol,
          String label,
          String route,
          Color tone,
        ) => Semantics(
          button: true,
          label: label,
          onTap: () => context.push(route),
          child: ExcludeSemantics(
            child: Material(
              color: colors.surfaceTonal,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(GfRadius.lg),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.push(route),
                child: Padding(
                  padding: stacked
                      ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                      : const EdgeInsets.all(14),
                  child: stacked
                      ? Row(
                          children: [
                            GfIconTile(symbol, color: tone, size: 40),
                            const SizedBox(width: 14),
                            Expanded(
                              child: GfText(
                                label,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            GfSymbol(
                              'chevron-right',
                              size: 20,
                              color: colors.textSecondary,
                            ),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            GfIconTile(symbol, color: tone, size: 44),
                            const SizedBox(height: 12),
                            GfText(
                              label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14.5,
                                height: 1.3,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        );

        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                buildTile(
                  entries[i].$1,
                  entries[i].$2,
                  entries[i].$3,
                  entries[i].$4,
                ),
              ],
            ],
          );
        }

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(
                  child: buildTile(
                    entries[i].$1,
                    entries[i].$2,
                    entries[i].$3,
                    entries[i].$4,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
