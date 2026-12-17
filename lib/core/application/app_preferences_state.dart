/// Immutable state, defaults, and storage codecs for app preferences.
library;

import 'dart:ui' show PlatformDispatcher;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/language_preference_rules.dart';
import 'package:enjoy_player/core/platform/omarchy_locale.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The device's ordered locales, behind a provider so first-run resolution
/// ([resolveDisplayLocaleForDeviceLocales]) is testable without a real
/// device locale.
final deviceLocalesProvider = Provider<List<Locale>>(
  (ref) => resolveLinuxDeviceLocales(
    platformLocales: PlatformDispatcher.instance.locales,
    omarchyLocale: readOmarchyLanguage(),
  ),
);

class AppPreferencesState {
  const AppPreferencesState({
    required this.locale,
    this.learningLanguage,
    this.nativeLanguage,
    this.themeMode = ThemeMode.system,
  });

  final Locale? locale;
  final String? learningLanguage;
  final String? nativeLanguage;

  /// Persisted appearance. Default [ThemeMode.system].
  final ThemeMode themeMode;

  static const initial = AppPreferencesState(
    locale: kAppDefaultDisplayLocale,
    learningLanguage: null,
    nativeLanguage: null,
    themeMode: ThemeMode.system,
  );

  String get effectiveLearningLanguage =>
      canonicalFocusLanguageTag(learningLanguage);

  /// Native tag for UX and APIs; never equals [effectiveLearningLanguage].
  String get effectiveNativeLanguage {
    final raw = nativeLanguage;
    if (raw == null || raw.trim().isEmpty) {
      return resolveFirstRunNativeLanguage(
        displayLocale: effectiveDisplayLocale,
        learningLanguage: effectiveLearningLanguage,
      );
    }
    return coerceNativeIfEqualsLearning(raw, effectiveLearningLanguage);
  }

  Locale get effectiveDisplayLocale => locale ?? kAppDefaultDisplayLocale;

  AppPreferencesState copyWith({
    Locale? locale,
    String? learningLanguage,
    String? nativeLanguage,
    ThemeMode? themeMode,
  }) {
    return AppPreferencesState(
      locale: locale ?? this.locale,
      learningLanguage: learningLanguage ?? this.learningLanguage,
      nativeLanguage: nativeLanguage ?? this.nativeLanguage,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppPreferencesState &&
          locale == other.locale &&
          learningLanguage == other.learningLanguage &&
          nativeLanguage == other.nativeLanguage &&
          themeMode == other.themeMode;

  @override
  int get hashCode =>
      Object.hash(locale, learningLanguage, nativeLanguage, themeMode);
}

ThemeMode themeModeFromStorage(String? raw) {
  switch (raw) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
}

String themeModeToStorage(ThemeMode mode) {
  switch (mode) {
    case ThemeMode.light:
      return 'light';
    case ThemeMode.dark:
      return 'dark';
    case ThemeMode.system:
      return 'system';
  }
}
