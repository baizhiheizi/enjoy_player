import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/application/language_preference_rules.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Stub [AppPreferencesCtrl] that returns [initial] without touching storage.
class FakeAppPreferencesCtrl extends AppPreferencesCtrl {
  FakeAppPreferencesCtrl({this.initial = AppPreferencesState.initial});

  final AppPreferencesState initial;

  @override
  Future<AppPreferencesState> build() async => initial;

  void emit(AsyncValue<AppPreferencesState> next) {
    state = next;
  }

  @override
  Future<void> applyLanguagePreferenceChangePlan(
    LanguagePreferenceChangePlan plan,
  ) async {
    final prev = await future;
    state = AsyncData(
      prev.copyWith(
        locale: plan.nextLocale,
        learningLanguage: plan.nextLearningLanguage,
        nativeLanguage: plan.nextNativeLanguage,
      ),
    );
  }
}
