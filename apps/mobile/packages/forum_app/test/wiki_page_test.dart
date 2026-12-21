import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/link_navigation.dart';
import 'package:forum_app/src/pages/wiki/wiki_home_page.dart';
import 'package:forum_app/src/pages/wiki/wiki_page.dart';
import 'package:forum_app/src/providers.dart';

import 'fixtures/page_fixtures.dart';
import 'fixtures/folded_duo.dart';

/// 测试用内存 TokenStorage。
class _MemoryTokenStorage implements TokenStorage {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String token) async {}

  @override
  Future<void> clear() async {}
}

/// 首页假仓库:固定返回一组 namespace + recent。
class _FakeWikiRepository extends WikiRepository {
  _FakeWikiRepository(super.client, {required this.data});

  final WikiHomeData data;
  int homeCalls = 0;

  @override
  Future<WikiHomeData> home() async {
    homeCalls++;
    return data;
  }
}

/// 页面通道假仓库:按请求路径返回固定 PagePayload;可配置前 N 次失败。
class _FakePageRepository extends PageRepository {
  _FakePageRepository(
    super.client, {
    required this.payloads,
    this.failuresBeforeSuccess = 0,
  });

  final Map<String, PagePayload> payloads;
  final List<String> fetchedPaths = <String>[];
  int failuresBeforeSuccess;

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    fetchedPaths.add(path);
    if (failuresBeforeSuccess > 0) {
      failuresBeforeSuccess--;
      throw const NetworkException(fallbackMessage: 'network unavailable');
    }
    return payloads[path]!;
  }
}

Map<String, dynamic> _pageJson(Map<String, dynamic> page) => <String, dynamic>{
  'component': 'wiki.detail',
  'props': <String, dynamic>{
    'page': page,
    'contributors': <Object>[],
    'hotTopics': <Object>[],
  },
  'meta': <String, dynamic>{'title': page['title']},
  'layout': minimalLayoutJson(),
  'url': '/wiki/${page['path']}',
  'version': '1.0',
};

PagePayload _detailPayload({
  required String path,
  required String title,
  bool canEdit = true,
  String editUrl = 'https://github.com/yourtj/wiki/edit/main/guide/start.md',
  String? content,
}) {
  return PagePayload.fromJson(
    _pageJson(<String, dynamic>{
      'id': 11,
      'topicId': 0,
      'namespace': 'guide',
      'path': path,
      'title': title,
      'content':
          content ??
          '<h2 id="intro">介绍</h2><p>欢迎阅读 wiki 正文。</p><h3 id="details">细节说明</h3>',
      'toc': <Map<String, dynamic>>[
        <String, dynamic>{'level': 2, 'id': 'intro', 'text': '介绍'},
        <String, dynamic>{'level': 3, 'id': 'details', 'text': '细节说明'},
      ],
      'updatedAt': '2026-08-10T15:00:00+08:00',
      'likeCount': 5,
      'viewCount': 42,
      'postCount': 0,
      'liked': false,
      'bookmarked': false,
      'watched': false,
      'canEdit': canEdit,
      'publishedRevisionNo': 0,
      if (canEdit) 'editUrl': editUrl,
      'historyUrl': '',
    }),
  );
}

WikiHomeData _homeData() => WikiHomeData.fromJson(<String, dynamic>{
  'namespaces': <Map<String, dynamic>>[
    <String, dynamic>{
      'name': '指南',
      'description': '社区使用指南',
      'sortOrder': 10,
      'pageCount': 3,
      'updatedAt': '2026-08-10T15:00:00+08:00',
      'firstPagePath': 'guide/getting-started',
    },
  ],
  'recent': <Map<String, dynamic>>[
    <String, dynamic>{
      'pageId': 1001,
      'path': 'guide/content',
      'title': '内容规范',
      'updatedAt': '2026-08-10T14:00:00+08:00',
    },
  ],
});

GfApiClient _client() => GfApiClient(
  dio: Dio(),
  tokenStorage: _MemoryTokenStorage(),
  baseUrl: 'http://fake.local',
);

/// 点击正文链接文字字形处:fwfh 的块级 RichText 占满整行宽度,链接文字
/// 靠左,tap 中心点落在文字右侧空白处不会命中识别器,须点文字起始处。
Future<void> _tapLinkText(WidgetTester tester, Finder finder) async {
  final Rect rect = tester.getRect(finder);
  await tester.tapAt(Offset(rect.left + 12, rect.center.dy));
}

Future<GoRouter> _pumpApp(
  WidgetTester tester, {
  required _FakePageRepository pages,
  _FakeWikiRepository? wiki,
  String initialLocation = '/',
}) async {
  final _FakeWikiRepository wikiRepo =
      wiki ??
      _FakeWikiRepository(
        _client(),
        data: WikiHomeData.fromJson(<String, dynamic>{
          'namespaces': <Object>[],
          'recent': <Object>[],
        }),
      );
  final GoRouter router = GoRouter(
    initialLocation: initialLocation,
    routes: <RouteBase>[
      GoRoute(path: '/', builder: (_, _) => const WikiHomePage()),
      GoRoute(path: '/wiki', builder: (_, _) => const WikiHomePage()),
      GoRoute(
        path: '/search',
        builder: (_, state) => Scaffold(body: Text('search:${state.uri}')),
      ),
      GoRoute(
        // 与生产 router.dart 对齐:参数名 wikiPath、锚点经 state.uri.fragment
        // 解码后传入(URI fragment 保留 percent-encoded 态)。
        path: '/wiki/:wikiPath(.*)',
        builder: (BuildContext context, GoRouterState state) => WikiPage(
          wikiPath: state.pathParameters['wikiPath'] ?? '',
          initialAnchor: decodeWikiAnchor(state.uri.fragment),
        ),
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        apiClientProvider.overrideWithValue(_client()),
        pageRepositoryProvider.overrideWithValue(pages),
        wikiRepositoryProvider.overrideWithValue(wikiRepo),
      ],
      child: MaterialApp.router(
        theme: gfThemeData(Brightness.light),
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
      ),
    ),
  );
  await tester.pumpAndSettle();

  return router;
}

void main() {
  tearDown(LinkNavigation.clearSessionTrust);
  testWidgets('wide Wiki home puts namespaces beside recent documents', (
    tester,
  ) async {
    final wiki = _FakeWikiRepository(_client(), data: _homeData());
    final pages = _FakePageRepository(_client(), payloads: {});
    await tester.binding.setSurfaceSize(largeTabletSize);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pumpApp(tester, pages: pages, wiki: wiki);
    expect(find.byKey(const Key('wiki-namespace-sidebar')), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('指南')).dx,
      lessThan(tester.getTopLeft(find.text('内容规范')).dx),
    );
    await tester.binding.setSurfaceSize(const Size(500, 800));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('wiki-namespace-sidebar')), findsNothing);
    expect(find.text('指南'), findsOneWidget);
    await tester.binding.setSurfaceSize(largeTabletSize);
    await tester.pumpAndSettle();
    expect(wiki.homeCalls, 1);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('wiki-namespace-sidebar')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide Wiki keeps its TOC and HTML controller through resizing', (
    tester,
  ) async {
    final pages = _FakePageRepository(
      _client(),
      payloads: {
        '/wiki/guide/start': _detailPayload(
          path: 'guide/start',
          title: '开始',
          content:
              '<h2 id="intro">介绍</h2>'
              '${List.filled(30, '<p>占位段落。</p>').join()}'
              '<h3 id="details">细节说明</h3>',
        ),
      },
    );
    await tester.binding.setSurfaceSize(largeTabletSize);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/start',
    );
    expect(find.byKey(const Key('wiki-toc-sidebar')), findsOneWidget);
    final view = tester.widget<ListView>(
      find.byKey(const Key('wiki-page-scroll')),
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('wiki-toc-sidebar')),
        matching: find.text('细节说明'),
      ),
    );
    await tester.pumpAndSettle();
    expect(view.controller!.offset, greaterThan(0));
    final offset = view.controller!.offset;
    await tester.binding.setSurfaceSize(const Size(500, 800));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('wiki-toc-sidebar')), findsNothing);
    expect(
      tester
          .widget<ListView>(find.byKey(const Key('wiki-page-scroll')))
          .controller,
      same(view.controller),
    );
    expect(view.controller!.offset, closeTo(offset, 1));
    await tester.binding.setSurfaceSize(largeTabletSize);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('wiki-toc-sidebar')), findsOneWidget);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('wiki-toc-sidebar')), findsNothing);
    expect(pages.fetchedPaths, ['/wiki/guide/start']);
    expect(router.state.uri.path, '/wiki/guide/start');
    expect(tester.takeException(), isNull);
  });

  testWidgets('encoded same-page anchors scroll without opening another page', (
    tester,
  ) async {
    final pages = _FakePageRepository(
      _client(),
      payloads: {
        '/wiki/guide/start': _detailPayload(
          path: 'guide/start',
          title: '开始',
          content:
              '<p><a href="#%E7%94%B3%E8%AF%B7%E6%9D%A1%E4%BB%B6">跳到申请条件</a></p>'
              '${List.filled(30, '<p>占位段落。</p>').join()}'
              '<h2 id="申请条件">申请条件</h2>',
        ),
      },
    );
    final router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/start',
    );
    await _tapLinkText(
      tester,
      find.textContaining('跳到申请条件', findRichText: true),
    );
    await tester.pumpAndSettle();
    final view = tester.widget<ListView>(
      find.byKey(const Key('wiki-page-scroll')),
    );
    expect(view.controller!.offset, greaterThan(0));
    expect(router.state.uri.path, '/wiki/guide/start');
    expect(pages.fetchedPaths, ['/wiki/guide/start']);
  });
  for (final url in [
    'https://en.wikipedia.org/wiki/Tongji_University',
    '//en.wikipedia.org/wiki/Tongji_University',
    'http://fake.local:8080/wiki/guide/start',
    'https://fake.local/wiki/guide/start',
  ]) {
    testWidgets('external wiki link keeps its origin: $url', (tester) async {
      final pages = _FakePageRepository(
        _client(),
        payloads: {
          '/wiki/guide/start': _detailPayload(
            path: 'guide/start',
            title: '开始',
            content: '<p><a href="$url">维基百科</a></p>',
          ),
        },
      );
      final opened = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async {
          if (call.method == 'launch') {
            opened.add((call.arguments as Map)['url'] as String);
          }
          return true;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          null,
        ),
      );
      final router = await _pumpApp(
        tester,
        pages: pages,
        initialLocation: '/wiki/guide/start',
      );
      await _tapLinkText(
        tester,
        find.textContaining('维基百科', findRichText: true),
      );
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/wiki/guide/start');
      expect(find.text('即将离开 YourTJ'), findsOneWidget);
      expect(opened, isEmpty);
      await tester.tap(find.text('继续访问'));
      await tester.pumpAndSettle();
      expect(opened, [Uri.parse('http://fake.local').resolve(url).toString()]);
      expect(pages.fetchedPaths, ['/wiki/guide/start']);
    });
  }

  testWidgets('wiki attachment opens its real URL instead of loading a page', (
    tester,
  ) async {
    const path = '/wiki/_assets/guide/a%20b.pdf?download=1#page=2';
    final pages = _FakePageRepository(
      _client(),
      payloads: {
        '/wiki/guide/start': _detailPayload(
          path: 'guide/start',
          title: '开始',
          content: '<p><a href="$path">下载讲义</a></p>',
        ),
      },
    );
    final opened = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        if (call.method == 'launch') {
          opened.add((call.arguments as Map)['url'] as String);
        }
        return true;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        null,
      ),
    );
    final router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/start',
    );
    await _tapLinkText(tester, find.textContaining('下载讲义', findRichText: true));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/wiki/guide/start');
    expect(opened, ['http://fake.local$path']);
    expect(pages.fetchedPaths, ['/wiki/guide/start']);
  });

  testWidgets('failed attachment launch keeps reading and exposes failure', (
    tester,
  ) async {
    final pages = _FakePageRepository(
      _client(),
      payloads: {
        '/wiki/guide/start': _detailPayload(
          path: 'guide/start',
          title: '开始',
          content: '<p><a href="/wiki/_assets/guide.pdf">下载讲义</a></p>',
        ),
      },
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (_) async => false,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        null,
      ),
    );
    final router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/start',
    );
    await _tapLinkText(tester, find.textContaining('下载讲义', findRichText: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(router.state.uri.path, '/wiki/guide/start');
    expect(find.text('无法打开链接，请重试。'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('wiki root link opens the native overview', (tester) async {
    final pages = _FakePageRepository(
      _client(),
      payloads: {
        '/wiki/guide/start': _detailPayload(
          path: 'guide/start',
          title: '开始',
          content: '<p><a href="/wiki">知识库首页</a></p>',
        ),
      },
    );
    final router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/start',
    );
    await _tapLinkText(
      tester,
      find.textContaining('知识库首页', findRichText: true),
    );
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/wiki');
    expect(pages.fetchedPaths, ['/wiki/guide/start']);
  });

  testWidgets('same-origin page links retain query and anchor', (tester) async {
    final pages = _FakePageRepository(
      _client(),
      payloads: {
        '/wiki/guide/start': _detailPayload(
          path: 'guide/start',
          title: '开始',
          content: '<p><a href="/wiki/guide/details?tab=2#intro">阅读详情</a></p>',
        ),
        '/wiki/guide/details': _detailPayload(
          path: 'guide/details',
          title: '详情',
        ),
      },
    );
    final router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/start',
    );
    await _tapLinkText(tester, find.textContaining('阅读详情', findRichText: true));
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/wiki/guide/details?tab=2#intro');
    expect(find.text('详情'), findsOneWidget);
  });

  testWidgets('wiki 首页渲染命名空间卡片与最近更新并可进入详情', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/content': _detailPayload(
          path: 'guide/content',
          title: '内容规范',
        ),
      },
    );
    final _FakeWikiRepository wiki = _FakeWikiRepository(
      _client(),
      data: _homeData(),
    );
    final GoRouter router = await _pumpApp(tester, pages: pages, wiki: wiki);

    // 首页结构:命名空间区 + 最近更新区。
    expect(wiki.homeCalls, 1);
    expect(find.text('内容分类'), findsOneWidget);
    expect(find.text('指南'), findsOneWidget);
    expect(find.text('社区使用指南'), findsOneWidget);
    expect(find.text('最近更新'), findsOneWidget);
    expect(find.text('内容规范'), findsOneWidget);
    expect(find.text('guide/content'), findsNothing);

    // 点最近更新条目 → 以 wiki 路径推入详情页并走页面通道。
    await tester.tap(find.text('内容规范'));
    await tester.pumpAndSettle();

    expect(pages.fetchedPaths, <String>['/wiki/guide/content']);
    expect(find.text('内容规范'), findsOneWidget);
    expect(router.state.uri.path, '/wiki/guide/content');
  });

  testWidgets('Wiki search entries open global search scoped to the Wiki', (
    tester,
  ) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/content': _detailPayload(
          path: 'guide/content',
          title: '内容规范',
        ),
      },
    );
    final GoRouter router = await _pumpApp(
      tester,
      pages: pages,
      wiki: _FakeWikiRepository(_client(), data: _homeData()),
    );
    await tester.tap(find.text('搜索校园知识'));
    await tester.pumpAndSettle();
    expect(router.state.uri.toString(), '/search?scope=wiki');
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('内容规范').hitTestable());
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/wiki/guide/content');
    // The search action moves between the floating bar and the side rail.
    // Check the actual labeled control after resizing the same article.
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final (size, usesRail) in const [
      (duoCoverSize, false),
      (duoLandscapeSize, true),
      (duoInnerPortraitSize, false),
      (Size(402, 874), false),
    ]) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpAndSettle();
      final action = usesRail
          ? find.byTooltip('搜索')
          : find.descendant(
              of: find.byKey(WikiPage.floatingActionBarKey),
              matching: find.text('搜索'),
            );
      await tester.tap(action.hitTestable());
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), '/search?scope=wiki');
      router.pop();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/wiki/guide/content');
    }
  });

  testWidgets('wiki 详情渲染标题、HTML 正文与 meta 脚注', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/getting-started': _detailPayload(
          path: 'guide/getting-started',
          title: '快速开始',
        ),
      },
    );
    await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/getting-started',
    );

    expect(pages.fetchedPaths, <String>['/wiki/guide/getting-started']);
    expect(find.text('快速开始'), findsOneWidget);
    // 正文是服务端渲染 HTML(标题 + 段落)。
    expect(
      find.textContaining('欢迎阅读 wiki 正文', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('介绍', findRichText: true), findsWidgets);
    // meta 脚注:更新时间 + 浏览数 + 点赞数。
    // The server's +08:00 timestamp must be displayed in the device's zone,
    // including UTC on CI. Keep this expectation independent of the formatter.
    final localUpdatedAt = DateTime.utc(2026, 8, 10, 7).toLocal();
    final expectedUpdatedAt = localUpdatedAt
        .toIso8601String()
        .substring(0, 16)
        .replaceFirst('T', ' ');
    expect(find.text(expectedUpdatedAt), findsOneWidget);
    expect(find.text('42 次浏览'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
  });

  testWidgets('目录 sheet 列出 toc 条目', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/getting-started': _detailPayload(
          path: 'guide/getting-started',
          title: '快速开始',
        ),
      },
    );
    await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/getting-started',
    );

    await tester.tap(find.text('目录'));
    await tester.pumpAndSettle();

    expect(find.text('目录'), findsWidgets);
    expect(find.text('介绍'), findsOneWidget);
    expect(find.text('细节说明'), findsOneWidget);

    // 点击遮罩关闭 sheet。
    await tester.tapAt(const Offset(400, 60));
    await tester.pumpAndSettle();
    expect(find.text('细节说明'), findsNothing);
  });

  testWidgets('wiki 详情加载失败展示错误与重试', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/getting-started': _detailPayload(
          path: 'guide/getting-started',
          title: '快速开始',
        ),
      },
      failuresBeforeSuccess: 1,
    );
    await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/getting-started',
    );

    expect(find.text('加载失败'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();

    expect(pages.fetchedPaths, hasLength(2));
    expect(find.text('快速开始'), findsOneWidget);
    expect(find.text('加载失败'), findsNothing);
  });

  testWidgets('canEdit=false 且无 editUrl 时不显示编辑入口', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/getting-started': _detailPayload(
          path: 'guide/getting-started',
          title: '快速开始',
          canEdit: false,
          editUrl: '',
        ),
      },
    );
    await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/getting-started',
    );

    expect(find.byTooltip('在 GitHub 编辑'), findsNothing);
    expect(find.text('目录'), findsOneWidget);
  });

  testWidgets('canEdit=true 且有 editUrl 时显示 GitHub 编辑入口', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/getting-started': _detailPayload(
          path: 'guide/getting-started',
          title: '快速开始',
          canEdit: true,
          editUrl: 'https://github.com/yourtj/wiki/edit/main/guide/start.md',
        ),
      },
    );
    await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/getting-started',
    );

    expect(find.byTooltip('在 GitHub 编辑'), findsOneWidget);
  });
  testWidgets('正文内相对站内链接:中文路径单次编码跳转(issue #560)', (tester) async {
    const String encodedTarget =
        '/wiki/guide/%E9%80%89%E8%AF%BE%E6%8C%87%E5%8D%97';
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/getting-started': _detailPayload(
          path: 'guide/getting-started',
          title: '快速开始',
          content: '<p><a href="$encodedTarget">选课指南</a></p>',
        ),
        encodedTarget: _detailPayload(path: 'guide/选课指南', title: '选课指南'),
      },
    );
    final GoRouter router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/getting-started',
    );

    // 服务端渲染的 href 处于 percent-encoded 态(relative_urls.go 契约)。
    await _tapLinkText(tester, find.textContaining('选课指南', findRichText: true));
    await tester.pumpAndSettle();

    // 页面通道按段编码后单次编码请求;go_router 单次解码还原目标页。
    expect(pages.fetchedPaths, <String>[
      '/wiki/guide/getting-started',
      encodedTarget,
    ]);
    expect(router.state.uri.path, encodedTarget);
    expect(find.text('选课指南'), findsOneWidget);
  });

  testWidgets('正文内相对站内链接:纯 ASCII 路径不回归', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/getting-started': _detailPayload(
          path: 'guide/getting-started',
          title: '快速开始',
          content: '<p><a href="/wiki/guide/faq">常见问题</a></p>',
        ),
        '/wiki/guide/faq': _detailPayload(path: 'guide/faq', title: '常见问题'),
      },
    );
    final GoRouter router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/getting-started',
    );

    await _tapLinkText(tester, find.textContaining('常见问题', findRichText: true));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/wiki/guide/faq');
    expect(router.state.uri.fragment, isEmpty);
    expect(pages.fetchedPaths, <String>[
      '/wiki/guide/getting-started',
      '/wiki/guide/faq',
    ]);
  });

  testWidgets('正文内绝对站内链接:中文路径同样单次编码跳转', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/getting-started': _detailPayload(
          path: 'guide/getting-started',
          title: '快速开始',
          content:
              '<p><a href="http://fake.local/wiki/guide/%E9%80%89%E8%AF%BE%E6%8C%87%E5%8D%97">选课指南</a></p>',
        ),
        '/wiki/guide/%E9%80%89%E8%AF%BE%E6%8C%87%E5%8D%97': _detailPayload(
          path: 'guide/选课指南',
          title: '选课指南',
        ),
      },
    );
    final GoRouter router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/getting-started',
    );

    await _tapLinkText(tester, find.textContaining('选课指南', findRichText: true));
    await tester.pumpAndSettle();

    expect(
      router.state.uri.path,
      '/wiki/guide/%E9%80%89%E8%AF%BE%E6%8C%87%E5%8D%97',
    );
    expect(
      pages.fetchedPaths.last,
      '/wiki/guide/%E9%80%89%E8%AF%BE%E6%8C%87%E5%8D%97',
    );
  });

  testWidgets('正文内跨页锚点链接:锚点经 initialAnchor 传入不丢', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/getting-started': _detailPayload(
          path: 'guide/getting-started',
          title: '快速开始',
          content: '<p><a href="/wiki/guide/details#intro">跳到细节</a></p>',
        ),
        '/wiki/guide/details': _detailPayload(
          path: 'guide/details',
          title: '细节',
          content: '<h2 id="intro">介绍</h2><p>细节正文。</p>',
        ),
      },
    );
    final GoRouter router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/getting-started',
    );

    await _tapLinkText(tester, find.textContaining('跳到细节', findRichText: true));
    await tester.pumpAndSettle();

    // 锚点不卷入路径(%23),路由 fragment 收到锚点。
    expect(router.state.uri.path, '/wiki/guide/details');
    expect(router.state.uri.fragment, 'intro');
    expect(pages.fetchedPaths, <String>[
      '/wiki/guide/getting-started',
      '/wiki/guide/details',
    ]);
  });

  testWidgets('正文内跨页锚点链接:非 ASCII 编码态锚点保持单次编码(review P2)', (tester) async {
    const String escAnchor = '%E7%94%B3%E8%AF%B7%E6%9D%A1%E4%BB%B6'; // 申请条件
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/details': _detailPayload(
          path: 'guide/details',
          title: '细节',
          content: '<p><a href="/wiki/guide/apply#$escAnchor">查看申请条件</a></p>',
        ),
        '/wiki/guide/apply': _detailPayload(path: 'guide/apply', title: '申请'),
      },
    );
    final GoRouter router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/details',
    );

    await _tapLinkText(
      tester,
      find.textContaining('查看申请条件', findRichText: true),
    );
    await tester.pumpAndSettle();

    // push URL 的 fragment 必须仍是单次编码;二次编码会退化为 %25E7...。
    expect(router.state.uri.path, '/wiki/guide/apply');
    expect(router.state.uri.fragment, escAnchor);
  });

  testWidgets('正文内跨页锚点链接:裸 Unicode 锚点解析后单次编码', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/details': _detailPayload(
          path: 'guide/details',
          title: '细节',
          content: '<p><a href="/wiki/guide/apply#申请条件">查看申请条件</a></p>',
        ),
        '/wiki/guide/apply': _detailPayload(path: 'guide/apply', title: '申请'),
      },
    );
    final GoRouter router = await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/details',
    );

    await _tapLinkText(
      tester,
      find.textContaining('查看申请条件', findRichText: true),
    );
    await tester.pumpAndSettle();

    // Uri.parse 把裸 Unicode fragment 归一化为编码态;解码后再编码回到单次。
    expect(router.state.uri.fragment, '%E7%94%B3%E8%AF%B7%E6%9D%A1%E4%BB%B6');
  });

  testWidgets('深链入口:编码态锚点经路由边界解码后滚动到目标标题', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/apply': _detailPayload(
          path: 'guide/apply',
          title: '申请',
          content:
              '${List<String>.filled(30, '<p>占位段落,用于撑长页面。</p>').join()}'
              '<h2 id="申请条件">申请条件标题</h2>',
        ),
      },
    );
    await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/apply#%E7%94%B3%E8%AF%B7%E6%9D%A1%E4%BB%B6',
    );

    // 编码态 fragment 若未经解码直达 scrollToAnchor,将找不到渲染的
    // Unicode 标题 id 而不产生滚动。
    final ListView view = tester.widget<ListView>(
      find.byKey(const Key('wiki-page-scroll')),
    );
    expect(view.controller, isNotNull);
    expect(view.controller!.offset, greaterThan(0));
    expect(find.textContaining('申请条件标题', findRichText: true), findsOneWidget);
  });

  testWidgets('正文内页内锚点链接:不触发页面跳转', (tester) async {
    final _FakePageRepository pages = _FakePageRepository(
      _client(),
      payloads: <String, PagePayload>{
        '/wiki/guide/getting-started': _detailPayload(
          path: 'guide/getting-started',
          title: '快速开始',
          content:
              '<h2 id="intro">介绍</h2><p>欢迎阅读 wiki 正文。</p>'
              '<p><a href="#intro">回看介绍</a></p>',
        ),
      },
    );
    await _pumpApp(
      tester,
      pages: pages,
      initialLocation: '/wiki/guide/getting-started',
    );

    await _tapLinkText(tester, find.textContaining('回看介绍', findRichText: true));
    await tester.pumpAndSettle();

    // 页内锚点交还 fwfh 内部滚动,不产生新的页面请求。
    expect(pages.fetchedPaths, <String>['/wiki/guide/getting-started']);
  });

  testWidgets('whitelisted target still asks when the label points elsewhere', (
    tester,
  ) async {
    // 目标命中白名单,但可见文本是另一个站外 URL:与 Web 全局守卫的 linkRisk
    // 一致,按 suspicious 弹确认层且不被白名单豁免(issue #1200 review)。
    LinkNavigation.applyTrustedDomains(<String>['github.com']);
    addTearDown(
      () => LinkNavigation.applyTrustedDomains(const <String>[]),
    );
    final pages = _FakePageRepository(
      _client(),
      payloads: {
        '/wiki/guide/start': _detailPayload(
          path: 'guide/start',
          title: '开始',
          content:
              '<p><a href="https://github.com/x">https://bank.example/account</a></p>',
        ),
      },
    );
    final opened = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        if (call.method == 'launch') {
          opened.add((call.arguments as Map)['url'] as String);
        }
        return true;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        null,
      ),
    );

    await _pumpApp(tester, pages: pages, initialLocation: '/wiki/guide/start');
    await _tapLinkText(
      tester,
      find.textContaining('bank.example', findRichText: true),
    );
    await tester.pumpAndSettle();

    expect(find.text('即将离开 YourTJ'), findsOneWidget);
    // suspicious 没有「本次不再询问」的复选框(只有 normalExternal 才可记住)。
    expect(find.text('本次浏览期间不再询问此域名'), findsNothing);
    expect(opened, isEmpty);

    await tester.tap(find.text('继续访问'));
    await tester.pumpAndSettle();
    expect(opened, <String>['https://github.com/x']);
  });
}
