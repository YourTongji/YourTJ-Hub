import 'dart:convert';
import 'dart:ui' show SemanticsAction, Tristate;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:forum_app/src/local/writing_store.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/server_messages.dart';
import 'package:forum_app/src/pages/content/content_page.dart';
import 'package:forum_app/src/pages/topic/post_editor.dart';

import 'package:core/core.dart';
import 'package:image/image.dart' as img;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/pages/publish/embed_image_move.dart';
import 'package:forum_app/src/pages/publish/publish_page.dart';
import 'package:forum_app/src/widgets/editor/rich_markdown_editor.dart';
import 'package:forum_app/src/widgets/markdown_view.dart';
import 'package:forum_app/src/router.dart';
import 'package:forum_app/src/providers.dart';
import 'fixtures/sticker_fixtures.dart';
import 'fixtures/folded_duo.dart';
import 'package:forum_app/src/widgets/stickers/sticker_picker.dart';
import 'package:forum_app/src/widgets/stickers/sticker_image.dart';
import 'package:forum_app/src/widgets/stickers/sticker_library_state.dart';
// ignore: depend_on_referenced_packages
import 'package:visibility_detector/visibility_detector.dart';

class _MemoryTokenStorage implements TokenStorage {
  String? _token = 'token';

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async => _token = token;

  @override
  Future<void> clear() async => _token = null;
}

class _PublishPageRepository extends PageRepository {
  _PublishPageRepository(super.client, this.payload);

  final PagePayload payload;
  bool offline = false;
  final List<String> paths = <String>[];

  @override
  Future<PagePayload> fetch(String path, {Object? cancelToken}) async {
    paths.add(path);
    if (offline) throw const NetworkException(fallbackMessage: 'offline');
    return payload;
  }
}

class _FailingWritingStore extends WritingStore {
  bool fail = true;
  @override
  Future<void> save(
    String scope,
    LocalDraft draft, {
    bool Function()? isCurrent,
  }) async {
    if (fail) throw StateError('disk unavailable');
    await super.save(scope, draft, isCurrent: isCurrent);
  }
}

class _CountingMarkdownConverter extends MarkdownConverter {
  int documentToMarkdownCalls = 0;

  @override
  String documentToMarkdown(Document document) {
    documentToMarkdownCalls++;
    return super.documentToMarkdown(document);
  }
}

class _RejectingMarkdownConverter extends MarkdownConverter {
  @override
  Document mdToDocument(String markdown) {
    if (markdown.isNotEmpty) {
      throw const FormatException('Unsupported document');
    }
    return super.mdToDocument(markdown);
  }
}

class _RecordingTopicRepository extends TopicRepository {
  _RecordingTopicRepository(
    super.client, {
    this.resultId = 99,
    this.failureCode,
    this.requireCaptcha = false,
    this.pendingReview = false,
    this.captchaAction = 'topic.write',
  });
  Future<void> Function()? beforeWrite;
  final bool requireCaptcha;
  final bool pendingReview;
  final String captchaAction;

  final int resultId;
  final String? failureCode;
  int writeAttempts = 0;
  final List<
    ({
      int topicId,
      String title,
      String content,
      List<int> categoryIds,
      int topicStatus,
      int contentType,
      bool agentRepliesDisabled,
    })
  >
  writes =
      <
        ({
          int topicId,
          String title,
          String content,
          List<int> categoryIds,
          int topicStatus,
          int contentType,
          bool agentRepliesDisabled,
        })
      >[];

  @override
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
    writeAttempts++;
    await beforeWrite?.call();
    if (failureCode != null) {
      throw ApiException(
        fallbackMessage: 'Write denied',
        messageCode: failureCode,
        statusCode: 403,
      );
    }
    if (requireCaptcha &&
        (captchaId != 'challenge' ||
            captchaCode == null ||
            captchaCode.isEmpty)) {
      throw ApiException(
        fallbackMessage: 'Captcha required',
        messageCode: 'common.captchaRequired',
        params: <String, dynamic>{'action': captchaAction},
      );
    }
    if (requireCaptcha && captchaCode != 'ABCD') {
      throw const ApiException(
        fallbackMessage: 'Captcha invalid',
        messageCode: 'auth.captcha.invalid',
      );
    }
    writes.add((
      topicId: topicId,
      title: title,
      content: content,
      categoryIds: List<int>.of(categoryIds),
      topicStatus: topicStatus,
      contentType: contentType,
      agentRepliesDisabled: agentRepliesDisabled,
    ));
    return WriteTopicResult(
      id: resultId,
      pendingReview: pendingReview,
      checking: pendingReview,
    );
  }
}

class _RejectedContentRepository extends ContentRepository {
  _RejectedContentRepository(super.client);
  @override
  Future<UserContentPage> list({
    required String contentType,
    bool deleted = false,
    int cursor = 0,
  }) async => const UserContentPage(
    items: [
      UserContentItem(
        id: 42,
        contentType: 'topic',
        title: 'Rejected topic',
        content: 'Stale list body',
        processStatus: 1,
      ),
    ],
    hasMore: false,
    nextCursorId: 0,
  );
}

class _CaptchaAuthRepository extends AuthRepository {
  _CaptchaAuthRepository(super.client);
  @override
  Future<CaptchaPayload> getCaptcha() async => CaptchaPayload(
    captchaId: 'challenge',
    captchaImg: base64Encode(img.encodePng(img.Image(width: 2, height: 2))),
  );
}

PagePayload _publishPayload({
  required bool editing,
  int contentType = 0,
  int? topicStatus,
  List<int>? categoryIds,
  String? content,
  bool viewerAuthenticated = true,
  List<String> images = const [],
}) {
  return PagePayload.fromJson(<String, dynamic>{
    'component': PageComponent.publish,
    'props': <String, dynamic>{
      'topicId': editing ? 42 : 0,
      'isEditing': editing,
      'categories': <Object>[
        <String, Object>{'id': 1, 'name': '校园', 'color': '#2563eb'},
        <String, Object>{'id': 2, 'name': '开发', 'color': '#16a34a'},
        <String, Object>{'id': 3, 'name': '生活', 'color': '#d97706'},
        <String, Object>{'id': 4, 'name': '闲聊', 'color': '#7c3aed'},
      ],
      'topic': <String, dynamic>{
        'title': editing ? '原始标题' : '',
        'content': editing ? (content ?? '## 预览标题\n\n**正文内容**') : '',
        'categoryIds': categoryIds ?? (editing ? <int>[2] : null),
        'topicStatus': topicStatus ?? (editing ? 1 : 0),
        'contentType': contentType,
        'images': images,
      },
    },
    'meta': <String, dynamic>{'title': editing ? '编辑话题' : '发布话题'},
    'layout': <String, dynamic>{
      'site': <String, dynamic>{
        'name': 'yourtj',
        'description': '',
        'logo': '',
        'favicon': '',
        'brandType': 'text',
        'brandText': 'yourtj',
        'brandImage': '',
      },
      'viewer': <String, dynamic>{
        'id': viewerAuthenticated ? 1 : 0,
        'username': viewerAuthenticated ? 'alice' : '',
        'email': '',
        'avatarUrl': '',
        'isAuthenticated': viewerAuthenticated,
        'canAccessAdmin': false,
        'isModerator': false,
        'requiresEmailVerification': false,
      },
      'sidebar': <String, dynamic>{'categories': <Object>[], 'activeKey': ''},
      'footer': <String, dynamic>{'links': <Object>[], 'primary': <Object>[]},
      'unread': <String, dynamic>{'notifications': false, 'messages': false},
      'theme': <String, dynamic>{
        'enabled': false,
        'current': 'light',
        'themeColor': '#2563eb',
      },
    },
    'url': editing ? '/publish?id=42' : '/publish',
    'version': '1.0',
  });
}

/// Picker cells show only the image; their accessible label names them.
Finder _pickerSticker(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      widget.properties.label == label &&
      widget.child is InkWell,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Moment and question previews now mount GfMarkdownView, whose visibility
  // detectors would otherwise leave a 500ms timer after disposal.
  VisibilityDetectorController.instance.updateInterval = Duration.zero;
  setUp(() => SharedPreferences.setMockInitialValues({}));

  void usePhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<
    ({
      GoRouter router,
      _PublishPageRepository pageRepository,
      _RecordingTopicRepository topicRepository,
    })
  >
  pumpPublishPage(
    WidgetTester tester, {
    required bool editing,
    String editQueryKey = 'topicId',
    String? localDraftKey,
    int contentType = 0,
    int? initialContentType,
    int? topicStatus,
    List<int>? categoryIds,
    Locale locale = const Locale('zh'),
    String? content,
    int resultId = 99,
    MarkdownConverter? markdownConverter,
    bool requireCaptcha = false,
    String captchaAction = 'topic.write',
    bool offline = false,
    bool readableGallery = false,
    int userId = 1,
    bool viewerAuthenticated = true,
    WritingStore? localStore,
    bool withStickers = false,
    String? writeFailureCode,
    bool fromContentManagement = false,
    ImageProvider<Object>? imageProvider,
  }) async {
    final _MemoryTokenStorage storage = _MemoryTokenStorage();
    final GfApiClient client = GfApiClient(
      dio: Dio(),
      tokenStorage: storage,
      baseUrl: 'http://fake.local',
    );
    final _PublishPageRepository pageRepository = _PublishPageRepository(
      client,
      _publishPayload(
        editing: editing,
        contentType: contentType,
        topicStatus: topicStatus,
        categoryIds: categoryIds,
        content: content,
        viewerAuthenticated: viewerAuthenticated,
        images: readableGallery
            ? const ['/file/img/gallery-photo.png']
            : const [],
      ),
    );
    pageRepository.offline = offline;
    final _RecordingTopicRepository topicRepository = _RecordingTopicRepository(
      client,
      resultId: resultId,
      failureCode: writeFailureCode,
      requireCaptcha: requireCaptcha,
      captchaAction: captchaAction,
      pendingReview: fromContentManagement,
    );
    final GoRouter router = GoRouter(
      initialLocation: fromContentManagement
          ? '/my-content'
          : editing
          ? '/publish?$editQueryKey=42'
          : '/publish',
      routes: <RouteBase>[
        GoRoute(
          path: '/settings/account',
          builder: (_, _) =>
              const Scaffold(body: Text('current account email settings')),
        ),
        GoRoute(
          path: '/my-content',
          builder: (context, state) => const ContentPage(),
        ),
        GoRoute(
          path: '/',
          builder: (BuildContext context, GoRouterState state) =>
              const Scaffold(body: Center(child: Text('home'))),
        ),
        GoRoute(
          path: '/publish',
          builder: (BuildContext context, GoRouterState state) => PublishPage(
            topicId: publishTopicIdFromUri(state.uri),
            localDraftKey: localDraftKey,
            initialContentType:
                initialContentType ?? (contentType == 0 ? 3 : contentType),
            markdownConverter: markdownConverter,
          ),
        ),
        GoRoute(
          path: '/p/:id',
          builder: (BuildContext context, GoRouterState state) => Scaffold(
            body: Center(child: Text('topic-${state.pathParameters['id']}')),
          ),
        ),
      ],
    );

    Widget app = MaterialApp.router(
      theme: gfThemeData(Brightness.light),
      routerConfig: router,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
    );
    if (imageProvider != null) {
      app = GfMediaScope(
        identity: imageProvider,
        factory:
            (
              _, {
              int? width,
              int? height,
              Set<String>? allowedOrigins,
              ResizeImagePolicy policy = ResizeImagePolicy.exact,
            }) => imageProvider,
        child: app,
      );
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          tokenStorageProvider.overrideWithValue(storage),
          if (fromContentManagement)
            contentRepositoryProvider.overrideWithValue(
              _RejectedContentRepository(client),
            ),
          if (withStickers)
            stickerLibraryProvider.overrideWith(
              (ref) => StickerLibrary(ComposerStickerRepository(client)),
            ),
          if (withStickers)
            stickerCollectionProvider.overrideWith(
              (ref) => StickerCollection(
                ComposerStickerRepository(client),
                ref.watch(stickerLibraryProvider),
              ),
            ),
          apiClientProvider.overrideWithValue(client),
          currentUserProvider.overrideWith(
            (ref) async =>
                userId == 0 ? null : CurrentUser(id: userId, username: 'alice'),
          ),
          if (localStore != null)
            writingStoreProvider.overrideWithValue(localStore),
          authRepositoryProvider.overrideWithValue(
            _CaptchaAuthRepository(client),
          ),
          pageRepositoryProvider.overrideWithValue(pageRepository),
          topicRepositoryProvider.overrideWithValue(topicRepository),
        ],
        child: app,
      ),
    );
    await tester.pumpAndSettle();

    return (
      router: router,
      pageRepository: pageRepository,
      topicRepository: topicRepository,
    );
  }

  testWidgets(
    'the last input is durable before a write can expire the session',
    (tester) async {
      usePhoneViewport(tester);
      final store = WritingStore();
      final result = await pumpPublishPage(
        tester,
        editing: true,
        contentType: 2,
        locale: const Locale('en'),
        localStore: store,
      );
      final field = find.byKey(const Key('publish-editor'));
      await tester.enterText(field, 'older text');
      final controller = tester.widget<TextField>(field).controller!;
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      // Change immediately before submitting, without waiting for the debounce.
      controller.text = 'the final unsent tail';
      List<LocalDraft>? atRequest;
      var calls = 0;
      result.topicRepository.beforeWrite = () async {
        calls++;
        atRequest = await store.drafts(writingScope('http://fake.local', 1));
        throw const UnauthorizedException();
      };
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(atRequest, hasLength(1));
      expect(atRequest!.single.content, 'the final unsent tail');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'pending email recovery preserves input and never retries the write',
    (tester) async {
      usePhoneViewport(tester);
      final store = WritingStore();
      final result = await pumpPublishPage(
        tester,
        editing: true,
        contentType: 2,
        locale: const Locale('en'),
        localStore: store,
        writeFailureCode: 'permission.emailRequired',
      );
      await tester.enterText(
        find.byKey(const Key('publish-editor')),
        'unfinished pending-account input',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(result.topicRepository.writeAttempts, 1);
      final recovery = find.text('Check email verification');
      expect(recovery, findsOneWidget);
      await tester.ensureVisible(recovery);
      await tester.tap(recovery);
      await tester.pumpAndSettle();
      expect(find.text('current account email settings'), findsOneWidget);
      expect(
        (await store.drafts(
          writingScope('http://fake.local', 1),
        )).single.content,
        'unfinished pending-account input',
      );
      expect(result.topicRepository.writeAttempts, 1);
      result.router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(PublishPage), findsOneWidget);
      expect(result.topicRepository.writeAttempts, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'failed mandatory draft checkpoint prevents the write and keeps input',
    (tester) async {
      usePhoneViewport(tester);
      final store = _FailingWritingStore();
      final result = await pumpPublishPage(
        tester,
        editing: true,
        contentType: 2,
        locale: const Locale('en'),
        localStore: store,
        writeFailureCode: 'permission.emailRequired',
      );
      await tester.enterText(
        find.byKey(const Key('publish-editor')),
        'unsent input',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Check email verification'), findsNothing);
      expect(find.text('current account email settings'), findsNothing);
      expect(find.byType(PublishPage), findsOneWidget);
      expect(find.text('unsent input'), findsOneWidget);
      expect(result.topicRepository.writeAttempts, 0);
      expect(result.router.state.uri.path, '/publish');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'publish body editor keeps the toolbar-free custom builder path',
    (tester) async {
      // 发布页用 `showToolbar: false` + `editorBuilder`（DragTarget 包一层）：
      // RichMarkdownEditor 的默认行为必须保持不变。
      final controller = QuillController.basic();
      final focusNode = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: RichMarkdownEditor(
                controller: controller,
                focusNode: focusNode,
                placeholder: 'publish body',
                showToolbar: false,
                editorBuilder: (_) => const SizedBox(
                  key: Key('publish-custom-body'),
                  height: 200,
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('rich-markdown-toolbar')), findsNothing);
      expect(find.byKey(const Key('publish-custom-body')), findsOneWidget);
      expect(find.byType(QuillEditor), findsNothing);
      // 旧行为：非 fill 模式最小高度 220，内容自撑。
      final box = tester.widget<ConstrainedBox>(
        find
            .ancestor(
              of: find.byKey(const Key('publish-custom-body')),
              matching: find.byType(ConstrainedBox),
            )
            .first,
      );
      expect(box.constraints.minHeight, 220);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'insert-link dialog url field stays a plain text field (issue #1111)',
    (tester) async {
      // 与登录页同根因:enableSuggestions:false 会被 Flutter Android 引擎映射为
      // VISIBLE_PASSWORD inputType,ColorOS 据此强制安全键盘并禁用粘贴。
      usePhoneViewport(tester);
      await pumpPublishPage(tester, editing: false, contentType: 3);
      await tester.tap(find.byTooltip('插入链接'));
      await tester.pumpAndSettle();

      final dialogField = tester.widget<TextField>(
        find.descendant(
          of: find.byType(GfAlertDialog),
          matching: find.byType(TextField),
        ),
      );
      expect(dialogField.enableSuggestions, isTrue);
      expect(dialogField.keyboardType, TextInputType.url);
    },
  );

  testWidgets(
    'Duo split editor keeps the focus action above the sticker panel',
    (tester) async {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = duoLandscapeNoticeSize
        ..viewPadding = const FakeViewPadding(right: 84, bottom: 34)
        ..padding = const FakeViewPadding(right: 84);
      addTearDown(tester.view.reset);
      await pumpPublishPage(
        tester,
        editing: false,
        contentType: 2,
        withStickers: true,
      );
      final button = find.byKey(const Key('publish-toggle-focus-mode'));
      final tools = find.byKey(const Key('publish-writing-tools'));
      expect(button, findsOneWidget);
      await tester.enterText(find.byKey(const Key('publish-editor')), '草稿');
      tester.view.viewInsets = const FakeViewPadding(bottom: 264);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('表情库'));
      for (final height in [
        264.0,
        260.0,
        250.0,
        241.5,
        227.0,
        214.0,
        190.0,
        120.0,
        84.0,
        34.0,
        0.0,
      ]) {
        tester.view
          ..padding = FakeViewPadding(right: 84, bottom: height == 0 ? 34 : 0)
          ..viewInsets = FakeViewPadding(bottom: height);
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull, reason: 'keyboard $height');
        expect(
          button.hitTestable(),
          findsOneWidget,
          reason: 'keyboard $height',
        );
        expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(44));
        expect(
          tester.getBottomRight(button).dy,
          lessThanOrEqualTo(tester.getTopLeft(tools).dy),
        );
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('搜索全部表情'));
      await tester.pumpAndSettle();
      tester.view
        ..padding = const FakeViewPadding(right: 84)
        ..viewInsets = const FakeViewPadding(bottom: 227);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(button.hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  for (final type in [2, 3]) {
    testWidgets(
      'short landscape keeps the picker reachable through keyboard transitions type=$type',
      (tester) async {
        // 678×466 cover with a 44 pt preview strip above the app.
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = duoCoverLandscapeNoticeSize;
        tester.view.viewPadding = const FakeViewPadding(right: 84, bottom: 34);
        addTearDown(tester.view.reset);
        Future<void> keyboard(double height) async {
          tester.view.padding = FakeViewPadding(
            right: 84,
            bottom: height == 0 ? 34 : 0,
          );
          tester.view.viewInsets = FakeViewPadding(bottom: height);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        await pumpPublishPage(
          tester,
          editing: false,
          contentType: type,
          withStickers: true,
        );
        await keyboard(230);
        await tester.tap(find.byTooltip('表情库'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final height in [170.0, 65.0, 0.0]) {
          await keyboard(height);
        }
        final picker = find.byType(StickerPicker);
        expect(picker, findsOneWidget);
        expect(_pickerSticker('Smile').hitTestable(), findsWidgets);
        await tester.tap(find.byTooltip('搜索全部表情'));
        await tester.pumpAndSettle();
        final search = find.descendant(
          of: picker,
          matching: find.byType(TextField),
        );
        await tester.enterText(search, 'Smile');
        final focus = tester.widget<TextField>(search).focusNode!;
        await keyboard(230);
        for (final size in [duoCoverLandscapeNoticeSize, const Size(790, 358)]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(tester.widget<TextField>(search).focusNode, same(focus));
          expect(focus.hasFocus, isTrue);
          expect(
            tester.getBottomRight(search).dy,
            lessThanOrEqualTo(size.height - 230),
          );
          expect(find.byTooltip('键盘').hitTestable(), findsOneWidget);
          expect(_pickerSticker('Smile').hitTestable(), findsWidgets);
        }
        await tester.ensureVisible(_pickerSticker('Smile').last);
        await tester.pumpAndSettle();
        await tester.tap(_pickerSticker('Smile').last);
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('publish-editor')),
            matching: find.byType(StickerImage),
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  }

  for (final compact in [false, true]) {
    for (final type in [2, 3]) {
      testWidgets(
        'sticker composer keeps publishing editor visible type=$type compact=$compact',
        (tester) async {
          usePhoneViewport(tester);
          if (compact) {
            tester.view.physicalSize = const Size(320, 500);
            tester.platformDispatcher.textScaleFactorTestValue = 2;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
          }
          await pumpPublishPage(
            tester,
            editing: false,
            contentType: type,
            withStickers: true,
          );
          await tester.tap(find.byTooltip('表情库'));
          await tester.pumpAndSettle();
          expect(find.byType(BottomSheet), findsNothing);
          final editor = find.byKey(const Key('publish-editor'));
          expect(
            editor.hitTestable(at: const Alignment(0, -.9)),
            findsOneWidget,
          );
          expect(
            tester.getTopLeft(editor).dy,
            lessThan(tester.getTopLeft(find.byType(StickerPicker)).dy),
          );
          await tester.ensureVisible(_pickerSticker('Smile').last);
          await tester.pumpAndSettle();
          await tester.tap(_pickerSticker('Smile').last);
          await tester.pumpAndSettle();
          await tester.ensureVisible(_pickerSticker('Smile').last);
          await tester.pumpAndSettle();
          await tester.tap(_pickerSticker('Smile').last);
          await tester.pumpAndSettle();
          // Both editors show the inserted stickers inline, as published.
          expect(
            find.descendant(of: editor, matching: find.byType(StickerImage)),
            findsNWidgets(2),
          );
          expect(
            editor.hitTestable(at: const Alignment(0, -.9)),
            findsOneWidget,
          );
          await tester.drag(find.byType(StickerPicker), const Offset(0, 300));
          await tester.pumpAndSettle();
          // Search starts as an icon in the picker's header.
          await tester.tap(find.byTooltip('搜索全部表情'));
          await tester.pumpAndSettle();
          final search = find.descendant(
            of: find.byType(StickerPicker),
            matching: find.byType(TextField),
          );
          await tester.enterText(search, 'Smile');
          tester.view.viewInsets = FakeViewPadding(bottom: compact ? 180 : 300);
          await tester.pumpAndSettle();
          expect(
            editor.hitTestable(at: const Alignment(0, -.9)),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          tester.view.viewInsets = const FakeViewPadding();
          await tester.tap(find.byTooltip('键盘'));
          await tester.pump();
          // No IME insets arrive here. Let the hardware-keyboard hold expire.
          await tester.pump(const Duration(milliseconds: 650));
          await tester.pumpAndSettle();
          expect(find.byType(StickerPicker), findsNothing);
          expect(tester.testTextInput.isVisible, isTrue);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 1));
        },
      );
    }
  }

  testWidgets('a new moment shows an optional title without creating work', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final result = await pumpPublishPage(
      tester,
      editing: false,
      contentType: 2,
    );
    final title = find.byKey(const Key('publish-title'));
    expect(title, findsOneWidget);
    expect(find.text('标题（可留空）'), findsOneWidget);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(title).focusNode!.hasFocus, isTrue);
    // The length counter appears only while the title is focused.
    expect(find.text('0/100'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(
      await WritingStore().drafts(writingScope('http://fake.local', 1)),
      isEmpty,
    );
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('保留这次创作？'), findsNothing);
    expect(result.router.state.uri.path, '/');
  });

  testWidgets('new topic submits the selected robot reply restriction', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final result = await pumpPublishPage(
      tester,
      editing: false,
      contentType: 2,
      categoryIds: [2],
    );
    await tester.enterText(
      find.byKey(const Key('publish-editor')),
      'A sufficiently long campus moment.',
    );
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    final setting = find.byKey(const Key('publish-agent-replies'));
    await tester.ensureVisible(setting);
    await tester.tap(
      find.descendant(of: setting, matching: find.byType(Switch)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    expect(result.topicRepository.writes.single.agentRepliesDisabled, isTrue);
  });

  for (final draft in [false, true]) {
    testWidgets(
      'a titleless moment ${draft ? 'saves a server draft' : 'publishes'} with an empty API title and no duplicate preview',
      (tester) async {
        usePhoneViewport(tester);
        final result = await pumpPublishPage(
          tester,
          editing: false,
          contentType: 2,
          categoryIds: [2],
        );
        await tester.enterText(
          find.byKey(const Key('publish-editor')),
          '阳光正好的校园\n随手记下这一刻',
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('publish-appbar-submit')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('publish-preview-title')), findsNothing);
        expect(find.text('阳光正好的校园\n随手记下这一刻'), findsOneWidget);
        await tester.tap(
          find.byKey(
            Key(draft ? 'publish-save-draft' : 'publish-appbar-submit'),
          ),
        );
        await tester.pumpAndSettle();
        expect(result.topicRepository.writes, hasLength(1));
        final write = result.topicRepository.writes.single;
        expect(write.title, isEmpty);
        expect(write.content, '阳光正好的校园\n随手记下这一刻');
        expect(write.topicStatus, draft ? 0 : 1);
        if (draft) {
          expect(find.byKey(const Key('publish-preview-title')), findsNothing);
        }
      },
    );
  }

  for (final title in ['', '自选的瞬间标题']) {
    testWidgets('moment local recovery preserves optional title "$title"', (
      tester,
    ) async {
      usePhoneViewport(tester);
      final scope = writingScope('http://fake.local', 1);
      await WritingStore().save(
        scope,
        LocalDraft(
          key: 'moment-recovery',
          kind: DraftKind.newTopic,
          title: title,
          content: '恢复的正文',
          contentType: 2,
          topicId: 0,
          categories: [],
          images: [],
          updatedAt: 1,
        ),
      );
      await pumpPublishPage(
        tester,
        editing: false,
        contentType: 2,
        localDraftKey: 'moment-recovery',
      );
      expect(find.text('恢复的正文'), findsOneWidget);
      final titleField = find.byKey(const Key('publish-title'));
      // The optional title stays visible, empty or restored.
      expect(tester.widget<TextField>(titleField).controller!.text, title);
    });
  }

  testWidgets(
    'an explicit moment title is shown in preview and sent unchanged',
    (tester) async {
      usePhoneViewport(tester);
      final result = await pumpPublishPage(
        tester,
        editing: false,
        contentType: 2,
        categoryIds: [2],
      );
      await tester.enterText(find.byKey(const Key('publish-editor')), '这一刻的正文');
      await tester.enterText(find.byKey(const Key('publish-title')), '自定义标题');
      await tester.pump();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('publish-preview-title')))
            .data,
        '自定义标题',
      );
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(result.topicRepository.writes.single.title, '自定义标题');
      expect(result.topicRepository.writes.single.content, '这一刻的正文');
    },
  );

  testWidgets(
    'moment preview renders Markdown and stickers like the detail page',
    (tester) async {
      usePhoneViewport(tester);
      await pumpPublishPage(
        tester,
        editing: false,
        contentType: 2,
        categoryIds: [2],
        withStickers: true,
      );
      await tester.enterText(
        find.byKey(const Key('publish-editor')),
        '**加粗** 正文 [:sticker:smile:]',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      final Finder preview = find.byKey(const Key('publish-preview'));
      expect(
        find.descendant(
          of: preview,
          matching: find.byKey(const Key('publish-preview-body')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: preview, matching: find.byType(StickerImage)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: preview,
          matching: find.textContaining('[:sticker:', findRichText: true),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: preview,
          matching: find.textContaining('**', findRichText: true),
        ),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  for (final type in [1, 3]) {
    testWidgets('type $type keeps its required title field visible', (
      tester,
    ) async {
      usePhoneViewport(tester);
      final result = await pumpPublishPage(
        tester,
        editing: false,
        contentType: type,
      );
      expect(find.byKey(const Key('publish-title')), findsOneWidget);
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(find.text('标题不能为空'), findsOneWidget);
      expect(result.topicRepository.writes, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });
  }

  for (final status in [0, 1]) {
    testWidgets('moment edit retains its existing title (status $status)', (
      tester,
    ) async {
      usePhoneViewport(tester);
      await pumpPublishPage(
        tester,
        editing: true,
        contentType: 2,
        topicStatus: status,
        readableGallery: true,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('publish-title')))
            .controller!
            .text,
        '原始标题',
      );
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('publish-agent-replies')), findsNothing);
    });
  }

  Finder appBarTitle(String text) =>
      find.descendant(of: find.byType(GfAppBar), matching: find.text(text));

  void expectNoTypeSwitcher() {
    for (final value in [1, 2, 3]) {
      expect(find.byKey(Key('publish-type-$value')), findsNothing);
    }
  }

  // The compose menu is the only place a new topic's type is chosen (#1372
  // D-5); the page names that type instead of offering a second choice.
  for (final (type, label) in [(2, '瞬间'), (1, '提问'), (3, '文章')]) {
    testWidgets('new type $type is named by the app bar with no switcher', (
      tester,
    ) async {
      usePhoneViewport(tester);
      await pumpPublishPage(tester, editing: false, contentType: type);
      expectNoTypeSwitcher();
      expect(appBarTitle(label), findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(appBarTitle(label), findsOneWidget);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expectNoTypeSwitcher();
      expect(appBarTitle(label), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 800));
    });
  }

  testWidgets('a topic edit keeps its stored type over the route default', (
    tester,
  ) async {
    usePhoneViewport(tester);
    await pumpPublishPage(
      tester,
      editing: true,
      contentType: 1,
      initialContentType: 3,
    );
    expectNoTypeSwitcher();
    expect(appBarTitle('提问'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
  });

  testWidgets('a restored new-topic draft keeps its stored type', (
    tester,
  ) async {
    usePhoneViewport(tester);
    await WritingStore().save(
      writingScope('http://fake.local', 1),
      LocalDraft(
        key: 'question-recovery',
        kind: DraftKind.newTopic,
        title: '恢复的提问',
        content: '恢复的正文',
        contentType: 1,
        topicId: 0,
        categories: [],
        images: [],
        updatedAt: 1,
      ),
    );
    await pumpPublishPage(
      tester,
      editing: false,
      contentType: 2,
      localDraftKey: 'question-recovery',
    );
    expect(find.text('恢复的正文'), findsOneWidget);
    expectNoTypeSwitcher();
    expect(appBarTitle('提问'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
  });

  for (final editing in [false, true]) {
    testWidgets('selection alone does not create unsaved work ($editing)', (
      tester,
    ) async {
      final result = await pumpPublishPage(
        tester,
        editing: editing,
        contentType: 2,
      );
      for (final input in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        input.controller?.selection = const TextSelection.collapsed(offset: 0);
      }
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(
        await WritingStore().drafts(writingScope('http://fake.local', 1)),
        isEmpty,
      );
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(result.router.state.uri.path, '/');
    });
  }

  for (final type in [1, 2]) {
    testWidgets(
      'short writing viewport keeps the first line clear (type $type)',
      (tester) async {
        // Landscape Duo cover after the dev status strip.
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = duoCoverLandscapeNoticeSize;
        tester.view.viewPadding = const FakeViewPadding(right: 84, bottom: 34);
        tester.view.padding = const FakeViewPadding(right: 84, bottom: 34);
        addTearDown(tester.view.reset);
        await pumpPublishPage(tester, editing: false, contentType: type);
        final body = find.byKey(const Key('publish-editor'));
        final title = find.byKey(const Key('publish-title'));
        final viewport = find
            .ancestor(of: body, matching: find.byType(SingleChildScrollView))
            .first;
        await tester.tapAt(tester.getTopLeft(body) + const Offset(26, 21));
        await tester.pump();
        final input = tester.widget<TextField>(body);
        void checkWritingStart() {
          final visible = tester.getRect(viewport);
          expect(input.focusNode!.hasFocus, isTrue);
          expect(
            tester.getBottomLeft(title).dy,
            lessThanOrEqualTo(visible.top),
          );
          expect(
            tester.getTopLeft(body).dy,
            inInclusiveRange(visible.top, visible.top + 10),
          );
        }

        tester.view.padding = const FakeViewPadding(right: 84);
        for (final inset in [89.0, 195.0, 227.0, 230.0]) {
          tester.view.viewInsets = FakeViewPadding(bottom: inset);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        checkWritingStart();
        // The automatic draft-status row appears above the title.
        await tester.enterText(body, '今晚');
        await tester.pumpAndSettle();
        checkWritingStart();
        const lines = '今晚\n第二行\n第三行\n第四行\n第五行';
        await tester.enterText(body, lines);
        await tester.pumpAndSettle();
        final editor = tester
            .state<EditableTextState>(
              find.descendant(of: body, matching: find.byType(EditableText)),
            )
            .renderEditable;
        final caret = editor.getLocalRectForCaret(
          input.controller!.selection.extent,
        );
        final visible = tester.getRect(viewport);
        expect(
          editor.localToGlobal(caret.topLeft).dy,
          greaterThanOrEqualTo(visible.top),
        );
        expect(
          editor.localToGlobal(caret.bottomLeft).dy,
          lessThanOrEqualTo(visible.bottom),
        );
        await tester.tap(find.byTooltip('收起键盘'));
        tester.view.viewInsets = const FakeViewPadding();
        tester.view.padding = const FakeViewPadding(right: 84, bottom: 34);
        await tester.pumpAndSettle();
        expect(input.focusNode!.hasFocus, isFalse);
        expect(input.controller!.text, lines);

        // Closing the keyboard can leave the form scrolled to the last line.
        // The user can scroll back to edit the title without losing the body.
        await tester.dragFrom(
          tester.getRect(viewport).center,
          const Offset(0, 146),
        );
        await tester.pumpAndSettle();
        expect(title.hitTestable(), findsOneWidget);
        await tester.tap(title);
        await tester.pump();
        tester.view.padding = const FakeViewPadding(right: 84);
        tester.view.viewInsets = const FakeViewPadding(bottom: 230);
        await tester.pumpAndSettle();
        final header = tester.getRect(
          find.byKey(const Key('publish-title-fields')),
        );
        final view = tester.getRect(viewport);
        expect(header.top, inInclusiveRange(view.top, view.top + 8));
        expect(header.bottom, lessThanOrEqualTo(view.bottom));
        expect(input.controller!.text, lines);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 800));
      },
    );
  }

  testWidgets('automatic line reveal leaves the title intact or off screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = duoCoverLandscapeNoticeSize;
    addTearDown(tester.view.reset);
    await pumpPublishPage(tester, editing: false, contentType: 2);
    final body = find.byKey(const Key('publish-editor'));
    final title = find.byKey(const Key('publish-title'));
    final viewport = find
        .ancestor(of: body, matching: find.byType(SingleChildScrollView))
        .first;
    await tester.tapAt(tester.getTopLeft(body) + const Offset(26, 21));
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 176);
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(viewport).dy;
    expect(tester.getTopLeft(title).dy, greaterThanOrEqualTo(top));
    await tester.enterText(body, '第一行');
    await tester.pumpAndSettle();
    await tester.enterText(body, '第一行\n第二行');
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(title).dy, lessThanOrEqualTo(top));
    expect(tester.getTopLeft(body).dy, greaterThanOrEqualTo(top));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
  });

  testWidgets('editing the title keeps its character count above the toolbar', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = duoCoverLandscapeNoticeSize;
    addTearDown(tester.view.reset);
    await pumpPublishPage(tester, editing: false, contentType: 1);
    final title = find.byKey(const Key('publish-title'));
    final fields = find.byKey(const Key('publish-title-fields'));
    final viewport = find
        .ancestor(of: title, matching: find.byType(SingleChildScrollView))
        .first;
    await tester.tap(title);
    await tester.pump();
    tester.view.viewInsets = const FakeViewPadding(bottom: 230);
    await tester.pumpAndSettle();
    await tester.enterText(title, '图书馆');
    await tester.pumpAndSettle();
    final visible = tester.getRect(viewport);
    expect(tester.widget<TextField>(title).focusNode!.hasFocus, isTrue);
    expect(tester.getTopLeft(title).dy, greaterThanOrEqualTo(visible.top));
    expect(tester.getBottomLeft(fields).dy, lessThanOrEqualTo(visible.bottom));
    expect(find.text('3/100').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
  });

  for (final type in [1, 2]) {
    testWidgets('system keyboard dismissal without blur type=$type', (
      tester,
    ) async {
      usePhoneViewport(tester);
      await pumpPublishPage(tester, editing: false, contentType: type);
      final editor = find.byKey(const Key('publish-editor'));
      final gallery = find.byKey(const Key('publish-gallery-add'));
      final image = find.byTooltip('添加图片');
      final hide = find.byWidgetPredicate(
        (w) => w is GfIconButton && w.symbol == 'keyboard-hide',
      );
      final focus = tester.widget<TextField>(editor).focusNode!;
      await tester.enterText(editor, 'keep me');
      for (final inset in [300.0, 0.0, 300.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pumpAndSettle();
        expect(focus.hasFocus, isTrue);
        expect(gallery, inset == 0 ? findsOneWidget : findsNothing);
        expect(image, inset == 0 ? findsNothing : findsOneWidget);
        expect(tester.widget<GfIconButton>(hide).onPressed != null, inset > 0);
        expect(tester.widget<TextField>(editor).controller!.text, 'keep me');
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets(
      'short viewport leaves room for writing above the panel type=$type',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = duoCoverLandscapeNoticeSize;
        tester.view.viewPadding = const FakeViewPadding(right: 84, bottom: 34);
        tester.view.padding = const FakeViewPadding(right: 84, bottom: 34);
        addTearDown(tester.view.reset);
        await pumpPublishPage(
          tester,
          editing: false,
          contentType: type,
          withStickers: true,
        );
        await tester.tap(find.byTooltip('表情库'));
        await tester.pumpAndSettle();
        for (final size in [duoCoverLandscapeNoticeSize, const Size(790, 358)]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          final viewport = tester.getRect(
            find.byType(SingleChildScrollView).first,
          );
          final panel = tester.getRect(
            find.byKey(const Key('input-accessory-slot')),
          );
          final editor = tester.getRect(
            find.byKey(const Key('publish-editor')),
          );
          final visible = viewport.intersect(editor).height;
          expect(
            visible,
            greaterThanOrEqualTo(44),
            reason:
                'editor visible in $size, panel=${panel.height}, viewport=$viewport',
          );
          expect(
            panel.height,
            lessThanOrEqualTo((size.height - viewport.top) * .55 + .5),
          );
          expect(_pickerSticker('Smile').hitTestable(), findsWidgets);
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final type in [1, 2]) {
    testWidgets(
      'picker search follows the keyboard frame by frame type=$type',
      (tester) async {
        usePhoneViewport(tester);
        tester.view.viewPadding = const FakeViewPadding(bottom: 24);
        await pumpPublishPage(
          tester,
          editing: false,
          contentType: type,
          withStickers: true,
        );
        await tester.tap(find.byTooltip('表情库'));
        await tester.pumpAndSettle();
        final tools = find.byKey(const Key('publish-writing-tools'));
        double edge() => tester.getBottomLeft(tools).dy;
        final anchor = edge();
        final picker = find.byType(StickerPicker);
        await tester.tap(find.byTooltip('搜索全部表情'));
        await tester.pumpAndSettle();
        final search = find.descendant(
          of: picker,
          matching: find.byType(TextField),
        );
        await tester.tap(search);
        await tester.pumpAndSettle();
        expect(edge(), anchor);

        Future<void> moveKeyboard({required bool opening}) async {
          for (var i = 1; i <= 10; i++) {
            final inset = 30.0 * (opening ? i : 10 - i);
            final before = edge();
            tester.view.viewInsets = FakeViewPadding(bottom: inset);
            await tester.pump(const Duration(milliseconds: 16));
            final delta = opening ? before - edge() : edge() - before;
            expect(
              delta,
              inInclusiveRange(-.01, 30.01),
              reason: 'inset $inset',
            );
            if (opening) {
              expect(
                tester.getBottomLeft(search).dy,
                lessThanOrEqualTo(844 - inset),
              );
            }
          }
        }

        await moveKeyboard(opening: true);
        await tester.pumpAndSettle();
        final raised = edge();
        expect(raised, lessThan(anchor));
        await tester.tap(
          find.descendant(of: picker, matching: find.text('取消')),
        );
        await tester.pumpAndSettle();
        expect(search, findsNothing);
        expect(edge(), raised);
        await moveKeyboard(opening: false);
        await tester.pumpAndSettle();
        expect(edge(), anchor);
        expect(_pickerSticker('Smile').hitTestable(), findsWidgets);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'short composer keeps the keyboard and picker aligned type=$type',
      (tester) async {
        usePhoneViewport(tester);
        tester.view.viewPadding = const FakeViewPadding(bottom: 24);
        await pumpPublishPage(
          tester,
          editing: false,
          contentType: type,
          withStickers: true,
        );
        final editor = find.byKey(const Key('publish-editor'));
        final tools = find.byKey(const Key('publish-writing-tools'));
        final toggle = find.byTooltip('表情库');
        final hide = find.byTooltip('收起键盘');
        await tester.enterText(editor, 'Before after');
        final input = tester.widget<TextField>(editor).controller!;
        const caret = TextSelection.collapsed(offset: 6);
        input.selection = caret;
        tester.view.viewInsets = const FakeViewPadding(bottom: 336);
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 200));
        final origin = tester.getCenter(toggle);
        final bodyTop = tester.getTopLeft(editor).dy;
        final hidePosition = tester.getCenter(hide);
        expect(hidePosition.dy, origin.dy);
        expect(hidePosition.dx, greaterThan(origin.dx));
        expect(tester.getBottomLeft(tools).dy, 844 - 336);

        Future<void> frame(double inset, Finder switchButton) async {
          tester.view
            ..viewInsets = FakeViewPadding(bottom: inset)
            ..padding = FakeViewPadding(bottom: inset == 0 ? 24 : 0);
          await tester.pump(const Duration(milliseconds: 16));
          expect(
            tester.getCenter(switchButton),
            origin,
            reason: 'inset $inset',
          );
          expect(tester.getTopLeft(editor).dy, bodyTop, reason: 'inset $inset');
        }

        await tester.tap(toggle);
        for (final h in [336.0, 225.0, 80.0, 0.0]) {
          await frame(h, find.byTooltip('键盘'));
        }
        await tester.pumpAndSettle();
        expect(tester.getCenter(find.byTooltip('收起表情')), hidePosition);
        await tester.tap(find.byTooltip('键盘'));
        for (final h in [0.0, 80.0, 225.0, 336.0]) {
          await frame(h, toggle);
        }
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(editor).focusNode!.hasFocus, isTrue);
        expect(input.selection, caret);
        expect(input.text, 'Before after');
        // System Back after a panel handoff can leave the editor focused.
        tester.view.viewInsets = const FakeViewPadding();
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(editor).focusNode!.hasFocus, isTrue);
        expect(find.byKey(const Key('publish-gallery-add')), findsOneWidget);
        await tester.tap(toggle);
        tester.view.viewInsets = const FakeViewPadding();
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('收起表情'));
        await tester.pumpAndSettle();
        expect(find.byType(StickerPicker), findsNothing);
        expect(find.byKey(const Key('publish-gallery-add')), findsOneWidget);

        // Hardware keyboard: the editor gains focus but no IME arrives.
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('键盘'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 700));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('publish-gallery-add')), findsOneWidget);
        expect(find.byType(StickerPicker), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  }

  testWidgets('software keyboard leaves a useful moment writing viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpPublishPage(tester, editing: false, contentType: 2);
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    final bodyFocus = tester
        .widget<EditableText>(find.byType(EditableText).first)
        .focusNode;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(
      tester.widget<EditableText>(find.byType(EditableText).first).focusNode,
      same(bodyFocus),
    );
    expect(bodyFocus.hasFocus, isTrue);
    final editor = tester.getRect(find.byKey(const Key('publish-editor')));
    final viewport = tester.getRect(find.byType(SingleChildScrollView).first);
    expect(editor.top - viewport.top, lessThan(140));
    // The editor keeps a useful writing viewport above the keyboard: at least
    // its six minimum lines of body text stay visible, and the field itself
    // still fits inside the viewport.
    final TextStyle body = readingBodyStyle(
      tester.element(find.byKey(const Key('publish-editor'))),
    );
    expect(
      viewport.bottom - editor.top,
      greaterThan(body.fontSize! * body.height! * 6),
    );
    expect(viewport.bottom, greaterThanOrEqualTo(editor.bottom));
    expect(find.byTooltip('收起键盘'), findsOneWidget);
    expect(find.byTooltip('添加图片'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
  });

  for (final published in [true, false]) {
    testWidgets(
      'editing uses a distinct ${published ? 'published topic' : 'server draft'} identity',
      (tester) async {
        await pumpPublishPage(
          tester,
          editing: true,
          topicStatus: published ? 1 : 0,
        );
        await tester.enterText(find.byType(TextField).first, '本机修改');
        await tester.pump(const Duration(milliseconds: 800));
        await tester.pumpAndSettle();
        final draft = (await WritingStore().drafts(
          writingScope('http://fake.local', 1),
        )).single;
        expect(draft.key, published ? 'topic-edit-42' : 'server-draft-42');
        expect(
          draft.kind,
          published ? DraftKind.topicEdit : DraftKind.serverDraft,
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 600));
      },
    );
  }

  testWidgets('offline recovery preserves the server-draft identity', (
    tester,
  ) async {
    final scope = writingScope('http://fake.local', 1);
    await WritingStore().save(
      scope,
      const LocalDraft(
        key: 'server-draft-42',
        kind: DraftKind.serverDraft,
        title: '离线草稿',
        content: '草稿正文',
        contentType: 3,
        topicId: 42,
        categories: [],
        images: [],
        updatedAt: 1,
      ),
    );
    await pumpPublishPage(
      tester,
      editing: true,
      offline: true,
      localDraftKey: 'server-draft-42',
    );
    await tester.enterText(find.byType(TextField).first, '离线继续修改');
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    final draft = (await WritingStore().drafts(scope)).single;
    expect(draft.kind, DraftKind.serverDraft);
    expect(draft.key, 'server-draft-42');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('cloud draft URL finds its modern recovery copy while offline', (
    tester,
  ) async {
    final scope = writingScope('http://fake.local', 1);
    await WritingStore().save(
      scope,
      const LocalDraft(
        key: 'server-draft-42',
        kind: DraftKind.serverDraft,
        title: '离线草稿',
        content: '草稿正文',
        contentType: 3,
        topicId: 42,
        categories: [],
        images: [],
        updatedAt: 1,
      ),
    );
    await pumpPublishPage(tester, editing: true, offline: true);
    expect(find.byType(TextField), findsWidgets);
    await tester.enterText(find.byType(TextField).first, '离线继续修改');
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    final draft = (await WritingStore().drafts(scope)).single;
    expect(draft.kind, DraftKind.serverDraft);
    expect(draft.key, 'server-draft-42');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('new topics keep independent recovery drafts', (tester) async {
    await pumpPublishPage(tester, editing: false, contentType: 3);
    tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller
        .replaceText(0, 0, '第一篇', const TextSelection.collapsed(offset: 3));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await pumpPublishPage(tester, editing: false, contentType: 3);
    final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
    expect(editor.controller.document.toPlainText().trim(), isEmpty);
    editor.controller.replaceText(
      0,
      0,
      '第二篇',
      const TextSelection.collapsed(offset: 3),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    final drafts = await WritingStore().drafts(
      writingScope('http://fake.local', 1),
    );
    expect(
      drafts.map((d) => d.content.trim()),
      unorderedEquals(['第一篇', '第二篇']),
    );
    expect(drafts.map((d) => d.key).toSet(), hasLength(2));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'unfinished article autosaves locally and restores after reopening',
    (tester) async {
      await pumpPublishPage(tester, editing: false, contentType: 3);
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.replaceText(
        0,
        0,
        '只写到这里',
        const TextSelection.collapsed(offset: 5),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(find.text('已保存到本机'), findsOneWidget);
      final scope = writingScope('http://fake.local', 1);
      final saved = (await WritingStore().drafts(scope)).single;
      expect(saved.title, isEmpty);
      expect(saved.categories, isEmpty);
      expect(saved.content.trim(), '只写到这里');
      await tester.pumpWidget(const SizedBox.shrink());
      // Quill's visibility detector batches paint/dispose callbacks for 500ms.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await pumpPublishPage(
        tester,
        editing: false,
        contentType: 3,
        localDraftKey: saved.key,
      );
      expect(
        tester
            .widget<QuillEditor>(find.byType(QuillEditor))
            .controller
            .document
            .toPlainText()
            .trim(),
        '只写到这里',
      );
      expect(find.text('已恢复上次未完成的内容'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      // Quill's visibility detector batches paint/dispose callbacks for 500ms.
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('autosave failure keeps text and exposes a working retry', (
    tester,
  ) async {
    final store = _FailingWritingStore();
    await pumpPublishPage(tester, editing: false, localStore: store);
    final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
    editor.controller.replaceText(
      0,
      0,
      '请保留',
      const TextSelection.collapsed(offset: 3),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text('本机保存失败，请重试'), findsOneWidget);
    expect(editor.controller.document.toPlainText().trim(), '请保留');
    store.fail = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('已保存到本机'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('offline editor restores only the signed-in account draft', (
    tester,
  ) async {
    final store = WritingStore();
    await store.save(
      writingScope('http://fake.local', 1),
      const LocalDraft(
        key: 'new-3',
        title: 'A 私有草稿',
        content: '离线继续写',
        contentType: 3,
        topicId: 0,
        categories: [],
        images: [],
        updatedAt: 1,
      ),
    );
    await pumpPublishPage(
      tester,
      editing: false,
      offline: true,
      localDraftKey: 'new-3',
    );
    expect(find.text('A 私有草稿'), findsWidgets);
    expect(
      tester
          .widget<QuillEditor>(find.byType(QuillEditor))
          .controller
          .document
          .toPlainText()
          .trim(),
      '离线继续写',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await pumpPublishPage(
      tester,
      editing: false,
      userId: 2,
      offline: true,
      localDraftKey: 'new-3',
    );
    expect(find.text('A 私有草稿'), findsNothing);
    expect(find.byType(QuillEditor), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('server draft acknowledgement removes the local recovery copy', (
    tester,
  ) async {
    await pumpPublishPage(tester, editing: true);
    await tester.enterText(find.byType(TextField).first, '云端保存后的标题');
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    final scope = writingScope('http://fake.local', 1);
    expect(await WritingStore().drafts(scope), hasLength(1));
    // 软盘是通用的“保存”图形；原先叠放的书签与收藏混淆。
    final saveDraft = tester.widget<GfGlassIconButton>(
      find.byKey(const Key('publish-save-draft')),
    );
    expect(saveDraft.symbol, 'floppy');
    await tester.tap(find.byKey(const Key('publish-save-draft')));
    await tester.pumpAndSettle();
    expect(await WritingStore().drafts(scope), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(await WritingStore().drafts(scope), isEmpty);
  });

  testWidgets(
    'writing tools stay above keyboard and format the selected text',
    (tester) async {
      await pumpPublishPage(tester, editing: false, contentType: 3);
      await tester.enterText(
        find.byKey(const Key('publish-title')),
        'Article title',
      );
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.replaceText(
        0,
        0,
        'Selected words',
        const TextSelection(baseOffset: 0, extentOffset: 8),
      );
      await tester.tap(find.byType(QuillEditor));
      editor.controller.updateSelection(
        const TextSelection(baseOffset: 0, extentOffset: 8),
        ChangeSource.local,
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      final tools = find.byKey(const Key('publish-writing-tools'));
      final keyboardTop =
          tester.view.physicalSize.height / tester.view.devicePixelRatio -
          250 / tester.view.devicePixelRatio;
      expect(
        tester.getBottomLeft(tools).dy,
        lessThanOrEqualTo(keyboardTop + 0.01),
      );
      await tester.tap(find.byTooltip('粗体'));
      await tester.pump();
      expect(
        editor.controller.getSelectionStyle().attributes.containsKey(
          Attribute.bold.key,
        ),
        isTrue,
      );
      expect(editor.controller.document.toPlainText(), 'Selected words\n');
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(tools, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );
  testWidgets('article input nodes survive toolbar and autosave rebuilds', (
    tester,
  ) async {
    await pumpPublishPage(tester, editing: false, contentType: 3);
    final original = tester.widget<QuillEditor>(find.byType(QuillEditor));
    original.controller.replaceText(
      0,
      0,
      'Keep editing',
      const TextSelection.collapsed(offset: 5),
    );
    original.focusNode.requestFocus();
    await tester.pump();
    await tester.tap(find.byTooltip('粗体'));
    await tester.pumpAndSettle();
    final expanded = tester.widget<QuillEditor>(find.byType(QuillEditor));
    expect(identical(expanded.focusNode, original.focusNode), isTrue);
    expect(
      identical(expanded.scrollController, original.scrollController),
      isTrue,
    );
    expect(expanded.focusNode.hasFocus, isTrue);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(
      tester.widget<QuillEditor>(find.byType(QuillEditor)).focusNode.hasFocus,
      isTrue,
    );
    expect(original.controller.document.toPlainText(), 'Keep editing\n');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
  });

  testWidgets(
    'article preview return restores the active body selection and focus',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpPublishPage(tester, editing: false, contentType: 3);
      await tester.enterText(
        find.byKey(const Key('publish-title')),
        'Article title',
      );
      final original = tester.widget<QuillEditor>(find.byType(QuillEditor));
      original.controller.replaceText(
        0,
        0,
        'Selected words',
        const TextSelection(baseOffset: 0, extentOffset: 8),
      );
      original.focusNode.requestFocus();
      await tester.pumpAndSettle();
      final selection = original.controller.selection;
      final before = original.controller.document.toDelta();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(find.byType(QuillEditor), findsNothing);
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      final restored = tester.widget<QuillEditor>(find.byType(QuillEditor));
      expect(restored.focusNode.hasFocus, isTrue);
      expect(restored.controller.selection, selection);
      expect(restored.controller.document.toDelta(), before);
      expect(identical(restored.controller, original.controller), isTrue);
      expect(restored.controller.hasUndo, isTrue);
      restored.controller.undo();
      expect(restored.controller.document.toPlainText(), '\n');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 800));
    },
  );

  testWidgets(
    'article preview restores reading position without opening keyboard',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpPublishPage(
        tester,
        editing: true,
        contentType: 3,
        content: List.generate(50, (index) => 'Paragraph $index').join('\n\n'),
      );
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      final scroll = tester
          .widget<SingleChildScrollView>(
            find
                .ancestor(
                  of: find.byKey(const Key('publish-editor')),
                  matching: find.byType(SingleChildScrollView),
                )
                .first,
          )
          .controller!;
      editor.focusNode.requestFocus();
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('收起键盘'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      scroll.jumpTo(500);
      await tester.pumpAndSettle();
      expect(editor.focusNode.hasFocus, isFalse);
      final before = editor.controller.document.toDelta();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      scroll.jumpTo(900);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(scroll.offset, closeTo(500, 1));
      expect(editor.focusNode.hasFocus, isFalse);
      expect(editor.controller.document.toDelta(), before);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 800));
    },
  );

  for (final language in ['zh', 'en', 'ja', 'de']) {
    for (final width in [320.0, 1024.0]) {
      testWidgets('article toolbar at 200% text in $language on $width', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpPublishPage(
          tester,
          editing: false,
          contentType: 3,
          locale: Locale(language),
        );
        await tester.enterText(
          find.byKey(const Key('publish-title')),
          'Article title',
        );
        final controller = tester
            .widget<QuillEditor>(find.byType(QuillEditor))
            .controller;
        controller.replaceText(
          0,
          0,
          'Article body',
          const TextSelection.collapsed(offset: 12),
        );
        await tester.pumpAndSettle();
        final l10n = AppLocalizations.of(
          tester.element(find.byType(PublishPage)),
        );
        expect(find.byTooltip(l10n.publishUndo), findsOneWidget);
        expect(find.byTooltip(l10n.publishToolBold), findsOneWidget);
        await tester.tap(find.byKey(const Key('publish-appbar-submit')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(l10n.commonBack));
        await tester.pumpAndSettle();
        expect(find.byType(QuillEditor), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 800));
      });
    }
  }

  testWidgets('article toolbar follows undo history and selected formatting', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpPublishPage(tester, editing: false, contentType: 3);
    final l10n = AppLocalizations.of(tester.element(find.byType(PublishPage)));
    GfIconButton button(String label) => tester.widget<GfIconButton>(
      find.ancestor(
        of: find.byTooltip(label),
        matching: find.byType(GfIconButton),
      ),
    );
    expect(button('撤销').onPressed, isNull);
    expect(button('重做').onPressed, isNull);
    final undoSemantics = tester
        .getSemantics(find.byTooltip(l10n.publishUndo))
        .getSemanticsData();
    expect(undoSemantics.label, l10n.publishUndo);
    expect(undoSemantics.flagsCollection.isEnabled, Tristate.isFalse);
    expect(undoSemantics.hasAction(SemanticsAction.tap), isFalse);
    final controller = tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller;
    controller.replaceText(
      0,
      0,
      'Bold\nPlain',
      const TextSelection(baseOffset: 0, extentOffset: 4),
    );
    controller.formatSelection(Attribute.bold);
    await tester.pump();
    expect(button('撤销').onPressed, isNotNull);
    final boldSemantics = tester
        .getSemantics(find.byTooltip(l10n.publishToolBold))
        .getSemanticsData();
    expect(boldSemantics.label, l10n.publishToolBold);
    expect(boldSemantics.flagsCollection.isButton, isTrue);
    expect(boldSemantics.flagsCollection.isEnabled, Tristate.isTrue);
    expect(boldSemantics.hasAction(SemanticsAction.tap), isTrue);
    expect(boldSemantics.flagsCollection.isToggled, Tristate.isTrue);
    controller.updateSelection(
      const TextSelection.collapsed(offset: 7),
      ChangeSource.local,
    );
    await tester.pump();
    expect(
      tester
          .getSemantics(find.byTooltip(l10n.publishToolBold))
          .getSemanticsData()
          .flagsCollection
          .isToggled,
      Tristate.isFalse,
    );
    controller.undo();
    await tester.pump();
    expect(button('重做').onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
    semantics.dispose();
  });

  testWidgets('heading level picker applies h1/h2/h3 from the toolbar', (
    tester,
  ) async {
    await pumpPublishPage(tester, editing: false, contentType: 3);
    final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
    editor.controller.replaceText(
      0,
      0,
      'Selected words',
      const TextSelection(baseOffset: 0, extentOffset: 8),
    );
    await tester.tap(find.byType(QuillEditor));
    editor.controller.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 8),
      ChangeSource.local,
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();

    int? headerLevel() =>
        editor.controller
                .getSelectionStyle()
                .attributes[Attribute.header.key]
                ?.value
            as int?;

    // 轻点保持默认行为:应用二级标题。
    await tester.tap(find.byTooltip('标题 · 长按选级别'));
    await tester.pump();
    expect(headerLevel(), 2);

    // 长按打开级别菜单,提供 H1-H3 三个选项。
    await tester.longPress(find.byTooltip('标题 · 长按选级别'));
    await tester.pumpAndSettle();
    expect(find.text('一级标题'), findsOneWidget);
    expect(find.text('二级标题'), findsOneWidget);
    expect(find.text('三级标题'), findsOneWidget);
    await tester.tap(find.text('一级标题'));
    await tester.pumpAndSettle();
    expect(headerLevel(), 1);

    // 再次长按可切换到三级标题。
    await tester.longPress(find.byTooltip('标题 · 长按选级别'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('三级标题'));
    await tester.pumpAndSettle();
    expect(headerLevel(), 3);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  for (final type in [1, 2, 3]) {
    testWidgets('dismiss keyboard preserves type $type draft', (tester) async {
      await pumpPublishPage(tester, editing: false, contentType: type);
      final editor = type == 3
          ? find.byType(QuillEditor)
          : find.byKey(const Key('publish-editor'));
      await tester.ensureVisible(editor);
      await tester.tap(editor);
      await tester.pump();
      final inputFocus = type == 3
          ? tester.widget<QuillEditor>(editor).focusNode
          : tester.widget<TextField>(editor).focusNode;
      final rich = type == 3
          ? tester.widget<QuillEditor>(editor).controller
          : null;
      final simple = type != 3
          ? tester.widget<TextField>(editor).controller
          : null;
      if (rich != null) rich.replaceText(0, 0, 'Unsent article', null);
      if (simple != null) simple.text = 'Unsent moment';
      final draft = rich?.document.toPlainText() ?? simple!.text;
      final editingFocus = inputFocus ?? FocusManager.instance.primaryFocus!;
      expect(editingFocus.hasFocus, isTrue);
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      expect(find.byTooltip('收起键盘'), findsOneWidget);
      await tester.tap(find.byTooltip('收起键盘'));
      await tester.pump();
      expect(editingFocus.hasFocus, isFalse);
      expect(rich?.document.toPlainText() ?? simple!.text, draft);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    });
  }

  testWidgets(
    'rejected content can be edited without fetching its unavailable public page',
    (tester) async {
      final result = await pumpPublishPage(
        tester,
        editing: true,
        contentType: 2,
      );
      expect(find.byKey(const Key('publish-editor')), findsOneWidget);
      expect(
        tester
            .widget<GfButton>(find.byKey(const Key('publish-appbar-submit')))
            .onPressed,
        isNotNull,
      );
      expect(result.topicRepository.writes, isEmpty);
    },
  );

  testWidgets('a document parse failure can be retried and disposed safely', (
    tester,
  ) async {
    await pumpPublishPage(
      tester,
      editing: true,
      markdownConverter: _RejectingMarkdownConverter(),
    );
    expect(
      tester
          .widget<GfButton>(find.byKey(const Key('publish-appbar-submit')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('编辑模式加载完整载荷，窄屏可在编辑与实时预览间切换', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final result = await pumpPublishPage(tester, editing: true);

    expect(result.pageRepository.paths, <String>['/publish?id=42']);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      '原始标题',
    );
    expect(find.byKey(const Key('publish-editor')), findsOneWidget);
    expect(find.byKey(const Key('publish-preview')), findsNothing);

    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('publish-editor')), findsNothing);
    expect(find.byKey(const Key('publish-preview')), findsOneWidget);
    expect(find.text('预览标题'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('宽屏实时预览在输入停止 200ms 后更新', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pumpPublishPage(tester, editing: true);
    final Finder previewText = find.descendant(
      of: find.byKey(const Key('publish-preview')),
      matching: find.text('节流后的正文'),
    );
    final QuillController controller = tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller;

    controller.replaceText(
      0,
      controller.document.length - 1,
      '节流后的正文',
      const TextSelection.collapsed(offset: 6),
    );
    await tester.pump(const Duration(milliseconds: 199));
    expect(previewText, findsNothing);

    await tester.pump(const Duration(milliseconds: 1));
    expect(previewText, findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('仅移动编辑器选区不会重新转换实时预览', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final _CountingMarkdownConverter converter = _CountingMarkdownConverter();

    await pumpPublishPage(tester, editing: true, markdownConverter: converter);
    final QuillController controller = tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller;
    final int callsBeforeSelection = converter.documentToMarkdownCalls;

    controller.updateSelection(
      const TextSelection.collapsed(offset: 1),
      ChangeSource.local,
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(converter.documentToMarkdownCalls, callsBeforeSelection);

    controller.replaceText(
      0,
      0,
      '补充',
      const TextSelection.collapsed(offset: 2),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(
      converter.documentToMarkdownCalls,
      greaterThan(callsBeforeSelection),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets(
    'required publishing captcha loads a challenge and retries without losing the draft',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final result = await pumpPublishPage(
        tester,
        editing: true,
        requireCaptcha: true,
      );
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      final captcha = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == '验证码',
      );
      expect(captcha, findsOneWidget);
      expect(find.byType(GfCaptchaImage), findsOneWidget);
      expect(
        find.text(
          AppLocalizations.of(
            tester.element(captcha),
          ).publishCaptchaExplanation,
        ),
        findsOneWidget,
      );
      expect(find.text('原始标题'), findsOneWidget);
      await tester.tap(find.byType(GfCaptchaImage));
      await tester.pumpAndSettle();
      expect(
        find.text(
          AppLocalizations.of(
            tester.element(captcha),
          ).publishCaptchaExplanation,
        ),
        findsOneWidget,
      );
      await tester.enterText(captcha, 'WXYZ');
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          AppLocalizations.of(
            tester.element(captcha),
          ).publishCaptchaExplanation,
        ),
        findsOneWidget,
      );
      await tester.enterText(captcha, 'ABCD');
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(result.topicRepository.writes.single.title, '原始标题');
      expect(result.router.state.uri.path, '/p/99');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );

  testWidgets('publishing captcha without a publishing action stays generic', (
    tester,
  ) async {
    final result = await pumpPublishPage(
      tester,
      editing: true,
      requireCaptcha: true,
      captchaAction: 'login',
    );
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();

    expect(find.byType(GfCaptchaImage), findsOneWidget);
    expect(
      find.text(
        AppLocalizations.of(
          tester.element(find.byType(GfCaptchaImage)),
        ).publishCaptchaExplanation,
      ),
      findsNothing,
    );
    expect(result.topicRepository.writes, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('服务端草稿 editUrl 的 id 参数进入编辑模式', (tester) async {
    final result = await pumpPublishPage(
      tester,
      editing: true,
      editQueryKey: 'id',
    );

    expect(result.router.state.uri.queryParameters, <String, String>{
      'id': '42',
    });
    expect(result.pageRepository.paths, <String>['/publish?id=42']);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      '原始标题',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('发布提交编辑载荷并替换到话题详情路由', (tester) async {
    final result = await pumpPublishPage(tester, editing: true, resultId: 99);

    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();

    expect(result.topicRepository.writes, isEmpty);
    expect(find.byKey(const Key('publish-category-menu')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('publish-category-menu')),
        matching: find.text('开发'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();

    expect(result.topicRepository.writes, hasLength(1));
    final write = result.topicRepository.writes.single;
    expect(write.topicId, 42);
    expect(write.title, '原始标题');
    expect(write.content, contains('预览标题'));
    expect(write.categoryIds, <int>[2]);
    expect(write.topicStatus, 1);
    expect(result.router.state.uri.path, '/p/99');
    expect(find.text('topic-99'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('moments pick one category and the menu closes', (tester) async {
    usePhoneViewport(tester);
    final result = await pumpPublishPage(
      tester,
      editing: false,
      contentType: 2,
    );
    await tester.enterText(find.byKey(const Key('publish-editor')), '正文');
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    final menu = find.byKey(const Key('publish-category-menu'));
    expect(find.text('选择一个分区'), findsOneWidget);
    await tester.ensureVisible(menu);
    for (final (id, name) in [(1, '校园'), (3, '生活')]) {
      await tester.tap(menu);
      await tester.pumpAndSettle();
      // Single choice: no "up to" header in the menu.
      expect(find.textContaining('最多选'), findsNothing);
      await tester.tap(find.byKey(ValueKey('publish-category-$id')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey('publish-category-$id')), findsNothing);
      expect(
        find.descendant(of: menu, matching: find.text(name)),
        findsOneWidget,
      );
    }
    expect(find.descendant(of: menu, matching: find.text('校园')), findsNothing);
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    expect(result.topicRepository.writes.single.categoryIds, <int>[3]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('articles pick up to three categories with the menu open', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final result = await pumpPublishPage(tester, editing: true);
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    final menu = find.byKey(const Key('publish-category-menu'));
    await tester.ensureVisible(menu);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('最多选 3 个'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    for (final id in [1, 3]) {
      await tester.tap(find.byKey(ValueKey('publish-category-$id')));
      await tester.pumpAndSettle();
    }
    // The menu stays open while picking; a fourth choice is unavailable.
    expect(find.text('3/3'), findsOneWidget);
    expect(
      tester
          .widget<MenuItemButton>(
            find.byKey(const ValueKey('publish-category-4')),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('publish-category-2')));
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('publish-category-1')), findsNothing);
    expect(
      find.descendant(of: menu, matching: find.text('生活')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    expect(result.topicRepository.writes.single.categoryIds, <int>[1, 3]);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('article preview reorders body images in one undo step', (
    tester,
  ) async {
    usePhoneViewport(tester);
    final result = await pumpPublishPage(
      tester,
      editing: true,
      content:
          '开头\n\n![image](/a.png)\n\n中间\n\n![image](/b.png)\n\n![image](/c.png)\n',
    );
    final controller = tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller;
    expect(find.byKey(const Key('publish-image-order')), findsNothing);
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    final strip = find.byKey(const Key('publish-image-order-strip'));
    await tester.ensureVisible(strip);
    expect(find.text('图片顺序'), findsOneWidget);
    expect(find.bySemanticsLabel('第 3 张图片'), findsOneWidget);
    tester.widget<ReorderableListView>(strip).onReorderItem!(0, 2);
    await tester.pumpAndSettle();
    expect(documentImageUrls(controller.document), <String>[
      '/b.png',
      '/c.png',
      '/a.png',
    ]);
    expect(controller.document.toPlainText(), contains('中间'));
    controller.undo();
    await tester.pumpAndSettle();
    expect(documentImageUrls(controller.document), <String>[
      '/a.png',
      '/b.png',
      '/c.png',
    ]);
    controller.redo();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    final content = result.topicRepository.writes.single.content;
    expect(content.indexOf('/b.png'), lessThan(content.indexOf('/c.png')));
    expect(content.indexOf('/c.png'), lessThan(content.indexOf('/a.png')));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('保存草稿停留编辑页并显示成功反馈', (tester) async {
    final result = await pumpPublishPage(tester, editing: true, resultId: 55);

    await tester.ensureVisible(find.byKey(const Key('publish-save-draft')));
    await tester.tap(find.byKey(const Key('publish-save-draft')));
    await tester.pumpAndSettle();

    expect(result.topicRepository.writes, hasLength(1));
    expect(result.topicRepository.writes.single.topicStatus, 0);
    expect(result.router.state.uri.path, '/publish');
    expect(result.router.state.uri.queryParameters['topicId'], '42');
    expect(find.text('已保存为草稿'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  for (final type in [1, 2, 3]) {
    testWidgets(
      'rejected type $type opens its normal editor from content management and resubmits',
      (tester) async {
        final result = await pumpPublishPage(
          tester,
          editing: true,
          contentType: type,
          initialContentType: 3,
          content: 'Latest candidate body',
          fromContentManagement: true,
          locale: const Locale('en'),
        );
        await tester.tap(find.byType(GfPopupMenuButton<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Edit and resubmit'));
        await tester.pumpAndSettle();
        expect(result.pageRepository.paths.last, '/publish?id=42');
        expect(find.byType(PostEditor), findsNothing);
        expect(
          find.byType(QuillEditor),
          type == 3 ? findsOneWidget : findsNothing,
        );
        if (type == 3) {
          final controller = tester
              .widget<QuillEditor>(find.byType(QuillEditor))
              .controller;
          expect(
            controller.document.toPlainText(),
            contains('Latest candidate body'),
          );
          controller.replaceText(
            0,
            controller.document.length - 1,
            'Corrected candidate body',
            const TextSelection.collapsed(offset: 24),
          );
        } else {
          final body = find.byWidgetPredicate(
            (w) =>
                w is TextField && w.controller?.text == 'Latest candidate body',
          );
          expect(body, findsOneWidget);
          await tester.enterText(body, 'Corrected candidate body');
        }
        await tester.tap(find.byKey(const Key('publish-appbar-submit')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('publish-appbar-submit')));
        await tester.pumpAndSettle();
        final write = result.topicRepository.writes.single;
        expect(write.topicId, 42);
        expect(write.contentType, type);
        expect(write.content, contains('Corrected candidate body'));
        expect(write.topicStatus, 1);
        expect(result.router.state.uri.path, '/p/99');
        expect(
          find.text(
            pendingReviewMessage(
              AppLocalizations.of(tester.element(find.text('topic-99'))),
              checking: true,
            ),
          ),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 4));
      },
    );
  }

  testWidgets('内容管理编辑瞬间优先使用服务端类型而非文章默认值', (tester) async {
    final result = await pumpPublishPage(
      tester,
      editing: true,
      editQueryKey: 'id',
      contentType: 2,
      initialContentType: 3,
    );
    expect(find.byType(QuillEditor), findsNothing);
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    expect(result.topicRepository.writes.single.topicId, 42);
    expect(result.topicRepository.writes.single.contentType, 2);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('无分类内容可保存在本机但发布要求选择分类', (tester) async {
    final result = await pumpPublishPage(tester, editing: false, resultId: 55);
    await tester.enterText(find.byType(TextField).first, '无分类草稿');
    final QuillController controller = tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller;
    controller.replaceText(
      0,
      controller.document.length - 1,
      '草稿正文',
      const TextSelection.collapsed(offset: 4),
    );
    await tester.pump(const Duration(milliseconds: 250));

    await tester.ensureVisible(find.byKey(const Key('publish-save-draft')));
    await tester.tap(find.byKey(const Key('publish-save-draft')));
    await tester.pumpAndSettle();

    expect(find.text('已保存到本机'), findsOneWidget);
    expect(result.topicRepository.writes, isEmpty);

    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pump();
    expect(find.text('请至少选择一个分类'), findsOneWidget);
    expect(result.topicRepository.writes, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets(
    'empty article Next stays in edit and focuses its missing title',
    (tester) async {
      usePhoneViewport(tester);
      final result = await pumpPublishPage(
        tester,
        editing: false,
        contentType: 3,
      );
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(find.text('标题不能为空'), findsOneWidget);
      expect(find.byType(QuillEditor), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('publish-title')))
            .focusNode!
            .hasFocus,
        isTrue,
      );
      final controller = tester
          .widget<QuillEditor>(find.byType(QuillEditor))
          .controller;
      controller.replaceText(
        0,
        0,
        'Body without title',
        const TextSelection.collapsed(offset: 18),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('publish-appbar-submit')));
      await tester.pumpAndSettle();
      expect(find.text('标题不能为空'), findsOneWidget);
      expect(controller.document.toPlainText(), contains('Body without title'));
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('publish-title')))
            .focusNode!
            .hasFocus,
        isTrue,
      );
      expect(result.topicRepository.writes, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    },
  );

  for (final locale in ['zh', 'en', 'ja', 'de']) {
    testWidgets(
      'article Next validates whitespace then preserves corrected content $locale',
      (tester) async {
        usePhoneViewport(tester);
        final result = await pumpPublishPage(
          tester,
          editing: false,
          contentType: 3,
          locale: Locale(locale),
        );
        final l = AppLocalizations.of(tester.element(find.byType(PublishPage)));
        final title = find.byKey(const Key('publish-title'));
        final controller = tester
            .widget<QuillEditor>(find.byType(QuillEditor))
            .controller;
        await tester.enterText(title, '   ');
        controller.replaceText(
          0,
          0,
          ' \n\t',
          const TextSelection.collapsed(offset: 3),
        );
        await tester.tap(find.byKey(const Key('publish-appbar-submit')));
        await tester.pumpAndSettle();
        expect(find.text(l.publishTitleRequired), findsOneWidget);
        await tester.enterText(title, '保留标题');
        await tester.tap(find.byKey(const Key('publish-appbar-submit')));
        await tester.pumpAndSettle();
        expect(find.text(l.publishContentRequired), findsOneWidget);
        expect(
          tester
              .widget<QuillEditor>(find.byType(QuillEditor))
              .focusNode
              .hasFocus,
          isTrue,
        );
        expect(tester.widget<TextField>(title).controller!.text, '保留标题');
        controller.replaceText(
          0,
          controller.document.length - 1,
          '保留正文',
          const TextSelection.collapsed(offset: 4),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('publish-appbar-submit')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('publish-preview')), findsOneWidget);
        expect(find.text(l.publishContentRequired), findsNothing);
        expect(result.topicRepository.writes, isEmpty);
        await tester.tap(find.byTooltip(l.commonBack));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(title).controller!.text, '保留标题');
        expect(
          tester
              .widget<QuillEditor>(find.byType(QuillEditor))
              .controller
              .document
              .toPlainText(),
          contains('保留正文'),
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 600));
      },
    );
  }

  testWidgets('预览页只保留右上角发布按钮，保存草稿移入 AppBar', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpPublishPage(tester, editing: true);

    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('publish-footer-submit')), findsNothing);
    expect(find.byKey(const Key('publish-appbar-submit')), findsOneWidget);
    final Finder saveDraft = find.byKey(const Key('publish-save-draft'));
    expect(saveDraft, findsOneWidget);
    expect(
      find.descendant(of: find.byType(GfAppBar), matching: saveDraft),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('瞬间/提问编辑态只保留画廊图片入口', (tester) async {
    for (final type in [1, 2]) {
      await pumpPublishPage(tester, editing: false, contentType: type);
      expect(find.byTooltip('添加图片'), findsNothing);
      expect(find.byKey(const Key('publish-gallery-add')), findsOneWidget);
      expect(
        find.text('先选图片，再记录这一刻'),
        type == 2 ? findsOneWidget : findsNothing,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 600));
    }
  });

  testWidgets('文章类型保留底部工具栏图片入口', (tester) async {
    await pumpPublishPage(tester, editing: false, contentType: 3);
    expect(find.byTooltip('添加图片'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('宽屏预览同样只有右上角发布与保存草稿', (tester) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpPublishPage(tester, editing: true);

    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('publish-footer-submit')), findsNothing);
    expect(find.byKey(const Key('publish-save-draft')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(GfAppBar),
        matching: find.byKey(const Key('publish-save-draft')),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('publish-appbar-submit')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('iPad long preview scrolls without moving the writing canvas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1120, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpPublishPage(
      tester,
      editing: true,
      contentType: 1,
      content: List.generate(
        80,
        (i) => 'Paragraph $i of the iPad draft.',
      ).join('\n\n'),
    );
    final pane = find.byKey(const Key('publish-preview-pane'));
    expect(pane, findsOneWidget);
    expect(tester.getSize(pane).height, greaterThan(520));
    final before = tester.getTopLeft(find.byKey(const Key('publish-editor')));
    await tester.drag(pane, const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.byKey(const Key('publish-editor'))), before);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('iPad large text keeps a full-width editor and its draft', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1120, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpPublishPage(tester, editing: true, contentType: 1);
    final editor = find.byKey(const Key('publish-editor'));
    await tester.enterText(editor, 'A preserved accessible iPad draft');
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('publish-preview')), findsNothing);
    expect(tester.getSize(editor).width, greaterThan(800));
    tester.platformDispatcher.textScaleFactorTestValue = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('publish-preview-pane')), findsOneWidget);
    expect(
      tester.widget<TextField>(editor).controller!.text,
      'A preserved accessible iPad draft',
    );
    final keyboardTop = tester.view.physicalSize.height - 300;
    expect(
      tester.getRect(find.byKey(const Key('publish-writing-tools'))).bottom,
      lessThanOrEqualTo(keyboardTop),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('预览步 AppBar 保存草稿写回草稿并停留在预览步', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final result = await pumpPublishPage(tester, editing: true, resultId: 55);

    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('publish-preview')), findsOneWidget);

    await tester.tap(find.byKey(const Key('publish-save-draft')));
    await tester.pumpAndSettle();

    expect(result.topicRepository.writes, hasLength(1));
    expect(result.topicRepository.writes.single.topicStatus, 0);
    expect(result.topicRepository.writes.single.categoryIds, <int>[2]);
    expect(result.router.state.uri.path, '/publish');
    expect(result.router.state.uri.queryParameters['topicId'], '42');
    expect(find.byKey(const Key('publish-preview')), findsOneWidget);
    expect(find.text('已保存为草稿'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('预览步返回回到编辑步而不是离开页面', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final result = await pumpPublishPage(tester, editing: true);

    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('publish-preview')), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('publish-editor')), findsOneWidget);
    expect(find.byKey(const Key('publish-preview')), findsNothing);
    expect(result.router.state.uri.path, '/publish');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('编辑态有未保存改动时返回先确认，可留在编辑步', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpPublishPage(tester, editing: true);

    await tester.enterText(find.byType(TextField).first, '改动后的标题');
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    expect(find.text('保留这次创作？'), findsOneWidget);
    expect(find.text('可以保存到本机后离开，或放弃本次修改。'), findsOneWidget);

    await tester.tap(find.text('继续编辑'));
    await tester.pumpAndSettle();

    expect(find.text('保留这次创作？'), findsNothing);
    expect(find.byKey(const Key('publish-editor')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('预览步无分类仍可保存本机草稿但发布要求分类', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final result = await pumpPublishPage(
      tester,
      editing: true,
      categoryIds: const <int>[],
      resultId: 55,
    );

    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('publish-preview')), findsOneWidget);
    expect(result.topicRepository.writes, isEmpty);

    await tester.tap(find.byKey(const Key('publish-save-draft')));
    await tester.pumpAndSettle();
    expect(find.text('已保存到本机'), findsOneWidget);
    expect(result.topicRepository.writes, isEmpty);

    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();
    expect(find.text('请至少选择一个分类'), findsOneWidget);
    expect(result.topicRepository.writes, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('德语窄屏预览步 AppBar 的存草稿与发布按钮不溢出', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpPublishPage(tester, editing: true, locale: const Locale('de'));

    await tester.tap(find.byKey(const Key('publish-appbar-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('publish-preview')), findsOneWidget);
    expect(find.byTooltip('Entwurf speichern'), findsOneWidget);
    expect(find.text('Veröffentlichen'), findsOneWidget);
    // The overflow assertion is implicit: an unhandled RenderFlex overflow is
    // reported as a failure by the test binding (and prints the offending row).

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  for (final contentType in [1, 2, 3]) {
    testWidgets(
      'type $contentType stays usable with large German text on 320px',
      (tester) async {
        tester.view.physicalSize = const Size(320, 700);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpPublishPage(
          tester,
          editing: false,
          contentType: contentType,
          locale: const Locale('de'),
        );
        if (contentType == 3) {
          await tester.enterText(
            find.byKey(const Key('publish-title')),
            'Article title',
          );
          final controller = tester
              .widget<QuillEditor>(find.byType(QuillEditor))
              .controller;
          controller.replaceText(
            0,
            0,
            'Article body',
            const TextSelection.collapsed(offset: 12),
          );
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byKey(const Key('publish-appbar-submit')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('publish-preview')), findsOneWidget);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 600));
      },
    );
  }

  testWidgets('正文图片支持长按拖拽到其他段落', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Use a decoded image rather than depending on an HTTP failure icon and
    // whether the current test command includes the package's SVG assets.
    final imageProvider = MemoryImage(
      img.encodePng(img.Image(width: 120, height: 60)),
    );
    await pumpPublishPage(
      tester,
      editing: true,
      contentType: 3,
      content: '第一段\n\n![image](u1)\n\n第三段\n',
      imageProvider: imageProvider,
    );
    await tester.runAsync(
      () => precacheImage(
        imageProvider,
        tester.element(find.byType(QuillEditor)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('长按正文图片，可拖动到任意段落位置'), findsOneWidget);

    QuillController controllerOfEditor() =>
        tester.widget<QuillEditor>(find.byType(QuillEditor)).controller;

    String flatOf(Document document) => document
        .toDelta()
        .toList()
        .map((Operation op) => op.data is String ? op.data as String : '\uFFFC')
        .join();

    final QuillController controller = controllerOfEditor();
    final String before = flatOf(controller.document);
    expect(before.indexOf('\uFFFC'), greaterThan(before.indexOf('第一段')));
    expect(before.indexOf('\uFFFC'), lessThan(before.indexOf('第三段')));

    final Finder draggable = find.descendant(
      of: find.byType(QuillEditor),
      matching: find.byType(LongPressDraggable<ComposerImageDragPayload>),
    );
    expect(draggable, findsOneWidget);
    expect(draggable.hitTestable(), findsOneWidget);
    final Finder targetParagraph = find.descendant(
      of: find.byType(QuillEditor),
      matching: find.textContaining('第三段', findRichText: true),
    );
    expect(targetParagraph, findsOneWidget);
    expect(targetParagraph.hitTestable(), findsOneWidget);

    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(draggable),
    );
    await tester.pump(const Duration(milliseconds: 600));
    // Drop onto the actual paragraph instead of assuming a fixed image height
    // and pixel distance to the next line.
    await gesture.moveTo(tester.getCenter(targetParagraph));
    await tester.pump();
    // A drop line marks the slot below the paragraph under the finger.
    final Finder dropLine = find.byKey(const Key('publish-image-drop-line'));
    expect(dropLine, findsOneWidget);
    expect(
      tester.getRect(dropLine).top,
      greaterThan(tester.getRect(targetParagraph).top),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(dropLine, findsNothing);
    final String after = flatOf(controllerOfEditor().document);
    expect(after, isNot(before));
    // Drop semantics: the image lands directly below the dropped-on
    // paragraph — dragging onto 第三段 moves the image after it.
    expect(after.indexOf('\uFFFC'), greaterThan(after.indexOf('第三段')));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('拖拽自动滚动挂载页面滚动控制器', (tester) async {
    await pumpPublishPage(
      tester,
      editing: true,
      contentType: 3,
      content: '第一段\n\n![image](u1)\n\n第三段\n',
    );

    // Edge auto-scroll must drive the page scroll view; a detached
    // controller makes every autoscroll tick a no-op.
    final Finder pageScroll = find.ancestor(
      of: find.byKey(const Key('publish-editor')),
      matching: find.byType(SingleChildScrollView),
    );
    final SingleChildScrollView view = tester.widget<SingleChildScrollView>(
      pageScroll.first,
    );
    expect(view.controller, isNotNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('长文输入时页面跟随光标滚动外层视口（#1122）', (tester) async {
    usePhoneViewport(tester);
    await pumpPublishPage(
      tester,
      editing: true,
      contentType: 3,
      content: List.generate(40, (index) => '第 $index 段').join('\n\n'),
    );
    final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
    final Finder pageView = find
        .ancestor(
          of: find.byKey(const Key('publish-editor')),
          matching: find.byType(SingleChildScrollView),
        )
        .first;
    final ScrollController scroll = tester
        .widget<SingleChildScrollView>(pageView)
        .controller!;
    editor.focusNode.requestFocus();
    await tester.pumpAndSettle();
    expect(editor.focusNode.hasFocus, isTrue);
    expect(scroll.offset, 0);

    // 在文末继续输入：光标行超出视口后页面自动跟随。
    final int end = editor.controller.document.length - 1;
    editor.controller.replaceText(
      end,
      0,
      '末尾续写',
      TextSelection.collapsed(offset: end + 4),
    );
    await tester.pumpAndSettle();

    expect(scroll.offset, greaterThan(0));
    final Rect viewportRect = tester.getRect(pageView);
    final EditorState editorState = tester.state<EditorState>(
      find.byType(QuillRawEditor),
    );
    final Offset caret = editorState.renderEditor.localToGlobal(
      editorState.renderEditor
          .getLocalRectForCaret(editor.controller.selection.extent)
          .bottomLeft,
    );
    expect(caret.dy, greaterThan(viewportRect.top));
    expect(caret.dy, lessThanOrEqualTo(viewportRect.bottom - 11));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
  });

  testWidgets('键盘弹起压缩视口后光标行保持可见（#1122）', (tester) async {
    usePhoneViewport(tester);
    await pumpPublishPage(
      tester,
      editing: true,
      contentType: 3,
      content: List.generate(40, (index) => '第 $index 段').join('\n\n'),
    );
    final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
    final Finder pageView = find
        .ancestor(
          of: find.byKey(const Key('publish-editor')),
          matching: find.byType(SingleChildScrollView),
        )
        .first;
    final ScrollController scroll = tester
        .widget<SingleChildScrollView>(pageView)
        .controller!;
    editor.focusNode.requestFocus();
    await tester.pumpAndSettle();
    final int end = editor.controller.document.length - 1;
    editor.controller.replaceText(
      end,
      0,
      '末尾续写',
      TextSelection.collapsed(offset: end + 4),
    );
    await tester.pumpAndSettle();
    final double before = scroll.offset;

    // 键盘弹起：视口在光标不动的情况下变矮，跟随逻辑需要把光标行重新带回。
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(before));
    final Rect viewportRect = tester.getRect(pageView);
    final EditorState editorState = tester.state<EditorState>(
      find.byType(QuillRawEditor),
    );
    final Offset caret = editorState.renderEditor.localToGlobal(
      editorState.renderEditor
          .getLocalRectForCaret(editor.controller.selection.extent)
          .bottomLeft,
    );
    expect(caret.dy, lessThanOrEqualTo(viewportRect.bottom - 11));

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
  });

  testWidgets('正文图片在编辑器内等比缩放并限制最大高度（#1122）', (tester) async {
    usePhoneViewport(tester);
    final ImageProvider<Object> imageProvider = MemoryImage(
      img.encodePng(img.Image(width: 1200, height: 2000)),
    );
    await pumpPublishPage(
      tester,
      editing: true,
      contentType: 3,
      content: '第一段\n\n![image](u1)\n\n第三段\n',
      imageProvider: imageProvider,
    );
    await tester.runAsync(
      () => precacheImage(
        imageProvider,
        tester.element(find.byType(QuillEditor)),
      ),
    );
    await tester.pumpAndSettle();

    final Rect image = tester.getRect(
      find.descendant(
        of: find.byType(QuillEditor),
        matching: find.byType(Image),
      ),
    );
    final Rect editor = tester.getRect(find.byType(QuillEditor));
    // 高度上限 = 0.6 倍视口高（规范见 editor_embed_image.dart）。
    expect(image.height, lessThanOrEqualTo(844 * 0.6 + 0.5));
    // 等比缩放：1200x2000 的宽高比保持，且不超出编辑器宽度。
    expect(image.width, closeTo(image.height * 1200 / 2000, 0.5));
    expect(image.left, greaterThanOrEqualTo(editor.left - 0.5));
    expect(image.right, lessThanOrEqualTo(editor.right + 0.5));
    expect(image.center.dx, closeTo(editor.center.dx, 0.5));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
  });

  testWidgets('访客会话不显示本机保存状态且可正常离开（#705 回归）', (tester) async {
    await pumpPublishPage(
      tester,
      editing: false,
      userId: 0,
      viewerAuthenticated: false,
    );
    final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
    editor.controller.replaceText(
      0,
      0,
      'guest draft',
      const TextSelection.collapsed(offset: 11),
    );
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    // 无账号会话没有本机持久化：不得出现悬挂的“正在保存…”或任何保存失败状态。
    expect(find.text('正在保存…'), findsNothing);
    expect(find.text('本机保存失败，请重试'), findsNothing);
    expect(find.text('已保存到本机'), findsNothing);

    // “放弃修改”离开：guest 无本地草稿可删，删除路径被跳过，可直接离开。
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('保留这次创作？'), findsOneWidget);
    await tester.tap(find.text('放弃修改'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('publish-editor')), findsNothing);
    expect(find.text('home'), findsOneWidget);

    // 与本文件其他用例一致的收尾：让残留的自动保存/预览去抖定时器走完。
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 800));
  });
}
