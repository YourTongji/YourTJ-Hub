import '../../gen/page.dart';
import '../gf_api_client.dart';
import '../feed_telemetry.dart';

import 'package:dio/dio.dart';

/// 页面级数据通道:请求头 X-Goose-Page: true 时,
/// 页面路由(/, /p/post/:id, /c/:slug/:id, /u/:userId 等)直接返回 PagePayload JSON。
class PageRepository {
  PageRepository(this._client, {this._onPage});
  final void Function(PagePayload)? _onPage;

  final GfApiClient _client;

  static const _headers = {
    GfApiClient.pageRequestHeader: 'true',
    'X-Goose-Feed-Version': '2',
  };

  Future<PagePayload> fetch(String path, {CancelToken? cancelToken}) async {
    final payload = await _client.get<PagePayload>(
      path,
      cancelToken: cancelToken,
      headers: _headers,
      parser: (json) => PagePayload.fromJson(json as Map<String, dynamic>),
    );
    _onPage?.call(payload);
    FeedTelemetry.instance.bindAccount(payload.layout.viewer.id);
    final match = RegExp(r'^/p/post/(\d+)').firstMatch(path);
    if (match != null) {
      FeedTelemetry.instance.beginDetail(int.parse(match.group(1)!));
    }
    return payload;
  }

  /// 首页。sort: hot | latest | ...(与 web 端一致)。
  Future<PagePayload> home({String sort = '', CancelToken? cancelToken}) {
    return fetch(sort.isEmpty ? '/' : '/?sort=$sort', cancelToken: cancelToken);
  }

  /// 话题详情页。
  Future<PagePayload> topicDetail(int topicId, {int? postNo}) {
    return fetch(
      postNo == null ? '/p/post/$topicId' : '/p/post/$topicId/$postNo',
    );
  }

  /// 分类页。
  Future<PagePayload> category(String slug, int id, {String sort = ''}) {
    return fetch(sort.isEmpty ? '/c/$slug/$id' : '/c/$slug/$id/l/$sort');
  }

  /// 用户主页。
  Future<PagePayload> userProfile(int userId, {String section = ''}) {
    return fetch(section.isEmpty ? '/u/$userId' : '/u/$userId/$section');
  }
}
