import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> mailFixture(String name) =>
    jsonDecode(
          File(
            '../../../../packages/api-contract/fixtures/$name.json',
          ).readAsStringSync(),
        )['result']
        as Map<String, dynamic>;

void main() {
  test('shared popup decisions and large IDs round-trip without rounding', () {
    final item = InboxMailPage.fromJson(
      mailFixture('inbox-mail-large'),
    ).items.single;
    final detail = InboxMailContent.fromJson(
      mailFixture('inbox-mail-large-detail'),
    );
    final popup = InboxPopupCandidate.fromJson(
      mailFixture('inbox-popup-candidate'),
    );
    expect(item.deliveryId, 9223372036854775806);
    expect(detail.item.deliveryId, item.deliveryId);
    expect(popup.deliveryId, item.deliveryId);
    expect(popup.snoozeDays, 1);
    expect(inboxMailIdForJson(item.deliveryId), '9223372036854775806');
    expect(inboxMailIdForJson(7201), 7201);
    expect(
      InboxPopupCandidate.fromJson(mailFixture('inbox-popup-empty')).available,
      isFalse,
    );
    expect(
      InboxPopupDecision.fromJson(mailFixture('inbox-popup-shown')).shouldOpen,
      isTrue,
    );
    expect(
      InboxPopupDecision.fromJson(mailFixture('inbox-popup-replay')).shouldOpen,
      isFalse,
    );
    expect(
      InboxPopupDecision.fromJson(mailFixture('inbox-popup-muted')).state,
      'muted',
    );
    expect(
      InboxPopupDecision.fromJson({
        'changed': true,
        'state': 'future',
      }).shouldOpen,
      isFalse,
    );
    for (final bad in [
      null,
      1.25,
      9007199254740992,
      '01',
      '9223372036854775808',
      '1e5',
      '0',
    ]) {
      expect(
        () => InboxPopupCandidate.fromJson({
          'available': true,
          'deliveryId': bad,
        }),
        throwsFormatException,
      );
    }
  });
  test(
    'empty collections and future values are inert and keep claims independent',
    () {
      expect(
        InboxMailPage.fromJson(mailFixture('inbox-mail-empty')).items,
        isEmpty,
      );
      expect(
        InboxMailPage.fromJson({'items': null, 'nextCursor': 0}).items,
        isEmpty,
      );
      final data = mailFixture('inbox-claim-all')
        ..['claimState'] = 'new'
        ..['claimable'] = true;
      ((data['attachments'] as List).first as Map)['status'] = 'new';
      final claim = InboxClaimResult.fromJson(data);
      expect(claim.claimState, 'unknown');
      expect(claim.claimable, isTrue);
      expect(claim.attachments.single.status, 'unknown');
      expect(
        InboxClaimResult.fromJson({...data, 'attachments': null}).attachments,
        isEmpty,
      );
      final error =
          jsonDecode(
                File(
                  '../../../../packages/api-contract/fixtures/inbox-not-found.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      expect(error['messageCode'], 'page.notFound');
      expect(error['result'], isNull);
    },
  );
  test('editor test copies have inert rewards and never offer claims', () {
    final result = InboxMailContent.fromJson(mailFixture('inbox-mail-test'));
    expect(result.item.isTest, isTrue);
    expect(result.item.claimable, isFalse);
    expect(result.attachments.single.status, 'dry_run');
    expect(
      InboxMailContent.fromJson(mailFixture('inbox-mail-content')).item.isTest,
      isFalse,
    );
  });
  test(
    'claim-all distinguishes terminal grants and retryable partial results',
    () {
      final replay = InboxClaimResult.fromJson(
        mailFixture('inbox-claim-expired-receipt'),
      );
      expect(replay.claimState, 'partial');
      expect(replay.claimable, isFalse);
      expect(replay.attachments.map((row) => row.status), [
        'granted',
        'expired',
      ]);
      final fixture = mailFixture('inbox-claim-all');
      final claimed = InboxClaimResult.fromJson(fixture);
      expect(claimed.deliveryId, 7201);
      expect(claimed.claimable, isFalse);
      expect(claimed.attachments.single.status, 'granted');
      final partial = InboxClaimResult.fromJson({
        ...fixture,
        'claimable': true,
        'claimState': 'partial',
        'attachments': [
          {
            ...(fixture['attachments'] as List).first as Map<String, dynamic>,
            'status': 'already_owned',
          },
          {
            ...(fixture['attachments'] as List).first as Map<String, dynamic>,
            'id': 75,
            'key': 'other',
            'status': 'failed',
          },
        ],
      });
      expect(partial.claimable, isTrue);
      expect(partial.attachments.last.status, 'failed');
    },
  );
  test('mail rewards use frozen display and a server deadline', () {
    final view = InboxMailContent.fromJson(mailFixture('inbox-mail-rewards'));
    final item = view.attachments.single;
    expect(item.key, 'welcome');
    expect(item.name, '欢迎徽章');
    expect(item.quantity, 1);
    expect(item.kind, 'badge');
    expect(item.deadline, DateTime.utc(2099, 1, 2, 3, 4, 5));
    expect(item.status, 'unclaimed');
    final legacy = mailFixture('inbox-mail-content')..remove('attachments');
    expect(InboxMailContent.fromJson(legacy).attachments, isEmpty);
  });
  test('mail detail and page share the same delivery identity', () {
    final page = InboxMailPage.fromJson(mailFixture('inbox-mail-page'));
    final detail = InboxMailContent.fromJson(mailFixture('inbox-mail-content'));
    expect(page.items.single.deliveryId, detail.item.deliveryId);
    expect(page.nextCursor, 0);
    expect(detail.item.isRead, isFalse);
    expect(detail.item.expiresAt, isNull);
    expect(detail.item.claimable, isFalse);
    expect(detail.message.title, page.items.single.title);
    expect(
      InboxMailChange.fromJson(mailFixture('inbox-mail-change')).changed,
      1,
    );
  });

  test('mail signals are independent, and absent on legacy servers', () {
    final legacy = UnreadStatusPayload.fromJson({
      'notifications': true,
      'messages': false,
    });
    expect(legacy.inboxMail, isNull);
    expect(legacy.unreadCount, isNull);
    expect(legacy.claimable, isNull);
    final current = UnreadStatusPayload.fromJson(
      mailFixture('unread-status-success'),
    );
    expect(current.notifications, isTrue);
    expect(current.inboxMail, isFalse);
    expect(current.unreadCount, 0);
    expect(current.claimable, isFalse);
  });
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
