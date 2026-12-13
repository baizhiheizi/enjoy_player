import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/language_descriptor.dart';
import 'package:enjoy_player/features/ai/data/azure_language_mapper.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isValidLanguageTag', () {
    test('rejects null, empty, and denylisted primaries', () {
      expect(isValidLanguageTag(null), false);
      expect(isValidLanguageTag(''), false);
      expect(isValidLanguageTag('   '), false);
      expect(isValidLanguageTag('und'), false);
      expect(isValidLanguageTag('UND'), false);
      expect(isValidLanguageTag('und-US'), false);
      expect(isValidLanguageTag('mul'), false);
      expect(isValidLanguageTag('mis'), false);
      expect(isValidLanguageTag('zxx'), false);
    });

    test('accepts en/zh and unknown real primaries', () {
      expect(isValidLanguageTag('en'), true);
      expect(isValidLanguageTag('zh-CN'), true);
      expect(isValidLanguageTag('ja'), true);
    });
  });

  group('normalizeLanguageAlias', () {
    test('maps kor to ko primary', () {
      expect(normalizeLanguageAlias('kor'), 'ko');
      expect(normalizeLanguageAlias('KOR'), 'ko');
    });
  });

  group('canonicalFocusLanguageTag', () {
    test('maps broad tags to preferred focus tags', () {
      expect(canonicalFocusLanguageTag('ja'), 'ja-JP');
      expect(canonicalFocusLanguageTag('ko'), 'ko-KR');
      expect(canonicalFocusLanguageTag('kor'), 'ko-KR');
      expect(canonicalFocusLanguageTag('es'), 'es-ES');
      expect(canonicalFocusLanguageTag('fr'), 'fr-FR');
    });

    test('preserves regional English and Spanish tags', () {
      expect(canonicalFocusLanguageTag('en-GB'), 'en-GB');
      expect(canonicalFocusLanguageTag('es-MX'), 'es-MX');
    });

    test('falls back to default for unknown', () {
      expect(canonicalFocusLanguageTag(null), kDefaultLearningLanguageTag);
      expect(canonicalFocusLanguageTag('xx'), kDefaultLearningLanguageTag);
    });
  });

  group('canonicalMediaLanguageTag', () {
    test('allows unknown media language', () {
      expect(canonicalMediaLanguageTag('und'), kUnknownMediaLanguageTag);
      expect(canonicalMediaLanguageTag(null), kUnknownMediaLanguageTag);
    });

    test('normalizes ja/ko aliases', () {
      expect(canonicalMediaLanguageTag('ja'), 'ja-JP');
      expect(canonicalMediaLanguageTag('kor'), 'ko-KR');
    });
  });

  group('descriptor derivations', () {
    test('media tags are Unknown followed by the focus tags', () {
      expect(kSupportedMediaLanguageTags, <String>[
        kUnknownMediaLanguageTag,
        ...kSupportedFocusLanguageTags,
      ]);
    });

    test(
      'azure default-by-primary keys are exactly the focus + native primaries',
      () {
        final expectedPrimaries = <String>{
          for (final tag in kSupportedFocusLanguageTags)
            primaryLanguageSubtag(tag),
          for (final tag in kSupportedNativeLanguageTags)
            primaryLanguageSubtag(tag),
        };
        expect(kAzureDefaultLocaleByPrimary.keys.toSet(), expectedPrimaries);
      },
    );

    test(
      'azure broad-tag defaults stay inside their primary and the Azure set',
      () {
        for (final entry in kAzureDefaultLocaleByPrimary.entries) {
          expect(
            primaryLanguageSubtag(entry.value),
            entry.key,
            reason: 'default for ${entry.key} crosses primaries',
          );
          expect(
            kAzurePronunciationAssessmentLocales.contains(entry.value),
            isTrue,
            reason: 'default ${entry.value} is not an assessment locale',
          );
        }
      },
    );

    test('azure assessment locales are exactly the azureAssessment rows', () {
      final azureRows = <String>{
        for (final row in kLanguageDescriptorRows)
          if (row.azureAssessment) row.tag,
      };
      expect(kAzurePronunciationAssessmentLocales, azureRows);
    });

    test(
      'assessment-only rows (argless, no lookup label) stay in the Azure set',
      () {
        final assessmentOnly = <String>{
          for (final row in kLanguageDescriptorRows)
            if (row.lookupLabel == null) row.tag,
        };
        expect(assessmentOnly, isNotEmpty);
        expect(
          kAzurePronunciationAssessmentLocales.containsAll(assessmentOnly),
          isTrue,
          reason: 'an argless row lost its assessment membership',
        );
        expect(
          kSupportedLookupLanguageTags.toSet().containsAll(assessmentOnly),
          isFalse,
        );
      },
    );
  });

  group('matchesLanguageBroad', () {
    test('matches primary subtags across tag shapes', () {
      expect(matchesLanguageBroad('en', 'en-US'), true);
      expect(matchesLanguageBroad('ja-JP', 'ja'), true);
      expect(matchesLanguageBroad('es-ES', 'es-MX'), true);
      expect(matchesLanguageBroad('fr', 'ja'), false);
    });
  });

  group('resolveAzureAssessmentLocale', () {
    test('returns exact supported locales', () {
      expect(resolveAzureAssessmentLocale('en-US'), 'en-US');
      expect(resolveAzureAssessmentLocale('en-GB'), 'en-GB');
      expect(resolveAzureAssessmentLocale('ja-JP'), 'ja-JP');
      expect(resolveAzureAssessmentLocale('ko-KR'), 'ko-KR');
    });

    test('defaults broad tags to documented preferred locale', () {
      expect(resolveAzureAssessmentLocale('ja'), 'ja-JP');
      expect(resolveAzureAssessmentLocale('ko'), 'ko-KR');
    });

    test('returns null for unknown or invalid', () {
      expect(resolveAzureAssessmentLocale('und'), isNull);
      expect(resolveAzureAssessmentLocale(null), isNull);
      expect(resolveAzureAssessmentLocale('xx'), isNull);
    });
  });

  group('resolveAzureAssessmentLocaleForPractice', () {
    test('falls back for und / empty via learning language', () {
      expect(
        resolveAzureAssessmentLocaleForPractice(
          'und',
          learningLanguage: 'ja-JP',
        ),
        'ja-JP',
      );
      expect(
        resolveAzureAssessmentLocaleForPractice('', learningLanguage: 'en-GB'),
        'en-GB',
      );
      expect(
        resolveAzureAssessmentLocaleForPractice(null, learningLanguage: null),
        'en-US',
      );
    });

    test('does not fall back for a real unsupported language', () {
      expect(
        resolveAzureAssessmentLocaleForPractice(
          'xx',
          learningLanguage: 'en-US',
        ),
        isNull,
      );
      expect(
        isAzurePronunciationAssessmentSupportedForPractice(
          'sw',
          learningLanguage: 'en-US',
        ),
        isFalse,
      );
    });

    test('keeps exact supported locales', () {
      expect(
        resolveAzureAssessmentLocaleForPractice(
          'fr-CA',
          learningLanguage: 'en-US',
        ),
        'fr-CA',
      );
    });
  });

  group('mapTranscriptLanguageToAzure', () {
    test('maps a supported ASR catalog language', () {
      expect(mapTranscriptLanguageToAzure('fr-CA'), 'fr-CA');
    });

    test('does not fall back to en-US for unsupported languages', () {
      expect(mapTranscriptLanguageToAzure('und'), isNull);
      expect(mapTranscriptLanguageToAzure('xx'), isNull);
    });
  });

  group('canonicalLookupTag', () {
    test('maps en variants to en-US', () {
      expect(canonicalLookupTag('en'), 'en-US');
      expect(canonicalLookupTag('EN'), 'en-US');
      expect(canonicalLookupTag('en-us'), 'en-US');
      expect(canonicalLookupTag('en-US'), 'en-US');
      expect(canonicalLookupTag('en-GB'), 'en-US');
    });

    test('maps zh variants to zh-CN', () {
      expect(canonicalLookupTag('zh'), 'zh-CN');
      expect(canonicalLookupTag('zh-cn'), 'zh-CN');
      expect(canonicalLookupTag('zh-CN'), 'zh-CN');
      expect(canonicalLookupTag('zh-Hans'), 'zh-CN');
    });

    test('returns null for invalid or unsupported lookup tags', () {
      expect(canonicalLookupTag(null), null);
      expect(canonicalLookupTag('und'), null);
      expect(canonicalLookupTag('fr-FR'), null);
    });

    test('resolves ja / ko native tags and aliases', () {
      expect(canonicalLookupTag('ja'), 'ja-JP');
      expect(canonicalLookupTag('ja-JP'), 'ja-JP');
      expect(canonicalLookupTag('jpn'), 'ja-JP');
      expect(canonicalLookupTag('ko'), 'ko-KR');
      expect(canonicalLookupTag('ko-KR'), 'ko-KR');
      expect(canonicalLookupTag('kor'), 'ko-KR');
    });

    test('resolves native-primary fallback shapes (ar → ar-EG, #1639)', () {
      expect(canonicalLookupTag('ar'), 'ar-EG');
      expect(canonicalLookupTag('ARA'), 'ar-EG');
      expect(canonicalLookupTag('ar-EG'), 'ar-EG');
      expect(canonicalLookupTag('ar-SA'), 'ar-SA');
      expect(canonicalLookupTag('ar-DZ'), 'ar-EG');
    });
  });

  group('workerLanguageBase', () {
    test('strips region script', () {
      expect(workerLanguageBase('en-US'), 'en');
      expect(workerLanguageBase('zh-CN'), 'zh');
      expect(workerLanguageBase('  EN-us  '), 'en');
    });

    test('empty falls back to en', () {
      expect(workerLanguageBase(''), 'en');
      expect(workerLanguageBase('   '), 'en');
    });
  });

  group('allowedNativeTags', () {
    test('excludes learning language from native choices', () {
      expect(allowedNativeTags('en-US'), contains('zh-CN'));
      expect(allowedNativeTags('zh-CN'), contains('en-US'));
      expect(allowedNativeTags('ja-JP'), isNot(contains('ja-JP')));
    });

    test(
      'offers the Arabic, Japanese, and Korean native rows to en-US learners',
      () {
        expect(allowedNativeTags('en-US'), contains('ar-EG'));
        expect(allowedNativeTags('en-US'), contains('ar-SA'));
        expect(allowedNativeTags('en-US'), contains('ja-JP'));
        expect(allowedNativeTags('en-US'), contains('ko-KR'));
        expect(allowedNativeTags('en-US').first, 'zh-CN');
      },
    );
  });

  group('primaryLanguageSubtag', () {
    test('extracts the primary subtag lowercased', () {
      expect(primaryLanguageSubtag('en-US'), 'en');
      expect(primaryLanguageSubtag('zh-CN'), 'zh');
      expect(primaryLanguageSubtag('JA-jp'), 'ja');
    });

    test('accepts both hyphen and underscore separators', () {
      expect(primaryLanguageSubtag('en_US'), 'en');
      expect(primaryLanguageSubtag('zh_CN'), 'zh');
    });

    test('normalizes legacy aliases before splitting', () {
      expect(primaryLanguageSubtag('kor'), 'ko');
      expect(primaryLanguageSubtag('KOR-US'), 'ko');
    });

    test('returns the trimmed string for empty input', () {
      expect(primaryLanguageSubtag(''), '');
      expect(primaryLanguageSubtag('   '), '');
    });
  });

  group('normalizeBcp47Tag', () {
    test('lowercases primary and uppercases region', () {
      expect(normalizeBcp47Tag('en-us'), 'en-US');
      expect(normalizeBcp47Tag('zh-cn'), 'zh-CN');
      expect(normalizeBcp47Tag('ja-jp'), 'ja-JP');
    });

    test('accepts underscore input and normalizes separator', () {
      expect(normalizeBcp47Tag('en_us'), 'en-US');
    });

    test('keeps primary-only tags lowercased', () {
      expect(normalizeBcp47Tag('EN'), 'en');
      expect(normalizeBcp47Tag('Ja'), 'ja');
    });

    test('returns trimmed empty string for empty input', () {
      expect(normalizeBcp47Tag(''), '');
      expect(normalizeBcp47Tag('   '), '');
    });
  });

  group('tagsEqual', () {
    test('matches tags across separator and case shapes', () {
      expect(tagsEqual('en-US', 'en_us'), true);
      expect(tagsEqual('EN-us', 'en-US'), true);
      expect(tagsEqual('zh-CN', 'zh-cn'), true);
    });

    test('rejects different languages', () {
      expect(tagsEqual('en-US', 'zh-CN'), false);
      expect(tagsEqual('en', 'fr'), false);
    });

    test('matches primary-only and regional pairs when primary matches', () {
      expect(tagsEqual('en', 'en-US'), false);
      expect(tagsEqual('en', 'en'), true);
    });
  });

  group('matchSupportedTag', () {
    const supported = ['en-GB', 'en-US', 'ja-JP'];

    test('exact match wins over an earlier primary match', () {
      expect(matchSupportedTag(supported, 'en-US'), 'en-US');
      expect(matchSupportedTag(supported, 'en-us'), 'en-US');
      expect(matchSupportedTag(supported, 'JA-jp'), 'ja-JP');
    });

    test('falls back to the first primary match', () {
      expect(matchSupportedTag(supported, 'en-AU'), 'en-GB');
      expect(matchSupportedTag(supported, 'en'), 'en-GB');
      expect(matchSupportedTag(supported, 'ja'), 'ja-JP');
    });

    test('returns null when neither phase matches', () {
      expect(matchSupportedTag(supported, 'fr-FR'), isNull);
      expect(matchSupportedTag(const [], 'en-US'), isNull);
    });

    test('skip excludes entries from both phases', () {
      expect(
        matchSupportedTag(supported, 'en-US', skip: (tag) => tag == 'en-US'),
        'en-GB',
      );
      expect(
        matchSupportedTag(['und', 'en-US'], 'und', skip: (tag) => tag == 'und'),
        isNull,
      );
    });

    test('exact helper matches only exact tags', () {
      expect(matchSupportedTagExact(supported, 'en-US'), 'en-US');
      expect(matchSupportedTagExact(supported, 'en-AU'), isNull);
      expect(
        matchSupportedTagExact(
          supported,
          'en-US',
          skip: (tag) => tag == 'en-US',
        ),
        isNull,
      );
    });

    test('primary helper matches only by primary subtag', () {
      expect(matchSupportedTagByPrimary(supported, 'en-AU'), 'en-GB');
      expect(matchSupportedTagByPrimary(supported, 'fr-FR'), isNull);
      expect(
        matchSupportedTagByPrimary(
          supported,
          'en-AU',
          skip: (tag) => tag == 'en-GB',
        ),
        'en-US',
      );
    });
  });

  group('displayLocaleFromRawOrDefault', () {
    test('returns default for null and empty input', () {
      expect(displayLocaleFromRawOrDefault(null), kAppDefaultDisplayLocale);
      expect(displayLocaleFromRawOrDefault(''), kAppDefaultDisplayLocale);
      expect(displayLocaleFromRawOrDefault('   '), kAppDefaultDisplayLocale);
    });

    test('matches by language code when region is missing or unsupported', () {
      expect(displayLocaleFromRawOrDefault('en'), const Locale('en', 'US'));
      expect(displayLocaleFromRawOrDefault('EN'), const Locale('en', 'US'));
      expect(displayLocaleFromRawOrDefault('zh'), const Locale('zh', 'CN'));
    });

    test('preserves a supported region when present', () {
      expect(displayLocaleFromRawOrDefault('en-US'), const Locale('en', 'US'));
      expect(displayLocaleFromRawOrDefault('zh-CN'), const Locale('zh', 'CN'));
    });

    test('accepts underscore-separated input', () {
      expect(displayLocaleFromRawOrDefault('en_US'), const Locale('en', 'US'));
    });

    test('resolves the ja/ko/ar display locales (#1642)', () {
      expect(displayLocaleFromRawOrDefault('ja'), const Locale('ja', 'JP'));
      expect(displayLocaleFromRawOrDefault('ja-JP'), const Locale('ja', 'JP'));
      expect(displayLocaleFromRawOrDefault('ko'), const Locale('ko', 'KR'));
      expect(displayLocaleFromRawOrDefault('ko-KR'), const Locale('ko', 'KR'));
      expect(displayLocaleFromRawOrDefault('ar'), const Locale('ar', 'EG'));
      expect(displayLocaleFromRawOrDefault('ar-EG'), const Locale('ar', 'EG'));
      expect(displayLocaleFromRawOrDefault('ar-SA'), const Locale('ar', 'EG'));
      expect(displayLocaleFromRawOrDefault('ar-DZ'), const Locale('ar', 'EG'));
    });

    test('normalizes 639-2 aliases and script subtags', () {
      expect(displayLocaleFromRawOrDefault('jpn'), const Locale('ja', 'JP'));
      expect(displayLocaleFromRawOrDefault('jpn-JP'), const Locale('ja', 'JP'));
      expect(displayLocaleFromRawOrDefault('kor-KR'), const Locale('ko', 'KR'));
      expect(displayLocaleFromRawOrDefault('ara'), const Locale('ar', 'EG'));
      expect(
        displayLocaleFromRawOrDefault('zh-Hans-CN'),
        const Locale('zh', 'CN'),
      );
      expect(
        displayLocaleFromRawOrDefault('zh-Hans'),
        const Locale('zh', 'CN'),
      );
    });
  });

  group('kAppDisplayLocales', () {
    test('derives from the display descriptor rows in table order', () {
      final derived = <String>[
        for (final row in kLanguageDescriptorRows)
          if (row.display) row.tag,
      ];
      expect(kAppDisplayLocales.map(localeToBcp47).toList(), derived);
      expect(kAppDisplayLocales.map(localeToBcp47).toList(), <String>[
        'en-US',
        'zh-CN',
        'ar-EG',
        'ja-JP',
        'ko-KR',
      ]);
    });
  });

  group('resolveDisplayLocaleForDeviceLocales', () {
    test('falls back to the default when nothing matches', () {
      expect(
        resolveDisplayLocaleForDeviceLocales(const []),
        kAppDefaultDisplayLocale,
      );
      expect(
        resolveDisplayLocaleForDeviceLocales(const [Locale('fr', 'FR')]),
        kAppDefaultDisplayLocale,
      );
    });

    test('prefers an exact device match in device order', () {
      expect(
        resolveDisplayLocaleForDeviceLocales(const [
          Locale('ko', 'KR'),
          Locale('en', 'US'),
        ]),
        const Locale('ko', 'KR'),
      );
      expect(
        resolveDisplayLocaleForDeviceLocales(const [
          Locale('fr', 'FR'),
          Locale('ja', 'JP'),
        ]),
        const Locale('ja', 'JP'),
      );
    });

    test('falls back by language (ar-SA device → ar-EG UI)', () {
      expect(
        resolveDisplayLocaleForDeviceLocales(const [Locale('ar', 'SA')]),
        const Locale('ar', 'EG'),
      );
      expect(
        resolveDisplayLocaleForDeviceLocales(const [Locale('en', 'GB')]),
        const Locale('en', 'US'),
      );
      expect(
        resolveDisplayLocaleForDeviceLocales(const [Locale('ja')]),
        const Locale('ja', 'JP'),
      );
    });
  });

  group('resolveSupportedDisplayLocale', () {
    const supported = <Locale>[
      Locale('en', 'US'),
      Locale('zh', 'CN'),
      Locale('ar', 'EG'),
      Locale('ja', 'JP'),
      Locale('ko', 'KR'),
    ];

    test('canonicalizes an exact request', () {
      expect(
        resolveSupportedDisplayLocale(const Locale('ja', 'JP'), supported),
        const Locale('ja', 'JP'),
      );
      expect(
        resolveSupportedDisplayLocale(const Locale('en', 'US'), supported),
        const Locale('en', 'US'),
      );
    });

    test('falls back by language, then to the default', () {
      expect(
        resolveSupportedDisplayLocale(const Locale('ar', 'SA'), supported),
        const Locale('ar', 'EG'),
      );
      expect(
        resolveSupportedDisplayLocale(const Locale('fr', 'FR'), supported),
        kAppDefaultDisplayLocale,
      );
      expect(
        resolveSupportedDisplayLocale(null, supported),
        kAppDefaultDisplayLocale,
      );
    });

    test('returns the bare supported form when only it is listed', () {
      const generated = <Locale>[
        Locale('zh', 'CN'),
        Locale('en'),
        Locale('ja', 'JP'),
        Locale('ar', 'EG'),
      ];
      expect(
        resolveSupportedDisplayLocale(const Locale('en', 'US'), generated),
        const Locale('en'),
      );
      expect(
        resolveSupportedDisplayLocale(const Locale('en', 'GB'), generated),
        const Locale('en'),
      );
      expect(
        resolveSupportedDisplayLocale(const Locale('zh', 'CN'), generated),
        const Locale('zh', 'CN'),
      );
    });

    test('always returns a supported locale', () {
      const partial = <Locale>[Locale('en', 'US'), Locale('ja', 'JP')];
      expect(
        resolveSupportedDisplayLocale(const Locale('fr', 'FR'), partial),
        const Locale('en', 'US'),
      );
      expect(
        resolveSupportedDisplayLocale(const Locale('ja', 'JP'), partial),
        const Locale('ja', 'JP'),
      );
    });
  });

  group('Norwegian Bokmål (nb-NO)', () {
    const bokmalAliases = <String>['no', 'no-NO', 'nb', 'nb-NO', 'nob', 'nor'];

    test('is in the focus, media, and lookup catalogs', () {
      expect(kSupportedFocusLanguageTags, contains('nb-NO'));
      expect(kSupportedMediaLanguageTags, contains('nb-NO'));
      expect(kSupportedLookupLanguageTags, contains('nb-NO'));
      expect(kLookupLanguageLabels, contains('nb-NO'));
    });

    test('macrolanguage and 639-2 aliases canonicalize for focus', () {
      for (final tag in bokmalAliases) {
        expect(
          canonicalFocusLanguageTag(tag),
          'nb-NO',
          reason: 'focus canonicalization for $tag',
        );
      }
    });

    test('macrolanguage and 639-2 aliases canonicalize for media', () {
      for (final tag in bokmalAliases) {
        expect(
          canonicalMediaLanguageTag(tag),
          'nb-NO',
          reason: 'media canonicalization for $tag',
        );
      }
    });

    test('macrolanguage and 639-2 aliases resolve an Azure locale', () {
      for (final tag in bokmalAliases) {
        expect(
          resolveAzureAssessmentLocale(tag),
          'nb-NO',
          reason: 'Azure assessment locale for $tag',
        );
      }
      expect(isAzurePronunciationAssessmentSupportedForPractice('no'), isTrue);
    });

    test('worker base is nb for every alias shape', () {
      for (final tag in bokmalAliases) {
        expect(
          workerLanguageBase(tag),
          'nb',
          reason: 'workerLanguageBase for $tag',
        );
      }
    });

    test('aliases collapse to the nb primary subtag', () {
      for (final tag in bokmalAliases) {
        expect(primaryLanguageSubtag(tag), 'nb', reason: 'primary for $tag');
      }
    });

    test('keeps Nynorsk (nn) unsupported rather than coercing to en-US', () {
      expect(resolveAzureAssessmentLocale('nn'), isNull);
      expect(resolveAzureAssessmentLocale('nn-NO'), isNull);
      expect(canonicalMediaLanguageTag('nn'), 'nn');
      expect(canonicalLookupTag('nb-NO'), isNull);
      expect(kSupportedFocusLanguageTags, isNot(contains('nn-NO')));
    });

    test('is not a native / display language', () {
      expect(kSupportedNativeLanguageTags, isNot(contains('nb-NO')));
      expect(kAppDisplayLocales, isNot(contains(const Locale('nb', 'NO'))));
    });
  });

  group('coerceNativeIfEqualsLearning', () {
    test('returns the first allowed native when input is null', () {
      final coerced = coerceNativeIfEqualsLearning(null, 'en-US');
      expect(kSupportedNativeLanguageTags, contains(coerced));
      expect(coerced, isNot(equals('en-US')));
    });

    test('returns the first allowed native when input equals learning', () {
      final coerced = coerceNativeIfEqualsLearning('en-US', 'en-US');
      expect(coerced, isNot(equals('en-US')));
      expect(kSupportedNativeLanguageTags, contains(coerced));
    });

    test('returns the first allowed native for unsupported input', () {
      final coerced = coerceNativeIfEqualsLearning('xx-YY', 'en-US');
      expect(kSupportedNativeLanguageTags, contains(coerced));
    });

    test(
      'passes through a valid supported native that differs from learning',
      () {
        expect(coerceNativeIfEqualsLearning('zh-CN', 'en-US'), 'zh-CN');
      },
    );

    test('survives bare / foreign-region Arabic via primary fallback', () {
      expect(coerceNativeIfEqualsLearning('ar', 'en-US'), 'ar-EG');
      expect(coerceNativeIfEqualsLearning('ar-DZ', 'en-US'), 'ar-EG');
      expect(coerceNativeIfEqualsLearning('ar-SA', 'en-US'), 'ar-SA');
      expect(coerceNativeIfEqualsLearning('ara', 'en-US'), 'ar-EG');
    });

    test('fallback never returns the learning tag itself', () {
      expect(coerceNativeIfEqualsLearning('en-GB', 'en-US'), 'zh-CN');
      expect(coerceNativeIfEqualsLearning('en', 'en-US'), 'zh-CN');
      expect(coerceNativeIfEqualsLearning('eng', 'en-US'), 'zh-CN');
      expect(coerceNativeIfEqualsLearning('en-AU', 'en-GB'), 'en-US');
      expect(coerceNativeIfEqualsLearning('zh', 'zh-CN'), 'en-US');
      expect(coerceNativeIfEqualsLearning('zh-HK', 'zh-CN'), 'en-US');
    });

    test('survives bare / aliased Japanese and Korean natives', () {
      expect(coerceNativeIfEqualsLearning('ja', 'en-US'), 'ja-JP');
      expect(coerceNativeIfEqualsLearning('jpn', 'en-US'), 'ja-JP');
      expect(coerceNativeIfEqualsLearning('ko', 'en-US'), 'ko-KR');
      expect(coerceNativeIfEqualsLearning('kor', 'en-US'), 'ko-KR');
      expect(coerceNativeIfEqualsLearning('ja-JP', 'ja-JP'), 'en-US');
      expect(coerceNativeIfEqualsLearning('ko-KR', 'ko-KR'), 'en-US');
    });

    test('still coerces primaries outside the native catalog', () {
      expect(coerceNativeIfEqualsLearning('fr', 'en-US'), 'zh-CN');
    });
  });
}
