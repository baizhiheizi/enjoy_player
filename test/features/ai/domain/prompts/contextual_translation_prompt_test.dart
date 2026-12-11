import 'package:enjoy_player/features/ai/domain/prompts/contextual_translation_prompt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('getContextualTranslationSystemPrompt', () {
    test('returns Chinese prompt for "zh" target', () {
      final p = getContextualTranslationSystemPrompt('zh');
      expect(p, contains('语言学习助手'));
      expect(p, contains('## 翻译'));
    });

    test('returns Chinese prompt for "zh-CN" BCP-47 tag', () {
      final p = getContextualTranslationSystemPrompt('zh-CN');
      expect(p, contains('语言学习助手'));
    });

    test('returns Chinese prompt for "zh-Hans" (lowercased)', () {
      final p = getContextualTranslationSystemPrompt('zh-Hans');
      expect(p, contains('语言学习助手'));
    });

    test('returns English prompt with target directive for non-en/zh tags', () {
      final fr = getContextualTranslationSystemPrompt('fr');
      expect(fr, contains('expert language learning assistant'));
      expect(fr, contains('## Translation'));
      expect(fr, contains('Target language: French (fr).'));

      for (final entry in <String, String>{
        'ja': 'Japanese (ja)',
        'ja-JP': 'Japanese (ja)',
        'ko': 'Korean (ko)',
        'ko-KR': 'Korean (ko)',
        'ar': 'Arabic (ar)',
        'ar-EG': 'Arabic (ar)',
      }.entries) {
        final prompt = getContextualTranslationSystemPrompt(entry.key);
        expect(prompt, contains('Target language: ${entry.value}.'));
        expect(
          prompt,
          contains('Write the translation and all explanations in'),
        );
      }
    });

    test('returns clean English prompt for "en"', () {
      final p = getContextualTranslationSystemPrompt('en-US');
      expect(p, contains('expert language learning assistant'));
      expect(p, isNot(contains('Target language:')));
    });

    test('returns clean Chinese prompt for "zh"', () {
      final p = getContextualTranslationSystemPrompt('zh-CN');
      expect(p, contains('语言学习助手'));
      expect(p, isNot(contains('Target language:')));
    });
  });

  group('buildContextualTranslationUserPrompt', () {
    test('formats with context when provided', () {
      final p = buildContextualTranslationUserPrompt(
        text: 'bonjour',
        context: 'un matin à Paris',
      );
      expect(p, 'Context: un matin à Paris\n\nText to translate: bonjour');
    });

    test('trims trailing/leading whitespace in context', () {
      final p = buildContextualTranslationUserPrompt(
        text: 'merci',
        context: '   thank you scene   ',
      );
      expect(p, 'Context: thank you scene\n\nText to translate: merci');
    });

    test('omits context line when context is null', () {
      final p = buildContextualTranslationUserPrompt(text: 'hola');
      expect(p, 'Text to translate: hola');
    });

    test('omits context line when context is empty', () {
      final p = buildContextualTranslationUserPrompt(text: 'hola', context: '');
      expect(p, 'Text to translate: hola');
    });

    test('omits context line when context is whitespace-only', () {
      final p = buildContextualTranslationUserPrompt(
        text: 'hola',
        context: '   \n  ',
      );
      expect(p, 'Text to translate: hola');
    });
  });
}
