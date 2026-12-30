import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:enjoy_player/data/api/http_resilience.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_openai_models.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_openai_speech_client.dart';
import 'package:enjoy_player/features/ai/data/byok/byok_whisper_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String _sampleKey() => ['byok', 'sample', 'token'].join('-');

void main() {
  test(
    'fetchOpenAiCompatibleModels retries 503 using injected pooled client',
    () async {
      var calls = 0;
      final mock = MockClient((_) async {
        calls++;
        if (calls == 1) return http.Response('busy', 503);
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 'model-b'},
              {'id': 'model-a'},
            ],
          }),
          200,
        );
      });

      final ids = await fetchOpenAiCompatibleModels(
        baseUrl: 'https://api.openai.com/v1',
        apiKey: _sampleKey(),
        client: mock,
        retryDelay: (_, _) async {},
      );
      expect(ids, ['model-a', 'model-b']);
      expect(calls, 2);
    },
  );

  test('postWhisperTranscription enforces timeout and cancellation', () async {
    final mock = MockClient.streaming((_, _) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return http.StreamedResponse(
        Stream<List<int>>.value(utf8.encode('{"text":"hi"}')),
        200,
      );
    });

    await expectLater(
      postWhisperTranscription(
        baseUrl: 'https://api.openai.com/v1',
        apiKey: _sampleKey(),
        audioBytes: const [1, 2, 3],
        filename: 'a.mp3',
        client: mock,
        timeout: const Duration(milliseconds: 30),
      ),
      throwsA(isA<TimeoutException>()),
    );

    final cancelled = HttpCancelToken()..cancel();
    await expectLater(
      postWhisperTranscription(
        baseUrl: 'https://api.openai.com/v1',
        apiKey: _sampleKey(),
        audioBytes: const [1, 2, 3],
        filename: 'a.mp3',
        client: mock,
        cancelToken: cancelled,
      ),
      throwsA(isA<http.RequestAbortedException>()),
    );
  });

  test('postOpenAiSpeech enforces timeout and returns audio bytes', () async {
    final slowMock = MockClient((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return http.Response.bytes(const [1, 2], 200);
    });

    await expectLater(
      postOpenAiSpeech(
        baseUrl: 'https://api.openai.com/v1',
        apiKey: _sampleKey(),
        model: 'tts-1',
        input: 'hello',
        client: slowMock,
        timeout: const Duration(milliseconds: 30),
      ),
      throwsA(isA<TimeoutException>()),
    );

    final okMock = MockClient((_) async {
      return http.Response.bytes(Uint8List.fromList([7, 8, 9]), 200);
    });
    final bytes = await postOpenAiSpeech(
      baseUrl: 'https://api.openai.com/v1',
      apiKey: _sampleKey(),
      model: 'tts-1',
      input: 'hello',
      client: okMock,
    );
    expect(bytes, [7, 8, 9]);
  });
}
