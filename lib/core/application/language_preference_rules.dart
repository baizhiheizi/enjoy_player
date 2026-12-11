/// Pure rules for keeping display, learning, and native languages consistent.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';

/// True when [displayLocale] matches [learningTag] or [nativeTag] by primary
/// language subtag (`en-US` matches `en-GB`, `ar-EG` matches `ar-SA`).
bool isDisplayConsistentWithLanguages({
  required Locale displayLocale,
  required String learningTag,
  required String nativeTag,
}) {
  final displayTag = localeToBcp47(displayLocale);
  return matchesLanguageBroad(displayTag, learningTag) ||
      matchesLanguageBroad(displayTag, nativeTag);
}

/// Default native language on first run when no native preference is stored.
///
/// Follows [displayLocale] when it differs from [learningLanguage] and is a
/// supported native language; otherwise falls back to
/// `coerceNativeIfEqualsLearning(null, learningLanguage)`.
String resolveFirstRunNativeLanguage({
  required Locale displayLocale,
  required String learningLanguage,
}) {
  final displayTag = localeToBcp47(displayLocale);
  final learn = canonicalFocusLanguageTag(learningLanguage);
  if (!matchesLanguageBroad(displayTag, learn)) {
    for (final supported in kSupportedNativeLanguageTags) {
      if (tagsEqual(supported, displayTag)) {
        return supported;
      }
    }
  }
  return coerceNativeIfEqualsLearning(null, learn);
}

/// Kind of automatic secondary change needed to avoid a 3-language state.
enum LanguageChangeSyncKind {
  displaySyncsNative,
  nativeSyncsDisplay,
  learningSyncsDisplayToNative,
}

/// Planned preference update resulting from changing one language setting.
class LanguagePreferenceChangePlan {
  const LanguagePreferenceChangePlan({
    required this.nextLocale,
    required this.nextLearningLanguage,
    required this.nextNativeLanguage,
    required this.syncKind,
  });

  final Locale nextLocale;
  final String nextLearningLanguage;
  final String nextNativeLanguage;
  final LanguageChangeSyncKind? syncKind;

  /// True when applying the change will also update a related language setting.
  bool get needsConfirmation => syncKind != null;
}

/// Computes the resulting preferences when the user picks [pickedDisplayTag].
LanguagePreferenceChangePlan planDisplayLanguageChange({
  required Locale currentLocale,
  required String currentLearning,
  required String currentNative,
  required String pickedDisplayTag,
}) {
  final nextLocale = displayLocaleFromRawOrDefault(pickedDisplayTag);
  final nextDisplayTag = localeToBcp47(nextLocale);
  final learn = canonicalFocusLanguageTag(currentLearning);
  final native = coerceNativeIfEqualsLearning(currentNative, learn);

  if (isDisplayConsistentWithLanguages(
    displayLocale: nextLocale,
    learningTag: learn,
    nativeTag: native,
  )) {
    return LanguagePreferenceChangePlan(
      nextLocale: nextLocale,
      nextLearningLanguage: learn,
      nextNativeLanguage: native,
      syncKind: null,
    );
  }

  final syncedNative = coerceNativeIfEqualsLearning(nextDisplayTag, learn);
  return LanguagePreferenceChangePlan(
    nextLocale: nextLocale,
    nextLearningLanguage: learn,
    nextNativeLanguage: syncedNative,
    syncKind: LanguageChangeSyncKind.displaySyncsNative,
  );
}

/// Computes the resulting preferences when the user picks [pickedNativeTag].
LanguagePreferenceChangePlan planNativeLanguageChange({
  required Locale currentLocale,
  required String currentLearning,
  required String currentNative,
  required String pickedNativeTag,
}) {
  final learn = canonicalFocusLanguageTag(currentLearning);
  final nextNative = coerceNativeIfEqualsLearning(pickedNativeTag, learn);

  if (isDisplayConsistentWithLanguages(
    displayLocale: currentLocale,
    learningTag: learn,
    nativeTag: nextNative,
  )) {
    return LanguagePreferenceChangePlan(
      nextLocale: currentLocale,
      nextLearningLanguage: learn,
      nextNativeLanguage: nextNative,
      syncKind: null,
    );
  }

  final syncedLocale = displayLocaleFromRawOrDefault(nextNative);
  return LanguagePreferenceChangePlan(
    nextLocale: syncedLocale,
    nextLearningLanguage: learn,
    nextNativeLanguage: nextNative,
    syncKind: LanguageChangeSyncKind.nativeSyncsDisplay,
  );
}

/// Computes the resulting preferences when the user picks [pickedLearningTag].
LanguagePreferenceChangePlan planLearningLanguageChange({
  required Locale currentLocale,
  required String currentLearning,
  required String currentNative,
  required String pickedLearningTag,
}) {
  final nextLearn = canonicalFocusLanguageTag(pickedLearningTag);
  final nextNative = coerceNativeIfEqualsLearning(currentNative, nextLearn);

  if (isDisplayConsistentWithLanguages(
    displayLocale: currentLocale,
    learningTag: nextLearn,
    nativeTag: nextNative,
  )) {
    return LanguagePreferenceChangePlan(
      nextLocale: currentLocale,
      nextLearningLanguage: nextLearn,
      nextNativeLanguage: nextNative,
      syncKind: null,
    );
  }

  final syncedLocale = displayLocaleFromRawOrDefault(nextNative);
  return LanguagePreferenceChangePlan(
    nextLocale: syncedLocale,
    nextLearningLanguage: nextLearn,
    nextNativeLanguage: nextNative,
    syncKind: LanguageChangeSyncKind.learningSyncsDisplayToNative,
  );
}
