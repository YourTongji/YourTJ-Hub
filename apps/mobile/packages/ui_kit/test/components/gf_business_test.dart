import 'dart:io';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

import '../helpers.dart';

void main() {
  group('GfFloatingControls', () {
    testWidgets('review regression: action titles label tappable semantics', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        gfApp(
          GfFloatingControls(
            onOpenReply: null,
            actions: [
              for (final label in ['点赞 · 12', '收藏', '关注帖子'])
                GfTopicAction(
                  symbol: 'heart',
                  title: label,
                  active: label == '收藏',
                  activeColor: GfColors.light.primary,
                  onTap: () => taps++,
                ),
            ],
          ),
        ),
      );
      for (final label in ['点赞 · 12', '收藏', '关注帖子']) {
        expect(find.byTooltip(label), findsOneWidget);
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          matchesSemantics(
            label: label,
            isButton: true,
            hasTapAction: true,
            hasEnabledState: true,
            isEnabled: true,
            hasToggledState: true,
            isToggled: label == '收藏',
          ),
        );
        await tester.tap(find.byTooltip(label));
      }
      expect(taps, 3);
      semantics.dispose();
    });

    testWidgets('reply action has one accessible name with or without text', (
      tester,
    ) async {
      const label = 'Join discussion';
      for (final width in [80.0, 360.0]) {
        await tester.pumpWidget(
          gfApp(
            SizedBox(
              width: width,
              child: GfFloatingControls(
                actions: const [],
                onOpenReply: () {},
                joinLabel: label,
              ),
            ),
          ),
        );
        expect(find.text(label), width == 80 ? findsNothing : findsOneWidget);
        expect(find.byTooltip(label), findsOneWidget);
        expect(
          tester.getSemantics(find.bySemanticsLabel(label)),
          isSemantics(
            label: label,
            tooltip: '',
            isButton: true,
            hasTapAction: true,
          ),
        );
      }
    });

    testWidgets('localized dock fits narrow screens and large text', (
      tester,
    ) async {
      for (final width in [280.0, 360.0]) {
        for (final scale in [1.0, 2.0]) {
          var replies = 0;
          await tester.pumpWidget(
            gfApp(
              MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: SizedBox(
                  width: width,
                  child: GfFloatingControls(
                    currentNo: 1234,
                    maxNo: 9999,
                    onFloorTap: () {},
                    joinLabel: 'An Diskussion teilnehmen',
                    onOpenReply: () => replies++,
                    actions: List.generate(
                      3,
                      (_) => GfTopicAction(
                        symbol: 'heart',
                        active: false,
                        activeColor: GfColors.light.error,
                        onTap: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final reply = find.byWidgetPredicate(
            (w) => w is GfSymbol && w.name == 'comment-plus',
          );
          await tester.tap(reply);
          expect(replies, 1);
        }
      }
    });

    testWidgets('renders floor button, actions and join button', (
      tester,
    ) async {
      await tester.pumpWidget(
        gfApp(
          GfFloatingControls(
            actions: <GfTopicAction>[
              GfTopicAction(
                symbol: 'heart-filled',
                active: true,
                activeColor: GfColors.light.error,
                onTap: () {},
              ),
            ],
            onOpenReply: () {},
            currentNo: 3,
            maxNo: 120,
            onFloorTap: () {},
          ),
        ),
      );
      expect(find.text('3 / 120'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is GfSymbol && widget.name == 'heart-filled',
        ),
        findsOneWidget,
      );
      expect(find.text('参与讨论'), findsOneWidget);
    });

    testWidgets(
      'floor number keeps its natural width while the dock has room',
      (tester) async {
        // Issue #886: the floor number was sliced into "1 …" on phones even
        // though the reply control left most of its flex share unused.
        await tester.pumpWidget(
          gfApp(
            Align(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 390),
                child: GfFloatingControls(
                  currentNo: 1,
                  maxNo: 14,
                  onFloorTap: () {},
                  joinLabel: '参与讨论',
                  onOpenReply: () {},
                  actions: <GfTopicAction>[
                    for (int index = 0; index < 3; index++)
                      GfTopicAction(
                        symbol: 'heart',
                        active: false,
                        activeColor: GfColors.light.error,
                        onTap: () {},
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('参与讨论'), findsOneWidget);
        expectFloorNumberRenderedInFull(tester, '1 / 14');
      },
    );

    testWidgets(
      'floor number keeps its natural width without a reply control',
      (tester) async {
        // Locked topics and restricted categories drop the reply control while
        // the like/bookmark/watch actions stay, so the dock must not reserve
        // the reply footprint it has nowhere to spend.
        await tester.pumpWidget(
          gfApp(
            Align(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 272),
                child: GfFloatingControls(
                  currentNo: 1,
                  maxNo: 14,
                  onFloorTap: () {},
                  onOpenReply: null,
                  actions: <GfTopicAction>[
                    for (int index = 0; index < 3; index++)
                      GfTopicAction(
                        symbol: 'heart',
                        active: false,
                        activeColor: GfColors.light.error,
                        onTap: () {},
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('参与讨论'), findsNothing);
        expectFloorNumberRenderedInFull(tester, '1 / 14');
      },
    );

    testWidgets('dock dividers keep the footprint the dock reserves', (
      tester,
    ) async {
      // The floor sizing subtracts one `GfDivider(inset: 4)` per gap, i.e.
      // 4 * 2; a Flutter change that gave the hairline width along a Row would
      // squeeze the reply control without any other test noticing.
      await tester.pumpWidget(
        gfApp(
          GfFloatingControls(
            currentNo: 1,
            maxNo: 14,
            onFloorTap: () {},
            onOpenReply: () {},
            actions: const <GfTopicAction>[],
          ),
        ),
      );
      expect(tester.getSize(find.byType(GfDivider).first).width, 4 * 2);
      expect(find.byType(GfDivider), findsNWidgets(2));
    });

    testWidgets('hides floor button when maxNo is null', (tester) async {
      await tester.pumpWidget(
        gfApp(
          GfFloatingControls(
            actions: const <GfTopicAction>[],
            onOpenReply: () {},
          ),
        ),
      );
      expect(find.textContaining('/'), findsNothing);
      expect(find.text('参与讨论'), findsOneWidget);
    });
  });

  group('GfPostPositionRail', () {
    testWidgets('one-floor topics have a finite, disabled position slider', (
      tester,
    ) async {
      await tester.pumpWidget(
        gfApp(
          GfPostPositionRail(
            current: 1,
            max: 1,
            onSelect: (_) {},
            onEarliest: () {},
            onLatest: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
    });

    testWidgets('reports floor selection on tap', (tester) async {
      int? selected;
      await tester.pumpWidget(
        gfApp(
          SizedBox(
            height: 300,
            child: GfPostPositionRail(
              current: 1,
              max: 10,
              onSelect: (floor) => selected = floor,
              onEarliest: () {},
              onLatest: () {},
            ),
          ),
        ),
      );
      expect(find.text('1 / 10'), findsOneWidget);
      expect(find.text('最早'), findsOneWidget);
      expect(find.text('最新'), findsOneWidget);
      // The visible horizontal slider commits the selected floor.
      final Rect rect = tester.getRect(find.byType(Slider));
      await tester.tapAt(Offset(rect.left + rect.width * 0.8, rect.center.dy));
      await tester.pump();
      expect(selected, isNotNull);
      expect(selected, inInclusiveRange(5, 10));
    });
  });

  group('GfNotificationRow', () {
    testWidgets('renders unread styling with dot', (tester) async {
      await tester.pumpWidget(
        gfApp(
          GfNotificationRow(
            symbol: 'message-circle',
            tone: GfNotificationTone.primary,
            title: '有人回复了你',
            subtitle: '内容预览',
            time: '3 分钟前',
            unread: true,
          ),
        ),
      );
      expect(find.textContaining('有人回复了你'), findsOneWidget);
      expect(find.text('内容预览'), findsOneWidget);
      expect(find.textContaining('3 分钟前'), findsOneWidget);
    });

    testWidgets('renders read row without dot', (tester) async {
      await tester.pumpWidget(
        gfApp(
          GfNotificationRow(
            symbol: 'message-circle',
            tone: GfNotificationTone.success,
            title: '已读通知',
            subtitle: '',
            time: '昨天',
            unread: false,
          ),
        ),
      );
      expect(find.textContaining('已读通知'), findsOneWidget);
    });
  });

  group('GfConversationRow / GfMessageBubble', () {
    testWidgets('long conversation dates leave room for the name at 2x text', (
      tester,
    ) async {
      await tester.pumpWidget(
        gfApp(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: const SizedBox(
              width: 320,
              child: GfConversationRow(
                avatarUrl: '',
                name: 'Campus friend',
                lastMessage: 'See you on campus',
                time: '15. September 2026, 10:30',
                unreadCount: 1,
                unreadLabel: 'Unread',
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.text('Campus friend')).width, greaterThan(80));
      expect(
        tester.getRect(find.text('15. September 2026, 10:30')).top,
        greaterThan(tester.getRect(find.text('Campus friend')).bottom),
      );
    });

    testWidgets('renders conversation row with unread count', (tester) async {
      await tester.pumpWidget(
        gfApp(
          GfConversationRow(
            avatarUrl: '',
            name: 'Alice',
            lastMessage: '你好',
            time: '10:30',
            unreadCount: 3,
            unreadLabel: 'Unread',
          ),
        ),
      );
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('你好'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is Semantics && widget.properties.label == 'Unread: 3',
        ),
        findsOneWidget,
      );
    });

    testWidgets('keeps long identity and preview readable at 2x text', (
      tester,
    ) async {
      await tester.pumpWidget(
        gfApp(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: const SizedBox(
              width: 320,
              child: GfConversationRow(
                avatarUrl: '',
                name: '校园事务与课程讨论小组管理员',
                lastMessage: '请查看本周课程调整与校园通知的完整说明',
                time: '今天 10:30',
                unreadCount: 2,
                unreadLabel: '未读',
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final name = find.text('校园事务与课程讨论小组管理员');
      final preview = find.text('请查看本周课程调整与校园通知的完整说明');
      final nameParagraph = tester.renderObject<RenderParagraph>(name);
      expect(tester.getRect(name).width, lessThanOrEqualTo(320));
      expect(tester.getRect(preview).width, lessThanOrEqualTo(320));
      expect(nameParagraph.didExceedMaxLines, isFalse);
      expect(tester.getRect(name).height, greaterThan(32));
      expect(tester.getRect(preview).height, greaterThan(30));
      expect(
        find.byWidgetPredicate(
          (Widget widget) =>
              widget is Semantics && widget.properties.label == '未读: 2',
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders own and other message bubbles', (tester) async {
      await tester.pumpWidget(
        gfApp(
          Column(
            children: const <Widget>[
              GfMessageBubble(text: '我的消息', mine: true),
              GfMessageBubble(text: '对方消息', mine: false),
            ],
          ),
        ),
      );
      expect(find.text('我的消息'), findsOneWidget);
      expect(find.text('对方消息'), findsOneWidget);
    });

    testWidgets('contentSpan replaces plain text body, text path unchanged', (
      tester,
    ) async {
      await tester.pumpWidget(
        gfApp(
          Column(
            children: <Widget>[
              GfMessageBubble(
                text: '[:sticker:smile:]',
                mine: false,
                contentSpan: TextSpan(
                  children: <InlineSpan>[
                    const TextSpan(text: '前 '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: SizedBox(
                        width: 56,
                        height: 56,
                        child: ColoredBox(color: Colors.amber),
                      ),
                    ),
                  ],
                ),
              ),
              GfMessageBubble(text: '纯文本', mine: true),
            ],
          ),
        ),
      );
      // 富内容路径:token 原文不出现,内联占位渲染。
      expect(find.text('[:sticker:smile:]'), findsNothing);
      expect(find.textContaining('前'), findsOneWidget);
      expect(find.byType(ColoredBox), findsOneWidget);
      // 纯文本路径不受影响。
      expect(find.text('纯文本'), findsOneWidget);
    });
  });

  group('GfDraftRow / GfUserCard / GfSettingRow', () {
    testWidgets('renders draft row', (tester) async {
      await tester.pumpWidget(
        gfApp(
          GfDraftRow(
            title: '草稿标题',
            description: '草稿描述',
            categories: const <GfTopicCategory>[],
            blocked: false,
            meta: '2026-08-01 · 3 浏览',
            updatedTime: '昨天',
          ),
        ),
      );
      expect(find.text('草稿标题'), findsOneWidget);
      expect(find.text('草稿描述'), findsOneWidget);
    });

    testWidgets('renders five-column user stats at mobile width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        gfApp(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: GfUserCard(
              avatarUrl: '',
              name: 'Tongji',
              username: 'tongji',
              bio: '你好',
              stats: const <(String, String)>[
                ('话题', '12'),
                ('回复', '34'),
                ('获赞', '56'),
                ('粉丝', '78'),
                ('关注', '90'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Tongji'), findsOneWidget);
      expect(find.text('@tongji'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('90'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'profile statistic actions have keyboard activation and combined semantics',
      (tester) async {
        final semantics = tester.ensureSemantics();
        var calls = 0;
        await tester.pumpWidget(
          gfApp(
            GfUserCard(
              avatarUrl: '',
              name: 'Alice',
              username: 'alice',
              stats: const [('话题', '5'), ('粉丝', '20')],
              statActions: {1: () => calls++},
            ),
          ),
        );
        final action = find
            .ancestor(of: find.text('粉丝'), matching: find.byType(InkWell))
            .first;
        expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(action).width, greaterThanOrEqualTo(48));
        final node = tester.getSemantics(find.bySemanticsLabel('20\n粉丝'));
        expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        Focus.of(tester.element(find.text('粉丝'))).requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(calls, 1);
        await tester.tap(find.text('粉丝'));
        expect(calls, 2);
        await tester.tap(find.text('话题'));
        expect(calls, 2);
        semantics.dispose();
      },
    );

    testWidgets('profile trims bio and signature boundary whitespace', (
      tester,
    ) async {
      await tester.pumpWidget(
        gfApp(
          const GfUserCard(
            avatarUrl: '',
            name: 'Alice',
            username: 'alice',
            bio: '  Hello\n\n',
            signature: '  Stay curious\n',
          ),
        ),
      );
      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('Stay curious'), findsOneWidget);
    });

    testWidgets('renders setting rows', (tester) async {
      await tester.pumpWidget(
        gfApp(
          Column(
            children: <Widget>[
              const GfSettingRow(
                title: '昵称',
                description: '修改昵称',
                symbol: 'award',
              ),
              GfSwitchRow(title: '开启通知', value: true, onChanged: (_) {}),
            ],
          ),
        ),
      );
      expect(find.text('昵称'), findsOneWidget);
      expect(find.text('开启通知'), findsOneWidget);
    });
  });

  group('GfPostComposer', () {
    testWidgets(
      'short expanded edit keeps status and text scrollable above save',
      (tester) async {
        final draft = TextEditingController(text: '继续编辑');
        addTearDown(draft.dispose);
        Future<void> layout(double height) => tester.pumpWidget(
          gfApp(
            SizedBox(
              height: height,
              width: 560,
              child: GfPostComposer(
                controller: draft,
                expandEditor: true,
                preview: const SizedBox(height: 72, child: Text('图片预览')),
                toolbar: const SizedBox(height: 56, child: Text('未能保存')),
                publishLabel: '保存',
                onPublish: () {},
                hintText: '内容',
              ),
            ),
          ),
        );
        await layout(360);
        final field = find.byType(EditableText);
        await tester.tap(field);
        await tester.pumpAndSettle();
        final editor = tester.state<EditableTextState>(field);
        await layout(122);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(field.hitTestable(), findsOneWidget);
        expect(
          tester.getSize(find.byType(TextField)).height,
          greaterThanOrEqualTo(44),
        );
        expect(find.text('保存').hitTestable(), findsOneWidget);
        await tester.ensureVisible(find.text('图片预览'));
        await tester.pumpAndSettle();
        expect(find.text('图片预览').hitTestable(), findsOneWidget);
        expect(find.text('保存').hitTestable(), findsOneWidget);
        await layout(360);
        await tester.pumpAndSettle();
        expect(tester.state(field), same(editor));
        expect(editor.widget.focusNode.hasFocus, isTrue);
        expect(draft.text, '继续编辑');
      },
    );

    testWidgets('short wide reply keeps target, text and actions reachable', (
      tester,
    ) async {
      final draft = TextEditingController(text: '@bob\n> 独立回复\n\n文字');
      addTearDown(draft.dispose);
      var cleared = false;
      Future<void> layout(double height) async {
        await tester.pumpWidget(
          gfApp(
            SizedBox(
              width: 560,
              height: height,
              child: GfPostComposer(
                controller: draft,
                targetName: 'bob',
                targetLabel: '回复 bob',
                onCloseTarget: () => cleared = true,
                onPickImage: () {},
                imageTooltip: '图片',
                onPickSticker: () {},
                stickerTooltip: '表情',
                hideKeyboardLabel: '收起键盘',
                status: const Text('已保存到本机'),
                onPublish: () {},
                publishLabel: '发送',
                hintText: '写下回复',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await layout(350);
      final input = find.byType(EditableText);
      await tester.tap(input);
      await tester.pumpAndSettle();
      final state = tester.state<EditableTextState>(input);
      final target = find.text('回复 bob');
      await layout(136);
      expect(target.hitTestable(), findsOneWidget);
      expect(
        tester.getRect(input).top,
        greaterThanOrEqualTo(tester.getRect(find.byType(GfPostComposer)).top),
      );
      expect(find.text('已保存到本机').hitTestable(), findsOneWidget);
      expect(find.text('发送').hitTestable(), findsOneWidget);
      expect(tester.state(input), same(state));
      expect(state.widget.focusNode.hasFocus, isTrue);
      final strings = MaterialLocalizations.of(tester.element(input));
      await tester.tap(find.byTooltip(strings.closeButtonTooltip));
      expect(cleared, isTrue);
      await layout(350);
      expect(
        tester.getRect(target).bottom,
        lessThanOrEqualTo(tester.getRect(input).top),
      );
      expect(tester.state(input), same(state));
      expect(draft.text, endsWith('文字'));
    });

    testWidgets(
      'compact composer fits enlarged text and preserves collapse action',
      (tester) async {
        final controller = TextEditingController(text: 'A reply draft');
        addTearDown(controller.dispose);
        var collapsed = false;
        await tester.pumpWidget(
          gfApp(
            MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(
                width: 320,
                child: GfPostComposer(
                  controller: controller,
                  publishLabel: 'Senden',
                  hintText: 'Reply',
                  targetName: 'A long author name',
                  onCloseTarget: () {},
                  onPublish: () {},
                  onPickImage: () {},
                  imageTooltip: 'Image',
                  onPickSticker: () {},
                  stickerTooltip: 'Stickers',
                  onCollapse: () => collapsed = true,
                  collapseLabel: 'Collapse',
                  toolbar: const Text('Verification required'),
                  status: const Text(
                    'Saved on this device',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Verification required'), findsOneWidget);
        await tester.tap(find.byTooltip('Collapse'));
        expect(collapsed, isTrue);
        expect(controller.text, 'A reply draft');
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets('keyboard dismissal retains reply text', (tester) async {
      final controller = TextEditingController(text: 'Unsent reply');
      final focus = FocusNode();
      await tester.pumpWidget(
        gfApp(
          GfPostComposer(
            controller: controller,
            focusNode: focus,
            onPublish: () {},
            publishLabel: 'Send',
            hintText: 'Reply',
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(focus.hasFocus, isTrue);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is GfSymbol && widget.name == 'keyboard-hide',
        ),
        findsOneWidget,
      );
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is GfSymbol && widget.name == 'keyboard-hide',
        ),
      );
      await tester.pump();
      expect(focus.hasFocus, isFalse);
      expect(controller.text, 'Unsent reply');
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      focus.dispose();
    });

    testWidgets('the leading control glides with a growing input centre', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      Widget composer({bool reduceMotion = false}) => gfApp(
        Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduceMotion),
            // Bottom-anchored like the page, so growth moves the centre.
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: 360,
                child: GfPostComposer(
                  controller: controller,
                  publishLabel: 'Send',
                  hintText: 'Reply',
                  onPublish: () {},
                  leading: const SizedBox.square(
                    key: Key('leading'),
                    dimension: 44,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final leading = find.byKey(const Key('leading'));
      final surface = find.byKey(const Key('reply-input-surface'));
      double lead() => tester.getCenter(leading).dy;
      double input() => tester.getCenter(surface).dy;

      await tester.pumpWidget(composer());
      expect(lead(), closeTo(input(), .5));

      // A new line moves the centre; the control follows it in one easing
      // glide instead of jumping with the line.
      final before = lead();
      controller.text = 'one\ntwo';
      await tester.pump();
      final after = input();
      final direction = (after - before).sign;
      expect((after - before).abs(), greaterThan(5));
      expect(lead(), closeTo(before, .5));
      final trace = <double>[lead()];
      for (var frame = 0; frame < 16; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        trace.add(lead());
      }
      await tester.pumpAndSettle();
      trace.add(lead());
      for (var i = 1; i < trace.length; i++) {
        expect((trace[i] - trace[i - 1]) * direction, greaterThan(-.01));
      }
      // Two frames in, the control is visibly between the two centres.
      expect((trace[2] - before).abs(), greaterThan(1));
      expect((trace[2] - after).abs(), greaterThan(1));
      expect(trace.last, closeTo(after, .5));

      // Past the editor's height limit the input scrolls and nothing moves.
      controller.text = List.filled(4, 'line').join('\n');
      await tester.pumpAndSettle();
      final capped = lead();
      expect(capped, closeTo(input(), .5));
      controller.text = List.filled(7, 'line').join('\n');
      await tester.pump();
      expect(lead(), capped);
      await tester.pumpAndSettle();
      expect(lead(), capped);

      // Reduced motion lands on the new centre at once.
      await tester.pumpWidget(composer(reduceMotion: true));
      controller.text = 'one';
      await tester.pump();
      await tester.pump();
      expect(lead(), closeTo(input(), .5));
    });

    testWidgets('sticker switches keep the action row and multiline input', (
      tester,
    ) async {
      final controller = TextEditingController(text: 'one\ntwo\nthree');
      addTearDown(controller.dispose);
      var hidden = 0;
      Widget composer({bool stickerOpen = false, bool compact = false}) =>
          gfApp(
            SizedBox(
              width: 360,
              child: GfPostComposer(
                controller: controller,
                publishLabel: 'Send',
                hintText: 'Reply',
                onPublish: () {},
                onPickImage: () {},
                imageTooltip: 'Image',
                onPickSticker: () {},
                stickerTooltip: 'Stickers',
                stickerOpen: stickerOpen,
                compactEditor: compact,
                hideKeyboardLabel: 'Hide',
                hidePanelLabel: 'Hide stickers',
                onHideAccessory: () => hidden++,
              ),
            ),
          );
      IconButton hide() => tester.widget<IconButton>(
        find.ancestor(
          of: find.byWidgetPredicate(
            (widget) => widget is GfSymbol && widget.name == 'keyboard-hide',
          ),
          matching: find.byType(IconButton),
        ),
      );

      await tester.pumpWidget(composer());
      final idle = tester.getRect(find.byTooltip('Hide'));
      final idleHeight = tester.getSize(find.byType(GfPostComposer)).height;
      expect(hide().onPressed, isNull);

      await tester.pumpWidget(composer(stickerOpen: true));
      await tester.pumpAndSettle();
      // Switch-to-keyboard and hide read differently, by glyph and by name.
      final shown = tester
          .widgetList<GfSymbol>(find.byType(GfSymbol))
          .map((symbol) => symbol.name)
          .toList();
      expect(shown, containsAll(<String>['keyboard', 'keyboard-hide']));
      expect(
        File('assets/icons/keyboard-hide.svg').readAsStringSync(),
        isNot(File('assets/icons/keyboard.svg').readAsStringSync()),
      );
      expect(find.byTooltip('Hide'), findsNothing);
      expect(tester.getRect(find.byTooltip('Hide stickers')), idle);
      expect(tester.getSize(find.byType(GfPostComposer)).height, idleHeight);
      expect(tester.widget<TextField>(find.byType(TextField)).maxLines, 4);
      await tester.tap(find.byTooltip('Hide stickers'));
      expect(hidden, 1);

      await tester.pumpWidget(composer(stickerOpen: true, compact: true));
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.maxLines, 4);
      expect(field.textInputAction, TextInputAction.newline);
      expect(tester.getSize(find.byType(TextField)).height, lessThan(48));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
      'keeps 44 pixel image and keyboard actions below the filled reply input',
      (tester) async {
        int imageTaps = 0;
        final TextEditingController controller = TextEditingController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          gfApp(
            SizedBox(
              width: 360,
              child: GfPostComposer(
                controller: controller,
                publishLabel: '发送',
                hintText: '参与讨论',
                onPublish: () {},
                onPickImage: () => imageTaps++,
                imageTooltip: '添加图片',
                uploading: true,
              ),
            ),
          ),
        );

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        final Finder imageButton = find.byTooltip('添加图片');
        expect(imageButton, findsOneWidget);
        await tester.tap(imageButton);
        expect(imageTaps, 0);
        final Offset imageTopLeft = tester.getTopLeft(imageButton);
        final Offset inputTopLeft = tester.getTopLeft(find.byType(TextField));
        expect(imageTopLeft.dy, greaterThan(inputTopLeft.dy));
        expect(
          tester.getCenter(imageButton).dy,
          tester
              .getCenter(
                find.byWidgetPredicate(
                  (widget) =>
                      widget is GfSymbol && widget.name == 'keyboard-hide',
                ),
              )
              .dy,
        );
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.decoration!.focusedBorder, InputBorder.none);
        expect(field.decoration!.filled, isFalse);
        expect(field.minLines, 1);
        expect(field.maxLines, 4);
        final surface = tester.widget<AnimatedContainer>(
          find.byKey(const Key('reply-input-surface')),
        );
        expect(
          (surface.decoration! as BoxDecoration).borderRadius,
          BorderRadius.circular(GfRadius.xl),
        );
        expect(
          tester
              .widget<Material>(find.byKey(const Key('reply-composer-surface')))
              .elevation,
          0,
        );
        expect(tester.getSize(imageButton), const Size(44, 44));
        expect(
          tester.getSize(find.byType(GfPostComposer)).height,
          lessThan(190),
        );
      },
    );
  });
}

/// Asserts the dock renders [label] (the floor number) at its natural width,
/// i.e. not sliced into "1 …" by a narrower constraint.
void expectFloorNumberRenderedInFull(WidgetTester tester, String label) {
  final RenderParagraph floor = tester.renderObject<RenderParagraph>(
    find.text(label),
  );
  final TextPainter natural = TextPainter(
    text: floor.text,
    textDirection: floor.textDirection,
    textScaler: floor.textScaler,
  )..layout();
  expect(
    floor.size.width,
    moreOrLessEquals(natural.width, epsilon: .5),
    reason: 'the floor number must render in full, not as "1 …"',
  );
  natural.dispose();
}
