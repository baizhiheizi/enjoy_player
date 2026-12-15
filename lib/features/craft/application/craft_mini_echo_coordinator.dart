/// Mini-Echo capture and assessment: recording a take, retaining it through
/// [CraftTakeStore], scoring it, and discarding stale, deleted, or
/// reference-changed results.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:uuid/uuid.dart';

import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_request.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_result.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_guard.dart';
import 'package:enjoy_player/features/craft/application/craft_capture_session.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_mini_echo_scope.dart';
import 'package:enjoy_player/features/craft/application/craft_take_store.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

export 'package:enjoy_player/features/craft/application/craft_mini_echo_scope.dart';

final _echoLog = logNamed('craft.miniEcho');

final class CraftMiniEchoCoordinator {
  CraftMiniEchoCoordinator({required this.scope});

  final CraftMiniEchoScope scope;

  static const _uuid = Uuid();

  final _guard = CraftCaptureGuard();
  CraftCaptureSession? _capture;
  bool _isStopping = false;
  String? _referenceEntryId;
  CraftVariant? _referenceVariant;
  String? _referenceText;

  CraftCaptureSession get _channel => _capture ??= scope.newCaptureChannel();

  /// Whether a Mini-Echo stop started by this coordinator is in flight.
  bool get isStoppingEcho => _isStopping;

  void _update(CraftEntriesState Function(CraftEntriesState current) patch) =>
      scope.updateState(patch);

  Future<void> start(CraftEntryModel entry) async {
    final state = scope.readState();
    if (craftIsEchoCaptureBusy(
      state,
      isStoppingEcho: _isStopping,
      isStoppingVoice: scope.isStoppingVoice(),
    )) {
      return;
    }
    scope.focusEntry(entry.id);
    final generation = _guard.begin(userId: scope.readCurrentUserId());
    final channel = _channel;
    _referenceEntryId = entry.id;
    _referenceVariant = entry.activeVariant;
    _referenceText = entry.activeText;
    _update(
      (state) =>
          state.copyWith(startingEchoEntryId: entry.id, clearFailure: true),
    );
    scope.syncCaptureActive();
    await scope.stopPlayback();
    await scope.stopTakePreview();
    if (!_guard.isGenerationCurrent(generation, isMounted: scope.isMounted)) {
      return;
    }
    final MicCaptureSession mic;
    try {
      mic = await channel.start(
        filename:
            'craft_echo_${CraftTakeStore.safeComponent(entry.id)}_${_uuid.v4()}.wav',
      );
    } on Object catch (e, st) {
      if (!_guard.isGenerationCurrent(generation, isMounted: scope.isMounted)) {
        return;
      }
      _echoLog.warning('startMiniEcho failed: $e', e, st);
      _update(
        (state) => state.copyWith(
          clearStartingEchoEntryId: true,
          failure: const CraftAsrFailure(),
        ),
      );
      scope.syncCaptureActive();
      return;
    }
    if (!scope.isMounted()) {
      await mic.cancel();
      await mic.dispose();
      return;
    }
    if (generation != _guard.generation ||
        scope.readState().startingEchoEntryId != entry.id) {
      await channel.cancelMic(mic);
      return;
    }
    _update(
      (state) => state.copyWith(
        recordingEchoEntryId: entry.id,
        clearStartingEchoEntryId: true,
      ),
    );
    scope.syncCaptureActive();
  }

  Future<void> cancel(String entryId) async {
    if (scope.readState().startingEchoEntryId == entryId) {
      _guard.bumpGeneration();
      _guard.clearUser();
      _update((state) => state.copyWith(clearStartingEchoEntryId: true));
      scope.syncCaptureActive();
      return;
    }
    if (scope.readState().recordingEchoEntryId != entryId) return;
    _guard.clearUser();
    _isStopping = true;
    _update((state) => state.copyWith(clearRecordingEchoEntryId: true));
    scope.syncCaptureActive();
    try {
      await _channel.cancel();
    } finally {
      _isStopping = false;
      scope.syncCaptureActive();
    }
  }

  Future<CraftMiniEchoFeedback?> stopAndAssess(CraftEntryModel entry) async {
    final state = scope.readState();
    if (state.recordingEchoEntryId != entry.id) return null;
    if (state.assessingEchoEntryId != null || _isStopping) return null;
    scope.focusEntry(entry.id);
    final originatingUserId = _guard.captureUserId ?? scope.readCurrentUserId();
    _guard.clearUser();
    final referenceVariant = _referenceEntryId == entry.id
        ? (_referenceVariant ?? entry.activeVariant)
        : entry.activeVariant;
    final referenceText = _referenceEntryId == entry.id
        ? (_referenceText ?? entry.textForVariant(referenceVariant))
        : entry.textForVariant(referenceVariant);
    _isStopping = true;
    _update(
      (state) => state.copyWith(
        clearRecordingEchoEntryId: true,
        assessingEchoEntryId: entry.id,
        echoFeedbackByEntry: {...state.echoFeedbackByEntry}..remove(entry.id),
      ),
    );
    scope.syncCaptureActive();
    String? wavPath;
    try {
      try {
        wavPath = await _channel.stop();
      } finally {
        _isStopping = false;
        scope.syncCaptureActive();
      }
      if (!scope.isMounted() ||
          originatingUserId == null ||
          scope.readCurrentUserId() != originatingUserId) {
        return null;
      }
      if (wavPath == null || wavPath.isEmpty) {
        return null;
      }

      final retainedPath = await scope.retainTake(
        entry.id,
        wavPath,
        userId: originatingUserId,
      );
      if (!scope.isMounted() ||
          retainedPath == null ||
          scope.readCurrentUserId() != originatingUserId) {
        return null;
      }
      await scope.readDatabase().craftEntryDao.updateLastAssessment(
        entry.id,
        assessmentJson: null,
        assessmentVariant: referenceVariant.wireName,
        takePath: retainedPath,
      );
      final feedback = await _assessTake(
        entry,
        retainedPath,
        takePath: retainedPath,
        referenceVariant: referenceVariant,
        referenceText: referenceText,
        originatingUserId: originatingUserId,
      );
      if (feedback == null && scope.readCurrentUserId() == originatingUserId) {
        scope.updateKnownEntry(
          entry.copyWith(
            clearLastAssessment: true,
            lastAssessmentVariant: referenceVariant,
            lastTakePath: retainedPath,
          ),
        );
      }
      return feedback;
    } finally {
      await deleteFileIfExists(wavPath, log: _echoLog);
      if (scope.isMounted() &&
          scope.readState().assessingEchoEntryId == entry.id) {
        _update((state) => state.copyWith(clearAssessingEchoEntryId: true));
      }
    }
  }

  Future<CraftMiniEchoFeedback?> assessRetained(CraftEntryModel entry) async {
    if (entry.lastAssessmentVariant != null &&
        entry.lastAssessmentVariant != entry.activeVariant) {
      return null;
    }
    final state = scope.readState();
    if (craftIsEchoCaptureBusy(
      state,
      isStoppingEcho: _isStopping,
      isStoppingVoice: scope.isStoppingVoice(),
    )) {
      return null;
    }
    final takePath =
        scope.readState().echoFeedbackByEntry[entry.id]?.takePath ??
        entry.lastTakePath ??
        scope.readKnownEntry(entry.id)?.lastTakePath;
    if (takePath == null || takePath.isEmpty) return null;
    final originatingUserId = scope.readCurrentUserId();
    if (originatingUserId == null) return null;
    scope.focusEntry(entry.id);
    _update(
      (state) =>
          state.copyWith(assessingEchoEntryId: entry.id, clearFailure: true),
    );
    try {
      if (!await File(takePath).exists()) return null;
      if (!scope.isMounted() ||
          scope.readCurrentUserId() != originatingUserId) {
        return null;
      }
      final variant = entry.lastAssessmentVariant ?? entry.activeVariant;
      return await _assessTake(
        entry,
        takePath,
        takePath: takePath,
        referenceVariant: variant,
        referenceText: entry.textForVariant(variant),
        originatingUserId: originatingUserId,
      );
    } finally {
      if (scope.isMounted() &&
          scope.readState().assessingEchoEntryId == entry.id) {
        _update((state) => state.copyWith(clearAssessingEchoEntryId: true));
      }
    }
  }

  Future<CraftMiniEchoFeedback?> _assessTake(
    CraftEntryModel entry,
    String audioPath, {
    required String? takePath,
    required CraftVariant referenceVariant,
    required String referenceText,
    required String originatingUserId,
  }) async {
    try {
      if (scope.readCurrentUserId() != originatingUserId) return null;
      final AssessmentResult result;
      try {
        result = await scope.readAssessmentService().assess(
          AssessmentRequest(
            audioPath: audioPath,
            referenceText: referenceText,
            language: entry.targetLanguage,
          ),
        );
      } on Object catch (e, st) {
        _echoLog.warning('Mini-Echo assessment failed: $e', e, st);
        if (scope.isMounted() &&
            scope.readCurrentUserId() == originatingUserId) {
          _update(
            (state) =>
                state.copyWith(failure: mapCraftFailure(e, isVoice: true)),
          );
        }
        return null;
      }
      if (!scope.isMounted()) return null;
      if (scope.readCurrentUserId() != originatingUserId) {
        _echoLog.info('discarding Mini-Echo result after account switch');
        return null;
      }
      final dao = scope.readDatabase().craftEntryDao;
      final row = await dao.getById(entry.id);
      if (row == null || row.deletedAt != null) {
        _echoLog.info('discarding Mini-Echo result for deleted entry');
        return null;
      }
      final current = CraftEntryModel.fromRow(row);
      if (current.textForVariant(referenceVariant) != referenceText) {
        _echoLog.info('discarding Mini-Echo result after reference change');
        return null;
      }
      final feedback = craftMiniEchoFeedbackFromDetail(
        entryId: entry.id,
        variant: referenceVariant,
        detail: result.detail,
        takePath: takePath,
        referenceText: referenceText,
      );
      final assessmentJson = jsonEncode(result.rawJson);
      final now = DateTime.now().toUtc();
      final affected = await dao.updateMiniEchoResult(
        entry.id,
        score: feedback.score,
        assessmentJson: assessmentJson,
        assessmentVariant: referenceVariant.wireName,
        takePath: takePath,
        updatedAt: now,
      );
      if (affected == 0) {
        _echoLog.info('discarding Mini-Echo result: entry no longer live');
        return null;
      }
      final prevBest = current.bestPronunciationScore;
      final nextBest = prevBest == null || feedback.score > prevBest
          ? feedback.score
          : prevBest;
      final updated = current.copyWith(
        bestPronunciationScore: nextBest,
        practiceCount: current.practiceCount + 1,
        clearLastAssessment: true,
        lastAssessmentJson: assessmentJson,
        lastAssessmentVariant: referenceVariant,
        lastTakePath: takePath,
        updatedAt: now,
      );
      scope.updateKnownEntry(updated);
      unawaited(
        scope.enqueueSync(
          SyncEntityType.craftEntry,
          entry.id,
          SyncAction.update,
        ),
      );
      if (!scope.isMounted()) return feedback;
      _update(
        (state) => state.copyWith(
          echoFeedbackByEntry: {
            ...state.echoFeedbackByEntry,
            entry.id: feedback,
          },
        ),
      );
      return feedback;
    } on Object catch (e, st) {
      _echoLog.warning('Mini-Echo result persist failed: $e', e, st);
      if (scope.isMounted()) {
        _update(
          (state) => state.copyWith(failure: mapCraftFailure(e, isVoice: true)),
        );
      }
      return null;
    }
  }

  /// Releases the capture channel and clears the stopping flag.
  Future<void> dispose() async {
    _isStopping = false;
    await _capture?.dispose();
    _capture = null;
  }
}
