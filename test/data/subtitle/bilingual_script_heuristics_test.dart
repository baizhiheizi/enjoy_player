import 'package:enjoy_player/domain/subtitle/bilingual_script_heuristics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('dominantSubtitleScript', () {
    test('classifies pure scripts', () {
      expect(dominantSubtitleScript('Hello world'), SubtitleScriptKind.latin);
      expect(dominantSubtitleScript('你好，世界'), SubtitleScriptKind.han);
      expect(dominantSubtitleScript('こんにちは'), SubtitleScriptKind.japanese);
      expect(dominantSubtitleScript('テスト'), SubtitleScriptKind.japanese);
      expect(dominantSubtitleScript('안녕하세요'), SubtitleScriptKind.hangul);
      expect(dominantSubtitleScript('مرحبا'), SubtitleScriptKind.arabic);
      expect(dominantSubtitleScript('Привет'), SubtitleScriptKind.cyrillic);
    });

    test('classifies extended-block code points', () {
      expect(
        dominantSubtitleScript('\u{3040}\u{31F0}'),
        SubtitleScriptKind.japanese,
      );
      expect(
        dominantSubtitleScript('\u{1100}\u{3131}\u{AC00}'),
        SubtitleScriptKind.hangul,
      );
      expect(
        dominantSubtitleScript('\u{0600}\u{0750}'),
        SubtitleScriptKind.arabic,
      );
      expect(
        dominantSubtitleScript('\u{3400}\u{4E00}\u{20000}'),
        SubtitleScriptKind.han,
      );
    });

    test('counts accented latin letters as latin', () {
      expect(dominantSubtitleScript('café naïve'), SubtitleScriptKind.latin);
      expect(dominantSubtitleScript('Živili'), SubtitleScriptKind.latin);
    });

    test('kana present but latin dominant falls back to latin', () {
      expect(
        dominantSubtitleScript('こんにちは Hello World Foo'),
        SubtitleScriptKind.latin,
      );
    });

    test('mixed han and latin resolves by majority with ties to latin', () {
      expect(dominantSubtitleScript('你好世界你的 Hello'), SubtitleScriptKind.han);
      expect(dominantSubtitleScript('Hello 你好你好多'), SubtitleScriptKind.latin);
      expect(dominantSubtitleScript('你好 Hello'), SubtitleScriptKind.latin);
    });

    test('digits and punctuation alone are other', () {
      expect(dominantSubtitleScript('1234 ...!?'), SubtitleScriptKind.other);
      expect(dominantSubtitleScript(''), SubtitleScriptKind.other);
    });

    test('strips subtitle markup before counting', () {
      expect(
        dominantSubtitleScript('<i>こんにちは</i>'),
        SubtitleScriptKind.japanese,
      );
      expect(dominantSubtitleScript('<b>你好</b>'), SubtitleScriptKind.han);
    });
  });

  group('subtitleScriptsContrast', () {
    test('different scripts contrast', () {
      expect(
        subtitleScriptsContrast(
          SubtitleScriptKind.latin,
          SubtitleScriptKind.han,
        ),
        isTrue,
      );
      expect(
        subtitleScriptsContrast(
          SubtitleScriptKind.japanese,
          SubtitleScriptKind.han,
        ),
        isTrue,
      );
    });

    test('same scripts do not contrast', () {
      expect(
        subtitleScriptsContrast(
          SubtitleScriptKind.latin,
          SubtitleScriptKind.latin,
        ),
        isFalse,
      );
    });

    test('other never contrasts', () {
      for (final kind in SubtitleScriptKind.values) {
        expect(
          subtitleScriptsContrast(SubtitleScriptKind.other, kind),
          isFalse,
          reason: 'other vs ${kind.name}',
        );
        expect(
          subtitleScriptsContrast(kind, SubtitleScriptKind.other),
          isFalse,
          reason: '${kind.name} vs other',
        );
      }
    });
  });

  group('splitCueIntoTwoHalves', () {
    test('returns null for fewer than two non-empty lines', () {
      expect(splitCueIntoTwoHalves('single line'), isNull);
      expect(splitCueIntoTwoHalves('a\n\n \n'), isNull);
      expect(splitCueIntoTwoHalves(''), isNull);
    });

    test('returns both lines for a two-line cue', () {
      expect(splitCueIntoTwoHalves('top\nbottom'), (
        top: 'top',
        bottom: 'bottom',
      ));
    });

    test('drops blank lines before splitting', () {
      expect(splitCueIntoTwoHalves('a\n\n\nb'), (top: 'a', bottom: 'b'));
    });

    test('trims whitespace around each line', () {
      expect(splitCueIntoTwoHalves('  Hello \n 你好  '), (
        top: 'Hello',
        bottom: '你好',
      ));
    });

    test('splits three-line cues at the first contrasting line', () {
      expect(splitCueIntoTwoHalves('Hello\n你好\n再见'), (
        top: 'Hello',
        bottom: '你好\n再见',
      ));
    });

    test('groups leading same-script lines into the top half', () {
      expect(splitCueIntoTwoHalves('Hello\nworld\n你好\n再见'), (
        top: 'Hello\nworld',
        bottom: '你好\n再见',
      ));
    });

    test('falls back to first line over the rest without contrast', () {
      expect(splitCueIntoTwoHalves('Hello\nworld\nagain'), (
        top: 'Hello',
        bottom: 'world\nagain',
      ));
    });

    test('splits only on contrast with the first line', () {
      expect(splitCueIntoTwoHalves('你好\nHello\n你好'), (
        top: '你好',
        bottom: 'Hello\n你好',
      ));
    });
  });

  group('mostCommonSubtitleScript', () {
    test('returns null for empty counts', () {
      expect(mostCommonSubtitleScript(const {}), isNull);
    });

    test('returns null when every count is zero', () {
      expect(
        mostCommonSubtitleScript(const {SubtitleScriptKind.latin: 0}),
        isNull,
      );
    });

    test('returns the highest count', () {
      expect(
        mostCommonSubtitleScript(const {
          SubtitleScriptKind.han: 2,
          SubtitleScriptKind.latin: 1,
        }),
        SubtitleScriptKind.han,
      );
    });

    test('ties keep the first-inserted kind', () {
      expect(
        mostCommonSubtitleScript(const {
          SubtitleScriptKind.latin: 2,
          SubtitleScriptKind.han: 2,
        }),
        SubtitleScriptKind.latin,
      );
      expect(
        mostCommonSubtitleScript(const {
          SubtitleScriptKind.han: 2,
          SubtitleScriptKind.latin: 2,
        }),
        SubtitleScriptKind.han,
      );
    });
  });

  group('subtitleScriptForLanguageHint', () {
    test('returns null for null and unknown hints', () {
      expect(subtitleScriptForLanguageHint(null), isNull);
      expect(subtitleScriptForLanguageHint('xx'), isNull);
    });

    test('maps each supported language to its script', () {
      expect(subtitleScriptForLanguageHint('en'), SubtitleScriptKind.latin);
      expect(subtitleScriptForLanguageHint('fr'), SubtitleScriptKind.latin);
      expect(subtitleScriptForLanguageHint('es'), SubtitleScriptKind.latin);
      expect(subtitleScriptForLanguageHint('de'), SubtitleScriptKind.latin);
      expect(subtitleScriptForLanguageHint('it'), SubtitleScriptKind.latin);
      expect(subtitleScriptForLanguageHint('pt'), SubtitleScriptKind.latin);
      expect(subtitleScriptForLanguageHint('nl'), SubtitleScriptKind.latin);
      expect(subtitleScriptForLanguageHint('sv'), SubtitleScriptKind.latin);
      expect(subtitleScriptForLanguageHint('zh'), SubtitleScriptKind.han);
      expect(subtitleScriptForLanguageHint('ja'), SubtitleScriptKind.japanese);
      expect(subtitleScriptForLanguageHint('ko'), SubtitleScriptKind.hangul);
      expect(subtitleScriptForLanguageHint('ar'), SubtitleScriptKind.arabic);
      expect(subtitleScriptForLanguageHint('ru'), SubtitleScriptKind.cyrillic);
      expect(subtitleScriptForLanguageHint('uk'), SubtitleScriptKind.cyrillic);
    });

    test('normalizes case, whitespace, and region subtags', () {
      expect(
        subtitleScriptForLanguageHint(' EN-US '),
        SubtitleScriptKind.latin,
      );
      expect(subtitleScriptForLanguageHint('zh-CN'), SubtitleScriptKind.han);
      expect(subtitleScriptForLanguageHint('pt_BR'), SubtitleScriptKind.latin);
    });
  });

  group('shouldSwapSubtitleScriptsByHints', () {
    test('returns false when either script is unknown', () {
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: null,
          bottomScript: SubtitleScriptKind.han,
          learningLanguage: 'en',
          nativeLanguage: 'zh',
        ),
        isFalse,
      );
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.latin,
          bottomScript: null,
          learningLanguage: 'en',
          nativeLanguage: 'zh',
        ),
        isFalse,
      );
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: null,
          bottomScript: null,
          learningLanguage: null,
          nativeLanguage: null,
        ),
        isFalse,
      );
    });

    test('keeps the learning language on top and swaps it off the bottom', () {
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.latin,
          bottomScript: SubtitleScriptKind.han,
          learningLanguage: 'en',
          nativeLanguage: null,
        ),
        isFalse,
      );
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.han,
          bottomScript: SubtitleScriptKind.latin,
          learningLanguage: 'en',
          nativeLanguage: null,
        ),
        isTrue,
      );
    });

    test('moves the native language off the top without learning hints', () {
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.han,
          bottomScript: SubtitleScriptKind.latin,
          learningLanguage: null,
          nativeLanguage: 'zh',
        ),
        isTrue,
      );
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.latin,
          bottomScript: SubtitleScriptKind.han,
          learningLanguage: null,
          nativeLanguage: 'zh',
        ),
        isFalse,
      );
    });

    test('learning hints win over conflicting native hints', () {
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.latin,
          bottomScript: SubtitleScriptKind.han,
          learningLanguage: 'fr',
          nativeLanguage: 'zh',
        ),
        isFalse,
      );
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.han,
          bottomScript: SubtitleScriptKind.latin,
          learningLanguage: 'en',
          nativeLanguage: 'zh',
        ),
        isTrue,
      );
    });

    test('unmatched hints fall through to the native check', () {
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.han,
          bottomScript: SubtitleScriptKind.cyrillic,
          learningLanguage: 'en',
          nativeLanguage: 'zh',
        ),
        isTrue,
      );
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.latin,
          bottomScript: SubtitleScriptKind.cyrillic,
          learningLanguage: 'xx',
          nativeLanguage: 'ko',
        ),
        isFalse,
      );
    });

    test('returns false when both halves match the learning script', () {
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.latin,
          bottomScript: SubtitleScriptKind.latin,
          learningLanguage: 'en',
          nativeLanguage: null,
        ),
        isFalse,
      );
    });

    test('returns false when no hint matches either half', () {
      expect(
        shouldSwapSubtitleScriptsByHints(
          topScript: SubtitleScriptKind.latin,
          bottomScript: SubtitleScriptKind.han,
          learningLanguage: 'ko',
          nativeLanguage: 'ru',
        ),
        isFalse,
      );
    });
  });

  group('languageCodeForSubtitleScript', () {
    test('maps scripts to representative language codes', () {
      expect(languageCodeForSubtitleScript(SubtitleScriptKind.latin), 'en');
      expect(languageCodeForSubtitleScript(SubtitleScriptKind.han), 'zh');
      expect(languageCodeForSubtitleScript(SubtitleScriptKind.japanese), 'ja');
      expect(languageCodeForSubtitleScript(SubtitleScriptKind.hangul), 'ko');
      expect(languageCodeForSubtitleScript(SubtitleScriptKind.arabic), 'ar');
      expect(languageCodeForSubtitleScript(SubtitleScriptKind.cyrillic), 'ru');
    });

    test('returns null for other and unknown scripts', () {
      expect(languageCodeForSubtitleScript(SubtitleScriptKind.other), isNull);
      expect(languageCodeForSubtitleScript(null), isNull);
    });
  });
}
