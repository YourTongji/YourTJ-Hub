import '../../widgets/email_verification_recovery.dart';
import '../../widgets/user_decoration.dart';
import '../../realtime/realtime_updates.dart';
import 'agent_reply_setting.dart';
import '../../report_content.dart';
import '../../widgets/stickers/sticker_suggestion_bar.dart';
import '../../widgets/stickers/sticker_text_controller.dart';
import '../../widgets/identity_picker.dart';
import '../../widgets/stickers/sticker_picker.dart';
import '../../widgets/stickers/sticker_strings.dart';
import '../../private_notes.dart';
import '../../local/writing_store.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../offline/drift_cache.dart';
import '../../widgets/cache_snapshot_hint.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:core/core.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../widgets/app_refresh_indicator.dart';
import '../../asset_url.dart';

import '../../../l10n/app_localizations.dart';
import '../../format.dart';
import '../../providers.dart';
import '../../reading_preferences.dart';
import '../../images/image_upload.dart';
import '../../images/image_save.dart';
import '../../server_messages.dart';
import '../../widgets/moderation_blocked_dialog.dart';
import '../../widgets/markdown_view.dart';
import '../../widgets/repost_sheet.dart';
import '../../widgets/status_views.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/user_badge.dart';
import '../../widgets/user_profile_preview.dart';
import 'comment_tree.dart';
import 'comment_tree_widgets.dart';
import 'post_actions.dart';
import 'topic_actions.dart';
import 'topic_side_actions.dart';
import '../../navigation/reading_window.dart';
import '../../navigation/window_reserved_regions.dart';
import 'mention_panel.dart';
import 'mention_search.dart';
import 'mention_session.dart';

/// 话题详情页(web TopicPage.vue 的移动端形态):
/// 话题信息 + 帖子流(分页)+ markdown 渲染 + 图片查看器 + 互动(点赞/收藏/关注/评论)。
class TopicPage extends ConsumerStatefulWidget {
  const TopicPage({
    super.key,
    required this.topicId,
    this.initialPostNo,
    this.embedded = false,
    this.onBackOverride,
    this.onExpandFullScreen,
  });

  final int topicId;
  final int? initialPostNo;

  /// True when rendered inside a Home or Category Master-Detail split pane.
  /// Omits outer [ReadingPageWindow] and native side-pocket chrome.
  final bool embedded;
  final VoidCallback? onBackOverride;
  final VoidCallback? onExpandFullScreen;

  @override
  ConsumerState<TopicPage> createState() => _TopicPageState();
}

/// 评论排序(移动端评论胶囊):正序/倒序/只看楼主。
enum CommentSort { asc, desc, onlyOp }

class _TopicPageState extends ConsumerState<TopicPage>
    with WidgetsBindingObserver {
  /// 回复完成后按新回复锚点取得的窗口大小(对齐 web revealCreatedPost)。
  static const int _createdReplyWindowLimit = 20;

  /// 揭示新回复或跳楼目标时最多推进的帧数:按当前扁平化可见行序
  /// (树状行或扁平楼层,兼容正序/倒序)结合已构建行索引做双向定位与二分收敛,
  /// 步数有界且不依赖定时器。
  static const int _revealAttempts = 32;

  /// 树状模式下每个一级楼层默认展示的二级回复数。
  static const int _defaultVisibleChildren = 2;

  final GlobalKey _titleKey = GlobalKey();
  bool _showHeaderTitle = false;
  bool _titleCheckScheduled = false;

  bool _updateHeaderTitle(ScrollNotification notification) {
    if (notification.depth != 0 || _titleCheckScheduled) return false;
    _titleCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _titleCheckScheduled = false;
      if (!mounted) return;
      final box = _titleKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final hidden =
          box.localToGlobal(Offset(0, box.size.height)).dy <=
          MediaQuery.paddingOf(context).top + kToolbarHeight;
      if (hidden != _showHeaderTitle) setState(() => _showHeaderTitle = hidden);
    });
    return false;
  }

  AsyncValue<TopicDetailProps> _page = const AsyncValue.loading();
  bool _viewerAuthenticated = false;
  bool _fromCache = false;
  bool _cacheRefreshing = false;
  bool _cacheCleared = false;
  DateTime? _snapshotTime;
  bool _loadingMore = false;
  bool _latestLoadFailed = false;
  bool _jumping = false;
  int _windowGeneration = 0;
  int _currentFloor = 1;
  int? _beforePostNo;
  bool _hasEarlierPosts = false;
  final _scrollToTop = GfScrollToTopController();
  final _bodyScrollToTop = GfScrollToTopController();
  final _mainContentKey = GlobalKey();
  bool _splitView = false;
  bool _lastScrollWasReplies = false;
  int _paneLayoutGeneration = 0;
  final GlobalKey _discussionKey = GlobalKey();
  final GlobalKey _replyListSliverKey = GlobalKey();
  final GlobalKey _revealPostKey = GlobalKey();
  final List<PostPayload> _posts = [];
  // 回复成功后要滚入视野的楼层;0 表示没有待揭示的新回复。
  int _revealPostId = 0;
  int? _afterPostNo;
  bool _hasMorePosts = false;
  bool _mainPostUnavailable = false;
  bool _mainPostLoadedSeparately = false;
  CommentSort _sort = CommentSort.asc;
  bool _opScanning = false;
  // 构建时的列表控制器,用于把新回复滚入视野。
  ScrollController? _listScrollController;

  // 互动状态(乐观更新)。
  bool _liked = false;
  bool _bookmarked = false;
  bool _watched = false;
  bool _reposted = false;
  bool _reposting = false;
  int _likeCount = 0;
  int _repostCount = 0;

  // 轻量 Markdown 回复输入。
  final StickerTextEditingController _replyController =
      StickerTextEditingController();
  late final FocusNode _replyFocus = FocusNode(
    onKeyEvent: _replyMentionKeyEvent,
  );
  bool _replying = false;
  ApiException? _replyWriteFailure;
  CaptchaPayload? _replyCaptcha;
  final _replyCaptchaCode = TextEditingController();
  bool _replyCaptchaLoading = false;
  bool _showReplyCaptchaExplanation = false;
  bool _uploadingReplyImage = false;
  String? _replyTargetDisplayName(BuildContext context) {
    if (_replyTargetName == null) return null;
    for (final post in _posts) {
      if (post.id == _replyToPostId && !post.isAnonymous) {
        return privateDisplayName(
          context,
          post.author.id,
          post.author.username,
          post.author.nickname,
        );
      }
    }
    return _replyTargetName;
  }

  int _replyToPostId = 0;
  String? _replyImageUrl;
  String? _replyTargetName;
  String? _replyMentionPrefix;

  late final WritingStore _writingStore;
  late final OfflineCacheEpoch _writingSession;
  // 页面存活期间的会话世代。会话边界在页面存活时推进(登录入口、401、
  // 账号切换)时,页面先丢弃旧会话数据再按新世代重载,而不是永久置空。
  late int _writingEpoch;
  late Future<String?> _replyOwner;
  String _replyIdentity = "member";
  Timer? _replyAutosave;
  int _replyRevision = 0, _replySavedRevision = 0, _replyDraftGeneration = 0;
  bool _restoringReply = false;
  bool _leavingReply = false;
  bool _discardReplyOnLeave = false;
  String _lastReplyText = '';
  bool _replySaveFailed = false;
  String _replySaveStatus = '';
  bool get _writingCurrent => _writingSession.isCurrent(_writingEpoch);
  bool get _replyDirty => _replyRevision != _replySavedRevision;

  // @mention 候选会话(issue #565):token/候选/防抖逻辑在 mention_session.dart。
  late final MentionSessionController _mentionSession;
  int _viewerId = 0;

  // 浮动层状态(web TopicFloatingControls / PostComposer 语义)。
  bool _composerOpen = false;
  // One input accessory at a time; the slot below the composer owns its
  // geometry and the bottom inset (issue #1270).
  GfInputAccessory _replyAccessory = GfInputAccessory.none;
  bool get _replyStickerOpen => _replyAccessory == GfInputAccessory.panel;

  /// The identity sheet flow is borrowing the editor's focus.
  bool _replyIdentityMenu = false;
  final FocusNode _replyPanelFocus = FocusNode(debugLabel: 'reply-panel');

  /// A sticker search field and the keyboard share the space below the editor.
  bool get _replyPanelTyping =>
      _replyStickerOpen &&
      _replyPanelFocus.hasFocus &&
      !_replyPanelFocus.hasPrimaryFocus;
  bool _replyEditorCompact = false;
  TextSelection? _replyStickerSelection;
  bool _railOpen = false;

  // 引用目标缓存:post id → replyTarget,供平铺引用块渲染被引用内容。
  final Map<int, ReplyTargetPayload> _replyTargets =
      <int, ReplyTargetPayload>{};
  // 树状模式下已展开全部二级回复的一级楼层 postId 集合。
  final Set<int> _expandedThreadIds = <int>{};

  @override
  void initState() {
    super.initState();
    _writingStore = ref.read(writingStoreProvider);
    _writingSession = ref.read(offlineCacheEpochProvider.notifier);
    _writingEpoch = ref.read(offlineCacheEpochProvider);
    _replyOwner = _resolveReplyOwner();
    WidgetsBinding.instance.addObserver(this);
    _mentionSession = MentionSessionController(
      searchUsers: ref.read(mentionUserSearchProvider),
    );
    _replyController.addListener(_onReplyValueChanged);
    _replyFocus.addListener(_onReplyFocusChanged);
    _replyPanelFocus.addListener(_syncReplyEditorCompact);
    _load(postNo: widget.initialPostNo);
    _restoreReplyDraft();
  }

  @override
  void didUpdateWidget(TopicPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.topicId != oldWidget.topicId) {
      unawaited(_saveReplyDraft(topicId: oldWidget.topicId, notify: false));
      _replyDraftGeneration++;
      _restoringReply = true;
      _replyController.clear();
      _replyImageUrl = null;
      _replyToPostId = 0;
      _replyTargetName = null;
      _replyMentionPrefix = null;
      _restoringReply = false;
      _replyRevision = _replySavedRevision = 0;
      _replySaveStatus = '';
      _replySaveFailed = false;
      _discardReplyOnLeave = false;
      _composerOpen = false;
      _replyAccessory = GfInputAccessory.none;
      _mentionSession.close();
      _expandedThreadIds.clear();
      _restoreReplyDraft();
    }
    if (widget.topicId != oldWidget.topicId ||
        widget.initialPostNo != oldWidget.initialPostNo) {
      _railOpen = false;
      _sort = CommentSort.asc;
      _load(postNo: widget.initialPostNo);
    }
  }

  void _replyChanged() {
    if (_restoringReply || !_writingCurrent) return;
    _replyRevision++;
    setState(() {
      _replySaveFailed = false;
      _replySaveStatus = AppLocalizations.of(context).draftLocalSaving;
    });
    _replyAutosave?.cancel();
    _replyAutosave = Timer(const Duration(milliseconds: 700), _saveReplyDraft);
  }

  /// 回复草稿的账号归属:每次会话世代推进后重新解析,新会话的编辑
  /// 不会写进上一账号的草稿空间。游客(作用域 :0)没有可归属的草稿。
  Future<String?> _resolveReplyOwner() => ref
      .read(writingScopeProvider.future)
      .then<String?>(
        (scope) => scope.endsWith(':0') ? null : scope,
        onError: (Object _) => null,
      );

  Future<void> _restoreReplyDraft() async {
    final generation = _replyDraftGeneration;
    final topicId = widget.topicId;
    try {
      final owner = await _replyOwner;
      if (owner == null || !_writingCurrent) return;
      final drafts = await _writingStore.drafts(owner);
      if (!mounted ||
          !_writingCurrent ||
          generation != _replyDraftGeneration ||
          _replyRevision != 0) {
        return;
      }
      final draft = drafts
          .where(
            (d) => d.key == replyDraftKey(topicId) && d.kind == DraftKind.reply,
          )
          .firstOrNull;
      if (draft == null) return;
      _restoringReply = true;
      _replyIdentity = draft.identity;
      _replyToPostId = draft.replyToPostId;
      _replyTargetName = draft.replyTargetName;
      _replyMentionPrefix = draft.replyMentionPrefix;
      _replyImageUrl = draft.images.firstOrNull;
      _replyController.text = draft.content;
      _restoringReply = false;
      setState(() {
        _composerOpen = true;
        _replySaveStatus = AppLocalizations.of(context).draftLocalRestored;
      });
      _syncMentionContext();
    } catch (_) {
      // Reading a damaged local store must not prevent viewing the topic.
    }
  }

  Future<bool> _saveReplyDraft({int? topicId, bool notify = true}) async {
    _replyAutosave?.cancel();
    if (_discardReplyOnLeave) return true;
    if (!_writingCurrent) return false;
    if (!_replyDirty) return true;
    final int sessionEpoch = _writingEpoch;
    final generation = _replyDraftGeneration;
    final revision = _replyRevision;
    final id = topicId ?? widget.topicId;
    // Capture before awaiting identity/storage: disposal and navigation can
    // replace the live controllers, but this copy always belongs to this topic.
    final draft = LocalDraft(
      identity: _replyIdentity,
      key: replyDraftKey(id),
      kind: DraftKind.reply,
      title: _page.valueOrNull?.topic.title ?? '',
      content: _replyController.text,
      contentType: 2,
      topicId: id,
      categories: const [],
      images: [?_replyImageUrl],
      replyToPostId: _replyToPostId,
      replyTargetName: _replyTargetName,
      replyMentionPrefix: _replyMentionPrefix,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    try {
      final owner = await _replyOwner;
      if (owner == null) {
        // A sent/cleared reply has no local content to preserve. Ownership was
        // never resolved for this page, so no owned draft was written or read.
        // Do not reopen an empty composer after the server acknowledged it.
        if (!draft.isEmpty) throw StateError('Draft requires an account');
      } else {
        await _writingStore.save(
          owner,
          draft,
          // 会话世代在保存落盘前切换时丢弃:上一会话的文本不得写进新会话
          // 的草稿空间。
          isCurrent: () =>
              _writingCurrent &&
              _writingEpoch == sessionEpoch &&
              !_discardReplyOnLeave,
        );
      }
      if (!mounted || !_writingCurrent || generation != _replyDraftGeneration) {
        return false;
      }
      _replySavedRevision = revision;
      if (notify) {
        setState(() {
          _replySaveFailed = false;
          _replySaveStatus = owner != null && revision == _replyRevision
              ? AppLocalizations.of(context).draftLocalSaved
              : '';
        });
      }
      return revision == _replyRevision;
    } catch (_) {
      if (notify &&
          mounted &&
          _writingCurrent &&
          generation == _replyDraftGeneration &&
          revision == _replyRevision) {
        setState(() {
          _replySaveFailed = true;
          _replySaveStatus = AppLocalizations.of(context).draftLocalSaveFailed;
          _composerOpen = true;
        });
      }
      return false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_saveReplyDraft());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    FeedTelemetry.instance.routeVisible(
      ModalRoute.of(context)?.isCurrent ?? true,
    );
  }

  @override
  void dispose() {
    FeedTelemetry.instance.endDetail();
    unawaited(_saveReplyDraft(notify: false));
    _replyAutosave?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _replyController.dispose();
    _replyCaptchaCode.dispose();
    _replyFocus.dispose();
    _replyPanelFocus.dispose();
    _mentionSession.dispose();
    _scrollToTop.dispose();
    _bodyScrollToTop.dispose();
    super.dispose();
  }

  /// 如果目标楼层/回复嵌套在某个一级评论下,展开该一级评论使其立即可见。
  void _autoExpandThreadFor({int? postId, int? postNo}) {
    final PostPayload? mainPost = _mainPost(_posts);
    final List<PostPayload> replies = _visiblePosts(mainPost: mainPost);
    final List<CommentThread> threads = buildCommentThreads(
      replies,
      mainPostId: mainPost?.id,
      replyTargets: _replyTargets,
      sortDescending: _sort == CommentSort.desc,
    );
    final int? rootId = findCommentThreadRootId(
      threads,
      postId: postId,
      postNo: postNo,
    );
    if (rootId == null) return;
    for (final CommentThread thread in threads) {
      if (thread.root.id != rootId) continue;
      final bool isChild =
          (postId != null && thread.root.id != postId) ||
          (postNo != null && thread.root.postNo != postNo);
      if (isChild) {
        _expandedThreadIds.add(rootId);
      }
      return;
    }
  }

  void _showPage(
    PagePayload payload,
    TopicDetailProps props, {
    required bool cached,
    int? postNo,
    bool mainPostUnavailable = false,
    bool mainPostLoadedSeparately = false,
    bool revealTarget = false,
  }) {
    setState(() {
      _fromCache = cached;
      _page = AsyncValue.data(props);
      if (_replyRevision == 0 &&
          _replyController.text.isEmpty &&
          props.postStream.posts.any(
            (p) => p.postNo == 1 && p.isOwnPost && p.author.publicUid != null,
          )) {
        _replyIdentity = "persona";
      }
      _viewerAuthenticated = !cached && payload.layout.viewer.isAuthenticated;
      _viewerId = cached ? 0 : payload.layout.viewer.id;
      _posts.clear();
      _posts.addAll(props.postStream.posts);
      _mainPostUnavailable = mainPostUnavailable;
      _mainPostLoadedSeparately = mainPostLoadedSeparately;
      _replyTargets
        ..clear()
        ..addEntries(
          props.postStream.replyTargets.map(
            (ReplyTargetPayload t) => MapEntry(t.id, t),
          ),
        );
      if (postNo != null && postNo > 1) {
        _autoExpandThreadFor(postNo: postNo);
        if (revealTarget) {
          final PostPayload? target = _posts
              .where((PostPayload p) => p.postNo == postNo)
              .firstOrNull;
          _revealPostId = target?.id ?? 0;
        }
      } else if (revealTarget) {
        _revealPostId = 0;
      }
      _currentFloor = postNo != null && postNo > 1
          ? postNo
          : props.postStream.posts.firstOrNull?.postNo ?? 1;
      _beforePostNo = props.postStream.beforePostNo;
      _hasEarlierPosts = !cached && props.postStream.hasBefore;
      _afterPostNo = props.postStream.afterPostNo;
      _hasMorePosts = !cached && props.postStream.hasAfter;
      _liked = props.topic.isLiked;
      _bookmarked = props.topic.isBookmarked;
      _watched = props.topic.isWatched;
      _reposted = props.topic.isReposted;
      _likeCount = props.topic.likeCount;
      _repostCount = props.topic.repostCount;
    });
  }

  /// 点赞/收藏原地替换该楼层(issue #1316):不重载评论窗口。
  void _patchPost(PostPayload patch) {
    if (!mounted) return;
    final int index = _posts.indexWhere(
      (PostPayload post) => post.id == patch.id,
    );
    if (index < 0) return;
    // 只合并互动字段:点赞在途时窗口可能已重载,按钮的旧快照不能回退正文。
    setState(
      () => _posts[index] = _posts[index].copyWith(
        isLiked: patch.isLiked,
        isBookmarked: patch.isBookmarked,
        likeCount: patch.likeCount,
      ),
    );
  }

  Future<void> _load({
    bool silent = false,
    int? postNo,
    bool revealTarget = false,
  }) async {
    if (silent && _cacheCleared) return;
    final generation = ++_windowGeneration;
    final epoch = ref.read(offlineCacheEpochProvider);
    final cache = captureTopicCache(ref.read(offlineTopicCacheProvider));
    if (!cacheRequestCurrent(cache, CacheCategory.forum)) {
      setState(() {
        _cacheCleared = true;
        _page = const AsyncValue.loading();
      });
      return;
    }
    final topicId = widget.topicId;
    final defaultWindow = postNo == null || postNo <= 1;
    final storage = ref.read(tokenStorageProvider);
    bool current() =>
        mounted &&
        generation == _windowGeneration &&
        epoch == ref.read(offlineCacheEpochProvider) &&
        cacheRequestCurrent(cache, CacheCategory.forum);
    _loadingMore = false;
    _cacheCleared = false;
    _cacheRefreshing = true;
    setState(() {
      if (!silent) _page = const AsyncValue.loading();
    });
    var networkShown = false;
    final localRead = () async {
      if (silent || !defaultWindow) return;
      try {
        // Production caches resolve the owner before reading. Legacy adapters
        // still need a token gate so they cannot expose a previous session.
        if (cache is! DriftOfflineCache && !await hasSessionToken(storage)) {
          return;
        }
        final payload = await cache.get(topicId);
        if (!current() || networkShown || payload == null) return;
        final source = parsePageProps<TopicDetailProps>(payload);
        if (source == null ||
            source.postStream.hasBefore ||
            (source.postStream.posts.firstOrNull?.postNo ?? 1) > 1) {
          return;
        }
        final props = source.copyWith(
          permissions: const TopicDetailPermissions(
            isOwnTopic: false,
            canPost: false,
            canModerateTopic: false,
          ),
          postStream: source.postStream.copyWith(
            posts: [
              for (final post in source.postStream.posts)
                post.copyWith(isOwnPost: false, canModerate: false),
            ],
          ),
        );
        _snapshotTime = cache is DriftOfflineCache ? cache.snapshotTime : null;
        _showPage(payload, props, cached: true);
      } catch (_) {
        /* Disk failures do not prevent a network read. */
      }
    }();
    try {
      final payload = await ref
          .read(pageRepositoryProvider)
          .topicDetail(topicId, postNo: defaultWindow ? null : postNo);
      if (!current()) return;
      final parsedProps = parsePageProps<TopicDetailProps>(payload);
      if (parsedProps == null) throw const FormatException('topic props');
      var props = parsedProps;
      var mainPostUnavailable = false;
      var mainPostLoadedSeparately = false;
      final topic = props.topic;
      if (!defaultWindow &&
          _mainPost(props.postStream.posts) == null &&
          !topic.authorDeleted &&
          !topic.moderatorRemoved) {
        try {
          final firstPostWindow = await ref
              .read(topicRepositoryProvider)
              .getPostWindow(topicId: topicId, anchorPostNo: 1, limit: 1);
          if (!current()) return;
          final firstPost = _mainPost(firstPostWindow.posts);
          if (firstPost == null) {
            mainPostUnavailable = true;
          } else {
            mainPostLoadedSeparately = true;
            props = props.copyWith(
              postStream: props.postStream.copyWith(
                posts: <PostPayload>[
                  firstPost,
                  ...props.postStream.posts.where(
                    (post) => post.id != firstPost.id,
                  ),
                ],
              ),
            );
          }
        } catch (error) {
          if (!current()) return;
          if (revokesSnapshot(error)) rethrow;
          // Keep the anchored reply window usable. The header displays a
          // localized load failure instead of treating the excerpt as a post.
          mainPostUnavailable = true;
        }
      }
      if (!current()) return;
      networkShown = true;
      _showPage(
        payload,
        props,
        cached: false,
        postNo: postNo,
        mainPostUnavailable: mainPostUnavailable,
        mainPostLoadedSeparately: mainPostLoadedSeparately,
        revealTarget: revealTarget,
      );
      _recordPostReturnStates(props.postStream.posts);
      if (defaultWindow && _sort == CommentSort.desc && current()) {
        await _loadLatestReplies(generation, epoch);
      }
      _recordReturnState();
      // A deep-linked middle window must never masquerade as the first page.
      if (defaultWindow && current()) {
        try {
          await cache.put(topicId, payload.toJson());
        } catch (_) {}
      }
    } catch (error, stack) {
      if (!current()) return;
      if (revokesSnapshot(error)) {
        networkShown = true;
        // Revoke the visible snapshot immediately, even when disk cleanup fails.
        setState(() {
          _fromCache = false;
          _posts.clear();
          _viewerAuthenticated = false;
          _viewerId = 0;
          _page = AsyncValue.error(error, stack);
        });
        if (cache is DriftOfflineCache) {
          try {
            await cache.removeTopic(topicId);
          } catch (_) {}
        }
        return;
      }
      await localRead;
      if (!current()) return;
      if (!_page.hasValue) {
        setState(() => _page = AsyncValue.error(error, stack));
      } else if (mounted && !_fromCache) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    } finally {
      if (current()) {
        setState(() => _cacheRefreshing = false);
        if (_writingCurrent) _syncMentionContext();
      }
    }
  }

  Future<void> _loadMore({bool earlier = false}) async {
    if (_fromCache || _cacheCleared) return;
    final bool fetchEarlier = _sort == CommentSort.desc ? !earlier : earlier;
    if (_loadingMore || (fetchEarlier ? !_hasEarlierPosts : !_hasMorePosts)) {
      return;
    }
    final generation = _windowGeneration;
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() => _loadingMore = true);
    try {
      final previous = fetchEarlier ? _beforePostNo : _afterPostNo;
      final window = await ref
          .read(topicRepositoryProvider)
          .getPostWindow(
            topicId: widget.topicId,
            beforePostNo: fetchEarlier ? _beforePostNo : null,
            afterPostNo: fetchEarlier ? null : _afterPostNo,
          );
      if (!mounted ||
          generation != _windowGeneration ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      _recordPostReturnStates(window.posts);
      final ids = _posts.map((post) => post.id).toSet();
      setState(() {
        _posts.addAll(window.posts.where((post) => ids.add(post.id)));
        if (window.posts.any((post) => post.postNo == 1)) {
          _mainPostLoadedSeparately = false;
        }
        for (final target in window.replyTargets) {
          _replyTargets[target.id] = target;
        }
        final next =
            (fetchEarlier ? window.beforePostNo : window.afterPostNo) ??
            previous;
        final advanced =
            next != null &&
            (previous == null ||
                (fetchEarlier ? next < previous : next > previous));
        if (fetchEarlier) {
          _beforePostNo = next;
          _hasEarlierPosts =
              window.posts.isNotEmpty && window.hasBefore && advanced;
        } else {
          _afterPostNo = next;
          _hasMorePosts =
              window.posts.isNotEmpty && window.hasAfter && advanced;
        }
      });
    } catch (error) {
      if (mounted &&
          generation == _windowGeneration &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    } finally {
      if (mounted && generation == _windowGeneration) {
        setState(() => _loadingMore = false);
      }
    }
  }

  /// 切换倒序时直接请求最新楼层窗口；其余排序沿用已加载窗口。
  void _setCommentSort(CommentSort sort) {
    if (_sort == sort) return;
    final generation = ++_windowGeneration;
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() {
      _sort = sort;
      _latestLoadFailed = false;
      _loadingMore = sort == CommentSort.desc && !_fromCache && !_cacheCleared;
    });
    if (sort == CommentSort.desc && !_fromCache && !_cacheCleared) {
      unawaited(_loadLatestReplies(generation, epoch));
      return;
    }
    if (sort == CommentSort.onlyOp) {
      unawaited(_scanForOpReplies());
    }
  }

  void _retryLatestReplies() {
    final generation = ++_windowGeneration;
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() {
      _latestLoadFailed = false;
      _loadingMore = true;
    });
    unawaited(_loadLatestReplies(generation, epoch));
  }

  Future<void> _loadLatestReplies(int generation, int epoch) async {
    if (mounted && generation == _windowGeneration && !_loadingMore) {
      setState(() => _loadingMore = true);
    }
    try {
      final window = await ref
          .read(topicRepositoryProvider)
          .getPostWindow(
            topicId: widget.topicId,
            // An oversized signed-64 cursor reaches the tail in a single
            // query; use a dedicated latest-window API only if post numbers
            // exceed it.
            beforePostNo: 0x7fffffffffffffff,
          );
      if (!mounted ||
          generation != _windowGeneration ||
          epoch != ref.read(offlineCacheEpochProvider) ||
          _sort != CommentSort.desc ||
          _cacheCleared) {
        return;
      }
      _recordPostReturnStates(window.posts);
      final mainPost = _mainPost(_posts);
      setState(() {
        final props = _page.valueOrNull;
        if (window.posts.any((post) => post.postNo == 1)) {
          _mainPostLoadedSeparately = false;
        }
        _posts
          ..clear()
          ..addAll(<PostPayload>[
            if (mainPost != null &&
                !window.posts.any((post) => post.id == mainPost.id))
              mainPost,
            ...window.posts,
          ]);
        _replyTargets
          ..clear()
          ..addEntries(
            window.replyTargets.map(
              (ReplyTargetPayload target) => MapEntry(target.id, target),
            ),
          );
        _beforePostNo = window.beforePostNo;
        _afterPostNo = window.afterPostNo;
        _hasEarlierPosts = window.hasBefore;
        // The API's before-cursor response always advertises an after cursor;
        // this deliberately oversized cursor already selected the stream tail.
        _hasMorePosts = false;
        _currentFloor = window.afterPostNo ?? _currentFloor;
        _latestLoadFailed = false;
        if (props != null) {
          _page = AsyncValue.data(
            props.copyWith(
              topic: props.topic.copyWith(
                maxPostNo: window.maxPostNo,
                replyCount: window.total > 0
                    ? window.total - 1
                    : props.topic.replyCount,
              ),
              postStream: window,
            ),
          );
        }
      });
    } catch (error) {
      if (mounted &&
          generation == _windowGeneration &&
          epoch == ref.read(offlineCacheEpochProvider)) {
        setState(() => _latestLoadFailed = true);
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    } finally {
      if (mounted && generation == _windowGeneration) {
        setState(() => _loadingMore = false);
      }
    }
  }

  bool _hasOpReply() {
    final int authorId = _page.valueOrNull?.topic.author.id ?? 0;
    if (authorId <= 0 && _page.valueOrNull?.topic.author.publicUid == null) {
      return false;
    }
    for (final PostPayload post in _posts) {
      // 主帖(postNo 1)总是楼主所发,只看回复楼层,否则扫描永远提前退出。
      if (post.postNo > 1 &&
          (post.author.publicUid != null
              ? post.author.publicUid ==
                    _page.valueOrNull?.topic.author.publicUid
              : authorId > 0 && post.author.id == authorId)) {
        return true;
      }
    }
    return false;
  }

  /// 只看楼主自动扫描:窗口内没有楼主回复时先向后加载更晚楼层;
  /// 仍未命中且存在更早楼层时再向前(before 游标)反向扫描——
  /// 深链/跳楼落在中间窗口时楼主回复可能在当前窗口之前,
  /// 双向扫尽后才允许空态,保证「楼主还没有回复」真实可信。
  /// 每轮最多扫描 5 个窗口；余下窗口由加载更多继续，避免长话题自动全量下载。
  /// 每一步都带推进保护,加载不再前进即终止(避免死循环)。
  Future<void> _scanForOpReplies() async {
    if (_opScanning) return;
    _opScanning = true;
    final generation = _windowGeneration;
    final epoch = ref.read(offlineCacheEpochProvider);
    bool active() =>
        mounted &&
        generation == _windowGeneration &&
        epoch == ref.read(offlineCacheEpochProvider) &&
        _sort == CommentSort.onlyOp;
    var remainingWindows = 5;
    try {
      for (final bool backward in const <bool>[false, true]) {
        var previousCount = _posts.length;
        while (active() &&
            !_hasOpReply() &&
            (backward ? _hasEarlierPosts : _hasMorePosts)) {
          if (remainingWindows-- == 0) return;
          await _loadMore(earlier: backward);
          if (!active() || _posts.length == previousCount) break;
          previousCount = _posts.length;
        }
        if (!active() || _hasOpReply()) return;
      }
    } finally {
      _opScanning = false;
      if (mounted &&
          _sort == CommentSort.onlyOp &&
          generation != _windowGeneration) {
        unawaited(_scanForOpReplies());
      }
    }
  }

  Future<void> _jumpToFloor(int requested) async {
    if (_jumping) return;
    final max = _page.valueOrNull?.postStream.maxPostNo ?? 1;
    final floor = requested.clamp(1, max < 1 ? 1 : max);
    setState(() {
      _jumping = true;
      _railOpen = false;
    });
    try {
      await _load(silent: true, postNo: floor, revealTarget: floor > 1);
      if (mounted && _currentFloor == floor) {
        if (_splitView && floor == 1) await _bodyScrollToTop.scrollToTop();
        if (floor > 1 && _revealPostId != 0) {
          await _revealCreatedReply(_windowGeneration);
        } else {
          await _scrollToTop.scrollToTop();
        }
      }
    } finally {
      if (mounted) setState(() => _jumping = false);
    }
  }

  Future<void> _toggleLike() async {
    if (!_topicAvailable) return;
    final topic = _page.valueOrNull?.topic;
    if (topic == null) return;
    final bool target = !_liked;
    final epoch = ref.read(offlineCacheEpochProvider);
    final clearEpoch =
        ref.read(cacheClearEpochProvider)[CacheCategory.forum] ?? 0;
    setState(() {
      _liked = target;
      _likeCount += target ? 1 : -1;
    });
    try {
      await ref
          .read(topicRepositoryProvider)
          .likeTopic(topicId: topic.id, action: target ? 1 : 2);
      if (!_interactionCurrent(epoch, clearEpoch)) return;
      _recordReturnState();
    } catch (_) {
      if (!_interactionCurrent(epoch, clearEpoch)) return;
      // 回滚。
      setState(() {
        _liked = !target;
        _likeCount += target ? -1 : 1;
      });
    }
  }

  Future<void> _toggleBookmark() async {
    if (!_topicAvailable) return;
    final topic = _page.valueOrNull?.topic;
    if (topic == null) return;
    final bool target = !_bookmarked;
    final epoch = ref.read(offlineCacheEpochProvider);
    final clearEpoch =
        ref.read(cacheClearEpochProvider)[CacheCategory.forum] ?? 0;
    setState(() => _bookmarked = target);
    try {
      await ref
          .read(topicRepositoryProvider)
          .bookmarkTopic(topicId: topic.id, action: target ? 1 : 2);
      if (!_interactionCurrent(epoch, clearEpoch)) return;
      _recordReturnState();
    } catch (_) {
      if (!_interactionCurrent(epoch, clearEpoch)) return;
      setState(() => _bookmarked = !target);
    }
  }

  Future<bool> _toggleRepost(bool target) async {
    if (!_topicAvailable || _reposting) return false;
    final topic = _page.valueOrNull?.topic;
    if (topic == null) return false;
    final bool previousReposted = _reposted;
    final int previousCount = _repostCount;
    final epoch = ref.read(offlineCacheEpochProvider);
    final clearEpoch =
        ref.read(cacheClearEpochProvider)[CacheCategory.forum] ?? 0;
    setState(() {
      _reposting = true;
      _reposted = target;
      _repostCount = math.max(0, previousCount + (target ? 1 : -1));
    });
    try {
      final applied = await ref
          .read(topicRepositoryProvider)
          .repostTopic(topicId: topic.id, action: target ? 1 : 2);
      if (!_interactionCurrent(epoch, clearEpoch)) return false;
      setState(() {
        _reposted = applied.reposted;
        _repostCount = applied.repostCount;
      });
      _recordReturnState();
      return true;
    } catch (error) {
      if (!mounted || !_interactionCurrent(epoch, clearEpoch)) return false;
      setState(() {
        _reposted = previousReposted;
        _repostCount = previousCount;
      });
      showGfToast(
        context,
        resolveErrorMessage(AppLocalizations.of(context), error),
        error: true,
      );
      return false;
    } finally {
      if (mounted) setState(() => _reposting = false);
    }
  }

  Future<void> _openRepostSheet() async {
    if (!_topicAvailable) return;
    final topic = _page.valueOrNull?.topic;
    if (topic == null) return;
    await openRepostOrQuoteSheet(
      context,
      topicId: topic.id,
      reposted: _reposted,
      onToggleRepost: _toggleRepost,
    );
  }

  /// 记录返回列表时可原位合并的话题最新状态;只来自服务器响应与成功动作,
  /// 失败回滚与离线缓存回退不写入。
  void _recordReturnState() {
    final TopicDetailPayload? topic = _page.valueOrNull?.topic;
    if (topic == null) return;
    ref.read(topicReturnStatesProvider)[topic.id] = (
      unseen: false,
      liked: _liked,
      bookmarked: _bookmarked,
      reposted: _reposted,
      likeCount: _likeCount,
      repostCount: _repostCount,
      replyCount: topic.replyCount,
      viewCount: topic.viewCount,
    );
  }

  // Only server reads reach this path; offline fallback must not overwrite a
  // newer activity state when the profile is still retained beneath this page.
  void _recordPostReturnStates(List<PostPayload> posts) {
    if (!_viewerAuthenticated) return;
    final states = ref.read(postReturnStatesProvider);
    for (final post in posts) {
      if (post.isHidden || post.isAuthorDeleted || post.isModeratorRemoved) {
        states.remove(post.id);
      } else {
        states[post.id] = (
          liked: post.isLiked,
          bookmarked: post.isBookmarked,
          likeCount: post.likeCount,
        );
      }
    }
  }

  Future<void> _toggleWatch() async {
    if (!_topicAvailable) return;
    final TopicDetailPayload? topic = _page.valueOrNull?.topic;
    if (topic == null) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    final clearEpoch =
        ref.read(cacheClearEpochProvider)[CacheCategory.forum] ?? 0;
    final bool target = !_watched;
    setState(() => _watched = target);
    try {
      await ref
          .read(topicRepositoryProvider)
          .watchTopic(topicId: topic.id, action: target ? 1 : 2);
    } catch (_) {
      if (!_interactionCurrent(epoch, clearEpoch)) return;
      if (mounted) setState(() => _watched = !target);
    }
  }

  bool _interactionCurrent(int epoch, int clearEpoch) =>
      mounted &&
      epoch == ref.read(offlineCacheEpochProvider) &&
      clearEpoch ==
          (ref.read(cacheClearEpochProvider)[CacheCategory.forum] ?? 0);

  bool get _topicAvailable {
    if (_fromCache || _cacheCleared) return false;
    final topic = _page.valueOrNull?.topic;
    return topic != null && !topic.authorDeleted && !topic.moderatorRemoved;
  }

  bool get _canReply =>
      _topicAvailable &&
      (_page.valueOrNull?.permissions.canPost == true || !_viewerAuthenticated);

  /// 编辑值变化:基于 caret 前文本驱动 @mention 会话(选区/无 caret 时关闭)。
  void _onReplyValueChanged() {
    if (_replyStickerOpen && _replyController.selection.isValid) {
      // Uploads and target/image removal can move the caret while the panel
      // owns focus. Preserve that new position for the next sticker.
      _replyStickerSelection = _replyController.selection;
    }
    if (_lastReplyText != _replyController.text) {
      _lastReplyText = _replyController.text;
      _replyChanged();
    }
    if (!_composerOpen) return;
    final TextEditingValue value = _replyController.value;
    final int base = value.selection.baseOffset;
    final int extent = value.selection.extentOffset;
    if (base < 0 || base != extent) {
      _mentionSession.handleValue(null);
      return;
    }
    _mentionSession.handleValue(
      value.text.substring(0, base.clamp(0, value.text.length)),
    );
  }

  /// 焦点丢失(键盘收起/点按他处)关闭候选会话,不劫持系统返回。
  void _onReplyFocusChanged() {
    if (!_replyFocus.hasFocus) _mentionSession.close();
    final GfInputAccessory next = _replyFocus.hasFocus
        ? GfInputAccessory.keyboard
        : _replyAccessory != GfInputAccessory.keyboard
        ? _replyAccessory
        : _replyIdentityMenu
        ? GfInputAccessory.reserved
        : GfInputAccessory.none;
    if (next != _replyAccessory) setState(() => _replyAccessory = next);
  }

  /// Holds the keyboard space while the identity sheet borrows focus, then
  /// hands it back to the editor so the composer never drops and rises.
  void _onReplyIdentityMenuChanged(bool open) {
    _replyIdentityMenu = open;
    if (open) {
      if (_replyAccessory == GfInputAccessory.keyboard) {
        setState(() => _replyAccessory = GfInputAccessory.reserved);
      }
      return;
    }
    if (_replyAccessory != GfInputAccessory.reserved) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _replyAccessory != GfInputAccessory.reserved) return;
      if (_composerOpen && (ModalRoute.of(context)?.isCurrent ?? true)) {
        _replyFocus.requestFocus();
      } else {
        setState(() => _replyAccessory = GfInputAccessory.none);
      }
    });
  }

  void _syncReplyEditorCompact() {
    if (_replyPanelTyping != _replyEditorCompact) {
      setState(() => _replyEditorCompact = _replyPanelTyping);
    }
  }

  /// 物理键盘:↑/↓ 移动 active、Enter 选中、Escape 只关候选不删 @query。
  KeyEventResult _replyMentionKeyEvent(FocusNode node, KeyEvent event) {
    return handleMentionKeyEvent(
      session: _mentionSession,
      controller: _replyController,
      event: event,
      onSelect: _selectMentionCandidate,
    );
  }

  /// 选中候选:原位替换 @query 为 @username(补单个空格),selection 落在插入后。
  void _selectMentionCandidate(MentionToken token, MentionUser user) {
    _replyController.value = applyMentionReplacement(
      _replyController.value,
      MentionReplacement(
        start: token.start,
        length: token.length,
        replacement: '@${user.username} ',
      ),
    );
  }

  MentionUser _toMentionUser(UserBriefPayload user, MentionTag tag) {
    return MentionUser(
      id: user.id,
      decoration: user.decoration,
      username: user.username,
      nickname: user.nickname,
      avatarUrl: resolveApiAssetUrl(user.avatarUrl),
      tag: tag,
    );
  }

  /// 本地上下文候选:回复目标 > 主题作者 > 已加载参与者(匿名/无效 id 排除)。
  List<MentionUser> _mentionLocalUsers() {
    final TopicDetailProps? props = _page.valueOrNull;
    if (props == null) return const <MentionUser>[];
    final List<MentionUser> users = <MentionUser>[];
    if (_replyToPostId != 0) {
      for (final PostPayload post in _posts) {
        if (post.id == _replyToPostId) {
          if (!post.isAnonymous && post.author.id > 0) {
            users.add(_toMentionUser(post.author, MentionTag.replyTarget));
          }
          break;
        }
      }
    }
    if (props.topic.author.id > 0) {
      users.add(_toMentionUser(props.topic.author, MentionTag.topicAuthor));
    }
    for (final UserBriefPayload participant in props.topic.participants) {
      if (participant.id > 0) {
        users.add(_toMentionUser(participant, MentionTag.participant));
      }
    }
    return users;
  }

  void _syncMentionContext() {
    _mentionSession.updateContext(
      local: _mentionLocalUsers(),
      currentUserId: _viewerId,
    );
  }

  void _openComposer({PostPayload? replyTo}) {
    if (!_canReply) return;
    if (_page.valueOrNull?.permissions.canPost != true) {
      context.push('/login');
      return;
    }
    if (replyTo != null) {
      final String mention = '@${replyTo.author.username} ';
      _removeGeneratedMention();
      _replyToPostId = replyTo.id;
      _replyMentionPrefix = mention;
      _replyTargetName = replyTo.author.nickname ?? replyTo.author.username;
      _replyController.text = '$mention${_replyController.text}';
      _replyController.selection = TextSelection.collapsed(
        offset: _replyController.text.length,
      );
    } else if (_replyController.text.trim().isEmpty) {
      _replyController.clear();
    }
    _syncMentionContext();
    setState(() {
      _composerOpen = true;
      _lastScrollWasReplies = true;
      _railOpen = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _replyFocus.requestFocus();
    });
  }

  void _removeGeneratedMention() {
    final String? mention = _replyMentionPrefix;
    if (mention == null || !_replyController.text.startsWith(mention)) return;

    final String updated = _replyController.text.substring(mention.length);
    _replyController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: updated.length),
    );
  }

  void _clearReplyTarget() {
    _removeGeneratedMention();
    _replyToPostId = 0;
    _replyTargetName = null;
    _replyMentionPrefix = null;
    _syncMentionContext();
    _replyChanged();
  }

  Future<void> _closeComposer() async {
    _replyAccessory = GfInputAccessory.none;
    FocusManager.instance.primaryFocus?.unfocus();
    _mentionSession.close();
    if (await _saveReplyDraft() && mounted && _writingCurrent) {
      setState(() => _composerOpen = false);
    }
  }

  void _insertReplyImage(String url) {
    final String oldToken = _replyImageUrl == null
        ? ''
        : '![image]($_replyImageUrl)';
    if (oldToken.isNotEmpty && _replyController.text.contains(oldToken)) {
      _replyController.text = _replyController.text.replaceFirst(oldToken, '');
    }

    final String text = _replyController.text;
    final int rawOffset = _replyController.selection.baseOffset;
    final int offset = rawOffset.clamp(0, text.length);
    final String before = text.substring(0, offset);
    final String after = text.substring(offset);
    final String prefix = before.isEmpty || before.endsWith('\n') ? '' : '\n';
    final String suffix = after.isEmpty || after.startsWith('\n') ? '' : '\n';
    final String insertion = '$prefix![image]($url)$suffix';
    _replyController.value = _replyController.value.copyWith(
      text: '$before$insertion$after',
      selection: TextSelection.collapsed(offset: offset + insertion.length),
      composing: TextRange.empty,
    );
    setState(() => _replyImageUrl = url);
    _replyChanged();
  }

  void _removeReplyImage() {
    final String? url = _replyImageUrl;
    if (url == null) return;
    final String token = '![image]($url)';
    final TextEditingValue value = _replyController.value;
    final int start = value.text.indexOf(token);
    if (start < 0) return;
    final int end = start + token.length;

    int adjustOffset(int offset) {
      if (offset < 0 || offset <= start) return offset;
      if (offset <= end) return start;
      return offset - token.length;
    }

    _replyController.value = value.copyWith(
      text: value.text.replaceRange(start, end, ''),
      selection: TextSelection(
        baseOffset: adjustOffset(value.selection.baseOffset),
        extentOffset: adjustOffset(value.selection.extentOffset),
        affinity: value.selection.affinity,
        isDirectional: value.selection.isDirectional,
      ),
      composing: TextRange.empty,
    );
    setState(() => _replyImageUrl = null);
    _replyChanged();
  }

  /// Declares the target accessory before moving focus, so the slot holds the
  /// outgoing surface until the incoming one covers it.
  void _pickReplySticker() {
    if (_replyStickerOpen) {
      setState(() => _replyAccessory = GfInputAccessory.keyboard);
      _replyFocus.requestFocus();
    } else {
      _replyStickerSelection = _replyController.selection;
      setState(() => _replyAccessory = GfInputAccessory.panel);
      // Focus stays inside the composer while the software keyboard leaves.
      _replyPanelFocus.requestFocus();
    }
  }

  void _hideReplyAccessory() {
    setState(() => _replyAccessory = GfInputAccessory.none);
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _insertReplySticker(String token) {
    if (!_writingCurrent || _replying) return;
    insertStickerText(
      _replyController,
      token,
      selection: _replyStickerSelection,
    );
    _replyStickerSelection = _replyController.selection;
  }

  Future<void> _pickReplyImage() async {
    if (_uploadingReplyImage) return;
    final topicId = widget.topicId;
    setState(() => _uploadingReplyImage = true);
    try {
      final String? url = await pickAndUploadImage(ref: ref);
      if (url != null &&
          mounted &&
          _writingCurrent &&
          widget.topicId == topicId) {
        _insertReplyImage(url);
      }
    } catch (e) {
      if (mounted) {
        showGfToast(
          context,
          AppLocalizations.of(context).publishImageFailed(
            resolveErrorMessage(AppLocalizations.of(context), e),
          ),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingReplyImage = false);
    }
  }

  Future<void> _loadReplyCaptcha() async {
    if (_replyCaptchaLoading) return;
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() => _replyCaptchaLoading = true);
    try {
      final captcha = await ref.read(authRepositoryProvider).getCaptcha();
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      setState(() {
        _replyCaptcha = captcha;
        _replyCaptchaCode.clear();
      });
    } catch (error) {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _replyCaptchaLoading = false);
    }
  }

  Future<void> _submitReply() async {
    if (_replying || _uploadingReplyImage || !_canReply) return;
    final content = _replyController.text.trim();
    if (content.isEmpty) return;
    final topicId = widget.topicId;
    final target = _replyToPostId;
    final submittedRevision = _replyRevision;
    final epoch = ref.read(offlineCacheEpochProvider);
    setState(() {
      _replying = true;
      _replyWriteFailure = null;
    });
    try {
      if (!await _saveReplyDraft() ||
          !mounted ||
          !_writingCurrent ||
          topicId != widget.topicId) {
        return;
      }
      final result = await ref
          .read(postRepositoryProvider)
          .createPost(
            identity: _replyIdentity,
            topicId: topicId,
            content: content,
            replyToPostId: target,
            captchaId: _replyCaptcha?.captchaId,
            captchaCode: _replyCaptchaCode.text.trim(),
          );
      if (!mounted ||
          topicId != widget.topicId ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      if (_replyRevision == submittedRevision) {
        _clearReplyTarget();
        _replyController.clear();
        setState(() {
          _replyImageUrl = null;
          _composerOpen = false;
          _replyAccessory = GfInputAccessory.none;
        });
        await _saveReplyDraft();
      }
      if (!mounted || !_writingCurrent || topicId != widget.topicId) return;
      setState(() {
        _replyCaptcha = null;
        _replyCaptchaCode.clear();
        _showReplyCaptchaExplanation = false;
      });
      final AppLocalizations l10n = AppLocalizations.of(context);
      // 待审回复(issue #975)尚未公开:提示“已提交审核”,不定位到新楼层。
      if (result.pendingReview) {
        showGfToast(
          context,
          pendingReviewMessage(l10n, checking: result.checking),
        );
        await _showCreatedReply(result);
        return;
      }
      showGfToast(context, l10n.topicReplySuccess);
      await _showCreatedReply(result);
    } catch (error) {
      if (!mounted ||
          topicId != widget.topicId ||
          epoch != ref.read(offlineCacheEpochProvider)) {
        return;
      }
      if (error is ApiException) {
        setState(() => _replyWriteFailure = error);
        if (error.messageCode == 'common.captchaRequired') {
          setState(
            () => _showReplyCaptchaExplanation =
                error.params?['action'] == 'post.create',
          );
          await _loadReplyCaptcha();
        } else if (error.messageCode == 'auth.captcha.invalid') {
          await _loadReplyCaptcha();
        }
      }
      // AI 图文审查拦截(issue #975):弹出友好提示,回复草稿保持不变。
      if (mounted && await showModerationBlockedDialog(context, error)) return;
      if (mounted) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _replying = false);
    }
  }

  Future<void> _showCreatedReply(CreatePostResult result) async {
    final generation = ++_windowGeneration;
    setState(() => _loadingMore = false);
    final topicId = widget.topicId;
    try {
      // A full anchored window keeps the acknowledgement in context. Web's
      // revealCreatedPost merges whenever the new floor is within 20 floors of
      // the loaded end; this list's single before/after cursor pair cannot
      // represent the resulting hole, so it merges only when the window
      // adjoins the loaded floors and replaces the list otherwise (see
      // _canMergeCreatedWindow).
      final window = await ref
          .read(topicRepositoryProvider)
          .getPostWindow(
            topicId: topicId,
            anchorPostId: result.id,
            limit: _createdReplyWindowLimit,
          );
      if (!mounted ||
          !_writingCurrent ||
          generation != _windowGeneration ||
          topicId != widget.topicId) {
        return;
      }
      // 待审回复被服务端从非版主可见的窗口中过滤,窗口不含新回复本身
      // (见 payload.go 的 pending 过滤);此时保留已加载列表与游标,
      // 不能因为一条尚不可见的回复清空用户正在读的上下文。
      final PostPayload? created = window.posts
          .where((PostPayload post) => post.id == result.id)
          .firstOrNull;
      final bool merge = created != null && _canMergeCreatedWindow(window);
      setState(() {
        _sort = CommentSort.asc;
        final props = _page.valueOrNull;
        if (merge) {
          // 按 id 去重并入,已加载楼层不回退;游标只向外扩展。
          final Set<int> ids = _posts.map((post) => post.id).toSet();
          _posts.addAll(window.posts.where((post) => ids.add(post.id)));
          _replyTargets.addEntries(
            window.replyTargets.map(
              (ReplyTargetPayload target) => MapEntry(target.id, target),
            ),
          );
          _afterPostNo = window.afterPostNo ?? _afterPostNo;
          _hasMorePosts = window.hasAfter;
        } else if (created != null) {
          final mainPost = _mainPost(_posts);
          _posts
            ..clear()
            ..addAll(<PostPayload>[
              if (mainPost != null &&
                  !window.posts.any((post) => post.id == mainPost.id))
                mainPost,
              ...window.posts,
            ]);
          _replyTargets
            ..clear()
            ..addEntries(
              window.replyTargets.map(
                (ReplyTargetPayload target) => MapEntry(target.id, target),
              ),
            );
          _beforePostNo = window.beforePostNo;
          _afterPostNo = window.afterPostNo;
          _hasEarlierPosts = window.hasBefore;
          _hasMorePosts = window.hasAfter;
        }
        if (props != null && created != null) {
          _page = AsyncValue.data(
            props.copyWith(
              postStream: merge
                  ? PostWindowPayload(
                      posts: List<PostPayload>.of(_posts),
                      replyTargets: _replyTargets.values.toList(
                        growable: false,
                      ),
                      beforePostNo: _beforePostNo,
                      afterPostNo: _afterPostNo,
                      hasBefore: _hasEarlierPosts,
                      hasAfter: _hasMorePosts,
                      total: window.total,
                      maxPostNo: window.maxPostNo,
                    )
                  : window,
              topic: props.topic.copyWith(
                maxPostNo: window.maxPostNo,
                replyCount: (window.total - 1).clamp(0, window.total),
              ),
            ),
          );
        }
        if (created != null) {
          _autoExpandThreadFor(postId: created.id);
        }
        _revealPostId = created?.id ?? 0;
        if (created != null) {
          _currentFloor =
              result.postNo ??
              window.posts.firstOrNull?.postNo ??
              _currentFloor;
        }
      });
      _recordReturnState();
      _syncMentionContext();
      if (created != null) {
        unawaited(_revealCreatedReply(generation));
      }
    } catch (error) {
      if (mounted && _writingCurrent && generation == _windowGeneration) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    }
  }

  /// 新回复窗口是否与已加载列表相接(无跳楼空洞):相接才合并,
  /// 相距过远仍整窗替换,保证长话题中的新回复可见且游标语义不歧义。
  bool _canMergeCreatedWindow(PostWindowPayload window) {
    final PostPayload? first = window.posts.firstOrNull;
    if (first == null) return false;
    final int loadedLastPostNo = _posts.fold<int>(
      0,
      (int last, PostPayload post) => post.postNo > last ? post.postNo : last,
    );
    return loadedLastPostNo > 0 && first.postNo <= loadedLastPostNo + 1;
  }

  /// 解析目标楼层在当前渲染列表(树状扁平行或扁平楼层,含正序/倒序与过滤)中的
  /// 行索引与总行数;若目标不在当前可见行中(如只看楼主隐藏了非楼主楼层),返回 null。
  ({int index, int total})? _revealTargetLocation(int postId) {
    if (postId <= 0) return null;
    final PostPayload? mainPost = _mainPost(_posts);
    final List<PostPayload> replyPosts = _visiblePosts(mainPost: mainPost);
    if (replyPosts.isEmpty) return null;
    if (ref.read(commentViewModeProvider) == CommentViewMode.tree) {
      final List<_CommentTreeRow> rows = _buildTreeRows(
        buildCommentThreads(
          replyPosts,
          mainPostId: mainPost?.id,
          replyTargets: _replyTargets,
          sortDescending: _sort == CommentSort.desc,
        ),
      );
      for (int i = 0; i < rows.length; i++) {
        final _CommentTreeRow row = rows[i];
        final bool match = switch (row) {
          _TreeRootRow(:final thread) => thread.root.id == postId,
          _TreeChildRow(:final child) => child.post.id == postId,
          _TreeToggleRow() => false,
        };
        if (match) return (index: i, total: rows.length);
      }
      return null;
    }
    final int index = replyPosts.indexWhere(
      (PostPayload post) => post.id == postId,
    );
    if (index < 0) return null;
    return (index: index, total: replyPosts.length);
  }

  /// 把目标楼层(新回复或跳楼目标)滚入视野:
  /// 1. 按当前视图(树状/扁平,正序/倒序)的扁平化可见行序定位目标行索引;
  ///    若目标不在可见行中,立即安全返回而不扰动滚动位置。
  /// 2. 目标已挂载时直接 `Scrollable.ensureVisible`;否则读取当前 `SliverList`
  ///    已构建行范围 `[firstIndex, lastIndex]` 与目标索引比较,双向推进并结合
  ///    区间二分在有界帧数内收敛(支持早期线程、长评论与倒序模式)。
  /// 3. 若预算耗尽仍未能构建目标行,回退到初始滚动位置,不静默停在错误尾部。
  Future<void> _revealCreatedReply(int generation) async {
    await WidgetsBinding.instance.endOfFrame;
    final ScrollController? controller = _listScrollController;
    if (!mounted ||
        !_writingCurrent ||
        generation != _windowGeneration ||
        controller == null ||
        !controller.hasClients) {
      return;
    }
    final ({int index, int total})? location = _revealTargetLocation(
      _revealPostId,
    );
    if (location == null) return;

    final double initialOffset = controller.position.pixels;
    double? lowerBound;
    double? upperBound;
    double? lastMaxExtent;

    Future<bool> alignIfMounted() async {
      final BuildContext? target = _revealPostKey.currentContext;
      if (target == null || !target.mounted) return false;
      await Scrollable.ensureVisible(
        target,
        duration: GfMotion.duration(context, GfMotion.layout),
        curve: GfMotion.enterCurve,
      );
      return true;
    }

    for (int attempt = 0; attempt < _revealAttempts; attempt++) {
      if (!mounted ||
          !_writingCurrent ||
          generation != _windowGeneration ||
          !controller.hasClients) {
        return;
      }
      if (await alignIfMounted()) return;

      final ScrollPosition position = controller.position;
      final double current = position.pixels;
      final double minExtent = position.minScrollExtent;
      final double maxExtent = position.maxScrollExtent;
      final double viewport = position.viewportDimension > 0
          ? position.viewportDimension
          : 600.0;

      final RenderObject? ro = _replyListSliverKey.currentContext
          ?.findRenderObject();
      if (ro is! RenderSliverMultiBoxAdaptor ||
          ro.firstChild == null ||
          ro.lastChild == null) {
        final double listStart = ro is RenderSliver
            ? ro.constraints.precedingScrollExtent
            : 0.0;
        final double next = (listStart > current + 1
                ? listStart
                : current + viewport)
            .clamp(minExtent, maxExtent);
        final bool stuckAtEnd =
            (next - current).abs() <= 0.5 &&
            lastMaxExtent != null &&
            (maxExtent - lastMaxExtent).abs() <= 1;
        lastMaxExtent = maxExtent;
        if (stuckAtEnd) break;
        controller.jumpTo(next);
        await WidgetsBinding.instance.endOfFrame;
        continue;
      }

      final RenderBox first = ro.firstChild!;
      final RenderBox last = ro.lastChild!;
      final int firstIndex = ro.indexOf(first);
      final int lastIndex = ro.indexOf(last);
      final double listStart = ro.constraints.precedingScrollExtent;
      final double firstOffset = ro.childScrollOffset(first) ?? 0.0;
      final double lastExtent = last.hasSize ? last.size.height : 80.0;
      final double lastOffset =
          (ro.childScrollOffset(last) ?? firstOffset) + lastExtent;
      final int builtCount = math.max(1, lastIndex - firstIndex + 1);
      final double avgHeight = ((lastOffset - firstOffset) / builtCount).clamp(
        48.0,
        viewport * 2.0,
      );

      double nextOffset;
      if (location.index > lastIndex) {
        lowerBound = current;
        if (upperBound != null && upperBound > current + 1) {
          if (upperBound - current < viewport * 0.25) {
            upperBound = null;
            final int remaining = location.index - lastIndex;
            final double step = math.max(
              remaining * avgHeight,
              math.min(viewport * 0.65, 240.0),
            );
            nextOffset = (current + step).clamp(minExtent, maxExtent);
          } else {
            nextOffset = ((current + upperBound) / 2).clamp(
              minExtent,
              maxExtent,
            );
          }
        } else {
          final int remaining = location.index - lastIndex;
          final double step = math.max(
            remaining * avgHeight,
            math.min(viewport * 0.65, 240.0),
          );
          nextOffset = (current + step).clamp(minExtent, maxExtent);
        }
        final bool stuckAtEnd =
            (nextOffset - current).abs() <= 0.5 &&
            current >= maxExtent - 1 &&
            lastMaxExtent != null &&
            (maxExtent - lastMaxExtent).abs() <= 1;
        lastMaxExtent = maxExtent;
        if (stuckAtEnd) break;
      } else if (location.index < firstIndex) {
        upperBound = current;
        if (location.index == 0) {
          nextOffset = listStart.clamp(minExtent, maxExtent);
        } else if (lowerBound != null && lowerBound < current - 1) {
          if (current - lowerBound < viewport * 0.25) {
            lowerBound = null;
            final int remaining = firstIndex - location.index;
            final double step = math.max(
              remaining * avgHeight,
              math.min(viewport * 0.65, 240.0),
            );
            nextOffset = (current - step).clamp(minExtent, maxExtent);
          } else {
            nextOffset = ((lowerBound + current) / 2).clamp(
              minExtent,
              maxExtent,
            );
          }
        } else {
          final int remaining = firstIndex - location.index;
          final double step = math.max(
            remaining * avgHeight,
            math.min(viewport * 0.65, 240.0),
          );
          nextOffset = (current - step).clamp(minExtent, maxExtent);
        }
        final bool stuckAtStart =
            (nextOffset - current).abs() <= 0.5 && current <= minExtent + 1;
        lastMaxExtent = maxExtent;
        if (stuckAtStart) break;
      } else {
        // 目标行已在 [firstIndex, lastIndex] 区间内,微调到其估算偏移等待挂载。
        nextOffset =
            (listStart + firstOffset + (location.index - firstIndex) * avgHeight)
                .clamp(minExtent, maxExtent);
        lastMaxExtent = maxExtent;
      }

      controller.jumpTo(nextOffset);
      await WidgetsBinding.instance.endOfFrame;
    }

    if (!mounted ||
        !_writingCurrent ||
        generation != _windowGeneration ||
        !controller.hasClients) {
      return;
    }
    if (await alignIfMounted()) return;
    // 有界定位未能构建目标行时回退到初始位置,避免静默停留在错误尾部。
    final ScrollPosition position = controller.position;
    controller.jumpTo(
      initialOffset.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
  }

  Future<void> _reportPost(PostPayload post) async {
    await _reportTarget(targetType: 'post', targetId: post.id);
  }

  Future<void> _reportTarget({
    required String targetType,
    required int targetId,
  }) => showContentReport(context, targetType: targetType, targetId: targetId);

  /// 楼层平铺:除主帖外全部楼层线性展示;排序由评论胶囊决定——
  /// 正序按 postNo 升序,倒序降序,只看楼主仅保留话题作者的楼层。
  /// replyToPostId 仅用于引用块、通知路由与回答标记,不再用于分组嵌套。
  List<PostPayload> _visiblePosts({PostPayload? mainPost}) {
    final int authorId = _sort == CommentSort.onlyOp
        ? _page.valueOrNull?.topic.author.id ?? 0
        : 0;
    final List<PostPayload> replyPosts =
        <PostPayload>[
          for (final PostPayload post in _posts)
            if (post.id != mainPost?.id)
              if (_sort != CommentSort.onlyOp ||
                  (post.author.publicUid != null
                      ? post.author.publicUid ==
                            _page.valueOrNull?.topic.author.publicUid
                      : authorId > 0 && post.author.id == authorId))
                post,
        ]..sort(
          (PostPayload a, PostPayload b) => _sort == CommentSort.desc
              ? b.postNo.compareTo(a.postNo)
              : a.postNo.compareTo(b.postNo),
        );
    return replyPosts;
  }

  /// 引用块显隐与 web showReplyReference 对齐:回复主帖不显示引用块;
  /// 主帖不在已加载窗口时(深链/离线缓存)用 replyTargets.postNo 判定首楼目标。
  bool _showReplyQuote(PostPayload post, PostPayload? mainPost) {
    final int? targetId = post.replyToPostId;
    if (targetId == null || targetId == 0) return false;
    if (mainPost != null) return targetId != mainPost.id;
    final ReplyTargetPayload? target = _replyTargets[targetId];
    if (target == null) return true;
    return target.postNo != 1;
  }

  Future<void> _goBack() async {
    if (_replyStickerOpen) {
      _hideReplyAccessory();
      return;
    }
    if (_replying || _leavingReply) return;
    _leavingReply = true;
    try {
      final saved = await _saveReplyDraft();
      if (!mounted || !_writingCurrent) return;
      if (!saved) {
        if (!_replySaveFailed) return;
        final l10n = AppLocalizations.of(context);
        final discard = await showGfAlertDialog<bool>(
          context,
          builder: (context) => GfAlertDialog(
            title: GfText(l10n.draftLocalSaveFailed),
            content: GfText(l10n.draftReplyLeaveUnsaved),
            actions: [
              GfDialogAction(
                onPressed: () => Navigator.pop(context, false),
                child: GfText(l10n.publishContinue),
              ),
              GfDialogAction(
                destructive: true,
                onPressed: () => Navigator.pop(context, true),
                child: GfText(l10n.publishDiscard),
              ),
            ],
          ),
        );
        if (discard != true || !mounted || !_writingCurrent) return;
        // Leave the last successfully stored copy intact. Never report the
        // current failed revision as saved or retry its write during disposal.
        _replyAutosave?.cancel();
        _discardReplyOnLeave = true;
        _replyDraftGeneration++;
      }
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_writingCurrent) return;
        if (widget.onBackOverride != null) {
          widget.onBackOverride!();
          return;
        }
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/');
        }
      });
    } finally {
      _leavingReply = false;
    }
  }

  /// 会话世代失配的那一帧先展示加载态,恢复在帧后执行。
  void _scheduleSessionRecovery(int epoch) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || epoch == _writingEpoch) return;
      _adoptSessionEpoch(epoch);
    });
  }

  /// 页面存活期间会话世代推进(登录入口、401、账号切换):旧会话的页面
  /// 数据、互动状态与未提交回复都属于上一账号,先全部丢弃再按新世代重载,
  /// 保证不渲染也不写回上一账号的数据。
  void _adoptSessionEpoch(int epoch) {
    if (!mounted || epoch == _writingEpoch) return;
    final int floor = _currentFloor;
    _replyAutosave?.cancel();
    _replyDraftGeneration++;
    _restoringReply = true;
    _replyController.clear();
    _replyImageUrl = null;
    _replyToPostId = 0;
    _replyTargetName = null;
    _replyMentionPrefix = null;
    _replyIdentity = 'member';
    _restoringReply = false;
    _replyRevision = _replySavedRevision = 0;
    _replySaveStatus = '';
    _replySaveFailed = false;
    _discardReplyOnLeave = false;
    _mentionSession.close();
    _writingEpoch = epoch;
    _replyOwner = _resolveReplyOwner();
    _viewerAuthenticated = false;
    _viewerId = 0;
    _liked = false;
    _bookmarked = false;
    _watched = false;
    _reposted = false;
    _reposting = false;
    _likeCount = 0;
    _repostCount = 0;
    _loadingMore = false;
    _jumping = false;
    _opScanning = false;
    _sort = CommentSort.asc;
    setState(() {
      _page = const AsyncValue.loading();
      _posts.clear();
      _replyTargets.clear();
      _expandedThreadIds.clear();
      _composerOpen = false;
      _replyAccessory = GfInputAccessory.none;
      _railOpen = false;
    });
    _load(postNo: floor > 1 ? floor : null);
    unawaited(_restoreReplyDraft());
  }

  double get _mainContentHeight {
    final box = _mainContentKey.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box.size.height : 0;
  }

  bool _trackReadingPane(
    ScrollNotification notification, {
    required bool replies,
  }) {
    if (notification.depth == 0 &&
        notification is ScrollStartNotification &&
        _lastScrollWasReplies != replies) {
      setState(() => _lastScrollWasReplies = replies);
    }
    return false;
  }

  void _updatePaneLayout(bool split) {
    if (_splitView == split) return;
    final oldSplit = _splitView;
    _splitView = split;
    final list = _listScrollController;
    if (list == null || !list.hasClients) return;
    final extent = _mainContentHeight;
    final body = _bodyScrollToTop.scrollController;
    final bodyOffset = oldSplit
        ? (body != null && body.hasClients ? body.offset : 0.0)
        : math.min(list.offset, extent);
    final replyOffset = oldSplit
        ? list.offset
        : math.max(0.0, list.offset - extent);
    final readingReplies = oldSplit
        ? _lastScrollWasReplies
        : extent > 0 && list.offset >= extent;
    _lastScrollWasReplies = readingReplies;
    final generation = ++_paneLayoutGeneration;
    // Keep the active pane's relative reading offset when its content moves
    // between the combined phone list and the two independently scrolling panes.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          generation != _paneLayoutGeneration ||
          list != _listScrollController ||
          !list.hasClients) {
        return;
      }
      void restore(ScrollController? controller, double offset) {
        if (controller == null || !controller.hasClients) return;
        controller.jumpTo(
          offset.clamp(0.0, controller.position.maxScrollExtent),
        );
      }

      if (split) {
        restore(_bodyScrollToTop.scrollController, bodyOffset);
        restore(list, replyOffset);
      } else {
        restore(
          list,
          readingReplies ? _mainContentHeight + replyOffset : bodyOffset,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _replyController.library = ref.watch(stickerLibraryProvider);
    ref.listen<int>(
      realtimeInvalidationsProvider.select((state) => state.contentRevision),
      (_, _) {
        if (mounted) _load(silent: true);
      },
    );
    ref.listen<int>(
      cacheClearEpochProvider.select(
        (epochs) => epochs[CacheCategory.forum] ?? 0,
      ),
      (_, _) {
        _windowGeneration++;
        setState(() {
          _cacheCleared = true;
          _cacheRefreshing = false;
          _fromCache = false;
          _viewerAuthenticated = false;
          _viewerId = 0;
          _loadingMore = false;
          _hasEarlierPosts = false;
          _hasMorePosts = false;
          _beforePostNo = null;
          _afterPostNo = null;
          _jumping = false;
          _posts.clear();
          _replyTargets.clear();
          _expandedThreadIds.clear();
          _composerOpen = false;
          _page = const AsyncValue.loading();
        });
      },
    );
    final int sessionEpoch = ref.watch(offlineCacheEpochProvider);
    if (sessionEpoch != _writingEpoch) {
      _scheduleSessionRecovery(sessionEpoch);
      return const Scaffold(body: GfTopicDetailSkeleton());
    }
    if (widget.embedded) {
      return _buildReadingWindow(false);
    }
    final reserved = ref.watch(windowReservedRegionsProvider).valueOrNull;
    return LayoutBuilder(
      builder: (context, constraints) {
        final media = MediaQuery.of(context);
        final frame = reserved?.navigationFrame(
          media,
          constraints.biggest,
          topInset: media.size.height - constraints.maxHeight,
        );
        return Stack(
          children: [
            Positioned.fill(
              child: ReadingPageWindow(
                maxContentWidth: 1120,
                child: _buildReadingWindow(frame != null),
              ),
            ),
            if (frame != null)
              Positioned.fromRect(
                rect: frame,
                child: MediaQuery.removePadding(
                  context: context,
                  removeLeft: true,
                  removeRight: true,
                  removeTop: true,
                  removeBottom: true,
                  child: TopicSideActions(
                    onBack: _goBack,
                    actions: _topicActions(context, includeRepost: true),
                    currentNo: _currentFloor,
                    maxNo: _page.valueOrNull?.postStream.maxPostNo,
                    onFloorTap: _composerOpen ? null : _toggleFloorRail,
                    onOpenReply: _canReply && !_composerOpen
                        ? () => _openComposer()
                        : null,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildReadingWindow(bool sideActions) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = math.max(
          1.0,
          MediaQuery.textScalerOf(context).scale(16) / 16,
        );
        final split = constraints.maxWidth >= 840 * scale;
        _updatePaneLayout(split);
        final width = split
            ? constraints.maxWidth
            : math.min(720.0, constraints.maxWidth);
        final commentsWidth = math.min(420.0, width * .42);
        return ColoredBox(
          color: GfTheme.colorsOf(context).canvasGrouped,
          child: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: width,
              child: MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(size: Size(width, constraints.maxHeight)),
                child: Builder(
                  builder: (context) => _buildPage(
                    context,
                    split,
                    split ? width - commentsWidth : 0,
                    sideActions: sideActions,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _toggleFloorRail() {
    setState(() {
      _lastScrollWasReplies = true;
      _railOpen = !_railOpen;
    });
  }

  String _repostActionTitle(AppLocalizations l10n) =>
      '${_reposted ? l10n.topicReposted : l10n.topicRepost} · ${formatNumber(_repostCount)}';

  List<GfTopicAction> _topicActions(
    BuildContext context, {
    required bool includeRepost,
  }) {
    final colors = GfTheme.colorsOf(context);
    final l10n = AppLocalizations.of(context);
    return [
      if (_topicAvailable) ...[
        if (includeRepost)
          GfTopicAction(
            symbol: 'repeat-2',
            active: _reposted,
            acting: _reposting,
            title: _repostActionTitle(l10n),
            activeColor: colors.success,
            onTap: _openRepostSheet,
          ),
        GfTopicAction(
          symbol: _liked ? 'heart-filled' : 'heart',
          active: _liked,
          title: '${l10n.topicLike} · ${formatNumber(_likeCount)}',
          activeColor: colors.error,
          onTap: _toggleLike,
        ),
        GfTopicAction(
          symbol: _bookmarked ? 'bookmark-filled' : 'bookmark',
          active: _bookmarked,
          title: _bookmarked ? l10n.topicBookmarked : l10n.topicBookmark,
          activeColor: colors.warning,
          onTap: _toggleBookmark,
        ),
        GfTopicAction(
          symbol: _watched ? 'bell-filled' : 'bell',
          active: _watched,
          title: _watched ? l10n.topicUnwatch : l10n.topicWatch,
          activeColor: colors.primary,
          onTap: _toggleWatch,
        ),
      ],
    ];
  }

  Future<void> _showPostContextMenu(
    BuildContext anchorContext,
    PostPayload post,
  ) async {
    final bool removed = post.isAuthorDeleted || post.isModeratorRemoved;
    final bool available = _topicAvailable && !removed && !post.isHidden;
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String copyLabel = MaterialLocalizations.of(context).copyButtonLabel;
    final List<GfContextMenuAction<String>> actions =
        <GfContextMenuAction<String>>[
          if (_canReply && available)
            GfContextMenuAction<String>(
              value: 'reply',
              label: l10n.topicReply,
              symbol: 'message-circle',
            ),
          if (_canReply && available && post.content.trim().isNotEmpty)
            GfContextMenuAction<String>(
              value: 'quote',
              label: l10n.publishToolQuote,
              symbol: 'quote',
            ),
          if (!removed && post.content.trim().isNotEmpty)
            GfContextMenuAction<String>(
              value: 'copy',
              label: copyLabel,
              symbol: 'copy',
            ),
          if (!_fromCache && available)
            GfContextMenuAction<String>(
              value: 'bookmark',
              label: post.isBookmarked
                  ? l10n.topicBookmarked
                  : l10n.topicBookmark,
              symbol: post.isBookmarked ? 'bookmark-filled' : 'bookmark',
            ),
          if (available)
            GfContextMenuAction<String>(
              value: 'share',
              label: l10n.topicShare,
              symbol: 'share-2',
            ),
          if (!_fromCache && available && !post.isOwnPost)
            GfContextMenuAction<String>(
              value: 'report',
              label: l10n.topicReport,
              symbol: 'flag',
              destructive: true,
            ),
        ];
    if (actions.isEmpty) return;
    if (GfGlassSurface.usesFluidMotion(context)) {
      unawaited(HapticFeedback.mediumImpact());
    }
    final String? chosen = await showGfContextMenu<String>(
      context,
      anchorContext: anchorContext,
      layout: GfContextMenuLayout.grid,
      actions: actions,
    );
    if (!mounted || chosen == null) return;
    switch (chosen) {
      case 'reply':
        _openComposer(replyTo: post);
      case 'quote':
        final String snippet = post.content
            .trim()
            .split('\n')
            .first
            .trim();
        final String trimmed = snippet.length > 120
            ? '${snippet.substring(0, 120)}…'
            : snippet;
        _openComposer(replyTo: post);
        if (trimmed.isNotEmpty) {
          final String current = _replyController.text;
          final String quoteLine = '> $trimmed\n\n';
          if (!current.contains(quoteLine)) {
            final String next = current.isEmpty
                ? quoteLine
                : '$current\n$quoteLine';
            _replyController.value = TextEditingValue(
              text: next,
              selection: TextSelection.collapsed(offset: next.length),
            );
          }
        }
      case 'copy':
        await Clipboard.setData(ClipboardData(text: post.content));
        if (mounted) showGfToast(context, l10n.messageCopied);
      case 'bookmark':
        final int epoch = ref.read(offlineCacheEpochProvider);
        try {
          final bool next = !post.isBookmarked;
          await ref
              .read(postRepositoryProvider)
              .bookmarkPost(postId: post.id, action: post.isBookmarked ? 2 : 1);
          if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
          _patchPost(post.copyWith(isBookmarked: next));
        } catch (error) {
          if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
            showGfToast(context, resolveErrorMessage(l10n, error), error: true);
          }
        }
      case 'share':
        final Uri url = Uri.parse(ref.read(apiClientProvider).baseUrl).replace(
          path: '/p/post/${post.topicId}/${post.postNo}',
          query: null,
          fragment: null,
        );
        final RenderBox? box = anchorContext.mounted
            ? anchorContext.findRenderObject() as RenderBox?
            : null;
        try {
          await SharePlus.instance.share(
            ShareParams(
              text: url.toString(),
              sharePositionOrigin: box == null
                  ? null
                  : box.localToGlobal(Offset.zero) & box.size,
            ),
          );
        } catch (error) {
          if (mounted) {
            showGfToast(context, resolveErrorMessage(l10n, error), error: true);
          }
        }
      case 'report':
        _reportPost(post);
    }
  }

  Widget _buildPage(
    BuildContext context,
    bool split,
    double commentsLeft, {
    required bool sideActions,
  }) {
    final GfColors colors = GfTheme.colorsOf(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final CommentViewMode viewMode = ref.watch(commentViewModeProvider);
    final bool keyboardCrunch = FoldableLayoutMetrics.of(
      context,
    ).isLandscapeKeyboardCrunch(context);

    // 无标题瞬间（标题为空串）不显示空标题，回退到通用的「话题」标签。
    final String topicTitle = _page.valueOrNull?.topic.title.trim() ?? '';
    final String appBarTitle = _showHeaderTitle && topicTitle.isNotEmpty
        ? topicTitle
        : l10n.topicTitle;
    final bool showLeadingBack =
        !sideActions && (!widget.embedded || widget.onBackOverride != null);
    final scaffold = Scaffold(
      // The reply accessory slot consumes the keyboard inset itself.
      resizeToAvoidBottomInset: false,
      appBar: GfAppBar(
        style: GfAppBarStyle.floatingGlass,
        automaticallyImplyLeading: false,
        leading: showLeadingBack
            ? GfGlassIconButton.regular(
                symbol: 'chevron-left',
                tooltip: l10n.commonBack,
                size: 44,
                onPressed: _goBack,
              )
            : null,
        title: GfText(
          appBarTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (widget.embedded && widget.onExpandFullScreen != null)
            GfGlassIconButton.regular(
              key: const ValueKey<String>('topic-expand-fullscreen'),
              symbol: 'maximize',
              tooltip: l10n.myCourseReviewOpen,
              size: 40,
              onPressed: widget.onExpandFullScreen,
            ),
          if (!sideActions && _topicAvailable)
            GfGlassIconButton.regular(
              key: const Key('topic-repost-action'),
              symbol: 'repeat-2',
              tooltip: _repostActionTitle(l10n),
              size: 40,
              onPressed: _reposting ? null : _openRepostSheet,
            ),
          if (!_fromCache && _page.valueOrNull != null)
            TopicActions(
              props: _page.valueOrNull!,
              firstPost: _mainPost(_posts),
              onChanged: () => _load(silent: true, postNo: _currentFloor),
            ),
        ],
      ),
      body: NotificationListener<ScrollNotification>(
        onNotification: _updateHeaderTitle,
        child: _page.when(
          loading: () => _cacheCleared
              ? CacheSnapshotHint(cleared: true, onRetry: _load)
              : const GfTopicDetailSkeleton(),
          error: (e, _) => GfErrorRetry(
            message: resolveErrorMessage(l10n, e),
            onRetry: _load,
          ),
          data: (props) {
            final PostPayload? mainPost = _mainPost(_posts);
            final List<PostPayload> replyPosts = _visiblePosts(
              mainPost: mainPost,
            );
            final List<_CommentTreeRow> treeRows =
                viewMode == CommentViewMode.tree && replyPosts.isNotEmpty
                ? _buildTreeRows(
                    buildCommentThreads(
                      replyPosts,
                      mainPostId: mainPost?.id,
                      replyTargets: _replyTargets,
                      sortDescending: _sort == CommentSort.desc,
                    ),
                  )
                : const <_CommentTreeRow>[];

            final mainContent = Column(
              key: _mainContentKey,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_fromCache)
                  CacheSnapshotHint(
                    savedAt: _snapshotTime,
                    refreshing: _cacheRefreshing,
                    onRetry: () => _load(silent: true),
                  ),
                Builder(
                  builder: (headerContext) => _TopicHeader(
                    titleKey: _titleKey,
                    topic: props.topic,
                  repostCount: _repostCount,
                    mainPost: mainPost,
                    mainPostUnavailable: _mainPostUnavailable,
                    isOwnTopic: props.permissions.isOwnTopic,
                    onLongPress: mainPost == null
                        ? null
                        : () => _showPostContextMenu(headerContext, mainPost),
                  ),
                ),
                if (_topicAvailable)
                  AgentReplySetting(
                    topicId: props.topic.id,
                    disabled: props.topic.agentRepliesDisabled,
                    canManage: props.permissions.canManageAgentReplies,
                    onChanged: () => _load(silent: true, postNo: _currentFloor),
                  ),
                if (!split)
                  SizedBox(
                    height: 8,
                    width: double.infinity,
                    child: ColoredBox(color: colors.surfaceBand),
                  ),
              ],
            );
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  key: const Key('topic-replies-pane'),
                  left: commentsLeft,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (notification) =>
                        _trackReadingPane(notification, replies: true),
                    child: GfScrollToTop(
                      semanticLabel: l10n.commonBackToTop,
                      showButton: false,
                      controller: _scrollToTop,
                      threshold: 360,
                      bottomInset: 84,
                      builder: (context, scrollController) {
                        _listScrollController = scrollController;
                        return AppRefreshIndicator(
                          // 正序从已加载的最早一楼重建窗口:_currentFloor 会被
                          // 尾窗改写成最后一楼,拿它作锚点只能取到锚点之后的
                          // 楼层。倒序仍取最新尾窗;锚点 ≤1 落回默认首窗。
                          onRefresh: () =>
                              _load(silent: true, postNo: _firstReplyPostNo),
                          child: CustomScrollView(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            controller: scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: <Widget>[
                              if (!split)
                                SliverToBoxAdapter(child: mainContent),
                              SliverToBoxAdapter(
                                child: SizedBox(
                                  key: _discussionKey,
                                  child: _ReplySectionHeader(
                                    count: props.topic.replyCount,
                                    sort: _sort,
                                    onSortChanged: _setCommentSort,
                                  ),
                                ),
                              ),
                              if (_sort == CommentSort.desc
                                  ? (_hasMorePosts || _latestLoadFailed)
                                  : _hasEarlierPosts)
                                SliverToBoxAdapter(
                                  child: TextButton(
                                    onPressed: _loadingMore
                                        ? null
                                        : _latestLoadFailed &&
                                              _sort == CommentSort.desc
                                        ? _retryLatestReplies
                                        : () => _loadMore(earlier: true),
                                    child: GfText(
                                      _sort == CommentSort.desc
                                          ? l10n.topicLaterReplies
                                          : l10n.topicEarlierReplies,
                                    ),
                                  ),
                                ),
                              if (replyPosts.isEmpty)
                                SliverToBoxAdapter(
                                  child: GfEmpty(
                                    symbol: 'message-circle',
                                    message: _sort == CommentSort.onlyOp
                                        ? (_hasEarlierPosts || _hasMorePosts
                                              ? l10n.topicOpRepliesPending
                                              : l10n.topicOpRepliesEmpty)
                                        : l10n.topicReplies(0),
                                    description: l10n.topicReplyHint,
                                  ),
                                )
                              else if (viewMode == CommentViewMode.tree)
                                SliverList.builder(
                                  key: _replyListSliverKey,
                                  itemCount: treeRows.length,
                                  itemBuilder:
                                      (BuildContext context, int index) {
                                        final _CommentTreeRow row =
                                            treeRows[index];
                                        return switch (row) {
                                          _TreeRootRow(:final thread) =>
                                            RepaintBoundary(
                                              key: thread.root.id == _revealPostId
                                                  ? _revealPostKey
                                                  : ValueKey<int>(
                                                      thread.root.id,
                                                    ),
                                              child: Column(
                                                children: <Widget>[
                                                  Builder(
                                                    builder: (tileContext) =>
                                                        TreeRootCommentTile(
                                                          thread: thread,
                                                          topicTitle:
                                                              topicTitle,
                                                          topicAvailable:
                                                              _topicAvailable,
                                                          isOp:
                                                              isTopicAuthorPost(
                                                                thread.root,
                                                                props.topic,
                                                              ),
                                                          hasChildren: thread
                                                              .children
                                                              .isNotEmpty,
                                                          readOnly: _fromCache,
                                                          onReply: _canReply
                                                              ? () =>
                                                                    _openComposer(
                                                                      replyTo:
                                                                          thread
                                                                              .root,
                                                                    )
                                                              : null,
                                                          onReport: () =>
                                                              _reportPost(
                                                                thread.root,
                                                              ),
                                                          onPostPatched:
                                                              _patchPost,
                                                          onChanged: () =>
                                                              _load(
                                                                silent: true,
                                                                postNo:
                                                                    _currentFloor,
                                                              ),
                                                          onLongPress: () =>
                                                              _showPostContextMenu(
                                                                tileContext,
                                                                thread.root,
                                                              ),
                                                        ),
                                                  ),
                                                  if (row.showDividerAfter)
                                                    GfDivider(
                                                      inset:
                                                          kCommentTreeContentInset,
                                                      color: colors.separator,
                                                    ),
                                                ],
                                              ),
                                            ),
                                          _TreeChildRow(:final child) =>
                                            RepaintBoundary(
                                              key: child.post.id == _revealPostId
                                                  ? _revealPostKey
                                                  : ValueKey<int>(
                                                      child.post.id,
                                                    ),
                                              child: Column(
                                                children: <Widget>[
                                                  Builder(
                                                    builder: (tileContext) =>
                                                        TreeChildCommentTile(
                                                          child: child,
                                                          topicTitle:
                                                              topicTitle,
                                                          topicAvailable:
                                                              _topicAvailable,
                                                          isOp:
                                                              isTopicAuthorPost(
                                                                child.post,
                                                                props.topic,
                                                              ),
                                                          readOnly: _fromCache,
                                                          onReply: _canReply
                                                              ? () =>
                                                                    _openComposer(
                                                                      replyTo:
                                                                          child
                                                                              .post,
                                                                    )
                                                              : null,
                                                          onReport: () =>
                                                              _reportPost(
                                                                child.post,
                                                              ),
                                                          onPostPatched:
                                                              _patchPost,
                                                          onChanged: () =>
                                                              _load(
                                                                silent: true,
                                                                postNo:
                                                                    _currentFloor,
                                                              ),
                                                          onLongPress: () =>
                                                              _showPostContextMenu(
                                                                tileContext,
                                                                child.post,
                                                              ),
                                                        ),
                                                  ),
                                                  if (row.showDividerAfter)
                                                    GfDivider(
                                                      inset:
                                                          kCommentTreeContentInset,
                                                      color: colors.separator,
                                                    ),
                                                ],
                                              ),
                                            ),
                                          _TreeToggleRow(
                                            :final rootPostId,
                                            :final expanded,
                                            :final hiddenCount,
                                          ) =>
                                            Column(
                                              key: ValueKey<String>(
                                                'thread-toggle-row-$rootPostId',
                                              ),
                                              children: <Widget>[
                                                ThreadExpandToggle(
                                                  rootPostId: rootPostId,
                                                  expanded: expanded,
                                                  hiddenCount: hiddenCount,
                                                  onToggle: () =>
                                                      _toggleThreadExpanded(
                                                        rootPostId,
                                                      ),
                                                ),
                                                if (row.showDividerAfter)
                                                  GfDivider(
                                                    inset:
                                                        kCommentTreeContentInset,
                                                    color: colors.separator,
                                                  ),
                                              ],
                                            ),
                                        };
                                      },
                                )
                              else
                                SliverList.builder(
                                  key: _replyListSliverKey,
                                  itemCount: replyPosts.length,
                                  itemBuilder:
                                      (BuildContext context, int index) {
                                        final PostPayload post =
                                            replyPosts[index];
                                        return RepaintBoundary(
                                          // 新回复用可定位的锚点 key,便于滚入视野。
                                          key: post.id == _revealPostId
                                              ? _revealPostKey
                                              : ValueKey<int>(post.id),
                                          child: Column(
                                            children: <Widget>[
                                              Builder(
                                                builder: (tileContext) =>
                                                    _PostCard(
                                                      post: post,
                                                      topicTitle: topicTitle,
                                                      topicAvailable:
                                                          _topicAvailable,
                                                      readOnly: _fromCache,
                                                      showReplyQuote:
                                                          _showReplyQuote(
                                                            post,
                                                            mainPost,
                                                          ),
                                                      quoteTarget:
                                                          _replyTargets[post
                                                              .replyToPostId],
                                                      onReply: _canReply
                                                          ? () => _openComposer(
                                                              replyTo: post,
                                                            )
                                                          : null,
                                                      onReport: () =>
                                                          _reportPost(post),
                                                      onPostPatched: _patchPost,
                                                      onChanged: () => _load(
                                                        silent: true,
                                                        postNo: _currentFloor,
                                                      ),
                                                      onLongPress: () =>
                                                          _showPostContextMenu(
                                                            tileContext,
                                                            post,
                                                          ),
                                                    ),
                                              ),
                                              if (index < replyPosts.length - 1)
                                                GfDivider(
                                                  inset: 16,
                                                  color: colors.separator,
                                                ),
                                            ],
                                          ),
                                        );
                                      },
                                ),
                              SliverToBoxAdapter(
                                child: GfListFooter(
                                  progressKey: (_sort, _posts.length),
                                  // Sparse author-only scans retain their five-window budget.
                                  autoLoad:
                                      !_opScanning &&
                                      (_sort != CommentSort.onlyOp ||
                                          _hasOpReply()),
                                  loading: _loadingMore,
                                  hasMore: _sort == CommentSort.desc
                                      ? _hasEarlierPosts
                                      : _hasMorePosts,
                                  onLoadMore: () async {
                                    await _loadMore();
                                    if (_sort == CommentSort.onlyOp) {
                                      await _scanForOpReplies();
                                    }
                                  },
                                ),
                              ),
                              const SliverToBoxAdapter(
                                child: _ReplyDockClearance(),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Positioned(
                  key: const Key('topic-composer-pane'),
                  left: commentsLeft + (_composerOpen ? 0 : 12),
                  right: _composerOpen ? 0 : 12,
                  bottom: _composerOpen ? 0 : 12,
                  // The open composer spans the body; its accessory slot owns
                  // the bottom edge, keyboard inset and safe area included.
                  top: _composerOpen ? 0 : null,
                  child: LayoutBuilder(
                    builder: (context, box) => SafeArea(
                      top: false,
                      bottom: !_composerOpen,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            if (_composerOpen && !_replyStickerOpen)
                              Flexible(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 560,
                                  ),
                                  child: ListenableBuilder(
                                    listenable: _mentionSession,
                                    builder: (context, _) =>
                                        MentionCandidatesPanel(
                                          session: _mentionSession,
                                          messages: MentionPanelMessages(
                                            listboxLabel:
                                                l10n.mentionListboxLabel,
                                            loading: l10n.mentionLoading,
                                            noResults: l10n.mentionNoResults,
                                            searchFailed:
                                                l10n.mentionSearchFailed,
                                            keepTyping: l10n.mentionKeepTyping,
                                            tagReplyTarget:
                                                l10n.mentionTagReplyTarget,
                                            tagTopicAuthor:
                                                l10n.mentionTagTopicAuthor,
                                            tagParticipant:
                                                l10n.mentionTagParticipant,
                                            agentLabel: l10n.mentionAgentLabel,
                                          ),
                                          onSelect: _selectMentionCandidate,
                                        ),
                                  ),
                                ),
                              ),
                            _composerOpen
                                ? Flexible(
                                    key: const Key('topic-reply-composer'),
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 560,
                                      ),
                                      child: ValueListenableBuilder<TextEditingValue>(
                                        valueListenable: _replyController,
                                        builder: (context, value, _) {
                                          return GfPostComposer(
                                            leading: IdentityPicker(
                                              value: _replyIdentity,
                                              disabled: _replying,
                                              compact: true,
                                              onMenuChanged:
                                                  _onReplyIdentityMenuChanged,
                                              onChanged: (v) {
                                                setState(() {
                                                  _replyIdentity = v;
                                                  _replyRevision++;
                                                });
                                                unawaited(_saveReplyDraft());
                                              },
                                            ),
                                            hideKeyboardLabel:
                                                l10n.commonHideKeyboard,
                                            hidePanelLabel: StickerStrings(
                                              context,
                                            ).hidePanel,
                                            onHideAccessory:
                                                _hideReplyAccessory,
                                            onCollapse: _closeComposer,
                                            collapseLabel: l10n.draftCollapse,
                                            controller: _replyController,
                                            focusNode: _replyFocus,
                                            targetName: _replyTargetDisplayName(
                                              context,
                                            ),
                                            targetLabel:
                                                _replyTargetName == null
                                                ? null
                                                : l10n.topicReplyTarget(
                                                    _replyTargetDisplayName(
                                                      context,
                                                    )!,
                                                  ),
                                            onCloseTarget: () {
                                              _clearReplyTarget();
                                              setState(() {});
                                            },
                                            onPickImage: _pickReplyImage,
                                            onPickSticker: _pickReplySticker,
                                            stickerOpen: _replyStickerOpen,
                                            compactEditor:
                                                (_replyStickerOpen &&
                                                    _replyEditorCompact) ||
                                                keyboardCrunch,
                                            stickerTooltip: _replyStickerOpen
                                                ? StickerStrings(
                                                    context,
                                                  ).keyboard
                                                : StickerStrings(context).title,
                                            preview: StickerSuggestionBar.text(
                                              controller: _replyController,
                                            ),
                                            imageTooltip: l10n.publishToolImage,
                                            imageUrl: _replyImageUrl == null
                                                ? null
                                                : resolveApiAssetUrl(
                                                    _replyImageUrl!,
                                                  ),
                                            onRemoveImage: _removeReplyImage,
                                            removeImageTooltip:
                                                l10n.publishRemoveImage,
                                            uploading: _uploadingReplyImage,
                                            publishing: _replying,
                                            canPublish: value.text
                                                .trim()
                                                .isNotEmpty,
                                            publishLabel: l10n.commonSend,
                                            hintText: l10n.topicReplyHint,
                                            onPublish: _submitReply,
                                            status: _replySaveStatus.isEmpty
                                                ? null
                                                : _ReplySaveStatus(
                                                    text: _replySaveStatus,
                                                    failed: _replySaveFailed,
                                                    retryLabel:
                                                        l10n.commonRetry,
                                                    onRetry: _saveReplyDraft,
                                                  ),
                                            toolbar:
                                                _replyCaptcha == null &&
                                                    _replyWriteFailure
                                                            ?.messageCode !=
                                                        'permission.emailRequired'
                                                ? null
                                                : Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      EmailVerificationRecovery(
                                                        compact: true,
                                                        error:
                                                            _replyWriteFailure,
                                                        preserveDraft:
                                                            _saveReplyDraft,
                                                      ),
                                                      if (_replyCaptcha != null)
                                                        Column(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                if (_showReplyCaptchaExplanation)
                                                                  Padding(
                                                                    padding:
                                                                        const EdgeInsets.only(
                                                                          bottom:
                                                                              8,
                                                                        ),
                                                                    child: GfText(
                                                                      l10n.publishCaptchaExplanation,
                                                                      style:
                                                                          GfTheme.typographyOf(
                                                                        context,
                                                                          ).caption.copyWith(
                                                                            color: GfTheme.colorsOf(
                                                                              context,
                                                                            ).textSecondary,
                                                                          ),
                                                                    ),
                                                                  ),
                                                                Row(
                                                                  children: [
                                                                    InkWell(
                                                                      onTap:
                                                                          _replyCaptchaLoading
                                                                          ? null
                                                                          : _loadReplyCaptcha,
                                                                      child: GfCaptchaImage(
                                                                        imageData:
                                                                            _replyCaptcha!.captchaImg,
                                                                        width:
                                                                            80,
                                                                        height:
                                                                            42,
                                                                        fit: BoxFit
                                                                            .contain,
                                                                      ),
                                                                    ),
                                                                    const SizedBox(
                                                                      width: 8,
                                                                    ),
                                                                    Expanded(
                                                                      child: GfInput(
                                                                        key: const Key(
                                                                          'reply-captcha',
                                                                        ),
                                                                        controller:
                                                                            _replyCaptchaCode,
                                                                        labelText:
                                                                            l10n.authCaptcha,
                                                                        textCapitalization:
                                                                            TextCapitalization.characters,
                                                                      ),
                                                                    ),
                                                                    IconButton(
                                                                      tooltip: l10n
                                                                          .commonRefresh,
                                                                      onPressed:
                                                                          _replyCaptchaLoading
                                                                          ? null
                                                                          : _loadReplyCaptcha,
                                                                      icon: const GfSymbol(
                                                                        'refresh-cw',
                                                                      ),
                                                                    ),
                                                                  ],
                                                                ),
                                                              ],
                                                            ),
                                                          ],
                                                        ),
                                                    ],
                                                  ),
                                          );
                                        },
                                      ),
                                    ),
                                  )
                                : sideActions
                                ? (_canReply
                                      ? ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 560,
                                          ),
                                          child: GfFloatingComposer(
                                            key: const Key(
                                              'topic-side-floating-composer',
                                            ),
                                            controller: _replyController,
                                            hintText: l10n.topicReplyHint,
                                            clearOnSend: false,
                                            horizontalPadding: 0,
                                            leadingSymbol: 'plus',
                                            leadingTooltip: l10n.topicReply,
                                            onLeadingAction: () =>
                                                _openComposer(),
                                            sendTooltip: l10n.commonSend,
                                            onSend: (_) => _submitReply(),
                                            onSecondaryTrailingAction: () =>
                                                _openComposer(),
                                            secondaryTrailingSymbol:
                                                'comment-plus',
                                            secondaryTrailingTooltip:
                                                l10n.topicReply,
                                            onChanged: (_) => _replyChanged(),
                                          ),
                                        )
                                      : const SizedBox.shrink())
                                : GfFloatingControls(
                                    joinLabel: l10n.topicJoinDiscussion,
                                    actions: _topicActions(
                                      context,
                                      includeRepost: false,
                                    ),
                                    onOpenReply: _canReply
                                        ? () => _openComposer()
                                        : null,
                                    currentNo: _currentFloor,
                                    maxNo: props.postStream.maxPostNo,
                                    onFloorTap: _toggleFloorRail,
                                  ),
                            if (_composerOpen)
                              GfInputAccessorySlot(
                                accessory: _replyAccessory,
                                panelFocusNode: _replyPanelFocus,
                                availableHeight: box.maxHeight,
                                minPanelHeight: StickerPicker.comfortableHeight,
                                panelBuilder: (_) => StickerPicker(
                                  onInsert: _insertReplySticker,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (_jumping)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(),
                  ),
                if (_railOpen && !_composerOpen)
                  Positioned(
                    left: commentsLeft + 16,
                    right: 16,
                    bottom: sideActions ? 12 : 76,
                    child: SafeArea(
                      top: false,
                      child: GfGlassSurface.regular(
                        shape: GfGlassShape.superellipse,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(20),
                        ),
                        elevation: true,
                        padding: const EdgeInsets.all(8),
                        child: GfPostPositionRail(
                          current: _currentFloor,
                          max: props.postStream.maxPostNo,
                          startLabel: l10n.topicEarliest,
                          endLabel: l10n.topicLatest,
                          onSelect: _jumpToFloor,
                          onEarliest: () => _jumpToFloor(1),
                          onLatest: () =>
                              _jumpToFloor(props.postStream.maxPostNo),
                        ),
                      ),
                    ),
                  ),
                if (split)
                  Positioned(
                    key: const Key('topic-content-pane'),
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: commentsLeft - 1,
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (notification) =>
                          _trackReadingPane(notification, replies: false),
                      child: GfScrollToTop(
                        controller: _bodyScrollToTop,
                        semanticLabel: l10n.commonBackToTop,
                        showButton: false,
                        builder: (context, controller) => SingleChildScrollView(
                          key: const Key('topic-body-scroll'),
                          controller: controller,
                          padding: EdgeInsets.only(
                            bottom: 24 + MediaQuery.paddingOf(context).bottom,
                          ),
                          child: mainContent,
                        ),
                      ),
                    ),
                  ),
                if (split)
                  Positioned(
                    left: commentsLeft - 1,
                    top: 0,
                    bottom: 0,
                    width: 1,
                    child: ColoredBox(color: colors.separator),
                  ),
              ],
            );
          },
        ),
      ),
    );
    return PopScope(
      canPop:
          widget.onBackOverride == null &&
          !_replyStickerOpen &&
          (_discardReplyOnLeave || (!_replyDirty && !_replying)),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: GfStatusBarScrollToTop(
        controller: split && !_lastScrollWasReplies
            ? _bodyScrollToTop
            : _scrollToTop,
        child: scaffold,
      ),
    );
  }

  List<_CommentTreeRow> _buildTreeRows(List<CommentThread> threads) {
    final List<_CommentTreeRow> rows = <_CommentTreeRow>[];
    for (int t = 0; t < threads.length; t++) {
      final CommentThread thread = threads[t];
      final bool isLastThread = t == threads.length - 1;
      final int totalChildren = thread.children.length;
      final bool hasToggle = totalChildren > _defaultVisibleChildren;
      final bool expanded = _expandedThreadIds.contains(thread.root.id);
      final int visibleChildren = hasToggle && !expanded
          ? _defaultVisibleChildren
          : totalChildren;

      rows.add(
        _TreeRootRow(
          thread: thread,
          showDividerAfter: !isLastThread && visibleChildren == 0 && !hasToggle,
        ),
      );
      for (int c = 0; c < visibleChildren; c++) {
        final bool isLastVisibleChild = c == visibleChildren - 1;
        rows.add(
          _TreeChildRow(
            child: thread.children[c],
            showDividerAfter: !isLastThread && isLastVisibleChild && !hasToggle,
          ),
        );
      }
      if (hasToggle) {
        rows.add(
          _TreeToggleRow(
            rootPostId: thread.root.id,
            expanded: expanded,
            hiddenCount: totalChildren - _defaultVisibleChildren,
            showDividerAfter: !isLastThread,
          ),
        );
      }
    }
    return rows;
  }

  void _toggleThreadExpanded(int rootPostId) {
    setState(() {
      if (!_expandedThreadIds.remove(rootPostId)) {
        _expandedThreadIds.add(rootPostId);
      }
    });
  }

  PostPayload? _mainPost(List<PostPayload> posts) {
    for (final PostPayload post in posts) {
      if (post.postNo == 1) return post;
    }
    return null;
  }

  int? get _firstReplyPostNo {
    if (_sort != CommentSort.asc) return null;
    int? first;
    for (final PostPayload post in _posts) {
      if (_mainPostLoadedSeparately && post.postNo <= 1) continue;
      if (first == null || post.postNo < first) first = post.postNo;
    }
    return first;
  }
}

class _TopicHeader extends StatelessWidget {
  const _TopicHeader({
    required this.titleKey,
    required this.topic,
    required this.repostCount,
    required this.mainPost,
    required this.mainPostUnavailable,
    required this.isOwnTopic,
    this.onLongPress,
  });

  final Key titleKey;
  final TopicDetailPayload topic;
  final int repostCount;
  final PostPayload? mainPost;
  final bool mainPostUnavailable;
  final bool isOwnTopic;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String authorName = privateDisplayName(
      context,
      topic.author.id,
      topic.author.username,
      topic.author.nickname,
    );
    final available = !topic.authorDeleted && !topic.moderatorRemoved;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // 待审话题（issue #975）：只有作者与审核员能打开，说明谁能看到、何时公开。
          if (topic.processStatus == 2) ...<Widget>[
            _PendingReviewNotice(
              key: const Key('topic-pending-review'),
              text: isOwnTopic
                  ? l10n.topicPendingReviewBanner
                  : l10n.topicPendingReviewBannerModerator,
            ),
            const SizedBox(height: 12),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              InkWell(
                onTap: topic.author.publicUid != null
                    ? () => context.push('/a/${topic.author.publicUid}')
                    : topic.author.id > 0
                    ? () => showUserProfilePreview(
                        context,
                        userId: topic.author.id,
                        username: topic.author.username,
                        nickname: topic.author.nickname,
                        avatarUrl: topic.author.avatarUrl,
                        wornBadge: topic.author.wornBadge,
                      )
                    : null,
                borderRadius: BorderRadius.circular(GfRadius.full),
                child: GfAvatar(
                  frameColors: topic.author.publicUid != null
                      ? const <Color>[]
                      : decorationColors(
                          context,
                          topic.author.decoration?.avatarFrame,
                        ),
                  frameAssetUrl: topic.author.publicUid != null
                      ? ''
                      : decorationFrameAssetUrl(
                          topic.author.decoration?.avatarFrame,
                        ),
                  frameScale:
                      topic.author.decoration?.avatarFrame?.assetScale ?? 1.25,
                  src: resolveApiAssetUrl(topic.author.avatarUrl),
                  size: 40,
                  badge: topic.author.wornBadge == null
                      ? null
                      : UserWornBadge(topic.author.wornBadge!, avatarSize: 40),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    InkWell(
                      onTap: topic.author.publicUid != null
                          ? () => context.push('/a/${topic.author.publicUid}')
                          : topic.author.id > 0
                          ? () => context.push('/u/${topic.author.id}')
                          : null,
                      child: GfDecoratedName(
                        authorName,
                        colors: topic.author.publicUid != null
                            ? const []
                            : decorationColors(
                                context,
                                topic.author.decoration?.nicknameStyle,
                              ),
                        style: GfTheme.typographyOf(context).bodyStrong
                            .copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              height: 1.33,
                              color: colors.textPrimary,
                            ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    GfText(
                      '${topic.author.publicUid != null ? (isOwnTopic ? l10n.anonymousTagOwn : l10n.anonymousTag) : '@${topic.author.username}'} · ${timeAgo(topic.createdAt, l10n: l10n)}',
                      style: GfTheme.typographyOf(context).caption.copyWith(
                        fontSize: 12.5,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (topic.categories.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final CategoryBriefPayload category in topic.categories)
                  GfChip(
                    label: category.name,
                    color: colorFromHex(category.color),
                  ),
              ],
            ),
          ],
          // 无标题瞬间不渲染详情大标题（titleKey 缺失时滚动页头检测自动跳过）。
          if (topic.title.trim().isNotEmpty) ...[
            const SizedBox(height: 14),
            GfText(
              topic.title,
              key: titleKey,
              style: GfTheme.typographyOf(context).title1.copyWith(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                height: 1.32,
                letterSpacing: -0.3,
                color: colors.textPrimary,
              ),
            ),
          ],
          if (available &&
              topic.contentType != 3 &&
              topic.contentType != 0 &&
              topic.images?.isNotEmpty == true) ...[
            const SizedBox(height: 16),
            GfMediaCarousel(
              images: topic.images!.map(resolveApiAssetUrl).toList(),
              onSaveImage: (String url) => saveImageFromUrl(context, url),
              saveImageLabel: l10n.imageSave,
              onShareImage: (String url) => shareImageFromUrl(context, url),
              shareImageLabel: l10n.topicShare,
            ),
          ],
          if (!available) ...<Widget>[
            const SizedBox(height: 16),
            GfText(l10n.topicRemoved),
          ] else if (mainPost != null) ...<Widget>[
            const SizedBox(height: 16),
            GfMarkdownView(
              data: mainPost!.content,
              mentions: mainPost!.mentions,
              selectable: true,
            ),
          ] else if (mainPostUnavailable) ...<Widget>[
            const SizedBox(height: 12),
            GfText(l10n.commonLoadFailed, style: readingBodyStyle(context)),
          ] else if (topic.description.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            GfText(topic.description, style: readingBodyStyle(context)),
          ],
          if (available && topic.quotedTopic != null) ...<Widget>[
            const SizedBox(height: 14),
            GfQuotedTopicCard(
              data: buildQuotedTopicData(context, topic.quotedTopic!),
            ),
          ],
          const SizedBox(height: 18),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _TopicStat(
                symbol: 'eye',
                value: formatNumber(topic.viewCount),
                label: l10n.draftsMetaViews(topic.viewCount),
              ),
              _TopicStat(
                symbol: 'message-circle',
                value: formatNumber(topic.replyCount),
                label: l10n.topicReplies(topic.replyCount),
              ),
              if (repostCount > 0)
                _TopicStat(
                  symbol: 'repeat-2',
                  value: formatNumber(repostCount),
                  label: '${l10n.topicRepost} · ${formatNumber(repostCount)}',
                ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}

class _ReplySectionHeader extends StatelessWidget {
  const _ReplySectionHeader({
    required this.count,
    required this.sort,
    required this.onSortChanged,
  });

  final int count;
  final CommentSort sort;
  final ValueChanged<CommentSort> onSortChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final Widget title = GfText(
      l10n.topicReplies(count),
      key: const Key('topic-replies-count'),
      softWrap: false,
      style: GfTheme.typographyOf(context).title3.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: colors.textPrimary,
      ),
    );
    final Widget capsule = _CommentSortCapsule(
      key: const Key('topic-comment-sort-capsule'),
      sort: sort,
      onChanged: onSortChanged,
    );
    final double textScale = MediaQuery.textScalerOf(context).scale(16) / 16;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 9, 16, 5),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          // Extreme text scale or very narrow screens wrap cleanly onto two rows;
          // standard phone widths keep the reply count and right-aligned sort
          // capsule on one horizontal row.
          if (textScale > 1.35 || constraints.maxWidth < 330) {
            return SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[title, capsule],
              ),
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              title,
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: capsule,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

sealed class _CommentTreeRow {
  const _CommentTreeRow({required this.showDividerAfter});

  final bool showDividerAfter;
}

final class _TreeRootRow extends _CommentTreeRow {
  const _TreeRootRow({required this.thread, required super.showDividerAfter});

  final CommentThread thread;
}

final class _TreeChildRow extends _CommentTreeRow {
  const _TreeChildRow({required this.child, required super.showDividerAfter});

  final CommentTreeChild child;
}

final class _TreeToggleRow extends _CommentTreeRow {
  const _TreeToggleRow({
    required this.rootPostId,
    required this.expanded,
    required this.hiddenCount,
    required super.showDividerAfter,
  });

  final int rootPostId;
  final bool expanded;
  final int hiddenCount;
}

/// 评论排序胶囊(正序/倒序/只看楼主):单行无边框胶囊轨道 + 实心高亮滑块,
/// 按内容自适应宽度,可与标题同排展示且永不纵向堆叠。
class _CommentSortCapsule extends StatelessWidget {
  const _CommentSortCapsule({
    super.key,
    required this.sort,
    required this.onChanged,
  });

  final CommentSort sort;
  final ValueChanged<CommentSort> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);
    final Duration duration = GfMotion.duration(context, GfMotion.selection);

    Widget item(CommentSort value, String label) {
      final bool selected = value == sort;
      return Semantics(
        selected: selected,
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: selected ? null : () => onChanged(value),
            customBorder: const StadiumBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: GfControl.touch,
                minHeight: GfControl.touch,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: AnimatedContainer(
                  duration: duration,
                  curve: GfMotion.enterCurve,
                  constraints: const BoxConstraints(minHeight: 28),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? gfSegmentThumbColor(colors)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(GfRadius.full),
                    boxShadow: selected
                        ? colors.elevation(GfElevation.low)
                        : const <BoxShadow>[],
                  ),
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: GfText(
                      label,
                      softWrap: false,
                      style: TextStyle(
                        color: selected
                            ? colors.textPrimary
                            : colors.textSecondary,
                        fontSize: 12,
                        height: 1.25,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Positioned.fill(
            top: 5,
            bottom: 5,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.fill.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(GfRadius.full),
                border: Border.all(
                  color: colors.separator.withValues(alpha: 0.55),
                  width: gfPhysicalHairline(context),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                item(CommentSort.asc, l10n.commentSortAsc),
                item(CommentSort.desc, l10n.commentSortDesc),
                item(CommentSort.onlyOp, l10n.commentSortOnlyOp),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Passive counts stay visually separate from touch targets, like Web's metadata.
class _TopicStat extends StatelessWidget {
  const _TopicStat({
    required this.symbol,
    required this.value,
    required this.label,
  });
  final String symbol;
  final String value;
  final String label;
  @override
  Widget build(BuildContext context) {
    final color = GfTheme.colorsOf(context).textSecondary;
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GfSymbol(symbol, size: 16, color: color),
            const SizedBox(width: 5),
            GfText(
              value,
              style: GfTheme.typographyOf(context).caption.copyWith(
                fontSize: 12.5,
                color: color,
                fontFeatures: const <FontFeature>[
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({
    this.readOnly = false,
    required this.post,
    required this.topicTitle,
    required this.topicAvailable,
    required this.showReplyQuote,
    required this.quoteTarget,
    required this.onReply,
    required this.onReport,
    required this.onPostPatched,
    required this.onChanged,
    this.onLongPress,
  });

  final bool readOnly;
  final PostPayload post;
  final String topicTitle;
  final bool topicAvailable;

  /// 平铺模式下的引用块开关：回复其他楼层显示引用块，回复主帖保持轻量文本。
  final bool showReplyQuote;

  /// 被引用楼层的 replyTarget（可空：目标信息缺失时按 unavailable 降级）。
  final ReplyTargetPayload? quoteTarget;
  final VoidCallback? onReply;
  final VoidCallback onReport;
  final ValueChanged<PostPayload> onPostPatched;
  final Future<void> Function() onChanged;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final GfColors colors = GfTheme.colorsOf(context);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              InkWell(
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
                      : decorationColors(
                          context,
                          post.author.decoration?.avatarFrame,
                        ),
                  frameAssetUrl: post.isAnonymous
                      ? ''
                      : decorationFrameAssetUrl(
                          post.author.decoration?.avatarFrame,
                        ),
                  frameScale:
                      post.author.decoration?.avatarFrame?.assetScale ?? 1.25,
                  src: resolveApiAssetUrl(post.author.avatarUrl),
                  size: 34,
                  badge: post.isAnonymous || post.author.wornBadge == null
                      ? null
                      : UserWornBadge(post.author.wornBadge!, avatarSize: 34),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: post.author.publicUid != null
                      ? () => context.push('/a/${post.author.publicUid}')
                      : post.author.id > 0 && !post.isAnonymous
                      ? () => context.push('/u/${post.author.id}')
                      : null,
                  child: GfDecoratedName(
                    post.isAnonymous
                        ? (post.author.nickname ?? post.author.username)
                        : privateDisplayName(
                            context,
                            post.author.id,
                            post.author.username,
                            post.author.nickname,
                          ),
                    colors: post.isAnonymous
                        ? const []
                        : decorationColors(
                            context,
                            post.author.decoration?.nicknameStyle,
                          ),
                    style: GfTheme.typographyOf(context).bodyStrong.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.33,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
              if (post.author.publicUid != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceTonal,
                    borderRadius: BorderRadius.circular(GfRadius.full),
                  ),
                  child: GfText(
                    post.isOwnPost ? l10n.anonymousTagOwn : l10n.anonymousTag,
                    style: GfTheme.typographyOf(context).caption.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                if (post.postNo > 0) const SizedBox(width: 6),
              ],
              if (post.postNo > 0)
                GfText(
                  '#${post.postNo}',
                  style: GfTheme.typographyOf(context).caption.copyWith(
                    fontSize: 12,
                    color: colors.textSecondary,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
            ],
          ),
          if (post.replyToUsername != null) ...[
            const SizedBox(height: 8),
            if (showReplyQuote)
              _ReplyQuote(
                username: privateDisplayName(
                  context,
                  post.replyToUserId ?? 0,
                  post.replyToUsername!,
                ),
                avatarUrl: quoteTarget?.author.avatarUrl ?? '',
                postNo: quoteTarget?.postNo,
                contentPreview: _plainTextFromHtml(
                  quoteTarget?.renderedContent,
                ),
                unavailable:
                    quoteTarget == null || quoteTarget?.unavailable == true,
              )
            else
              GfText(
                '${l10n.topicReply} @${post.replyToUsername}',
                style: GfTheme.typographyOf(
                  context,
                ).caption.copyWith(color: colors.textSecondary),
              ),
          ],
          const SizedBox(height: 6),
          if (post.isAuthorDeleted || post.isModeratorRemoved)
            GfText(l10n.topicRemoved)
          else
            // Tapping the comment body is a shortcut for replying. The
            // Markdown links, images and text selection keep their own
            // gestures; a drag is claimed by the page scroll view.
            GfMarkdownView(
              key: ValueKey<String>('post-reply-tap-${post.id}'),
              data: post.content,
              mentions: post.mentions,
              selectable: true,
              onTap: onReply,
            ),
          // 待审回复（issue #975）：作者与审核员可见，标明尚未公开。
          if (post.processStatus == 2) ...<Widget>[
            const SizedBox(height: 6),
            _PendingReviewNotice(
              key: Key('post-pending-review-${post.id}'),
              text: l10n.topicPendingReviewReply,
              compact: true,
            ),
          ],
          const SizedBox(height: 6),
          GfText(
            timeAgo(post.createdAt, l10n: l10n),
            style: GfTheme.typographyOf(
              context,
            ).caption.copyWith(fontSize: 12, color: colors.textSecondary),
          ),
          // Actions use the complete reading column. Sharing a flex row with
          // the date needlessly forced a phone's five actions onto two lines.
          if (!readOnly)
            SizedBox(
              width: double.infinity,
              child: PostActions(
                post: post,
                topicTitle: topicTitle,
                topicAvailable: topicAvailable,
                onChanged: onChanged,
                onPostPatched: onPostPatched,
                onReply: onReply,
                onReport: onReport,
              ),
            ),
        ],
      ),
      ),
    );
  }
}

/// 去除服务端渲染 HTML 的标签，取纯文本预览（移动端引用块轻量展示用）。
String _plainTextFromHtml(String? html) {
  if (html == null || html.isEmpty) return '';
  return html
      .replaceAll(RegExp(r'<br\s*/?>'), '\n')
      .replaceAll(RegExp(r'</(p|div|li|h[1-6]|blockquote|tr)>'), '\n')
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// 平铺回复的引用块：被引用楼层作者/楼号 + 纯文本预览，长内容可展开收起。
class _ReplyQuote extends StatefulWidget {
  const _ReplyQuote({
    required this.username,
    required this.unavailable,
    this.postNo,
    this.contentPreview,
    this.avatarUrl = '',
  });

  final String username;
  final int? postNo;
  final String? contentPreview;
  final String avatarUrl;
  final bool unavailable;

  @override
  State<_ReplyQuote> createState() => _ReplyQuoteState();
}

class _ReplyQuoteState extends State<_ReplyQuote> {
  bool _expanded = false;
  @override
  void didUpdateWidget(covariant _ReplyQuote oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contentPreview != widget.contentPreview ||
        oldWidget.postNo != widget.postNo) {
      _expanded = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final AppLocalizations l10n = AppLocalizations.of(context);
    final String preview = widget.contentPreview ?? '';
    final bool hasPreview = !widget.unavailable && preview.isNotEmpty;
    final style = GfTheme.typographyOf(
      context,
    ).small.copyWith(color: colors.textSecondary, height: 1.45);
    return ClipRRect(
      borderRadius: BorderRadius.circular(GfRadius.sm),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colors.surfaceTonal,
          border: Border(
            left: BorderSide(
              color: colors.primary.withValues(alpha: 0.65),
              width: 2.5,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (!widget.unavailable) ...[
                  GfAvatar(src: resolveApiAssetUrl(widget.avatarUrl), size: 20),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: GfText(
                    '@${widget.username}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                if (widget.postNo != null)
                  GfText(
                    '#${widget.postNo}',
                    style: style.copyWith(
                      color: colors.textSecondary,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
              ],
            ),
            if (widget.unavailable) ...[
              const SizedBox(height: 6),
              GfText(l10n.topicReplyTargetUnavailable, style: style),
            ] else if (hasPreview) ...[
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, constraints) {
                  final painter = TextPainter(
                    text: TextSpan(text: preview, style: style),
                    maxLines: 4,
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                  )..layout(maxWidth: constraints.maxWidth);
                  final overflowing = painter.didExceedMaxLines;
                  painter.dispose();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GfText(
                        preview,
                        maxLines: _expanded ? null : 4,
                        overflow: _expanded
                            ? TextOverflow.clip
                            : TextOverflow.ellipsis,
                        style: style,
                      ),
                      if (overflowing)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(44, 44),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () =>
                              setState(() => _expanded = !_expanded),
                          icon: GfSymbol(
                            _expanded ? 'chevron-up' : 'chevron-down',
                            size: 16,
                          ),
                          label: GfText(
                            _expanded
                                ? l10n.replyQuoteCollapse
                                : l10n.replyQuoteExpand,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 待审内容提示条（issue #975）：话题横幅与回复内的紧凑标签共用。
class _PendingReviewNotice extends StatelessWidget {
  const _PendingReviewNotice({
    super.key,
    required this.text,
    this.compact = false,
  });

  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final GfColors colors = GfTheme.colorsOf(context);
    final TextStyle style = compact
        ? GfTheme.typographyOf(context).caption
        : GfTheme.typographyOf(context).body;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(compact ? 8 : 12),
      ),
      child: Padding(
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 8, vertical: 4)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: GfSymbol(
                'clock',
                size: compact ? 12 : 16,
                color: colors.warning,
              ),
            ),
            SizedBox(width: compact ? 4 : 8),
            Expanded(
              child: GfText(text, style: style.copyWith(color: colors.warning)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps the last reply readable above the dock and, since the page no longer
/// resizes for the keyboard, above the software keyboard too.
/// Draft state beside the send action: quiet while saving or saved; a failed
/// local save turns it into a compact retry in the warning color.
class _ReplySaveStatus extends StatelessWidget {
  const _ReplySaveStatus({
    required this.text,
    required this.failed,
    required this.retryLabel,
    required this.onRetry,
  });

  final String text;
  final bool failed;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = GfTheme.colorsOf(context);
    final label = GfText(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: GfTheme.typographyOf(
        context,
      ).meta.copyWith(color: failed ? colors.warning : colors.iconMuted),
    );
    if (!failed) return label;
    return Tooltip(
      message: retryLabel,
      child: TextButton(
        onPressed: onRetry,
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 44),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 6),
        ),
        child: label,
      ),
    );
  }
}

class _ReplyDockClearance extends StatelessWidget {
  const _ReplyDockClearance();

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 104 + MediaQuery.viewInsetsOf(context).bottom);
}
