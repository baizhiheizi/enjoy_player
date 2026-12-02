import 'dart:convert';

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/data/api/services/ai/azure_token_cache.dart';
import 'package:enjoy_player/features/ai/data/enjoy/enjoy_tts_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/tts_request.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('azure_speech');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  AzureTokenCache tokenCache() => AzureTokenCache(
    debugOverrideFetch: () async => {'token': 'azure-tok', 'region': 'eastus'},
  );

  test('forwards Azure voice id to native Azure Speech SDK', () async {
    final audio = Uint8List.fromList([0x52, 0x49, 0x46, 0x46]);
    Object? capturedVoice;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = Map<String, dynamic>.from(
            call.arguments as Map<Object?, Object?>,
          );
          capturedVoice = args['voice'];
          return base64Encode(audio);
        });

    final cap = EnjoyTtsCapability(
      tokenCache: tokenCache(),
      sdk: AzureSpeech.instance,
    );

    final result = await cap.synthesize(
      const TtsRequest(
        text: 'Hello',
        language: 'en-US',
        voice: 'en-US-JennyNeural',
      ),
    );

    expect(capturedVoice, 'en-US-JennyNeural');
    expect(result.audioBytes, audio);
  });

  test('drops OpenAI voice ids instead of forwarding them to Azure', () async {
    final audio = Uint8List.fromList([0x52, 0x49, 0x46, 0x46]);
    Object? capturedVoice = 'unset';

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = Map<String, dynamic>.from(
            call.arguments as Map<Object?, Object?>,
          );
          capturedVoice = args['voice'];
          return base64Encode(audio);
        });

    final cap = EnjoyTtsCapability(
      tokenCache: tokenCache(),
      sdk: AzureSpeech.instance,
    );

    await cap.synthesize(
      const TtsRequest(text: 'Hello', language: 'en-US', voice: 'alloy'),
    );

    expect(capturedVoice, isNull);
  });
}
