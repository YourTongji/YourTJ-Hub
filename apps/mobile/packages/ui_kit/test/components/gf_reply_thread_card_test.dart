import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

import '../helpers.dart';

void main() {
  group('GfReplyThreadCard', () {
    for (final brightness in Brightness.values) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'connects parent and user avatars with centered 2px vertical rail ($brightness, $scale)',
          (tester) async {
            tester.view.physicalSize = const Size(390, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);

            var opened = 0;
            var parentOpened = 0;
            var parentAuthorOpened = 0;
            var liked = 0;
            var bookmarked = 0;

            await tester.pumpWidget(
              gfApp(
                MediaQuery(
                  data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                  child: SingleChildScrollView(
                    child: GfReplyThreadCard(
                      parentAuthorName: 'Jingang Wang',
                      parentAuthorUsername: 'bitwjg',
                      parentAvatarUrl: '',
                      parentTime: '2026/11/3',
                      topicTitle: 'Weight-Space Programming Notes',
                      replyingToLabel: 'Replying to @lxrmoe',
                      parentExcerpt:
                          'Story telling matters a lot when explaining model editing.',
                      topicReplyCount: 12,
                      topicViewCount: 581,
                      replyAuthorName: 'yzxoi',
                      replyAuthorUsername: 'lxrmoe',
                      replyAvatarUrl: '',
                      replyTime: '2026/11/4',
                      replyExcerpt: 'Great point on framing the evaluation.',
                      liked: false,
                      bookmarked: false,
                      likeCount: 7,
                      likeLabel: 'Like',
                      bookmarkLabel: 'Bookmark',
                      replyActionLabel: 'Replies',
                      onTap: () => opened++,
                      onParentTap: () => parentOpened++,
                      onParentAuthorTap: () => parentAuthorOpened++,
                      onLike: () => liked++,
                      onBookmark: () => bookmarked++,
                    ),
                  ),
                ),
                brightness: brightness,
              ),
            );

            final parentAvatar = tester.getRect(
              find.byKey(const ValueKey('reply-thread-parent-avatar')),
            );
            final userAvatar = tester.getRect(
              find.byKey(const ValueKey('reply-thread-user-avatar')),
            );
            final connector = tester.getRect(
              find.byKey(const ValueKey('reply-thread-connector')),
            );

            expect(parentAvatar.size, const Size.square(38));
            expect(userAvatar.size, const Size.square(38));
            expect(connector.width, closeTo(2, .01));
            expect(connector.center.dx, closeTo(parentAvatar.center.dx, .5));
            expect(connector.center.dx, closeTo(userAvatar.center.dx, .5));
            expect(connector.top, greaterThanOrEqualTo(parentAvatar.bottom));
            expect(connector.bottom, lessThanOrEqualTo(userAvatar.top));
            expect(connector.height, greaterThan(0));

            // Action targets are >= 44x44 and non-overlapping.
            final likeButton = find.ancestor(
              of: find.text('7'),
              matching: find.byType(TextButton),
            );
            final bookmarkButton = find.byTooltip('Bookmark');
            final replyButton = find.byTooltip('Replies');
            final likeRect = tester.getRect(likeButton);
            final bookmarkRect = tester.getRect(bookmarkButton);
            final replyRect = tester.getRect(replyButton);

            for (final rect in [likeRect, bookmarkRect, replyRect]) {
              expect(rect.width, greaterThanOrEqualTo(44));
              expect(rect.height, greaterThanOrEqualTo(44));
            }
            expect(likeRect.left, greaterThanOrEqualTo(replyRect.right));
            expect(bookmarkRect.left, greaterThanOrEqualTo(likeRect.right));

            await tester.tap(likeButton);
            await tester.tap(bookmarkButton);
            await tester.tap(replyButton);
            await tester.tap(
              find.byKey(const ValueKey('reply-thread-parent-avatar')),
            );
            await tester.tap(find.text('Weight-Space Programming Notes'));

            expect(liked, 1);
            expect(bookmarked, 1);
            expect(opened, 1);
            expect(parentAuthorOpened, 1);
            expect(parentOpened, 1);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    testWidgets(
      'renders fallback context node with vertical connector when parent identity is absent',
      (tester) async {
        await tester.pumpWidget(
          gfApp(
            SingleChildScrollView(
              child: GfReplyThreadCard(
                replyAuthorName: 'Alice',
                replyAuthorUsername: 'alice',
                replyAvatarUrl: '',
                replyTime: '5m',
                replyExcerpt: 'Fallback reply preview',
                fallbackContextLabel: 'Replied',
                onTap: () {},
              ),
            ),
          ),
        );

        final fallbackBadge = tester.getRect(
          find.byKey(const ValueKey('reply-thread-parent-fallback-badge')),
        );
        final userAvatar = tester.getRect(
          find.byKey(const ValueKey('reply-thread-user-avatar')),
        );
        final connector = tester.getRect(
          find.byKey(const ValueKey('reply-thread-connector')),
        );

        expect(find.text('Replied'), findsOneWidget);
        expect(find.text('Fallback reply preview'), findsOneWidget);
        expect(connector.center.dx, closeTo(fallbackBadge.center.dx, .5));
        expect(connector.center.dx, closeTo(userAvatar.center.dx, .5));
        expect(connector.top, greaterThanOrEqualTo(fallbackBadge.bottom));
        expect(connector.bottom, lessThanOrEqualTo(userAvatar.top));
        expect(connector.height, greaterThanOrEqualTo(12));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'keeps visible >= 12px vertical connector rail even on a single-line parent post',
      (tester) async {
        for (final brightness in Brightness.values) {
          await tester.pumpWidget(
            gfApp(
              const SingleChildScrollView(
                child: GfReplyThreadCard(
                  parentAuthorName: 'Bob',
                  parentAuthorUsername: 'bob',
                  parentAvatarUrl: '',
                  parentTime: '1m',
                  parentExcerpt: 'Short line',
                  replyAuthorName: 'Alice',
                  replyAuthorUsername: 'alice',
                  replyAvatarUrl: '',
                  replyTime: 'now',
                  replyExcerpt: 'Agreed!',
                ),
              ),
              brightness: brightness,
            ),
          );

          final parentAvatar = tester.getRect(
            find.byKey(const ValueKey('reply-thread-parent-avatar')),
          );
          final userAvatar = tester.getRect(
            find.byKey(const ValueKey('reply-thread-user-avatar')),
          );
          final connector = tester.getRect(
            find.byKey(const ValueKey('reply-thread-connector')),
          );

          expect(connector.width, closeTo(2, .01));
          expect(connector.height, greaterThanOrEqualTo(12));
          expect(connector.center.dx, closeTo(parentAvatar.center.dx, .5));
          expect(connector.center.dx, closeTo(userAvatar.center.dx, .5));
          expect(connector.top, greaterThanOrEqualTo(parentAvatar.bottom));
          expect(connector.bottom, lessThanOrEqualTo(userAvatar.top));
          expect(tester.takeException(), isNull);
        }
      },
    );
  });
}
