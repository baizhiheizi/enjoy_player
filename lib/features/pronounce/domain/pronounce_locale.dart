/// Map app language tags → API `/pronounce` locales.
library;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/language_descriptor.dart';

/// Allowlist — descriptor rows with `pronounce: true`.
///
/// Mirrors the API's `/pronounce` `DEFAULT_VOICES` / `ALLOWED_VOICES`
/// (baizhiheizi/enjoy#1313 added `nb-NO`; the allowlist now lives on the
/// Rails side). The **server must ship first** — a player release ahead of
/// it would send a new locale and get a 400. Today the set is a
/// lookup-catalog subset: lookup rows without pronounce membership are
/// exactly the pin test's documented pending set (issue #1639 / ADR-0114 —
/// Arabic awaits `ar-EG` / `ar-SA` on the server); a row joins the set by
/// flipping its `pronounce` flag and shrinking that pending set together.
final Set<String> kPronounceSupportedLocales = <String>{
  for (final row in kLanguageDescriptorRows)
    if (row.pronounce) row.tag,
};

/// Bare / unknown-region primary → default regional Worker locale.
///
/// Vocabulary items and recordings often store ISO 639-1 primaries (`ja`,
/// `zh`). Never cross into a different primary language. Derived: the first
/// pronounce descriptor row of each primary ([firstTagPerPrimary]).
final Map<String, String> kPronounceDefaultLocaleByPrimary = firstTagPerPrimary(
  kLanguageDescriptorRows.where((row) => row.pronounce),
);

const int kPronounceMaxChars = 200;

/// Resolves [tag] to a Worker pronounce locale, or `null` if unsupported.
///
/// - `en-UK` → `en-GB`
/// - bare / other `en*` (not GB/UK) → `en-US`
/// - exact allowlist match for remaining tags
/// - bare primary (`ja`, `zh`, …) or unknown region → primary default when
///   that default is allowlisted
String? resolvePronounceLocale(String? tag) {
  if (tag == null || tag.trim().isEmpty) return null;
  final normalized = normalizeBcp47Tag(normalizeLanguageAlias(tag.trim()));
  if (normalized.isEmpty) return null;
  if (!isValidLanguageTag(normalized)) return null;

  if (normalized == 'en-UK' || tagsEqual(normalized, 'en-GB')) {
    return 'en-GB';
  }

  for (final supported in kPronounceSupportedLocales) {
    if (tagsEqual(normalized, supported)) return supported;
  }

  final primary = primaryLanguageSubtag(normalized);
  if (primary == 'en') {
    return 'en-US';
  }

  final byPrimary = kPronounceDefaultLocaleByPrimary[primary];
  if (byPrimary != null && kPronounceSupportedLocales.contains(byPrimary)) {
    return byPrimary;
  }
  return null;
}

/// Whether [text] is eligible for a pronounce request (after trim).
bool isPronounceTextEligible(String text) {
  final t = text.trim();
  return t.isNotEmpty && t.length <= kPronounceMaxChars;
}
