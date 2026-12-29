import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/audio/recording_preview_player_provider.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_audio_preview.dart';

class _StubPreviewPlayer implements RecordingPreviewPlayback {
  final StreamController<bool> _playingCtrl =
      StreamController<bool>.broadcast();
  final List<String> playedPaths = [];
  int stopCalls = 0;

  @override
  String? loadedPath;

  @override
  Stream<Duration> get duration => const Stream.empty();

  @override
  Stream<bool> get playing => _playingCtrl.stream;

  @override
  Stream<Duration> get position => const Stream.empty();

  @override
  Future<void> dispose() async {
    await _playingCtrl.close();
  }

  @override
  Future<void> play(String path) async {
    loadedPath = path;
    playedPaths.add(path);
    _playingCtrl.add(true);
  }

  @override
  Future<void> playClip(String path, Duration start, Duration end) async {
    await play(path);
  }

  @override
  Future<void> playOrPauseTake(String path) async {
    await play(path);
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> stop() async {
    stopCalls++;
    loadedPath = null;
    _playingCtrl.add(false);
  }
}

void main() {
  test('SpeechDnaAudioCache downloads once and reuses cached file', () async {
    final tempDir = await Directory.systemTemp.createTemp('speech_dna_cache_');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    var requests = 0;
    final cache = SpeechDnaAudioCache(
      httpClient: MockClient((request) async {
        requests++;
        return http.Response.bytes([1, 2, 3, 4], 200);
      }),
      resolveCacheDir: () async => tempDir,
    );

    final first = await cache.resolvePlayableFile('https://example.com/a.mp3');
    final second = await cache.resolvePlayableFile('https://example.com/a.mp3');

    expect(requests, 1);
    expect(first.path, second.path);
    expect(await first.readAsBytes(), [1, 2, 3, 4]);
    expect(first.path.endsWith('.mp3'), isTrue);
  });

  test(
    'SpeechDnaAudioPreviewController replays via RecordingPreviewPlayback',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('speech_dna_play_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final stubPlayer = _StubPreviewPlayer();
      final cache = SpeechDnaAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([5, 6, 7], 200),
        ),
        resolveCacheDir: () async => tempDir,
      );

      final container = ProviderContainer(
        overrides: [
          recordingPreviewPlayerProvider.overrideWithValue(stubPlayer),
          speechDnaAudioCacheProvider.overrideWithValue(cache),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(speechDnaAudioPreviewProvider.notifier);
      await notifier.toggle('https://example.com/take.wav');

      expect(stubPlayer.playedPaths, hasLength(1));
      expect(
        container
            .read(speechDnaAudioPreviewProvider)
            .isPlayingUrl('https://example.com/take.wav'),
        isTrue,
      );

      await notifier.toggle('https://example.com/take.wav');
      expect(stubPlayer.stopCalls, 1);
      expect(container.read(speechDnaAudioPreviewProvider).playing, isFalse);
    },
  );

  test(
    'SpeechDnaAudioPreviewController records failedUrl on HTTP error',
    () async {
      final tempDir = await Directory.systemTemp.createTemp('speech_dna_err_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final stubPlayer = _StubPreviewPlayer();
      final cache = SpeechDnaAudioCache(
        httpClient: MockClient((_) async => http.Response('missing', 404)),
        resolveCacheDir: () async => tempDir,
      );

      final container = ProviderContainer(
        overrides: [
          recordingPreviewPlayerProvider.overrideWithValue(stubPlayer),
          speechDnaAudioCacheProvider.overrideWithValue(cache),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(speechDnaAudioPreviewProvider.notifier)
          .toggle('https://example.com/missing.wav');

      expect(stubPlayer.playedPaths, isEmpty);
      expect(
        container
            .read(speechDnaAudioPreviewProvider)
            .hasErrorFor('https://example.com/missing.wav'),
        isTrue,
      );
    },
  );
}
