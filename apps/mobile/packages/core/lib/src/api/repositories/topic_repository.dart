import '../../gen/search.dart';
import '../../gen/topic.dart';
import '../../gen/mention_target.dart';
import '../gf_api_client.dart';
import '../feed_telemetry.dart';
import 'post_repository.dart';

import 'package:dio/dio.dart';

/// 话题相关接口:搜索、帖子窗口、写话题、话题状态、点赞/收藏/关注。
class TopicRepository {
  TopicRepository(this._client);

  final GfApiClient _client;

  /// 搜索(q/scope/page)。注意:蜜罐字段(website)绝不发送。
  Future<SearchPageProps> search({
    required String query,
    String scope = '',
    int page = 1,
    CancelToken? cancelToken,
  }) {
    return _client.get<SearchPageProps>(
      '/api/forum/search',
      cancelToken: cancelToken,
      queryParameters: {
        'q': query,
        if (scope.isNotEmpty) 'scope': scope,
        'page': page,
      },
      parser: (json) => SearchPageProps.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Search public human and Agent identities for editor autocomplete only.
  Future<List<MentionTarget>> mentionTargets({
    required String query,
    int limit = 20,
    CancelToken? cancelToken,
  }) {
    return _client.get<List<MentionTarget>>(
      '/api/forum/mention-targets',
      cancelToken: cancelToken,
      queryParameters: {'q': query, 'limit': limit},
      parser: (json) => (json as List<dynamic>)
          .map((item) => MentionTarget.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }

  /// 帖子窗口(游标分页)。
  Future<PostWindowPayload> getPostWindow({
    required int topicId,
    int? anchorPostId,
    int? anchorPostNo,
    int? beforePostNo,
    int? afterPostNo,
    int? limit,
  }) {
    return _client.get<PostWindowPayload>(
      '/api/forum/posts/window',
      queryParameters: {
        'topicId': topicId,
        'anchorPostId': ?anchorPostId,
        'anchorPostNo': ?anchorPostNo,
        'beforePostNo': ?beforePostNo,
        'afterPostNo': ?afterPostNo,
        'limit': ?limit,
      },
      parser: (json) =>
          PostWindowPayload.fromJson(json as Map<String, dynamic>),
    );
  }

  /// 创建/编辑话题,成功返回 topicId。
  Future<int> writeTopic({
    required int topicId,
    required String title,
    required String content,
    required List<int> categoryIds,
    required int topicStatus,
    int contentType = 3,
    List<String>? images,
    int? quoteTopicId,
    String? captchaId,
    String? captchaCode,
    String? identity,
  }) async {
    final WriteTopicResult result = await writeTopicResult(
      topicId: topicId,
      title: title,
      content: content,
      categoryIds: categoryIds,
      topicStatus: topicStatus,
      contentType: contentType,
      images: images,
      quoteTopicId: quoteTopicId,
      captchaId: captchaId,
      captchaCode: captchaCode,
      identity: identity,
    );
    return result.id;
  }

  /// 创建/编辑话题并保留成功信封元数据:内容转入人工审核(敏感词或 AI 图文
  /// 审查,issue #975)时 [WriteTopicResult.pendingReview] 为 true。
  Future<WriteTopicResult> writeTopicResult({
    required int topicId,
    required String title,
    required String content,
    required List<int> categoryIds,
    required int topicStatus,
    int contentType = 3,
    bool agentRepliesDisabled = false,
    List<String>? images,
    int? quoteTopicId,
    String? captchaId,
    String? captchaCode,
    String? identity,
  }) async {
    final response = await _client.postEnvelope<int>(
      '/api/forum/topics/write',
      body: {
        'identity': ?identity,
        'topicId': topicId,
        'title': title,
        'content': content,
        'categoryId': categoryIds,
        'topicStatus': topicStatus,
        if (topicId == 0) 'agentRepliesDisabled': agentRepliesDisabled,
        'contentType': contentType == 0 ? 3 : contentType,
        'images': ?images,
        if (quoteTopicId != null && quoteTopicId > 0)
          'quoteTopicId': quoteTopicId,
        if (captchaId != null && captchaId.isNotEmpty) 'captchaId': captchaId,
        if (captchaCode != null && captchaCode.isNotEmpty)
          'captchaCode': captchaCode,
      },
      parser: (json) => json is int ? json : (json as num?)?.toInt() ?? topicId,
    );
    return WriteTopicResult(
      id: response.result ?? topicId,
      pendingReview: isPendingReviewCode(response.messageCode),
      checking: response.messageCode == checkingMessageCode,
    );
  }

  /// 更新话题状态(0 普通 / 1 置顶)。
  Future<bool> updateTopicStatus({
    required int topicId,
    required int topicStatus,
  }) async {
    await _client.post<Object?>(
      '/api/forum/topics/status',
      body: {'topicId': topicId, 'topicStatus': topicStatus},
    );
    return true;
  }

  Future<void> deleteTopic({required int topicId}) async {
    await _client.post<Object?>(
      '/api/forum/topics/delete',
      body: {'topicId': topicId},
    );
  }

  Future<({int topicId, bool solved})> setPostSolution({
    required int postId,
    required bool solved,
  }) async {
    final result = await _client.post<Object?>(
      '/api/forum/posts/solution',
      body: {'postId': postId, 'solved': solved},
    );
    if (result is Map<String, dynamic>) {
      final topicId = (result['topicId'] as num?)?.toInt();
      final topicSolved = result['solved'];
      if (topicId != null && topicSolved is bool) {
        return (topicId: topicId, solved: topicSolved);
      }
    }
    throw StateError('invalid post solution response');
  }

  Future<void> updateAgentReplies({
    required int topicId,
    required bool disabled,
  }) async {
    await _client.post<Object?>(
      '/api/forum/topics/agent-replies',
      body: {'topicId': topicId, 'agentRepliesDisabled': disabled},
    );
  }

  Future<void> moderate({required int topicId, required bool ban}) async {
    await _client.post<Object?>(
      '/api/forum/moderation/topic-status',
      body: {'topicId': topicId, 'action': ban ? 'ban' : 'unban'},
    );
  }

  /// action: 1 点赞, 2 取消点赞。
  Future<bool> likeTopic({
    required int topicId,
    required int action,
    TopicPayload? feedTopic,
  }) async {
    await _client.post<Object?>(
      '/api/forum/topics/like',
      body: {'topicId': topicId, 'action': action},
      headers: feedTopic == null
          ? null
          : FeedTelemetry.instance.headers(
              '/api/forum/topics/like',
              topic: feedTopic,
            ),
    );
    return true;
  }

  /// action: 1 转发, 2 取消转发。返回服务端应用后的状态与最新转发数。
  Future<({bool reposted, int repostCount})> repostTopic({
    required int topicId,
    required int action,
    TopicPayload? feedTopic,
  }) async {
    final result = await _client.post<Object?>(
      '/api/forum/topics/repost',
      body: {'topicId': topicId, 'action': action},
      headers: feedTopic == null
          ? null
          : FeedTelemetry.instance.headers(
              '/api/forum/topics/repost',
              topic: feedTopic,
            ),
    );
    if (result is Map<String, dynamic>) {
      return (
        reposted: result['reposted'] == true,
        repostCount: (result['repostCount'] as num?)?.toInt() ?? 0,
      );
    }
    return (reposted: action == 1, repostCount: 0);
  }

  /// action: 1 收藏, 2 取消收藏。
  Future<bool> bookmarkTopic({
    required int topicId,
    required int action,
    TopicPayload? feedTopic,
  }) async {
    await _client.post<Object?>(
      '/api/forum/topics/bookmark',
      body: {'topicId': topicId, 'action': action},
      headers: feedTopic == null
          ? null
          : FeedTelemetry.instance.headers(
              '/api/forum/topics/bookmark',
              topic: feedTopic,
            ),
    );
    return true;
  }

  /// action: 1 关注, 2 取消关注。
  Future<bool> watchTopic({required int topicId, required int action}) async {
    await _client.post<Object?>(
      '/api/forum/topics/watch',
      body: {'topicId': topicId, 'action': action},
    );
    return true;
  }

  /// 关注/取消关注用户。isFollowing 为 true 表示当前已关注(取消),否则关注。
  /// 返回服务端应用后的状态，供按钮立即展示「已互关」（issue #1320）。
  Future<({bool isFollowing, bool isMutualFollowing})> followUser({
    required int userId,
    required bool isFollowing,
  }) async {
    final result = await _client.post<Object?>(
      '/api/forum/follow-user',
      body: {'id': userId, 'action': isFollowing ? 2 : 1},
    );
    if (result is Map<String, dynamic>) {
      return (
        isFollowing: result['isFollowing'] == true,
        isMutualFollowing: result['isMutualFollowing'] == true,
      );
    }
    // 旧服务端返回裸 true：保持乐观值，互关留给下次读取。
    return (isFollowing: !isFollowing, isMutualFollowing: false);
  }
}
