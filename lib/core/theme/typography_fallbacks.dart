/// Font family constants and platform/script fallback stacks.
library;

import 'package:material_ui/material_ui.dart';

/// Bundled multi-weight families declared in `pubspec.yaml` (ADR-0095).
const String kGeistFamily = 'Geist';
const String kGeistMonoFamily = 'GeistMono';
const String kLiterataFamily = 'Literata';
const String kNotoSansFamily = 'NotoSans';
const String kNotoSansArabicFamily = 'NotoSansArabic';
const String kNotoNaskhArabicFamily = 'NotoNaskhArabic';

const List<String> _kCjkSansSc = [
  'PingFang SC',
  'Hiragino Sans GB',
  'Microsoft YaHei UI',
  'Microsoft YaHei',
  'Noto Sans CJK SC',
  'Source Han Sans SC',
];

const List<String> _kCjkSansJp = [
  'Hiragino Sans',
  'Yu Gothic UI',
  'Yu Gothic',
  'Meiryo',
  'Noto Sans CJK JP',
  'Noto Sans JP',
  'Source Han Sans JP',
];

const List<String> _kCjkSansKr = [
  'Apple SD Gothic Neo',
  'Malgun Gothic',
  'Noto Sans CJK KR',
  'Noto Sans KR',
  'Source Han Sans KR',
];

const List<String> _kCjkSerifSc = [
  'Songti SC',
  'Noto Serif CJK SC',
  'Source Han Serif SC',
  'STSong',
];

const List<String> _kCjkSerifJp = [
  'Hiragino Mincho ProN',
  'Hiragino Mincho',
  'YuMincho',
  'Yu Mincho',
  'MS Mincho',
  'MS PMincho',
  'Noto Serif CJK JP',
  'Noto Serif JP',
  'Source Han Serif JP',
];

const List<String> _kCjkSerifKr = [
  'Noto Serif CJK KR',
  'Noto Serif KR',
  'Source Han Serif KR',
  'AppleMyungjo',
];

/// Installed-platform CJK sans faces, in default SC-first preference order.
const List<String> kCjkSansFallbacks = [
  ..._kCjkSansSc,
  ..._kCjkSansJp,
  ..._kCjkSansKr,
];

/// Installed-platform CJK serif faces for display titles (SC-first default).
const List<String> kCjkSerifFallbacks = [
  ..._kCjkSerifSc,
  ..._kCjkSerifJp,
  ..._kCjkSerifKr,
];

const List<String> _kCjkSansJpFirst = [
  ..._kCjkSansJp,
  ..._kCjkSansSc,
  ..._kCjkSansKr,
];

const List<String> _kCjkSansKrFirst = [
  ..._kCjkSansKr,
  ..._kCjkSansSc,
  ..._kCjkSansJp,
];

const List<String> _kCjkSerifJpFirst = [
  ..._kCjkSerifJp,
  ..._kCjkSerifSc,
  ..._kCjkSerifKr,
];

const List<String> _kCjkSerifKrFirst = [
  ..._kCjkSerifKr,
  ..._kCjkSerifSc,
  ..._kCjkSerifJp,
];

/// Arabic sans fallback: the bundled family first, then the platform family.
const List<String> kArabicSansFallbacks = [
  kNotoSansArabicFamily,
  'Noto Sans Arabic',
];

/// Arabic serif fallback for display titles and serif reading.
const List<String> kArabicSerifFallbacks = [
  kNotoNaskhArabicFamily,
  'Noto Naskh Arabic',
];

/// Serif fallback chain for display titles: CJK serif faces, then Arabic.
const List<String> kDisplaySerifFallbacks = [
  ...kCjkSerifFallbacks,
  ...kArabicSerifFallbacks,
];

const List<String> _kDisplaySerifJpFirst = [
  ..._kCjkSerifJpFirst,
  ...kArabicSerifFallbacks,
];

const List<String> _kDisplaySerifKrFirst = [
  ..._kCjkSerifKrFirst,
  ...kArabicSerifFallbacks,
];

const List<String> _kTranscriptSerifFallbacks = [
  ...kCjkSerifFallbacks,
  ...kArabicSerifFallbacks,
];

const List<String> _kTranscriptSansFallbacks = [
  kGeistFamily,
  ...kCjkSansFallbacks,
  ...kArabicSansFallbacks,
];

const Set<String> _kZeroLetterSpacingLanguages = {
  'ar',
  'fa',
  'ur',
  'ps',
  'sd',
  'ug',
  'ckb',
  'he',
};

/// Whether [locale] uses a cursive/RTL script where tracking breaks ligatures.
bool isZeroLetterSpacingLocale(Locale? locale) {
  if (locale == null) return false;
  return _kZeroLetterSpacingLanguages.contains(
    locale.languageCode.toLowerCase(),
  );
}

/// Returns CJK sans fallbacks ordered for [locale] (`ja` JP-first, `ko` KR-first, else SC-first).
List<String> cjkSansFallbacksForLocale(Locale? locale) {
  return switch (locale?.languageCode.toLowerCase()) {
    'ja' => _kCjkSansJpFirst,
    'ko' => _kCjkSansKrFirst,
    _ => kCjkSansFallbacks,
  };
}

/// Returns CJK serif fallbacks ordered for [locale] (`ja` JP-first, `ko` KR-first, else SC-first).
List<String> cjkSerifFallbacksForLocale(Locale? locale) {
  return switch (locale?.languageCode.toLowerCase()) {
    'ja' => _kCjkSerifJpFirst,
    'ko' => _kCjkSerifKrFirst,
    _ => kCjkSerifFallbacks,
  };
}

/// Returns display serif fallbacks ordered for [locale], followed by Arabic faces.
List<String> displaySerifFallbacksForLocale(Locale? locale) {
  return switch (locale?.languageCode.toLowerCase()) {
    'ja' => _kDisplaySerifJpFirst,
    'ko' => _kDisplaySerifKrFirst,
    _ => kDisplaySerifFallbacks,
  };
}

TextStyle withTranscriptScriptFallbacks(
  TextStyle style, {
  required bool serif,
}) {
  return style.copyWith(
    fontFamilyFallback: serif
        ? _kTranscriptSerifFallbacks
        : _kTranscriptSansFallbacks,
  );
}

TextStyle? withUiFontFallbacks(TextStyle? style, {Locale? locale}) =>
    style?.copyWith(
      fontFamilyFallback: [
        ...?style.fontFamilyFallback,
        ...cjkSansFallbacksForLocale(locale),
        ...kArabicSansFallbacks,
      ],
    );

TextStyle buildDisplayTextStyle(
  TextStyle? base, {
  required double size,
  required double height,
  required double letterSpacing,
  Locale? locale,
}) {
  return TextStyle(
    fontFamily: kLiterataFamily,
    fontFamilyFallback: displaySerifFallbacksForLocale(locale),
    fontSize: size,
    fontWeight: FontWeight.w500,
    height: height,
    letterSpacing: isZeroLetterSpacingLocale(locale) ? 0 : letterSpacing,
    color: base?.color,
  );
}
