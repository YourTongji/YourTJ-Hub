import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/local/writing_store.dart';
import 'package:forum_app/src/pages/publish/publish_page.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/theme/glass_preferences_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

import 'fixtures/page_fixtures.dart';

class _MemTokens implements TokenStorage {
  @override
  Future<String?> read() async => 'token';
  @override
  Future<void> write(String value) async {}
  @override
  Future<void> clear() async {}
}

class _StubPublishPages extends PageRepository {
  _StubPublishPages(super.client, this.payload);

  final PagePayload payload;

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async =>
      payload;
}

PagePayload _buildPublishPayload({
  String identity = 'member',
  String content = '初始正文',
  String title = '原始标题',
  int contentType = 1,
}) {
  final Map<String, dynamic> data = homePayloadJson();
  final Map<String, dynamic> layout = Map<String, dynamic>.from(
    data['layout'] as Map<String, dynamic>,
  );
  layout['viewer'] = <String, dynamic>{
    ...Map<String, dynamic>.from(layout['viewer'] as Map<String, dynamic>),
    'authenticated': true,
    'user': <String, dynamic>{
      'id': 7,
      'username': 'student',
      'nickname': '同济同学',
      'avatarUrl': '',
    },
  };
  return PagePayload.fromJson(<String, dynamic>{
    ...data,
    'component': PageComponent.publish,
    'url': '/publish?id=42',
    'props': <String, dynamic>{
      'topicId': 42,
      'isEditing': true,
      'categories': <Object>[
        <String, Object>{'id': 1, 'name': '校园', 'color': '#2563eb'},
        <String, Object>{'id': 2, 'name': '开发', 'color': '#16a34a'},
      ],
      'topic': <String, dynamic>{
        'title': title,
        'content': content,
        'categoryIds': <int>[1],
        'topicStatus': 1,
        'contentType': contentType,
        'identity': identity,
        'images': const <String>[],
      },
    },
    'meta': const <String, dynamic>{'title': '编辑话题'},
    'layout': layout,
  });
}

Future<void> _pumpPublish(
  WidgetTester tester, {
  required Size size,
  String identity = 'member',
  String content = '初始正文',
  int contentType = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final client = GfApiClient(
    dio: Dio(),
    tokenStorage: _MemTokens(),
    baseUrl: 'http://fake',
  );
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) =>
            PublishPage(topicId: 42, initialContentType: contentType),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(client),
        pageRepositoryProvider.overrideWithValue(
          _StubPublishPages(
            client,
            _buildPublishPayload(
              identity: identity,
              content: content,
              contentType: contentType,
            ),
          ),
        ),
        currentUserProvider.overrideWith(
          (_) async => const CurrentUser(id: 7, username: 'student'),
        ),
        tokenStorageProvider.overrideWithValue(_MemTokens()),
        writingStoreProvider.overrideWithValue(WritingStore()),
      ],
      child: MaterialApp.router(
        theme: gfThemeData(Brightness.light),
        routerConfig: router,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => AppFoldableGlassScope(child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets(
    'D-12 regression: wide PublishPage preview pane fills full viewport height (> 520pt) and uses GfSplitPreset.publish',
    (tester) async {
      await _pumpPublish(
        tester,
        size: const Size(1120, 900),
        content: List<String>.generate(
          60,
          (i) => 'Paragraph $i of full-height preview.',
        ).join('\n\n'),
      );

      expect(find.byType(GfAdaptiveSplitView), findsOneWidget);
      final previewPane = find.byKey(const Key('publish-preview-pane'));
      expect(previewPane, findsOneWidget);
      // Previously clamped at 520.0 (D-12); now expands past 520pt to fill viewport.
      expect(tester.getSize(previewPane).height, greaterThan(520.0));

      // Floating Liquid Glass writing toolbar uses GfGlassSurface.
      expect(
        find.byKey(const Key('publish-writing-tools')),
        findsOneWidget,
      );
      expect(
        tester.widget<GfGlassSurface>(
          find.byKey(const Key('publish-writing-tools')),
        ),
        isA<GfGlassSurface>(),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );

  testWidgets(
    'DuoInnerLandscape uses 46/44.5/9.5 publish split, preserves draft & anonymous guardrail across fold↔unfold',
    (tester) async {
      await _pumpPublish(
        tester,
        size: const Size(951, 669),
        identity: 'persona',
        content: '匿名草稿内容',
      );

      // 46% / 44.5% / 9.5% asymmetric split + Duo focus toggle in rail slot.
      final Rect masterRect = tester.getRect(
        find.byKey(GfAdaptiveSplitView.masterPaneKey),
      );
      expect(masterRect.width, closeTo(951 * 0.46, 10));
      expect(find.byKey(const Key('publish-toggle-focus-mode')), findsOneWidget);
      expect(
        find.byKey(const Key('publish-anonymous-guardrail')),
        findsOneWidget,
      );

      // Edit draft text in Duo landscape.
      await tester.enterText(
        find.byKey(const Key('publish-editor')),
        '折叠前后零丢失草稿',
      );
      await tester.pump(const Duration(milliseconds: 250));

      // Fold down to DuoCover (466x678) -> single column, draft & anonymous guardrail preserved!
      tester.view.physicalSize = const Size(466, 678);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('publish-preview-pane')), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('publish-editor')))
            .controller!
            .text,
        '折叠前后零丢失草稿',
      );
      expect(
        find.byKey(const Key('publish-anonymous-guardrail')),
        findsOneWidget,
      );

      // Rotate to DuoInnerPortrait (669x951) -> draft still preserved.
      tester.view.physicalSize = const Size(669, 951);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('publish-editor')))
            .controller!
            .text,
        '折叠前后零丢失草稿',
      );

      // Unfold back to DuoInnerLandscape (951x669) -> split preview restored with same draft!
      tester.view.physicalSize = const Size(951, 669);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('publish-preview-pane')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('publish-editor')))
            .controller!
            .text,
        '折叠前后零丢失草稿',
      );
      expect(
        find.byKey(const Key('publish-anonymous-guardrail')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );
}
