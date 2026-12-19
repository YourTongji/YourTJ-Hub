import '../../widgets/user_decoration.dart';
import 'profile_header_sliver.dart';
import 'profile_tabs.dart';
import 'profile_edit_button.dart';
import 'profile_section_privacy.dart';
import '../../user_blocks.dart';
import '../../private_notes.dart';
import '../../navigation/auth_navigation.dart';
import '../../navigation/tab_page_transition.dart';
import '../../navigation/tab_swipe_surface.dart';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:core/core.dart';
import 'package:ui_kit/ui_kit.dart';

import '../../widgets/app_refresh_indicator.dart';
import '../../../l10n/app_localizations.dart';
import '../../asset_url.dart';
import '../../current_user.dart';
import '../../format.dart';
import '../../providers.dart';
import '../../rewards.dart';
import '../../profile_links.dart';
import '../../server_messages.dart';
import '../../theme/glass_preferences_provider.dart';
import '../settings/decoration_page.dart';
import '../../widgets/status_views.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/topic_list.dart';
import '../../widgets/user_badge.dart';
import '../../widgets/user_profile_preview.dart';

typedef _ContentKey = (bool, int); // isReply, content ID
const _profileBlockAction = '__user_block__';
_ContentKey? _activityKey(UserActivityPayload activity) {
  final type = activity.subjectType.toLowerCase();
  if (activity.action == 5 && type == 'post') return (true, activity.subjectId);
  if ((activity.action == 2 || activity.action == 3) &&
      (type == 'topic' || type == 'post')) {
    return (false, activity.subjectId);
  }
  return null;
}

/// User profile aligned with the web identity card while keeping mobile
/// navigation, actions and content streams clear and thumb-friendly.
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key, this.userId, this.initialStream = 'topics'})
    : connectionsOnly = false;

  const ProfilePage.connections({
    super.key,
    this.userId,
    this.initialStream = 'following',
  }) : connectionsOnly = true;

  final bool connectionsOnly;

  final int? userId;
  final String initialStream;

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfileStreamState {
  UserProfileProps? props;
  bool loading = false;
  bool loadingMore = false;
  Object? error;
  Object? paginationError;
  int request = 0;
  double? offset;
  CancelToken? cancelToken;
  final scrollToTop = GfScrollToTopController();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final _streams = <String, _ProfileStreamState>{};
  _ProfileStreamState get _active =>
      _streams.putIfAbsent(_stream, _ProfileStreamState.new);
  AsyncValue<UserProfileProps> get _page {
    final props = _active.props ?? _headerProps;
    if (props != null) return AsyncValue.data(props);
    if (_active.error != null) {
      return AsyncValue.error(_active.error!, StackTrace.current);
    }
    return const AsyncValue.loading();
  }

  UserProfileProps? _headerProps;
  String _stream = 'topics';
  int _profileGeneration = 0;
  final _seenTopicReturns = <int, TopicReturnState>{};
  final _seenPostReturns = <int, PostReturnState>{};
  int _interactionRevision = 0;
  final _interactionBusy = <_ContentKey>{};
  final _interactions =
      <_ContentKey, ({int revision, PostReturnState state})>{};
  final _repostBusy = <int>{};
  final _repostStates =
      <int, ({int revision, bool reposted, int repostCount})>{};
  bool _loginRequired = false;

  bool get _isShellProfile => widget.userId == null;

  static String _normalizeStream(String raw) =>
      raw == 'timeline' ? 'topics' : raw;

  @override
  void initState() {
    super.initState();
    _stream = _normalizeStream(widget.initialStream);
    _seenTopicReturns.addAll(ref.read(topicReturnStatesProvider));
    _seenPostReturns.addAll(ref.read(postReturnStatesProvider));

    _load();
  }

  @override
  void didUpdateWidget(covariant ProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.initialStream != widget.initialStream ||
        oldWidget.connectionsOnly != widget.connectionsOnly) {
      _stream = _normalizeStream(widget.initialStream);
      _resetStreams();
      _load();
    }
  }

  void _resetStreams() {
    for (final state in _streams.values) {
      _cancelStreamRead(state);
    }
    _streams.clear();
    _interactionBusy.clear();
    _interactions.clear();
    _repostBusy.clear();
    _repostStates.clear();
    _seenTopicReturns.clear();
    _seenPostReturns.clear();
    _interactionRevision++;
    _profileGeneration++;
    _headerProps = null;
  }

  void _cancelStreamRead(_ProfileStreamState state) {
    final token = state.cancelToken;
    if (token == null) return;
    state.cancelToken = null;
    state.request++;
    state.loading = false;
    state.loadingMore = false;
    token.cancel();
  }

  @override
  void dispose() {
    for (final state in _streams.values) {
      _cancelStreamRead(state);
    }
    super.dispose();
  }

  Future<void> _load({
    String? streamKey,
    String? nextUrl,
    bool streamChange = false,
  }) async {
    final key = streamKey ?? _stream;
    final state = _streams.putIfAbsent(key, _ProfileStreamState.new);
    _cancelStreamRead(state);
    final cancelToken = CancelToken();
    state.cancelToken = cancelToken;
    final request = ++state.request;
    final epoch = ref.read(offlineCacheEpochProvider);
    final interactionRevision = _interactionRevision;
    final previous = state.props;
    bool current() =>
        mounted &&
        !cancelToken.isCancelled &&
        request == state.request &&
        identical(_streams[key], state) &&
        ref.read(offlineCacheEpochProvider) == epoch;
    setState(() {
      state.loading = nextUrl == null;
      state.loadingMore = nextUrl != null;
      state.error = null;
      state.paginationError = null;
      _loginRequired = false;
    });
    try {
      final int? currentId = (await ref.read(currentUserProvider.future))?.id;
      if (!mounted || !current()) return;
      final int uid = widget.userId ?? currentId ?? 0;
      if (uid == 0) {
        setState(() {
          _loginRequired = true;
          state.error = AppLocalizations.of(context).profileNotLoggedIn;
        });
        return;
      }
      final followRead = widget.userId == null || nextUrl != null
          ? null
          : ref.read(userFollowStateProvider(uid)).beginRead();
      final relationshipRead = switch (key) {
        'following' || 'followers' => nextUserFollowReadOrder(),
        _ => null,
      };
      final path = nextUrl ?? _streamPath(uid, key);
      final payload = await ref
          .read(pageRepositoryProvider)
          .fetch(path, cancelToken: cancelToken);
      if (!mounted || !current()) return;
      var props = parsePageProps<UserProfileProps>(payload);
      if (props == null) {
        throw FormatException(AppLocalizations.of(context).commonParseFailed);
      }
      if (followRead != null && props.user.userId == uid) {
        ref
            .read(userFollowStateProvider(uid))
            .acceptServerValue(
              props.user.isFollowing,
              followRead,
              mutual: props.user.isMutualFollowing,
            );
      }
      if (relationshipRead != null) {
        final connections = key == 'following'
            ? props.following
            : props.followers;
        for (final connection in connections) {
          final isFollowing = connection.isFollowing;
          if (isFollowing != null) {
            ref
                .read(userFollowStateProvider(connection.id).notifier)
                .acceptServerValue(
                  isFollowing,
                  relationshipRead,
                  mutual: connection.isMutualFollowing,
                );
          }
        }
      }
      void accept(_ContentKey? key, bool? liked, bool? bookmarked, int count) {
        if (key == null ||
            liked == null ||
            bookmarked == null ||
            _interactionBusy.contains(key)) {
          return;
        }
        final update = _interactions[key];
        if (update == null || update.revision <= interactionRevision) {
          _setInteraction(key, (
            liked: liked,
            bookmarked: bookmarked,
            likeCount: count,
          ));
        }
      }

      void acceptRepost(int topicId, bool? reposted, int count) {
        if (reposted == null || _repostBusy.contains(topicId)) return;
        final update = _repostStates[topicId];
        if (update == null || update.revision <= interactionRevision) {
          _setRepostState(topicId, reposted: reposted, repostCount: count);
        }
      }

      for (final topic in props.topics) {
        accept(
          (false, topic.id),
          topic.liked,
          topic.bookmarked,
          topic.likeCount,
        );
        acceptRepost(topic.id, topic.reposted, topic.repostCount);
      }
      for (final repost in props.reposts) {
        accept(
          (false, repost.topic.id),
          repost.topic.liked,
          repost.topic.bookmarked,
          repost.topic.likeCount,
        );
        acceptRepost(
          repost.topic.id,
          repost.topic.reposted,
          repost.topic.repostCount,
        );
      }
      for (final activity in props.activities) {
        accept(
          _activityKey(activity),
          activity.liked,
          activity.bookmarked,
          activity.likeCount ?? 0,
        );
      }
      for (final reply in props.replies) {
        accept(
          (true, reply.id),
          reply.liked,
          reply.bookmarked,
          reply.likeCount ?? 0,
        );
      }
      if (nextUrl != null && previous != null) {
        props = props.copyWith(
          topics: _merge(previous.topics, props.topics, (item) => item.id),
          reposts: _merge(previous.reposts, props.reposts, (item) => item.id),
          activities: _merge(
            previous.activities,
            props.activities,
            (item) => item.id,
          ),
          replies: _merge(previous.replies, props.replies, (item) => item.id),
          likes: _merge(previous.likes, props.likes, (item) => item.id),
          bookmarks: _merge(
            previous.bookmarks,
            props.bookmarks,
            // Topic/post action tables have independent numeric IDs.
            (item) => (item.type, item.id),
          ),
          following: _merge(
            previous.following,
            props.following,
            (item) => item.id,
          ),
          followers: _merge(
            previous.followers,
            props.followers,
            (item) => item.id,
          ),
        );
      }
      final loaded = _mergeInteractionState(props, interactionRevision);
      setState(() {
        state.props = loaded;
        // Keep the visible identity stable while tabs load.
        if (key == _stream && nextUrl == null && !streamChange) {
          _headerProps = loaded;
        }
      });
    } catch (error) {
      if (mounted && current()) {
        setState(() {
          if (nextUrl != null) {
            state.paginationError = error;
          } else {
            state.error = error;
          }
        });
      }
    } finally {
      if (mounted && current()) {
        setState(() {
          state.cancelToken = null;
          state.loading = false;
          state.loadingMore = false;
        });
      }
    }
  }

  List<T> _merge<T>(List<T> previous, List<T> next, Object Function(T) key) => {
    for (final item in previous) key(item): item,
    for (final item in next) key(item): item,
  }.values.toList();

  void _selectStream(String key) {
    if (key == _stream) return;
    _cancelStreamRead(_active);
    final state = _streams.putIfAbsent(key, _ProfileStreamState.new);
    setState(() {
      _stream = key;
    });
    if (state.props == null && !state.loading && state.error == null) {
      _load(streamKey: key, streamChange: true);
    }
  }

  String _streamPath(int uid, String key) => switch (key) {
    'bookmarks' || 'badges' || 'following' || 'followers' => '/u/$uid/$key',
    'replies' => '/u/$uid/activity/replies',
    _ => '/u/$uid/activity/$key',
  };

  List<TabItemPayload> _tabs(UserProfileProps props, AppLocalizations l10n) => [
    for (final (key, label)
        in widget.connectionsOnly
            ? [
                ('following', l10n.profileFollowingCount),
                ('followers', l10n.profileFollowers),
              ]
            : [
                ('topics', l10n.profilePosts),
                ('replies', l10n.profileReplies),
                ('reposts', l10n.profileReposts),
                ('likes', l10n.profileLikedPosts),
                if (props.isOwnProfile) ('bookmarks', l10n.profileBookmarks),
                ('badges', l10n.profileBadges),
              ])
      TabItemPayload(key: key, label: label, url: '', active: key == _stream),
  ];

  Future<void> _loadMore(UserProfileProps props, String streamKey) async {
    final stream = _streams[streamKey];
    if (stream == null ||
        stream.loading ||
        stream.loadingMore ||
        !props.pagination.hasNext) {
      return;
    }
    final uri = Uri.tryParse(props.pagination.nextUrl);
    final expectedPath = _streamPath(props.user.userId, streamKey);
    final legacyFallbackPath =
        streamKey == 'replies' && props.activityTab == 'timeline'
        ? '/u/${props.user.userId}/activity'
        : null;
    // Follow only relative pagination URLs for this exact user and stream.
    if (uri == null ||
        uri.hasScheme ||
        uri.hasAuthority ||
        (uri.path != expectedPath && uri.path != legacyFallbackPath)) {
      return;
    }
    await _load(streamKey: streamKey, nextUrl: uri.toString());
  }

  Future<void> _toggleFollow(UserCardPayload user) async {
    if (user.isSelf) return;
    final wasFollowing =
        ref.read(userFollowStateProvider(user.userId)).following ??
        user.isFollowing;
    try {
      await ref
          .read(userFollowStateProvider(user.userId).notifier)
          .toggle(userId: user.userId, fallback: user.isFollowing);
      invalidateUserProfilePreview(user.userId);
      if (mounted && !wasFollowing && _followCanReveal()) {
        _refreshAfterFollowChange();
      }
    } catch (error) {
      if (mounted) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    }
  }

  /// Whether following could open a section this viewer cannot see yet.
  bool _followCanReveal() {
    final visibility = _active.props?.visibility;
    if (visibility == null) return false;
    return [
      visibility.profileTopics,
      visibility.profileActivity,
      visibility.profileLikes,
      visibility.followingList,
      visibility.followersList,
    ].any(
      (section) =>
          !section.visible &&
          (section.reason == 'followers' || section.reason == 'mutual'),
    );
  }

  /// Following can reveal followers-only sections (issue #1124): drop the
  /// other cached tabs and re-read this one in place, so nobody has to pull
  /// to refresh after tapping Follow. Unfollowing keeps what was already
  /// seen until the next read, which the server checks again.
  void _refreshAfterFollowChange() {
    for (final key in _streams.keys.toList()) {
      if (key == _stream) continue;
      _cancelStreamRead(_streams.remove(key)!);
    }
    _load(streamKey: _stream);
  }

  Future<void> _toggleConnection(UserConnectionPayload user) async {
    if (user.isSelf) return;
    if (ref.read(currentUserProvider).valueOrNull == null) {
      await context.push(
        authLoginLocation(returnTo: GoRouterState.of(context).uri.toString()),
      );
      return;
    }
    final fallback = user.isFollowing;
    if (fallback == null) return;
    try {
      await ref
          .read(userFollowStateProvider(user.id).notifier)
          .toggle(userId: user.id, fallback: fallback);
      invalidateUserProfilePreview(user.id);
    } catch (error) {
      if (mounted) {
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
    }
  }

  UserProfileProps _mergeInteractionState(
    UserProfileProps props,
    int readRevision, {
    _ContentKey? only,
    int? onlyRepostTopicId,
  }) {
    PostReturnState? state(_ContentKey? key) {
      if (key == null) return null;
      if (only != null && only != key) return null;
      if (onlyRepostTopicId != null) return null;
      final value = _interactions[key];
      return value != null &&
              (_interactionBusy.contains(key) || value.revision > readRevision)
          ? value.state
          : null;
    }

    ({int revision, bool reposted, int repostCount})? repostState(int topicId) {
      if (only != null) return null;
      if (onlyRepostTopicId != null && onlyRepostTopicId != topicId) {
        return null;
      }
      final value = _repostStates[topicId];
      return value != null &&
              (_repostBusy.contains(topicId) || value.revision > readRevision)
          ? value
          : null;
    }

    TopicPayload applyTopic(TopicPayload topic) {
      var next = topic;
      if (state((false, topic.id)) case final update?) {
        next = next.copyWith(
              liked: update.liked,
              bookmarked: update.bookmarked,
              likeCount: update.likeCount,
        );
      }
      if (repostState(topic.id) case final repost?) {
        next = next.copyWith(
          reposted: repost.reposted,
          repostCount: repost.repostCount,
        );
      }
      return next;
    }

    return props.copyWith(
      topics: [for (final topic in props.topics) applyTopic(topic)],
      reposts: [
        for (final repost in props.reposts)
          repost.copyWith(topic: applyTopic(repost.topic)),
      ],
      activities: [
        for (final activity in props.activities)
          if (state(_activityKey(activity)) case final update?)
            activity.copyWith(
              liked: update.liked,
              bookmarked: update.bookmarked,
              likeCount: update.likeCount,
            )
          else
            activity,
      ],
      replies: [
        for (final reply in props.replies)
          if (state((true, reply.id)) case final update?)
            reply.copyWith(
              liked: update.liked,
              bookmarked: update.bookmarked,
              likeCount: update.likeCount,
            )
          else
            reply,
      ],
    );
  }

  void _setInteraction(_ContentKey key, PostReturnState value) {
    _interactions[key] = (revision: ++_interactionRevision, state: value);
    for (final stream in _streams.values) {
      if (stream.props != null) {
        stream.props = _mergeInteractionState(stream.props!, -1, only: key);
      }
    }
  }

  void _setRepostState(
    int topicId, {
    required bool reposted,
    required int repostCount,
  }) {
    _repostStates[topicId] = (
      revision: ++_interactionRevision,
      reposted: reposted,
      repostCount: repostCount,
    );
    for (final stream in _streams.values) {
      if (stream.props != null) {
        stream.props = _mergeInteractionState(
          stream.props!,
          -1,
          onlyRepostTopicId: topicId,
        );
      }
    }
  }

  void _syncReturnedInteractions() {
    if (!mounted || ref.read(currentUserProvider).valueOrNull == null) return;
    setState(() {
      for (final entry in ref.read(topicReturnStatesProvider).entries) {
        final state = entry.value;
        if (_seenTopicReturns[entry.key] == state) continue;
        _seenTopicReturns[entry.key] = state;
        if (state.liked != null && state.bookmarked != null) {
          _setInteraction(
            (false, entry.key),
            (
              liked: state.liked!,
              bookmarked: state.bookmarked!,
              likeCount: state.likeCount,
            ),
          );
        }
        if (state.reposted != null) {
          _setRepostState(
            entry.key,
            reposted: state.reposted!,
            repostCount: state.repostCount,
          );
        }
      }
      for (final entry in ref.read(postReturnStatesProvider).entries) {
        if (_seenPostReturns[entry.key] == entry.value) continue;
        _seenPostReturns[entry.key] = entry.value;
        _setInteraction((true, entry.key), entry.value);
      }
    });
  }

  Future<bool> _toggleRepost(TopicPayload topic, bool target) async {
    if (ref.read(currentUserProvider).valueOrNull == null) {
      await context.push(
        authLoginLocation(returnTo: GoRouterState.of(context).uri.toString()),
      );
      return false;
    }
    if (!_repostBusy.add(topic.id)) return false;
    final epoch = ref.read(offlineCacheEpochProvider);
    final generation = _profileGeneration;
    bool current() =>
        mounted &&
        generation == _profileGeneration &&
        epoch == ref.read(offlineCacheEpochProvider);
    final previousReposted =
        _repostStates[topic.id]?.reposted ?? (topic.reposted ?? false);
    final previousCount =
        _repostStates[topic.id]?.repostCount ?? topic.repostCount;
    final optimisticCount = math.max(
      0,
      previousCount + (previousReposted == target ? 0 : (target ? 1 : -1)),
    );
    setState(() {
      _setRepostState(
        topic.id,
        reposted: target,
        repostCount: optimisticCount,
      );
    });
    try {
      final applied = await ref
          .read(topicRepositoryProvider)
          .repostTopic(topicId: topic.id, action: target ? 1 : 2);
      if (!current()) return false;
      setState(() {
        _setRepostState(
          topic.id,
          reposted: applied.reposted,
          repostCount: applied.repostCount,
        );
      });
      final old = ref.read(topicReturnStatesProvider)[topic.id];
      if (old != null) {
        ref.read(topicReturnStatesProvider)[topic.id] = (
          unseen: old.unseen,
          liked: old.liked,
          bookmarked: old.bookmarked,
          reposted: applied.reposted,
          likeCount: old.likeCount,
          repostCount: applied.repostCount,
          replyCount: old.replyCount,
          viewCount: old.viewCount,
        );
      }
      return true;
    } catch (error) {
      if (mounted && current()) {
        setState(() {
          _setRepostState(
            topic.id,
            reposted: previousReposted,
            repostCount: previousCount,
          );
        });
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
      return false;
    } finally {
      if (current()) {
        setState(() {
          _repostBusy.remove(topic.id);
          final value = _repostStates[topic.id];
          if (value != null) {
            _repostStates[topic.id] = (
              revision: ++_interactionRevision,
              reposted: value.reposted,
              repostCount: value.repostCount,
            );
          }
        });
      }
    }
  }

  Future<bool> _toggleInteraction(
    _ContentKey key,
    PostReturnState previous,
    bool bookmark,
    bool target,
  ) async {
    if (ref.read(currentUserProvider).valueOrNull == null) {
      await context.push(
        authLoginLocation(returnTo: GoRouterState.of(context).uri.toString()),
      );
      return false;
    }
    if (!_interactionBusy.add(key)) return false;
    final failedMessage = AppLocalizations.of(context).commonLoadFailed;
    final epoch = ref.read(offlineCacheEpochProvider);
    final generation = _profileGeneration;
    bool current() =>
        mounted &&
        generation == _profileGeneration &&
        epoch == ref.read(offlineCacheEpochProvider);
    final next = (
      liked: bookmark ? previous.liked : target,
      bookmarked: bookmark ? target : previous.bookmarked,
      likeCount:
          previous.likeCount +
          (bookmark || previous.liked == target
              ? 0
              : target
              ? 1
              : -1),
    );
    setState(() => _setInteraction(key, next));
    try {
      bool success;
      if (key.$1) {
        final repo = ref.read(postRepositoryProvider);
        if (bookmark) {
          success = await repo.bookmarkPost(
            postId: key.$2,
            action: target ? 1 : 2,
          );
        } else {
          success = await repo.likePost(postId: key.$2, action: target ? 1 : 2);
        }
      } else {
        final repo = ref.read(topicRepositoryProvider);
        if (bookmark) {
          success = await repo.bookmarkTopic(
            topicId: key.$2,
            action: target ? 1 : 2,
          );
        } else {
          success = await repo.likeTopic(
            topicId: key.$2,
            action: target ? 1 : 2,
          );
        }
      }
      if (!current()) return false;
      if (!success) throw StateError(failedMessage);
      // Publish successful state for the home/detail return handoff as well.
      if (key.$1) {
        ref.read(postReturnStatesProvider)[key.$2] = next;
      } else {
        final old = ref.read(topicReturnStatesProvider)[key.$2];
        if (old != null) {
          ref.read(topicReturnStatesProvider)[key.$2] = (
            unseen: old.unseen,
            liked: next.liked,
            bookmarked: next.bookmarked,
            reposted: old.reposted,
            likeCount: next.likeCount,
            repostCount: old.repostCount,
            replyCount: old.replyCount,
            viewCount: old.viewCount,
          );
        }
      }
      return true;
    } catch (error) {
      if (mounted && current()) {
        setState(() => _setInteraction(key, previous));
        showGfToast(
          context,
          resolveErrorMessage(AppLocalizations.of(context), error),
          error: true,
        );
      }
      return false;
    } finally {
      if (current()) {
        setState(() {
          _interactionBusy.remove(key);
          // Fence reads started while the write was in flight, including rollback.
          final value = _interactions[key]!;
          _interactions[key] = (
            revision: ++_interactionRevision,
            state: value.state,
          );
        });
      }
    }
  }

  Future<void> _openProfileTool(String route) async {
    final saved = await context.push<Object?>(route);
    if (!mounted) return;
    if (route == '/settings/profile?edit=1' && saved == true) {
      showGfToast(context, AppLocalizations.of(context).settingsInfoSaved);
    }
    await _load();
  }

  Widget _profileTitle(BuildContext context, AppLocalizations l10n) =>
      _page.valueOrNull == null
      ? GfText(l10n.profileTitle)
      : Builder(
          builder: (context) {
            final user = (_headerProps ?? _page.valueOrNull!).user;
            final inheritedColor = DefaultTextStyle.of(context).style.color;
            final onCover = inheritedColor == Colors.white;
            final subtitleColor = onCover
                ? Colors.white.withValues(alpha: 0.8)
                : GfTheme.colorsOf(context).textSecondary;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GfDecoratedName(
                  privateDisplayName(
                    context,
                    user.userId,
                    user.username,
                    user.nickname,
                  ),
                  colors: onCover
                      ? const <Color>[]
                      : decorationColors(
                          context,
                          user.decoration?.nicknameStyle,
                        ),
                  style: onCover
                      ? const TextStyle(color: Colors.white)
                      : null,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (MediaQuery.textScalerOf(context).scale(12.5) <= 18)
                  GfText(
                    widget.connectionsOnly
                        ? '@${user.username}'
                        : '${formatNumber(user.topicCount)} ${l10n.profileTopics}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w400,
                      color: subtitleColor,
                    ),
                  ),
              ],
            );
          },
        );

  List<Widget> _profileActions(
    BuildContext context,
    AppLocalizations l10n, {
    bool glass = false,
  }) {
    final props = _page.valueOrNull;
    final isOwnProfile =
        _isShellProfile ||
        props?.isOwnProfile == true ||
        props?.user.isSelf == true;
    if (widget.connectionsOnly || (!_isShellProfile && props == null)) {
      return const <Widget>[];
    }
    if (!isOwnProfile && ref.watch(currentUserProvider).valueOrNull == null) {
      return const <Widget>[];
    }
    if (isOwnProfile) return const <Widget>[];
    return [
      _profileMenu(context, l10n, glass: glass, profileUser: props!.user),
    ];
  }

  Widget _profileMenu(
    BuildContext context,
    AppLocalizations l10n, {
    required bool glass,
    required UserCardPayload? profileUser,
  }) {
    final blocks = profileUser == null ? null : ref.watch(userBlocksProvider);
    final profileUserId = profileUser?.userId;
    final isBlocked =
        blocks?.valueOrNull?.blocks.any(
          (item) => item.targetUserId == profileUserId,
        ) ??
        false;
    final menu = GfPopupMenuButton<String>(
      tooltip: l10n.profileMore,
      icon: GfSymbol(
        'ellipsis',
        color: glass ? Colors.white : GfTheme.colorsOf(context).baseContent,
      ),
      useRootNavigator: true,
      onSelected: (value) => _onProfileMenuSelected(value, profileUser),
      itemBuilder: (_) => profileUser != null
          ? [
              GfPopupMenuItem(
                value: _profileBlockAction,
                child: GfText(
                  blocks?.hasError == true
                      ? l10n.commonRetry
                      : isBlocked
                      ? l10n.userUnblock
                      : l10n.userBlock,
                ),
              ),
            ]
          : const [],
    );
    return glass ? GfGlassSurface.clear(child: menu) : menu;
  }

  Future<void> _onProfileMenuSelected(
    String value,
    UserCardPayload? profileUser,
  ) async {
    if (value == _profileBlockAction) {
      if (profileUser != null) await _toggleProfileUserBlock(profileUser);
      return;
    }
    await _openProfileTool(value);
  }

  Future<void> _toggleProfileUserBlock(UserCardPayload user) async {
    final epoch = ref.read(offlineCacheEpochProvider);
    final l10n = AppLocalizations.of(context);
    if (ref.read(userBlocksProvider).hasError) {
      ref.invalidate(userBlocksProvider);
      return;
    }
    try {
      final blocks = await ref.read(userBlocksProvider.future);
      if (!mounted || epoch != ref.read(offlineCacheEpochProvider)) return;
      if (blocks.ownerId == 0) return;
      final isBlocked = blocks.blocks.any(
        (item) => item.targetUserId == user.userId,
      );
      await changeUserBlock(
        context,
        ref,
        userId: user.userId,
        blocked: !isBlocked,
      );
    } catch (error) {
      if (mounted && epoch == ref.read(offlineCacheEpochProvider)) {
        showGfToast(context, resolveErrorMessage(l10n, error), error: true);
      }
    }
  }

  Widget? _profileButtons(UserProfileProps props) {
    final l10n = AppLocalizations.of(context);
    final user = props.user;
    final List<Widget> actions = <Widget>[];
    if (user.isSelf || props.isOwnProfile) {
      actions.add(
        ProfileEditButton(
          onPressed: () => _openProfileTool('/settings/profile?edit=1'),
        ),
      );
    } else {
      final notes = PrivateNotesScope.of(context);
      if (notes != null && notes.ownerId > 0 && notes.ownerId != user.userId) {
        actions.add(
          PrivateNoteButton(userId: user.userId, username: user.username),
        );
      }
      if (props.canFollow) {
        actions.add(
          Consumer(
            builder: (context, ref, _) {
              final follow = ref.watch(userFollowStateProvider(user.userId));
              final following = follow.following ?? user.isFollowing;
              final mutual =
                  following &&
                  (follow.mutualFollowing ?? user.isMutualFollowing);
              return GfFollowButton(
                following: following,
                label: following
                    ? (mutual
                          ? l10n.profileMutualFollowing
                          : l10n.profileFollowing)
                    : l10n.profileFollow,
                symbol: mutual ? 'user-round-check' : null,
                busy: follow.busy,
                onPressed: () => _toggleFollow(user),
              );
            },
          ),
        );
      }
      if (props.canMessage && props.messageUrl.trim().isNotEmpty) {
        actions.add(
          IconButton.outlined(
            icon: const GfSymbol('mail', size: 20),
            tooltip: l10n.messagesNew,
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            onPressed: () => context.push(props.messageUrl),
          ),
        );
      }
    }

    return actions.isEmpty
        ? null
        : Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: actions,
          );
  }

  double _actionBandHeight(
    BuildContext context,
    UserProfileProps props,
    double width,
  ) {
    final scaler = MediaQuery.textScalerOf(context);
    if (props.user.isSelf || props.isOwnProfile) {
      return GfUserCardHeader.actionHeightFor(scaler);
    }

    // Match the action Wrap's available width, padding and actual labels before
    // assigning the sliver extent. A fixed band clips multi-row peer actions.
    final availableWidth = math.max(
      1.0,
      width - GfUserCardHeader.actionPadding.horizontal,
    );
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final direction = Directionality.of(context);
    final labelStyle =
        theme.textTheme.labelLarge ?? const TextStyle(fontSize: 14);
    final buttons = <Size>[];

    Size measure(
      String label, {
      required TextStyle textStyle,
      required EdgeInsetsGeometry padding,
      required Size minimumSize,
      ButtonStyle? themeStyle,
      double extraWidth = 0,
    }) {
      final density = themeStyle?.visualDensity ?? theme.visualDensity;
      final adjustment = density.baseSizeAdjustment;
      final insets = padding
          .add(
            EdgeInsets.symmetric(
              horizontal: math.max(0, adjustment.dx),
              vertical: adjustment.dy,
            ),
          )
          .clamp(EdgeInsets.zero, EdgeInsetsGeometry.infinity)
          .resolve(direction);
      final painter =
          TextPainter(
            text: TextSpan(
              text: label,
              style: MediaQuery.boldTextOf(context)
                  ? textStyle.merge(
                      const TextStyle(fontWeight: FontWeight.bold),
                    )
                  : textStyle,
            ),
            textDirection: direction,
            textScaler: scaler,
            locale: Localizations.localeOf(context),
          )..layout(
            maxWidth: math.max(
              1,
              availableWidth - insets.horizontal - extraWidth,
            ),
          );
      final padded =
          (themeStyle?.tapTargetSize ?? theme.materialTapTargetSize) ==
          MaterialTapTargetSize.padded;
      final size = Size(
        math
            .min(
              availableWidth,
              math.max(
                minimumSize.width + adjustment.dx,
                painter.width + insets.horizontal + extraWidth,
              ),
            )
            .ceilToDouble(),
        math
            .max(
              padded ? 48 + adjustment.dy : 0,
              math.max(
                minimumSize.height + adjustment.dy,
                painter.height + insets.vertical,
              ),
            )
            .ceilToDouble(),
      );
      painter.dispose();
      return size;
    }

    final notes = PrivateNotesScope.of(context);
    if (notes != null &&
        notes.ownerId > 0 &&
        notes.ownerId != props.user.userId) {
      final style = TextButtonTheme.of(context).style;
      final states = <WidgetState>{
        if (!notes.ready && !notes.failed) WidgetState.disabled,
      };
      buttons.add(
        measure(
          notes.failed ? l10n.commonRetry : l10n.privateNoteEdit,
          textStyle: style?.textStyle?.resolve(states) ?? labelStyle,
          padding:
              style?.padding?.resolve(states) ??
              ButtonStyleButton.scaledPadding(
                theme.useMaterial3
                    ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                    : const EdgeInsets.all(8),
                const EdgeInsets.symmetric(horizontal: 8),
                const EdgeInsets.symmetric(horizontal: 4),
                scaler.scale(labelStyle.fontSize ?? 14) / 14,
              ),
          minimumSize:
              style?.minimumSize?.resolve(states) ??
              Size(64, theme.useMaterial3 ? 40 : 36),
          themeStyle: style,
        ),
      );
    }
    if (props.canFollow) {
      final followSize =
          [
                l10n.profileFollow,
                l10n.profileFollowing,
                l10n.profileMutualFollowing,
              ]
              .map(
                (label) => measure(
                  label,
                  textStyle: labelStyle.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  minimumSize: const Size(96, 44),
                  themeStyle: OutlinedButtonTheme.of(context).style,
                  extraWidth: 24,
                ),
              )
              .reduce(
                (current, candidate) => Size(
                  math.max(current.width, candidate.width),
                  math.max(current.height, candidate.height),
                ),
              );
      buttons.add(followSize);
    }
    if (props.canMessage && props.messageUrl.trim().isNotEmpty) {
      buttons.add(const Size(48, 48));
    }

    double rowWidth = 0;
    double rowHeight = 0;
    double totalHeight = 0;
    for (final button in buttons) {
      if (rowWidth > 0 && rowWidth + 8 + button.width > availableWidth) {
        totalHeight += rowHeight + 8;
        rowWidth = 0;
        rowHeight = 0;
      }
      rowWidth += (rowWidth > 0 ? 8 : 0) + button.width;
      rowHeight = math.max(rowHeight, button.height);
    }
    return math.max(
      GfUserCardHeader.minimumActionHeight,
      totalHeight + rowHeight + GfUserCardHeader.actionPadding.vertical,
    );
  }

  Widget? _wornBadge(UserCardPayload user) => user.wornBadge == null
      ? null
      : UserWornBadge(user.wornBadge!, avatarSize: GfUserCardHeader.avatarSize);

  Widget _immersiveHeader(
    BuildContext context,
    UserProfileProps props,
  ) => ProfileHeaderSliver(
    avatarUrl: props.user.avatarUrl,
    avatarFrameColors: decorationColors(
      context,
      props.user.decoration?.avatarFrame,
    ),
    avatarFrameAssetUrl: decorationFrameAssetUrl(
      props.user.decoration?.avatarFrame,
    ),
    avatarFrameScale: props.user.decoration?.avatarFrame?.assetScale ?? 1.25,
    coverUrl: props.user.profileCoverUrl,
    avatarBadge: _wornBadge(props.user),
    title: _profileTitle(context, AppLocalizations.of(context)),
    actions: _profileButtons(props),
    actionHeightFor: (context, width) =>
        _actionBandHeight(context, props, width),
    navigationActions: (context, glass) =>
        _profileActions(context, AppLocalizations.of(context), glass: glass),
  );

  Widget _buildStreamScrollView({
    required BuildContext context,
    required AppLocalizations l10n,
    required UserProfileProps props,
    required String streamKey,
    required double topPadding,
    required double refreshEdgeOffset,
    bool includeOverlapInjector = true,
  }) {
    final stream = _streams.putIfAbsent(streamKey, _ProfileStreamState.new);
    final streamProps = stream.props;
    return AppRefreshIndicator(
      edgeOffset: refreshEdgeOffset,
      onRefresh: () => _load(streamKey: streamKey),
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.depth == 0 &&
              notification.metrics.axis == Axis.vertical) {
            stream.offset = notification.metrics.pixels;
          }
          return false;
        },
        child: CustomScrollView(
          key: PageStorageKey<String>('profile-$_profileGeneration-$streamKey'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: <Widget>[
            if (includeOverlapInjector)
              SliverOverlapInjector(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
              )
            else if (topPadding > 0)
              SliverToBoxAdapter(child: SizedBox(height: topPadding)),
            if ((props.isOwnProfile || props.user.isSelf) &&
                profileStreamContentType(streamKey) != null)
              SliverToBoxAdapter(
                child: ProfileStreamManageBar(
                  contentType: profileStreamContentType(streamKey)!,
                  onReturn: () => _load(streamKey: streamKey),
                ),
              ),
            if (streamKey == 'badges' &&
                (props.isOwnProfile || props.user.isSelf))
              SliverToBoxAdapter(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GfButton(
                      key: const Key('profile-manage-badges'),
                      label: l10n.settingsManageBadges,
                      variant: GfButtonVariant.ghost,
                      size: GfButtonSize.small,
                      onPressed: () => _openProfileTool('/settings/badges'),
                    ),
                  ),
                ),
              ),
            if (stream.error == null && streamProps == null)
              _ProfileStreamSkeleton(connectionsOnly: widget.connectionsOnly)
            else if (stream.error != null)
              SliverToBoxAdapter(
                child: GfErrorRetry(
                  message: resolveErrorMessage(l10n, stream.error!),
                  onRetry: () => _load(streamKey: streamKey, streamChange: true),
                ),
              ),
            if (streamProps != null && stream.error == null)
              _ProfileBody(
                key: ValueKey(streamKey),
                props: streamProps,
                stickerLibrary: ref.watch(stickerLibraryProvider),
                selectedKey: streamKey,
                onFollow: _toggleConnection,
                onReturn: _syncReturnedInteractions,
                onInteraction: _toggleInteraction,
                onRepost: _toggleRepost,
                interactionBusy: _interactionBusy,
              ),
            if (streamProps != null &&
                stream.error == null &&
                streamProps.pagination.hasNext)
              SliverToBoxAdapter(
                child: GfListFooter(
                  key: ValueKey(streamKey),
                  error: stream.paginationError == null
                      ? null
                      : resolveErrorMessage(l10n, stream.paginationError!),
                  progressKey: (streamKey, streamProps.pagination.nextUrl),
                  hasMore: streamProps.pagination.hasNext,
                  loading: stream.loadingMore,
                  onLoadMore: () => _loadMore(streamProps, streamKey),
                ),
              ),
            SliverLayoutBuilder(
              builder: (context, constraints) => SliverToBoxAdapter(
                child: SizedBox(
                  height: math.max(
                    32,
                    (stream.offset ?? 0) +
                        constraints.viewportMainAxisExtent -
                        constraints.precedingScrollExtent,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDuoSplitProfile({
    required BuildContext context,
    required AppLocalizations l10n,
    required UserProfileProps props,
    required FoldableLayoutMetrics metrics,
  }) {
    final colors = GfTheme.colorsOf(context);
    final headerProps = _headerProps ?? props;
    final user = headerProps.user;
    final tabs = _tabs(props, l10n);
    final selectedIndex = math.max(
      0,
      tabs.indexWhere((tab) => tab.key == _stream),
    );
    final locks = profileTabLocks(l10n, _active.props ?? props);
    final topInset = MediaQuery.paddingOf(context).top;
    final isOwn = headerProps.isOwnProfile || user.isSelf;
    final resolvedCoverUrl = resolveApiAssetUrl(user.profileCoverUrl);

    final Widget identityPane = LayoutBuilder(
      builder: (context, paneConstraints) {
        final double coverHeight = GfUserCard.coverHeightFor(
          paneConstraints.maxWidth,
          topInset: topInset,
        );
        final double actionHeight = _actionBandHeight(
          context,
          headerProps,
          paneConstraints.maxWidth,
        );
        return SingleChildScrollView(
          key: const ValueKey('profile-identity-pane'),
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom + 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  GfUserCardHeader(
                    avatarFrameColors: decorationColors(
                      context,
                      user.decoration?.avatarFrame,
                    ),
                    avatarFrameAssetUrl: decorationFrameAssetUrl(
                      user.decoration?.avatarFrame,
                    ),
                    avatarFrameScale:
                        user.decoration?.avatarFrame?.assetScale ?? 1.25,
                    coverHeight: coverHeight,
                    actionHeight: actionHeight,
                    coverUrl: resolvedCoverUrl,
                    avatarUrl: resolveApiAssetUrl(user.avatarUrl),
                    avatarBadge: _wornBadge(user),
                    actions: _profileButtons(headerProps),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    top: topInset + 8,
                    child: Row(
                      children: [
                        if (Navigator.canPop(context) &&
                            !metrics.usesSideThumbRail)
                          GfGlassIconButton.clear(
                            symbol: 'arrow-left',
                            tooltip: l10n.commonBack,
                            onPressed: () => Navigator.maybePop(context),
                          ),
                        const Spacer(),
                        ..._profileActions(context, l10n, glass: true),
                      ],
                    ),
                  ),
                ],
              ),
              _profileCard(headerProps),
              if (isOwn)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: GfGlassPillButton(
                      key: const ValueKey('profile-decorations-pill'),
                      symbol: 'palette',
                      label: l10n.decorationAppearance,
                      onPressed: () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => DecorationPage(
                              avatarUrl: user.avatarUrl,
                              name: user.nickname.isEmpty
                                  ? user.username
                                  : user.nickname,
                              username: user.username,
                            ),
                          ),
                        );
                        if (mounted) await _load();
                      },
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );

    final double headerBarHeight = topInset + 68;
    final Widget detailPane = Stack(
      key: const ValueKey('profile-stream-pane'),
      children: [
        TabSwipeSurface(
          index: selectedIndex,
          length: tabs.length,
          onChanged: (index) => _selectStream(tabs[index].key),
          tabSelectionDuration: GfMotion.duration(context, GfMotion.selection),
          child: GfScrollToTop(
            semanticLabel: l10n.commonBackToTop,
            controller: _active.scrollToTop,
            threshold: 360,
            builder: (context, _) => TabPageTransition(
              index: selectedIndex,
              length: tabs.length,
              retainInactivePages: false,
              pageKey: (index) => tabs[index].key,
              pageBuilder: (index, _) => _buildStreamScrollView(
                context: context,
                l10n: l10n,
                props: props,
                streamKey: tabs[index].key,
                topPadding: headerBarHeight + 8,
                refreshEdgeOffset: headerBarHeight,
                includeOverlapInjector: false,
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: GfScrollEdgeBlur(
            edge: GfScrollEdgePosition.top,
            style: GfScrollEdgeStyle.soft,
            baseColor: colors.canvasGrouped,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, topInset + 10, 16, 12),
              child: tabs.length >= 2
                  ? GfGlassSegmentedControl<String>(
                      key: const ValueKey('profile-stream-segmented'),
                      segments: [
                        for (final tab in tabs)
                          GfGlassSegment<String>(
                            value: tab.key,
                            label: tab.label ?? tab.key,
                            symbol: locks.containsKey(tab.key)
                                ? 'lock-filled'
                                : null,
                          ),
                      ],
                      selected: tabs[selectedIndex].key,
                      onSelected: _selectStream,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    );

    final Widget railSlot = SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 52, bottom: 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            GfGlassIconButton.regular(
              symbol: 'refresh-cw',
              tooltip: l10n.commonRefresh,
              onPressed: () => _load(streamKey: _stream),
            ),
            if (isOwn) ...[
              const SizedBox(height: 12),
              GfGlassIconButton.regular(
                symbol: 'pen-line',
                tooltip: l10n.settingsEditProfile,
                onPressed: () => _openProfileTool('/settings/profile?edit=1'),
              ),
            ],
            if (Navigator.canPop(context)) ...[
              const SizedBox(height: 12),
              GfGlassIconButton.regular(
                symbol: 'chevron-left',
                tooltip: l10n.commonBack,
                onPressed: () => Navigator.maybePop(context),
              ),
            ],
          ],
        ),
      ),
    );

    return GfAdaptiveSplitView(
      key: const ValueKey('profile-adaptive-split'),
      preset: GfSplitPreset.forum,
      metrics: metrics,
      masterBackgroundColor: colors.base100,
      detailBackgroundColor: colors.canvasGrouped,
      railSlot: railSlot,
      master: identityPane,
      detail: detailPane,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    ref.listen(offlineCacheEpochProvider, (previous, next) {
      if (previous == next) return;
      setState(_resetStreams);
      _load();
    });
    final scopeMetrics = FoldableLayoutScope.maybeOf(context);
    final nativeWindow =
        scopeMetrics?.nativeWindow ?? ref.watch(nativeWindowSnapshotProvider);
    final GfOpticalEnvironment opticalEnv =
        scopeMetrics?.opticalEnvironment ??
        ref.watch(opticalEnvironmentProvider);
    final railEdgeOverride = ref.watch(railEdgeOverrideProvider);
    final userClarity = ref.watch(glassClarityProvider);

    final scaffold = Scaffold(
      appBar:
          !widget.connectionsOnly &&
              (_page.isLoading || _page.valueOrNull != null)
          ? null
          : GfAppBar(
              centerTitle: false,
              title: _profileTitle(context, l10n),
              actions: _profileActions(context, l10n),
            ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final metrics = FoldableLayoutMetrics.fromContext(
            context,
            sizeOverride: constraints.biggest,
            nativeWindow: nativeWindow,
            opticalEnvironment: opticalEnv,
            userRailEdgeOverride: railEdgeOverride,
            userClarity: userClarity,
          );
          final bool useDuoSplit =
              !widget.connectionsOnly &&
              metrics.supportsSplitView &&
              metrics.textScale <= 1.5;

          final body = _page.when(
            loading: () => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: _profileLoading(context, l10n),
              ),
            ),
            error: (e, _) => Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: _isShellProfile
                    ? _ProfileErrorBody(
                        message: resolveErrorMessage(l10n, e),
                        onRetry: _load,
                        showLogin: _loginRequired,
                        l10n: l10n,
                      )
                    : GfErrorRetry(
                        message: resolveErrorMessage(l10n, e),
                        onRetry: _load,
                      ),
              ),
            ),
            data: (UserProfileProps props) {
              if (useDuoSplit) {
                return _buildDuoSplitProfile(
                  context: context,
                  l10n: l10n,
                  props: props,
                  metrics: metrics,
                );
              }
              final tabs = _tabs(props, l10n);
              final selectedIndex = tabs.indexWhere(
                (tab) => tab.key == _stream,
              );
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: TabSwipeSurface(
                    index: selectedIndex,
                    length: tabs.length,
                    onChanged: (index) => _selectStream(tabs[index].key),
                    tabSelectionDuration: GfMotion.duration(
                      context,
                      GfMotion.selection,
                    ),
                    child: GfScrollToTop(
                      semanticLabel: l10n.commonBackToTop,
                      controller: _active.scrollToTop,
                      threshold: 360,
                      builder: (context, controller) => NestedScrollView(
                        key: ValueKey('profile-$_profileGeneration'),
                        controller: controller,
                        headerSliverBuilder: (context, innerBoxIsScrolled) => [
                          if (!widget.connectionsOnly)
                            _immersiveHeader(context, _headerProps ?? props),
                          if (!widget.connectionsOnly)
                            SliverToBoxAdapter(
                              child: _profileCard(_headerProps ?? props),
                            ),
                          SliverToBoxAdapter(
                            child: GfDivider(
                              color: GfTheme.colorsOf(context).separator,
                            ),
                          ),
                          SliverOverlapAbsorber(
                            handle:
                                NestedScrollView.sliverOverlapAbsorberHandleFor(
                                  context,
                                ),
                            sliver: SliverPersistentHeader(
                              pinned: true,
                              delegate: ProfileTabsHeader(
                                height: ProfileTabs.heightFor(
                                  MediaQuery.textScalerOf(context),
                                ),
                                child: ProfileTabs(
                                  tabs: tabs,
                                  index: selectedIndex,
                                  locks: profileTabLocks(
                                    l10n,
                                    _active.props ?? props,
                                  ),
                                  onChanged: (selected) =>
                                      _selectStream(tabs[selected].key),
                                ),
                              ),
                            ),
                          ),
                        ],
                        body: TabPageTransition(
                          index: selectedIndex,
                          length: tabs.length,
                          retainInactivePages: false,
                          pageKey: (index) => tabs[index].key,
                          pageBuilder: (index, _) => Builder(
                            builder: (context) => _buildStreamScrollView(
                              context: context,
                              l10n: l10n,
                              props: props,
                              streamKey: tabs[index].key,
                              topPadding: 0,
                              refreshEdgeOffset: widget.connectionsOnly
                                  ? 0
                                  : MediaQuery.paddingOf(context).top + 56,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
          return GfFoldSafeArea(
            metrics: metrics,
            enabled: !useDuoSplit,
            child: body,
          );
        },
      ),
    );
    return GfStatusBarScrollToTop(
      controller: _active.scrollToTop,
      child: scaffold,
    );
  }

  Widget _profileLoading(BuildContext context, AppLocalizations l10n) {
    if (widget.connectionsOnly) {
      return const GfProfileConnectionsSkeleton(
        key: Key('profile-connections-skeleton'),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        const GfProfileSkeleton(),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  spacing: 8,
                  children: [
                    if (Navigator.canPop(context))
                      GfGlassIconButton.clear(
                        symbol: 'arrow-left',
                        tooltip: l10n.commonBack,
                        onPressed: () => Navigator.maybePop(context),
                      ),
                    const Spacer(),
                    ..._profileActions(context, l10n, glass: true),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _profileMetaRow({
    required List<(String, Uri, String?)> links,
    required String? joinedAt,
    required String? lastActive,
    required TextStyle textStyle,
    required AppLocalizations l10n,
  }) {
    final iconColor = GfTheme.colorsOf(context).iconMuted;

    Widget timestamp(String icon, String full) => Tooltip(
      message: full,
      excludeFromSemantics: true,
      child: Semantics(
        label: full,
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GfSymbol(icon, size: 14, color: iconColor),
              const SizedBox(width: 4),
              GfText(full, maxLines: 1, softWrap: false, style: textStyle),
            ],
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (_, constraints) => SizedBox(
        width: constraints.maxWidth,
        child: GfHorizontalScrollView(
          scrollViewKey: const ValueKey('profile-meta-row'),
          child: Row(
            key: const ValueKey('profile-meta-content'),
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              if (joinedAt != null) timestamp('calendar-days', joinedAt),
              if (joinedAt != null && lastActive != null)
                const SizedBox(width: 8),
              if (lastActive != null) timestamp('clock', lastActive),
              if ((joinedAt != null || lastActive != null) && links.isNotEmpty)
                const SizedBox(width: 8),
              for (final link in links)
                MergeSemantics(
                  child: Semantics(
                    label: link.$1,
                    button: true,
                    child: Tooltip(
                      message: link.$1,
                      excludeFromSemantics: true,
                      child: IconButton(
                        style: IconButton.styleFrom(
                          padding: EdgeInsets.zero,
                          fixedSize: const Size(24, 32),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        constraints: const BoxConstraints.tightFor(
                          width: 24,
                          height: 32,
                        ),
                        icon: GfSocialIcon(link.$3, size: 16),
                        onPressed: () async {
                          try {
                            if (!await launchUrl(
                              link.$2,
                              mode: LaunchMode.externalApplication,
                            )) {
                              throw StateError('Could not open profile link');
                            }
                          } catch (error) {
                            if (mounted) {
                              showGfToast(
                                context,
                                resolveErrorMessage(l10n, error),
                                error: true,
                              );
                            }
                          }
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profileCard(UserProfileProps props) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final UserCardPayload user = props.user;
    final colors = GfTheme.colorsOf(context);
    final Map<String, GfUserBadge> badges = <String, GfUserBadge>{};
    for (final badge in (user.displayBadges ?? user.badges.take(5))) {
      badges['earned:${badge.code}'] = GfUserBadge(
        label: badge.name,
        color: userBadgeColor(badge),
        icon: UserBadgeArtwork.medallion(badge, GfUserCard.badgeMedallionSize),
        description: badge.description,
        onTap: () => showUserBadgeDetails(context, badge),
      );
    }
    final links = publicProfileLinks(user);
    final joinedAt = user.createdAt.trim().isEmpty
        ? null
        : l10n.profileJoinedAt(formatDate(user.createdAt));
    final lastActive = user.lastActiveTime.trim().isEmpty
        ? null
        : l10n.profileLastActive(timeAgo(user.lastActiveTime, l10n: l10n));
    final metaStyle = GfTheme.typographyOf(
      context,
    ).caption.copyWith(color: colors.textSecondary);
    return GfUserCard(
      showHeader: false,
      detailsLabel: l10n.profileEditBasics,
      coverUrl: resolveApiAssetUrl(user.profileCoverUrl),
      avatarUrl: resolveApiAssetUrl(user.avatarUrl),
      avatarFrameColors: decorationColors(
        context,
        user.decoration?.avatarFrame,
      ),
      avatarFrameAssetUrl: decorationFrameAssetUrl(
        user.decoration?.avatarFrame,
      ),
      avatarFrameScale: user.decoration?.avatarFrame?.assetScale ?? 1.25,
      nicknameColors: decorationColors(context, user.decoration?.nicknameStyle),
      avatarBadge: _wornBadge(user),
      name: privateDisplayName(
        context,
        user.userId,
        user.username,
        user.nickname,
      ),
      nameBadges: [
        if (user.level case final level?)
          GfBadge(
            label: 'Lv.$level · ${rewardLevelLabel(l10n, level)}',
            radius: 4,
          ),
        if (user.isAdmin)
          GfBadge(
            label: l10n.profileRoleAdmin,
            variant: GfBadgeVariant.warning,
            radius: 4,
          ),
        if (user.isOnline)
          GfBadge(
            label: l10n.profileOnline,
            variant: GfBadgeVariant.success,
            icon: const GfSymbol('signal-stream', size: 12),
          ),
      ],
      username: user.username,
      bio: user.bio,
      signature: user.signature,
      details: links.isEmpty && joinedAt == null && lastActive == null
          ? null
          : _profileMetaRow(
              links: links,
              joinedAt: joinedAt,
              lastActive: lastActive,
              textStyle: metaStyle,
              l10n: l10n,
            ),
      coloredBadges: badges.values.toList(growable: false),
      stats: <(String, String)>[
        (l10n.profileFollowingCount, formatNumber(user.followingCount)),
        (l10n.profileFollowers, formatNumber(user.followerCount)),
        (l10n.profileLikes, formatNumber(user.likeReceivedCount)),
      ],
      statActions: {
        0: () => context.push('/u/${user.userId}/following'),
        1: () => context.push('/u/${user.userId}/followers'),
      },
    );
  }
}

class _ProfileErrorBody extends StatelessWidget {
  const _ProfileErrorBody({
    required this.message,
    required this.onRetry,
    required this.showLogin,
    required this.l10n,
  });

  final String message;
  final VoidCallback onRetry;
  final bool showLogin;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: 12, bottom: 32),
      children: <Widget>[
        GfErrorRetry(message: message, onRetry: onRetry),
        if (showLogin) ...<Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: GfButton(
              icon: const GfSymbol('user-round', size: 18),
              label: l10n.loginModeLogin,
              onPressed: () => context.push('/login'),
            ),
          ),
          const SizedBox(height: 12),
        ],
        _AccountShortcuts(l10n: l10n),
      ],
    );
  }
}

class _ProfileStreamSkeleton extends StatelessWidget {
  const _ProfileStreamSkeleton({this.connectionsOnly = false});
  final bool connectionsOnly;

  @override
  Widget build(BuildContext context) => SliverList.separated(
    itemCount: 3,
    separatorBuilder: (context, _) =>
        GfDivider(inset: 16, color: GfTheme.colorsOf(context).separator),
    itemBuilder: (_, _) =>
        GfProfileStreamRowSkeleton(connectionsOnly: connectionsOnly),
  );
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({
    super.key,
    required this.props,
    this.stickerLibrary,
    required this.selectedKey,
    required this.onFollow,
    required this.onReturn,
    required this.onInteraction,
    required this.onRepost,
    required this.interactionBusy,
  });

  final UserProfileProps props;
  final StickerLibrary? stickerLibrary;
  final String selectedKey;
  final ValueChanged<UserConnectionPayload> onFollow;
  final VoidCallback onReturn;
  final Set<_ContentKey> interactionBusy;
  final Future<bool> Function(_ContentKey, PostReturnState, bool, bool)
  onInteraction;
  final Future<bool> Function(TopicPayload, bool) onRepost;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    // Hidden sections arrive empty; say why instead of showing an empty list.
    final privacy = profileStreamVisibility(props, selectedKey);
    if (privacy != null && !privacy.visible) {
      final user = props.user;
      return SliverToBoxAdapter(
        child: ProfileSectionHidden(
          state: privacy,
          name: user.nickname.isNotEmpty ? user.nickname : user.username,
          returnTo: '/u/${user.userId}',
        ),
      );
    }
    return Consumer(
      builder: (context, ref, _) =>
          _streamRows(context, l10n, ref.watch(removedTopicsProvider)),
    );
  }

  Widget _streamRows(
    BuildContext context,
    AppLocalizations l10n,
    Set<int> removed,
  ) {
    return switch (selectedKey) {
      'badges' =>
        props.badges.isEmpty
            ? _empty('award', l10n.profileNoBadges)
            : _badgeGallery(context),
      'topics' => _topicRows(context, l10n, removed),
      'replies' => _replyRows(context, l10n, removed),
      'reposts' => _repostRows(context, l10n, removed),
      'likes' => _likeRows(context, l10n, removed),
      'bookmarks' => _bookmarkRows(context, l10n, removed),
      'following' => _connectionRows(
        context,
        props.following,
        l10n.profileEmptyFollowing,
      ),
      'followers' => _connectionRows(
        context,
        props.followers,
        l10n.profileEmptyFollowers,
      ),
      _ => _topicRows(context, l10n, removed),
    };
  }

  Widget _badgeGallery(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.crossAxisExtent - 32;
      final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = ((width + 12) / (148 * textScale + 12)).floor().clamp(
        1,
        4,
      );
      final rows = (props.badges.length / columns).ceil();
      return SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverList.separated(
          itemCount: rows,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, row) => IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var column = 0; column < columns; column++) ...[
                  if (column > 0) const SizedBox(width: 12),
                  Expanded(
                    child: row * columns + column >= props.badges.length
                        ? const SizedBox.shrink()
                        : _badgeCard(
                            context,
                            props.badges[row * columns + column],
                          ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _badgeCard(BuildContext context, UserBadgePayload badge) =>
      GfAchievementCard(
        title: badge.name,
        description: badge.description,
        color: userBadgeColor(badge),
        icon: UserBadgeArtwork.medallion(
          badge,
          GfAchievementCard.medallionSize,
        ),
        onTap: () => showUserBadgeDetails(context, badge),
      );

  Widget _empty(String symbol, String message) {
    return SliverToBoxAdapter(
      child: GfEmpty(symbol: symbol, message: message),
    );
  }

  Widget _replyRows(
    BuildContext context,
    AppLocalizations l10n,
    Set<int> removed,
  ) {
    final user = props.user;
    final replyAuthorName = privateDisplayName(
      context,
      user.userId,
      user.username,
      user.nickname,
    );
    final replyAvatarUrl = resolveApiAssetUrl(user.avatarUrl);
    final replyFrameColors = decorationColors(
      context,
      user.decoration?.avatarFrame,
    );
    final replyFrameAssetUrl = decorationFrameAssetUrl(
      user.decoration?.avatarFrame,
    );
    final replyFrameScale = user.decoration?.avatarFrame?.assetScale ?? 1.25;
    final replyNicknameColors = decorationColors(
      context,
      user.decoration?.nicknameStyle,
    );

    // Option B: server supports /u/:id/activity/replies with full parent context.
    if (props.activityTab == 'replies' || props.replies.isNotEmpty) {
      final replies = props.replies
          .where((item) => !removed.contains(item.topicId))
          .toList();
      if (replies.isEmpty) {
        return _empty('message-circle', l10n.profileEmptyReplies);
      }
      return SliverList.builder(
        itemCount: replies.length,
        itemBuilder: (BuildContext context, int index) {
          final reply = replies[index];
          final key = (true, reply.id);
          final parent = reply.parentAuthor;
          final parentUid = parent?.publicUid;
          final parentAuthorRoute = parentUid != null && parentUid.isNotEmpty
              ? '/a/$parentUid'
              : parent != null && parent.id > 0
              ? '/u/${parent.id}'
              : null;
          final parentName = parent == null
              ? ''
              : privateDisplayName(
                  context,
                  parent.id,
                  parent.username,
                  parent.nickname,
                );
          final route =
              profileActivityRoute(reply.url) ??
              (reply.postNo > 0
                  ? '/p/${reply.topicId}?postNo=${reply.postNo}'
                  : '/p/${reply.topicId}');
          final parentRoute =
              reply.parentPostNo != null && reply.parentPostNo! > 1
              ? '/p/${reply.topicId}?postNo=${reply.parentPostNo}'
              : '/p/${reply.topicId}';
          final replyingTo =
              reply.parentPostNo != null &&
                  reply.parentPostNo! > 1 &&
                  parent != null &&
                  parent.username.trim().isNotEmpty
              ? l10n.topicReplyTarget('@${parent.username}')
              : '';
          final known = reply.liked != null && reply.bookmarked != null;
          final state = (
            liked: reply.liked ?? false,
            bookmarked: reply.bookmarked ?? false,
            likeCount: reply.likeCount ?? 0,
          );
          return GfReplyThreadCard(
            replyAuthorName: replyAuthorName,
            replyAuthorUsername: user.username,
            replyAvatarUrl: replyAvatarUrl,
            replyAvatarFrameColors: replyFrameColors,
            replyAvatarFrameAssetUrl: replyFrameAssetUrl,
            replyAvatarFrameScale: replyFrameScale,
            replyNicknameColors: replyNicknameColors,
            replyExcerpt: reply.excerpt,
            replyTime: timeAgo(reply.createdAt, l10n: l10n),
            parentAuthorName: parentName,
            parentAuthorUsername: parent?.username ?? '',
            parentAvatarUrl: resolveApiAssetUrl(parent?.avatarUrl ?? ''),
            parentAvatarFrameColors: decorationColors(
              context,
              parent?.decoration?.avatarFrame,
            ),
            parentAvatarFrameAssetUrl: decorationFrameAssetUrl(
              parent?.decoration?.avatarFrame,
            ),
            parentAvatarFrameScale:
                parent?.decoration?.avatarFrame?.assetScale ?? 1.25,
            parentNicknameColors: decorationColors(
              context,
              parent?.decoration?.nicknameStyle,
            ),
            parentTime: reply.parentCreatedAt.trim().isEmpty
                ? ''
                : timeAgo(reply.parentCreatedAt, l10n: l10n),
            parentExcerpt: reply.parentExcerpt,
            topicTitle: reply.topicTitle,
            replyingToLabel: replyingTo,
            topicReplyCount: reply.topicReplyCount,
            topicViewCount: reply.topicViewCount,
            likeCount: reply.likeCount,
            liked: reply.liked,
            bookmarked: reply.bookmarked,
            likeLabel: l10n.topicLike,
            bookmarkLabel: reply.bookmarked == true
                ? l10n.topicBookmarked
                : l10n.topicBookmark,
            replyActionLabel: l10n.profileReplies,
            interactionBusy: interactionBusy.contains(key),
            onLike: known
                ? () => onInteraction(key, state, false, !reply.liked!)
                : null,
            onBookmark: known
                ? () => onInteraction(key, state, true, !reply.bookmarked!)
                : null,
            onParentAuthorTap: parentAuthorRoute == null
                ? null
                : () => context.push(parentAuthorRoute),
            onParentTap: () async {
              await context.push(parentRoute);
              onReturn();
            },
            onTap: () async {
              await context.push(route);
              onReturn();
            },
          );
        },
      );
    }

    // Graceful old-server fallback: server returned timeline activities; filter
    // comment actions (action == 5) and render with compact context upper node.
    final fallbackReplies = props.activities
        .where((item) => item.action == 5)
        .toList();
    if (fallbackReplies.isEmpty) {
      return _empty('message-circle', l10n.profileEmptyReplies);
    }
    return SliverList.builder(
      itemCount: fallbackReplies.length,
      itemBuilder: (BuildContext context, int index) {
        final activity = fallbackReplies[index];
        final route = _activityRoute(activity);
        final key = _activityKey(activity);
        final known =
            key != null &&
            activity.liked != null &&
            activity.bookmarked != null;
        final state = (
          liked: activity.liked ?? false,
          bookmarked: activity.bookmarked ?? false,
          likeCount: activity.likeCount ?? 0,
        );
        return GfReplyThreadCard(
          replyAuthorName: replyAuthorName,
          replyAuthorUsername: user.username,
          replyAvatarUrl: replyAvatarUrl,
          replyAvatarFrameColors: replyFrameColors,
          replyAvatarFrameAssetUrl: replyFrameAssetUrl,
          replyAvatarFrameScale: replyFrameScale,
          replyNicknameColors: replyNicknameColors,
          replyExcerpt: activity.contentPreview,
          replyTime: timeAgo(activity.createdAt, l10n: l10n),
          fallbackContextLabel: l10n.profileActionComment,
          likeCount: activity.likeCount,
          liked: activity.liked,
          bookmarked: activity.bookmarked,
          likeLabel: l10n.topicLike,
          bookmarkLabel: activity.bookmarked == true
              ? l10n.topicBookmarked
              : l10n.topicBookmark,
          replyActionLabel: l10n.profileReplies,
          interactionBusy: key != null && interactionBusy.contains(key),
          onLike: known
              ? () => onInteraction(key, state, false, !activity.liked!)
              : null,
          onBookmark: known
              ? () => onInteraction(key, state, true, !activity.bookmarked!)
              : null,
          onTap: route == null
              ? null
              : () async {
                  await context.push(route);
                  onReturn();
                },
        );
      },
    );
  }

  Widget _topicRows(
    BuildContext context,
    AppLocalizations l10n,
    Set<int> removed,
  ) {
    final topics = props.topics
        .where((item) => !removed.contains(item.id))
        .toList();
    if (topics.isEmpty) {
      return _empty('file-text', l10n.profileEmptyTopics);
    }
    SliverList build(Map<String, String> stickerUrlByName) =>
        SliverList.builder(
          itemCount: topics.length,
          itemBuilder: (BuildContext context, int index) {
            final topic = topics[index];
            final key = (false, topic.id);
            final known = topic.liked != null && topic.bookmarked != null;
            final state = (
              liked: topic.liked ?? false,
              bookmarked: topic.bookmarked ?? false,
              likeCount: topic.likeCount,
            );
            return buildTopicFeedCard(
              context,
              topic,
              stickerUrlByName: stickerUrlByName,
              onReturn: onReturn,
              onRepost: topic.reposted != null
                  ? (target) => onRepost(topic, target)
                  : null,
              onLike: known
                  ? (target) => onInteraction(key, state, false, target)
                  : null,
              onBookmark: known
                  ? (target) => onInteraction(key, state, true, target)
                  : null,
            );
          },
        );

    final StickerLibrary? library = stickerLibrary;
    return library == null
        ? build(const <String, String>{})
        : TopicStickerExcerpts(
            library: library,
            topics: props.topics,
            builder: build,
          );
  }

  Widget _repostRows(
    BuildContext context,
    AppLocalizations l10n,
    Set<int> removed,
  ) {
    final reposts = props.reposts
        .where((item) => !removed.contains(item.topic.id))
        .toList();
    if (reposts.isEmpty) {
      return _empty('repeat-2', l10n.profileEmptyReposts);
    }
    final user = props.user;
    final ownerName = privateDisplayName(
      context,
      user.userId,
      user.username,
      user.nickname,
    );
    final String repostLabel = props.isOwnProfile
        ? l10n.topicRepostedByYou
        : l10n.topicRepostedBy(ownerName);
    final GfColors colors = GfTheme.colorsOf(context);
    SliverList build(Map<String, String> stickerUrlByName) =>
        SliverList.builder(
          itemCount: reposts.length,
          itemBuilder: (BuildContext context, int index) {
            final UserRepostPayload repost = reposts[index];
            final TopicPayload topic = repost.topic;
            final key = (false, topic.id);
            final known = topic.liked != null && topic.bookmarked != null;
            final state = (
              liked: topic.liked ?? false,
              bookmarked: topic.bookmarked ?? false,
              likeCount: topic.likeCount,
            );
            return Column(
              key: ValueKey<String>('profile-repost-${repost.id}'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(36, 8, 14, 0),
                  child: Row(
                    children: <Widget>[
                      GfSymbol(
                        'repeat-2',
                        size: 13,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: GfText(
                          repostLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                buildTopicFeedCard(
                  context,
                  topic,
                  stickerUrlByName: stickerUrlByName,
                  onReturn: onReturn,
                  onRepost: topic.reposted != null
                      ? (target) => onRepost(topic, target)
                      : null,
                  onLike: known
                      ? (target) => onInteraction(key, state, false, target)
                      : null,
                  onBookmark: known
                      ? (target) => onInteraction(key, state, true, target)
                      : null,
                ),
              ],
            );
          },
        );

    final StickerLibrary? library = stickerLibrary;
    return library == null
        ? build(const <String, String>{})
        : TopicStickerExcerpts(
            library: library,
            topics: [for (final item in props.reposts) item.topic],
            builder: build,
          );
  }

  Widget _likeRows(
    BuildContext context,
    AppLocalizations l10n,
    Set<int> removed,
  ) {
    // The likes stream is topic-likes only: unlike merged bookmarks, its
    // payload carries no reply type/postNo, so a removed topic hides every
    // like row it owns — there is no reply-like exemption to mirror.
    final likes = props.likes
        .where((item) => !removed.contains(item.topicId))
        .toList();
    if (likes.isEmpty) {
      return _empty('heart', l10n.profileEmptyLikes);
    }
    return SliverList.builder(
      itemCount: likes.length,
      itemBuilder: (BuildContext context, int index) {
        final UserLikePayload like = likes[index];
        return _contentRow(
          context,
          author: like.author,
          title: like.title,
          excerpt: like.excerpt ?? '',
          thumbnail: like.thumbnailUrl ?? '',
          time: like.likedAt,
          route: '/p/${like.topicId}',
        );
      },
    );
  }

  Widget _bookmarkRows(
    BuildContext context,
    AppLocalizations l10n,
    Set<int> removed,
  ) {
    final bookmarks = props.bookmarks
        .where(
          (item) =>
              (item.type.toLowerCase() == 'post' && item.postNo != 1) ||
              !removed.contains(item.topicId),
        )
        .toList();
    if (bookmarks.isEmpty) {
      return _empty('bookmark', l10n.profileEmptyBookmarks);
    }
    return SliverList.builder(
      itemCount: bookmarks.length,
      itemBuilder: (BuildContext context, int index) {
        final UserBookmarkPayload bookmark = bookmarks[index];
        return _contentRow(
          context,
          author: bookmark.author,
          title: bookmark.title,
          excerpt: bookmark.excerpt ?? '',
          thumbnail: bookmark.thumbnailUrl ?? '',
          time: bookmark.bookmarkedAt,
          route: bookmark.postNo != null && bookmark.postNo! > 0
              ? '/p/${bookmark.topicId}?postNo=${bookmark.postNo}'
              : '/p/${bookmark.topicId}',
        );
      },
    );
  }

  Widget _connectionRows(
    BuildContext context,
    List<UserConnectionPayload> users,
    String emptyMessage,
  ) {
    if (users.isEmpty) return _empty('users-round', emptyMessage);
    return SliverList.builder(
      itemCount: users.length,
      itemBuilder: (BuildContext context, int index) => Consumer(
        builder: (context, ref, _) {
          final UserConnectionPayload user = users[index];
          final follow = ref.watch(userFollowStateProvider(user.id));
          final isFollowing = follow.following ?? (user.isFollowing ?? false);
          final mutual =
              isFollowing &&
              (follow.mutualFollowing ?? (user.isMutualFollowing ?? false));
          return GfConnectionRow(
            avatarUrl: resolveApiAssetUrl(user.avatarUrl),
            avatarFrameColors: decorationColors(
              context,
              user.decoration?.avatarFrame,
            ),
            avatarFrameAssetUrl: decorationFrameAssetUrl(
              user.decoration?.avatarFrame,
            ),
            avatarFrameScale: user.decoration?.avatarFrame?.assetScale ?? 1.25,
            nicknameColors: decorationColors(
              context,
              user.decoration?.nicknameStyle,
            ),
            name: privateDisplayName(
              context,
              user.id,
              user.username,
              user.nickname,
            ),
            username: user.username,
            bio: user.bio,
            action: user.isSelf || user.isFollowing == null
                ? null
                : GfFollowButton(
                    following: isFollowing,
                    label: isFollowing
                        ? (mutual
                              ? AppLocalizations.of(
                                  context,
                                ).profileMutualFollowing
                              : AppLocalizations.of(context).profileFollowing)
                        : AppLocalizations.of(context).profileFollow,
                    symbol: mutual ? 'user-round-check' : null,
                    busy: follow.busy,
                    onPressed: () => onFollow(user),
                  ),
            onTap: () => context.push('/u/${user.id}'),
          );
        },
      ),
    );
  }

  Widget _contentRow(
    BuildContext context, {
    required UserBriefPayload? author,
    required String title,
    required String excerpt,
    required String thumbnail,
    required String time,
    required String route,
  }) => GfContentRow(
    author: author == null
        ? ''
        : privateDisplayName(
            context,
            author.id,
            author.username,
            author.nickname,
          ),
    avatarUrl: resolveApiAssetUrl(author?.avatarUrl ?? ''),
    avatarFrameColors: decorationColors(
      context,
      author?.decoration?.avatarFrame,
    ),
    avatarFrameAssetUrl: decorationFrameAssetUrl(
      author?.decoration?.avatarFrame,
    ),
    avatarFrameScale: author?.decoration?.avatarFrame?.assetScale ?? 1.25,
    nicknameColors: decorationColors(
      context,
      author?.decoration?.nicknameStyle,
    ),
    title: title,
    text: excerpt,
    thumbnailUrl: resolveApiAssetUrl(thumbnail),
    time: timeAgo(time, l10n: AppLocalizations.of(context)),
    onAuthorTap: author == null || author.id <= 0
        ? null
        : () => context.push('/u/${author.id}'),
    onTap: () => context.push(route),
  );

  String? _activityRoute(UserActivityPayload activity) {
    final route = profileActivityRoute(activity.url);
    if (route != null) return route;
    if (activity.subjectType == 'topic' && activity.subjectId > 0) {
      return '/p/${activity.subjectId}';
    }
    return null;
  }
}

class _AccountShortcuts extends StatelessWidget {
  const _AccountShortcuts({required this.l10n});

  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: GfCardList(
        children: <Widget>[
          GfSettingRow(
            symbol: 'settings',
            title: l10n.settingsTitle,
            onTap: () => context.push('/settings'),
          ),
          GfSettingRow(
            symbol: 'bell',
            title: l10n.notificationsTitle,
            onTap: () => context.go('/notifications'),
          ),
          GfSettingRow(
            symbol: 'file-text',
            title: l10n.draftsTitle,
            onTap: () => context.push('/drafts'),
          ),
        ],
      ),
    );
  }
}
