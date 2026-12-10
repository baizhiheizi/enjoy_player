import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/language_descriptor.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_locale.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('descriptor derivation', () {
    test('allowlist is exactly the descriptor pronounce rows', () {
      final pronounceRows = <String>{
        for (final row in kLanguageDescriptorRows)
          if (row.pronounce) row.tag,
      };
      expect(kPronounceSupportedLocales, pronounceRows);
    });

    test(
      'allowlist is a lookup-catalog subset; lookup-only rows are documented',
      () {
        expect(
          kSupportedLookupLanguageTags.toSet().containsAll(
            kPronounceSupportedLocales,
          ),
          isTrue,
        );
        final pending = kSupportedLookupLanguageTags
            .where((t) => !kPronounceSupportedLocales.contains(t))
            .toSet();
        expect(
          pending,
          <String>{'ar-EG', 'ar-SA'},
          reason:
              'Arabic native/lookup rows await the Rails /pronounce allowlist '
              '(issue #1639, ADR-0114). Flip pronounce:true only after the '
              'server ships ar-EG/ar-SA voices (ADR-0087 sequencing).',
        );
      },
    );

    test('default-by-primary covers every pronounce primary, within it', () {
      final pronouncePrimaries = <String>{
        for (final row in kLanguageDescriptorRows)
          if (row.pronounce) primaryLanguageSubtag(row.tag),
      };
      expect(kPronounceDefaultLocaleByPrimary.keys.toSet(), pronouncePrimaries);
      for (final entry in kPronounceDefaultLocaleByPrimary.entries) {
        expect(
          primaryLanguageSubtag(entry.value),
          entry.key,
          reason: 'default for ${entry.key} crosses primaries',
        );
        expect(
          kPronounceSupportedLocales.contains(entry.value),
          isTrue,
          reason: 'default ${entry.value} is not allowlisted',
        );
      }
    });
  });

  group('resolvePronounceLocale', () {
    test('maps en-UK to en-GB', () {
      expect(resolvePronounceLocale('en-UK'), 'en-GB');
      expect(resolvePronounceLocale('en-GB'), 'en-GB');
    });

    test('maps other English tags to en-US', () {
      expect(resolvePronounceLocale('en-US'), 'en-US');
      expect(resolvePronounceLocale('en'), 'en-US');
      expect(resolvePronounceLocale('en-AU'), 'en-US');
    });

    test('exact-matches learning/lookup allowlist', () {
      expect(resolvePronounceLocale('zh-CN'), 'zh-CN');
      expect(resolvePronounceLocale('ja-JP'), 'ja-JP');
      expect(resolvePronounceLocale('ko-KR'), 'ko-KR');
      expect(resolvePronounceLocale('es-ES'), 'es-ES');
      expect(resolvePronounceLocale('es-MX'), 'es-MX');
      expect(resolvePronounceLocale('fr-FR'), 'fr-FR');
      expect(resolvePronounceLocale('fr-CA'), 'fr-CA');
      expect(resolvePronounceLocale('de-DE'), 'de-DE');
      expect(resolvePronounceLocale('it-IT'), 'it-IT');
      expect(resolvePronounceLocale('pt-BR'), 'pt-BR');
      expect(resolvePronounceLocale('pt-PT'), 'pt-PT');
      expect(resolvePronounceLocale('ru-RU'), 'ru-RU');
      expect(resolvePronounceLocale('nb-NO'), 'nb-NO');
    });

    test('maps bare primaries to regional defaults', () {
      expect(resolvePronounceLocale('ja'), 'ja-JP');
      expect(resolvePronounceLocale('zh'), 'zh-CN');
      expect(resolvePronounceLocale('ko'), 'ko-KR');
      expect(resolvePronounceLocale('es'), 'es-ES');
      expect(resolvePronounceLocale('fr'), 'fr-FR');
      expect(resolvePronounceLocale('de'), 'de-DE');
      expect(resolvePronounceLocale('it'), 'it-IT');
      expect(resolvePronounceLocale('pt'), 'pt-BR');
      expect(resolvePronounceLocale('ru'), 'ru-RU');
      expect(resolvePronounceLocale('nb'), 'nb-NO');
    });

    test('resolves Norwegian macrolanguage and ISO 639-2 aliases', () {
      expect(resolvePronounceLocale('no'), 'nb-NO');
      expect(resolvePronounceLocale('no-NO'), 'nb-NO');
      expect(resolvePronounceLocale('nob'), 'nb-NO');
      expect(resolvePronounceLocale('nor'), 'nb-NO');
    });

    test('keeps Nynorsk (nn) unsupported', () {
      expect(resolvePronounceLocale('nn'), isNull);
      expect(resolvePronounceLocale('nn-NO'), isNull);
    });

    test('keeps Arabic lookup rows unsupported until the server allowlist', () {
      expect(resolvePronounceLocale('ar-EG'), isNull);
      expect(resolvePronounceLocale('ar-SA'), isNull);
      expect(resolvePronounceLocale('ar'), isNull);
      expect(resolvePronounceLocale('ar-DZ'), isNull);
    });

    test('maps unknown regions of known primaries to defaults', () {
      expect(resolvePronounceLocale('ja-JP'), 'ja-JP');
      expect(resolvePronounceLocale('es-AR'), 'es-ES');
      expect(resolvePronounceLocale('pt-AO'), 'pt-BR');
    });

    test('returns null for unsupported or empty', () {
      expect(resolvePronounceLocale(null), isNull);
      expect(resolvePronounceLocale(''), isNull);
      expect(resolvePronounceLocale('   '), isNull);
      expect(resolvePronounceLocale('ar-SA'), isNull);
      expect(resolvePronounceLocale('und'), isNull);
    });
  });

  group('isPronounceTextEligible', () {
    test('rejects empty and over-length', () {
      expect(isPronounceTextEligible(''), isFalse);
      expect(isPronounceTextEligible('   '), isFalse);
      expect(isPronounceTextEligible('a' * (kPronounceMaxChars + 1)), isFalse);
    });

    test('accepts trimmed text within limit', () {
      expect(isPronounceTextEligible(' hello '), isTrue);
      expect(isPronounceTextEligible('a' * kPronounceMaxChars), isTrue);
    });
  });
}
