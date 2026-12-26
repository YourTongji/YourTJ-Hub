import 'dart:async';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:forum_app/l10n/app_localizations.dart';
import 'package:forum_app/src/current_user.dart';
import 'package:forum_app/src/local/writing_store.dart';
import 'package:forum_app/src/pages/topic/mention_search.dart';
import 'package:forum_app/src/pages/topic/mention_session.dart';
import 'package:forum_app/src/pages/topic/post_editor.dart';
import 'package:forum_app/src/providers.dart';
import 'package:ui_kit/ui_kit.dart';
import 'pages_smoke_test.dart' show MemoryTokenStorage;
import 'fixtures/folded_duo.dart';

class _Posts extends PostRepository {
  _Posts(super.client, this.beforeWrite);
  final Future<void> Function() beforeWrite;
  Object? failure = const UnauthorizedException();
  int calls = 0;
  @override
  Future<UpdatePostResult> updatePost({
    required int postId,
    required String content,
  }) async {
    calls++;
    await beforeWrite();
    if (failure != null) throw failure!;
    return UpdatePostResult(
      id: postId,
      content: content,
      renderedContent: '',
      updatedAt: '',
    );
  }
}

class _Store extends WritingStore {
  bool fail = false;
  Completer<void>? pending;
  @override
  Future<void> save(
    String scope,
    LocalDraft draft, {
    bool Function()? isCurrent,
  }) async {
    if (fail) throw StateError('disk unavailable');
    await pending?.future;
    await super.save(scope, draft, isCurrent: isCurrent);
  }
}

final _field = find.descendant(
  of: find.byKey(const Key('post-edit-composer')),
  matching: find.byType(TextField),
);
Future<({ProviderContainer container, _Posts posts})> _open(
  WidgetTester tester,
  WritingStore store, {
  ValueNotifier<GfNativeWindowSnapshot>? window,
  int owner = 1,
  MentionUserSearch? searchUsers,
}) async {
  final client = GfApiClient(
    dio: Dio(),
    tokenStorage: MemoryTokenStorage(),
    baseUrl: 'https://example.test',
  );
  final posts = _Posts(client, () async {});
  final container = ProviderContainer(
    overrides: [
      apiClientProvider.overrideWithValue(client),
      if (searchUsers != null)
        mentionUserSearchProvider.overrideWithValue(searchUsers),
      postRepositoryProvider.overrideWithValue(posts),
      writingStoreProvider.overrideWithValue(store),
      currentUserProvider.overrideWith(
        (ref) async => CurrentUser(id: owner, username: 'author'),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: gfThemeData(Brightness.light),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: window == null
            ? null
            : (context, child) =>
                  ValueListenableBuilder<GfNativeWindowSnapshot>(
                    valueListenable: window,
                    child: child,
                    builder: (_, snapshot, navigator) => FoldableLayoutScope(
                      metrics: FoldableLayoutMetrics.resolve(
                        size: snapshot.size,
                        safeArea: snapshot.safeArea,
                        nativeWindow: snapshot,
                      ),
                      child: navigator!,
                    ),
                  ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPostEditor(
                context,
                postId: 42,
                content: 'original reply',
              ),
              child: const Text('Open editor'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open editor'));
  await tester.pumpAndSettle();
  return (container: container, posts: posts);
}

void main() {
  testWidgets('short post edit shares keyboard space with mention results', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = duoCoverLandscapeNoticeSize;
    tester.view.padding = const FakeViewPadding(right: 84);
    tester.view.viewPadding = tester.view.padding;
    addTearDown(tester.view.reset);
    await _open(
      tester,
      WritingStore(),
      searchUsers: (q) async => [
        for (var i = 0; i < 8; i++)
          MentionUser(id: i + 2, username: 'alice$i', avatarUrl: ''),
      ],
    );
    final field = find.descendant(
      of: _field,
      matching: find.byType(EditableText),
    );
    final editor = tester.state<EditableTextState>(field);
    await tester.enterText(field, 'original reply @al');
    tester.view.viewInsets = const FakeViewPadding(bottom: 193);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(field.hitTestable(), findsOneWidget);
    expect(find.text('Save').hitTestable(), findsOneWidget);
    final first = find.text('@alice0');
    expect(tester.getRect(first).right, lessThanOrEqualTo(678 - 84));
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(first, findsNothing);
    expect(tester.state(field), same(editor));
    expect(editor.widget.focusNode.hasFocus, isTrue);
    expect(editor.widget.controller.text, 'original reply @alice0 ');
    expect(tester.getRect(_field).bottom, lessThanOrEqualTo(422 - 193));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'reply edits are durably recoverable before session-expiring HTTP',
    (tester) async {
      final store = WritingStore();
      final client = GfApiClient(
        dio: Dio(),
        tokenStorage: MemoryTokenStorage(),
        baseUrl: 'https://example.test',
      );
      List<LocalDraft>? atRequest;
      final posts = _Posts(client, () async {
        atRequest = await store.drafts(writingScope('https://example.test', 1));
      });
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(client),
          postRepositoryProvider.overrideWithValue(posts),
          writingStoreProvider.overrideWithValue(store),
          currentUserProvider.overrideWith(
            (ref) async => const CurrentUser(id: 1, username: 'alice'),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const PostEditor(postId: 42, content: 'original reply'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.descendant(
        of: find.byKey(const Key('post-edit-composer')),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, 'final uncommitted edit');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(posts.calls, 1);
      expect(atRequest, hasLength(1));
      expect(atRequest!.single.content, 'final uncommitted edit');
      // The recovery copy belongs to A and the current site, never another account.
      expect(
        await store.drafts(writingScope('https://example.test', 2)),
        isEmpty,
      );
      expect(
        await store.drafts(writingScope('https://another.test', 1)),
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'save and leave keeps an edit locally and retries a failed write',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = duoCoverLandscapeNoticeSize;
      tester.view.padding = const FakeViewPadding(right: 84);
      addTearDown(tester.view.reset);
      final store = _Store()..fail = true;
      final result = await _open(tester, store);
      const text = 'Unpublished edit';
      await tester.enterText(_field, text);
      final l10n = AppLocalizations.of(tester.element(find.byType(PostEditor)));
      Future<void> leave() async {
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        final action = find.text(l10n.draftKeepAndLeave);
        expect(action.hitTestable(), findsOneWidget);
        await tester.tap(action);
        await tester.pumpAndSettle();
      }

      await leave();
      expect(find.text(l10n.draftLocalSaveFailed), findsOneWidget);
      expect(tester.widget<TextField>(_field).controller!.text, text);
      expect(result.posts.calls, 0);
      store.fail = false;
      await tester.enterText(_field, '$text again');
      await leave();
      expect(find.byType(PostEditor), findsNothing);
      final owner = writingScope('https://example.test', 1);
      expect((await store.drafts(owner)).single.content, '$text again');
      expect(result.posts.calls, 0);
      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_field).controller!.text, '$text again');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a session change cancels pending save and leave', (
    tester,
  ) async {
    final store = _Store()..pending = Completer<void>();
    final result = await _open(tester, store);
    await tester.enterText(_field, 'private edit');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    final action = find.text('Save and leave');
    expect(action.hitTestable(), findsOneWidget);
    await tester.tap(action);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.widget<TextField>(_field).readOnly, isTrue);
    result.container.read(offlineCacheEpochProvider.notifier).invalidate();
    store.pending!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Open editor'), findsOneWidget);
    expect(result.posts.calls, 0);
    expect(
      await store.drafts(writingScope('https://example.test', 1)),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a storage failure blocks HTTP and keeps input for a manual retry',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 844);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final store = _Store()..fail = true;
      final result = await _open(tester, store);
      await tester.enterText(_field, 'never discard this input');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(result.posts.calls, 0);
      expect(
        tester.widget<TextField>(_field).controller!.text,
        'never discard this input',
      );
      expect(
        find.text(
          AppLocalizations.of(
            tester.element(find.byType(PostEditor)),
          ).draftLocalSaveFailed,
        ),
        findsOneWidget,
      );
      final failure = find.text(
        AppLocalizations.of(
          tester.element(find.byType(PostEditor)),
        ).draftLocalSaveFailed,
      );
      final failureBox = tester.getRect(failure);
      expect(failureBox.width, greaterThan(100));
      expect(failureBox.height, greaterThan(10));
      expect(tester.takeException(), isNull);
      store.fail = false;
      result.posts.failure = null;
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(result.posts.calls, 1);
      expect(find.byType(PostEditor), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(
        await store.drafts(writingScope('https://example.test', 1)),
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'same-account reopen restores edits without replay; discard is durable',
    (tester) async {
      final store = WritingStore();
      final first = await _open(tester, store);
      await tester.enterText(_field, 'recover my reply edit');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(first.posts.calls, 1);
      first.container.read(offlineCacheEpochProvider.notifier).invalidate();
      await tester.pumpWidget(const SizedBox());
      final second = await _open(tester, store, owner: 2);
      expect(
        tester.widget<TextField>(_field).controller!.text,
        'original reply',
      );
      expect(second.posts.calls, 0);
      second.container.read(offlineCacheEpochProvider.notifier).invalidate();
      await tester.pumpWidget(const SizedBox());
      final restored = await _open(tester, store);
      expect(
        tester.widget<TextField>(_field).controller!.text,
        'recover my reply edit',
      );
      expect(restored.posts.calls, 0);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(
        (await store.drafts(
          writingScope('https://example.test', 1),
        )).single.content,
        'recover my reply edit',
      );
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard changes'));
      await tester.pumpAndSettle();
      expect(find.byType(PostEditor), findsNothing);
      await tester.pump(const Duration(seconds: 2));
      expect(
        await store.drafts(writingScope('https://example.test', 1)),
        isEmpty,
      );
      expect(restored.posts.calls, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'reply field and actions stay in the wider pane through a live fold',
    (tester) async {
      const size = duoLandscapeSize;
      const fold = duoDivision;
      const right = EdgeInsets.only(right: 84);
      const left = EdgeInsets.only(left: 84);
      final window = ValueNotifier(
        const GfNativeWindowSnapshot(size: size, safeArea: right),
      );
      addTearDown(window.dispose);
      addTearDown(tester.view.reset);
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = size
        ..viewPadding = const FakeViewPadding(right: 84)
        ..padding = const FakeViewPadding(right: 84);
      await _open(tester, WritingStore(), window: window);
      final editable = find.descendant(
        of: _field,
        matching: find.byType(EditableText),
      );
      final state = tester.state<EditableTextState>(editable);
      await tester.enterText(_field, 'reply in progress');
      const selection = TextSelection(baseOffset: 2, extentOffset: 4);
      state.widget.controller.selection = selection;
      tester.view.viewInsets = const FakeViewPadding(bottom: 264);
      await tester.pumpAndSettle();
      final flat = tester.getRect(_field);
      expect(flat.overlaps(fold), isTrue);
      final original = find.byKey(const Key('post-edit-original'));
      expect(original, findsNothing);

      for (final inset in [right, left, right]) {
        final safe = FakeViewPadding(left: inset.left, right: inset.right);
        tester.view
          ..viewPadding = safe
          ..padding = safe;
        window.value = GfNativeWindowSnapshot(
          size: size,
          safeArea: inset,
          divisionRects: const [fold],
        );
        await tester.pumpAndSettle();
        for (final control in [
          _field,
          find.byTooltip('Close'),
          find.text('Save'),
        ]) {
          final rect = tester.getRect(control.hitTestable().first);
          expect(
            rect.left,
            greaterThanOrEqualTo(inset == right ? 0 : fold.right),
          );
          expect(
            rect.right,
            lessThanOrEqualTo(inset == right ? fold.left : size.width),
          );
          expect(rect.bottom, lessThanOrEqualTo(size.height - 264));
        }
        expect(original, findsOneWidget);
        expect(
          find.descendant(of: original, matching: find.text('original reply')),
          findsOneWidget,
        );
        final reference = tester.getRect(original);
        expect(reference.overlaps(fold), isFalse);
        expect(reference.overlaps(tester.getRect(_field)), isFalse);
        expect(reference.bottom, lessThanOrEqualTo(size.height - 264));
        expect(tester.state(editable), same(state));
        expect(state.widget.focusNode.hasFocus, isTrue);
        expect(state.widget.controller.selection, selection);
        expect(state.widget.controller.text, 'reply in progress');
      }
      window.value = const GfNativeWindowSnapshot(size: size, safeArea: right);
      await tester.pumpAndSettle();
      expect(tester.getRect(_field), flat);
      expect(original, findsNothing);
      expect(tester.state(editable), same(state));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'changing session during preflight cancels the disk write and HTTP',
    (tester) async {
      final store = _Store()..pending = Completer<void>();
      final result = await _open(tester, store);
      await tester.enterText(_field, 'old account edit');
      await tester.tap(find.text('Save'));
      await tester.pump();
      result.container.read(offlineCacheEpochProvider.notifier).invalidate();
      store.pending!.complete();
      await tester.pumpAndSettle();
      expect(result.posts.calls, 0);
      expect(
        await store.drafts(writingScope('https://example.test', 1)),
        isEmpty,
      );
      expect(
        await store.drafts(writingScope('https://example.test', 2)),
        isEmpty,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('401 editor cleanup cannot pop the replacement login route', (
    tester,
  ) async {
    final store = WritingStore();
    final client = GfApiClient(
      dio: Dio(),
      tokenStorage: MemoryTokenStorage(),
      baseUrl: 'https://example.test',
    );
    late GoRouter router;
    late ProviderContainer container;
    final posts = _Posts(client, () async {
      container.read(offlineCacheEpochProvider.notifier).invalidate();
      router.go('/login');
    });
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () => showPostEditor(
                context,
                postId: 42,
                content: 'original reply',
              ),
              child: const Text('Open editor'),
            ),
          ),
        ),
        GoRoute(
          path: '/login',
          builder: (_, _) => const Scaffold(body: Text('replacement login')),
        ),
      ],
    );
    addTearDown(router.dispose);
    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(client),
        postRepositoryProvider.overrideWithValue(posts),
        writingStoreProvider.overrideWithValue(store),
        currentUserProvider.overrideWith(
          (ref) async => const CurrentUser(id: 1, username: 'author'),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          theme: gfThemeData(Brightness.light),
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open editor'));
    await tester.pumpAndSettle();
    await tester.enterText(_field, 'preserve me across 401');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(router.state.uri.path, '/login');
    expect(find.text('replacement login'), findsOneWidget);
    expect(posts.calls, 1);
    expect(
      (await store.drafts(
        writingScope('https://example.test', 1),
      )).single.content,
      'preserve me across 401',
    );
    await tester.pumpWidget(const SizedBox());
  });
}
