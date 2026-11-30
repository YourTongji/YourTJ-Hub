import 'package:core/core.dart';

/// How replies on a topic page are laid out.
enum CommentViewMode { tree, flat }

/// Resolved parent reference for either a child-to-child reply (`回复 Name:`)
/// or an orphan root whose parent comment is not in the loaded window.
class CommentReplyTarget {
  const CommentReplyTarget({
    required this.postId,
    this.postNo,
    this.author,
    this.fallbackUsername,
    this.userId,
    this.isAnonymous = false,
    this.unavailable = false,
  });

  final int postId;
  final int? postNo;
  final UserBriefPayload? author;
  final String? fallbackUsername;
  final int? userId;
  final bool isAnonymous;
  final bool unavailable;
}

/// A level-2 reply inside a [CommentThread].
///
/// [replyToTarget] is non-null ONLY when replying to another child comment
/// (`post.replyToPostId != rootPostId`); it is null when replying directly
/// to the thread root, matching Xiaohongshu's clean inline flow.
class CommentTreeChild {
  const CommentTreeChild({
    required this.post,
    required this.rootPostId,
    this.replyToTarget,
  });

  final PostPayload post;
  final int rootPostId;
  final CommentReplyTarget? replyToTarget;
}

/// A 2-level comment thread consisting of one [root] comment and its
/// chronologically ordered [children].
class CommentThread {
  const CommentThread({
    required this.root,
    this.children = const <CommentTreeChild>[],
    this.orphanReplyTarget,
  });

  final PostPayload root;
  final List<CommentTreeChild> children;

  /// Non-null ONLY when [root] is an orphan reply whose parent is neither
  /// topic-level (`null` / `0` / [mainPostId] / `postNo == 1`) nor present
  /// in the loaded replies list.
  final CommentReplyTarget? orphanReplyTarget;
}

/// Maximum parent hops allowed before safely degrading a deep chain to a root.
const int kMaxCommentTreeHops = 64;

/// Groups [replies] (excluding the topic's opening post) into 2-level
/// Xiaohongshu-style threads in amortized O(N) time.
///
/// Invariants:
/// - Topic-level replies (`replyToPostId` is null/0, equals [mainPostId], or
///   points to a [replyTargets] entry with `postNo == 1`) become thread roots.
/// - Replies whose parent is not in [replies] become orphan roots carrying
///   [CommentThread.orphanReplyTarget].
/// - Cycles and chains exceeding [kMaxCommentTreeHops] hops degrade safely to
///   roots without looping or throwing.
/// - Root threads sort by `postNo` ascending (or descending when
///   [sortDescending] is true); children inside each thread ALWAYS sort by
///   `postNo` ascending.
/// - Zero-loss: every unique post in [replies] appears exactly once across
///   the returned threads.
List<CommentThread> buildCommentThreads(
  List<PostPayload> replies, {
  int? mainPostId,
  Map<int, ReplyTargetPayload> replyTargets = const <int, ReplyTargetPayload>{},
  bool sortDescending = false,
}) {
  if (replies.isEmpty) return const <CommentThread>[];

  final Map<int, PostPayload> byId = <int, PostPayload>{};
  final List<PostPayload> uniqueReplies = <PostPayload>[];
  for (final PostPayload post in replies) {
    if (byId.containsKey(post.id)) continue;
    byId[post.id] = post;
    uniqueReplies.add(post);
  }

  bool isTopicLevelTarget(int? pid) {
    if (pid == null || pid == 0) return true;
    if (mainPostId != null && pid == mainPostId) return true;
    if (mainPostId == null && replyTargets[pid]?.postNo == 1) return true;
    return false;
  }

  final Map<int, int> rootIdCache = <int, int>{};
  final Map<int, CommentReplyTarget> orphanTargets =
      <int, CommentReplyTarget>{};

  int resolveRootId(PostPayload start) {
    final int? cached = rootIdCache[start.id];
    if (cached != null) return cached;

    final List<int> path = <int>[];
    final Set<int> visiting = <int>{};
    PostPayload current = start;
    int hops = 0;

    while (true) {
      final int? hit = rootIdCache[current.id];
      if (hit != null) {
        for (final int id in path) {
          rootIdCache[id] = hit;
        }
        return hit;
      }

      if (!visiting.add(current.id)) {
        // Cycle detected: degrade the starting node safely to a root without
        // corrupting unvisited nodes' resolution.
        rootIdCache[start.id] = start.id;
        return start.id;
      }
      path.add(current.id);

      final int? parentId = current.replyToPostId;
      if (isTopicLevelTarget(parentId)) {
        final int rootId = current.id;
        for (final int id in path) {
          rootIdCache[id] = rootId;
        }
        return rootId;
      }

      final PostPayload? parent = byId[parentId!];
      if (parent == null) {
        // Parent is outside the loaded window (or filtered out by onlyOp):
        // promote `current` as an orphan root with a compact reference hint.
        final int rootId = current.id;
        orphanTargets.putIfAbsent(
          rootId,
          () => _resolveExternalTarget(
            post: current,
            parentId: parentId,
            replyTargets: replyTargets,
          ),
        );
        for (final int id in path) {
          rootIdCache[id] = rootId;
        }
        return rootId;
      }

      if (hops >= kMaxCommentTreeHops) {
        // Guard against pathological depth: degrade `start` safely to a root.
        rootIdCache[start.id] = start.id;
        return start.id;
      }

      hops++;
      current = parent;
    }
  }

  final List<PostPayload> roots = <PostPayload>[];
  final Map<int, List<CommentTreeChild>> childrenByRoot =
      <int, List<CommentTreeChild>>{};

  for (final PostPayload post in uniqueReplies) {
    final int rootId = resolveRootId(post);
    if (rootId == post.id) {
      roots.add(post);
      childrenByRoot.putIfAbsent(post.id, () => <CommentTreeChild>[]);
    } else {
      final int? parentId = post.replyToPostId;
      final CommentReplyTarget? replyToTarget =
          (parentId == null || parentId == rootId)
          ? null
          : _resolveChildReplyTarget(
              post: post,
              parentId: parentId,
              byId: byId,
              replyTargets: replyTargets,
            );
      childrenByRoot
          .putIfAbsent(rootId, () => <CommentTreeChild>[])
          .add(
            CommentTreeChild(
              post: post,
              rootPostId: rootId,
              replyToTarget: replyToTarget,
            ),
          );
    }
  }

  roots.sort((PostPayload a, PostPayload b) {
    final int cmp = sortDescending
        ? b.postNo.compareTo(a.postNo)
        : a.postNo.compareTo(b.postNo);
    return cmp != 0 ? cmp : a.id.compareTo(b.id);
  });

  final List<CommentThread> threads = <CommentThread>[];
  for (final PostPayload root in roots) {
    final List<CommentTreeChild> children =
        childrenByRoot[root.id] ?? <CommentTreeChild>[];
    children.sort((CommentTreeChild a, CommentTreeChild b) {
      final int cmp = a.post.postNo.compareTo(b.post.postNo);
      return cmp != 0 ? cmp : a.post.id.compareTo(b.post.id);
    });
    threads.add(
      CommentThread(
        root: root,
        children: List<CommentTreeChild>.unmodifiable(children),
        orphanReplyTarget: orphanTargets[root.id],
      ),
    );
  }
  return threads;
}

/// Finds the [CommentThread.root] post ID that contains the given [postId]
/// or [postNo] (whether as root or as a nested child). Returns `null` if not
/// present in [threads].
int? findCommentThreadRootId(
  List<CommentThread> threads, {
  int? postId,
  int? postNo,
}) {
  if (postId == null && postNo == null) return null;
  for (final CommentThread thread in threads) {
    if ((postId != null && thread.root.id == postId) ||
        (postNo != null && thread.root.postNo == postNo)) {
      return thread.root.id;
    }
    for (final CommentTreeChild child in thread.children) {
      if ((postId != null && child.post.id == postId) ||
          (postNo != null && child.post.postNo == postNo)) {
        return thread.root.id;
      }
    }
  }
  return null;
}

CommentReplyTarget _resolveChildReplyTarget({
  required PostPayload post,
  required int parentId,
  required Map<int, PostPayload> byId,
  required Map<int, ReplyTargetPayload> replyTargets,
}) {
  final PostPayload? loadedParent = byId[parentId];
  if (loadedParent != null) {
    return CommentReplyTarget(
      postId: loadedParent.id,
      postNo: loadedParent.postNo > 0 ? loadedParent.postNo : null,
      author: loadedParent.author,
      fallbackUsername: post.replyToUsername,
      userId: loadedParent.author.id > 0
          ? loadedParent.author.id
          : post.replyToUserId,
      isAnonymous: loadedParent.isAnonymous,
      unavailable: false,
    );
  }
  return _resolveExternalTarget(
    post: post,
    parentId: parentId,
    replyTargets: replyTargets,
  );
}

CommentReplyTarget _resolveExternalTarget({
  required PostPayload post,
  required int parentId,
  required Map<int, ReplyTargetPayload> replyTargets,
}) {
  final ReplyTargetPayload? target = replyTargets[parentId];
  if (target != null) {
    final bool unavailable = target.unavailable == true;
    return CommentReplyTarget(
      postId: parentId,
      postNo: target.postNo,
      author: unavailable ? null : target.author,
      fallbackUsername: post.replyToUsername,
      userId: unavailable
          ? post.replyToUserId
          : (target.author.id > 0 ? target.author.id : post.replyToUserId),
      isAnonymous: target.isAnonymous,
      unavailable: unavailable,
    );
  }
  final String? fallback = post.replyToUsername?.trim();
  final bool hasName = fallback != null && fallback.isNotEmpty;
  return CommentReplyTarget(
    postId: parentId,
    postNo: null,
    author: null,
    fallbackUsername: hasName ? fallback : null,
    userId: post.replyToUserId,
    isAnonymous: false,
    unavailable: !hasName,
  );
}
