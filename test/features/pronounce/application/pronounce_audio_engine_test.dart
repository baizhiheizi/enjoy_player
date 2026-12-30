import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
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

final class _FakeAudioPlayer implements AudioPlayer {
  final _completeController = StreamController<void>.broadcast();
  int stopCalls = 0;
  int disposeCalls = 0;
  int playCalls = 0;
  bool failUrlSource = true;

  @override
  Stream<void> get onPlayerComplete => _completeController.stream;

  @override
  Future<void> stop() async {
    stopCalls++;
  }

  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    playCalls++;
    if (failUrlSource && source is UrlSource) {
      throw StateError('url source unsupported');
    }
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await _completeController.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'reuses injected pooled http.Client across fallback downloads',
    () async {
      final client = _CountingHttpClient();
      final player = _FakeAudioPlayer();
      final engine = AudioplayersPronounceEngine(
        player: player,
        httpClient: client,
      );

      await engine.playUrl('https://cdn.example/one.mp3');
      await engine.playUrl('https://cdn.example/two.mp3');

      expect(client.getCalls, 2);
      expect(client.closeCalls, 0);

      await engine.dispose();
      expect(client.closeCalls, 0);
      expect(player.disposeCalls, 1);
    },
  );

  test('applies download timeout to fallback HTTP fetch', () async {
    final client = _CountingHttpClient()
      ..delay = const Duration(milliseconds: 200);
    final player = _FakeAudioPlayer();
    final engine = AudioplayersPronounceEngine(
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
}
