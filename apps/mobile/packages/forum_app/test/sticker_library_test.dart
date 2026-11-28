import 'dart:async';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:forum_app/src/widgets/stickers/sticker_library_state.dart';
import 'package:forum_app/src/widgets/stickers/sticker_library_page.dart';
import 'package:forum_app/src/widgets/stickers/sticker_picker.dart';
import 'package:forum_app/src/widgets/stickers/resolved_sticker_content.dart';
import 'package:forum_app/src/providers.dart';
import 'package:forum_app/src/offline/drift_cache.dart';
import 'package:forum_app/src/storage/storage_providers.dart';

class _Tokens implements TokenStorage {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {}
}

const official = StickerItemPayload(
  name: 'smile',
  url: '/smile.png',
  displayName: 'Smile',
  pack: 'Faces',
);
const personal = StickerItemPayload(
  name: 'user_42',
  url: '/private.png',
  displayName: 'Mine',
  isOfficial: false,
);

const pendingPersonal = StickerItemPayload(
  name: 'u_pending1',
  url: '/pending.png',
  displayName: 'PendingOne',
  isOfficial: false,
  isEnabled: false,
  reviewStatus: 'pending',
);

class _Repository extends StickerRepository {
  _Repository() : super(GfApiClient(dio: Dio(), tokenStorage: _Tokens()));
  List<StickerItemPayload> members = [official];
  List<StickerItemPayload> officialItems = [official];
  bool failOrder = false;
  bool failSave = false;
  final savedLabels = <String?>[];
  int resolveFailures = 0;
  Completer<StickerItemPayload>? pendingSave;
  Completer<List<StickerItemPayload>>? pendingMine;
  List<String>? resolvedNames;

  /// Null behaves like a server without official pack metadata.
  List<StickerOfficialPackPayload>? packList;
  @override
  Future<List<StickerItemPayload>> list() async => [...officialItems];
  @override
  Future<List<StickerOfficialPackPayload>> officialPacks() async =>
      packList ?? (throw StateError('unsupported'));
  @override
  Future<List<StickerItemPayload>> mine() async {
    final pending = pendingMine;
    pendingMine = null;
    return pending == null ? [...members] : pending.future;
  }

  @override
  Future<List<StickerItemPayload>> resolve(List<String> names) async {
    resolvedNames = names;
    if (resolveFailures-- > 0) throw StateError('offline');
    return [personal];
  }

  @override
  Future<StickerItemPayload> save({
    String? stickerName,
    String? fileName,
    String? displayName,
  }) async {
    savedLabels.add(displayName);
    if (failSave) throw StateError('offline');
    final item = pendingSave == null ? personal : await pendingSave!.future;
    members = [...members.where((entry) => entry.name != item.name), item];
    return item;
  }

  @override
  Future<void> remove(String name) async {
    members.removeWhere((e) => e.name == name);
  }

  @override
  Future<void> reorder(List<String> names) async {
    if (failOrder) throw StateError('stale order');
    members = names
        .map((name) => members.firstWhere((e) => e.name == name))
        .toList();
  }
}

/// Picker cells show only the image; their accessible label names them.
Finder _pickerSticker(String label) => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      widget.properties.label == label &&
      widget.child is InkWell,
);

void main() {
  test(
    'stale official catalog updates autocomplete after revalidation',
    () async {
      final repository = _Repository()..officialItems = [];
      final persisted = Completer<void>();
      final now = DateTime.utc(2026, 11, 28);
      final library = StickerLibrary(
        repository,
        now: () => now,
        readCached: () async => (
          items: [official],
          savedAt: now.subtract(const Duration(minutes: 10)),
        ),
        writeCached: (_, _) async => persisted.complete(),
      );
      final collection = StickerCollection(repository, library);
      addTearDown(() {
        collection.dispose();
        library.dispose();
      });
      final displayed = <List<String>>[];
      collection.addListener(
        () => displayed.add(
          collection.officialInPackOrder.map((item) => item.name).toList(),
        ),
      );

      await collection.loadOfficial();
      await persisted.future;
      expect(displayed, contains(equals(['smile'])));
      expect(collection.officialInPackOrder, isEmpty);
    },
  );

  test(
    'clearing forum storage removes catalog and fences a delayed refresh',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      final cache = DriftOfflineCache(
        db,
        resolveScope: () async =>
            CacheScope('https://site.example', 0, language: ''),
      );
      await cache.writeOfficialStickers([official]);

      final started = Completer<void>();
      final answer = Completer<void>();
      final dio = Dio(BaseOptions(baseUrl: 'https://site.example'))
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) async {
              started.complete();
              await answer.future;
              handler.resolve(
                Response(
                  requestOptions: options,
                  data: {
                    'code': 0,
                    'result': [official.toJson()],
                  },
                ),
              );
            },
          ),
        );
      final container = ProviderContainer(
        overrides: [
          offlineDatabaseProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(
            GfApiClient(
              dio: dio,
              tokenStorage: _Tokens(),
              baseUrl: 'https://site.example',
            ),
          ),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      final library = container.read(stickerLibraryProvider);
      expect((await library.load()).single.name, 'smile');
      final pending = library.load(refresh: true);
      await started.future;
      final coordinator = container.read(cacheCoordinatorProvider);
      expect(
        (await coordinator.clear({CacheCategory.forum})).succeeded,
        isTrue,
      );
      final replacement = container.read(stickerLibraryProvider);
      expect(replacement, isNot(same(library)));
      expect(replacement.isLoaded, isFalse);
      answer.complete();
      await pending;
      expect(await cache.readOfficialStickers(), isNull);
    },
  );

  test(
    'busy library rejects every skipped mutation instead of succeeding',
    () async {
      final repository = _Repository()..pendingSave = Completer();
      final collection = StickerCollection(
        repository,
        StickerLibrary(repository),
      );
      addTearDown(collection.dispose);
      await collection.loadMine();
      final pending = collection.save(stickerName: personal.name);
      await expectLater(
        collection.save(stickerName: official.name),
        throwsStateError,
      );
      await expectLater(collection.remove({official.name}), throwsStateError);
      await expectLater(collection.reorder(0, 0), throwsStateError);
      expect(collection.busy, isTrue);
      expect(collection.mine, [official]);
      repository.pendingSave!.complete(personal);
      await pending;
      expect(collection.mine, [official, personal]);
      expect(collection.busy, isFalse);
    },
  );

  testWidgets('picker never confirms a collection skipped by another write', (
    tester,
  ) async {
    final repository = _Repository()..members = [];
    final state = StickerCollection(repository, StickerLibrary(repository));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [stickerCollectionProvider.overrideWith((_) => state)],
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: Scaffold(
            body: SizedBox(height: 300, child: StickerPicker(onInsert: (_) {})),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Official'));
    await tester.pumpAndSettle();
    // Holding opens the preview bubble; the secondary entry keeps the menu.
    await tester.tap(_pickerSticker('Smile'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Save to my stickers'), findsOneWidget);
    repository.pendingSave = Completer();
    final pending = state.save(stickerName: personal.name);
    // The action sheet was opened before another surface began its write.
    await tester.tap(find.text('Save to my stickers'));
    await tester.pumpAndSettle();
    expect(find.text('Saved to your stickers'), findsNothing);
    expect(
      find.text('Could not complete this action. Try again.'),
      findsOneWidget,
    );
    repository.pendingSave!.complete(personal);
    await pending;
    expect(state.mine, [personal]);
  });

  testWidgets(
    'rename failure keeps its draft and retry closes only after saving',
    (tester) async {
      final repository = _Repository()
        ..members = [personal]
        ..failSave = true;
      final state = StickerCollection(repository, StickerLibrary(repository));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [stickerCollectionProvider.overrideWith((_) => state)],
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            home: const StickerLibraryPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Sticker actions: Mine'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'My new label');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'My new label',
      );
      expect(
        find.text('Could not complete this action. Try again.'),
        findsOneWidget,
      );
      repository.failSave = false;
      repository.pendingSave = Completer<StickerItemPayload>();
      final submit = tester
          .widget<TextField>(find.byType(TextField))
          .onSubmitted!;
      submit('My new label');
      submit('My new label');
      await tester.pump();
      expect(repository.savedLabels, ['My new label', 'My new label']);
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);
      repository.pendingSave!.complete(
        StickerItemPayload(
          name: personal.name,
          url: personal.url,
          displayName: 'My new label',
          isOfficial: false,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.text('My new label'), findsOneWidget);
    },
  );

  testWidgets('rename dialog discards its draft across an account change', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        stickerCollectionProvider.overrideWith((ref) {
          ref.watch(offlineCacheEpochProvider);
          final repository = _Repository()..members = [personal];
          return StickerCollection(repository, StickerLibrary(repository));
        }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: const StickerLibraryPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sticker actions: Mine'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Private account label');
    container.read(offlineCacheEpochProvider.notifier).invalidate();
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Private account label'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'pending personal sticker shows review state and remove-only actions',
    (tester) async {
      final repository = _Repository()..members = [pendingPersonal];
      final state = StickerCollection(repository, StickerLibrary(repository));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [stickerCollectionProvider.overrideWith((_) => state)],
          child: MaterialApp(
            theme: gfThemeData(Brightness.light),
            home: const StickerLibraryPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('PendingOne'), findsOneWidget);
      expect(find.text('Under review'), findsOneWidget);
      // A non-available item must not open the preview on tap.
      await tester.tap(find.text('PendingOne'));
      await tester.pumpAndSettle();
      expect(find.text('Live preview'), findsNothing);
      // Its action sheet keeps only removal.
      await tester.tap(find.byTooltip('Sticker actions: PendingOne'));
      await tester.pumpAndSettle();
      expect(find.text('Remove'), findsOneWidget);
      expect(find.text('Rename'), findsNothing);
      expect(find.text('View larger'), findsNothing);
    },
  );

  testWidgets('picker tabs hide pending personal stickers', (tester) async {
    final repository = _Repository()..members = [pendingPersonal];
    final state = StickerCollection(repository, StickerLibrary(repository));
    await state.loadMine();
    final inserted = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [stickerCollectionProvider.overrideWith((_) => state)],
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: Scaffold(
            body: SizedBox(
              height: 300,
              child: StickerPicker(onInsert: inserted.add),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mine'));
    await tester.pumpAndSettle();
    expect(find.text('PendingOne'), findsNothing);
    expect(inserted, isEmpty);
  });

  testWidgets('sticker management clears private page state across accounts', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [
        stickerCollectionProvider.overrideWith((ref) {
          ref.watch(offlineCacheEpochProvider);
          final repository = _Repository();
          return StickerCollection(repository, StickerLibrary(repository));
        }),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: const StickerLibraryPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Select'));
    await tester.pump();
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(find.text('Remove (1)'), findsOneWidget);
    container.read(offlineCacheEpochProvider.notifier).invalidate();
    await tester.pumpAndSettle();
    expect(find.text('Remove (1)'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.widgetWithText(TextButton, 'Select'), findsOneWidget);
    expect(find.text('Smile'), findsOneWidget);
  });

  test(
    'selection replacement preserves the rest of a draft and never sends',
    () {
      final controller = TextEditingController(text: 'hello selected tail');
      addTearDown(controller.dispose);
      insertStickerText(
        controller,
        personal.token,
        selection: const TextSelection(baseOffset: 6, extentOffset: 14),
      );
      expect(controller.text, 'hello ${personal.token} tail');
      expect(controller.selection.baseOffset, 6 + personal.token.length);
      insertStickerText(controller, official.token);
      expect(controller.text, 'hello ${personal.token}${official.token} tail');
    },
  );
  test(
    'shared personal assets resolve without exposing them as official',
    () async {
      final repository = _Repository();
      final library = StickerLibrary(repository);
      await library.resolveContent('[:sticker:smile:] ${personal.token}');
      expect(repository.resolvedNames, ['user_42']);
      expect(library.urlByName['user_42'], '/private.png');
      expect(await library.load(), [official]);
    },
  );
  test('remove membership preserves historical asset resolution', () async {
    final repository = _Repository()..members = [personal];
    final library = StickerLibrary(repository);
    final collection = StickerCollection(repository, library);
    addTearDown(collection.dispose);
    await collection.loadMine();
    await collection.remove({'user_42'});
    expect(collection.mine, isEmpty);
    expect(library.urlByName['user_42'], '/private.png');
  });
  test('failed stale reorder refreshes concurrent membership', () async {
    final repository = _Repository()..members = [official, personal];
    final collection = StickerCollection(
      repository,
      StickerLibrary(repository),
    );
    addTearDown(collection.dispose);
    await collection.loadMine();
    repository.members = [official];
    repository.failOrder = true;
    await expectLater(collection.reorder(0, 1), throwsStateError);
    expect(collection.mine, [official]);
    expect(collection.busy, isFalse);
  });
  test(
    'old-session save completion never populates a disposed library',
    () async {
      final repository = _Repository()..pendingSave = Completer();
      final collection = StickerCollection(
        repository,
        StickerLibrary(repository),
      );
      final future = collection.save(stickerName: personal.name);
      collection.dispose();
      repository.pendingSave!.complete(personal);
      await future;
      expect(collection.mine, isEmpty);
      expect(collection.library.urlByName, isEmpty);
    },
  );
  test(
    'recent is deduplicated and isolated between account/site instances',
    () {
      final repo = _Repository();
      final first = StickerCollection(repo, StickerLibrary(repo));
      final second = StickerCollection(repo, StickerLibrary(repo));
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      first.used(personal);
      first.used(official);
      first.used(personal);
      expect(first.recent, [personal, official]);
      expect(second.recent, isEmpty);
    },
  );

  test(
    'a stale library fetch cannot overwrite a just-saved membership',
    () async {
      final repo = _Repository()..pendingMine = Completer();
      final pendingMine = repo.pendingMine!;
      final state = StickerCollection(repo, StickerLibrary(repo));
      addTearDown(state.dispose);
      final fetch = state.loadMine();
      await state.save(stickerName: personal.name);
      pendingMine.complete([]);
      await fetch;
      expect(state.mine, [official, personal]);
      expect(state.mineLoaded, isTrue);
    },
  );

  test(
    'disabled official membership survives while resolution and recent are removed',
    () async {
      final repo = _Repository();
      final library = StickerLibrary(repo);
      final state = StickerCollection(repo, library);
      addTearDown(state.dispose);
      await state.loadOfficial();
      state.used(official);
      expect(library.urlByName, contains('smile'));
      repo.officialItems = [];
      repo.members = [
        const StickerItemPayload(
          name: 'smile',
          url: '/smile.png',
          isEnabled: false,
        ),
      ];
      await state.loadOfficial(refresh: true);
      await state.loadMine();
      expect(state.mine.single.isEnabled, isFalse);
      expect(state.recent, isEmpty);
      expect(library.urlByName, isNot(contains('smile')));
    },
  );

  test(
    'official groups follow server pack order and keep unnamed keys',
    () async {
      final repository = _Repository()
        ..officialItems = [
          const StickerItemPayload(name: 'a', url: '/a.png', pack: 'official'),
          const StickerItemPayload(name: 'b', url: '/b.png', pack: 'memes'),
          const StickerItemPayload(name: 'c', url: '/c.png', pack: 'loose'),
          const StickerItemPayload(name: 'd', url: '/d.png', pack: 'memes'),
        ]
        ..packList = const [
          StickerOfficialPackPayload(key: 'memes', name: '程序员梗'),
          StickerOfficialPackPayload(key: 'empty', name: 'Nothing enabled'),
          StickerOfficialPackPayload(key: 'official', name: '默认'),
        ];
      final state = StickerCollection(repository, StickerLibrary(repository));
      addTearDown(state.dispose);
      await state.loadOfficial();
      await pumpEventQueue();

      expect(state.officialGroups.map((pack) => (pack.key, pack.name)), [
        ('memes', '程序员梗'),
        ('official', '默认'),
        ('loose', 'loose'),
      ]);
      expect(state.officialInPackOrder.map((item) => item.name), [
        'b',
        'd',
        'a',
        'c',
      ]);
    },
  );

  test(
    'official stickers load even when pack metadata is unavailable',
    () async {
      final repository = _Repository();
      final state = StickerCollection(repository, StickerLibrary(repository));
      addTearDown(state.dispose);
      await state.loadOfficial();
      await pumpEventQueue();
      expect(state.officialError, isNull);
      expect(state.official, [official]);
      expect(state.officialGroups.single.name, 'Faces');
    },
  );

  testWidgets('picker labels official pack chips with their names', (
    tester,
  ) async {
    final repository = _Repository()
      ..officialItems = [
        official,
        const StickerItemPayload(
          name: 'bug',
          url: '/bug.png',
          displayName: 'Bug',
          pack: 'memes',
        ),
      ]
      ..packList = const [
        StickerOfficialPackPayload(key: 'memes', name: 'Programmer memes'),
        StickerOfficialPackPayload(key: 'Faces', name: 'Default'),
      ];
    final state = StickerCollection(repository, StickerLibrary(repository));
    await state.loadOfficial();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [stickerCollectionProvider.overrideWith((_) => state)],
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: Scaffold(
            body: SizedBox(height: 360, child: StickerPicker(onInsert: (_) {})),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final chips = tester
        .widgetList<ChoiceChip>(find.byType(ChoiceChip))
        .map((chip) => (chip.label as Text).data)
        .toList();
    expect(chips.skip(1), ['Programmer memes', 'Default']);
    expect(find.text('memes'), findsNothing);

    await tester.tap(find.text('Default'));
    await tester.pumpAndSettle();
    expect(_pickerSticker('Smile'), findsOneWidget);
    expect(_pickerSticker('Bug'), findsNothing);
  });

  test('old servers default stickers to approved enabled official items', () {
    final item = StickerItemPayload.fromJson({
      'name': 'smile',
      'url': '/smile.png',
    });
    expect(item.isEnabled, isTrue);
    expect(item.isOfficial, isTrue);
    expect(item.reviewStatus, 'approved');
    expect(item.isAvailable, isTrue);
  });

  testWidgets('picker remains usable on narrow enlarged-text windows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _Repository();
    final state = StickerCollection(repository, StickerLibrary(repository));
    await state.loadOfficial();
    await state.loadMine();
    final inserted = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [stickerCollectionProvider.overrideWith((_) => state)],
        child: MaterialApp(
          theme: gfThemeData(Brightness.light),
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 500),
                textScaler: TextScaler.linear(2),
              ),
              child: SizedBox(
                height: 220,
                child: StickerPicker(onInsert: inserted.add),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      _pickerSticker('Smile'),
      80,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pump();
    await tester.tap(_pickerSticker('Smile').last);
    expect(inserted, [official.token]);
  });

  testWidgets('failed content resolution offers an explicit retry', (
    tester,
  ) async {
    final repository = _Repository()..resolveFailures = 1;
    final library = StickerLibrary(repository);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [stickerLibraryProvider.overrideWithValue(library)],
        child: MaterialApp(
          home: Scaffold(
            body: ResolvedStickerContent(
              content: personal.token,
              builder: (urls) => Text(urls[personal.name] ?? 'unresolved'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('unresolved'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Retry'));
    await tester.pumpAndSettle();
    expect(find.text('/private.png'), findsOneWidget);
  });

  testWidgets('mounted content follows resolved-library changes', (
    tester,
  ) async {
    final library = StickerLibrary(_Repository());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [stickerLibraryProvider.overrideWithValue(library)],
        child: MaterialApp(
          home: ResolvedStickerContent(
            content: personal.token,
            builder: (urls) => Text(urls[personal.name] ?? 'unresolved'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('/private.png'), findsOneWidget);
    library.remember([
      StickerItemPayload(
        name: personal.name,
        url: personal.url,
        isEnabled: false,
      ),
    ]);
    await tester.pump();
    expect(find.text('unresolved'), findsOneWidget);
  });
}
