import 'dart:typed_data';

import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/tts_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/tts_request.dart';
import 'package:enjoy_player/features/ai/domain/models/tts_result.dart';
import 'package:enjoy_player/features/craft/data/craft_tts_service_synthesizer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final class _RecordingTtsCapability implements TtsCapability {
  _RecordingTtsCapability(this.result);

  final TtsResult result;
  TtsRequest? lastRequest;

  @override
  Future<TtsResult> synthesize(TtsRequest request) async {
    lastRequest = request;
    return result;
  }
}

void main() {
  group('CraftTtsServiceSynthesizer', () {
    test('maps TtsResult fields to CraftSynthesisResult', () async {
      final ttsCap = _RecordingTtsCapability(
        TtsResult(
          audioBytes: Uint8List.fromList(<int>[0, 1, 2]),
          format: 'riff-16khz-16bit-mono-pcm',
          durationMs: 1234,
          wordBoundaries: <TtsWordBoundary>[
            const TtsWordBoundary(
              text: 'hello',
              audioOffsetMs: 0,
              durationMs: 200,
            ),
            const TtsWordBoundary(
              text: 'world',
              audioOffsetMs: 200,
              durationMs: 250,
            ),
          ],
        ),
      );
      final container = ProviderContainer(
        overrides: [ttsCapabilityProvider.overrideWithValue(ttsCap)],
      );
      addTearDown(container.dispose);

      final result = await CraftTtsServiceSynthesizer(
        container.read(ttsServiceProvider),
      ).synthesize(text: 'hello world', language: 'en', voice: 'en-US-Aria');

      expect(result.audioBytes, equals(<int>[0, 1, 2]));
      expect(result.format, 'riff-16khz-16bit-mono-pcm');
      expect(result.wordBoundaries, hasLength(2));
      expect(result.wordBoundaries[0].text, 'hello');
      expect(result.wordBoundaries[0].audioOffsetMs, 0);
      expect(result.wordBoundaries[0].durationMs, 200);
      expect(result.wordBoundaries[1].text, 'world');
      expect(result.wordBoundaries[1].audioOffsetMs, 200);
      expect(result.wordBoundaries[1].durationMs, 250);

      final sent = ttsCap.lastRequest!;
      expect(sent.text, 'hello world');
      expect(sent.language, 'en');
      expect(sent.voice, 'en-US-Aria');
    });

    test(
      'defaults format to "wav" when TtsService returns null format',
      () async {
        final ttsCap = _RecordingTtsCapability(
          TtsResult(audioBytes: Uint8List.fromList(<int>[9])),
        );
        final container = ProviderContainer(
          overrides: [ttsCapabilityProvider.overrideWithValue(ttsCap)],
        );
        addTearDown(container.dispose);

        final result = await CraftTtsServiceSynthesizer(
          container.read(ttsServiceProvider),
        ).synthesize(text: 'hi', language: 'en');

        expect(result.format, 'wav');
        expect(result.wordBoundaries, isEmpty);
        expect(result.audioBytes, equals(<int>[9]));
      },
    );

    test(
      'returns an empty word-boundary list when none are returned',
      () async {
        final ttsCap = _RecordingTtsCapability(
          TtsResult(audioBytes: Uint8List.fromList(<int>[1]), format: 'wav'),
        );
        final container = ProviderContainer(
          overrides: [ttsCapabilityProvider.overrideWithValue(ttsCap)],
        );
        addTearDown(container.dispose);

        final result = await CraftTtsServiceSynthesizer(
          container.read(ttsServiceProvider),
        ).synthesize(text: '...', language: 'en');

        expect(result.wordBoundaries, isEmpty);
        expect(result.audioBytes, equals(<int>[1]));
      },
    );
  });
}
