import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../l10n/app_localizations.dart';
import '../asset_url.dart';
import '../format.dart';
import '../private_notes.dart';
import 'user_decoration.dart';

/// User selection from the X-style Repost/Quote bottom sheet.
enum RepostSheetAction { repost, quote }

/// Maps a server [QuotedTopicPayload] into the design-system [GfQuotedTopicData]
/// consumed by feed cards, topic detail, and the publish composer.
GfQuotedTopicData buildQuotedTopicData(
  BuildContext context,
  QuotedTopicPayload quoted, {
  bool interactive = true,
  VoidCallback? onReturn,
}) {
  final AppLocalizations l10n = AppLocalizations.of(context);
  if (quoted.unavailable) {
    return GfQuotedTopicData(
      id: quoted.id,
      unavailable: true,
      unavailableLabel: l10n.topicQuoteUnavailable,
    );
  }
  final UserBriefPayload? author = quoted.author;
  final bool anonymous = author?.publicUid != null;
  final String authorName = author == null
      ? ''
      : anonymous
      ? '${author.nickname ?? author.username} · ${l10n.anonymousTag}'
      : privateDisplayName(
          context,
          author.id,
          author.username,
          author.nickname?.trim() ?? '',
        );
  final String thumbnailUrl = (quoted.images ?? const <String>[])
      .map((String url) => url.trim())
      .firstWhere((String url) => url.isNotEmpty, orElse: () => '');
  final String createdAt = quoted.createdAt?.trim() ?? '';
  final String title = quoted.title?.trim() ?? '';
  final String description = quoted.description?.trim() ?? '';

  return GfQuotedTopicData(
    id: quoted.id,
    title: quoted.contentType == 1 && quoted.solved
        ? [l10n.questionSolved, if (title.isNotEmpty) title].join(' · ')
        : title,
    description: description,
    authorName: authorName,
    authorAvatarUrl: resolveApiAssetUrl(author?.avatarUrl ?? ''),
    authorNicknameColors: decorationColors(
      context,
      author?.decoration?.nicknameStyle,
    ),
    authorAvatarFrameColors: anonymous
        ? const <Color>[]
        : decorationColors(context, author?.decoration?.avatarFrame),
    authorAvatarFrameAssetUrl: anonymous
        ? ''
        : decorationFrameAssetUrl(author?.decoration?.avatarFrame),
    authorAvatarFrameScale:
        author?.decoration?.avatarFrame?.assetScale ?? 1.25,
    activityText: createdAt.isEmpty ? '' : timeAgo(createdAt, l10n: l10n),
    thumbnailUrl: thumbnailUrl.isEmpty ? '' : resolveApiAssetUrl(thumbnailUrl),
    onTap: interactive && quoted.id > 0
        ? () async {
            await context.push('/p/${quoted.id}');
            onReturn?.call();
          }
        : null,
  );
}

/// Crisp flat X-style bottom sheet offering direct Repost / Undo Repost and Quote.
Future<RepostSheetAction?> showRepostSheet(
  BuildContext context, {
  required bool reposted,
}) {
  return showGfBottomSheet<RepostSheetAction>(
    context,
    showDragHandle: true,
    builder: (BuildContext sheetContext) {
      final AppLocalizations l10n = AppLocalizations.of(sheetContext);
      final GfColors colors = GfTheme.colorsOf(sheetContext);
      final Color repostColor = reposted ? colors.success : colors.textPrimary;

      return Padding(
        padding: const EdgeInsets.only(bottom: GfSpace.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _RepostSheetRow(
              key: const Key('repost-sheet-repost'),
              symbol: 'repeat-2',
              label: reposted ? l10n.topicUndoRepost : l10n.topicRepost,
              color: repostColor,
              onTap: () => Navigator.of(sheetContext).pop(
                RepostSheetAction.repost,
              ),
            ),
            GfDivider(inset: 16, color: colors.separator),
            _RepostSheetRow(
              key: const Key('repost-sheet-quote'),
              symbol: 'quote',
              label: l10n.topicQuote,
              color: colors.textPrimary,
              onTap: () => Navigator.of(sheetContext).pop(
                RepostSheetAction.quote,
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Opens [showRepostSheet] and dispatches either direct repost toggling or
/// navigating to the quote composer (`/publish?quoteTopicId=<id>&type=2`).
Future<void> openRepostOrQuoteSheet(
  BuildContext context, {
  required int topicId,
  required bool reposted,
  required Future<bool> Function(bool target) onToggleRepost,
  VoidCallback? onQuoteReturned,
}) async {
  final RepostSheetAction? action = await showRepostSheet(
    context,
    reposted: reposted,
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case RepostSheetAction.repost:
      await onToggleRepost(!reposted);
    case RepostSheetAction.quote:
      await context.push('/publish?quoteTopicId=$topicId&type=2');
      onQuoteReturned?.call();
  }
}

class _RepostSheetRow extends StatelessWidget {
  const _RepostSheetRow({
    super.key,
    required this.symbol,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String symbol;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: <Widget>[
                GfSymbol(symbol, size: 20, color: color),
                const SizedBox(width: 14),
                Expanded(
                  child: GfText(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
