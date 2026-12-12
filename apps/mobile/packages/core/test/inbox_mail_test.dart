import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final result =
      jsonDecode(
            File(
              '../../../../packages/api-contract/fixtures/inbox-message-preview.json',
            ).readAsStringSync(),
          )['result']
          as Map<String, dynamic>;

  test('shared preview preserves Markdown and the order of typed blocks', () {
    final view = InboxMessageView.fromJson(result);
    expect(view.bodyMarkdown, '**你好**\n\n![地图](/file/img/map.png)');
    expect((view.blocks.first as InboxBadge).code, 'welcome_2026');
    expect((view.blocks[1] as InboxRewards).keys, ['welcome']);
    expect((view.blocks.last as InboxAction).url, '/topics/12');
    expect((view.blocks.last as InboxAction).label, '查看指南');
  });
  test('malformed or future blocks yield inert placeholders', () {
    final view = InboxMessageView.fromJson({
      ...result,
      'blocks': [
        null,
        {
          'type': 'unknown',
          'payload': {'html': '<iframe></iframe>'},
        },
        {
          'type': 'reward_bundle',
          'payload': {
            'attachmentKeys': [false],
          },
        },
        for (final url in [
          '//other.example',
          r'/\other.example',
          '/%2fother.example',
          '/%zz',
          'javascript:void(0)',
        ])
          {
            'type': 'action_card',
            'payload': {'label': 'open', 'url': url},
          },
      ],
    });
    expect(view.blocks, hasLength(8));
    expect(view.blocks, everyElement(isA<UnsupportedInboxBlock>()));
    expect(
      InboxMessageView.fromJson({...result, 'schemaVersion': 2}).blocks,
      everyElement(isA<UnsupportedInboxBlock>()),
    );
    expect(
      InboxMessageView.fromJson({...result, 'blocks': null}).blocks,
      isEmpty,
    );
  });
}
