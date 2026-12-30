import 'dart:convert';

import 'package:azure_speech/azure_speech.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('azure_speech');

  tearDown(() {
    debugResetAzureIsolateParseCount();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('assess parses JSON from native channel', () async {
    const json = '''
{
  "RecognitionStatus": "Success",
  "Offset": 0,
  "Duration": 10000000,
  "DisplayText": "Hello.",
  "NBest": [
    {
      "Confidence": 0.9,
      "Lexical": "hello",
      "ITN": "hello",
      "MaskedITN": "hello",
      "Display": "Hello.",
      "PronunciationAssessment": {
        "AccuracyScore": 90,
        "FluencyScore": 88,
        "CompletenessScore": 95,
        "PronScore": 91,
        "ProsodyScore": 80
      },
      "Words": [
        {
          "Word": "hello",
          "Offset": 0,
          "Duration": 10000000,
          "PronunciationAssessment": {
            "AccuracyScore": 92,
            "ErrorType": "None"
          }
        }
      ]
    }
  ]
}''';

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'assess');
          return json;
        });

    final r = (await AzureSpeech.instance.assess(
      const AzurePronunciationAssessmentParams(
        audioPath: '/tmp/x.wav',
        referenceText: 'Hello',
        language: 'en-US',
        token: 't',
        region: 'eastus',
      ),
    )).detail;

    expect(r.displayText, 'Hello.');
    expect(r.nBest, isNotEmpty);
    expect(r.nBest.first.pronunciationAssessment.pronScore, 91);
    expect(r.nBest.first.words.single.word, 'hello');
  });

  test('assess sends subscriptionKey when provided', () async {
    const json =
        '{"RecognitionStatus":"Success","DisplayText":"Hi.","NBest":[]}';

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'assess');
          final args = Map<String, dynamic>.from(
            call.arguments as Map<Object?, Object?>,
          );
          expect(args['subscriptionKey'], 'sub-key');
          expect(args.containsKey('token'), isFalse);
          return json;
        });

    await AzureSpeech.instance.assess(
      const AzurePronunciationAssessmentParams(
        audioPath: '/tmp/x.wav',
        referenceText: 'Hi',
        language: 'en-US',
        subscriptionKey: 'sub-key',
        region: 'eastus',
      ),
    );
  });

  test('transcribe returns text from native channel', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'transcribe');
          final args = Map<String, dynamic>.from(
            call.arguments as Map<Object?, Object?>,
          );
          expect(args['subscriptionKey'], 'sub-key');
          expect(args['region'], 'eastus');
          return 'Recognized text.';
        });

    final outcome = await AzureSpeech.instance.transcribe(
      const AzureSpeechTranscriptionParams(
        audioPath: '/tmp/x.wav',
        language: 'en-US',
        subscriptionKey: 'sub-key',
        region: 'eastus',
      ),
    );

    expect(outcome.text, 'Recognized text.');
  });

  test('synthesize returns audio bytes from native channel', () async {
    final audio = Uint8List.fromList([1, 2, 3, 4]);
    final encoded = base64Encode(audio);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'synthesize');
          final args = Map<String, dynamic>.from(
            call.arguments as Map<Object?, Object?>,
          );
          expect(args['subscriptionKey'], 'sub-key');
          expect(args['region'], 'eastus');
          expect(args['text'], 'Hello');
          expect(args['language'], 'en-US');
          return encoded;
        });

    final outcome = await AzureSpeech.instance.synthesize(
      const AzureSpeechSynthesisParams(
        text: 'Hello',
        language: 'en-US',
        subscriptionKey: 'sub-key',
        region: 'eastus',
      ),
    );

    expect(outcome.audioBytes, audio);
    expect(outcome.format, 'wav');
  });

  test(
    'synthesize parses wordBoundaries containing escaped control chars',
    () async {
      final audio = Uint8List.fromList([1, 2, 3, 4]);
      final payload = jsonEncode({
        'audio': base64Encode(audio),
        'wordBoundaries': [
          {
            'text': 'hi\nthere\r\t\u0007',
            'audioOffset': 100000,
            'duration': 200000,
          },
        ],
      });

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => payload);

      final outcome = await AzureSpeech.instance.synthesize(
        const AzureSpeechSynthesisParams(
          text: 'hi there',
          language: 'en-US',
          subscriptionKey: 'sub-key',
          region: 'eastus',
        ),
      );

      expect(outcome.audioBytes, audio);
      expect(outcome.wordBoundaries, hasLength(1));
      expect(outcome.wordBoundaries.single.text, 'hi\nthere\r\t\u0007');
      expect(outcome.wordBoundaries.single.audioOffsetMs, 10);
      expect(outcome.wordBoundaries.single.durationMs, 20);
    },
  );

  test('toMap rejects missing auth', () {
    expect(
      () => const AzurePronunciationAssessmentParams(
        audioPath: '/tmp/x.wav',
        referenceText: 'Hi',
        language: 'en-US',
        region: 'eastus',
      ).toMap(),
      throwsArgumentError,
    );
  });

  test(
    'fromJson tolerates null word Offset/Duration (Azure omission edge case)',
    () {
      const raw = '''
{
  "RecognitionStatus": "Success",
  "Offset": 0,
  "Duration": 10000000,
  "DisplayText": "Hi.",
  "NBest": [
    {
      "Confidence": 0.9,
      "Lexical": "hi",
      "ITN": "hi",
      "MaskedITN": "hi",
      "Display": "Hi.",
      "PronunciationAssessment": {
        "AccuracyScore": 90,
        "FluencyScore": 88,
        "CompletenessScore": 95,
        "PronScore": 91
      },
      "Words": [
        {
          "Word": "hi",
          "Offset": null,
          "Duration": null,
          "PronunciationAssessment": {
            "AccuracyScore": 92,
            "ErrorType": "None"
          }
        }
      ]
    }
  ]
}''';
      final r = AzurePronunciationAssessmentResult.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      final w = r.nBest.first.words.single;
      expect(w.offset, 0);
      expect(w.duration, 0);
      expect(w.word, 'hi');
    },
  );

  test('fromJson tolerates null word PronunciationAssessment', () {
    const raw = '''
{
  "RecognitionStatus": "Success",
  "Offset": 0,
  "Duration": 10000000,
  "DisplayText": "Hi.",
  "NBest": [
    {
      "Confidence": 0.9,
      "Lexical": "hi",
      "ITN": "hi",
      "MaskedITN": "hi",
      "Display": "Hi.",
      "PronunciationAssessment": {
        "AccuracyScore": 90,
        "FluencyScore": 88,
        "CompletenessScore": 95,
        "PronScore": 91
      },
      "Words": [
        {
          "Word": "hi",
          "Offset": 0,
          "Duration": 10000000,
          "PronunciationAssessment": null
        }
      ]
    }
  ]
}''';
    final r = AzurePronunciationAssessmentResult.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    final w = r.nBest.first.words.single;
    expect(w.pronunciationAssessment.accuracyScore, 0);
    expect(w.pronunciationAssessment.errorType, 'None');
  });

  test('fromJson tolerates missing NBest and string tick fields', () {
    const raw = '''
{
  "RecognitionStatus": "Success",
  "Offset": "0",
  "Duration": "10000000",
  "DisplayText": "Hi.",
  "NBest": null
}''';
    final r = AzurePronunciationAssessmentResult.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    expect(r.nBest, isEmpty);
    expect(r.offset, 0);
    expect(r.duration, 10000000);
  });

  for (final platform in [TargetPlatform.linux, TargetPlatform.windows]) {
    test(
      '${platform.name} runs every call through the native channel',
      () async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final methods = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) async {
              methods.add(call.method);
              return switch (call.method) {
                'assess' => '{"RecognitionStatus":"Success","NBest":[]}',
                'transcribe' => 'hello',
                _ => base64Encode([1, 2, 3]),
              };
            });

        await AzureSpeech.instance.assess(
          const AzurePronunciationAssessmentParams(
            audioPath: '/tmp/x.wav',
            referenceText: 'hello',
            language: 'en-US',
            token: 'tok',
            region: 'eastus',
          ),
        );
        final text = await AzureSpeech.instance.transcribe(
          const AzureSpeechTranscriptionParams(
            audioPath: '/tmp/x.wav',
            language: 'en-US',
            subscriptionKey: 'key',
            region: 'eastus',
          ),
        );
        final speech = await AzureSpeech.instance.synthesize(
          const AzureSpeechSynthesisParams(
            text: 'hello',
            language: 'en-US',
            token: 'tok',
            region: 'eastus',
          ),
        );

        expect(methods, ['assess', 'transcribe', 'synthesize']);
        expect(text.text, 'hello');
        expect(speech.audioBytes, [1, 2, 3]);
      },
    );
  }

  test(
    'small payloads decode inline while large payloads offload to isolate',
    () async {
      debugResetAzureIsolateParseCount();
      const smallJson = '{"RecognitionStatus":"Success","NBest":[]}';
      final words = List.generate(
        400,
        (i) => {
          'Word': 'word$i',
          'Offset': i * 10000,
          'Duration': 10000,
          'PronunciationAssessment': {'AccuracyScore': 95, 'ErrorType': 'None'},
        },
      );
      final largeAssessJson = jsonEncode({
        'RecognitionStatus': 'Success',
        'DisplayText': 'Many words.',
        'NBest': [
          {
            'Confidence': 0.9,
            'Lexical': 'many words',
            'ITN': 'many words',
            'MaskedITN': 'many words',
            'Display': 'Many words.',
            'PronunciationAssessment': {
              'AccuracyScore': 92,
              'FluencyScore': 90,
              'CompletenessScore': 100,
              'PronScore': 93,
            },
            'Words': words,
          },
        ],
      });
      expect(largeAssessJson.length, greaterThan(kAzureIsolateDecodeThreshold));

      final largeAudio = Uint8List.fromList(
        List<int>.generate(24 * 1024, (i) => i & 0xff),
      );
      final largeSynthJson = jsonEncode({
        'audio': base64Encode(largeAudio),
        'wordBoundaries': const [
          {'text': 'hello', 'audioOffset': 10000, 'duration': 20000},
        ],
      });
      expect(largeSynthJson.length, greaterThan(kAzureIsolateDecodeThreshold));

      var assessCount = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'assess') {
              assessCount++;
              return assessCount == 1 ? smallJson : largeAssessJson;
            }
            return largeSynthJson;
          });

      const assessParams = AzurePronunciationAssessmentParams(
        audioPath: '/tmp/x.wav',
        referenceText: 'hello',
        language: 'en-US',
        token: 'tok',
        region: 'eastus',
      );
      await AzureSpeech.instance.assess(assessParams);
      expect(debugAzureIsolateParseCount, 0);

      final largeOutcome = await AzureSpeech.instance.assess(assessParams);
      expect(debugAzureIsolateParseCount, 1);
      expect(largeOutcome.detail.nBest.first.words, hasLength(400));

      final synthOutcome = await AzureSpeech.instance.synthesize(
        const AzureSpeechSynthesisParams(
          text: 'hello',
          language: 'en-US',
          token: 'tok',
          region: 'eastus',
        ),
      );
      expect(debugAzureIsolateParseCount, 2);
      expect(synthOutcome.audioBytes, largeAudio);
      expect(synthOutcome.wordBoundaries.single.text, 'hello');
    },
  );

  test(
    'synthesize accepts binary map WAV payload without base64 or isolate offload',
    () async {
      debugResetAzureIsolateParseCount();
      final largeAudio = Uint8List.fromList(
        List<int>.generate(24 * 1024, (i) => i & 0xff),
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            channel,
            (call) async => <Object?, Object?>{
              'audio': largeAudio,
              'wordBoundaries': <Object?>[
                <Object?, Object?>{
                  'text': 'world',
                  'audioOffset': 100000,
                  'duration': 350000,
                },
              ],
            },
          );

      final outcome = await AzureSpeech.instance.synthesize(
        const AzureSpeechSynthesisParams(
          text: 'world',
          language: 'en-US',
          subscriptionKey: 'sub-key',
          region: 'eastus',
        ),
      );

      expect(debugAzureIsolateParseCount, 0);
      expect(outcome.audioBytes, largeAudio);
      expect(outcome.wordBoundaries, hasLength(1));
      expect(outcome.wordBoundaries.single.text, 'world');
      expect(outcome.wordBoundaries.single.audioOffsetMs, 10);
      expect(outcome.wordBoundaries.single.durationMs, 35);
    },
  );

  test('synthesize accepts raw Uint8List payload', () async {
    final audio = Uint8List.fromList([9, 8, 7, 6]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => audio);

    final outcome = await AzureSpeech.instance.synthesize(
      const AzureSpeechSynthesisParams(
        text: 'raw',
        language: 'en-US',
        token: 'tok',
        region: 'eastus',
      ),
    );

    expect(outcome.audioBytes, audio);
    expect(outcome.wordBoundaries, isEmpty);
  });

  test(
    'method channel timeouts map to AzureSpeechException(timeout)',
    () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            await Future<void>.delayed(const Duration(milliseconds: 200));
            return null;
          });

      final sdk = AzureSpeech(timeout: const Duration(milliseconds: 20));
      await expectLater(
        sdk.assess(
          const AzurePronunciationAssessmentParams(
            audioPath: '/tmp/x.wav',
            referenceText: 'hi',
            language: 'en-US',
            token: 'tok',
            region: 'eastus',
          ),
        ),
        throwsA(
          isA<AzureSpeechException>().having((e) => e.code, 'code', 'timeout'),
        ),
      );
      await expectLater(
        sdk.transcribe(
          const AzureSpeechTranscriptionParams(
            audioPath: '/tmp/x.wav',
            language: 'en-US',
            subscriptionKey: 'key',
            region: 'eastus',
          ),
        ),
        throwsA(
          isA<AzureSpeechException>().having((e) => e.code, 'code', 'timeout'),
        ),
      );
      await expectLater(
        sdk.synthesize(
          const AzureSpeechSynthesisParams(
            text: 'hi',
            language: 'en-US',
            token: 'tok',
            region: 'eastus',
          ),
        ),
        throwsA(
          isA<AzureSpeechException>().having((e) => e.code, 'code', 'timeout'),
        ),
      );
    },
  );
}
