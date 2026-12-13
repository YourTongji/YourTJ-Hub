// Driven by TestInboxBrowserAndDart. Read local, temporary credentials on
// stdin, one request per line. Never forward session credentials on redirects.
import 'dart:convert';
import 'dart:io';

import 'package:core/src/gen/inbox_mail.dart';

typedef Json = Map<String, dynamic>;

Json project(String op, Json data) {
  switch (op) {
    case 'popup-candidate':
      final candidate = InboxPopupCandidate.fromJson(data);
      return {
        'available': candidate.available,
        'deliveryId': candidate.deliveryId,
      };
    case 'popup-action':
      final decision = InboxPopupDecision.fromJson(data);
      return {
        'changed': decision.changed,
        'open': decision.shouldOpen,
        'state': decision.state,
      };
    case 'read':
      return {'changed': InboxMailChange.fromJson(data).changed};
    case 'list':
      final item = InboxMailPage.fromJson(data).items.single;
      return {'id': item.deliveryId, 'read': item.isRead};
    case 'detail':
      final detail = InboxMailContent.fromJson(data);
      if (detail.message.blocks.single is! UnsupportedInboxBlock ||
          detail.message.bodyMarkdown != '**Welcome**') {
        throw StateError('Unexpected message content');
      }
      return {
        'id': detail.item.deliveryId,
        'read': detail.item.isRead,
        'claimable': detail.item.claimable,
        'state': detail.item.claimState,
        'statuses': detail.attachments.map((a) => a.status).toList(),
      };
    case 'claim-all':
      final claim = InboxClaimResult.fromJson(data);
      return {
        'id': claim.deliveryId,
        'state': claim.claimState,
        'claimable': claim.claimable,
        'statuses': claim.attachments.map((a) => a.status).toList(),
      };
    default:
      throw ArgumentError('Unknown inbox operation');
  }
}

Future<void> main() async {
  final http = HttpClient()..findProxy = (_) => 'DIRECT';
  try {
    await for (final line
        in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
      final input = jsonDecode(line) as Json;
      final url = input['url'] as String;
      final op = input['op'] as String;
      if (!RegExp(r'^http://127\.0\.0\.1:\d+$').hasMatch(url) ||
          !RegExp(r'^[a-z-]+$').hasMatch(op)) {
        throw ArgumentError('Expected a local test server');
      }
      final body = input['body'] as Json;
      if (body['deliveryId'] case final int id) {
        body['deliveryId'] = inboxMailIdForJson(id);
      }
      final req = await http.postUrl(Uri.parse('$url/api/inbox-mail/$op'));
      req.followRedirects = false;
      req.headers.contentType = ContentType.json;
      req.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${input['token']}',
      );
      req.write(jsonEncode(body));
      final res = await req.close();
      final raw = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200 || raw.contains('inert-payload')) {
        throw StateError('$op: HTTP ${res.statusCode} or raw block payload');
      }
      final envelope = jsonDecode(raw) as Json;
      if (envelope['code'] != 0) throw StateError('$op failed');
      stdout.writeln(jsonEncode(project(op, envelope['result'] as Json)));
    }
  } finally {
    http.close(force: true);
  }
}
