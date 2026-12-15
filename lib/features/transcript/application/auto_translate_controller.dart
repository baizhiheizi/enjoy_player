/// On-demand per-line auto-translate for a media item's AI secondary track.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/logging/log.dart';
import '../domain/auto_translate.dart';
import 'active_transcript_provider.dart';
import 'auto_translate_hydrator.dart';
import 'auto_translate_line_queue.dart';
import 'auto_translate_line_runner.dart';
import 'transcript_playback_highlight_provider.dart';
import 'transcript_repository_provider.dart';

part 'auto_translate_controller.g.dart';

final Logger _log = logNamed('auto_translate');

@riverpod
class AutoTranslateCtrl extends _$AutoTranslateCtrl {
  final _flushHookRepos = <TranscriptRepository>[];

  late final AutoTranslateLineQueue _queue = AutoTranslateLineQueue(
    isLineFailed: (lineIndex) => state.isLineFailed(lineIndex),
    startTranslate: (lineIndex, {required bool forceRefresh}) => unawaited(
      _lineRunner.translateLine(lineIndex, forceRefresh: forceRefresh),
    ),
    currentCueAnchor: () =>
        ref.read(transcriptPlaybackHighlightProvider(mediaId)).cueIndex,
    publishInFlight: (inFlightIndexes) {
      if (!ref.mounted) return;
      state = state.copyWith(inFlightIndexes: inFlightIndexes);
    },
  );

  late final AutoTranslateHydrator _hydrator = AutoTranslateHydrator(
    ref: ref,
    mediaId: mediaId,
    repo: _repo,
    queue: _queue,
    getState: () => state,
    setState: (next) => state = next,
    block: _block,
    clearInFlightTracking: _clearInFlightTracking,
  );

  late final AutoTranslateLineRunner _lineRunner = AutoTranslateLineRunner(
    ref: ref,
    mediaId: mediaId,
    repo: _repo,
    queue: _queue,
    log: _log,
    getState: () => state,
    setState: (next) => state = next,
    block: _block,
    enqueueWaiting: _enqueueWaiting,
  );

  /// Repository access for this controller. Every distinct instance read
  /// here is registered for the disposal flush of its pending writes (issue
  /// #810 D1): the write buffer lives per repository, and the auth-scoped
  /// database can swap the provider's instance under a live controller.
  /// Kept out of [build] on purpose: the repository depends on the
  /// auth-scoped database, which is unavailable while signed out, and the
  /// transcript chrome builds this controller regardless of auth.
  TranscriptRepository _repo() {
    final repo = ref.read(transcriptRepositoryProvider);
    if (_flushHookRepos.isEmpty) {
      ref.onDispose(_flushRegisteredRepos);
    }
    if (!_flushHookRepos.contains(repo)) {
      _flushHookRepos.add(repo);
    }
    return repo;
  }

  void _flushRegisteredRepos() {
    for (final repo in _flushHookRepos) {
      unawaited(
        repo.flushAutoTranslateWrites().catchError((Object e, StackTrace st) {
          _log.warning('auto-translate dispose flush failed', e, st);
        }),
      );
    }
  }

  @override
  AutoTranslateUiState build(String mediaId) {
    _hydrator.bumpRunId();
    ref.listen(activeTranscriptIdProvider(mediaId), (prev, next) {
      if (state.aiTranscriptId == null) return;
      if (state.status != AutoTranslateStatus.active) return;
      if (prev?.value != next.value) {
        unawaited(_hydrator.handlePrimaryChanged());
      }
    });

    ref.listen(secondaryTranscriptIdProvider(mediaId), (prev, next) {
      if (state.aiTranscriptId == null &&
          next.value != null &&
          next.value != prev?.value) {
        unawaited(
          _hydrator.hydrateIfAiSecondaryActive(secondaryId: next.value),
        );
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

    unawaited(_hydrator.hydrateIfAiSecondaryActive());
    return const AutoTranslateUiState();
  }

  /// Ensures the AI track exists and sets it as secondary. Does not translate
  /// lines — the transcript list requests each line when it enters the viewport.
  Future<void> selectAutoTranslate() => _hydrator.selectAutoTranslate();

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

    unawaited(_lineRunner.translateLine(lineIndex, forceRefresh: false));
  }

  /// Re-translates a single cue (force-refresh). Preserves all other lines.
  Future<void> retranslateLine(int lineIndex) =>
      _lineRunner.retranslateLine(lineIndex);

  /// Queues [lineIndex] and reorders the waiting lines around the playback
  /// anchor, dropping the ones the user seeked away from.
  void _enqueueWaiting(int lineIndex, {bool preferFront = false}) {
    _queue.enqueue(lineIndex, preferFront: preferFront);
    _queue.reprioritize();
  }

  void _clearInFlightTracking() {
    _queue.clear();
  }

  void _block(
    AutoTranslateBlockReason reason, {
    CreditsFailure? creditsFailure,
  }) {
    state = state.copyWith(
      status: AutoTranslateStatus.blocked,
      blockReason: reason,
      creditsFailure: creditsFailure,
    );
  }
}
