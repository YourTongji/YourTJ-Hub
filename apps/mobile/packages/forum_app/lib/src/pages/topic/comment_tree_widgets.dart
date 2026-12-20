import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../../l10n/app_localizations.dart';
import '../../asset_url.dart';
import '../../format.dart';
import '../../private_notes.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/user_badge.dart';
import '../../widgets/user_decoration.dart';
import '../../widgets/user_profile_preview.dart';
import 'comment_tree.dart';
import 'post_actions.dart';
import 'post_solution_check.dart';

/// Content-column indent of a root comment (`16` outer padding + `34` avatar +
/// `10` gap). Child avatars, expand toggles, and inter-thread dividers align
/// to this exact column.
const double kCommentTreeContentInset = 60;

/// Returns whether [post] was authored by the topic's OP, handling both
/// anonymous persona identities and ordinary user accounts.
bool isTopicAuthorPost(PostPayload post, TopicDetailPayload topic) {
  if (topic.author.publicUid != null) {
    return post.author.publicUid == topic.author.publicUid;
  }
  return topic.author.id > 0 &&
      !post.isAnonymous &&
      post.author.id == topic.author.id;
}

/// Level-1 (root) comment in Xiaohongshu Tree View.
class TreeRootCommentTile extends StatelessWidget {
  const TreeRootCommentTile({
    super.key,
    required this.thread,
    required this.topicTitle,
    required this.topicAvailable,
    required this.isOp,
    required this.hasChildren,
    this.readOnly = false,
    required this.onReply,
    required this.onReport,
    required this.onPostPatched,
    required this.onChanged,
    this.onSolutionChanged,
    this.onLongPress,
  });

  final CommentThread thread;
  final String topicTitle;
  final bool topicAvailable;
  final bool isOp;
  final bool hasChildren;
  final bool readOnly;
  final VoidCallback? onReply;
  final VoidCallback onReport;
  final ValueChanged<PostPayload> onPostPatched;
  final Future<void> Function() onChanged;
  final PostSolutionChanged? onSolutionChanged;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final PostPayload post = thread.root;
    final Widget timeMeta = _TreeTimestamp(
      text: timeAgo(post.createdAt, l10n: l10n),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: onLongPress,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 14, 16, hasChildren ? 4 : 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _TreeAuthorAvatar(post: post, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _TreeAuthorHeader(post: post, isOp: isOp, nameFontSize: 15),
                  if (thread.orphanReplyTarget != null) ...[
                    const SizedBox(height: 6),
                    _OrphanReplyHint(target: thread.orphanReplyTarget!),
                  ],
                  const SizedBox(height: 4),
                  if (post.isAuthorDeleted || post.isModeratorRemoved)
                    GfText(
                      l10n.topicRemoved,
                      style: GfTheme.typographyOf(
                        context,
                      ).body.copyWith(color: colors.textSecondary),
                    )
                  else
                    GfMarkdownView(
                      key: ValueKey<String>('post-reply-tap-${post.id}'),
                      data: post.content,
                      mentions: post.mentions,
                      selectable: true,
                      onTap: onReply,
                    ),
                  if (post.processStatus == 2) ...<Widget>[
                    const SizedBox(height: 6),
                    _TreePendingReviewBadge(
                      key: Key('post-pending-review-${post.id}'),
                      text: l10n.topicPendingReviewReply,
                    ),
                  ],
                  const SizedBox(height: 2),
                  if (!readOnly)
                    PostActions(
                      compact: true,
                      leadingMeta: (!readOnly && post.canMarkSolution)
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Flexible(child: timeMeta),
                                const SizedBox(width: 8),
                                PostSolutionCheck(
                                  topicId: post.topicId,
                                  postId: post.id,
                                  isSolution: post.isSolution,
                                  onChanged:
                                      onSolutionChanged ?? (_, _, _) {},
                                ),
                              ],
                            )
                          : timeMeta,
                      post: post,
                      topicTitle: topicTitle,
                      topicAvailable: topicAvailable,
                      onChanged: onChanged,
                      onPostPatched: onPostPatched,
                      onReply: onReply,
                      onReport: onReport,
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: timeMeta,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Level-2 (nested) comment in Xiaohongshu Tree View.
///
/// Indented to [kCommentTreeContentInset] (`60dp`) so the `22px` child avatar
/// aligns pixel-exact with the root comment's content column.
class TreeChildCommentTile extends StatelessWidget {
  const TreeChildCommentTile({
    super.key,
    required this.child,
    required this.topicTitle,
    required this.topicAvailable,
    required this.isOp,
    this.readOnly = false,
    required this.onReply,
    required this.onReport,
    required this.onPostPatched,
    required this.onChanged,
    this.onSolutionChanged,
    this.onLongPress,
  });

  final CommentTreeChild child;
  final String topicTitle;
  final bool topicAvailable;
  final bool isOp;
  final bool readOnly;
  final VoidCallback? onReply;
  final VoidCallback onReport;
  final ValueChanged<PostPayload> onPostPatched;
  final Future<void> Function() onChanged;
  final PostSolutionChanged? onSolutionChanged;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final PostPayload post = child.post;
    final InlineSpan? leadingSpan = _buildInlineReplySpan(
      context,
      child.replyToTarget,
    );
    final Widget timeMeta = _TreeTimestamp(
      text: timeAgo(post.createdAt, l10n: l10n),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(kCommentTreeContentInset, 8, 16, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: _TreeAuthorAvatar(post: post, size: 22),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _TreeAuthorHeader(
                    post: post,
                    isOp: isOp,
                    nameFontSize: 14,
                  ),
                  const SizedBox(height: 3),
                  if (post.isAuthorDeleted || post.isModeratorRemoved)
                    GfText(
                      l10n.topicRemoved,
                      style: GfTheme.typographyOf(
                        context,
                      ).body.copyWith(color: colors.textSecondary),
                    )
                  else
                    GfMarkdownView(
                      key: ValueKey<String>('post-reply-tap-${post.id}'),
                      data: post.content,
                      mentions: post.mentions,
                      selectable: true,
                      onTap: onReply,
                      leadingSpan: leadingSpan,
                    ),
                  if (post.processStatus == 2) ...<Widget>[
                    const SizedBox(height: 6),
                    _TreePendingReviewBadge(
                      key: Key('post-pending-review-${post.id}'),
                      text: l10n.topicPendingReviewReply,
                    ),
                  ],
                  const SizedBox(height: 2),
                  if (!readOnly)
                    PostActions(
                      compact: true,
                      leadingMeta: (!readOnly && post.canMarkSolution)
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Flexible(child: timeMeta),
                                const SizedBox(width: 8),
                                PostSolutionCheck(
                                  topicId: post.topicId,
                                  postId: post.id,
                                  isSolution: post.isSolution,
                                  onChanged:
                                      onSolutionChanged ?? (_, _, _) {},
                                ),
                              ],
                            )
                          : timeMeta,
                      post: post,
                      topicTitle: topicTitle,
                      topicAvailable: topicAvailable,
                      onChanged: onChanged,
                      onPostPatched: onPostPatched,
                      onReply: onReply,
                      onReport: onReport,
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: timeMeta,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Xiaohongshu-style `—— 展开 N 条回复` / `—— 收起` toggle row aligned to
/// [kCommentTreeContentInset] (`60dp`).
class ThreadExpandToggle extends StatelessWidget {
  const ThreadExpandToggle({
    super.key,
    required this.rootPostId,
    required this.expanded,
    required this.hiddenCount,
    required this.onToggle,
  });

  final int rootPostId;
  final bool expanded;
  final int hiddenCount;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final String label = expanded
        ? l10n.commentTreeCollapseReplies
        : l10n.commentTreeExpandReplies(hiddenCount);

    return Padding(
      padding: const EdgeInsets.fromLTRB(kCommentTreeContentInset, 0, 16, 2),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: Key(
              expanded
                  ? 'thread-collapse-$rootPostId'
                  : 'thread-expand-$rootPostId',
            ),
            onTap: onToggle,
            borderRadius: BorderRadius.circular(GfRadius.xs),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: GfControl.touch,
                minHeight: GfControl.touch,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 20,
                      height: 1,
                      color: colors.textPlaceholder.withValues(alpha: 0.45),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: GfText(
                        label,
                        style: GfTheme.typographyOf(context).caption.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          height: 1.3,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    GfSymbol(
                      expanded ? 'chevron-up' : 'chevron-down',
                      size: 14,
                      color: colors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TreeAuthorAvatar extends StatelessWidget {
  const _TreeAuthorAvatar({required this.post, required this.size});

  final PostPayload post;
  final double size;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: post.author.publicUid != null
          ? () => context.push('/a/${post.author.publicUid}')
          : post.author.id > 0 && !post.isAnonymous
          ? () => showUserProfilePreview(
              context,
              userId: post.author.id,
              username: post.author.username,
              nickname: post.author.nickname,
              avatarUrl: post.author.avatarUrl,
              wornBadge: post.author.wornBadge,
            )
          : null,
      borderRadius: BorderRadius.circular(GfRadius.full),
      child: GfAvatar(
        frameColors: post.isAnonymous
            ? const <Color>[]
            : decorationColors(context, post.author.decoration?.avatarFrame),
        frameAssetUrl: post.isAnonymous
            ? ''
            : decorationFrameAssetUrl(post.author.decoration?.avatarFrame),
        frameScale: post.author.decoration?.avatarFrame?.assetScale ?? 1.25,
        src: resolveApiAssetUrl(post.author.avatarUrl),
        size: size,
        // Omit worn badge on tiny 22px child avatars so it doesn't obscure the face.
        badge: size <= 24 || post.isAnonymous || post.author.wornBadge == null
            ? null
            : UserWornBadge(post.author.wornBadge!, avatarSize: size),
      ),
    );
  }
}

class _TreeAuthorHeader extends StatelessWidget {
  const _TreeAuthorHeader({
    required this.post,
    required this.isOp,
    required this.nameFontSize,
  });

  final PostPayload post;
  final bool isOp;
  final double nameFontSize;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final String displayName = post.isAnonymous
        ? (post.author.nickname ?? post.author.username)
        : privateDisplayName(
            context,
            post.author.id,
            post.author.username,
            post.author.nickname,
          );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Row(
            children: <Widget>[
              Flexible(
                flex: 2,
                child: InkWell(
                  onTap: post.author.publicUid != null
                      ? () => context.push('/a/${post.author.publicUid}')
                      : post.author.id > 0 && !post.isAnonymous
                      ? () => context.push('/u/${post.author.id}')
                      : null,
                  child: GfDecoratedName(
                    displayName,
                    colors: post.isAnonymous
                        ? const <Color>[]
                        : decorationColors(
                            context,
                            post.author.decoration?.nicknameStyle,
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GfTheme.typographyOf(context).caption.copyWith(
                      fontSize: nameFontSize,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ),
              if (isOp)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primarySoft,
                        borderRadius: BorderRadius.circular(GfRadius.xs),
                      ),
                      child: GfText(
                        l10n.commentAuthorOp,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GfTheme.typographyOf(context).caption.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                          color: colors.toneOnSoft(GfTone.primary),
                        ),
                      ),
                    ),
                  ),
                ),
              if (post.author.publicUid != null)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceTonal,
                        borderRadius: BorderRadius.circular(GfRadius.xs),
                      ),
                      child: GfText(
                        post.isOwnPost
                            ? l10n.anonymousTagOwn
                            : l10n.anonymousTag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GfTheme.typographyOf(context).caption.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          height: 1.2,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (post.isSolution &&
            !post.isHidden &&
            !post.isAuthorDeleted &&
            !post.isModeratorRemoved) ...<Widget>[
          const SizedBox(width: 6),
          PostSolutionStamp(
            key: Key('post-solution-stamp-${post.id}'),
            label: l10n.questionSolutionStamp,
          ),
        ],
        if (post.postNo > 0) ...<Widget>[
          const SizedBox(width: 6),
          GfText(
            '#${post.postNo}',
            style: GfTheme.typographyOf(context).caption.copyWith(
              fontSize: 13,
              height: 1.2,
              color: colors.textPlaceholder,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}

class _OrphanReplyHint extends StatelessWidget {
  const _OrphanReplyHint({required this.target});

  final CommentReplyTarget target;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final String? name = _resolveTargetDisplayName(context, target);
    final String text;
    if (target.unavailable || name == null || name.isEmpty) {
      text = l10n.topicReplyTargetUnavailable;
    } else if (target.postNo != null && target.postNo! > 0) {
      text = '${l10n.commentTreeReplyTo(name)} #${target.postNo}';
    } else {
      text = l10n.commentTreeReplyTo(name);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.surfaceTonal,
        borderRadius: BorderRadius.circular(GfRadius.xs),
      ),
      child: GfText(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GfTheme.typographyOf(
          context,
        ).caption.copyWith(fontSize: 12, color: colors.textSecondary),
      ),
    );
  }
}

class _TreeTimestamp extends StatelessWidget {
  const _TreeTimestamp({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    return GfText(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GfTheme.typographyOf(
        context,
      ).caption.copyWith(color: colors.textPrimary.withValues(alpha: .68)),
    );
  }
}

class _TreePendingReviewBadge extends StatelessWidget {
  const _TreePendingReviewBadge({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final TextStyle style = GfTheme.typographyOf(context).caption;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: GfSymbol('clock', size: 12, color: colors.warning),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: GfText(text, style: style.copyWith(color: colors.warning)),
            ),
          ],
        ),
      ),
    );
  }
}

String? _resolveTargetDisplayName(
  BuildContext context,
  CommentReplyTarget target,
) {
  final UserBriefPayload? author = target.author;
  if (author != null) {
    if (target.isAnonymous) {
      return author.nickname ?? author.username;
    }
    return privateDisplayName(
      context,
      author.id,
      author.username,
      author.nickname,
    );
  }
  final String? fallback = target.fallbackUsername?.trim();
  if (fallback == null || fallback.isEmpty) return null;
  if (!target.isAnonymous && target.userId != null && target.userId! > 0) {
    return privateDisplayName(context, target.userId!, fallback);
  }
  return fallback;
}

InlineSpan? _buildInlineReplySpan(
  BuildContext context,
  CommentReplyTarget? target,
) {
  if (target == null) return null;
  final AppLocalizations l10n = AppLocalizations.of(context);
  final GfColors colors = GfTheme.colorsOf(context);
  final String targetName =
      _resolveTargetDisplayName(context, target) ??
      l10n.topicReplyTargetUnavailable;
  const String sentinel = '\u0000';
  final String template = l10n.commentTreeReplyTo(sentinel);
  final int index = template.indexOf(sentinel);
  if (index < 0) {
    return TextSpan(
      text: '$template: ',
      style: TextStyle(color: colors.textSecondary),
    );
  }
  final String before = template.substring(0, index);
  final String after = template.substring(index + 1);
  return TextSpan(
    children: <InlineSpan>[
      if (before.isNotEmpty)
        TextSpan(
          text: before,
          style: TextStyle(color: colors.textPrimary),
        ),
      TextSpan(
        text: targetName,
        style: TextStyle(
          color: colors.textSecondary,
          fontWeight: FontWeight.w500,
        ),
      ),
      if (after.isNotEmpty)
        TextSpan(
          text: after,
          style: TextStyle(color: colors.textPrimary),
        ),
      TextSpan(
        text: ': ',
        style: TextStyle(color: colors.textSecondary),
      ),
    ],
  );
}
