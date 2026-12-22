import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/l10n/app_localizations_en.dart';
import 'package:forum_app/l10n/app_localizations_ja.dart';
import 'package:forum_app/l10n/app_localizations_de.dart';
import 'package:forum_app/src/pages/notifications/notification_target.dart';
import 'package:forum_app/l10n/app_localizations_zh.dart';
import 'package:forum_app/src/pages/notifications/notification_text.dart';

NotificationPayload notification({
  String event = 'unknown',
  String? template,
  String title = 'notifications.templates.unknown',
  String actor = 'Alice',
  String content = '',
  String? topicTitle,
  String? payloadTitle,
  NotificationMetadata? metadata,
}) => NotificationPayload(
  id: 1,
  eventType: event,
  isRead: false,
  createdAt: '',
  title: title,
  content: content,
  actor: NotificationActorPayload(id: 1, username: actor),
  payload: NotificationInnerPayload(
    actorId: 1,
    title: payloadTitle,
    topicTitle: topicTitle,
    templateKey: template,
    metadata: metadata,
    templateParams: const NotificationTemplateParams(preview: 'Actual preview'),
  ),
);

void main() {
  test(
    'hidden replies keep their action and never display a cached preview',
    () {
      final item = notification(event: 'post_reply', content: 'old text');
      final json = jsonDecode(jsonEncode(item)) as Map<String, dynamic>;
      json.remove('contentUnavailable');
      expect(NotificationPayload.fromJson(json).contentUnavailable, isFalse);
      json['contentUnavailable'] = true;
      final hidden = NotificationPayload.fromJson(json);
      for (final locale in <AppLocalizations>[
        AppLocalizationsZh(),
        AppLocalizationsEn(),
        AppLocalizationsDe(),
        AppLocalizationsJa(),
      ]) {
        final (title, subtitle) = notificationText(hidden, locale);
        expect(title, notificationText(item, locale).$1);
        expect(subtitle, locale.notificationContentUnavailable);
      }
    },
  );

  test('likes use the short action in all four languages', () {
    final item = notification(
      event: 'like',
      template: 'notifications.templates.like',
    );
    for (final (locale, expected) in [
      (AppLocalizationsZh(), 'Alice 赞了你'),
      (AppLocalizationsEn(), 'Alice gave you a like'),
      (AppLocalizationsJa(), 'Alice があなたにいいねしました'),
      (AppLocalizationsDe(), 'Alice hat dir ein Like gegeben'),
    ]) {
      expect(notificationText(item, locale).$1, expected);
    }
  });

  test(
    'review copy uses the reviewed subject instead of legacy preview text',
    () {
      for (final event in [
        'review_pending',
        'review_approved',
        'review_rejected',
      ]) {
        final subject = event == 'review_rejected' ? '首******尾' : '无标题正文摘要';
        final copy = notificationText(
          notification(
            event: event,
            topicTitle: subject,
            content: 'Legacy raw preview',
          ),
          AppLocalizationsEn(),
        );
        expect(copy.$2, startsWith(subject));
        expect(copy.$2, isNot(contains('Legacy raw preview')));
        expect(copy.$2, isNot(contains('Actual preview')));
      }
    },
  );

  test('manual review and rejection explain the next step in all locales', () {
    for (final l10n in [
      AppLocalizationsZh(),
      AppLocalizationsEn(),
      AppLocalizationsJa(),
      AppLocalizationsDe(),
    ]) {
      final pending = notificationText(
        notification(template: 'notifications.templates.reviewPending'),
        l10n,
      );
      expect(pending.$1, l10n.notificationReviewPending);
      expect(pending.$2, contains(l10n.notificationReviewPendingDetail));
      final rejected = notificationText(
        notification(template: 'notifications.templates.reviewRejected'),
        l10n,
      );
      expect(rejected.$1, l10n.notificationReviewRejected);
      expect(rejected.$2, contains(l10n.notificationReviewRejectedDetail));
      // 并非所有被拒内容都可申诉：指引须指向条目上实际出现的申诉按钮，而不是无条件承诺可申诉。
      expect(
        l10n.notificationReviewRejectedDetail,
        contains(l10n.appealAction),
      );
    }
  });

  test('a direct reply stays a reply even when it mentions its recipient', () {
    for (final template in [null, 'notifications.templates.postReply']) {
      final item = NotificationPayload.fromJson({
        'id': 1,
        'eventType': 'post_reply',
        'isRead': false,
        'createdAt': '',
        'title': '',
        'content': '',
        'actor': {'id': 7, 'username': 'Alice'},
        'payload': {
          'actorId': 7,
          'hasDirectMention': true,
          'templateKey': ?template,
        },
      });
      expect(notificationText(item, AppLocalizationsZh()).$1, 'Alice 回复了你');
      expect(notificationEvent(item), 'post_reply');
    }
  });

  test('mention text in every locale and stable floor navigation', () {
    for (final locale in <AppLocalizations>[
      AppLocalizationsZh(),
      AppLocalizationsEn(),
      AppLocalizationsJa(),
      AppLocalizationsDe(),
    ]) {
      final text = notificationText(
        notification(
          event: 'mention',
          template: 'notifications.templates.mention',
        ),
        locale,
      );
      expect(text.$1, locale.notificationMention('Alice'));
      expect(text.$2, 'Actual preview');
    }
    for (final floor in <int?>[null, 0, 8]) {
      final item = NotificationPayload.fromJson({
        'id': 2048,
        'eventType': 'mention',
        'isRead': false,
        'createdAt': '',
        'title': '',
        'content': '',
        'actor': {'id': 1024, 'username': 'Alice'},
        'payload': {
          'actorId': 1024,
          'topicId': 512,
          'postId': 4096,
          'postNo': ?floor,
          'templateKey': 'notifications.templates.mention',
        },
      });
      expect(item.payload.templateKey, 'notifications.templates.mention');
      expect(notificationText(item, AppLocalizationsZh()).$2, '查看内容');
      expect(
        notificationTarget(item),
        floor == 8 ? '/p/512?postNo=8' : '/p/512',
      );
    }
    expect(
      notificationTarget(notification(event: 'review_rejected')),
      '/my-content',
    );
    // 申诉受理回执（review_pending 且引导到内容管理）与 Web 深链判定一致。
    expect(
      notificationTarget(
        notification(
          event: 'review_pending',
          metadata: const NotificationMetadata(
            profileUrl: '/settings?tab=content',
          ),
        ),
      ),
      '/my-content',
    );
    // 普通待审通知没有内容管理 profileUrl，仍按话题打开。
    expect(
      notificationTarget(
        notification(event: 'review_pending', topicTitle: 'pending topic'),
      ),
      isNull,
    );
    expect(notificationTarget(notification(event: 'mention')), isNull);
    expect(notificationTarget(notification(event: 'follow')), '/u/1');
  });
  test('actor nickname takes precedence for note(display name)', () {
    final en = AppLocalizationsEn();
    final item = NotificationPayload(
      id: 1,
      eventType: 'post_reply',
      isRead: false,
      createdAt: '',
      title: '',
      content: '',
      actor: const NotificationActorPayload(
        id: 7,
        username: 'alice',
        nickname: '昵称甲',
      ),
      payload: const NotificationInnerPayload(
        actorId: 7,
        templateKey: 'notifications.templates.postReply',
      ),
    );
    // 通知标题按当前昵称渲染，而不是存储的用户名。
    expect(notificationText(item, en).$1, en.notificationPostReply('昵称甲'));
    // 备注渲染回调拿到的是昵称，保证 note(display name)。
    expect(
      notificationActorName(
        item,
        en,
        displayName: (id, username) => '备注($username)',
      ),
      '备注(昵称甲)',
    );
  });

  test('user text beginning with notifications stays literal', () {
    final en = AppLocalizationsEn();
    final item = notification(
      event: 'comment',
      content: 'notifications.example',
    );
    expect(notificationText(item, en).$2, 'notifications.example');
    expect(
      notificationText(
        notification(
          event: 'badge',
          metadata: const NotificationMetadata(
            badgeName: 'notifications.badge',
          ),
        ),
        en,
      ).$1,
      en.notificationBadge('notifications.badge'),
    );
  });
  test(
    'legacy recognized events prefer literal headings from either field',
    () {
      final en = AppLocalizationsEn();
      expect(
        notificationText(
          notification(event: 'post_reply', title: 'Reply from legacy'),
          en,
        ).$1,
        'Reply from legacy',
      );
      expect(
        notificationText(
          notification(event: 'comment', payloadTitle: 'Legacy payload'),
          en,
        ).$1,
        'Legacy payload',
      );
    },
  );
  test(
    'topic notifications preserve comment previews ahead of topic titles',
    () {
      final en = AppLocalizationsEn();
      expect(
        notificationText(
          notification(
            event: 'comment',
            topicTitle: 'Topic',
            content: 'Reply text',
          ),
          en,
        ).$2,
        'Reply text',
      );
      expect(
        notificationText(
          notification(event: 'comment', topicTitle: 'Topic'),
          en,
        ).$2,
        'Actual preview',
      );
    },
  );

  test('appeal outcomes have their own wording and destination (#1114)', () {
    NotificationPayload appeal(String event, String template) =>
        NotificationPayload(
          id: 9,
          eventType: event,
          isRead: false,
          createdAt: '',
          title: '',
          content: '',
          actor: const NotificationActorPayload(id: 0, username: ''),
          payload: NotificationInnerPayload(
            actorId: 0,
            topicId: 42,
            topicTitle: 'S******t',
            templateKey: 'notifications.templates.$template',
          ),
        );
    final cases =
        <(String, String, String Function(AppLocalizations), String?)>[
          (
            'review_pending',
            'appealSubmitted',
            (l) => l.notificationAppealSubmitted,
            '/my-content',
          ),
          (
            'review_approved',
            'appealApproved',
            (l) => l.notificationAppealApproved,
            '/p/42',
          ),
          (
            'review_rejected',
            'appealRejected',
            (l) => l.notificationAppealRejected,
            '/my-content',
          ),
          (
            'review_rejected',
            'appealStale',
            (l) => l.notificationAppealStale,
            '/my-content',
          ),
        ];
    for (final l10n in <AppLocalizations>[
      AppLocalizationsEn(),
      AppLocalizationsZh(),
      AppLocalizationsJa(),
      AppLocalizationsDe(),
    ]) {
      for (final (event, template, title, target) in cases) {
        final item = appeal(event, template);
        final (heading, detail) = notificationText(item, l10n);
        expect(heading, title(l10n));
        expect(heading, isNot(l10n.notificationReviewRejected));
        expect(detail, startsWith('S******t\n'));
        expect(notificationTarget(item), target);
      }
    }
  });
  test('all Web template keys resolve in both supported locales', () {
    for (final l10n in [AppLocalizationsEn(), AppLocalizationsZh()]) {
      for (final key in [
        'comment',
        'postReply',
        'mention',
        'topicPost',
        'follow',
        'like',
        'wikiUpdated',
        'badge',
      ]) {
        final (title, subtitle) = notificationText(
          notification(
            template: 'notifications.templates.$key',
            metadata: const NotificationMetadata(badgeName: '维护者'),
          ),
          l10n,
        );
        expect(title, isNot(contains('notifications.')));
        if (key != 'wikiUpdated') {
          expect(title, contains(key == 'badge' ? '维护者' : 'Alice'));
        } else {
          expect(title, l10n.notificationWikiUpdated);
        }
        expect(subtitle, 'Actual preview');
      }
    }
  });
  test('event fallback and legacy literal titles remain readable', () {
    final en = AppLocalizationsEn();
    expect(
      notificationText(notification(event: 'badge'), en).$1,
      en.notificationBadgeUnnamed,
    );
    expect(
      notificationText(notification(event: 'post_reply', actor: ''), en).$1,
      en.notificationPostReply(en.notificationSomeone),
    );
    expect(
      notificationText(notification(title: 'Service update'), en).$1,
      'Service update',
    );
    expect(notificationText(notification(), en).$1, en.notificationNew);
    expect(
      notificationText(
        notification(
          event: 'follow',
          actor: '',
          metadata: const NotificationMetadata(followerName: 'Bob'),
        ),
        en,
      ).$1,
      en.notificationFollow('Bob'),
    );
  });
}
