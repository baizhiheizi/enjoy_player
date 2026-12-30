/// App-wide locale and learner language prefs (Drift-backed).
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_state.dart';
import 'package:enjoy_player/core/application/language_preference_rules.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/domain/update_profile_request.dart';
import 'package:enjoy_player/features/auth/domain/user_profile.dart';

export 'package:enjoy_player/core/application/app_language_catalog.dart'
    show kAppDefaultDisplayLocale;
export 'package:enjoy_player/core/application/app_preferences_state.dart';

part 'app_preferences_provider.g.dart';

final Logger _prefsLog = logNamed('prefs');

Locale _firstRunDisplayLocale(Ref ref) =>
    resolveDisplayLocaleForDeviceLocales(ref.read(deviceLocalesProvider));

@Riverpod(keepAlive: true)
class AppPreferencesCtrl extends _$AppPreferencesCtrl {
  String? _lastAppliedProfileSignature;

  @override
  Future<AppPreferencesState> build() async {
    final sw = Stopwatch()..start();
    _prefsLog.info('prefs: build start');

    final signedInUserId = ref.watch(
      accountSessionCtrlProvider.select((s) => s.userId),
    );
    if (signedInUserId == null) {
      _prefsLog.info(
        'prefs: unsigned — defaults only (${sw.elapsedMilliseconds}ms)',
      );
      return AppPreferencesState.initial.copyWith(
        locale: _firstRunDisplayLocale(ref),
      );
    }

    ref.listen(authCtrlProvider, (previous, next) {
      final v = next.value;
      if (v is! AuthSignedIn) {
        _lastAppliedProfileSignature = null;
        return;
      }
      final sig = _profileSignature(v.profile);
      if (sig == _lastAppliedProfileSignature) return;
      _lastAppliedProfileSignature = sig;
      final scheduledEpoch = ref.read(accountSessionCtrlProvider).epoch;
      final scheduledProfileId = v.profile.id;
      final prevSignedIn = previous?.value;
      final localeChangedOnProfile =
          prevSignedIn is! AuthSignedIn ||
          prevSignedIn.profile.id != v.profile.id ||
          prevSignedIn.profile.locale != v.profile.locale;
      unawaited(
        Future<void>.microtask(() {
          if (!ref.mounted) return Future<void>.value();
          final curSession = ref.read(accountSessionCtrlProvider);
          final curAuth = ref.read(authCtrlProvider).value;
          if (curSession.epoch != scheduledEpoch ||
              curAuth is! AuthSignedIn ||
              curAuth.profile.id != scheduledProfileId) {
            return Future<void>.value();
          }
          return applyFromUserProfile(
            v.profile,
            applyLocale: localeChangedOnProfile,
            expectedAccountEpoch: scheduledEpoch,
          );
        }),
      );
    }, fireImmediately: true);

    final db = ref.watch(appDatabaseProvider);
    final stored = await db.settingsDao.readSettings([
      SettingsKeys.prefsLocale,
      SettingsKeys.prefsLearningLanguage,
      SettingsKeys.prefsNativeLanguage,
      SettingsKeys.prefsThemeMode,
    ]);
    if (!ref.mounted) return AppPreferencesState.initial;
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
      unawaited(
        db.settingsDao.writeSettings(normalization).catchError((
          Object error,
          StackTrace st,
        ) {
          _prefsLog.warning('prefs: normalization write failed', error, st);
        }),
      );
    }

    final out = AppPreferencesState(
      locale: decodedLocale,
      learningLanguage: learnCanonical,
      nativeLanguage: nativeCoerced,
      themeMode: themeMode,
    );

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
    if (!ref.mounted) return;
    state = AsyncData(next);
    final tag = localeToBcp47(resolved);
    await ref
        .read(appDatabaseProvider)
        .settingsDao
        .writeSetting(SettingsKeys.prefsLocale, tag);
    if (!ref.mounted) return;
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
    final prev = await future;
    if (!ref.mounted) return;
    final nativeCoerced = coerceNativeIfEqualsLearning(
      prev.nativeLanguage,
      canonical,
    );
    final next = prev.copyWith(
      learningLanguage: canonical,
      nativeLanguage: nativeCoerced,
    );
    state = AsyncData(next);
    final db = ref.read(appDatabaseProvider);
    await db.settingsDao.writeSettings(<SettingKey<dynamic>, Object?>{
      SettingsKeys.prefsLearningLanguage: canonical,
      SettingsKeys.prefsNativeLanguage: nativeCoerced,
    });
    if (!ref.mounted) return;
    await _syncLanguageFieldsToServerIfSignedIn(
      learningLanguage: canonical,
      nativeLanguage: nativeCoerced,
    );
  }

  Future<void> setNativeLanguage(String tag) async {
    final prev = await future;
    if (!ref.mounted) return;
    final learn = prev.effectiveLearningLanguage;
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

    final next = prev.copyWith(nativeLanguage: canonical);
    state = AsyncData(next);
    await ref
        .read(appDatabaseProvider)
        .settingsDao
        .writeSetting(SettingsKeys.prefsNativeLanguage, canonical);
    if (!ref.mounted) return;
    await _syncLanguageFieldsToServerIfSignedIn(
      learningLanguage: learn,
      nativeLanguage: canonical,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final next = (await future).copyWith(themeMode: mode);
    if (!ref.mounted) return;
    state = AsyncData(next);
    final auth = ref.read(authCtrlProvider).value;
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
    if (!ref.mounted) return;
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
    if (!ref.mounted) return;

    final cur = ref.read(authCtrlProvider).value;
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
    int? expectedAccountEpoch,
  }) async {
    bool isExpectedAccount() {
      if (!ref.mounted) return false;
      if (expectedAccountEpoch == null) return true;
      final curSession = ref.read(accountSessionCtrlProvider);
      final curAuth = ref.read(authCtrlProvider).value;
      return curSession.epoch == expectedAccountEpoch &&
          curAuth is AuthSignedIn &&
          curAuth.profile.id == profile.id;
    }

    final prev = await future;
    if (!isExpectedAccount()) return;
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
      final updates = <SettingKey<dynamic>, Object?>{
        if (next.locale != prev.locale)
          SettingsKeys.prefsLocale: localeToBcp47(
            nextLocale ?? kAppDefaultDisplayLocale,
          ),
        if (next.learningLanguage != prev.learningLanguage)
          SettingsKeys.prefsLearningLanguage: learnCanonical,
        if (next.nativeLanguage != prev.nativeLanguage)
          SettingsKeys.prefsNativeLanguage: nativeCoerced,
      };
      if (updates.isNotEmpty) {
        await ref.read(appDatabaseProvider).settingsDao.writeSettings(updates);
        if (!isExpectedAccount()) return;
      }
    }

    final serverLearn = profile.learningLanguage;
    final serverNative = profile.nativeLanguage;
    final needsPatchLearn =
        serverLearn != null && !tagsEqual(serverLearn, learnCanonical);
    final needsPatchNative =
        serverNative != null && !tagsEqual(serverNative, nativeCoerced);
    if (needsPatchLearn || needsPatchNative) {
      if (!isExpectedAccount()) return;
      await _syncLanguageFieldsToServerIfSignedIn(
        learningLanguage: learnCanonical,
        nativeLanguage: nativeCoerced,
        expectedAccountEpoch: expectedAccountEpoch,
        expectedUserId: expectedAccountEpoch == null ? null : profile.id,
      );
    }
  }

  Future<void> _syncLanguageFieldsToServerIfSignedIn({
    String? learningLanguage,
    String? nativeLanguage,
    int? expectedAccountEpoch,
    String? expectedUserId,
  }) async {
    if (!ref.mounted) return;
    if (expectedAccountEpoch != null &&
        ref.read(accountSessionCtrlProvider).epoch != expectedAccountEpoch) {
      return;
    }
    final cur = ref.read(authCtrlProvider).value;
    if (cur is! AuthSignedIn) return;
    if (expectedUserId != null && cur.profile.id != expectedUserId) return;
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
