/// Static pure-Dart learning / native / media / lookup language catalogs.
library;

import 'package:enjoy_player/domain/language_descriptor.dart';

export 'package:enjoy_player/domain/language_descriptor.dart'
    show kLanguageTagAliases, normalizeLanguageAlias, primaryLanguageSubtag;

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

/// All canonical BCP-47 tags declared in [kLanguageDescriptorRows].
final List<String> kKnownLanguageTags = _tagsWhere((_) => true);

/// Azure Speech pronunciation assessment locales (Microsoft
/// language-support table) — descriptor rows with `azureAssessment: true`.
final Set<String> kAzurePronunciationAssessmentLocales = <String>{
  for (final row in kLanguageDescriptorRows)
    if (row.azureAssessment) row.tag,
};

/// Preferred Azure locale when a broad tag has multiple regional options:
/// the first focus-or-native descriptor row of each primary subtag.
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
  for (final row in kLanguageDescriptorRows) row.tag: ?row.lookupLabel,
};

/// Lookup-sheet source / target catalog.
final List<String> kSupportedLookupLanguageTags = _tagsWhere(
  (row) => row.isLookupRow,
);

List<String> _tagsWhere(bool Function(LanguageDescriptorRow row) test) =>
    <String>[
      for (final row in kLanguageDescriptorRows)
        if (test(row)) row.tag,
    ];
