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
    : deliveryId = _mailId(json['deliveryId']),
      title = json['title'] as String,
      summary = json['summary'] as String,
      createdAt = DateTime.parse(json['createdAt'] as String),
      expiresAt = json['expiresAt'] == null
          ? null
          : DateTime.parse(json['expiresAt'] as String),
      isRead = json['isRead'] as bool,
      isArchived = json['isArchived'] as bool,
      isTest = json['isTest'] as bool? ?? false,
      claimState = _claimState(json['claimState']),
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
        for (final item in json['items'] as List? ?? const [])
          InboxMailItem.fromJson(item as Map<String, dynamic>),
      ],
      nextCursor = _mailId(json['nextCursor'], cursor: true);

  final List<InboxMailItem> items;
  final int nextCursor;
}

final class InboxAttachmentView {
  InboxAttachmentView.fromJson(Map<String, dynamic> json)
    : id = _mailId(json['id']),
      key = json['key'] as String,
      kind = json['kind'] as String,
      iconUrl = json['iconUrl'] as String,
      name = json['name'] as String,
      description = json['description'] as String,
      quantity = json['quantity'] as int,
      status = _known(json['status'], const {
        'unclaimed',
        'pending',
        'granted',
        'already_owned',
        'failed',
        'expired',
        'dry_run',
      }),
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

/// Already owned counts as success. An owner replay after expiry can return
/// earlier grants alongside expired items. Use claimable to offer a retry.
final class InboxClaimResult {
  InboxClaimResult.fromJson(Map<String, dynamic> json)
    : deliveryId = _mailId(json['deliveryId']),
      claimState = _claimState(json['claimState']),
      claimable = json['claimable'] as bool,
      attachments = [
        for (final row in json['attachments'] as List? ?? const [])
          InboxAttachmentView.fromJson(row as Map<String, dynamic>),
      ];
  final int deliveryId;
  final String claimState;
  final bool claimable;
  final List<InboxAttachmentView> attachments;
}

const _maxSafeId = 9007199254740991;

// Accept numeric IDs only when all clients can represent them exactly.
// Reject overflows before constructing a follow-up request for another row.
int _mailId(Object? raw, {bool cursor = false}) {
  if (raw is int && raw >= (cursor ? 0 : 1) && raw <= _maxSafeId) return raw;
  if (raw is String && RegExp(r'^(0|[1-9][0-9]{0,18})$').hasMatch(raw)) {
    final n = int.tryParse(raw, radix: 10);
    if (n != null && n >= (cursor ? 0 : 1) && n.toString() == raw) return n;
  }
  throw const FormatException('Invalid inbox ID');
}

Object inboxMailIdForJson(int id) {
  if (id < 0) throw const FormatException('Invalid inbox ID');
  return id > _maxSafeId ? id.toString() : id;
}

String _known(Object? raw, Set<String> allowed) =>
    raw is String && allowed.contains(raw) ? raw : 'unknown';
String _claimState(Object? value) =>
    _known(value, const {'none', 'unclaimed', 'partial', 'claimed', 'expired'});

final class InboxPopupCandidate {
  InboxPopupCandidate.fromJson(Map<String, dynamic> json)
    : deliveryId = json['available'] == true
          ? _mailId(json['deliveryId'])
          : null,
      snoozeDays = switch (json['snoozeDays']) {
        1 => 1,
        7 => 7,
        _ => null,
      };
  final int? deliveryId;
  final int? snoozeDays;
  bool get available => deliveryId != null;
}

final class InboxPopupDecision {
  InboxPopupDecision.fromJson(Map<String, dynamic> json)
    : state = _known(json['state'], const {
        'pending',
        'shown',
        'dismissed',
        'collapsed',
        'snoozed',
        'muted',
      }),
      changed = json['changed'] == true,
      snoozeUntil = json['snoozeUntil'] == null
          ? null
          : DateTime.tryParse(json['snoozeUntil'] as String);
  final String state;
  final bool changed;
  final DateTime? snoozeUntil;
  bool get shouldOpen => changed && state == 'shown';
}
