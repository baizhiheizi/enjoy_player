/// App-wide locale and learner language prefs (Drift-backed).
library;

import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/language_preference_rules.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';

export 'package:enjoy_player/core/application/app_language_catalog.dart'
    show kAppDefaultDisplayLocale;

part 'app_preferences_provider.g.dart';

final Logger _prefsLog = logNamed('prefs');

/// The device's ordered locales, behind a provider so first-run resolution
/// ([resolveDisplayLocaleForDeviceLocales]) is testable without a real
/// device locale.
final deviceLocalesProvider = Provider<List<Locale>>(
  (ref) => PlatformDispatcher.instance.locales,
);

Locale _firstRunDisplayLocale(Ref ref) =>
    resolveDisplayLocaleForDeviceLocales(ref.read(deviceLocalesProvider));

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

@Riverpod(keepAlive: true)
class AppPreferencesCtrl extends _$AppPreferencesCtrl {
  String? _lastAppliedProfileSignature;

  @override
  Future<AppPreferencesState> build() async {
    final sw = Stopwatch()..start();
    _prefsLog.info('prefs: build start');

    final signedInUserId = ref.watch(
      authCtrlProvider.select((a) {
        final v = a.valueOrNull;
        return v is AuthSignedIn ? v.profile.id : null;
      }),
    );
    if (signedInUserId == null) {
      _prefsLog.info(
        'prefs: unsigned — defaults only (${sw.elapsedMilliseconds}ms)',
      );
      return AppPreferencesState.initial.copyWith(
        locale: _firstRunDisplayLocale(ref),
      );
    }

    final db = ref.watch(appDatabaseProvider);
    final stored = await db.settingsDao.readSettings([
      SettingsKeys.prefsLocale,
      SettingsKeys.prefsLearningLanguage,
      SettingsKeys.prefsNativeLanguage,
      SettingsKeys.prefsThemeMode,
    ]);
    final localeRaw = stored[SettingsKeys.prefsLocale.name];
    final learnRaw = stored[SettingsKeys.prefsLearningLanguage.name];
    final nativeRaw = stored[SettingsKeys.prefsNativeLanguage.name];
    final themeRaw = stored[SettingsKeys.prefsThemeMode.name];
    final themeMode = themeModeFromStorage(themeRaw);

    final decodedLocale = localeRaw == null || localeRaw.trim().isEmpty
        ? _firstRunDisplayLocale(ref)
        : displayLocaleFromRawOrDefault(localeRaw);
    final canonicalLocaleTag = localeToBcp47(decodedLocale);
    final learnCanonical = canonicalFocusLanguageTag(learnRaw);
    final nativeCoerced = nativeRaw == null || nativeRaw.trim().isEmpty
        ? resolveFirstRunNativeLanguage(
            displayLocale: decodedLocale,
            learningLanguage: learnCanonical,
          )
        : coerceNativeIfEqualsLearning(nativeRaw, learnCanonical);

    final normalization = <SettingKey<dynamic>, Object?>{};
    if (learnRaw == null || learnRaw.isEmpty || learnRaw != learnCanonical) {
      normalization[SettingsKeys.prefsLearningLanguage] = learnCanonical;
    }
    if (nativeRaw == null || nativeRaw.isEmpty || nativeRaw != nativeCoerced) {
      normalization[SettingsKeys.prefsNativeLanguage] = nativeCoerced;
    }
    if (localeRaw == null ||
        localeRaw.isEmpty ||
        localeRaw != canonicalLocaleTag) {
      normalization[SettingsKeys.prefsLocale] = canonicalLocaleTag;
    }
    if (normalization.isNotEmpty) {
      await db.settingsDao.writeSettings(normalization);
    }

    final out = AppPreferencesState(
      locale: decodedLocale,
      learningLanguage: learnCanonical,
      nativeLanguage: nativeCoerced,
      themeMode: themeMode,
    );

    ref.listen(authCtrlProvider, (previous, next) {
      final v = next.valueOrNull;
      if (v is! AuthSignedIn) {
        _lastAppliedProfileSignature = null;
        return;
      }
      final sig = _profileSignature(v.profile);
      if (sig == _lastAppliedProfileSignature) return;
      _lastAppliedProfileSignature = sig;
      final prevSignedIn = previous?.valueOrNull;
      final localeChangedOnProfile =
          prevSignedIn is! AuthSignedIn ||
          prevSignedIn.profile.id != v.profile.id ||
          prevSignedIn.profile.locale != v.profile.locale;
      unawaited(
        Future<void>.microtask(
          () => applyFromUserProfile(
            v.profile,
            applyLocale: localeChangedOnProfile,
          ),
        ),
      );
    }, fireImmediately: true);

    _prefsLog.info('prefs: build done in ${sw.elapsedMilliseconds}ms');
    return out;
  }

  static String _profileSignature(UserProfile p) =>
      '${p.id}|${p.locale ?? ''}|${p.learningLanguage ?? ''}|${p.nativeLanguage ?? ''}';

  Future<void> setLocale(Locale? locale) async {
    final resolved = locale == null
        ? kAppDefaultDisplayLocale
        : displayLocaleFromRawOrDefault(localeToBcp47(locale));
    final next = (await future).copyWith(locale: resolved);
    state = AsyncData(next);
    final tag = localeToBcp47(resolved);
    await ref
        .read(appDatabaseProvider)
        .settingsDao
        .writeSetting(SettingsKeys.prefsLocale, tag);
    await ref
        .read(authCtrlProvider.notifier)
        .syncLocaleToServerIfSignedIn(resolved);
  }

  Future<void> setLearningLanguage(String tag) async {
    final canonical = canonicalFocusLanguageTag(tag);
    if (!kSupportedFocusLanguageTags.any((t) => tagsEqual(t, canonical))) {
      _prefsLog.warning('prefs: rejected learning language tag: $tag');
      return;
    }
    final nativeCoerced = coerceNativeIfEqualsLearning(
      (await future).nativeLanguage,
      canonical,
    );
    final next = (await future).copyWith(
      learningLanguage: canonical,
      nativeLanguage: nativeCoerced,
    );
    state = AsyncData(next);
    final db = ref.read(appDatabaseProvider);
    await db.settingsDao.writeSetting(
      SettingsKeys.prefsLearningLanguage,
      canonical,
    );
    await db.settingsDao.writeSetting(
      SettingsKeys.prefsNativeLanguage,
      nativeCoerced,
    );
    await _syncLanguageFieldsToServerIfSignedIn(
      learningLanguage: canonical,
      nativeLanguage: nativeCoerced,
    );
  }

  Future<void> setNativeLanguage(String tag) async {
    final learn = (await future).effectiveLearningLanguage;
    final allowed = allowedNativeTags(learn);
    if (!allowed.any((t) => tagsEqual(t, tag))) {
      _prefsLog.warning('prefs: rejected native language tag: $tag');
      return;
    }
    final canonical = allowed.firstWhere(
      (t) => tagsEqual(t, tag),
      orElse: () => tag,
    );
    if (tagsEqual(canonical, learn)) return;

    final next = (await future).copyWith(nativeLanguage: canonical);
    state = AsyncData(next);
    await ref
        .read(appDatabaseProvider)
        .settingsDao
        .writeSetting(SettingsKeys.prefsNativeLanguage, canonical);
    await _syncLanguageFieldsToServerIfSignedIn(
      learningLanguage: learn,
      nativeLanguage: canonical,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final next = (await future).copyWith(themeMode: mode);
    state = AsyncData(next);
    final auth = ref.read(authCtrlProvider).valueOrNull;
    if (auth is! AuthSignedIn) return;
    await ref
        .read(appDatabaseProvider)
        .settingsDao
        .writeSetting(SettingsKeys.prefsThemeMode, themeModeToStorage(mode));
  }

  Future<void> applyLanguagePreferenceChangePlan(
    LanguagePreferenceChangePlan plan,
  ) async {
    final prev = await future;
    final nextLocale = displayLocaleFromRawOrDefault(
      localeToBcp47(plan.nextLocale),
    );
    final nextLearn = canonicalFocusLanguageTag(plan.nextLearningLanguage);
    final nextNative = plan.nextNativeLanguage;

    final localeChanged = prev.effectiveDisplayLocale != nextLocale;
    final learningChanged = !tagsEqual(
      prev.effectiveLearningLanguage,
      nextLearn,
    );
    final nativeChanged = !tagsEqual(prev.effectiveNativeLanguage, nextNative);

    if (!localeChanged && !learningChanged && !nativeChanged) return;

    if (!localeChanged) {
      if (learningChanged) {
        await setLearningLanguage(nextLearn);
      } else {
        await setNativeLanguage(nextNative);
      }
      return;
    }

    if (!learningChanged && !nativeChanged) {
      await setLocale(nextLocale);
      return;
    }

    if (!kSupportedFocusLanguageTags.any((t) => tagsEqual(t, nextLearn))) {
      _prefsLog.warning(
        'prefs: rejected learning language tag: ${plan.nextLearningLanguage}',
      );
      return;
    }
    final allowed = allowedNativeTags(nextLearn);
    if (!allowed.any((t) => tagsEqual(t, nextNative))) {
      _prefsLog.warning(
        'prefs: rejected native language tag: ${plan.nextNativeLanguage}',
      );
      return;
    }
    final canonicalNative = allowed.firstWhere((t) => tagsEqual(t, nextNative));

    final next = prev.copyWith(
      locale: nextLocale,
      learningLanguage: nextLearn,
      nativeLanguage: canonicalNative,
    );
    state = AsyncData(next);

    final localeTag = localeToBcp47(nextLocale);
    final db = ref.read(appDatabaseProvider);
    await db.settingsDao.writeSettings(<SettingKey<dynamic>, Object?>{
      SettingsKeys.prefsLocale: localeTag,
      SettingsKeys.prefsLearningLanguage: nextLearn,
      SettingsKeys.prefsNativeLanguage: canonicalNative,
    });

    final cur = ref.read(authCtrlProvider).valueOrNull;
    if (cur is! AuthSignedIn) return;
    await ref
        .read(authCtrlProvider.notifier)
        .updateProfile(
          UpdateProfileRequest(
            locale: localeTag,
            learningLanguage: nextLearn,
            nativeLanguage: canonicalNative,
          ),
        );
  }

  /// Ensures Drift + (when signed in) server use canonical learning + coerced native.
  Future<void> applyFromUserProfile(
    UserProfile profile, {
    bool applyLocale = true,
  }) async {
    final prev = await future;
    Locale? nextLocale = prev.locale;
    if (applyLocale &&
        profile.locale != null &&
        profile.locale!.trim().isNotEmpty) {
      nextLocale = displayLocaleFromRawOrDefault(profile.locale);
    }

    final learnCanonical =
        profile.learningLanguage != null &&
            profile.learningLanguage!.trim().isNotEmpty
        ? canonicalFocusLanguageTag(profile.learningLanguage)
        : canonicalFocusLanguageTag(prev.learningLanguage);
    final nativeCoerced = coerceNativeIfEqualsLearning(
      profile.nativeLanguage ?? prev.nativeLanguage,
      learnCanonical,
    );

    final next = AppPreferencesState(
      locale: nextLocale,
      learningLanguage: learnCanonical,
      nativeLanguage: nativeCoerced,
      themeMode: prev.themeMode,
    );
    if (next != prev) {
      state = AsyncData(next);
      final db = ref.read(appDatabaseProvider);
      if (next.locale != prev.locale) {
        await db.settingsDao.writeSetting(
          SettingsKeys.prefsLocale,
          localeToBcp47(nextLocale ?? kAppDefaultDisplayLocale),
        );
      }
      if (next.learningLanguage != prev.learningLanguage) {
        await db.settingsDao.writeSetting(
          SettingsKeys.prefsLearningLanguage,
          learnCanonical,
        );
      }
      if (next.nativeLanguage != prev.nativeLanguage) {
        await db.settingsDao.writeSetting(
          SettingsKeys.prefsNativeLanguage,
          nativeCoerced,
        );
      }
    }

    final serverLearn = profile.learningLanguage;
    final serverNative = profile.nativeLanguage;
    final needsPatchLearn =
        serverLearn != null && !tagsEqual(serverLearn, learnCanonical);
    final needsPatchNative =
        serverNative != null && !tagsEqual(serverNative, nativeCoerced);
    if (needsPatchLearn || needsPatchNative) {
      await _syncLanguageFieldsToServerIfSignedIn(
        learningLanguage: learnCanonical,
        nativeLanguage: nativeCoerced,
      );
    }
  }

  Future<void> _syncLanguageFieldsToServerIfSignedIn({
    String? learningLanguage,
    String? nativeLanguage,
  }) async {
    final cur = ref.read(authCtrlProvider).valueOrNull;
    if (cur is! AuthSignedIn) return;
    await ref
        .read(authCtrlProvider.notifier)
        .updateProfile(
          UpdateProfileRequest(
            learningLanguage: learningLanguage,
            nativeLanguage: nativeLanguage,
          ),
        );
  }
}
