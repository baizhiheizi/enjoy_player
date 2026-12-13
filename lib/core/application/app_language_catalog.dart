/// Supported display / learning / native / media language tags.
///
/// Every per-language collection below derives from the ONE descriptor table
/// in [`language_descriptor.dart`](language_descriptor.dart) (issue #794,
/// ADR-0090) — the public names, shapes, order, and contents are unchanged;
/// only their definitions went from hand-maintained parallel literals to
/// derivations. Shared tag parsing and the `kLanguageTagAliases` policy map
/// (ADR-0087 macrolanguage policy) live next to the rows in
/// [`language_descriptor.dart`](language_descriptor.dart) and are re-exported
/// below, so this file adds no per-language literals of its own.
library;

import 'package:enjoy_player/core/application/language_descriptor.dart';
import 'package:material_ui/material_ui.dart';

export 'package:enjoy_player/core/application/language_descriptor.dart'
    show kLanguageTagAliases, normalizeLanguageAlias, primaryLanguageSubtag;

/// Default UI locale when none is stored and not overridden by profile.
const Locale kAppDefaultDisplayLocale = Locale('zh', 'CN');

/// Selectable app UI locales (Material [Locale] → BCP-47 via [localeToBcp47])
/// — descriptor rows carrying `display: true`, in table order (ADR-0090,
/// ADR-0115). Deriving (not restating) keeps the picker, the `.arb` files'
/// `@@locale`s, and the descriptor table from drifting apart.
final List<Locale> kAppDisplayLocales = <Locale>[
  for (final row in kLanguageDescriptorRows)
    if (row.display) _localeForBcp47Tag(row.tag),
];

/// Parses a canonical `xx` / `xx-YY` descriptor tag into a [Locale].
/// Script/variant subtags never appear on display rows today; the primary
/// and region subtags are the whole contract.
Locale _localeForBcp47Tag(String tag) {
  final parts = splitLanguageTag(tag);
  return parts.length >= 2
      ? Locale(parts[0].toLowerCase(), parts[1].toUpperCase())
      : Locale(parts[0].toLowerCase());
}

const String kDefaultLearningLanguageTag = 'en-US';

const String kDefaultNativeLanguageTag = 'zh-CN';

const String kUnknownMediaLanguageTag = 'und';

/// Profile "native" choices — descriptor rows with `native: true` (table order).
final List<String> kSupportedNativeLanguageTags = _tagsWhere(
  (row) => row.native,
);

/// Focus learning languages selectable in settings/profile (first wave) —
/// descriptor rows with `focus: true` (table order).
final List<String> kSupportedFocusLanguageTags = _tagsWhere((row) => row.focus);

/// Media content language choices (includes Unknown).
final List<String> kSupportedMediaLanguageTags = <String>[
  kUnknownMediaLanguageTag,
  ...kSupportedFocusLanguageTags,
];

/// Azure Speech pronunciation assessment locales (Microsoft
/// language-support table) — descriptor rows with `azureAssessment: true`.
final Set<String> kAzurePronunciationAssessmentLocales = <String>{
  for (final row in kLanguageDescriptorRows)
    if (row.azureAssessment) row.tag,
};

/// Preferred Azure locale when a broad tag has multiple regional options:
/// the first focus-or-native descriptor row of each primary subtag
/// ([firstTagPerPrimary]). The app resolves broad tags only for primaries it
/// already teaches or uses as a native language; other Azure-only primaries
/// (de, it, pt, ru, …) deliberately resolve `null` until they join a catalog.
final Map<String, String> kAzureDefaultLocaleByPrimary = firstTagPerPrimary(
  kLanguageDescriptorRows.where((row) => row.focus || row.native),
);

/// ISO 639 / BCP-47 language subtags that must not be used for lookup or worker calls.
const Set<String> kInvalidLanguageTags = <String>{
  '',
  'und',
  'mul',
  'mis',
  'zxx',
};

/// Short UI labels for [kSupportedLookupLanguageTags] (lookup sheet pills /
/// picker) — each lookup descriptor row's endonym [LanguageDescriptorRow.lookupLabel].
final Map<String, String> kLookupLanguageLabels = <String, String>{
  for (final row in kLanguageDescriptorRows)
    if (row.lookupLabel case final label?) row.tag: label,
};

/// Lookup-sheet source / target catalog (separate from profile / focus / media
/// lists so widening the lookup picker does not regress profile / settings UI).
///
/// First-wave tags cover the top languages requested by Enjoy Player users as
/// of 2026-07-08 and overlap with the Azure pronunciation-assessment locale
/// table where relevant. Derived: the descriptor rows carrying a lookup label,
/// in table order — "every lookup tag has a label" holds by construction.
final List<String> kSupportedLookupLanguageTags = _tagsWhere(
  (row) => row.isLookupRow,
);

/// Descriptor rows (in table order) whose [test] passes, as their tags.
List<String> _tagsWhere(bool Function(LanguageDescriptorRow row) test) =>
    <String>[
      for (final row in kLanguageDescriptorRows)
        if (test(row)) row.tag,
    ];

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
///
/// Beyond the `en` / `zh` short-circuits, a native-primary fallback resolves
/// bare or foreign-region shapes of native languages (`ar` / `ar-DZ` →
/// `ar-EG`) — a profile synced with a primary-only tag must survive instead
/// of coercing to the default native (issue #1639).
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

/// True for empty / denylisted media tags (`und`, `mul`, …) — not a real
/// spoken language choice, just "unknown content language".
bool isUnknownMediaLanguageTag(String? tag) {
  if (tag == null) return true;
  final trimmed = tag.trim();
  if (trimmed.isEmpty) return true;
  final primary = primaryLanguageSubtag(normalizeLanguageAlias(trimmed));
  return primary.isEmpty || kInvalidLanguageTags.contains(primary);
}

/// Azure locale for shadow-reading assessment.
///
/// Unknown media tags (`und` / empty — common for YouTube imports) fall back to
/// [learningLanguage] then [kDefaultLearningLanguageTag]. Real unsupported
/// languages still return `null` (no silent `en-US` coercion).
///
/// Restores pre-[33dace5] practice behavior for unknown media language without
/// reopening the unsupported-language loophole.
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
///
/// A stored tag outside the native catalog gets one second chance: a
/// primary-subtag match against the native rows (`ar` / `ar-DZ` → `ar-EG`,
/// issue #1639) — server-synced profiles often store bare primaries. The
/// fallback **never returns [learning] itself** (a synced `en-GB` with
/// learning `en-US` falls through to the default, not to `en-US`): the
/// result must stay a native tag different from the learning language.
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

String localeToBcp47(Locale locale) => locale.toLanguageTag();

/// The (language, region) a raw stored tag asks for: alias-normalized
/// (`jpn-JP` → `ja`, `ara` → `ar`), script subtags dropped (`zh-Hans-CN`
/// asks for `zh-CN`).
({String language, String? region}) _displayCandidateParts(String raw) {
  final parts = splitLanguageTag(normalizeLanguageAlias(raw.trim()));
  final language = parts.first.toLowerCase();
  String? region;
  if (parts.length >= 2) {
    final second = parts[1];
    final rest = parts.skip(2);
    region = _isScriptSubtag(second)
        ? (rest.isEmpty ? null : rest.first.toUpperCase())
        : second.toUpperCase();
    if (region != null && !_isRegionSubtag(region)) region = null;
  }
  return (language: language, region: region);
}

bool _isScriptSubtag(String part) =>
    part.length == 4 && part.codeUnits.every((unit) => _isAsciiAlpha(unit));

bool _isRegionSubtag(String part) =>
    part.length == 2 && part.codeUnits.every((unit) => _isAsciiAlpha(unit));

bool _isAsciiAlpha(int unit) =>
    (unit >= 0x41 && unit <= 0x5A) || (unit >= 0x61 && unit <= 0x7A);

/// Maps [raw] to a supported display locale, or [kAppDefaultDisplayLocale].
///
/// Exact language+region wins, then the first display locale sharing the
/// language (`ar-SA` / `ar` → `ar-EG`, `zh-TW` → `zh-CN`).
Locale displayLocaleFromRawOrDefault(String? raw) {
  if (raw == null || raw.trim().isEmpty) return kAppDefaultDisplayLocale;
  final candidate = _displayCandidateParts(raw);
  for (final loc in kAppDisplayLocales) {
    if (loc.languageCode == candidate.language &&
        (loc.countryCode ?? '') == (candidate.region ?? '')) {
      return loc;
    }
  }
  for (final loc in kAppDisplayLocales) {
    if (loc.languageCode == candidate.language) return loc;
  }
  return kAppDefaultDisplayLocale;
}

/// The display locale a fresh install should start in, given the device's
/// ordered locales ([PlatformDispatcher.locales]): the first device locale
/// with an exact display match, else the first sharing a language with a
/// display locale (`ar-SA` device → `ar-EG` UI), else
/// [kAppDefaultDisplayLocale]. A caller with no stored/profile locale
/// resolves through here so a ja/ko/ar device gets its own language on
/// first run instead of falling through to the default (ADR-0115).
Locale resolveDisplayLocaleForDeviceLocales(Iterable<Locale> deviceLocales) {
  final devices = deviceLocales
      .map(
        (locale) => _displayCandidateParts(
          locale.countryCode == null
              ? locale.languageCode
              : '${locale.languageCode}-${locale.countryCode}',
        ),
      )
      .toList(growable: false);
  for (final device in devices) {
    for (final loc in kAppDisplayLocales) {
      if (loc.languageCode == device.language &&
          (loc.countryCode ?? '') == (device.region ?? '')) {
        return loc;
      }
    }
  }
  for (final device in devices) {
    for (final loc in kAppDisplayLocales) {
      if (loc.languageCode == device.language) return loc;
    }
  }
  return kAppDefaultDisplayLocale;
}

/// `MaterialApp.localeResolutionCallback`: canonicalizes the requested
/// locale (explicit app locale when set, else the device's top locale)
/// onto [kAppDisplayLocales] — exact language+region, then language
/// (`ar-SA` → `ar-EG`), then [kAppDefaultDisplayLocale], then the first
/// supported locale. The result is always a member of
/// [supportedLocales], as the framework contract requires: when the
/// generated list carries a bare language (`en`) instead of the canonical
/// regioned display locale (`en-US`), the bare form is returned.
Locale resolveSupportedDisplayLocale(
  Locale? deviceLocale,
  Iterable<Locale> supportedLocales,
) {
  final supported = supportedLocales.toList(growable: false);
  if (supported.isEmpty) return kAppDefaultDisplayLocale;
  Locale? supportedFormOf(Locale display) {
    if (supported.contains(display)) return display;
    final bare = Locale(display.languageCode);
    return supported.contains(bare) ? bare : null;
  }

  final candidates = <Locale>[
    for (final loc in kAppDisplayLocales)
      if (supportedFormOf(loc) case final form?) form,
  ];
  final displayByForm = <Locale, Locale>{
    for (final loc in kAppDisplayLocales)
      if (supportedFormOf(loc) case final form?) form: loc,
  };
  if (deviceLocale != null) {
    final wanted = _displayCandidateParts(
      deviceLocale.countryCode == null
          ? deviceLocale.languageCode
          : '${deviceLocale.languageCode}-${deviceLocale.countryCode}',
    );
    for (final form in candidates) {
      final loc = displayByForm[form]!;
      if (loc.languageCode == wanted.language &&
          (loc.countryCode ?? '') == (wanted.region ?? '')) {
        return form;
      }
    }
    for (final form in candidates) {
      if (displayByForm[form]!.languageCode == wanted.language) return form;
    }
  }
  final defaultForm = supportedFormOf(kAppDefaultDisplayLocale);
  return defaultForm ?? supported.first;
}
