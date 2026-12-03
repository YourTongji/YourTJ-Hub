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

    for (final width in [320.0, 390.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets(
          'aligns parent and reply icon sizes, counter styles, and action columns (w=$width, scale=$scale)',
          (tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);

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
                      parentExcerpt:
                          'Story telling matters a lot when explaining model editing.',
                      topicReplyCount: 1234,
                      topicViewCount: 56789,
                      replyAuthorName: 'yzxoi',
                      replyAuthorUsername: 'lxrmoe',
                      replyAvatarUrl: '',
                      replyTime: '2026/11/4',
                      replyExcerpt: 'Great point on framing the evaluation.',
                      liked: false,
                      bookmarked: false,
                      likeCount: 999,
                      likeLabel: 'Like',
                      bookmarkLabel: 'Bookmark',
                      replyActionLabel: 'Replies',
                      onTap: () {},
                      onParentTap: () {},
                      onLike: () {},
                      onBookmark: () {},
                    ),
                  ),
                ),
              ),
            );

            expect(tester.takeException(), isNull);

            // Identify parent vs reply symbols by name & vertical order.
            final messageSymbols = find.byWidgetPredicate(
              (w) => w is GfSymbol && w.name == 'message-circle',
            );
            expect(messageSymbols, findsNWidgets(2));
            final eyeSymbol = find.byWidgetPredicate(
              (w) => w is GfSymbol && w.name == 'eye',
            );
            final heartSymbol = find.byWidgetPredicate(
              (w) => w is GfSymbol && w.name == 'heart',
            );
            final bookmarkSymbol = find.byWidgetPredicate(
              (w) => w is GfSymbol && w.name == 'bookmark',
            );
            expect(eyeSymbol, findsOneWidget);
            expect(heartSymbol, findsOneWidget);
            expect(bookmarkSymbol, findsOneWidget);

            // Parent message-circle sits above reply message-circle.
            final msg0Rect = tester.getRect(messageSymbols.at(0));
            final msg1Rect = tester.getRect(messageSymbols.at(1));
            final (parentMsgFinder, replyMsgFinder) =
                msg0Rect.top < msg1Rect.top
                ? (messageSymbols.at(0), messageSymbols.at(1))
                : (messageSymbols.at(1), messageSymbols.at(0));

            // 1. Identical 16.0 glyph size across BOTH parent and reply rows (matching GfTopicCard).
            for (final symbolFinder in [
              parentMsgFinder,
              eyeSymbol,
              replyMsgFinder,
              heartSymbol,
              bookmarkSymbol,
            ]) {
              final symbol = tester.widget<GfSymbol>(symbolFinder);
              expect(symbol.size, GfIconSize.sm);
              expect(
                tester.getRect(symbolFinder).size,
                const Size.square(GfIconSize.sm),
              );
            }

            // 2. Identical 12.0 / height 16/12 tabular counter typography across both rows.
            for (final countText in ['1234', '56789', '999']) {
              final textWidget = tester.widget<GfText>(find.text(countText));
              final style = textWidget.style;
              expect(style, isNotNull);
              expect(style!.fontSize, 12.0);
              expect(style.height, closeTo(16 / 12, 0.001));
              expect(
                style.fontFeatures,
                contains(const FontFeature.tabularFigures()),
              );
            }

            // 3. Horizontal column alignment:
            //    - Col 0: parent message-circle, reply message-circle, and body text share exact left dx.
            //    - Col 1: parent eye and reply heart share exact left dx.
            //    - Col 2: bookmark sits at the trailing edge of the content column (not packed left).
            final cardRect = tester.getRect(find.byType(GfReplyThreadCard));
            final parentExcerptRect = tester.getRect(
              find.text(
                'Story telling matters a lot when explaining model editing.',
              ),
            );
            final replyExcerptRect = tester.getRect(
              find.text('Great point on framing the evaluation.'),
            );
            final parentMsgRect = tester.getRect(parentMsgFinder);
            final parentEyeRect = tester.getRect(eyeSymbol);
            final replyMsgRect = tester.getRect(replyMsgFinder);
            final replyHeartRect = tester.getRect(heartSymbol);
            final replyBookmarkRect = tester.getRect(bookmarkSymbol);

            expect(
              parentMsgRect.left,
              closeTo(parentExcerptRect.left, 0.5),
              reason: 'Parent reply icon should align with parent text column',
            );
            expect(
              replyMsgRect.left,
              closeTo(replyExcerptRect.left, 0.5),
              reason: 'Reply icon should align with reply text column',
            );
            expect(
              parentMsgRect.left,
              closeTo(replyMsgRect.left, 0.5),
              reason:
                  'Parent and reply message-circle icons must share column 0 dx',
            );
            expect(
              parentEyeRect.left,
              closeTo(replyHeartRect.left, 0.5),
              reason: 'Parent eye and reply heart icons must share column 1 dx',
            );

            // 4. Vertical center alignment within each row.
            final parentReplyCountRect = tester.getRect(find.text('1234'));
            final parentViewCountRect = tester.getRect(find.text('56789'));
            final replyLikeCountRect = tester.getRect(find.text('999'));

            expect(
              parentMsgRect.center.dy,
              closeTo(parentReplyCountRect.center.dy, 0.5),
            );
            expect(
              parentMsgRect.center.dy,
              closeTo(parentEyeRect.center.dy, 0.5),
            );
            expect(
              parentEyeRect.center.dy,
              closeTo(parentViewCountRect.center.dy, 0.5),
            );

            expect(
              replyMsgRect.center.dy,
              closeTo(replyHeartRect.center.dy, 0.5),
            );
            expect(
              replyHeartRect.center.dy,
              closeTo(replyLikeCountRect.center.dy, 0.5),
            );
            expect(
              replyMsgRect.center.dy,
              closeTo(replyBookmarkRect.center.dy, 0.5),
            );

            // 5. All interactive targets >= 44x44, non-overlapping, bookmark at trailing edge.
            final replyButtonRect = tester.getRect(find.byTooltip('Replies'));
            final likeButtonRect = tester.getRect(find.byTooltip('Like'));
            final bookmarkButtonRect = tester.getRect(
              find.byTooltip('Bookmark'),
            );

            for (final rect in [
              replyButtonRect,
              likeButtonRect,
              bookmarkButtonRect,
            ]) {
              expect(rect.width, greaterThanOrEqualTo(44));
              expect(rect.height, greaterThanOrEqualTo(44));
            }
            expect(replyButtonRect.right, lessThanOrEqualTo(likeButtonRect.left));
            expect(
              likeButtonRect.right,
              lessThanOrEqualTo(bookmarkButtonRect.left),
            );
            expect(
              bookmarkButtonRect.right,
              closeTo(cardRect.right - 14, 0.5),
              reason:
                  'Bookmark button should anchor to trailing content column edge',
            );
          },
        );
      }
    }

    testWidgets(
      'keeps read-only reply like metric aligned with parent column 1 and 16px glyph',
      (tester) async {
        tester.view.physicalSize = const Size(390, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          gfApp(
            SingleChildScrollView(
              child: GfReplyThreadCard(
                parentAuthorName: 'Bob',
                parentAuthorUsername: 'bob',
                parentAvatarUrl: '',
                parentTime: '1h',
                parentExcerpt: 'Parent body',
                topicReplyCount: 0,
                topicViewCount: 42,
                replyAuthorName: 'Alice',
                replyAuthorUsername: 'alice',
                replyAvatarUrl: '',
                replyTime: '5m',
                replyExcerpt: 'Read-only viewer reply',
                likeCount: 5,
                replyActionLabel: 'Replies',
                onTap: () {},
              ),
            ),
          ),
        );

        final eyeFinder = find.byWidgetPredicate(
          (w) => w is GfSymbol && w.name == 'eye',
        );
        final heartFinder = find.byWidgetPredicate(
          (w) => w is GfSymbol && w.name == 'heart',
        );
        final replyMsgFinder = find.byWidgetPredicate(
          (w) => w is GfSymbol && w.name == 'message-circle',
        );

        expect(tester.widget<GfSymbol>(eyeFinder).size, GfIconSize.sm);
        expect(tester.widget<GfSymbol>(heartFinder).size, GfIconSize.sm);

        final eyeRect = tester.getRect(eyeFinder);
        final heartRect = tester.getRect(heartFinder);
        final replyMsgRect = tester.getRect(replyMsgFinder);

        expect(
          eyeRect.left,
          closeTo(heartRect.left, 0.5),
          reason:
              'Parent eye (even with 0 replies) and read-only reply heart share column 1 dx',
        );
        expect(
          replyMsgRect.center.dy,
          closeTo(heartRect.center.dy, 0.5),
          reason:
              'Read-only reply heart must vertically align with interactive reply icon',
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
