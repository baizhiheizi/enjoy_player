import 'package:enjoy_player/features/ai/domain/ai_provider.dart';
import 'package:enjoy_player/features/ai/domain/ai_service_config.dart';
import 'package:enjoy_player/features/ai/domain/modality_byok_config.dart';
import 'package:enjoy_player/features/ai/domain/speech_byok_kind.dart';
import 'package:enjoy_player/features/craft/domain/tts_voice_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TtsVoiceCatalog.fromTtsConfig', () {
    test('returns Azure catalog for Enjoy AI and BYOK Azure Speech', () {
      expect(
        TtsVoiceCatalog.fromTtsConfig(
          const AIServiceConfig(provider: AIProvider.enjoy),
        ),
        const TtsVoiceCatalog.azure(),
      );
      expect(
        TtsVoiceCatalog.fromTtsConfig(
          const AIServiceConfig(
            provider: AIProvider.byok,
            speechByok: SpeechByokConfig(
              kind: SpeechByokKind.azureSpeech,
              region: 'eastus',
            ),
          ),
        ),
        const TtsVoiceCatalog.azure(),
      );
    });

    test(
      'returns standard OpenAI catalog for BYOK OpenAI tts-1 / tts-1-hd',
      () {
        for (final model in ['tts-1', 'tts-1-hd', null]) {
          final catalog = TtsVoiceCatalog.fromTtsConfig(
            AIServiceConfig(
              provider: AIProvider.byok,
              speechByok: SpeechByokConfig(
                kind: SpeechByokKind.openAiCompatible,
                baseUrl: 'https://api.openai.com/v1',
                model: model,
              ),
            ),
          );
          expect(catalog, const TtsVoiceCatalog.openAi());
          expect(catalog.isOpenAi, isTrue);
          expect(catalog.includeExtendedOpenAiVoices, isFalse);
          expect(catalog.voicesForLanguage('en'), hasLength(9));
          expect(catalog.voicesForLanguage('nb'), hasLength(9));
          expect(catalog.defaultVoiceForLanguage('en')?.id, 'alloy');
          expect(catalog.preferenceKey('en'), kOpenAiVoicePreferenceKey);
        }
      },
    );

    test('includes extended voices for BYOK OpenAI gpt-4o-mini-tts', () {
      final catalog = TtsVoiceCatalog.fromTtsConfig(
        const AIServiceConfig(
          provider: AIProvider.byok,
          speechByok: SpeechByokConfig(
            kind: SpeechByokKind.openAiCompatible,
            baseUrl: 'https://api.openai.com/v1',
            model: 'gpt-4o-mini-tts',
          ),
        ),
      );
      expect(
        catalog,
        const TtsVoiceCatalog.openAi(includeExtendedOpenAiVoices: true),
      );
      expect(catalog.voicesForLanguage('ja'), hasLength(13));
      expect(catalog.containsVoiceForLanguage('ja', 'marin'), isTrue);
      expect(
        catalog.containsVoiceForLanguage('ja', 'ja-JP-NanamiNeural'),
        isFalse,
      );
    });
  });

  group('ttsVoiceDisplayLabel', () {
    test('resolves Azure, OpenAI, and custom fallback labels', () {
      expect(ttsVoiceDisplayLabel('en-US-JennyNeural'), 'Jenny (US, Female)');
      expect(ttsVoiceDisplayLabel('alloy'), 'Alloy');
      expect(ttsVoiceDisplayLabel('nova'), 'Nova');
      expect(ttsVoiceDisplayLabel('marin'), 'Marin');
      expect(ttsVoiceDisplayLabel('custom-voice'), 'custom-voice');
      expect(ttsVoiceDisplayLabel(''), isNull);
      expect(ttsVoiceDisplayLabel(null), isNull);
    });
  });
}
