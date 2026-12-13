import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

import '../helpers.dart';

void main() {
  for (final (width, scale) in [(390.0, 1.0), (320.0, 2.0)]) {
    testWidgets('author and category share compact metadata at $width/$scale', (
      tester,
    ) async {
      var authorTaps = 0;
      var categoryTaps = 0;
      var cardTaps = 0;
      await tester.pumpWidget(
        gfApp(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: SizedBox(
              width: width,
              child: GfTopicCard(
                title: 'Campus',
                description: '',
                authorName: 'Student',
                authorAvatarUrl: '',
                activityText: 'now',
                categories: [
                  GfTopicCategory(
                    name: '论坛运营',
                    color: Colors.green,
                    onTap: () => categoryTaps++,
                  ),
                ],
                imageUrls: const [],
                replyCount: 0,
                viewCount: 0,
                pinned: true,
                onAuthorTap: () => authorTaps++,
                onTap: () => cardTaps++,
              ),
            ),
          ),
        ),
      );
      final author = find
          .ancestor(of: find.text('Student'), matching: find.byType(InkWell))
          .first;
      final authorRect = tester.getRect(author);
      final categoryRect = tester.getRect(find.byType(GfChip));
      expect(authorRect.height, greaterThanOrEqualTo(44));
      expect(categoryRect.height, greaterThanOrEqualTo(44));
      expect(authorRect.overlaps(categoryRect), isFalse);
      expect(categoryRect.center.dy, closeTo(authorRect.center.dy, .01));
      expect(
        tester.getTopLeft(find.text('Campus')).dy - authorRect.bottom,
        inInclusiveRange(0, 4),
      );
      await tester.tap(find.text('Student'));
      await tester.ensureVisible(find.text('论坛运营'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('论坛运营'));
      expect(authorTaps, 1);
      expect(categoryTaps, 1);
      expect(cardTaps, 0);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'long display name truncates before moving date or category to another row',
    (tester) async {
      const name = 'Sile Liu(WALKERKILLER)';
      var authorTaps = 0;
      var categoryTaps = 0;
      var cardTaps = 0;
      await tester.pumpWidget(
        gfApp(
          SizedBox(
            width: 390,
            child: GfTopicCard(
              title: 'Campus',
              description: '',
              authorName: name,
              authorAvatarUrl: '',
              activityText: '2026-09-18',
              categories: [
                GfTopicCategory(
                  name: '闲聊茶馆',
                  color: Colors.green,
                  onTap: () => categoryTaps++,
                ),
              ],
              imageUrls: const [],
              replyCount: 0,
              viewCount: 0,
              onAuthorTap: () => authorTaps++,
              onTap: () => cardTaps++,
            ),
          ),
        ),
      );
      final authorTarget = find
          .ancestor(of: find.text(name), matching: find.byType(InkWell))
          .first;
      final author = tester.getRect(authorTarget);
      final category = tester.getRect(find.byType(GfChip));
      final card = tester.getRect(find.byType(GfTopicCard));
      final date = tester.getRect(find.text('2026-09-18'));
      final nameCenterY = tester.getCenter(find.text(name)).dy;
      expect(category.center.dy, closeTo(author.center.dy, .01));
      expect(date.center.dy, closeTo(nameCenterY, .5));
      expect(
        tester.getCenter(find.text('闲聊茶馆')).dy,
        closeTo(nameCenterY, .5),
      );
      expect(
        tester.getTopLeft(find.text('Campus')).dy - card.top,
        closeTo(44, .5),
      );
      expect(
        tester.getTopLeft(find.text('Campus')).dy - author.bottom,
        inInclusiveRange(0, 4),
      );
      expect(author.overlaps(category), isFalse);
      expect(category.right, lessThanOrEqualTo(card.right));
      for (final target in [author, category]) {
        expect(target.width, greaterThanOrEqualTo(44));
        // 卡片位于分数坐标时 getRect 的高度差带浮点尾差，布局高度实际为 44。
        expect(target.height, closeTo(44, 0.01));
      }
      final nameText = tester.widget<Text>(find.text(name));
      final nameParagraph = tester.renderObject<RenderParagraph>(
        find.text(name),
      );
      expect(nameText.maxLines, 1);
      expect(nameText.overflow, TextOverflow.ellipsis);
      expect(
        nameParagraph.didExceedMaxLines,
        isTrue,
        reason:
            'The name must actually truncate, not merely declare an overflow style.',
      );
      expect(
        tester
            .renderObject<RenderParagraph>(find.text('2026-09-18'))
            .didExceedMaxLines,
        isFalse,
      );
      expect(
        tester
            .renderObject<RenderParagraph>(find.text('闲聊茶馆'))
            .didExceedMaxLines,
        isFalse,
      );
      await tester.tap(authorTarget);
      await tester.tap(find.text('闲聊茶馆'));
      expect(authorTaps, 1);
      expect(categoryTaps, 1);
      expect(cardTaps, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'narrow large-text metadata keeps multiple categories in one scrollable row',
    (tester) async {
      const name = 'Sile Liu(WALKERKILLER)';
      const labels = ['闲聊茶馆', '论坛运营', '校园生活'];
      final selected = <String>[];
      var authorTaps = 0;
      var cardTaps = 0;
      await tester.pumpWidget(
        gfApp(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 320,
              child: GfTopicCard(
                title: 'Campus',
                description: '',
                authorName: name,
                authorAvatarUrl: '',
                activityText: '2026-09-18',
                categories: [
                  for (final label in labels)
                    GfTopicCategory(
                      name: label,
                      color: Colors.green,
                      onTap: () => selected.add(label),
                    ),
                ],
                imageUrls: const [],
                replyCount: 0,
                viewCount: 0,
                pinned: true,
                onAuthorTap: () => authorTaps++,
                onTap: () => cardTaps++,
              ),
            ),
          ),
        ),
      );
      final authorTarget = find
          .ancestor(of: find.text(name), matching: find.byType(InkWell))
          .first;
      final author = tester.getRect(authorTarget);
      final date = tester.getRect(find.text('2026-09-18'));
      expect(date.center.dy, closeTo(tester.getCenter(find.text(name)).dy, .5));
      expect(author.width, greaterThanOrEqualTo(44));
      expect(author.height, greaterThanOrEqualTo(44));
      expect(
        tester.renderObject<RenderParagraph>(find.text(name)).didExceedMaxLines,
        isTrue,
      );
      for (final chip in find.byType(GfChip).evaluate()) {
        final rect = tester.getRect(find.byWidget(chip.widget));
        expect(rect.center.dy, closeTo(author.center.dy, .01));
        expect(rect.width, greaterThanOrEqualTo(44));
        expect(rect.height, greaterThanOrEqualTo(44));
      }
      expect(
        tester.getTopLeft(find.text('Campus')).dy - author.bottom,
        inInclusiveRange(0, 4),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(authorTarget);
      await tester.ensureVisible(find.text(labels.last));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(authorTarget),
        author,
        reason: 'Only categories scroll; author and date stay in place.',
      );
      expect(tester.getRect(find.text('2026-09-18')), date);
      await tester.tap(find.text(labels.last));
      expect(authorTaps, 1);
      expect(selected, [labels.last]);
      expect(cardTaps, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'feed metadata sits higher while content stays clear of tap targets',
    (tester) async {
      await tester.pumpWidget(
        gfApp(
          SizedBox(
            width: 390,
            child: GfTopicCard(
              title: 'Title',
              description: 'Body preview',
              authorName: 'Author',
              authorAvatarUrl: '',
              imageUrls: const [],
              activityText: 'now',
              replyCount: 0,
              viewCount: 0,
              likeTooltip: 'Like',
              onLike: (_) async => true,
              onAuthorTap: () {},
              categories: [
                GfTopicCategory(
                  name: 'Category',
                  color: Colors.blue,
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      );
      final author = tester.getRect(find.text('Author'));
      final card = tester.getRect(find.byType(GfTopicCard));
      final title = tester.getRect(find.text('Title'));
      final body = tester.getRect(find.text('Body preview'));
      final action = tester.getRect(
        find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == 'Like',
        ),
      );
      final authorTarget = tester.getRect(
        find
            .ancestor(of: find.text('Author'), matching: find.byType(InkWell))
            .first,
      );
      final categoryTarget = tester.getRect(find.byType(GfChip));
      final avatar = tester.getRect(find.byType(GfAvatar));
      expect(author.center.dy - card.top, closeTo(30, .5));
      expect(
        tester.getCenter(find.text('now')).dy - card.top,
        closeTo(30, .5),
      );
      expect(
        tester.getCenter(find.text('Category')).dy - card.top,
        closeTo(30, .5),
      );
      expect(avatar.size, const Size.square(40));
      expect(avatar.top - card.top, closeTo(20, .5));
      expect((avatar.top - author.top).abs(), lessThanOrEqualTo(3));
      expect(avatar.bottom, greaterThan(title.top));
      expect(avatar.bottom, lessThanOrEqualTo(title.bottom));
      final avatarTargetFinder = find
          .ancestor(of: find.byType(GfAvatar), matching: find.byType(InkWell))
          .first;
      final avatarTarget = tester.getRect(avatarTargetFinder);
      expect(avatarTarget.size, const Size.square(44));
      expect(avatarTarget.overlaps(authorTarget), isFalse);
      expect(avatarTarget.overlaps(categoryTarget), isFalse);
      expect(avatarTarget.overlaps(title), isFalse);
      expect(authorTarget.overlaps(categoryTarget), isFalse);
      expect(title.top - author.bottom, inInclusiveRange(3, 6));
      expect(body.top - title.bottom, closeTo(6, .5));
      expect(action.top - body.bottom, closeTo(0, .5));
      expect(card.bottom - action.bottom, inInclusiveRange(0, 1.5));
      expect(card.height, lessThanOrEqualTo(144));
      expect(action.height, greaterThanOrEqualTo(44));
      expect(title.top, greaterThanOrEqualTo(authorTarget.bottom));
      expect(title.top, greaterThanOrEqualTo(categoryTarget.bottom));
      expect(authorTarget.height, greaterThanOrEqualTo(44));
      expect(categoryTarget.height, greaterThanOrEqualTo(44));
      expect(
        tester.widget<GfCard>(find.byType(GfCard)).dividerInset,
        0,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('feed uses one timestamp and distinct title/excerpt hierarchy', (
    tester,
  ) async {
    await tester.pumpWidget(
      gfApp(
        const SizedBox(
          width: 390,
          child: GfTopicCard(
            title: 'Campus',
            description: 'A short preview',
            authorName: 'Student',
            authorAvatarUrl: '',
            imageUrls: [],
            categories: [],
            activityText: 'now',
            replyCount: 4,
            viewCount: 12,
            likeCount: 5,
          ),
        ),
      ),
    );
    expect(find.text('now'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    final titleSize = tester.widget<Text>(find.text('Campus')).style!.fontSize!;
    final bodySize =
        tester.widget<Text>(find.text('A short preview')).style!.fontSize!;
    expect(titleSize, greaterThan(bodySize));
    expect(titleSize, 17);
    expect(bodySize, 16);
    for (final label in ['Campus', 'A short preview']) {
      final style = tester.widget<Text>(find.text(label)).style!;
      expect(style.fontSize! * style.height!, closeTo(24, .01));
    }
    expect(tester.getSize(find.byType(GfTopicCard)).height, lessThan(200));
  });

  testWidgets('like action updates the shown count and keeps it on failure', (
    tester,
  ) async {
    var liked = false;
    var likeCount = 5;
    var succeed = true;
    await tester.pumpWidget(
      gfApp(
        StatefulBuilder(
          builder: (context, setState) => SizedBox(
            width: 390,
            child: GfTopicCard(
              title: 'Campus',
              description: 'A short preview',
              authorName: 'Student',
              authorAvatarUrl: '',
              imageUrls: const [],
              categories: const [],
              activityText: 'now',
              replyCount: 4,
              viewCount: 12,
              likeCount: likeCount,
              liked: liked,
              likeTooltip: '点赞',
              bookmarkTooltip: '收藏',
              onBookmark: (_) async => true,
              onLike: (target) async {
                if (!succeed) return false;
                setState(() {
                  liked = target;
                  likeCount += target ? 1 : -1;
                });
                return true;
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('5'), findsOneWidget);
    expect(find.byIcon(Icons.thumb_up_outlined), findsNothing);
    final likeTarget = tester.getSize(find.byTooltip('点赞'));
    expect(likeTarget.width, greaterThanOrEqualTo(44));
    expect(likeTarget.height, greaterThanOrEqualTo(44));
    final bookmarkTarget = tester.getSize(find.byTooltip('收藏'));
    expect(bookmarkTarget.width, greaterThanOrEqualTo(44));
    expect(bookmarkTarget.height, greaterThanOrEqualTo(44));
    await tester.tap(find.byTooltip('点赞'));
    await tester.pumpAndSettle();
    expect(find.text('6'), findsOneWidget);
    succeed = false;
    await tester.tap(find.byTooltip('点赞'));
    await tester.pumpAndSettle();
    expect(find.text('6'), findsOneWidget);
  });

  testWidgets(
    'feed image opens the shared lightbox without navigating the card',
    (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        gfApp(
          SizedBox(
            width: 390,
            child: GfTopicCard(
              title: 'Campus',
              description: 'A short preview',
              authorName: 'Student',
              authorAvatarUrl: '',
              imageUrls: const ['https://example.test/preview.png'],
              categories: const [],
              activityText: 'now',
              replyCount: 0,
              viewCount: 1,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(Image).first);
      // The lightbox keeps its network image loading animation in widget tests.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(tapped, isFalse);
      expect(find.byType(GfImageViewer), findsOneWidget);
    },
  );

  testWidgets('avatar and name may open different author targets', (
    tester,
  ) async {
    var avatarTaps = 0;
    var nameTaps = 0;
    var cardTaps = 0;
    Widget card({VoidCallback? onAvatarTap}) => gfApp(
      SizedBox(
        width: 390,
        child: GfTopicCard(
          title: 'Campus',
          description: '',
          authorName: 'Student',
          authorAvatarUrl: '',
          activityText: 'now',
          categories: const [],
          imageUrls: const [],
          replyCount: 0,
          viewCount: 0,
          onAuthorTap: () => nameTaps++,
          onAvatarTap: onAvatarTap,
          onTap: () => cardTaps++,
        ),
      ),
    );
    await tester.pumpWidget(card(onAvatarTap: () => avatarTaps++));
    await tester.tap(find.byType(GfAvatar));
    await tester.tap(find.text('Student'));
    expect((avatarTaps, nameTaps, cardTaps), (1, 1, 0));
    // Without a dedicated avatar target the avatar keeps the author target.
    await tester.pumpWidget(card());
    await tester.tap(find.byType(GfAvatar));
    expect((avatarTaps, nameTaps, cardTaps), (1, 2, 0));
  });

  testWidgets('author name and image support keyboard activation', (
    tester,
  ) async {
    var authorTaps = 0;
    var cardTaps = 0;
    await tester.pumpWidget(
      gfApp(
        SizedBox(
          width: 390,
          child: GfTopicCard(
            title: 'Campus',
            description: 'A short preview',
            authorName: 'A',
            authorAvatarUrl: '',
            onAuthorTap: () => authorTaps++,
            onTap: () => cardTaps++,
            imageUrls: const ['https://example.test/preview.png'],
            imageSemanticLabelBuilder: (index, count) => '查看图片 $index / $count',
            categories: const [],
            activityText: 'now',
            replyCount: 0,
            viewCount: 1,
          ),
        ),
      ),
    );
    final author = find
        .ancestor(of: find.text('A'), matching: find.byType(InkWell))
        .first;
    expect(tester.getSize(author).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(author).height, greaterThanOrEqualTo(44));
    Focus.of(tester.element(find.text('A'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(authorTaps, 1);
    expect(cardTaps, 0);
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('查看图片 1 / 1'), findsOneWidget);
    Focus.of(tester.element(find.byType(Image).first)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(GfImageViewer), findsOneWidget);
    expect(cardTaps, 0);
    semantics.dispose();
  });

  testWidgets(
    'compact feed remains readable on narrow screens with large text',
    (tester) async {
      await tester.pumpWidget(
        gfApp(
          const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 320,
              child: GfTopicCard(
                title: 'A longer campus discussion title',
                description: 'A longer preview that wraps onto several lines',
                authorName: 'A long author name',
                authorAvatarUrl: '',
                imageUrls: [],
                categories: [],
                activityText: '2 hours ago',
                replyCount: 10,
                viewCount: 100,
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('2 hours ago'), findsOneWidget);
    },
  );
  for (final (name, count, ratio) in [
    ('text only', 0, 1.5),
    ('portrait single', 1, 0.75),
    ('landscape single', 1, 16 / 9),
    ('portrait gallery', 5, 0.75),
    ('landscape pair', 2, 16 / 9),
    ('landscape stack', 7, 16 / 9),
  ]) {
    testWidgets('$name preserves its intended feed placement', (tester) async {
      await tester.pumpWidget(
        gfApp(
          SizedBox(
            width: 390,
            child: GfTopicCard(
              title: 'Campus',
              description: 'A short preview',
              authorName: 'Student',
              authorAvatarUrl: '',
              categories: const [],
              activityText: 'now',
              replyCount: 0,
              viewCount: 1,
              imageAspectRatio: ratio,
              imageUrls: List.generate(
                count,
                (i) => 'https://example.test/$i.png',
              ),
            ),
          ),
        ),
      );
      final photos = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.frameBuilder != null &&
            w.image is ResizeImage &&
            (w.image as ResizeImage).imageProvider is NetworkImage,
      );
      expect(photos, findsNWidgets(count > 3 ? 3 : count));
      if (count == 0) return;
      final first = tester.getRect(photos.first);
      final title = tester.getRect(find.text('Campus'));
      if (count == 1 && ratio < 1) {
        expect(first.left, greaterThan(title.right));
        expect(first.top, title.top);
      } else {
        expect(
          first.top,
          greaterThan(tester.getRect(find.text('A short preview')).bottom),
        );
      }
      for (final photo in tester.widgetList<Image>(photos)) {
        expect(photo.fit, BoxFit.cover);
      }
      expect(find.byType(ImageFiltered), findsNothing);
      if (count >= 2) {
        final shown = count > 3 ? 3 : count;
        final rects = List.generate(shown, (i) => tester.getRect(photos.at(i)));
        for (int i = 1; i < rects.length; i++) {
          expect(rects[i].top, closeTo(rects.first.top, .5));
          expect(rects[i].left, greaterThan(rects[i - 1].right));
        }
        if (count > 3) {
          expect(find.text('+${count - 3}'), findsOneWidget);
        }
      }
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('a two-image topic retains both images', (tester) async {
    await tester.pumpWidget(
      gfApp(
        const SizedBox(
          width: 390,
          child: GfTopicCard(
            title: 'Campus',
            description: 'Two views',
            authorName: 'Student',
            authorAvatarUrl: '',
            categories: [],
            imageUrls: [
              'https://example.test/one.png',
              'https://example.test/two.png',
            ],
            activityText: 'now',
            replyCount: 0,
            viewCount: 1,
          ),
        ),
      ),
    );
    final images = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => image.image)
        .whereType<ResizeImage>()
        .map((image) => image.imageProvider)
        .whereType<NetworkImage>()
        .map((image) => image.url);
    expect(images, contains('https://example.test/one.png'));
    expect(images, contains('https://example.test/two.png'));
  });

  testWidgets('feed picks the closest DPR-sized variant before image decode', (
    tester,
  ) async {
    await tester.pumpWidget(
      gfApp(
        MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 2),
          child: SizedBox(
            width: 390,
            child: GfTopicCard(
              title: 'Campus',
              description: 'Stable image geometry',
              authorName: 'Student',
              authorAvatarUrl: '',
              categories: const [],
              imageUrls: const ['https://example.test/original.jpg'],
              imageMetadata: const [
                GfTopicImageMetadata(
                  url: 'https://example.test/original.jpg',
                  width: 2048,
                  height: 1152,
                  variants: [
                    GfTopicImageVariant(
                      url: 'https://example.test/image__w320.jpg',
                      width: 320,
                      height: 180,
                    ),
                    GfTopicImageVariant(
                      url: 'https://example.test/image__w640.jpg',
                      width: 640,
                      height: 360,
                    ),
                  ],
                ),
              ],
              activityText: 'now',
              replyCount: 0,
              viewCount: 1,
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image).first);
    final resize = image.image as ResizeImage;
    expect((resize.imageProvider as NetworkImage).url, contains('__w640.jpg'));
    final renderedWidth = tester.getSize(find.byType(Image).first).width;
    expect(
      resize.width,
      (renderedWidth *
              MediaQuery.devicePixelRatioOf(
                tester.element(find.byType(Image).first),
              ))
          .round(),
    );
    expect(resize.width, lessThanOrEqualTo(640));
    expect(resize.height, (resize.width! * 360 / 640).round());
    expect(
      tester.getSize(find.byType(Image).first).height,
      renderedWidth * 1152 / 2048,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'untitled moment hides the title but keeps description and meta',
    (tester) async {
      await tester.pumpWidget(
        gfApp(
          GfTopicCard(
            title: '',
            description: '只有正文的瞬间',
            authorName: 'Student',
            authorAvatarUrl: '',
            activityText: 'now',
            categories: const <GfTopicCategory>[],
            imageUrls: const <String>[],
            replyCount: 0,
            viewCount: 1,
          ),
        ),
      );

      expect(find.text('只有正文的瞬间'), findsOneWidget);
      expect(find.text('Student'), findsOneWidget);
      // 空标题不占位：不渲染空标题 Text（标题字号 17 / w600）。
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is Text &&
              w.data == '' &&
              w.style?.fontSize == 17 &&
              w.style?.fontWeight == FontWeight.w600,
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a title span owns the title slot with inline widgets', (
    tester,
  ) async {
    await tester.pumpWidget(
      gfApp(
        GfTopicCard(
          title: 'plain fallback',
          titleSpan: const TextSpan(
            text: '瞬间 ',
            children: <InlineSpan>[
              WidgetSpan(
                child: SizedBox(key: Key('inline'), width: 20, height: 20),
              ),
            ],
          ),
          description: '',
          authorName: 'Student',
          authorAvatarUrl: '',
          activityText: 'now',
          categories: const <GfTopicCategory>[],
          imageUrls: const <String>[],
          replyCount: 0,
          viewCount: 1,
        ),
      ),
    );

    expect(find.byKey(const Key('inline')), findsOneWidget);
    expect(find.text('plain fallback'), findsNothing);
    final RichText title = tester.widget<RichText>(
      find
          .ancestor(
            of: find.byKey(const Key('inline')),
            matching: find.byType(RichText),
          )
          .first,
    );
    expect(title.text.style?.fontWeight, FontWeight.w600);
    expect(title.maxLines, 2);
    expect(tester.takeException(), isNull);
  });

  group('feed context', () {
    Widget card({
      GfTopicContext? feedContext,
      String description = 'A short preview',
      double scale = 1,
      VoidCallback? onTap,
      TextDirection direction = TextDirection.ltr,
    }) => gfApp(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Directionality(
          textDirection: direction,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 390,
              child: GfTopicCard(
                title: 'Campus',
                description: description,
                authorName: 'Student',
                authorAvatarUrl: '',
                activityText: 'now',
                categories: const [],
                imageUrls: const [],
                replyCount: 3,
                viewCount: 7,
                onTap: onTap,
                // For You is signed in, so the footer carries its controls.
                onLike: (_) async => true,
                onBookmark: (_) async => true,
                feedContext: feedContext,
              ),
            ),
          ),
        ),
      ),
    );

    // The reply metric shares the message-circle glyph; scope to the seal container.
    Finder seal(String symbol) => find.descendant(
      of: find.byKey(const Key('gf-topic-card-reason-seal')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is GfSymbol && widget.name == symbol && widget.size == 16,
      ),
    );
    final trail = find.byKey(const Key('gf-topic-card-reason-trail'));

    testWidgets(
      'avatar, trail and seal share one axis down to the footer line',
      (tester) async {
        await tester.pumpWidget(card());
        final plainHeight = tester.getSize(find.byType(GfTopicCard)).height;
        await forEachBrightness(tester, (tester, brightness) async {
          await tester.pumpWidget(
            card(
              feedContext: const GfTopicContext(
                label: 'From someone you follow',
                symbol: 'user-round-check',
              ),
            ),
          );
          final mark = seal('user-round-check');
          final avatar = tester.getRect(find.byType(GfAvatar));
          final line = tester.getRect(trail);
          expect(
            tester.getSize(find.byType(GfTopicCard)).height,
            closeTo(plainHeight, .5),
          );
          for (final x in [tester.getCenter(mark).dx, line.center.dx]) {
            expect(x, closeTo(avatar.center.dx, .5));
          }
          expect(
            tester.getCenter(mark).dy,
            closeTo(tester.getCenter(find.text('3')).dy, 1),
          );
          // Even gaps: avatar, trail, then the seal's 28px disc.
          expect(line.top - avatar.bottom, closeTo(6, .5));
          expect(tester.getCenter(mark).dy - 14 - line.bottom, closeTo(6, .5));
          // Glyph only until asked: the label lives in the tooltip.
          expect(find.text('From someone you follow'), findsNothing);
          expect(tester.takeException(), isNull);
        });
      },
    );

    testWidgets(
      'tapping the seal traces the trail and unrolls the label beside it',
      (tester) async {
        var opened = 0;
        await tester.pumpWidget(
          card(
            onTap: () => opened++,
            feedContext: const GfTopicContext(
              label: 'A category you have posted in',
              symbol: 'folder',
            ),
          ),
        );
        await tester.tap(seal('folder'));
        await tester.pump(const Duration(milliseconds: 300));
        final label = find.text('A category you have posted in');
        expect(label, findsOneWidget);
        expect(opened, 0);
        final sealRect = tester.getRect(seal('folder'));
        expect(tester.getRect(label).left, greaterThan(sealRect.right + 6));
        expect(
          tester.getCenter(label).dy,
          closeTo(tester.getCenter(seal('folder')).dy, 1),
        );
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(label, findsNothing);
      },
    );

    testWidgets('the label unrolls toward the leading side in RTL', (
      tester,
    ) async {
      await tester.pumpWidget(
        card(
          direction: TextDirection.rtl,
          feedContext: const GfTopicContext(label: 'reason', symbol: 'folder'),
        ),
      );
      await tester.tap(seal('folder'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.getRect(find.text('reason')).right,
        lessThan(tester.getRect(seal('folder')).left - 6),
      );
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'short title-only card keeps the seal clear of the avatar at ${scale}x',
        (tester) async {
          await tester.pumpWidget(
            card(
              description: '',
              scale: scale,
              feedContext: const GfTopicContext(
                label: 'New replies',
                symbol: 'message-circle',
                newReplies: true,
              ),
            ),
          );
          // The seal is a 28px disc around the glyph's center.
          expect(
            tester.getCenter(seal('message-circle')).dy - 14,
            greaterThan(tester.getBottomLeft(find.byType(GfAvatar)).dy),
          );
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets('new replies tint the reply count; other reasons do not', (
      tester,
    ) async {
      await tester.pumpWidget(
        card(
          feedContext: const GfTopicContext(
            label: 'New replies',
            symbol: 'message-circle',
            newReplies: true,
          ),
        ),
      );
      final primary = GfTheme.colorsOf(
        tester.element(find.byType(GfTopicCard)),
      ).primary;
      expect(tester.widget<Text>(find.text('3')).style?.color, primary);
      expect(tester.widget<Text>(find.text('7')).style?.color, isNot(primary));

      await tester.pumpWidget(card());
      expect(trail, findsNothing);
      expect(tester.widget<Text>(find.text('3')).style?.color, isNot(primary));
    });

    testWidgets('every reason stamps the same seal in the same place', (
      tester,
    ) async {
      Offset? place;
      for (final symbol in ['user-round-check', 'folder', 'message-circle']) {
        await tester.pumpWidget(
          card(
            feedContext: GfTopicContext(label: 'reason', symbol: symbol),
          ),
        );
        expect(seal(symbol), findsOneWidget, reason: symbol);
        place ??= tester.getCenter(seal(symbol));
        expect(tester.getCenter(seal(symbol)), place, reason: symbol);
      }
    });
  });

  group('X-style 5-column action row and quote card', () {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 2.0)]) {
      testWidgets(
        '5-column action row keeps order, >=44x44 targets, and zero overlap at $width/${scale}x',
        (tester) async {
          await tester.pumpWidget(
            gfApp(
              MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: SizedBox(
                  width: width,
                  child: GfTopicCard(
                    title: 'Campus',
                    description: 'Compact X action bar check',
                    authorName: 'Student',
                    authorAvatarUrl: '',
                    activityText: 'now',
                    categories: const [],
                    imageUrls: const [],
                    replyCount: 1534,
                    repostCount: 9397,
                    likeCount: 130000,
                    viewCount: 2140000,
                    repostTooltip: 'Repost',
                    likeTooltip: 'Like',
                    bookmarkTooltip: 'Bookmark',
                    onRepost: () {},
                    onLike: (_) async => true,
                    onBookmark: (_) async => true,
                  ),
                ),
              ),
            ),
          );

          expect(tester.takeException(), isNull);
          expect(find.text('1.5k'), findsOneWidget);
          expect(find.text('9.4k'), findsOneWidget);
          expect(find.text('130k'), findsOneWidget);
          expect(find.text('2.1m'), findsOneWidget);

          final replyRect = tester.getRect(find.text('1.5k'));
          final repostRect = tester.getRect(find.byTooltip('Repost'));
          final likeRect = tester.getRect(find.byTooltip('Like'));
          final viewsRect = tester.getRect(find.text('2.1m'));
          final bookmarkRect = tester.getRect(find.byTooltip('Bookmark'));

          // Order: replies | reposts | likes | views | bookmark
          expect(replyRect.left, lessThan(repostRect.left));
          expect(repostRect.right, lessThanOrEqualTo(likeRect.left + 0.01));
          expect(likeRect.right, lessThanOrEqualTo(viewsRect.left + 0.01));
          expect(viewsRect.right, lessThanOrEqualTo(bookmarkRect.left + 0.01));

          // Every interactive control maintains >=44x44 touch target with zero overlap.
          for (final rect in [repostRect, likeRect, bookmarkRect]) {
            expect(rect.width, greaterThanOrEqualTo(44));
            expect(rect.height, greaterThanOrEqualTo(44));
          }
          expect(repostRect.overlaps(likeRect), isFalse);
          expect(likeRect.overlaps(bookmarkRect), isFalse);
          expect(repostRect.overlaps(bookmarkRect), isFalse);
        },
      );
    }

    testWidgets('repost active state uses success color and isolates taps', (
      tester,
    ) async {
      var repostTaps = 0;
      var cardTaps = 0;
      await forEachBrightness(tester, (tester, brightness) async {
        await tester.pumpWidget(
          gfApp(
            SizedBox(
              width: 390,
              child: GfTopicCard(
                title: 'Campus',
                description: 'Repost color test',
                authorName: 'Student',
                authorAvatarUrl: '',
                activityText: 'now',
                categories: const [],
                imageUrls: const [],
                replyCount: 1,
                repostCount: 16,
                reposted: true,
                likeCount: 2,
                viewCount: 3,
                repostTooltip: 'Undo repost',
                onRepost: () => repostTaps++,
                onTap: () => cardTaps++,
              ),
            ),
            brightness: brightness,
          ),
        );

        final colors = GfTheme.colorsOf(
          tester.element(find.byType(GfTopicCard)),
        );
        final symbol = tester.widget<GfSymbol>(
          find.byWidgetPredicate(
            (w) => w is GfSymbol && w.name == 'repeat-2',
          ),
        );
        expect(symbol.color, colors.success);
        expect(tester.widget<Text>(find.text('16')).style?.color, colors.success);
      });

      await tester.tap(find.byTooltip('Undo repost'));
      await tester.pump();
      expect(repostTaps, 1);
      expect(cardTaps, 0);
    });

    testWidgets('quoted topic card renders cleanly and handles independent tap', (
      tester,
    ) async {
      var cardTaps = 0;
      var quoteTaps = 0;
      await tester.pumpWidget(
        gfApp(
          SizedBox(
            width: 390,
            child: GfTopicCard(
              title: 'truly true',
              description: '',
              authorName: 'yzxoi',
              authorAvatarUrl: '',
              activityText: '5d',
              categories: const [],
              imageUrls: const [],
              replyCount: 0,
              repostCount: 1,
              likeCount: 3,
              viewCount: 130,
              onTap: () => cardTaps++,
              quotedTopic: GfQuotedTopicData(
                id: 77,
                authorName: 'Antonio',
                activityText: '5d',
                title: 'Taking over unfinished work',
                description: 'Open GitHub, there is a PR.',
                thumbnailUrl: 'https://example.test/thumb.png',
                onTap: () => quoteTaps++,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(GfQuotedTopicCard), findsOneWidget);
      expect(find.text('Antonio'), findsOneWidget);
      expect(find.text('Taking over unfinished work'), findsOneWidget);
      expect(find.text('Open GitHub, there is a PR.'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('gf-quoted-topic-card-77')));
      await tester.pump();
      expect(quoteTaps, 1);
      expect(cardTaps, 0);
    });

    testWidgets('unavailable quoted topic renders muted tombstone and supports remove', (
      tester,
    ) async {
      var removed = 0;
      await tester.pumpWidget(
        gfApp(
          SizedBox(
            width: 390,
            child: GfQuotedTopicCard(
              data: const GfQuotedTopicData(
                id: 88,
                title: 'Should stay hidden',
                authorName: 'Secret',
                unavailable: true,
                unavailableLabel: '该帖子已不可用',
              ),
              removeTooltip: '移除引用',
              onRemove: () => removed++,
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('gf-quoted-topic-unavailable-88')), findsOneWidget);
      expect(find.text('该帖子已不可用'), findsOneWidget);
      expect(find.text('Should stay hidden'), findsNothing);
      expect(find.text('Secret'), findsNothing);

      final removeRect = tester.getRect(find.byTooltip('移除引用'));
      expect(removeRect.width, greaterThanOrEqualTo(44));
      expect(removeRect.height, greaterThanOrEqualTo(44));
      await tester.tap(find.byTooltip('移除引用'));
      await tester.pump();
      expect(removed, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
