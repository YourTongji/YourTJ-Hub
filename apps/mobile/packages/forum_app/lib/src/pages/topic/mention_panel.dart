/// @mention 候选面板（issue #565）。
///
/// 位于回复 composer 上方或短横屏时旁边（宿主 Positioned + SafeArea + Scaffold
/// resize 区域内），遵循 maxWidth: 560；列表约 4.5 行封顶可滚动；毛玻璃表面
/// 与滚动隔离（候选滚动不带动底层话题列表）；Semantics 提供 listbox/option
/// 语义与身份标签；active 行不只依赖颜色（加粗 + 高亮底色）。选中经
/// [onSelect] 由宿主写入编辑器，面板不自持业务状态。
library;

import '../../widgets/user_decoration.dart';

import '../../private_notes.dart';

import 'package:flutter/material.dart';

import 'package:ui_kit/ui_kit.dart';

import 'mention_session.dart';

/// 默认行高。窄栏和大字号使用实际行高作为键盘选取的步进。
const double kMentionRowHeight = 52;

/// 面板文案（宿主从 AppLocalizations 注入，组件保持 l10n 无关）。
@immutable
class MentionPanelMessages {
  const MentionPanelMessages({
    required this.listboxLabel,
    required this.loading,
    required this.noResults,
    required this.searchFailed,
    required this.keepTyping,
    required this.tagReplyTarget,
    required this.tagTopicAuthor,
    required this.tagParticipant,
    required this.agentLabel,
  });

  final String listboxLabel;
  final String loading;
  final String noResults;
  final String searchFailed;
  final String keepTyping;
  final String tagReplyTarget;
  final String tagTopicAuthor;
  final String tagParticipant;
  final String agentLabel;

  String tagFor(MentionTag? tag) => switch (tag) {
    MentionTag.replyTarget => tagReplyTarget,
    MentionTag.topicAuthor => tagTopicAuthor,
    MentionTag.participant => tagParticipant,
    null => '',
  };
}

/// The accessory slot has already accounted for the keyboard. Keep the
/// editor in the same element slot as the picker opens or changes axis.
class MentionComposerLayout extends StatelessWidget {
  const MentionComposerLayout({
    super.key,
    required this.panel,
    required this.child,
    this.enabled = true,
    this.hasTarget = false,
  });

  final MentionCandidatesPanel panel;
  final Widget child;
  final bool enabled;
  final bool hasTarget;

  @override
  Widget build(BuildContext context) {
    const limit = BoxConstraints(maxWidth: 560);
    return LayoutBuilder(
      builder: (context, box) {
        // A side picker leaves at least 400 points for the editor. When
        // stacked, protect the input, tools and optional 44pt recipient.
        final beside = box.maxWidth >= 560 && box.maxHeight < 220;
        final editorHeight = hasTarget ? 154.0 : 110.0;
        final listHeight = (box.maxHeight - editorHeight).clamp(
          kMentionRowHeight + 8,
          236.0,
        );
        return ListenableBuilder(
          listenable: panel.session,
          child: ConstrainedBox(constraints: limit, child: child),
          builder: (context, editor) => Flex(
            direction: beside ? Axis.horizontal : Axis.vertical,
            mainAxisSize: MainAxisSize.min,
            verticalDirection: beside
                ? VerticalDirection.down
                : VerticalDirection.up,
            crossAxisAlignment: beside
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.center,
            children: [
              Flexible(flex: 5, child: editor!),
              if (enabled && panel.session.open)
                Flexible(
                  flex: beside ? 2 : 0,
                  child: ConstrainedBox(
                    constraints: beside
                        ? limit
                        : limit.copyWith(maxHeight: listHeight),
                    child: panel,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 候选面板：跟随会话开合，选中候选交还宿主写入。
class MentionCandidatesPanel extends StatelessWidget {
  const MentionCandidatesPanel({
    super.key,
    required this.session,
    required this.messages,
    required this.onSelect,
  });

  final MentionSessionController session;
  final MentionPanelMessages messages;
  final void Function(MentionToken token, MentionUser user) onSelect;

  /// 候选为空时的提示：仅输入 @ 无本地上下文 → 继续输入（Web 同语义）；
  /// 有 query → 失败提示 / 搜索中 / 无匹配。
  String _hintMessage(bool queryEmpty) {
    if (queryEmpty) return messages.keepTyping;
    if (session.failed) return messages.searchFailed;
    if (session.loading) return messages.loading;
    return messages.noResults;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        if (!session.open) return const SizedBox.shrink();
        final token = session.token;
        if (token == null) return const SizedBox.shrink();
        final radii = GfTheme.radiiOf(context);
        final candidates = session.candidates;
        final queryEmpty = token.query.trim().isEmpty;

        return TextFieldTapRegion(
          child: GfGlassSurface.regular(
            key: const ValueKey<String>('mention-candidates-glass'),
            shape: GfGlassShape.superellipse,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(radii.field),
            ),
            elevation: true,
            padding: EdgeInsets.zero,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 236),
              // ≈4.5 行封顶（52 * 4.5 + 上下留白），超出滚动。
              child: Material(
                type: MaterialType.transparency,
                child: Semantics(
                  label: messages.listboxLabel,
                  child: candidates.isEmpty
                      ? _MentionHintRow(message: _hintMessage(queryEmpty))
                      : LayoutBuilder(
                          builder: (context, box) {
                            final narrow = box.maxWidth < 260;
                            final scale = MediaQuery.textScalerOf(context);
                            final height = scale.scale(narrow ? 44 : 24) + 8;
                            return _MentionCandidateList(
                              session: session,
                              messages: messages,
                              onSelect: onSelect,
                              narrow: narrow,
                              rowHeight: height < kMentionRowHeight
                                  ? kMentionRowHeight
                                  : height,
                            );
                          },
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MentionCandidateList extends StatefulWidget {
  const _MentionCandidateList({
    required this.session,
    required this.narrow,
    required this.rowHeight,
    required this.messages,
    required this.onSelect,
  });

  final MentionSessionController session;
  final bool narrow;
  final double rowHeight;
  final MentionPanelMessages messages;
  final void Function(MentionToken token, MentionUser user) onSelect;

  @override
  State<_MentionCandidateList> createState() => _MentionCandidateListState();
}

class _MentionCandidateListState extends State<_MentionCandidateList> {
  final ScrollController _scroll = ScrollController();

  @override
  void didUpdateWidget(covariant _MentionCandidateList oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 键盘移动 active 行时保证可见（固定行高步进）。
    if (!_scroll.hasClients) return;
    final double target = widget.session.activeIndex * widget.rowHeight + 4;
    final double offset = _scroll.offset;
    final double viewport = _scroll.position.viewportDimension;
    if (target < offset) {
      _scroll.jumpTo(target);
    } else if (target + widget.rowHeight > offset + viewport) {
      _scroll.jumpTo(target + widget.rowHeight - viewport);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return ListView.builder(
      controller: _scroll,
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: 4),
      // Keep offline matches reachable even in a one-row viewport.
      itemCount: session.candidates.length + (session.failed ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == session.candidates.length) {
          return _MentionHintRow(message: widget.messages.searchFailed);
        }
        final user = session.candidates[index];
        return SizedBox(
          height: widget.rowHeight,
          child: _MentionCandidateRow(
            user: user,
            narrow: widget.narrow,
            active: index == session.activeIndex,
            tagLabel: widget.messages.tagFor(user.tag),
            agentLabel: user.actorType == 'bot'
                ? widget.messages.agentLabel
                : '',
            onTap: () {
              final token = session.token;
              if (token != null) widget.onSelect(token, user);
            },
          ),
        );
      },
    );
  }
}

class _MentionCandidateRow extends StatelessWidget {
  const _MentionCandidateRow({
    required this.user,
    required this.narrow,
    required this.active,
    required this.tagLabel,
    required this.agentLabel,
    required this.onTap,
  });

  final MentionUser user;
  final bool narrow;
  final bool active;
  final String tagLabel;
  final String agentLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    // Semantics 至少包含昵称、@username 与上下文身份。
    final roleLabel = user.actorType == 'bot' ? agentLabel : tagLabel;
    final semanticsLabel = roleLabel.isEmpty
        ? '${privateDisplayName(context, user.id, user.username, user.nickname)}，@${user.username}'
        : '${privateDisplayName(context, user.id, user.username, user.nickname)}，@${user.username}，$roleLabel';
    final name = GfDecoratedName(
      privateDisplayName(context, user.id, user.username, user.nickname),
      colors: decorationColors(context, user.decoration?.nicknameStyle),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GfTheme.typographyOf(
        context,
      ).body.copyWith(fontWeight: active ? FontWeight.w600 : FontWeight.w400),
    );
    final account = GfText(
      '@${user.username}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: narrow ? TextAlign.start : TextAlign.end,
      style: GfTheme.typographyOf(
        context,
      ).caption.copyWith(color: colors.iconMuted),
    );
    final role = <Widget>[
      if (roleLabel.isNotEmpty) ...[
        SizedBox(width: narrow ? 4 : 8),
        Flexible(
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: narrow ? 4 : 8,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: colors.base200.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(GfRadius.full),
            ),
            child: GfText(
              roleLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GfTheme.typographyOf(
                context,
              ).caption.copyWith(color: colors.iconMuted),
            ),
          ),
        ),
      ],
    ];
    return Semantics(
      selected: active,
      label: semanticsLabel,
      // 读屏激活：ExcludeSemantics 会剥掉 InkWell 的 tap 语义，动作挂在外层节点。
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 14),
            color: active
                ? colors.primary.withValues(alpha: 0.10)
                : Colors.transparent,
            child: Row(
              children: [
                GfAvatar(
                  frameColors: decorationColors(
                    context,
                    user.decoration?.avatarFrame,
                  ),
                  frameAssetUrl: decorationFrameAssetUrl(
                    user.decoration?.avatarFrame,
                  ),
                  frameScale: user.decoration?.avatarFrame?.assetScale ?? 1.25,
                  src: user.avatarUrl,
                  size: 30,
                ),
                SizedBox(width: narrow ? 8 : 10),
                if (narrow)
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: name),
                            ...role,
                          ],
                        ),
                        account,
                      ],
                    ),
                  )
                else ...[
                  Expanded(child: name),
                  Flexible(child: account),
                  ...role,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MentionHintRow extends StatelessWidget {
  const _MentionHintRow({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    return Semantics(
      label: message,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: GfText(
          message,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GfTheme.typographyOf(
            context,
          ).caption.copyWith(color: colors.iconMuted),
        ),
      ),
    );
  }
}
