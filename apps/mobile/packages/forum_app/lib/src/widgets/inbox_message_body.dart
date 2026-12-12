import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'markdown_view.dart';

/// Reused by letter detail and preview surfaces. The parent supplies the
/// existing in-app navigator and resolves attachment display names.
class InboxMessageBody extends StatelessWidget {
  const InboxMessageBody({
    super.key,
    required this.message,
    required this.onAction,
    this.badgeNames = const {},
    this.attachmentNames = const {},
  });

  final InboxMessageView message;
  final ValueChanged<String> onAction;
  final Map<String, String> badgeNames;
  final Map<String, String> attachmentNames;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (message.bodyMarkdown.isNotEmpty)
          GfMarkdownView(data: message.bodyMarkdown, selectable: true),
        for (final block in message.blocks)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: switch (block) {
              InboxBadge(:final code) => ListTile(
                leading: const Icon(Icons.workspace_premium_outlined),
                title: Text(strings.inboxMailBadge),
                subtitle: Text(badgeNames[code] ?? code),
              ),
              InboxRewards(:final keys) => ListTile(
                leading: const Icon(Icons.card_giftcard_outlined),
                title: Text(strings.inboxMailRewards),
                subtitle: Text(
                  keys.map((key) => attachmentNames[key] ?? key).join('\n'),
                ),
              ),
              InboxAction(:final label, :final url) => OutlinedButton(
                onPressed: () => onAction(url),
                child: Text(label),
              ),
              UnsupportedInboxBlock() => Text(strings.inboxMailUnsupported),
            },
          ),
      ],
    );
  }
}
