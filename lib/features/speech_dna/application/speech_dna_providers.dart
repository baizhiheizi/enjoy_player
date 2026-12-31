/// Riverpod providers and mutation controller for pronunciation checkups.
library;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/application/account_session_provider.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/pronounce/domain/pronounce_locale.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';

final _log = logNamed('speechDna');

const String kDefaultSpeechDnaLanguage = 'en-US';

typedef SpeechDnaCraftSaver = Future<bool> Function(String sentence);

final speechDnaLanguageProvider = Provider<String>((ref) {
  final profileLang = ref.watch(
    authCtrlProvider.select((async) {
      final auth = async.value;
      return auth is AuthSignedIn ? auth.profile.learningLanguage : null;
    }),
  );
  final prefsLang = ref.watch(
    appPreferencesCtrlProvider.select(
      (async) => async.value?.effectiveLearningLanguage,
    ),
  );
  return resolvePronounceLocale(profileLang ?? prefsLang) ??
      kDefaultSpeechDnaLanguage;
});

final speechDnaOverviewProvider = FutureProvider<SpeechDnaOverview?>((
  ref,
) async {
  final signedIn = ref.watch(authIsSignedInProvider);
  if (!signedIn) return null;
  final language = ref.watch(speechDnaLanguageProvider);
  final raw = await ref
      .watch(speechDnaApiProvider)
      .overview(language: language);
  return SpeechDnaOverview.fromJson(raw);
});

final speechDnaCraftSaverProvider = Provider<SpeechDnaCraftSaver>((ref) {
  return (String sentence) async {
    final normalized = sentence.trim();
    if (normalized.isEmpty) return false;
    final notifier = ref.read(craftEntriesControllerProvider.notifier);
    await notifier.submitText(normalized);
    return ref.read(craftEntriesControllerProvider).failure == null;
  };
});

final class SpeechDnaActionState {
  const SpeechDnaActionState({
    this.startingRound = false,
    this.updatingDrillIndex,
    this.submittingRetest = false,
    this.savingToCraftSentence,
    this.savedCraftSentences = const {},
    this.roundOverride,
    this.lastError,
  });

  final bool startingRound;
  final int? updatingDrillIndex;
  final bool submittingRetest;
  final String? savingToCraftSentence;
  final Set<String> savedCraftSentences;
  final SpeechDnaRound? roundOverride;
  final Object? lastError;

  bool get busy =>
      startingRound || updatingDrillIndex != null || submittingRetest;

  SpeechDnaActionState copyWith({
    bool? startingRound,
    int? updatingDrillIndex,
    bool clearUpdatingDrillIndex = false,
    bool? submittingRetest,
    String? savingToCraftSentence,
    bool clearSavingToCraftSentence = false,
    Set<String>? savedCraftSentences,
    SpeechDnaRound? roundOverride,
    bool clearRoundOverride = false,
    Object? lastError,
    bool clearLastError = false,
  }) => SpeechDnaActionState(
    startingRound: startingRound ?? this.startingRound,
    updatingDrillIndex: clearUpdatingDrillIndex
        ? null
        : updatingDrillIndex ?? this.updatingDrillIndex,
    submittingRetest: submittingRetest ?? this.submittingRetest,
    savingToCraftSentence: clearSavingToCraftSentence
        ? null
        : savingToCraftSentence ?? this.savingToCraftSentence,
    savedCraftSentences: savedCraftSentences ?? this.savedCraftSentences,
    roundOverride: clearRoundOverride
        ? null
        : roundOverride ?? this.roundOverride,
    lastError: clearLastError ? null : lastError ?? this.lastError,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SpeechDnaActionState &&
          other.startingRound == startingRound &&
          other.updatingDrillIndex == updatingDrillIndex &&
          other.submittingRetest == submittingRetest &&
          other.savingToCraftSentence == savingToCraftSentence &&
          setEquals(other.savedCraftSentences, savedCraftSentences) &&
          other.roundOverride == roundOverride &&
          other.lastError == lastError;

  @override
  int get hashCode => Object.hash(
    startingRound,
    updatingDrillIndex,
    submittingRetest,
    savingToCraftSentence,
    Object.hashAllUnordered(savedCraftSentences),
    roundOverride,
    lastError,
  );
}

class SpeechDnaController extends Notifier<SpeechDnaActionState> {
  @override
  SpeechDnaActionState build() {
    ref.watch(authIsSignedInProvider);
    ref.watch(speechDnaLanguageProvider);
    return const SpeechDnaActionState();
  }

  void clearError() {
    if (state.lastError == null) return;
    state = state.copyWith(clearLastError: true);
  }

  void clearRoundOverride() {
    if (state.roundOverride == null) return;
    state = state.copyWith(clearRoundOverride: true);
  }

  Future<void> refreshOverview() async {
    state = state.copyWith(clearRoundOverride: true, clearLastError: true);
    ref.invalidate(speechDnaOverviewProvider);
    await ref.read(speechDnaOverviewProvider.future);
  }

  Future<SpeechDnaRound?> startRound() async {
    if (state.startingRound) return null;
    final language = ref.read(speechDnaLanguageProvider);
    state = state.copyWith(startingRound: true, clearLastError: true);
    try {
      final raw = await ref
          .read(speechDnaApiProvider)
          .createRound(language: language);
      final round = SpeechDnaRound.fromJson(raw);
      if (!ref.mounted) return round;
      state = state.copyWith(
        startingRound: false,
        roundOverride: round,
        clearLastError: true,
      );
      ref.invalidate(speechDnaOverviewProvider);
      return round;
    } on Object catch (e, st) {
      _log.warning('speech dna startRound failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(startingRound: false, lastError: e);
      }
      return null;
    }
  }

  Future<SpeechDnaRound?> toggleDrill(
    SpeechDnaRound round,
    SpeechDnaDrill target, {
    bool? completed,
    double? score,
  }) async {
    if (round.isCompleted || state.updatingDrillIndex != null) return null;
    final nextCompleted = completed ?? !target.completed;
    final updatedDrills = [
      for (final drill in round.drills)
        if (drill.index == target.index)
          score == null
              ? drill.copyWith(completed: nextCompleted)
              : drill.copyWith(completed: nextCompleted, score: score)
        else
          drill,
    ];
    final drillsPayload = [
      for (final drill in updatedDrills) drill.toPatchJson(),
    ];

    state = state.copyWith(
      updatingDrillIndex: target.index,
      clearLastError: true,
    );
    try {
      final raw = await ref
          .read(speechDnaApiProvider)
          .updateRound(round.id, drillsJson: drillsPayload);
      final updated = SpeechDnaRound.fromJson(raw);
      if (!ref.mounted) return updated;
      state = state.copyWith(
        clearUpdatingDrillIndex: true,
        roundOverride: updated,
        clearLastError: true,
      );
      ref.invalidate(speechDnaOverviewProvider);
      return updated;
    } on Object catch (e, st) {
      _log.warning('speech dna toggleDrill failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(clearUpdatingDrillIndex: true, lastError: e);
      }
      return null;
    }
  }

  Future<SpeechDnaRound?> completeRetest(
    SpeechDnaRound round, {
    num? retestScore,
    String? retestRecordingId,
  }) async {
    if (round.isCompleted || state.submittingRetest) return null;
    state = state.copyWith(submittingRetest: true, clearLastError: true);
    try {
      final raw = await ref
          .read(speechDnaApiProvider)
          .updateRound(
            round.id,
            retestScore: retestScore,
            retestRecordingId: retestRecordingId,
            status: SpeechDnaRoundStatus.completed.wireValue,
          );
      final updated = SpeechDnaRound.fromJson(raw);
      if (!ref.mounted) return updated;
      state = state.copyWith(
        submittingRetest: false,
        roundOverride: updated,
        clearLastError: true,
      );
      ref.invalidate(speechDnaOverviewProvider);
      return updated;
    } on Object catch (e, st) {
      _log.warning('speech dna completeRetest failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(submittingRetest: false, lastError: e);
      }
      return null;
    }
  }

  Future<SpeechDnaIngestResult?> ingestSamples(
    List<SpeechDnaIngestItem> items,
  ) async {
    if (items.isEmpty) return null;
    final language = ref.read(speechDnaLanguageProvider);
    try {
      final raw = await ref
          .read(speechDnaApiProvider)
          .ingest(
            language: language,
            items: [for (final item in items) item.toJson()],
          );
      final result = SpeechDnaIngestResult.fromJson(raw);
      if (ref.mounted) {
        ref.invalidate(speechDnaOverviewProvider);
      }
      return result;
    } on Object catch (e, st) {
      _log.warning('speech dna ingest failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(lastError: e);
      }
      return null;
    }
  }

  Future<bool> saveToCraft(String sentence) async {
    final trimmed = sentence.trim();
    if (trimmed.isEmpty || state.savingToCraftSentence != null) return false;
    state = state.copyWith(
      savingToCraftSentence: trimmed,
      clearLastError: true,
    );
    try {
      final ok = await ref.read(speechDnaCraftSaverProvider)(trimmed);
      if (!ref.mounted) return ok;
      state = state.copyWith(
        clearSavingToCraftSentence: true,
        savedCraftSentences: ok
            ? {...state.savedCraftSentences, trimmed}
            : state.savedCraftSentences,
      );
      return ok;
    } on Object catch (e, st) {
      _log.warning('speech dna saveToCraft failed: $e', e, st);
      if (ref.mounted) {
        state = state.copyWith(clearSavingToCraftSentence: true, lastError: e);
      }
      return false;
    }
  }
}

final speechDnaControllerProvider =
    NotifierProvider<SpeechDnaController, SpeechDnaActionState>(
      SpeechDnaController.new,
    );
