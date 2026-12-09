import 'package:enjoy_player/features/craft/application/craft_target_locale.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('canonicalCraftTargetLocale', () {
    test('maps every taught language to its Craft regional variant', () {
      expect(canonicalCraftTargetLocale('en'), 'en-US');
      expect(canonicalCraftTargetLocale('ja'), 'ja-JP');
      expect(canonicalCraftTargetLocale('zh'), 'zh-CN');
      expect(canonicalCraftTargetLocale('zh-cn'), 'zh-CN');
      expect(canonicalCraftTargetLocale('ko'), 'ko-KR');
      expect(canonicalCraftTargetLocale('fr'), 'fr-FR');
      expect(canonicalCraftTargetLocale('de'), 'de-DE');
      expect(canonicalCraftTargetLocale('es'), 'es-ES');
      expect(canonicalCraftTargetLocale('pt'), 'pt-BR');
      expect(canonicalCraftTargetLocale('it'), 'it-IT');
      expect(canonicalCraftTargetLocale('ru'), 'ru-RU');
    });

    test('applies the nb/no alias policy to Norwegian', () {
      expect(canonicalCraftTargetLocale('nb'), 'nb-NO');
      expect(canonicalCraftTargetLocale('no'), 'nb-NO');
      expect(canonicalCraftTargetLocale('nb-NO'), 'nb-NO');
    });

    test('keeps a fully-formed regional tag', () {
      expect(canonicalCraftTargetLocale('en-GB'), 'en-GB');
      expect(canonicalCraftTargetLocale('pt-PT'), 'pt-PT');
    });

    test('invents a region for an unknown broad tag', () {
      expect(canonicalCraftTargetLocale('th'), 'th-TH');
    });
  });

  group('craftBaseLanguage', () {
    test('takes the primary subtag lower-cased', () {
      expect(craftBaseLanguage('en-US'), 'en');
      expect(craftBaseLanguage('zh-CN'), 'zh');
      expect(craftBaseLanguage('NB-NO'), 'nb');
      expect(craftBaseLanguage('en'), 'en');
    });
  });
}
