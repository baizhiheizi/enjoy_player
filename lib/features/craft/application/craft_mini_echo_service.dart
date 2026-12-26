/// Mini-Echo pronunciation assessment lifecycle.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_request.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_result.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_mini_echo_take_preview.dart';
import 'package:enjoy_player/features/craft/application/craft_mini_echo_take_store.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

export 'package:enjoy_player/features/craft/application/craft_mini_echo_take_preview.dart';
export 'package:enjoy_player/features/craft/application/craft_mini_echo_take_store.dart';

final _echoLog = logNamed('craft.miniEcho');

final class CraftMiniEchoService {
  CraftMiniEchoService({
    required this.env,
    required this.takes,
    required this.preview,
    required this._readAssessmentService,
    required this._focusEntry,
    required this._updateKnownEntry,
    required this._isCaptureBusy,
  });

  final CraftSessionEnv env;
  final CraftMiniEchoTakeStore takes;
  final CraftMiniEchoTakePreview preview;
  final AssessmentService Function() _readAssessmentService;
  final void Function(String entryId) _focusEntry;
  final void Function(CraftEntryModel entry) _updateKnownEntry;
  final bool Function() _isCaptureBusy;

  String? _assessingEntryId;

  bool get isAssessing => _assessingEntryId != null;

  Future<T?> _withAssessing<T>(
    String entryId,
    Future<T?> Function() action, {
    bool manage = true,
    bool clearFeedback = false,
    bool clearFailure = false,
  }) async {
    if (!manage) return action();
    _assessingEntryId = entryId;
    env.patchState(
      (state) => state.copyWith(
        assessingEchoEntryId: entryId,
        clearFailure: clearFailure,
        echoFeedbackByEntry: clearFeedback
            ? ({...state.echoFeedbackByEntry}..remove(entryId))
            : null,
      ),
    );
    try {
      return await action();
    } finally {
      _assessingEntryId = null;
      if (env.isMounted) {
        env.patchState(
          (state) => state.assessingEchoEntryId == entryId
              ? state.copyWith(clearAssessingEchoEntryId: true)
              : state,
        );
      }
    }
  }

  Future<CraftMiniEchoFeedback?> stopAndAssess(
    CraftEntryModel entry, {
    required bool Function() isRecordingEntry,
    required Future<CraftCapturedEchoTake?> Function() stopCapture,
  }) async {
    if (!isRecordingEntry() || _assessingEntryId != null) return null;
    _focusEntry(entry.id);
    return _withAssessing(entry.id, () async {
      final captured = await stopCapture();
      if (captured == null) return null;
      return assessRecordedTake(
        entry,
        wavPath: captured.wavPath,
        originatingUserId: captured.originatingUserId,
        referenceVariant: captured.referenceVariant,
        referenceText: captured.referenceText,
      );
    }, clearFeedback: true);
  }

  Future<CraftMiniEchoFeedback?> assessRecordedTake(
    CraftEntryModel entry, {
    required String wavPath,
    required String originatingUserId,
    CraftVariant? referenceVariant,
    String? referenceText,
  }) => _withAssessing(
    entry.id,
    () async {
      final currentSession = env.guard(originatingUserId);
      final variant = referenceVariant ?? entry.activeVariant;
      final refText = referenceText ?? entry.textForVariant(variant);
      try {
        if (!currentSession()) return null;
        final retainedPath = await takes.retainEchoTake(
          entry.id,
          wavPath,
          userId: originatingUserId,
        );
        if (retainedPath == null || !currentSession()) return null;
        await env.readDatabase().craftEntryDao.updateLastAssessment(
          entry.id,
          assessmentJson: null,
          assessmentVariant: variant.wireName,
          takePath: retainedPath,
        );
        if (!currentSession()) return null;
        final feedback = await _assessTake(
          entry,
          retainedPath,
          referenceVariant: variant,
          referenceText: refText,
          currentSession: currentSession,
        );
        if (feedback == null && currentSession()) {
          _updateKnownEntry(
            entry.copyWith(
              clearLastAssessment: true,
              lastAssessmentVariant: variant,
              lastTakePath: retainedPath,
            ),
          );
        }
        return feedback;
      } finally {
        await deleteFileIfExists(wavPath, log: _echoLog);
      }
    },
    manage: _assessingEntryId == null,
    clearFeedback: true,
  );

  Future<CraftMiniEchoFeedback?> assessRetained(CraftEntryModel entry) async {
    if (_isCaptureBusy() ||
        _assessingEntryId != null ||
        (entry.lastAssessmentVariant != null &&
            entry.lastAssessmentVariant != entry.activeVariant)) {
      return null;
    }
    final takePath = takes.takePathFor(entry);
    final originatingUserId = env.currentUserId;
    if (takePath == null || takePath.isEmpty || originatingUserId == null) {
      return null;
    }
    final currentSession = env.guard(originatingUserId);
    _focusEntry(entry.id);
    return _withAssessing(entry.id, () async {
      if (!await File(takePath).exists() || !currentSession()) return null;
      final variant = entry.lastAssessmentVariant ?? entry.activeVariant;
      return _assessTake(
        entry,
        takePath,
        referenceVariant: variant,
        referenceText: entry.textForVariant(variant),
        currentSession: currentSession,
      );
    }, clearFailure: true);
  }

  void _reportFailure(
    String label,
    Object e,
    StackTrace st,
    bool Function() ok,
  ) {
    _echoLog.warning('$label: $e', e, st);
    if (ok()) {
      env.patchState(
        (s) => s.copyWith(failure: mapCraftFailure(e, isVoice: true)),
      );
    }
  }

  bool _discardIf(bool condition, String reason) {
    if (!condition) return false;
    _echoLog.info('discarding Mini-Echo result$reason');
    return true;
  }

  Future<CraftMiniEchoFeedback?> _assessTake(
    CraftEntryModel entry,
    String takePath, {
    required CraftVariant referenceVariant,
    required String referenceText,
    required bool Function() currentSession,
  }) async {
    try {
      if (!currentSession()) return null;
      final AssessmentResult result;
      try {
        result = await _readAssessmentService().assess(
          AssessmentRequest(
            audioPath: takePath,
            referenceText: referenceText,
            language: entry.targetLanguage,
          ),
        );
      } on Object catch (e, st) {
        _reportFailure('Mini-Echo assessment failed', e, st, currentSession);
        return null;
      }
      if (!env.isMounted ||
          _discardIf(!currentSession(), ' after account switch')) {
        return null;
      }
      final dao = env.readDatabase().craftEntryDao;
      final row = await dao.getById(entry.id);
      if (!currentSession()) return null;
      if (row == null || row.deletedAt != null) {
        _echoLog.info('discarding Mini-Echo result for deleted entry');
        return null;
      }
      final current = CraftEntryModel.fromRow(row);
      if (_discardIf(
        current.textForVariant(referenceVariant) != referenceText,
        ' after reference change',
      )) {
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
      if (!currentSession() ||
          _discardIf(affected == 0, ': entry no longer live')) {
        return null;
      }
      final prevBest = current.bestPronunciationScore;
      _updateKnownEntry(
        current.copyWith(
          bestPronunciationScore: prevBest == null || feedback.score > prevBest
              ? feedback.score
              : prevBest,
          practiceCount: current.practiceCount + 1,
          clearLastAssessment: true,
          lastAssessmentJson: assessmentJson,
          lastAssessmentVariant: referenceVariant,
          lastTakePath: takePath,
          updatedAt: now,
        ),
      );
      unawaited(
        env.enqueueSync(SyncEntityType.craftEntry, entry.id, SyncAction.update),
      );
      if (!env.isMounted) return feedback;
      env.patchState(
        (s) => s.copyWith(
          echoFeedbackByEntry: {...s.echoFeedbackByEntry, entry.id: feedback},
        ),
      );
      return feedback;
    } on Object catch (e, st) {
      _reportFailure('Mini-Echo result persist failed', e, st, currentSession);
      return null;
    }
  }

  Future<void> dispose() async {
    _assessingEntryId = null;
    takes.dispose();
    await preview.dispose();
  }
}
