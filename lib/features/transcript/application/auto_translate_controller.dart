/// On-demand per-line auto-translate for a media item's AI secondary track.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/subtitle/subtitle_markup_parser.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/transcript/application/active_transcript_provider.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_line_queue.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_track_helper.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_repository_provider.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';

part 'auto_translate_controller.g.dart';

final Logger _log = logNamed('auto_translate');

@riverpod
class AutoTranslateCtrl extends _$AutoTranslateCtrl {
  TranscriptRepository? _lastRepo;
  var _hydrateRunId = 0;
  final AutoTranslatePairCache _pairCache = AutoTranslatePairCache();

  late final AutoTranslateLineQueue _queue = AutoTranslateLineQueue(
    isLineFailed: (lineIndex) => state.isLineFailed(lineIndex),
    startTranslate: (lineIndex, {required bool forceRefresh}) =>
        unawaited(_translateLine(lineIndex, forceRefresh: forceRefresh)),
    currentCueAnchor: () =>
        ref.read(transcriptPlaybackHighlightProvider(mediaId)).cueIndex,
    publishInFlight: (inFlightIndexes) {
      if (!ref.mounted) return;
      state = state.copyWith(inFlightIndexes: inFlightIndexes);
    },
  );

  TranscriptRepository _repo() {
    final repo = ref.read(transcriptRepositoryProvider);
    if (_lastRepo == null) {
      ref.onDispose(() {
        final current = _lastRepo;
        if (current == null) return;
        unawaited(
          current.flushAutoTranslateWrites().catchError((
            Object e,
            StackTrace st,
          ) {
            _log.warning('auto-translate dispose flush failed', e, st);
          }),
        );
      });
    }
    _lastRepo = repo;
    return repo;
  }

  @override
  AutoTranslateUiState build(String mediaId) {
    _lastRepo = null;
    _hydrateRunId++;
    _pairCache.invalidate();
    ref.listen(activeTranscriptIdProvider(mediaId), (prev, next) {
      if (state.aiTranscriptId == null) return;
      if (state.status != AutoTranslateStatus.active) return;
      if (prev?.value != next.value) {
        unawaited(_handlePrimaryChanged());
      }
    });

    ref.listen(secondaryTranscriptIdProvider(mediaId), (prev, next) {
      if (state.aiTranscriptId == null &&
          next.value != null &&
          next.value != prev?.value) {
        unawaited(_hydrateIfAiSecondaryActive(secondaryId: next.value));
      }
      final aiId = state.aiTranscriptId;
      if (aiId == null) return;
      if (next.value != aiId && state.status == AutoTranslateStatus.active) {
        _clearInFlightTracking();
        state = state.copyWith(status: AutoTranslateStatus.idle);
      }
    });

    ref.listen(
      transcriptPlaybackHighlightProvider(mediaId).select((h) => h.cueIndex),
      (prev, next) {
        if (prev == next) return;
        if (state.status != AutoTranslateStatus.active) return;
        _queue.reprioritize(anchor: next);
      },
    );

    unawaited(_hydrateIfAiSecondaryActive());
    return const AutoTranslateUiState();
  }

  Future<void> _hydrateIfAiSecondaryActive({String? secondaryId}) async {
    final runId = ++_hydrateRunId;
    final id =
        secondaryId ?? ref.read(secondaryTranscriptIdProvider(mediaId)).value;
    if (id == null) return;

    final hydrated = await hydrateAiSecondaryTrack(
      repository: _repo(),
      secondaryId: id,
      readPrimaryId: () => ref.read(activeTranscriptIdProvider(mediaId)).value,
      isStale: () => !ref.mounted || runId != _hydrateRunId,
    );
    if (hydrated == null) return;

    state = state.copyWith(
      status: AutoTranslateStatus.active,
      clearBlockReason: true,
      aiTranscriptId: hydrated.aiId,
      primaryTranscriptId: hydrated.primaryId,
      sourceLanguage: hydrated.sourceLanguage,
      targetLanguage: hydrated.targetLanguage,
    );
  }

  /// Ensures the AI track exists and sets it as secondary. Does not translate
  /// lines — the transcript list requests each line when it enters the viewport.
  Future<void> selectAutoTranslate() async {
    final auth = ref.read(authCtrlProvider).valueOrNull;
    if (auth is! AuthSignedIn) {
      _block(AutoTranslateBlockReason.signedOut);
      return;
    }

    final native = ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    if (native == null || native.isEmpty) {
      _block(AutoTranslateBlockReason.noPrimary);
      return;
    }

    final selection = await prepareAutoTranslateTrack(
      repository: _repo(),
      mediaId: mediaId,
      targetLanguage: native,
    );
    if (!ref.mounted) return;
    final blockReason = selection.blockReason;
    if (blockReason != null) {
      _block(blockReason);
      return;
    }

    _queue.clearWaiting();
    _hydrateRunId++;
    state = state.copyWith(
      status: AutoTranslateStatus.active,
      clearBlockReason: true,
      aiTranscriptId: selection.aiId,
      primaryTranscriptId: selection.primaryId,
      sourceLanguage: selection.sourceLanguage,
      targetLanguage: native,
      failedLineIndexes: state.failedLineIndexes
          .where((i) => i >= 0 && i < selection.primaryLineCount)
          .toSet(),
    );
    captureAutoTranslateRequested(ref);
  }

  Future<void> _handlePrimaryChanged() async {
    final aiId = state.aiTranscriptId;
    final native = state.targetLanguage;
    if (aiId == null || native == null) return;

    final rebound = await rebindAutoTranslatePrimary(
      repository: _repo(),
      mediaId: mediaId,
      aiId: aiId,
      targetLanguage: native,
    );
    if (!ref.mounted) return;
    if (rebound == null) {
      _block(AutoTranslateBlockReason.noPrimary);
      return;
    }

    _clearInFlightTracking();
    _pairCache.invalidate();
    _hydrateRunId++;
    state = state.copyWith(
      status: AutoTranslateStatus.active,
      clearBlockReason: true,
      primaryTranscriptId: rebound.primaryId,
      sourceLanguage: rebound.sourceLanguage,
      failedLineIndexes: const {},
    );
  }

  /// Requests translation for a single cue when it becomes visible.
  /// Idempotent: no-op if cached, in-flight, failed, or Auto translate inactive.
  void requestTranslateLine(int lineIndex) {
    if (lineIndex < 0) return;
    if (state.status != AutoTranslateStatus.active) return;
    if (state.aiTranscriptId == null ||
        state.primaryTranscriptId == null ||
        state.targetLanguage == null) {
      return;
    }
    if (state.isLineFailed(lineIndex)) return;
    if (_queue.isInFlight(lineIndex) || state.isLineInFlight(lineIndex)) {
      return;
    }
    if (_queue.isWaiting(lineIndex)) return;

    final secondaryId = ref.read(secondaryTranscriptIdProvider(mediaId)).value;
    if (secondaryId != null && secondaryId != state.aiTranscriptId) return;

    if (!_queue.hasFreeSlot) {
      _enqueueWaiting(lineIndex);
      return;
    }

    unawaited(_translateLine(lineIndex, forceRefresh: false));
  }

  /// Re-translates a single cue (force-refresh). Preserves all other lines.
  Future<void> retranslateLine(int lineIndex) async {
    final current = state;
    final aiId = current.aiTranscriptId;
    final primaryId = current.primaryTranscriptId;
    if (aiId == null || primaryId == null) return;
    if (lineIndex < 0) return;
    if (current.status != AutoTranslateStatus.active) return;

    final cleared = await clearAutoTranslateLineForRetranslate(
      repository: _repo(),
      primaryId: primaryId,
      aiId: aiId,
      lineIndex: lineIndex,
    );
    if (!cleared || !ref.mounted) return;

    final latest = state;
    final nextFailed = Set<int>.from(latest.failedLineIndexes)
      ..remove(lineIndex);
    _queue.removeWaiting(lineIndex);
    _queue.markForceRefresh(lineIndex);
    state = latest.copyWith(failedLineIndexes: nextFailed);

    if (_queue.isInFlight(lineIndex)) return;
    if (!_queue.hasFreeSlot) {
      _enqueueWaiting(lineIndex, preferFront: true);
      return;
    }
    unawaited(_translateLine(lineIndex, forceRefresh: true));
  }

  void _enqueueWaiting(int lineIndex, {bool preferFront = false}) {
    _queue.enqueue(lineIndex, preferFront: preferFront);
    _queue.reprioritize();
  }

  bool _isSecondarySwitched(String aiId) {
    final secondary = ref.read(secondaryTranscriptIdProvider(mediaId)).value;
    return secondary != null && secondary != aiId;
  }

  Future<void> _translateLine(
    int lineIndex, {
    required bool forceRefresh,
  }) async {
    final initial = state;
    final aiId = initial.aiTranscriptId;
    final primaryId = initial.primaryTranscriptId;
    final targetLang = initial.targetLanguage;
    if (aiId == null || primaryId == null || targetLang == null) return;

    _queue.markInFlight(lineIndex);
    final useForce = forceRefresh || _queue.consumeForceRefresh(lineIndex);
    try {
      for (
        var attempt = 1;
        attempt <= kAutoTranslateMaxLineAttempts;
        attempt++
      ) {
        if (!ref.mounted) return;
        if (state.status != AutoTranslateStatus.active) return;
        if (_isSecondarySwitched(aiId)) return;

        final repository = _repo();
        final pair = await _loadVerifiedPair(
          repository,
          primaryId,
          aiId,
          lineIndex,
        );
        if (pair == null) return;

        final primaryLine = pair.primaryLines[lineIndex];
        final plain = plainTextFromSubtitleMarkup(primaryLine.text).trim();
        if (plain.isEmpty) return;

        final sourceKey = autoTranslateSourceKey(
          primaryText: primaryLine.text,
          sourceLanguage: pair.sourceLanguage,
          targetLanguage: targetLang,
        );

        if (!useForce &&
            await _tryReuseCachedTranslation(
              repository,
              pair,
              aiId,
              lineIndex,
              targetLang,
              sourceKey,
            )) {
          return;
        }

        final req = AutoTranslateLineAttempt(
          repository: repository,
          aiId: aiId,
          lineIndex: lineIndex,
          attempt: attempt,
          plainText: plain,
          sourceLanguage: pair.sourceLanguage,
          targetLanguage: targetLang,
          sourceKey: sourceKey,
          forceRefresh: useForce,
        );
        if (await _executeTranslationAttempt(req)) return;
      }
    } finally {
      _queue.releaseInFlight(lineIndex);
      if (ref.mounted) {
        _queue.drain();
      }
    }
  }

  Future<AutoTranslateVerifiedPair?> _loadVerifiedPair(
    TranscriptRepository repository,
    String primaryId,
    String aiId,
    int lineIndex,
  ) async {
    final result = await _pairCache.loadVerified(
      repository: repository,
      primaryId: primaryId,
      aiId: aiId,
      lineIndex: lineIndex,
    );
    if (result.stale) {
      if (!ref.mounted) return null;
      _block(AutoTranslateBlockReason.stalePrimary);
      return null;
    }
    return result.pair;
  }

  Future<bool> _tryReuseCachedTranslation(
    TranscriptRepository repository,
    AutoTranslateVerifiedPair pair,
    String aiId,
    int lineIndex,
    String targetLanguage,
    String sourceKey,
  ) => tryReuseAutoTranslateLine(
    repository: repository,
    pair: pair,
    aiId: aiId,
    lineIndex: lineIndex,
    targetLanguage: targetLanguage,
    sourceKey: sourceKey,
  );

  Future<bool> _executeTranslationAttempt(AutoTranslateLineAttempt req) async {
    final outcome = await runAutoTranslateAttempt(
      ref: ref,
      req: req,
      isSecondarySwitched: () => _isSecondarySwitched(req.aiId),
      log: _log,
    );
    switch (outcome) {
      case AutoTranslateAttemptDone():
        return true;
      case AutoTranslateAttemptRetry():
        return false;
      case AutoTranslateAttemptAuthFailed():
        if (!ref.mounted) return true;
        _block(AutoTranslateBlockReason.auth);
        return true;
      case AutoTranslateAttemptCreditsFailed(:final failure):
        if (!ref.mounted) return true;
        _block(AutoTranslateBlockReason.credits, creditsFailure: failure);
        return true;
      case AutoTranslateAttemptExhausted():
        if (!ref.mounted) return true;
        final latest = state;
        final nextFailed = Set<int>.from(latest.failedLineIndexes)
          ..add(req.lineIndex);
        state = latest.copyWith(failedLineIndexes: nextFailed);
        return true;
    }
  }

  void _clearInFlightTracking() {
    _queue.clear();
  }

  void _block(
    AutoTranslateBlockReason reason, {
    CreditsFailure? creditsFailure,
  }) {
    _queue.clearWaiting();
    state = state.copyWith(
      status: AutoTranslateStatus.blocked,
      blockReason: reason,
      creditsFailure: creditsFailure,
    );
  }
}
