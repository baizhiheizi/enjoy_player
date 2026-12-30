import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/theme/app_theme.dart';
import 'package:enjoy_player/core/theme/typography.dart';

const _expectedBundledFamilies = <String, List<String>>{
  kGeistFamily: [
    'assets/fonts/google_fonts/Geist-Regular.ttf',
    'assets/fonts/google_fonts/Geist-Medium.ttf',
    'assets/fonts/google_fonts/Geist-SemiBold.ttf',
  ],
  kGeistMonoFamily: [
    'assets/fonts/google_fonts/GeistMono-Medium.ttf',
    'assets/fonts/google_fonts/GeistMono-SemiBold.ttf',
  ],
  kLiterataFamily: [
    'assets/fonts/google_fonts/Literata-Regular.ttf',
    'assets/fonts/google_fonts/Literata-Medium.ttf',
    'assets/fonts/google_fonts/Literata-SemiBold.ttf',
  ],
  kNotoSansFamily: ['assets/fonts/google_fonts/NotoSans-Regular.ttf'],
  kNotoSansArabicFamily: [
    'assets/fonts/google_fonts/NotoSansArabic-Regular.ttf',
    'assets/fonts/google_fonts/NotoSansArabic-Medium.ttf',
    'assets/fonts/google_fonts/NotoSansArabic-SemiBold.ttf',
  ],
  kNotoNaskhArabicFamily: [
    'assets/fonts/google_fonts/NotoNaskhArabic-Regular.ttf',
    'assets/fonts/google_fonts/NotoNaskhArabic-Medium.ttf',
    'assets/fonts/google_fonts/NotoNaskhArabic-SemiBold.ttf',
  ],
};

Future<Map<String, List<String>>> _readFontManifest() async {
  final raw = await rootBundle.loadString('FontManifest.json');
  final decoded = json.decode(raw) as List<dynamic>;
  return {
    for (final entry in decoded)
      (entry as Map<String, dynamic>)['family'] as String: [
        for (final font in entry['fonts'] as List<dynamic>)
          (font as Map<String, dynamic>)['asset'] as String,
      ],
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every declared bundled font family and asset loads from FontManifest',
    () async {
      final manifest = await _readFontManifest();

      for (final entry in _expectedBundledFamilies.entries) {
        final family = entry.key;
        final assets = entry.value;
        expect(
          manifest,
          contains(family),
          reason: '$family must be declared in pubspec.yaml flutter.fonts',
        );
        expect(
          manifest[family],
          containsAll(assets),
          reason: '$family is missing one or more expected font assets',
        );

        final loader = FontLoader(family);
        for (final asset in assets) {
          final bytes = await rootBundle.load(asset);
          expect(
            bytes.lengthInBytes,
            greaterThan(0),
            reason: '$asset must be bundled and non-empty',
          );
          loader.addFont(Future.value(bytes));
        }
        await loader.load();
      }
    },
  );

  test(
    'theme and transcript typography reference declared bundled families',
    () {
      final families = _expectedBundledFamilies.keys;
      for (final brightness in [Brightness.light, Brightness.dark]) {
        final theme = buildAppTheme(brightness);
        expect(families, contains(theme.textTheme.displaySmall?.fontFamily));
        expect(families, contains(theme.textTheme.bodyMedium?.fontFamily));
        for (final useSerif in [true, false]) {
          final tokens = TranscriptTypographyTokens.build(
            useSerif: useSerif,
            base: theme.textTheme,
            scheme: theme.colorScheme,
          );
          expect(families, contains(tokens.bodyStyle.fontFamily));
          expect(families, contains(tokens.secondaryStyle.fontFamily));
          expect(families, contains(tokens.timestampStyle.fontFamily));
          expect(families, contains(tokens.monoStyle.fontFamily));
          expect(families, contains(tokens.displaySerifStyle.fontFamily));
        }
      }
    },
  );

  test(
    'CJK and Arabic fallbacks remain intact and omit undeclared Noto names',
    () {
      final theme = buildAppTheme(Brightness.light);

      final tokens = TranscriptTypographyTokens.build(
        useSerif: true,
        base: theme.textTheme,
        scheme: theme.colorScheme,
      );

      const undeclared = [
        'NotoSerifKR',
        'NotoSerifSC',
        'NotoSerifJP',
        'NotoSansKR',
        'NotoSansSC',
        'NotoSansJP',
      ];
      for (final name in undeclared) {
        expect(tokens.secondaryStyle.fontFamilyFallback, isNot(contains(name)));
        expect(tokens.bodyStyle.fontFamilyFallback, isNot(contains(name)));
      }
      expect(
        tokens.secondaryStyle.fontFamilyFallback,
        containsAll(kCjkSansFallbacks),
        reason: 'installed-platform CJK faces remain the last resort',
      );
      expect(
        tokens.secondaryStyle.fontFamilyFallback,
        containsAll(kArabicSansFallbacks),
        reason: 'bundled Arabic faces cover ar transcript text',
      );
      expect(
        tokens.bodyStyle.fontFamilyFallback,
        containsAll(kArabicSerifFallbacks),
        reason: 'bundled Arabic serif faces cover ar serif reading',
      );
      expect(
        theme.textTheme.displaySmall?.fontFamilyFallback,
        containsAll(kDisplaySerifFallbacks),
        reason: 'display titles fall back through CJK then Arabic serif faces',
      );
    },
  );

  test(
    'locale-aware typography zeros Arabic tracking and orders CJK fallbacks',
    () {
      final arTheme = buildAppTheme(Brightness.dark, const Locale('ar'));
      expect(arTheme.textTheme.displayLarge?.letterSpacing, 0);
      expect(arTheme.textTheme.displaySmall?.letterSpacing, 0);
      expect(arTheme.textTheme.headlineMedium?.letterSpacing, 0);
      expect(arTheme.textTheme.bodyMedium?.letterSpacing, 0);
      expect(arTheme.textTheme.labelSmall?.letterSpacing, 0);

      final jaTheme = buildAppTheme(Brightness.dark, const Locale('ja'));
      expect(
        jaTheme.textTheme.bodyMedium?.fontFamilyFallback?.first,
        'Hiragino Sans',
      );
      expect(
        jaTheme.textTheme.displaySmall?.fontFamilyFallback?.first,
        'Hiragino Mincho ProN',
      );

      final koTheme = buildAppTheme(Brightness.dark, const Locale('ko'));
      expect(
        koTheme.textTheme.bodyMedium?.fontFamilyFallback?.first,
        'Apple SD Gothic Neo',
      );
      expect(
        koTheme.textTheme.displaySmall?.fontFamilyFallback?.first,
        'Noto Serif CJK KR',
      );

      final zhTheme = buildAppTheme(Brightness.dark, const Locale('zh'));
      expect(
        zhTheme.textTheme.bodyMedium?.fontFamilyFallback?.first,
        'PingFang SC',
      );
    },
  );
}
