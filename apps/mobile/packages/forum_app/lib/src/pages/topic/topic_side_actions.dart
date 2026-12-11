import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';

/// Topic controls inside a verified native side pocket.
///
/// Renders detached circular Liquid Glass orbs ([GfGlassIconButton.regular]
/// for back, [GfGlassIconButton.tinted] for quick reply) and a single unified
/// [GfGlassSurface.regular] vertical capsule for floor + topic interactions —
/// zero nested `BackdropFilter`s (Zero Glass-on-Glass) while sharing the
/// enclosing [GfGlassGroup] backdrop capture. Short pockets scroll instead of
/// shrinking the 48px touch targets.
class TopicSideActions extends StatelessWidget {
  const TopicSideActions({
    super.key,
    required this.onBack,
    required this.actions,
    required this.currentNo,
    required this.maxNo,
    required this.onFloorTap,
    required this.onOpenReply,
  });

  final VoidCallback onBack;
  final List<GfTopicAction> actions;
  final int currentNo;
  final int? maxNo;
  final VoidCallback? onFloorTap;
  final VoidCallback? onOpenReply;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = GfTheme.colorsOf(context);
    final bool hasInteractionPill = maxNo != null || actions.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          key: const Key('topic-action-rail'),
          width: 56,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 4),
            children: [
              Center(
                child: GfGlassIconButton.regular(
                  symbol: 'chevron-left',
                  tooltip: l10n.commonBack,
                  size: 48,
                  onPressed: onBack,
                ),
              ),
              if (hasInteractionPill) ...[
                const SizedBox(height: 10),
                GfGlassSurface.regular(
                  shape: GfGlassShape.capsule,
                  borderRadius: const BorderRadius.all(Radius.circular(28)),
                  elevation: true,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (maxNo != null) ...[
                          GfIconButton(
                            symbol: 'list-ordered',
                            tooltip:
                                '${l10n.topicJumpToFloor} · $currentNo / $maxNo',
                            size: 48,
                            onPressed: onFloorTap,
                          ),
                          if (actions.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              child: GfDivider(color: colors.separator),
                            ),
                        ],
                        for (final action in actions)
                          GfActionFeedback(
                            active: action.active,
                            onPressed: action.onTap,
                            child: GfSymbol(
                              action.symbol,
                              color: action.active
                                  ? action.activeColor
                                  : colors.iconMuted,
                            ),
                            builder: (activate, visual) => Semantics(
                              label: action.title,
                              button: true,
                              enabled: true,
                              toggled: action.active,
                              onTap: activate,
                              excludeSemantics: true,
                              child: Tooltip(
                                message: action.title ?? '',
                                excludeFromSemantics: true,
                                child: SizedBox.square(
                                  dimension: 48,
                                  child: TextButton(
                                  onPressed: action.acting ? null : activate,
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      shape: const CircleBorder(),
                                    ),
                                  child: action.acting
                                      ? SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: GfProgressIndicator(
                                            strokeWidth: 2,
                                            color: action.active
                                                ? action.activeColor
                                                : colors.textSecondary,
                                          ),
                                        )
                                      : visual,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
              if (onOpenReply != null) ...[
                const SizedBox(height: 10),
                Center(
                  child: GfGlassIconButton.tinted(
                    symbol: 'comment-plus',
                    tooltip: l10n.topicJoinDiscussion,
                    size: 48,
                    onPressed: onOpenReply,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
