/// Supported learning / native / media language tags (pure Dart).
///
/// Every per-language collection derives from the ONE descriptor table in
/// [`language_descriptor.dart`](language_descriptor.dart) (issue #794,
/// ADR-0090). Flutter `Locale` display helpers live in
/// `lib/core/application/app_language_catalog_display.dart` and are
/// re-exported with this library from
/// `lib/core/application/app_language_catalog.dart`.
library;

import 'package:enjoy_player/domain/app_language_catalog_data.dart';
import 'package:enjoy_player/domain/language_descriptor.dart';

export 'package:enjoy_player/domain/app_language_catalog_data.dart';
export 'package:enjoy_player/domain/language_descriptor.dart'
    show kLanguageTagAliases, normalizeLanguageAlias, primaryLanguageSubtag;

/// Sorts [tags] with the user's learning language first (primary-subtag
/// match), then alphabetical by primary subtag, then by region subtag.
/// Stable for ties; returns a new list (input is not mutated).
List<String> sortLookupLanguages(
  List<String> tags, {
  required String learningTag,
}) {
  final learnPrimary = primaryLanguageSubtag(normalizeBcp47Tag(learningTag));
  final indexed = List<MapEntry<String, int>>.generate(tags.length, (i) {
    return MapEntry<String, int>(tags[i], i);
  });
  indexed.sort((a, b) {
    final aTag = normalizeBcp47Tag(a.key);
    final bTag = normalizeBcp47Tag(b.key);
    final aPrimary = primaryLanguageSubtag(aTag);
    final bPrimary = primaryLanguageSubtag(bTag);
    final aIsLearn = aPrimary == learnPrimary;
    final bIsLearn = bPrimary == learnPrimary;
    if (aIsLearn != bIsLearn) return aIsLearn ? -1 : 1;
    final byPrimary = aPrimary.compareTo(bPrimary);
    if (byPrimary != 0) return byPrimary;
    final aParts = aTag.split('-');
    final bParts = bTag.split('-');
    final aRegion = aParts.length >= 2 ? aParts[1] : '';
    final bRegion = bParts.length >= 2 ? bParts[1] : '';
    final byRegion = aRegion.compareTo(bRegion);
    if (byRegion != 0) return byRegion;
    return a.value.compareTo(b.value);
  });
  return indexed.map((e) => e.key).toList(growable: false);
}

/// True when [tag] has a non-empty primary subtag not in [kInvalidLanguageTags].
bool isValidLanguageTag(String? tag) {
  if (tag == null) return false;
  final trimmed = tag.trim();
  if (trimmed.isEmpty) return false;
  final primary = primaryLanguageSubtag(trimmed);
  if (primary.isEmpty) return false;
  return !kInvalidLanguageTags.contains(primary);
}

/// First entry in [supported] exactly equal to [normalized] per [tagsEqual],
/// or `null` when none matches. Entries for which [skip] returns true are
/// excluded.
String? matchSupportedTagExact(
  Iterable<String> supported,
  String normalized, {
  bool Function(String)? skip,
}) {
  for (final candidate in supported) {
    if (skip?.call(candidate) ?? false) continue;
    if (tagsEqual(normalized, candidate)) return candidate;
  }
  return null;
}

/// First entry in [supported] sharing [normalized]'s primary subtag, or
/// `null` when none matches. Entries for which [skip] returns true are
/// excluded.
String? matchSupportedTagByPrimary(
  Iterable<String> supported,
  String normalized, {
  bool Function(String)? skip,
}) {
  final primary = primaryLanguageSubtag(normalized);
  for (final candidate in supported) {
    if (skip?.call(candidate) ?? false) continue;
    if (primaryLanguageSubtag(candidate) == primary) return candidate;
  }
  return null;
}

/// Entry in [supported] matching [normalized]: an exact [tagsEqual] match
/// wins over a primary-subtag match; the first match in iteration order wins
/// within each phase. Returns `null` when neither phase matches. Entries for
/// which [skip] returns true are excluded from both phases.
String? matchSupportedTag(
  Iterable<String> supported,
  String normalized, {
  bool Function(String)? skip,
}) {
  final candidates = supported is List<String>
      ? supported
      : supported.toList(growable: false);
  return matchSupportedTagExact(candidates, normalized, skip: skip) ??
      matchSupportedTagByPrimary(candidates, normalized, skip: skip);
}

/// Maps a tag to a supported native tag, or `null` if unknown/invalid.
String? canonicalLookupTag(String? tag) {
  if (!isValidLanguageTag(tag)) return null;
  final trimmed = normalizeLanguageAlias(tag!.trim());
  final primary = primaryLanguageSubtag(trimmed);
  if (primary == 'en') return 'en-US';
  if (primary == 'zh') return 'zh-CN';
  final n = normalizeBcp47Tag(trimmed);
  return matchSupportedTag(kSupportedNativeLanguageTags, n);
}

/// Maps [tag] to a supported focus learning tag, or [kDefaultLearningLanguageTag].
String canonicalFocusLanguageTag(String? tag) {
  if (tag == null || tag.trim().isEmpty) return kDefaultLearningLanguageTag;
  final normalized = normalizeBcp47Tag(normalizeLanguageAlias(tag.trim()));
  return matchSupportedTag(kSupportedFocusLanguageTags, normalized) ??
      kDefaultLearningLanguageTag;
}

/// Maps [tag] to a supported media content tag, or [kUnknownMediaLanguageTag].
String canonicalMediaLanguageTag(String? tag) {
  if (tag == null || tag.trim().isEmpty) return kUnknownMediaLanguageTag;
  final trimmed = tag.trim();
  if (tagsEqual(trimmed, kUnknownMediaLanguageTag)) {
    return kUnknownMediaLanguageTag;
  }
  final normalized = normalizeBcp47Tag(normalizeLanguageAlias(trimmed));
  final matched = matchSupportedTag(
    kSupportedMediaLanguageTags,
    normalized,
    skip: (supported) => supported == kUnknownMediaLanguageTag,
  );
  if (matched != null) return matched;
  if (isValidLanguageTag(normalized)) return normalized;
  return kUnknownMediaLanguageTag;
}

/// True when [a] and [b] refer to the same language (broad or exact BCP-47 match).
bool matchesLanguageBroad(String? a, String? b) {
  if (a == null || b == null) return false;
  if (tagsEqual(a, b)) return true;
  return primaryLanguageSubtag(a) == primaryLanguageSubtag(b);
}

/// Resolves [tag] to an Azure pronunciation assessment locale, or `null` if unsupported.
String? resolveAzureAssessmentLocale(String? tag) {
  if (tag == null || tag.trim().isEmpty) return null;
  if (!isValidLanguageTag(tag)) return null;

  final normalized = normalizeBcp47Tag(normalizeLanguageAlias(tag.trim()));
  if (kAzurePronunciationAssessmentLocales.contains(normalized)) {
    return normalized;
  }

  final lower = normalized.toLowerCase();
  for (final locale in kAzurePronunciationAssessmentLocales) {
    if (locale.toLowerCase() == lower) return locale;
  }

  final primary = primaryLanguageSubtag(normalized);
  for (final locale in kAzurePronunciationAssessmentLocales) {
    if (primaryLanguageSubtag(locale) == primary) {
      if (normalizeBcp47Tag(normalized) == normalizeBcp47Tag(locale)) {
        return locale;
      }
    }
  }

  final defaultLocale = kAzureDefaultLocaleByPrimary[primary];
  if (defaultLocale != null &&
      kAzurePronunciationAssessmentLocales.contains(defaultLocale)) {
    return defaultLocale;
  }

  return null;
}

/// True for empty / denylisted media tags (`und`, `mul`, …).
bool isUnknownMediaLanguageTag(String? tag) {
  if (tag == null) return true;
  final trimmed = tag.trim();
  if (trimmed.isEmpty) return true;
  final primary = primaryLanguageSubtag(normalizeLanguageAlias(trimmed));
  return primary.isEmpty || kInvalidLanguageTags.contains(primary);
}

/// Azure locale for shadow-reading assessment.
String? resolveAzureAssessmentLocaleForPractice(
  String? mediaOrRecordingLanguage, {
  String? learningLanguage,
}) {
  final direct = resolveAzureAssessmentLocale(mediaOrRecordingLanguage);
  if (direct != null) return direct;
  if (!isUnknownMediaLanguageTag(mediaOrRecordingLanguage)) return null;
  final fromLearning = resolveAzureAssessmentLocale(learningLanguage);
  if (fromLearning != null) return fromLearning;
  return resolveAzureAssessmentLocale(kDefaultLearningLanguageTag);
}

bool isAzurePronunciationAssessmentSupportedForPractice(
  String? mediaOrRecordingLanguage, {
  String? learningLanguage,
}) =>
    resolveAzureAssessmentLocaleForPractice(
      mediaOrRecordingLanguage,
      learningLanguage: learningLanguage,
    ) !=
    null;

/// Worker / web short language code: first subtag lowercased (`en-US` → `en`).
String workerLanguageBase(String tag) {
  final t = normalizeLanguageAlias(tag.trim());
  if (t.isEmpty) return 'en';
  return splitLanguageTag(t).first.toLowerCase();
}

String normalizeBcp47Tag(String tag) {
  final t = normalizeLanguageAlias(tag.trim());
  if (t.isEmpty) return t;
  final parts = splitLanguageTag(t);
  if (parts.length >= 2) {
    return '${parts[0].toLowerCase()}-${parts[1].toUpperCase()}';
  }
  return parts[0].toLowerCase();
}

bool tagsEqual(String a, String b) =>
    normalizeBcp47Tag(a) == normalizeBcp47Tag(b);

/// Native choices for the current learning language (native must ≠ learning).
List<String> allowedNativeTags(String learningTag) {
  final learn = normalizeBcp47Tag(learningTag);
  return kSupportedNativeLanguageTags
      .where((n) => !tagsEqual(n, learn))
      .toList(growable: false);
}

/// If [native] is null, empty, or equals [learning], pick a valid default.
String coerceNativeIfEqualsLearning(String? native, String learning) {
  final learn = normalizeBcp47Tag(learning);
  if (native == null || native.trim().isEmpty) {
    return _firstAllowedOrDefault(learn);
  }
  final n = normalizeBcp47Tag(native);
  if (tagsEqual(n, learn)) {
    return _firstAllowedOrDefault(learn);
  }
  if (!kSupportedNativeLanguageTags.any((t) => tagsEqual(t, n))) {
    final primaryMatch = matchSupportedTagByPrimary(
      kSupportedNativeLanguageTags,
      n,
      skip: (t) => tagsEqual(t, learn),
    );
    if (primaryMatch != null) return primaryMatch;
    return _firstAllowedOrDefault(learn);
  }
  return kSupportedNativeLanguageTags.firstWhere((t) => tagsEqual(t, n));
}

String _firstAllowedOrDefault(String normalizedLearning) {
  final allowed = allowedNativeTags(normalizedLearning);
  if (allowed.isNotEmpty) return allowed.first;
  return kDefaultNativeLanguageTag;
}
