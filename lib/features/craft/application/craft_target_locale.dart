/// Target-locale normalization for the Craft 2.0 workbench.
library;

import 'package:enjoy_player/core/application/app_language_catalog.dart';

/// Base (primary) language subtag used as the per-language Craft preference
/// key (`en-US` → `en`).
String craftBaseLanguage(String tag) => tag.split('-').first.toLowerCase();

/// Canonical Craft target locale for a raw language tag.
///
/// Craft teaches one regional variant per language; an unknown-but-valid tag
/// falls back to its own primary subtag upper-cased as the region.
String canonicalCraftTargetLocale(String raw) {
  final tag = canonicalMediaLanguageTag(raw);
  return switch (tag) {
    'en' => 'en-US',
    'ja' => 'ja-JP',
    'zh' || 'zh-cn' => 'zh-CN',
    'ko' => 'ko-KR',
    'fr' => 'fr-FR',
    'de' => 'de-DE',
    'es' => 'es-ES',
    'pt' => 'pt-BR',
    'it' => 'it-IT',
    'ru' => 'ru-RU',
    'nb' || 'no' => 'nb-NO',
    _ => tag.contains('-') ? tag : '$tag-${tag.toUpperCase()}',
  };
}
