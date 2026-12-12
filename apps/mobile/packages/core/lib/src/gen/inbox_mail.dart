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

/// Inbox delivery flags are independent. A claim can expire without a read or
/// an archive operation. Paging and requests use the delivery ID, never a user ID.
final class InboxMailItem {
  InboxMailItem.fromJson(Map<String, dynamic> json)
    : deliveryId = json['deliveryId'] as int,
      title = json['title'] as String,
      summary = json['summary'] as String,
      createdAt = DateTime.parse(json['createdAt'] as String),
      expiresAt = json['expiresAt'] == null
          ? null
          : DateTime.parse(json['expiresAt'] as String),
      isRead = json['isRead'] as bool,
      isArchived = json['isArchived'] as bool,
      isTest = json['isTest'] as bool? ?? false,
      claimState = json['claimState'] as String,
      claimable = json['claimable'] as bool;

  final int deliveryId;
  final String title;
  final String summary;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final bool isRead;
  final bool isArchived;
  final bool isTest;
  final String claimState;
  final bool claimable;
}

final class InboxMailPage {
  InboxMailPage.fromJson(Map<String, dynamic> json)
    : items = [
        for (final item in json['items'] as List)
          InboxMailItem.fromJson(item as Map<String, dynamic>),
      ],
      nextCursor = json['nextCursor'] as int;

  final List<InboxMailItem> items;
  final int nextCursor;
}

final class InboxAttachmentView {
  InboxAttachmentView.fromJson(Map<String, dynamic> json)
    : id = json['id'] as int,
      key = json['key'] as String,
      kind = json['kind'] as String,
      iconUrl = json['iconUrl'] as String,
      name = json['name'] as String,
      description = json['description'] as String,
      quantity = json['quantity'] as int,
      status = json['status'] as String,
      deadline = json['deadline'] == null
          ? null
          : DateTime.parse(json['deadline'] as String);
  final int id;
  final String key;
  final String kind;
  final String iconUrl;
  final String name;
  final String description;
  final int quantity;
  final String status;
  final DateTime? deadline;
}

final class InboxMailContent {
  InboxMailContent.fromJson(Map<String, dynamic> json)
    : attachments = [
        for (final row in json['attachments'] as List? ?? const [])
          InboxAttachmentView.fromJson(row as Map<String, dynamic>),
      ],
      item = InboxMailItem.fromJson(json['item'] as Map<String, dynamic>),
      message = InboxMessageView.fromJson(
        json['message'] as Map<String, dynamic>,
      );

  final List<InboxAttachmentView> attachments;
  final InboxMailItem item;
  final InboxMessageView message;
}

final class InboxMailChange {
  InboxMailChange.fromJson(Map<String, dynamic> json)
    : changed = json['changed'] as int;
  final int changed;
}

/// Already owned counts as success. A partial response can also have no
/// remaining live attachments. Use claimable when offering another attempt.
final class InboxClaimResult {
  InboxClaimResult.fromJson(Map<String, dynamic> json)
    : deliveryId = json['deliveryId'] as int,
      claimState = json['claimState'] as String,
      claimable = json['claimable'] as bool,
      attachments = [
        for (final row in json['attachments'] as List)
          InboxAttachmentView.fromJson(row as Map<String, dynamic>),
      ];
  final int deliveryId;
  final String claimState;
  final bool claimable;
  final List<InboxAttachmentView> attachments;
}
