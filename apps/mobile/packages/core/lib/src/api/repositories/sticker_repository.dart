import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../gen/sticker.dart';
import '../../markdown/sticker_token.dart';
import '../api_error.dart';
import '../gf_api_client.dart';

List<StickerItemPayload> _items(Object? json) => (json as List? ?? const [])
    .map(
      (e) => StickerItemPayload.fromJson(Map<String, dynamic>.from(e as Map)),
    )
    .toList(growable: false);

/// Official assets, stable content resolution, and the signed-in user's library.
class StickerRepository {
  StickerRepository(this._client);
  final GfApiClient _client;

  Future<List<StickerItemPayload>> list() =>
      _client.get('/api/forum/stickers', parser: _items);

  /// Official pack names and covers, in the order administrators chose.
  Future<List<StickerOfficialPackPayload>> officialPacks() => _client.get(
    '/api/forum/sticker-packs',
    parser: (json) => (json as List? ?? const [])
        .map(
          (e) => StickerOfficialPackPayload.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList(growable: false),
  );

  Future<List<StickerItemPayload>> resolve(List<String> names) => _client.post(
    '/api/forum/stickers/resolve',
    body: {'names': names},
    parser: _items,
  );

  Future<List<StickerItemPayload>> mine() =>
      _client.get('/api/forum/my-stickers', parser: _items);

  Future<StickerItemPayload> save({
    String? stickerName,
    String? fileName,
    String? displayName,
  }) => _client.post(
    '/api/forum/my-sticker-save',
    body: {
      'stickerName': ?stickerName,
      'fileName': ?fileName,
      'displayName': ?displayName,
    },
    parser: (json) =>
        StickerItemPayload.fromJson(Map<String, dynamic>.from(json as Map)),
  );

  Future<void> remove(String name) => _client.post(
    '/api/forum/my-sticker-delete',
    body: {'name': name},
    parser: (_) {},
  );

  Future<void> reorder(List<String> names) => _client.post(
    '/api/forum/my-stickers-order',
    body: {'names': names},
    parser: (_) {},
  );

  /// Published market packs (issue #1429); browsing needs no account.
  Future<StickerMarketPagePayload> market({
    String topic = '',
    int page = 1,
    int pageSize = 24,
  }) => _client.get(
    '/api/forum/sticker-market',
    queryParameters: {
      if (topic.isNotEmpty) 'topic': topic,
      'page': '$page',
      'pageSize': '$pageSize',
    },
    parser: (json) => StickerMarketPagePayload.fromJson(
      Map<String, dynamic>.from(json as Map),
    ),
  );

  Future<StickerMarketPackDetailPayload> marketPack(int id) => _client.get(
    '/api/forum/sticker-market/pack',
    queryParameters: {'id': '$id'},
    parser: (json) => StickerMarketPackDetailPayload.fromJson(
      Map<String, dynamic>.from(json as Map),
    ),
  );

  Future<List<StickerMarketPackPayload>> myPacks() => _client.get(
    '/api/forum/my-sticker-packs',
    parser: (json) => (json as List? ?? const [])
        .map(
          (e) => StickerMarketPackPayload.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList(growable: false),
  );

  Future<StickerMarketPackPayload> savePack(int packId) => _client.post(
    '/api/forum/my-sticker-pack-save',
    body: {'packId': packId},
    parser: (json) => StickerMarketPackPayload.fromJson(
      Map<String, dynamic>.from(json as Map),
    ),
  );

  Future<void> removePack(int packId) => _client.post(
    '/api/forum/my-sticker-pack-delete',
    body: {'packId': packId},
    parser: (_) {},
  );
}

/// Persisted snapshot of the official public sticker catalog for SWR cold start.
typedef StickerCatalogSnapshot = ({
  List<StickerItemPayload> items,
  DateTime savedAt,
});

/// Cache belongs to a site/session provider; content references outlive membership.
/// Official lists expire, failed loads remain retryable, and personal assets are
/// resolved by stable token rather than exposed in the public library.
class StickerLibrary extends ChangeNotifier {
  StickerLibrary(
    this._repository, {
    this.readCached,
    this.writeCached,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;
  final StickerRepository _repository;
  final Future<StickerCatalogSnapshot?> Function()? readCached;
  final Future<void> Function(List<StickerItemPayload> items, DateTime savedAt)?
  writeCached;
  final DateTime Function() _now;
  static const Duration _freshTtl = Duration(minutes: 5);
  static const Duration _maxDiskAge = Duration(hours: 24);
  List<StickerItemPayload>? _items;
  final Map<String, StickerItemPayload> _resolved = {};
  final Set<String> _queuedNames = {};
  Future<void>? _pendingResolution;
  Future<List<StickerItemPayload>>? _pending;
  DateTime? _loadedAt;
  Future<StickerCatalogSnapshot?>? _restoring;
  bool _cacheRestored = false;
  bool _disposed = false;
  bool get isLoaded => _items != null;

  /// Only the official catalog, independent of individually resolved tokens.
  List<StickerItemPayload>? get officialCatalog => _items;
  List<StickerItemPayload> get items => List.unmodifiable(_resolved.values);

  Future<List<StickerItemPayload>> load({bool refresh = false}) async {
    if (_disposed) return const [];
    if (!refresh &&
        _items != null &&
        _loadedAt != null &&
        _now().difference(_loadedAt!) < _freshTtl) {
      return _items!;
    }
    if (!refresh && !_cacheRestored && _items == null && readCached != null) {
      try {
        final snapshot = await (_restoring ??= readCached!());
        _cacheRestored = true;
        if (!_disposed &&
            snapshot != null &&
            !_now().isBefore(snapshot.savedAt) &&
            _now().difference(snapshot.savedAt) <= _maxDiskAge &&
            _items == null) {
          _items = List.unmodifiable(snapshot.items);
          _loadedAt = snapshot.savedAt;
          remember(_items!);
          if (_now().difference(snapshot.savedAt) >= _freshTtl) {
            // Serve cached catalog immediately, then revalidate in background.
            unawaited(
              (_pending ??= _loadAndCache()).catchError(
                (Object _) => _items ?? const <StickerItemPayload>[],
              ),
            );
          }
          return _items!;
        }
      } catch (_) {
        // Optional disk SWR cache; fall through to network fetch.
      } finally {
        _restoring = null;
        _cacheRestored = true;
      }
      if (!refresh && _items != null) return _items!;
    }
    if (_disposed) return const [];
    return _pending ??= _loadAndCache();
  }

  Future<List<StickerItemPayload>> _loadAndCache() async {
    try {
      final items = await _repository.list();
      if (_disposed) return const [];
      final currentNames = items
          .where((item) => item.isAvailable)
          .map((item) => item.name)
          .toSet();
      for (final old in _items ?? <StickerItemPayload>[]) {
        if (!currentNames.contains(old.name)) _resolved.remove(old.name);
      }
      final savedAt = _now();
      _items = List.unmodifiable(items);
      _loadedAt = savedAt;
      remember(items);
      if (writeCached != null) {
        unawaited(writeCached!(items, savedAt).catchError((Object _) {}));
      }
      return items;
    } finally {
      _pending = null;
    }
  }

  void remember(Iterable<StickerItemPayload> items) {
    if (_disposed) return;
    for (final item in items) {
      if (!item.isAvailable) {
        _resolved.remove(item.name);
        continue;
      }
      if (item.name.isNotEmpty && item.url.isNotEmpty) {
        _resolved[item.name] = item;
      }
    }
    notifyListeners();
  }

  Future<void> resolveContent(String content) async {
    if (_disposed) return;
    final names =
        stickerTokenPattern
            .allMatches(content)
            .map((m) => m.group(1)!)
            .toSet()
            .toList()
          ..sort();
    if (names.isEmpty) return;
    await load();
    if (_disposed) return;
    final missing = names
        .where((name) => !_resolved.containsKey(name))
        .toList();
    if (missing.isEmpty) return;
    _queuedNames.addAll(missing);
    // Visible chat bubbles resolve together, rather than one HTTP request per
    // message consuming the site's rate limit. New arrivals join the same flush.
    await (_pendingResolution ??= Future<void>.microtask(_flushResolutions));
  }

  Future<void> _flushResolutions() async {
    try {
      while (!_disposed && _queuedNames.isNotEmpty) {
        final names =
            _queuedNames.where((name) => !_resolved.containsKey(name)).toList()
              ..sort();
        _queuedNames.clear();
        await _resolve(names);
      }
    } finally {
      // Every waiter receives the error; a user retry starts a fresh batch.
      _queuedNames.clear();
      _pendingResolution = null;
    }
  }

  Future<void> _resolve(List<String> names) async {
    try {
      // Bound reads for long threads to the server's resolver batch size.
      for (var i = 0; i < names.length; i += 100) {
        if (_disposed) return;
        remember(
          await _repository.resolve(
            names.sublist(i, (i + 100).clamp(0, names.length)),
          ),
        );
      }
    } on ApiException catch (error) {
      // Older servers still render official tokens. Personal-library UI reports
      // unsupported endpoints explicitly rather than fabricating empty success.
      if (error.statusCode != 404 && error.statusCode != 405) rethrow;
    }
  }

  Map<String, String> get urlByName => {
    for (final item in _resolved.values) item.name: item.url,
  };

  @override
  void dispose() {
    _disposed = true;
    _queuedNames.clear();
    _resolved.clear();
    _items = null;
    super.dispose();
  }
}
