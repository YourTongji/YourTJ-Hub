/// Official letters use Markdown on mobile. Server-generated Web HTML and
/// reward handler data are never passed to mobile content widgets.
final class InboxMessageView {
  const InboxMessageView({
    required this.title,
    required this.summary,
    required this.bodyMarkdown,
    required this.blocks,
  });

  final String title;
  final String summary;
  final String bodyMarkdown;
  final List<InboxBlock> blocks;

  factory InboxMessageView.fromJson(Map<String, dynamic> json) {
    final blocks = json['blocks'];
    return InboxMessageView(
      title: json['title'] as String,
      summary: json['summary'] as String? ?? '',
      bodyMarkdown: json['bodyMarkdown'] as String? ?? '',
      blocks: [
        if (blocks is List)
          for (final block in blocks)
            json['schemaVersion'] == 1
                ? InboxBlock.fromJson(block)
                : const UnsupportedInboxBlock(),
      ],
    );
  }
}

sealed class InboxBlock {
  const InboxBlock();

  static final _reference = RegExp(r'^[A-Za-z0-9_.:-]{1,64}$');

  factory InboxBlock.fromJson(Object? value) {
    switch (value) {
      case {'type': 'badge_card', 'payload': {'badgeCode': String code}}
          when _reference.hasMatch(code):
        return InboxBadge(code);
      case {'type': 'reward_bundle', 'payload': {'attachmentKeys': List keys}}
          when keys.isNotEmpty &&
              keys.length <= 64 &&
              keys.every((key) => key is String && _reference.hasMatch(key)) &&
              keys.toSet().length == keys.length:
        return InboxRewards(List<String>.unmodifiable(keys));
      case {
            'type': 'action_card',
            'payload': {'label': String label, 'url': String url},
          }
          when label.trim().isNotEmpty && _sitePath(url):
        return InboxAction(label, url);
      default:
        return const UnsupportedInboxBlock();
    }
  }

  static bool _sitePath(String url) {
    if (!url.startsWith('/') ||
        url.startsWith('//') ||
        RegExp(r'[\\<>\x00-\x1f\x7f]').hasMatch(url)) {
      return false;
    }
    try {
      final path = Uri.decodeComponent(url.split(RegExp('[?#]')).first);
      return !path.startsWith('//') && !path.contains('\\');
    } on FormatException {
      return false;
    } on ArgumentError {
      return false;
    }
  }
}

final class InboxBadge extends InboxBlock {
  const InboxBadge(this.code);
  final String code;
}

final class InboxRewards extends InboxBlock {
  const InboxRewards(this.keys);
  final List<String> keys;
}

final class InboxAction extends InboxBlock {
  const InboxAction(this.label, this.url);
  final String label;
  final String url;
}

final class UnsupportedInboxBlock extends InboxBlock {
  const UnsupportedInboxBlock();
}
