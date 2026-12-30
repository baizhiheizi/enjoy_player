import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/pronounce_api.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_audio_engine.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_target.dart';
import '../helpers/fake_pronounce_audio_engine.dart';

PronounceApi _stubApi({
  required String audioUrl,
  Duration delay = Duration.zero,
  int? statusCode,
}) {
  final client = ApiClient(
    httpClient: MockClient((request) async {
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      if (statusCode != null && statusCode != 200) {
        return http.Response('{"error":"fail"}', statusCode);
      }
      return http.Response(
        '{"audio_url":"$audioUrl","cached":false,"locale":"en-US",'
        '"voice":"en-US-JennyNeural","format":"mp3","text":"hello",'
        '"provider":"azure"}',
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
    getBaseUrl: () async => 'https://worker.example.com',
    getAccessToken: () async => 'tok',
  );
  return PronounceApi(client);
}

void main() {
  late FakePronounceAudioEngine engine;
  late ProviderContainer container;

  setUp(() {
    engine = FakePronounceAudioEngine();
  });

  tearDown(() {
    container.dispose();
  });

  ProviderContainer makeContainer({PronounceApi? api}) {
    return ProviderContainer(
      overrides: [
        pronounceAudioEngineFactoryProvider.overrideWithValue(() => engine),
        pronounceApiProvider.overrideWithValue(
          api ?? _stubApi(audioUrl: 'https://worker.example/a.mp3'),
        ),
      ],
    );
  }

  PronounceTarget target([String text = 'hello']) => PronounceTarget.tryCreate(
    text: text,
    localeTag: 'en-US',
    surfaceId: PronounceSurfaceId.lookup,
  )!;

  test('play → loading → playing; stop returns idle', () async {
    container = makeContainer(
      api: _stubApi(
        audioUrl: 'https://worker.example/a.mp3',
        delay: const Duration(milliseconds: 40),
      ),
    );
    final ctrl = container.read(pronouncePlaybackControllerProvider.notifier);

    final playFuture = ctrl.play(target());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(
      container.read(pronouncePlaybackControllerProvider).isLoading,
      isTrue,
    );
    await playFuture;
    expect(
      container.read(pronouncePlaybackControllerProvider).isPlaying,
      isTrue,
    );
    expect(engine.playedUrls, ['https://worker.example/a.mp3']);

    await ctrl.stop();
    expect(container.read(pronouncePlaybackControllerProvider).isIdle, isTrue);
    expect(engine.stopCount, greaterThan(0));
  });

  test('second play of same target stops', () async {
    container = makeContainer();
    final ctrl = container.read(pronouncePlaybackControllerProvider.notifier);
    final t = target();
    await ctrl.play(t);
    expect(
      container.read(pronouncePlaybackControllerProvider).isPlaying,
      isTrue,
    );

    await ctrl.play(t);
    expect(container.read(pronouncePlaybackControllerProvider).isIdle, isTrue);
  });

  test('stale generation is ignored when stop races fetch', () async {
    container = makeContainer(
      api: _stubApi(
        audioUrl: 'https://worker.example/slow.mp3',
        delay: const Duration(milliseconds: 80),
      ),
    );
    final ctrl = container.read(pronouncePlaybackControllerProvider.notifier);

    final playFuture = ctrl.play(target());
    await ctrl.stop();
    await playFuture;

    expect(container.read(pronouncePlaybackControllerProvider).isIdle, isTrue);
    expect(engine.playedUrls, isEmpty);
  });

  test(
    'caches URL so second distinct session reuses without second POST',
    () async {
      var posts = 0;
      final client = ApiClient(
        httpClient: MockClient((request) async {
          posts++;
          return http.Response(
            '{"audio_url":"https://worker.example/cached.mp3","cached":true,'
            '"locale":"en-US","voice":"v","format":"mp3","text":"hello",'
            '"provider":"azure"}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        getBaseUrl: () async => 'https://worker.example.com',
        getAccessToken: () async => 'tok',
      );
      container = makeContainer(api: PronounceApi(client));
      final ctrl = container.read(pronouncePlaybackControllerProvider.notifier);
      final t = target();

      await ctrl.play(t);
      await ctrl.stop();
      await ctrl.play(t);

      expect(posts, 1);
      expect(engine.playedUrls.length, 2);
    },
  );

  test(
    'LRU cache promotes hits and evicts least-recently-used entry at capacity 32',
    () async {
      final fetched = <String>[];
      final client = ApiClient(
        httpClient: MockClient((request) async {
          fetched.add(request.url.toString());
          final n = fetched.length;
          return http.Response(
            '{"audio_url":"https://worker.example/$n.mp3","cached":false,'
            '"locale":"en-US","voice":"v","format":"mp3","text":"w$n",'
            '"provider":"azure"}',
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
        getBaseUrl: () async => 'https://worker.example.com',
        getAccessToken: () async => 'tok',
      );
      container = makeContainer(api: PronounceApi(client));
      final ctrl = container.read(pronouncePlaybackControllerProvider.notifier);

      for (var i = 0; i < 32; i++) {
        await ctrl.play(target('word$i'));
        await ctrl.stop();
      }
      expect(fetched, hasLength(32));

      await ctrl.play(target('word0'));
      await ctrl.stop();
      expect(fetched, hasLength(32));

      await ctrl.play(target('word32'));
      await ctrl.stop();
      expect(fetched, hasLength(33));

      await ctrl.play(target('word0'));
      await ctrl.stop();
      expect(fetched, hasLength(33));

      await ctrl.play(target('word1'));
      await ctrl.stop();
      expect(fetched, hasLength(34));
    },
  );

  test(
    'AppFailure keeps error phase and message instead of resetting to idle',
    () async {
      container = makeContainer(api: _stubApi(audioUrl: ''));
      final ctrl = container.read(pronouncePlaybackControllerProvider.notifier);
      final t = target('empty');

      await expectLater(ctrl.play(t), throwsA(isA<NetworkFailure>()));

      final state = container.read(pronouncePlaybackControllerProvider);
      expect(state.phase, PronouncePlaybackPhase.error);
      expect(state.target?.sameUtteranceAs(t), isTrue);
      expect(state.errorMessage, isNotEmpty);
    },
  );

  test(
    'unexpected error sets error phase and preserves original stack trace',
    () async {
      final throwingEngine = _ThrowingPronounceAudioEngine();
      container = ProviderContainer(
        overrides: [
          pronounceAudioEngineFactoryProvider.overrideWithValue(
            () => throwingEngine,
          ),
          pronounceApiProvider.overrideWithValue(
            _stubApi(audioUrl: 'https://worker.example/boom.mp3'),
          ),
        ],
      );
      final ctrl = container.read(pronouncePlaybackControllerProvider.notifier);
      final t = target('boom');

      StackTrace? captured;
      try {
        await ctrl.play(t);
        fail('expected NetworkFailure');
      } on NetworkFailure catch (error, stackTrace) {
        expect(error.message, contains('engine-exploded'));
        captured = stackTrace;
      }

      expect(captured.toString(), contains('_boomThrowSite'));
      final state = container.read(pronouncePlaybackControllerProvider);
      expect(state.phase, PronouncePlaybackPhase.error);
      expect(state.target?.sameUtteranceAs(t), isTrue);
    },
  );

  test('disposing container while fetch is in flight exits cleanly', () async {
    final completer = Completer<http.Response>();
    final client = ApiClient(
      httpClient: MockClient((_) => completer.future),
      getBaseUrl: () async => 'https://worker.example.com',
      getAccessToken: () async => 'tok',
    );
    container = makeContainer(api: PronounceApi(client));
    final ctrl = container.read(pronouncePlaybackControllerProvider.notifier);

    final playFuture = ctrl.play(target('late'));
    container.dispose();
    completer.complete(
      http.Response(
        '{"audio_url":"https://worker.example/late.mp3","cached":false,'
        '"locale":"en-US","voice":"v","format":"mp3","text":"late",'
        '"provider":"azure"}',
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    await playFuture;

    expect(engine.playedUrls, isEmpty);
    container = makeContainer();
  });

  test('denied focus returns idle instead of entering playing state', () async {
    engine.allowPlay = false;
    container = makeContainer();
    final ctrl = container.read(pronouncePlaybackControllerProvider.notifier);

    await ctrl.play(target('blocked'));
    expect(container.read(pronouncePlaybackControllerProvider).isIdle, isTrue);
    expect(engine.playedUrls, isEmpty);
  });
}

Never _boomThrowSite() {
  throw StateError('engine-exploded');
}

final class _ThrowingPronounceAudioEngine implements PronounceAudioEngine {
  @override
  Stream<void> get onComplete => const Stream<void>.empty();

  @override
  Future<bool> playUrl(String url) async => _boomThrowSite();

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
