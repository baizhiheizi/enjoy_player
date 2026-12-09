import 'dart:convert';

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/data/api/api_exception.dart';
import 'package:enjoy_player/data/api/services/ai/azure_token_cache.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_tts_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/tts_request.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('azure_speech_enjoy_tts_test');
  var tokenFetches = 0;

  EnjoyTtsCapability capability() => EnjoyTtsCapability(
    tokenCache: AzureTokenCache(
      debugOverrideFetch: () async {
        tokenFetches++;
        return <String, dynamic>{'token': 'worker-token', 'region': 'eastus'};
      },
    ),
    sdk: AzureSpeech(channel: channel),
  );

  setUp(() {
    tokenFetches = 0;
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('synthesizes the trimmed text in the mapped locale', () async {
    final audio = Uint8List.fromList([0x52, 0x49, 0x46, 0x46]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'synthesize');
          final args = Map<String, dynamic>.from(
            call.arguments as Map<Object?, Object?>,
          );
          expect(args['text'], 'Hello');
          expect(args['language'], 'en-US');
          expect(args['token'], 'worker-token');
          expect(args['region'], 'eastus');
          expect(args.containsKey('subscriptionKey'), isFalse);
          return base64Encode(audio);
        });

    final result = await capability().synthesize(
      const TtsRequest(text: '  Hello  ', language: 'en'),
    );

    expect(result.format, 'wav');
    expect(result.audioBytes, audio);
    expect(tokenFetches, 1);
  });

  test('rejects blank text before fetching a token', () async {
    await expectLater(
      capability().synthesize(const TtsRequest(text: '   ', language: 'en')),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 400)
            .having((e) => e.message, 'message', 'TTS input text is empty'),
      ),
    );
    expect(tokenFetches, 0);
  });

  test('rejects an unmapped language before fetching a token', () async {
    await expectLater(
      capability().synthesize(const TtsRequest(text: 'Hello', language: 'xx')),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 400)
            .having(
              (e) => e.message,
              'message',
              'Speech synthesis is not supported for language "xx"',
            ),
      ),
    );
    expect(tokenFetches, 0);
  });
}
