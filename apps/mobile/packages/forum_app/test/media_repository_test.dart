import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forum_app/src/storage/media_repository.dart';

import 'temp_directory_helpers.dart';

class _Http implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  Future<ResponseBody> Function(RequestOptions)? handle;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    requests.add(options);
    return handle?.call(options) ?? response();
  }

  @override
  void close({bool force = false}) {}
}

class _CountingDirectory implements Directory {
  _CountingDirectory(this.directory);
  final Directory directory;
  int listings = 0;
  @override
  String get path => directory.path;
  @override
  Future<Directory> create({bool recursive = false}) =>
      directory.create(recursive: recursive);
  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) {
    listings++;
    return directory.list(recursive: recursive, followLinks: followLinks);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// A cache cleaner may remove a temporary file after Directory.list saw it.
class _VanishingDirectory extends _CountingDirectory {
  _VanishingDirectory(super.directory);

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) async* {
    yield File('$path/interrupted.tmp');
    yield* super.list(recursive: recursive, followLinks: followLinks);
  }
}

class _LegacyDirectory extends _CountingDirectory {
  _LegacyDirectory(super.directory);
  bool denied = false;
  bool vanish = false;

  @override
  Future<bool> exists() => directory.exists();

  @override
  Future<Directory> delete({bool recursive = false}) async {
    if (denied) throw PathAccessException(path, const OSError('denied', 5));
    await directory.delete(recursive: recursive);
    if (vanish) throw PathNotFoundException(path, const OSError('gone', 2));
    return directory;
  }
}

class _InterruptedSweep extends _CountingDirectory {
  _InterruptedSweep(super.directory);
  bool interrupted = false;

  @override
  Stream<FileSystemEntity> list({
    bool recursive = false,
    bool followLinks = true,
  }) {
    if (interrupted) {
      interrupted = false;
      throw FileSystemException('interrupted', path);
    }
    return super.list(recursive: recursive, followLinks: followLinks);
  }
}

ResponseBody response({
  String cache = 'public, max-age=60',
  List<int> bytes = const [1, 2, 3],
  int status = 200,
  Map<String, List<String>> extra = const {},
}) => ResponseBody.fromBytes(
  bytes,
  status,
  headers: {
    'content-type': ['image/gif'],
    'cache-control': [cache],
    ...extra,
  },
);
const _origin = 'https://example.test';
const _url = '$_origin/image.gif';
void main() {
  late Directory dir;
  late _Http http;
  late Dio dio;
  late DateTime now;
  late MediaRepository cache;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('yourtj-media-test-');
    http = _Http();
    dio = Dio()..httpClientAdapter = http;
    now = DateTime.utc(2026, 9, 29);
    cache = MediaRepository(
      directory: () async => dir,
      dio: dio,
      now: () => now,
    );
  });
  tearDown(() async {
    cache.dispose();
    await deleteTempDirectory(dir);
  });
  Future<Uint8List> load({String url = _url, String scope = 'site:42:zh'}) =>
      cache.load(url, scopeKey: scope, apiOrigin: _origin);
  group('public post images (#1709)', () {
    const post = '$_origin/file/img/2026/11/25/post.gif';
    const etag = '"f-17-3-42"';

    test(
      'a vanished temporary file cannot prevent a public cache hit',
      () async {
        cache.dispose();
        cache = MediaRepository(
          directory: () async => _VanishingDirectory(dir),
          dio: dio,
          now: () => now,
        );
        await load(url: post);
        expect(await cache.usageBytes(), greaterThan(0));
        expect(await load(url: post), [1, 2, 3]);
        expect(http.requests, hasLength(1));
        await cache.clear();
        expect(await cache.readCachedBytes(post, apiOrigin: _origin), isNull);
      },
    );

    Object? identity() =>
        cache.decodedIdentity(post, scopeKey: 'site:42:zh', apiOrigin: _origin);

    test(
      'a failed legacy cleanup is retried on open and missing files are harmless',
      () async {
        final legacy = _LegacyDirectory(Directory('${dir.path}/legacy'));
        await legacy.create();
        cache.dispose();
        cache = MediaRepository(
          directory: () async => Directory('${dir.path}/managed'),
          legacyDirectory: () async => legacy,
          dio: dio,
        );
        legacy.denied = true;
        await expectLater(load(), throwsA(isA<PathAccessException>()));
        expect(http.requests, isEmpty);
        legacy.denied = false;
        await load();
        expect(await legacy.exists(), isFalse);
        await legacy.create();
        legacy.vanish = true;
        await cache.clear();
        expect(await legacy.exists(), isFalse);
        expect(cache.isSuspended, isFalse);
      },
    );

    test(
      'legacy deletion retries Windows sharing conflicts during open and clear',
      () async {
        final legacy = Directory('${dir.path}/legacy');
        await legacy.create();
        final file = File('${legacy.path}/old-image');
        await file.writeAsBytes([1, 2, 3]);
        cache.dispose();
        cache = MediaRepository(
          directory: () async => Directory('${dir.path}/managed'),
          legacyDirectory: () async => legacy,
          dio: dio,
        );
        final blocked = await file.open();
        try {
          await expectLater(
            load(),
            throwsA(
              isA<FileSystemException>().having(
                (error) => error.osError?.errorCode,
                'sharing violation',
                32,
              ),
            ),
          );
          expect(http.requests, isEmpty);
        } finally {
          await blocked.close();
        }
        await load();
        expect(await legacy.exists(), isFalse);
        await legacy.create();
        await file.writeAsBytes([4]);
        final transient = await file.open();
        final released = Future<void>.delayed(
          const Duration(milliseconds: 350),
          transient.close,
        );
        try {
          await cache.clear();
        } finally {
          await released;
        }
        expect(await legacy.exists(), isFalse);
        expect(await cache.usageBytes(), 0);
      },
      skip: !Platform.isWindows,
    );

    test(
      'a failed sweep can recover on the next request within the same hour',
      () async {
        final managed = _InterruptedSweep(dir);
        cache.dispose();
        cache = MediaRepository(
          directory: () async => managed,
          dio: dio,
          now: () => now,
        );
        await load();
        final orphan = await File(
          '${dir.path}/interrupted.tmp',
        ).writeAsString('abc');
        now = now.add(const Duration(hours: 2));
        managed.interrupted = true;
        await expectLater(load(), throwsA(isA<FileSystemException>()));
        expect(await orphan.exists(), isTrue);
        await load();
        expect(await orphan.exists(), isFalse);
      },
    );

    test(
      'small entries still respect the LRU count when below the byte budget',
      () async {
        String key(int id) => id.toRadixString(16).padLeft(64, '0');
        final entries = <String, Map<String, dynamic>>{};
        for (var id = 0; id < 5001; id++) {
          entries[key(id)] = {
            'bytes': 1,
            'accessed': now.millisecondsSinceEpoch - 5001 + id,
            'freshUntil': now.millisecondsSinceEpoch + 60000,
            'cacheControl': 'public, max-age=60',
          };
          File('${dir.path}/${key(id)}').writeAsBytesSync([1]);
        }
        final index = File('${dir.path}/index.json');
        await index.writeAsString(
          jsonEncode({'version': 1, 'entries': entries}),
        );
        Future<Map<String, dynamic>> retained() async =>
            (jsonDecode(await index.readAsString())
                    as Map<String, dynamic>)['entries']
                as Map<String, dynamic>;
        await cache.usageBytes();
        expect(await retained(), hasLength(5000));
        expect(await File('${dir.path}/${key(0)}').exists(), isFalse);
        await load(url: post);
        final current = await retained();
        expect(current, hasLength(5000));
        expect(current.containsKey(key(1)), isFalse);
        expect(current.containsKey(key(2)), isTrue);
        expect(identity(), isNotNull);
      },
    );

    test(
      'survives restart, revalidates anonymously and forgets a withdrawn post',
      () async {
        http.handle = (_) async => response(
          cache: 'public, max-age=300',
          extra: {
            'age': ['290'],
            'etag': [etag],
            'vary': ['Accept-Encoding'],
          },
        );
        expect(await load(url: post), [1, 2, 3]);
        cache.dispose();
        cache = MediaRepository(
          directory: () async => dir,
          dio: dio,
          now: () => now,
        );
        now = now.add(const Duration(seconds: 9));
        expect(await load(url: post, scope: 'site:guest:zh'), [1, 2, 3]);
        expect(http.requests, hasLength(1));
        expect(identity(), isNotNull);

        now = now.add(const Duration(seconds: 1));
        expect(identity(), isNull);
        expect(await cache.readCachedBytes(post, apiOrigin: _origin), isNull);
        http.handle = (_) async => response(
          status: 304,
          cache: 'public, max-age=4',
          bytes: [],
          extra: {
            'etag': [etag],
          },
        );
        expect(await load(url: post), [1, 2, 3]);
        expect(http.requests.last.headers['If-None-Match'], etag);
        now = now.add(const Duration(seconds: 3));
        expect(await load(url: post), [1, 2, 3]);
        expect(http.requests, hasLength(2));
        now = now.add(const Duration(seconds: 1));
        http.handle = (_) async =>
            response(status: 404, cache: 'private, no-store');
        await expectLater(load(url: post), throwsStateError);
        expect(http.requests.last.headers['If-None-Match'], etag);
        expect(http.requests, hasLength(3));
        for (final request in http.requests) {
          expect(request.headers, isNot(contains('Authorization')));
        }
        expect(identity(), isNull);
        expect(await cache.usageBytes(), 0);
        await expectLater(load(url: post), throwsStateError);
        expect(http.requests.last.headers, isNot(contains('If-None-Match')));
      },
    );

    test(
      'a slow download does not reset the remaining decoded memory lifetime',
      () async {
        cache.dispose();
        var sentHeaders = false;
        final receivedHeaders = Completer<void>();
        cache = MediaRepository(
          directory: () async => dir,
          dio: dio,
          now: () {
            if (sentHeaders && !receivedHeaders.isCompleted) {
              receivedHeaders.complete();
            }
            return now;
          },
          budgetBytes: 1,
        );
        Stream<Uint8List> body() async* {
          // Dio may start listening to the stream before returning its headers.
          await receivedHeaders.future;
          now = now.add(const Duration(seconds: 4));
          yield Uint8List.fromList([1, 2, 3]);
        }

        http.handle = (_) async {
          sentHeaders = true;
          return ResponseBody(
            body(),
            200,
            headers: {
              'content-type': ['image/gif'],
              'cache-control': ['public, max-age=300'],
              'age': ['295'],
            },
          );
        };
        await load(url: post);
        expect(await cache.usageBytes(), 0);
        expect(identity(), isNotNull);
        now = now.add(const Duration(seconds: 1));
        expect(identity(), isNull);
      },
    );

    test(
      'an external response without max-age keeps a bounded decoded window',
      () async {
        const external = 'https://cdn.example.test/photo.gif';
        Object? externalIdentity() => cache.decodedIdentity(
          external,
          scopeKey: 'site:42:zh',
          apiOrigin: _origin,
        );
        http.handle = (_) async => response(
          cache: '',
          extra: {
            'age': ['120'],
          },
        );
        expect(await load(url: external), [1, 2, 3]);
        expect(await cache.usageBytes(), 0);
        expect(externalIdentity(), isNotNull);
        now = now.add(const Duration(minutes: 2));
        expect(externalIdentity(), isNotNull);
        now = now.add(const Duration(minutes: 1));
        expect(externalIdentity(), isNull);

        http.handle = (_) async => response(
          cache: 'public',
          extra: {
            'age': ['600'],
          },
        );
        expect(await load(url: external), [1, 2, 3]);
        expect(externalIdentity(), isNull);
        expect(await cache.usageBytes(), 0);

        // A stale Date header without Age uses the same five-minute heuristic.
        http.handle = (_) async => response(
          cache: '',
          extra: {
            'date': [
              HttpDate.format(now.subtract(const Duration(seconds: 400))),
            ],
          },
        );
        expect(await load(url: external), [1, 2, 3]);
        expect(externalIdentity(), isNull);

        // A negative Age falls back to the full five-minute window.
        http.handle = (_) async => response(
          cache: '',
          extra: {
            'age': ['-50'],
          },
        );
        expect(await load(url: external), [1, 2, 3]);
        expect(externalIdentity(), isNotNull);
        now = now.add(const Duration(minutes: 5));
        expect(externalIdentity(), isNull);
      },
    );

    test(
      'a disk read crossing the deadline cannot return fresh bytes',
      () async {
        cache.dispose();
        var expireDuringRead = false;
        cache = MediaRepository(
          directory: () async => dir,
          dio: dio,
          now: () {
            if (expireDuringRead) {
              expireDuringRead = false;
              scheduleMicrotask(
                () => now = now.add(const Duration(minutes: 1)),
              );
            }
            return now;
          },
        );
        await load(url: post);
        expireDuringRead = true;
        expect(await cache.readCachedBytes(post, apiOrigin: _origin), isNull);
      },
    );
  });

  group('pending upload previews (issue #975)', () {
    const upload = '$_origin/file/img/2026/10/02/pending.png';
    var tokenReads = 0;
    Future<String?> readToken() async {
      tokenReads++;
      return 'session-token';
    }

    setUp(() => tokenReads = 0);
    Future<Uint8List> loadWithSession(
      String url, {
      String scope = 'site:42:zh',
    }) => cache.load(
      url,
      scopeKey: scope,
      apiOrigin: _origin,
      readAccessToken: readToken,
    );

    test('a site upload that 404s anonymously retries once with the session '
        'and is never stored', () async {
      http.handle = (request) async =>
          request.headers['Authorization'] == 'Bearer session-token'
          ? response(cache: 'private, no-store', bytes: [7, 7])
          : response(status: 404);
      expect(await loadWithSession(upload), [7, 7]);
      expect(http.requests.map((r) => r.headers['Authorization']), [
        null,
        'Bearer session-token',
      ]);
      expect(await cache.usageBytes(), 0);
    });

    test('even a public answer to the session request is not stored', () async {
      http.handle = (request) async =>
          request.headers.containsKey('Authorization')
          ? response()
          : response(status: 404);
      await loadWithSession(upload);
      expect(await cache.usageBytes(), 0);
    });

    test('public images, other hosts, redirects and unresolved scopes never '
        'carry the session', () async {
      http.handle = (_) async => response();
      await loadWithSession(upload);
      http.handle = (_) async => response(status: 404);
      await expectLater(
        loadWithSession('https://cdn.example.test/file/img/x.png'),
        throwsA(anything),
      );
      await expectLater(
        loadWithSession('$_origin/image.gif'),
        throwsA(anything),
      );
      await expectLater(
        loadWithSession(
          '$_origin/file/img/2026/10/02/pending-unresolved.png',
          scope: 'pending:0',
        ),
        throwsA(anything),
      );
      http.handle = (request) async => request.uri.toString() == '$upload?r=1'
          ? response(
              status: 302,
              extra: {
                'location': [upload],
              },
            )
          : response(status: 404);
      await expectLater(loadWithSession('$upload?r=1'), throwsA(anything));
      expect(tokenReads, 0);
      expect(
        http.requests.every((r) => !r.headers.containsKey('Authorization')),
        isTrue,
      );
    });

    test('a scope change while reading the token drops the request', () async {
      http.handle = (_) async => response(status: 404);
      final pending = cache.load(
        upload,
        scopeKey: 'site:42:zh',
        apiOrigin: _origin,
        readAccessToken: () async {
          cache.invalidate();
          return 'session-token';
        },
      );
      await expectLater(pending, throwsStateError);
      expect(http.requests, hasLength(1));
    });
  });

  test(
    'chat origin policy rejects tracking redirects before requesting them',
    () async {
      http.handle = (_) async => response(
        status: 302,
        extra: {
          'location': ['https://tracker.example/pixel.gif'],
        },
      );
      await expectLater(
        cache.load(
          _url,
          scopeKey: 'site:42:zh',
          apiOrigin: _origin,
          allowedOrigins: {_origin},
        ),
        throwsFormatException,
      );
      expect(http.requests.map((r) => r.uri.toString()), [_url]);
    },
  );

  test('a broader media policy cannot prime a restricted request', () async {
    const cdn = 'https://cdn.example.test';
    http.handle = (request) async => request.uri.toString() == _url
        ? response(
            status: 302,
            extra: {
              'location': ['$cdn/image.gif'],
            },
          )
        : response();
    await load();
    await expectLater(
      cache.load(
        _url,
        scopeKey: 'site:42:zh',
        apiOrigin: _origin,
        allowedOrigins: {_origin},
      ),
      throwsFormatException,
    );
    expect(http.requests.map((r) => r.uri.origin), [_origin, cdn, _origin]);
  });

  test('chat origin policy permits explicitly trusted CDN redirects', () async {
    const cdn = 'https://cdn.example.test';
    http.handle = (request) async => request.uri.toString() == _url
        ? response(
            status: 302,
            extra: {
              'location': ['$cdn/image.gif'],
            },
          )
        : response();
    expect(
      await cache.load(
        _url,
        scopeKey: 'site:42:zh',
        apiOrigin: _origin,
        allowedOrigins: {_origin, cdn},
      ),
      [1, 2, 3],
    );
    expect(http.requests.map((r) => r.uri.toString()), [
      _url,
      '$cdn/image.gif',
    ]);
  });
  test(
    'public fresh image survives repository restart and is shared across accounts/languages per origin',
    () async {
      expect(await load(), [1, 2, 3]);
      expect(await load(), [1, 2, 3]);
      expect(http.requests.length, 1);
      cache.dispose();
      cache = MediaRepository(
        directory: () async => dir,
        dio: dio,
        now: () => now,
      );
      expect(await load(), [1, 2, 3]);
      expect(http.requests.length, 1);
      // Same origin, different account/language reuses public bytes without refetching.
      await load(scope: 'site:99:zh');
      await load(scope: 'site:42:de');
      expect(http.requests.length, 1);
      // Different API origin partitions its own cache entry.
      await cache.load(
        _url,
        scopeKey: 'other:42:zh',
        apiOrigin: 'https://other.test',
      );
      expect(http.requests.length, 2);
    },
  );
  for (final policy in [
    'private, max-age=60',
    'no-store',
    'public, no-cache',
    'public, max-age=0',
    'max-age=60',
    'public',
    '',
    'public, max-age=60, must-revalidate',
  ]) {
    test('HTTP policy $policy is respected', () async {
      http.handle = (_) async => response(cache: policy);
      await load();
      if (policy.endsWith('must-revalidate')) {
        now = now.add(const Duration(minutes: 2));
        http.handle = (_) async => throw StateError('offline');
        await expectLater(load(), throwsA(isA<DioException>()));
      } else {
        expect(await cache.usageBytes(), 0);
        expect(
          cache.decodedIdentity(
            _url,
            scopeKey: 'site:42:zh',
            apiOrigin: _origin,
          ),
          isNull,
        );
        await load();
        expect(http.requests.length, 2);
      }
    });
  }
  test(
    'signed URLs, userinfo and cookies are never persisted while external HTTPS images are bounded',
    () async {
      for (final url in [
        '$_url?signature=secret',
        '$_url?X-Amz-Signature=abc123',
        'https://user:secret@example.test/image.gif',
      ]) {
        await load(url: url);
        expect(await cache.usageBytes(), 0);
      }
      http.handle = (_) async => response(
        extra: {
          'set-cookie': ['s=private'],
        },
      );
      await load();
      expect(await cache.usageBytes(), 0);

      // External HTTPS images with bare max-age persist up to maxExternalPersistBytes.
      http.handle = (_) async => response(cache: 'max-age=3600');
      await load(url: 'https://cdn.example.test/image.gif');
      expect(await cache.usageBytes(), greaterThan(0));
      final beforeHit = http.requests.length;
      await load(url: 'https://cdn.example.test/image.gif');
      expect(http.requests.length, beforeHit);

      // Oversized external images remain memory-only and do not persist to disk.
      await cache.clear();
      cache.dispose();
      cache = MediaRepository(
        directory: () async => dir,
        dio: dio,
        now: () => now,
        maxExternalPersistBytes: 2,
      );
      http.handle = (_) async =>
          response(cache: 'max-age=3600', bytes: [1, 2, 3]);
      await load(url: 'https://cdn.example.test/large.gif');
      expect(await cache.usageBytes(), 0);
      expect(
        cache.decodedIdentity(
          'https://cdn.example.test/large.gif',
          scopeKey: 'site:42:zh',
          apiOrigin: _origin,
        ),
        isNotNull,
      );
    },
  );
  test(
    'Vary: Accept-Encoding is allowed while unsafe Vary headers prevent persistence',
    () async {
      http.handle = (_) async => response(
        extra: {
          'vary': ['Accept-Encoding'],
        },
      );
      await load();
      expect(await cache.usageBytes(), greaterThan(0));
      expect(
        cache.decodedIdentity(_url, scopeKey: 'site:42:zh', apiOrigin: _origin),
        isNotNull,
      );

      for (final vary in ['Accept-Encoding, Cookie', 'Origin']) {
        await cache.clear();
        http.handle = (_) async => response(
          extra: {
            'vary': [vary],
          },
        );
        await load();
        expect(await cache.usageBytes(), 0);
        expect(
          cache.decodedIdentity(
            _url,
            scopeKey: 'site:42:zh',
            apiOrigin: _origin,
          ),
          isNull,
        );
      }
    },
  );
  test(
    'no-cache with Last-Modified or ETag persists for 304 revalidation (e.g. Wiki assets)',
    () async {
      const lm = 'Wed, 21 Oct 2026 07:28:00 GMT';
      http.handle = (_) async => response(
        cache: 'no-cache',
        extra: {
          'last-modified': [lm],
        },
      );
      expect(await load(), [1, 2, 3]);
      expect(await cache.usageBytes(), greaterThan(0));
      expect(
        cache.decodedIdentity(_url, scopeKey: 'scope', apiOrigin: _origin),
        isNull,
      );
      http.handle = (_) async =>
          response(status: 304, bytes: [], cache: 'no-cache');
      expect(await load(), [1, 2, 3]);
      expect(http.requests.last.headers['If-Modified-Since'], lm);
    },
  );
  test(
    'readCachedBytes returns fresh disk bytes without network and disk hits defer index rewrites',
    () async {
      await load();
      final indexFile = File('${dir.path}/index.json');
      final initialMod = await indexFile.lastModified();
      now = now.add(const Duration(seconds: 2));
      expect(await load(), [1, 2, 3]);
      expect(await indexFile.lastModified(), initialMod);
      expect(await cache.readCachedBytes(_url, apiOrigin: _origin), [1, 2, 3]);
      expect(http.requests.length, 1);
      now = now.add(const Duration(minutes: 2));
      expect(await cache.readCachedBytes(_url, apiOrigin: _origin), isNull);
    },
  );
  test('a response that cannot be stored does not rewrite the index', () async {
    await load();
    final indexFile = File('${dir.path}/index.json');
    final index =
        jsonDecode(await indexFile.readAsString()) as Map<String, dynamic>;
    // Only an index rewrite drops this marker: the repository holds entries
    // in memory after opening, so a rewrite replaces the file with that map.
    (index['entries'] as Map<String, dynamic>)['canary'] = <String, dynamic>{
      'bytes': 1,
      'accessed': 0,
      'freshUntil': 0,
      'cacheControl': '',
    };
    await indexFile.writeAsString(jsonEncode(index));

    http.handle = (_) async => response();
    await load(url: '$_url?signature=secret');

    final after =
        jsonDecode(await indexFile.readAsString()) as Map<String, dynamic>;
    expect(
      (after['entries'] as Map<String, dynamic>).containsKey('canary'),
      isTrue,
    );
  });
  test(
    'expired public image revalidates with ETag and a 304 reuses bytes',
    () async {
      http.handle = (_) async => response(
        extra: {
          'etag': ['"v1"'],
        },
      );
      await load();
      now = now.add(const Duration(minutes: 2));
      http.handle = (_) async => response(status: 304, bytes: []);
      expect(await load(), [1, 2, 3]);
      expect(http.requests.last.headers['If-None-Match'], '"v1"');
    },
  );
  test('a 304 refresh does not rewrite cached image bytes', () async {
    http.handle = (_) async => response(
      extra: {
        'etag': ['"v1"'],
      },
    );
    await load();
    final index =
        jsonDecode(await File('${dir.path}/index.json').readAsString())
            as Map<String, dynamic>;
    final key = (index['entries'] as Map<String, dynamic>).keys.single;
    final imageFile = File('${dir.path}/$key');
    final pinned = DateTime.utc(2020);
    await imageFile.setLastModified(pinned);

    now = now.add(const Duration(minutes: 2));
    http.handle = (_) async => response(
      status: 304,
      bytes: [],
      extra: {
        'etag': ['"v1"'],
      },
    );
    expect(await load(), [1, 2, 3]);
    expect((await imageFile.lastModified()).isAtSameMomentAs(pinned), isTrue);
  });
  test('a late 304 cannot recreate an evicted cache entry', () async {
    http.handle = (_) async => response(
      extra: {
        'etag': ['"v1"'],
      },
    );
    await load();
    now = now.add(const Duration(minutes: 2));
    final pending = Completer<ResponseBody>();
    final sent = Completer<void>();
    http.handle = (_) {
      sent.complete();
      return pending.future;
    };
    final reading = load();
    await sent.future;
    await cache.discard(
      _url,
      scopeKey: 'site:42:zh',
      apiOrigin: _origin,
      generation: cache.generation,
    );
    pending.complete(response(status: 304, bytes: []));
    await reading;
    expect(await cache.readCachedBytes(_url, apiOrigin: _origin), isNull);
    expect(
      cache.decodedIdentity(_url, scopeKey: 'site:42:zh', apiOrigin: _origin),
      isNull,
    );
    expect(await cache.usageBytes(), 0);
  });

  test(
    'a redirect to the API origin still requires an explicit public lifetime',
    () async {
      const url = 'https://cdn.example.test/redirect.gif';
      http.handle = (request) async => request.uri.toString() == url
          ? response(
              status: 302,
              extra: {
                'location': [_url],
              },
            )
          : response(cache: 'max-age=60');
      await load(url: url);
      expect(http.requests, hasLength(2));
      expect(await cache.usageBytes(), 0);
      expect(
        cache.decodedIdentity(url, scopeKey: 'site:42:zh', apiOrigin: _origin),
        isNull,
      );
    },
  );

  test('clear fences a delayed response and never refills disk', () async {
    final pending = Completer<ResponseBody>();
    http.handle = (_) => pending.future;
    final read = load();
    final expectation = expectLater(read, throwsA(anything));
    while (http.requests.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    await cache.clear();
    pending.complete(response());
    await expectation;
    expect(await cache.usageBytes(), 0);
  });
  test('global budget evicts older entries and idle files expire', () async {
    cache.dispose();
    cache = MediaRepository(
      directory: () => Future.value(dir),
      dio: dio,
      now: () => now,
      budgetBytes: 6000,
    );
    http.handle = (_) async => response(bytes: List.filled(3000, 1));
    await load(url: '$_origin/one.gif');
    now = now.add(const Duration(seconds: 1));
    await load(url: '$_origin/two.gif');
    expect(await cache.usageBytes(), lessThanOrEqualTo(6000));
    await load(url: '$_origin/one.gif');
    expect(http.requests.length, 3);
    now = now.add(const Duration(days: 15));
    expect(await cache.usageBytes(), 0);
  });
  test(
    'large eviction scans the directory a bounded number of times',
    () async {
      String key(int id) => id.toRadixString(16).padLeft(64, '0');
      final entries = <String, Map<String, dynamic>>{};
      for (var id = 0; id < 128; id++) {
        entries[key(id)] = {
          'bytes': 32,
          'accessed': now.millisecondsSinceEpoch + id,
          'freshUntil': now
              .add(const Duration(hours: 1))
              .millisecondsSinceEpoch,
          'cacheControl': 'public, max-age=3600',
          'etag': '"表情-$id"',
        };
        await File('${dir.path}/${key(id)}').writeAsBytes(List.filled(32, id));
      }
      // Missing/mis-sized entries and interrupted writes must not skew either
      // physical accounting or the retained LRU suffix.
      entries[key(128)] = {...entries[key(0)]!, 'bytes': 4096};
      await File('${dir.path}/${key(128)}').writeAsBytes([1]);
      entries[key(129)] = {...entries[key(0)]!};
      await File(
        '${dir.path}/interrupted.tmp',
      ).writeAsBytes(List.filled(4096, 0));
      await File(
        '${dir.path}/index.json',
      ).writeAsString(jsonEncode({'version': 1, 'entries': entries}));
      final directory = _CountingDirectory(dir);
      cache.dispose();
      const budget = 18000;
      cache = MediaRepository(
        directory: () async => directory,
        dio: dio,
        now: () => now,
        budgetBytes: budget,
      );
      final usage = await cache.usageBytes();
      final files = await dir.list().cast<File>().toList();
      var actual = 0;
      for (final file in files) {
        actual += await file.length();
      }
      final retained =
          (jsonDecode(await File('${dir.path}/index.json').readAsString())
                  as Map)['entries']
              as Map;
      expect(usage, actual);
      expect(usage, lessThanOrEqualTo(budget * .8));
      expect(usage, greaterThan(budget * .8 - 500));
      expect(retained.length, inExclusiveRange(0, 128));
      expect(retained.keys, [
        for (var id = 128 - retained.length; id < 128; id++) key(id),
      ]);
      expect(await File('${dir.path}/${key(128)}').exists(), isFalse);
      expect(await File('${dir.path}/interrupted.tmp').exists(), isFalse);
      expect(directory.listings, lessThanOrEqualTo(8));
    },
  );
  test('eviction uses actual file sizes between sweeps', () async {
    cache.dispose();
    cache = MediaRepository(
      directory: () async => dir,
      dio: dio,
      now: () => now,
      budgetBytes: 4000,
    );
    http.handle = (_) async => response(bytes: List.filled(500, 1));
    await load(url: '$_origin/first');
    now = now.add(const Duration(seconds: 1));
    await load(url: '$_origin/second');
    final index =
        (jsonDecode(await File('${dir.path}/index.json').readAsString())
                as Map)['entries']
            as Map;
    final older = File('${dir.path}/${index.keys.first}');
    final newer = File('${dir.path}/${index.keys.last}');
    // An external file change must not make incremental accounting subtract
    // stale index metadata and unnecessarily evict the newer valid image.
    await older.writeAsBytes(List.filled(2500, 1));
    final temporary = File('${dir.path}/interrupted.tmp');
    await temporary.writeAsBytes(List.filled(600, 0));
    now = now.add(const Duration(seconds: 1));
    await load(url: '$_origin/third');
    expect(await older.exists(), isFalse);
    expect(await newer.exists(), isTrue);
    expect(await temporary.exists(), isTrue);
    var actual = 0;
    await for (final file in dir.list().cast<File>()) {
      actual += await file.length();
    }
    expect(actual, lessThanOrEqualTo(4000));
    expect(await cache.usageBytes(), actual - 600);
    expect(await temporary.exists(), isFalse);
  });
  test('oversized downloads fail without persistence', () async {
    cache.dispose();
    cache = MediaRepository(
      directory: () => Future.value(dir),
      dio: dio,
      maxDownloadBytes: 2,
    );
    await expectLater(load(), throwsA(anything));
    expect(await cache.usageBytes(), 0);
  });
  test(
    'concurrent readers coalesce and respect maxConcurrentDownloads',
    () async {
      final responses = <Completer<ResponseBody>>[];
      http.handle = (_) {
        final pending = Completer<ResponseBody>();
        responses.add(pending);
        return pending.future;
      };
      final reads = [
        load(),
        load(),
        load(url: '$_origin/2'),
        load(url: '$_origin/3'),
        load(url: '$_origin/4'),
        load(url: '$_origin/5'),
        load(url: '$_origin/6'),
        load(url: '$_origin/7'),
      ];
      while (responses.length < 6) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(http.requests.length, 6);
      responses[0].complete(response());
      while (responses.length < 7) {
        await Future<void>.delayed(Duration.zero);
      }
      for (final pending in responses.skip(1)) {
        pending.complete(response());
      }
      await Future.wait(reads);
      expect(http.requests.length, 7);
    },
  );
  test(
    'pending scope caches public images and ordinary query values stay distinct on disk',
    () async {
      await load(scope: 'pending:42');
      expect(await cache.usageBytes(), greaterThan(0));
      await load(url: '$_url?size=100');
      await load(url: '$_url?size=200');
      await load(url: '$_url?size=100');
      expect(http.requests.map((r) => r.uri.query), [
        '',
        'size=100',
        'size=200',
      ]);
      expect(await cache.usageBytes(), greaterThan(0));
    },
  );
  test(
    'redirect origin and every hop HTTP policy can forbid storage',
    () async {
      for (final location in [
        'https://cdn.example.test/image.gif',
        '$_origin/target',
      ]) {
        http.handle = (request) async => request.uri.toString() == _url
            ? response(
                status: 302,
                cache: 'no-store',
                extra: {
                  'location': [location],
                },
              )
            : response();
        await load();
        expect(await cache.usageBytes(), 0);
        expect(
          cache.decodedIdentity(
            _url,
            scopeKey: 'site:42:zh',
            apiOrigin: _origin,
          ),
          isNull,
        );
      }
      expect(
        http.requests.every(
          (r) =>
              !r.headers.containsKey('Authorization') &&
              !r.headers.containsKey('Cookie'),
        ),
        isTrue,
      );
    },
  );
  test(
    'new no-store headers remove expired public bytes even if body fails',
    () async {
      await load();
      now = now.add(const Duration(minutes: 2));
      http.handle = (_) async => ResponseBody(
        Stream.error(StateError('body interrupted')),
        200,
        headers: {
          'content-type': ['image/gif'],
          'cache-control': ['no-store'],
        },
      );
      await expectLater(load(), throwsA(anything));
      expect(await cache.usageBytes(), 0);
    },
  );
  test('Age and Vary prevent invalid reuse and decoded keys expire', () async {
    for (final extra in [
      {
        'age': ['61'],
      },
      {
        'vary': ['Authorization'],
      },
      {
        'vary': ['*'],
      },
    ]) {
      http.handle = (_) async => response(extra: extra);
      await load();
      expect(await cache.usageBytes(), 0);
    }
    http.handle = (_) async => response();
    await load();
    expect(
      cache.decodedIdentity(_url, scopeKey: 'site:42:zh', apiOrigin: _origin),
      isNotNull,
    );
    now = now.add(const Duration(minutes: 2));
    expect(
      cache.decodedIdentity(_url, scopeKey: 'site:42:zh', apiOrigin: _origin),
      isNull,
    );
  });
  test(
    'retiring legacy image bytes never deletes neighboring attachments',
    () async {
      cache.dispose();
      final legacy = Directory('${dir.path}/legacy-cacheimage');
      await legacy.create();
      await File('${legacy.path}/old-image').writeAsBytes([1, 2, 3]);
      final attachment = File('${dir.path}/draft-attachment');
      await attachment.writeAsBytes([4, 5]);
      cache = MediaRepository(
        directory: () async => Directory('${dir.path}/managed'),
        legacyDirectory: () async => legacy,
        dio: dio,
      );
      expect(await cache.usageBytes(), 0);
      expect(await legacy.exists(), isFalse);
      expect(await attachment.readAsBytes(), [4, 5]);
      await cache.clear();
      expect(await attachment.exists(), isTrue);
    },
  );
  test(
    'media requests look like a browser fetch and send no Referer',
    () async {
      await load();
      final headers = http.requests.single.headers;
      expect(headers['User-Agent'], contains('Mozilla/5.0'));
      expect(headers['User-Agent'], contains('YourTJ-Hub/1.0'));
      expect(headers['Accept'], 'image/*,*/*;q=0.8');
      expect(headers.containsKey('Referer'), isFalse);
    },
  );
  test(
    'invalid decoded bytes can be discarded without touching a newer generation',
    () async {
      await load();
      final old = cache.generation;
      await cache.discard(
        _url,
        scopeKey: 'site:42:zh',
        apiOrigin: _origin,
        generation: old,
      );
      expect(await cache.usageBytes(), 0);
      cache.invalidate();
      await load();
      await cache.discard(
        _url,
        scopeKey: 'site:42:zh',
        apiOrigin: _origin,
        generation: old,
      );
      expect(await cache.usageBytes(), greaterThan(0));
    },
  );
}
