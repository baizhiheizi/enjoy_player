import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../helpers/temp_dir_cleanup.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('craft_audio_cache_test_');
  });

  tearDown(() async {
    deleteTempDir(tempDir);
  });

  CraftAudioCache cacheWith(MockClient client) =>
      CraftAudioCache(httpClient: client, resolveCacheDir: () async => tempDir);

  test('concurrent downloads for one url share a single request', () async {
    final gate = Completer<void>();
    var requests = 0;
    final cache = cacheWith(
      MockClient((_) async {
        requests++;
        await gate.future;
        return http.Response.bytes([1, 2, 3, 4], 200);
      }),
    );

    final first = cache.getOrDownload('https://enjoy.test/a.mp3');
    final second = cache.getOrDownload('https://enjoy.test/a.mp3');
    gate.complete();
    final files = await Future.wait([first, second]);

    expect(requests, 1);
    expect(files.first.path, files[1].path);
    expect(await files.first.readAsBytes(), [1, 2, 3, 4]);
  });

  test('a cached url is not downloaded again', () async {
    var requests = 0;
    final cache = cacheWith(
      MockClient((_) async {
        requests++;
        return http.Response.bytes([9, 9], 200);
      }),
    );

    await cache.getOrDownload('https://enjoy.test/b.mp3');
    await cache.getOrDownload('https://enjoy.test/b.mp3');

    expect(requests, 1);
  });

  test('a completed download leaves no partial file behind', () async {
    final cache = cacheWith(
      MockClient((_) async => http.Response.bytes([1, 2, 3], 200)),
    );

    final file = await cache.getOrDownload('https://enjoy.test/d.mp3');

    expect(file.existsSync(), isTrue);
    expect(tempDir.listSync().map((e) => e.path), [file.path]);
  });

  test('a non-2xx response is never written to the cache', () async {
    final cache = cacheWith(
      MockClient((_) async => http.Response.bytes([1], 500)),
    );

    await expectLater(
      cache.getOrDownload('https://enjoy.test/c.mp3'),
      throwsA(isA<HttpException>()),
    );
    expect(tempDir.listSync(), isEmpty);
  });

  test('an empty body is never written to the cache', () async {
    final cache = cacheWith(
      MockClient((_) async => http.Response.bytes(const [], 200)),
    );

    await expectLater(
      cache.getOrDownload('https://enjoy.test/empty.mp3'),
      throwsA(isA<FormatException>()),
    );
    expect(tempDir.listSync(), isEmpty);
  });

  test('a failed download does not wedge later calls', () async {
    var attempts = 0;
    final cache = cacheWith(
      MockClient((_) async {
        attempts++;
        if (attempts == 1) return http.Response.bytes([1], 500);
        return http.Response.bytes([7, 7], 200);
      }),
    );

    await expectLater(
      cache.getOrDownload('https://enjoy.test/e.mp3'),
      throwsA(isA<HttpException>()),
    );
    final file = await cache.getOrDownload('https://enjoy.test/e.mp3');

    expect(attempts, 2);
    expect(await file.readAsBytes(), [7, 7]);
  });
}
