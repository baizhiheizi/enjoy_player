import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_audio_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

final class _CountingHttpClient extends http.BaseClient {
  int getCalls = 0;
  int closeCalls = 0;
  Duration delay = Duration.zero;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    getCalls++;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final body = Uint8List.fromList([1, 2, 3, 4]);
    return http.StreamedResponse(Stream<List<int>>.value(body), 200);
  }

  @override
  void close() {
    closeCalls++;
  }
}

final class _FakePreviewTransport implements RecordingPreviewTransport {
  final _completed = StreamController<void>.broadcast();
  final List<String> playedUrls = <String>[];
  final List<String> playedPaths = <String>[];
  int stopCalls = 0;
  int disposeCalls = 0;
  bool failPlayUrl = false;
  bool allowPlayUrl = true;
  bool lastPlayedFileExisted = false;

  @override
  String? get loadedPath => playedPaths.isEmpty ? null : playedPaths.last;

  @override
  Stream<Duration> get position => const Stream<Duration>.empty();

  @override
  Stream<Duration> get duration => const Stream<Duration>.empty();

  @override
  Stream<bool> get playing => const Stream<bool>.empty();

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Future<bool> playUrl(String url) async {
    playedUrls.add(url);
    if (failPlayUrl) {
      throw StateError('direct url failed');
    }
    return allowPlayUrl;
  }

  @override
  Future<bool> playFile(String path) async {
    lastPlayedFileExisted = File(path).existsSync();
    playedPaths.add(path);
    return true;
  }

  @override
  Future<void> play(String path) async {
    await playFile(path);
  }

  @override
  Future<void> pause() async {}

  @override
  Future<bool> resume() async => true;

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> playClip(String path, Duration start, Duration end) async {}

  @override
  Future<void> playOrPauseTake(String path) async {}

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await _completed.close();
  }
}

void main() {
  test(
    'streams URL directly without HTTP download when playUrl succeeds',
    () async {
      final client = _CountingHttpClient();
      final player = _FakePreviewTransport();
      final engine = MediaKitPronounceEngine(
        player: player,
        httpClient: client,
      );
      addTearDown(engine.dispose);

      await engine.playUrl('https://cdn.example/direct.mp3');

      expect(player.playedUrls, ['https://cdn.example/direct.mp3']);
      expect(player.playedPaths, isEmpty);
      expect(client.getCalls, 0);
    },
  );

  test(
    'reuses injected pooled http.Client across fallback downloads and cleans temp files',
    () async {
      final client = _CountingHttpClient();
      final player = _FakePreviewTransport()..failPlayUrl = true;
      final engine = MediaKitPronounceEngine(
        player: player,
        httpClient: client,
      );

      await engine.playUrl('https://cdn.example/one.mp3');
      expect(player.lastPlayedFileExisted, isTrue);
      final firstPath = player.playedPaths.last;

      await engine.playUrl('https://cdn.example/two.mp3');
      expect(File(firstPath).existsSync(), isFalse);
      expect(player.lastPlayedFileExisted, isTrue);
      final secondPath = player.playedPaths.last;

      expect(client.getCalls, 2);
      expect(client.closeCalls, 0);

      await engine.stop();
      expect(File(secondPath).existsSync(), isFalse);

      await engine.dispose();
      expect(client.closeCalls, 0);
      expect(player.disposeCalls, 1);
    },
  );

  test('applies download timeout to fallback HTTP fetch', () async {
    final client = _CountingHttpClient()
      ..delay = const Duration(milliseconds: 200);
    final player = _FakePreviewTransport()..failPlayUrl = true;
    final engine = MediaKitPronounceEngine(
      player: player,
      httpClient: client,
      downloadTimeout: const Duration(milliseconds: 20),
    );
    addTearDown(engine.dispose);

    await expectLater(
      engine.playUrl('https://cdn.example/slow.mp3'),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('focus denial returns false without triggering HTTP fallback', () async {
    final client = _CountingHttpClient();
    final player = _FakePreviewTransport()..allowPlayUrl = false;
    final engine = MediaKitPronounceEngine(player: player, httpClient: client);
    addTearDown(engine.dispose);

    final started = await engine.playUrl('https://cdn.example/blocked.mp3');
    expect(started, isFalse);
    expect(client.getCalls, 0);
    expect(player.playedPaths, isEmpty);
  });
}
