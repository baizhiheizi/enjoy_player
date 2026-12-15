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

/// Installed-platform CJK sans faces, in preference order.
const List<String> kCjkSansFallbacks = [
  'PingFang SC',
  'Hiragino Sans GB',
  'Microsoft YaHei UI',
  'Microsoft YaHei',
  'Noto Sans CJK SC',
  'Source Han Sans SC',
  'Hiragino Sans',
  'Yu Gothic UI',
  'Yu Gothic',
  'Meiryo',
  'Noto Sans CJK JP',
  'Noto Sans JP',
  'Source Han Sans JP',
  'Apple SD Gothic Neo',
  'Malgun Gothic',
  'Noto Sans CJK KR',
  'Noto Sans KR',
  'Source Han Sans KR',
];

/// Installed-platform CJK serif faces for display titles.
const List<String> kCjkSerifFallbacks = [
  'Songti SC',
  'Noto Serif CJK SC',
  'Source Han Serif SC',
  'STSong',
  'Hiragino Mincho ProN',
  'Hiragino Mincho',
  'YuMincho',
  'Yu Mincho',
  'MS Mincho',
  'MS PMincho',
  'Noto Serif CJK JP',
  'Noto Serif JP',
  'Source Han Serif JP',
  'Noto Serif CJK KR',
  'Noto Serif KR',
  'Source Han Serif KR',
  'AppleMyungjo',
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

/// CJK Noto serif faces addressed by family name for `fontFamilyFallback`.
const List<String> kCjkNotoSerifFallbacks = [
  'NotoSerifKR',
  'NotoSerifSC',
  'NotoSerifJP',
];

/// CJK Noto sans faces addressed by family name for `fontFamilyFallback`.
const List<String> kCjkNotoSansFallbacks = [
  'NotoSansKR',
  'NotoSansSC',
  'NotoSansJP',
];

const List<String> _kTranscriptSerifFallbacks = [
  ...kCjkNotoSerifFallbacks,
  ...kCjkSerifFallbacks,
  ...kArabicSerifFallbacks,
];

const List<String> _kTranscriptSansFallbacks = [
  ...kCjkNotoSansFallbacks,
  kGeistFamily,
  ...kCjkSansFallbacks,
  ...kArabicSansFallbacks,
];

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

TextStyle? withUiFontFallbacks(TextStyle? style) => style?.copyWith(
  fontFamilyFallback: [
    ...?style.fontFamilyFallback,
    ...kCjkSansFallbacks,
    ...kArabicSansFallbacks,
  ],
);

TextStyle buildDisplayTextStyle(
  TextStyle? base, {
  required double size,
  required double height,
  required double letterSpacing,
}) {
  return TextStyle(
    fontFamily: kLiterataFamily,
    fontFamilyFallback: kDisplaySerifFallbacks,
    fontSize: size,
    fontWeight: FontWeight.w500,
    height: height,
    letterSpacing: letterSpacing,
    color: base?.color,
  );
}
