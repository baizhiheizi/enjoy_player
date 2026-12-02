import 'package:enjoy_player/features/ai/domain/openai_tts_voices.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('openAiTtsVoicesForModel', () {
    test('returns the 9 standard voices for tts-1 and tts-1-hd', () {
      for (final model in [null, '', 'tts-1', 'tts-1-hd', 'TTS-1']) {
        final ids = openAiTtsVoicesForModel(model).map((v) => v.id).toList();
        expect(ids, const [
          'alloy',
          'ash',
          'coral',
          'echo',
          'fable',
          'nova',
          'onyx',
          'sage',
          'shimmer',
        ]);
      }
    });

    test('returns all 13 voices for gpt-4o-mini-tts models', () {
      for (final model in [
        'gpt-4o-mini-tts',
        'gpt-4o-mini-tts-2025-12-15',
        'openai/gpt-4o-mini-tts',
        '  GPT-4O-MINI-TTS  ',
      ]) {
        final ids = openAiTtsVoicesForModel(model).map((v) => v.id).toList();
        expect(ids, hasLength(13));
        expect(ids, containsAll(const ['ballad', 'cedar', 'marin', 'verse']));
      }
    });
  });

  group('looksLikeAzureNeuralVoiceId', () {
    test('matches Azure Neural voice ids', () {
      for (final id in [
        'en-US-JennyNeural',
        'zh-CN-XiaoxiaoNeural',
        'zh-CN-henan-YundengNeural',
        'sr-Latn-RS-SophieNeural',
        'es-419-ElenaNeural',
        'zh-CN-Xiaoxiao:DragonHDFlashLatestNeural',
      ]) {
        expect(looksLikeAzureNeuralVoiceId(id), isTrue, reason: id);
      }
    });

    test('does not match OpenAI or custom OpenAI-compatible voice ids', () {
      for (final id in [
        'alloy',
        'nova',
        'marin',
        'af_heart',
        'FunAudioLLM/CosyVoice2-0.5B:alex',
        'my-custom-voice',
      ]) {
        expect(looksLikeAzureNeuralVoiceId(id), isFalse, reason: id);
      }
    });
  });

  group('resolveOpenAiTtsVoice', () {
    test('defaults blank or null voice to alloy', () {
      expect(resolveOpenAiTtsVoice(null), kDefaultOpenAiTtsVoice);
      expect(resolveOpenAiTtsVoice('   '), kDefaultOpenAiTtsVoice);
    });

    test('falls back to alloy when an Azure Neural voice id is passed', () {
      expect(
        resolveOpenAiTtsVoice('en-US-JennyNeural', model: 'tts-1'),
        kDefaultOpenAiTtsVoice,
      );
      expect(
        resolveOpenAiTtsVoice('zh-CN-XiaoxiaoNeural', model: 'gpt-4o-mini-tts'),
        kDefaultOpenAiTtsVoice,
      );
    });

    test('falls back to alloy for gpt-4o-mini-tts-only voices on tts-1*', () {
      for (final voice in ['ballad', 'cedar', 'marin', 'verse']) {
        expect(
          resolveOpenAiTtsVoice(voice, model: 'tts-1'),
          kDefaultOpenAiTtsVoice,
        );
        expect(
          resolveOpenAiTtsVoice(voice, model: 'tts-1-hd'),
          kDefaultOpenAiTtsVoice,
        );
        expect(resolveOpenAiTtsVoice(voice, model: 'gpt-4o-mini-tts'), voice);
      }
    });

    test('normalizes known OpenAI voices and preserves custom voices', () {
      expect(resolveOpenAiTtsVoice('Nova', model: 'tts-1'), 'nova');
      expect(resolveOpenAiTtsVoice('af_heart', model: 'tts-1'), 'af_heart');
      expect(
        resolveOpenAiTtsVoice(
          'FunAudioLLM/CosyVoice2-0.5B:Alex',
          model: 'custom-tts',
        ),
        'FunAudioLLM/CosyVoice2-0.5B:Alex',
      );
    });
  });

  group('resolveAzureTtsVoice', () {
    test('keeps Azure Neural voice ids', () {
      expect(resolveAzureTtsVoice('en-US-JennyNeural'), 'en-US-JennyNeural');
    });

    test('drops OpenAI voice ids and falls back cleanly', () {
      expect(resolveAzureTtsVoice('alloy'), isNull);
      expect(resolveAzureTtsVoice('Nova'), isNull);
      expect(
        resolveAzureTtsVoice('nova', fallbackVoice: 'en-US-GuyNeural'),
        'en-US-GuyNeural',
      );
      expect(resolveAzureTtsVoice('nova', fallbackVoice: 'alloy'), isNull);
    });
  });

  group('openAiTtsVoiceLabel', () {
    test('maps known OpenAI ids to capitalized labels', () {
      expect(openAiTtsVoiceLabel('alloy'), 'Alloy');
      expect(openAiTtsVoiceLabel('NOVA'), 'Nova');
      expect(openAiTtsVoiceLabel('marin'), 'Marin');
      expect(openAiTtsVoiceLabel('en-US-JennyNeural'), isNull);
      expect(openAiTtsVoiceLabel(''), isNull);
      expect(openAiTtsVoiceLabel(null), isNull);
    });
  });
}
