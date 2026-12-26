import 'dart:convert';
import 'dart:io';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

const _displayArbFiles = <String, String>{
  'zh_CN': 'app_zh_CN.arb',
  'ja_JP': 'app_ja_JP.arb',
  'ko_KR': 'app_ko_KR.arb',
  'ar_EG': 'app_ar_EG.arb',
};

const _baseArbFiles = <String, String>{
  'zh_CN': 'app_zh.arb',
  'ja_JP': 'app_ja.arb',
  'ko_KR': 'app_ko.arb',
  'ar_EG': 'app_ar.arb',
};

Map<String, String> _stringsOf(String path) {
  final decoded =
      json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return <String, String>{
    for (final entry in decoded.entries)
      if (!entry.key.startsWith('@')) entry.key: entry.value as String,
  };
}

Set<String> _placeholderNames(String value) => RegExp(
  r'\{([A-Za-z_]\w*)\s*(?:,|\})',
).allMatches(value).map((match) => match.group(1)!).toSet();

void main() {
  final english = _stringsOf('lib/l10n/app_en.arb');

  for (final entry in _displayArbFiles.entries) {
    group('${entry.key} (${entry.value})', () {
      late Map<String, String> strings;

      setUpAll(() {
        strings = _stringsOf('lib/l10n/${entry.value}');
      });

      test('base-locale file mirrors the regioned file', () {
        final base = _stringsOf('lib/l10n/${_baseArbFiles[entry.key]}');
        expect(
          base,
          strings,
          reason:
              'the bare-locale fallback file must carry the same '
              'translations as its regioned file, or gen-l10n falls back '
              'to English for bare-locale users',
        );
      });

      test('declares its @@locale', () {
        final decoded =
            json.decode(File('lib/l10n/${entry.value}').readAsStringSync())
                as Map<String, dynamic>;
        expect(decoded['@@locale'], entry.key);
      });

      test('covers every English string key', () {
        expect(
          strings.keys.toSet(),
          english.keys.toSet(),
          reason:
              '${entry.key} must translate every template key; add the '
              'missing translations instead of letting gen-l10n fall back '
              'to English silently',
        );
      });

      test('preserves every placeholder name', () {
        for (final key in english.keys) {
          final translated = strings[key];
          if (translated == null) continue;
          expect(
            _placeholderNames(translated),
            _placeholderNames(english[key]!),
            reason: 'placeholder parity for $key in ${entry.key}',
          );
        }
      });

      test('leaks no mask tokens and no empty values', () {
        for (final entry2 in strings.entries) {
          expect(
            entry2.value,
            isNot(contains('QZPH')),
            reason: 'unrestored placeholder mask in ${entry2.key}',
          );
          expect(
            entry2.value,
            isNot(contains('QZBRAND')),
            reason: 'unrestored brand mask in ${entry2.key}',
          );
          expect(
            entry2.value.trim(),
            isNotEmpty,
            reason: 'empty translation for ${entry2.key}',
          );
        }
      });
    });
  }

  test('every display locale resolves in AppLocalizations', () {
    for (final locale in kAppDisplayLocales) {
      if (locale.countryCode == null) continue;
      final languageOnly = AppLocalizations.supportedLocales.any(
        (supported) =>
            supported.languageCode == locale.languageCode &&
            supported.countryCode == locale.countryCode,
      );
      final languageFallback = AppLocalizations.supportedLocales.any(
        (supported) =>
            supported.languageCode == locale.languageCode &&
            supported.countryCode == null,
      );
      expect(
        languageOnly || languageFallback,
        isTrue,
        reason: '${localeToBcp47(locale)} has no generated localization',
      );
    }
  });
}
