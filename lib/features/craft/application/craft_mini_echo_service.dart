/// Retained Mini-Echo take files, take preview playback, and pronunciation
/// assessment lifecycle.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_request.dart';
import 'package:enjoy_player/features/ai/domain/models/assessment_result.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

final _echoLog = logNamed('craft.miniEcho');
final _takeLog = logNamed('craft.takes');
final _takePreviewLog = logNamed('craft.takePlayback');

final RegExp _unsafePathCharPattern = RegExp(r'[^A-Za-z0-9_-]');

typedef CraftCapturedEchoTake = ({
  String wavPath,
  String originatingUserId,
  CraftVariant referenceVariant,
  String referenceText,
});

final class CraftMiniEchoService {
  CraftMiniEchoService({
    required this.env,
    required this._readPreviewPlayer,
    required this._readAssessmentService,
    required this._stopCardPlayback,
    required this._focusEntry,
    required this._readKnownEntry,
    required this._updateKnownEntry,
    required this._isCaptureBusy,
    required this._hasPendingTombstoneTimer,
    required this._recoverPendingTombstones,
    Future<Directory> Function()? resolveSupportDirectory,
  }) : _resolveSupportDirectory =
           resolveSupportDirectory ?? getApplicationSupportDirectory;

  final CraftSessionEnv env;
  final RecordingPreviewPlayback Function() _readPreviewPlayer;
  final AssessmentService Function() _readAssessmentService;
  final Future<void> Function() _stopCardPlayback;
  final void Function(String entryId) _focusEntry;
  final CraftEntryModel? Function(String entryId) _readKnownEntry;
  final void Function(CraftEntryModel entry) _updateKnownEntry;
  final bool Function() _isCaptureBusy;
  final bool Function(String entryId) _hasPendingTombstoneTimer;
  final Future<void> Function(String userId, AppDatabase db)
  _recoverPendingTombstones;
  final Future<Directory> Function() _resolveSupportDirectory;

  final Map<String, ({String? userId, String? takePath})>
  _pendingDeletedTakePaths = {};
  final Map<String, String> _liveTakePathByEntry = {};

  RecordingPreviewPlayback? _takePreview;
  StreamSubscription<bool>? _takePlayingSub;
  int _previewGeneration = 0;
  String? _playingTakeEntryId;
  String? _assessingEntryId;

  bool get isAssessing => _assessingEntryId != null;

  String? liveTakePathFor(String entryId) => _liveTakePathByEntry[entryId];

  String? takePathFor(CraftEntryModel entry) {
    final live = _liveTakePathByEntry[entry.id];
    if (live != null && live.isNotEmpty) return live;
    final direct = entry.lastTakePath;
    if (direct != null && direct.isNotEmpty) return direct;
    final known = _readKnownEntry(entry.id)?.lastTakePath;
    return (known != null && known.isNotEmpty) ? known : null;
  }

  static String safeComponent(String value) {
    final sanitized = value.replaceAll(_unsafePathCharPattern, '_');
    return sanitized.isEmpty ? 'entry' : sanitized;
  }

  void clearLiveTakes() {
    _liveTakePathByEntry.clear();
  }

  void recordPendingDelete(String entryId, {String? userId, String? takePath}) {
    _liveTakePathByEntry.remove(entryId);
    _pendingDeletedTakePaths[entryId] = (userId: userId, takePath: takePath);
  }

  void clearPendingDelete(String entryId) {
    _pendingDeletedTakePaths.remove(entryId);
  }

  Future<Directory> userTakesDirectory(String userId) async {
    final support = await _resolveSupportDirectory();
    return Directory(
      p.join(support.path, 'craft_takes', safeComponent(userId)),
    );
  }

  Future<String> retainedTakePath(
    String entryId, {
    required String userId,
  }) async {
    final dir = await userTakesDirectory(userId);
    return p.join(dir.path, 'craft_echo_${safeComponent(entryId)}.wav');
  }

  /// Copies [tempPath] into the retained location for [entryId] via a staged
  /// `.part` file, so a failed copy never damages the previous take.
  Future<String?> retainEchoTake(
    String entryId,
    String tempPath, {
    required String userId,
  }) async {
    if (env.currentUserId != userId) return null;
    String? stagedPath;
    try {
      final destPath = await retainedTakePath(entryId, userId: userId);
      stagedPath = '$destPath.part';
      final staged = File(stagedPath);
      await staged.parent.create(recursive: true);
      await File(tempPath).copy(staged.path);
      if (!env.isMounted || env.currentUserId != userId) {
        await deleteFileIfExists(stagedPath, log: _takeLog);
        return null;
      }
      final dest = File(destPath);
      if (await dest.exists()) await dest.delete();
      await staged.rename(destPath);
      _liveTakePathByEntry[entryId] = destPath;
      return destPath;
    } on Object catch (e, st) {
      _takeLog.warning('retain Mini-Echo take failed: $e', e, st);
      await deleteFileIfExists(stagedPath, log: _takeLog);
      return null;
    }
  }

  Future<void> deleteRetainedTakeFile(String entryId) async {
    try {
      _liveTakePathByEntry.remove(entryId);
      final pending = _pendingDeletedTakePaths.remove(entryId);
      final recordedPath = pending?.takePath;
      if (recordedPath != null && recordedPath.isNotEmpty) {
        await deleteFileIfExists(recordedPath, log: _takeLog);
        return;
      }
      final ownerUserId = pending?.userId ?? env.currentUserId;
      if (ownerUserId == null) return;
      await deleteFileIfExists(
        await retainedTakePath(entryId, userId: ownerUserId),
        log: _takeLog,
      );
    } on Object catch (e, st) {
      _takeLog.warning('delete retained Mini-Echo take failed: $e', e, st);
    }
  }

  Future<void> deleteRetainedTake(
    CraftEntryModel entry, {
    String? feedbackTakePath,
  }) async {
    _liveTakePathByEntry.remove(entry.id);
    final path = entry.lastTakePath ?? feedbackTakePath;
    if (path == null || path.isEmpty) return;
    await deleteFileIfExists(path, log: _takeLog);
  }

  Future<void> sweepOrphanedTakes() async {
    final userId = env.currentUserId;
    if (userId == null || !env.isMounted) return;
    final db = env.readDatabase();
    try {
      await _recoverPendingTombstones(userId, db);
      if (!env.isMounted || env.currentUserId != userId) return;
      final dir = await userTakesDirectory(userId);
      if (!await dir.exists()) return;
      final referenced = <String>{
        for (final path in await db.craftEntryDao.listTakePaths())
          p.basename(path),
        for (final entry in _pendingDeletedTakePaths.entries)
          if (_hasPendingTombstoneTimer(entry.key) &&
              entry.value.userId == userId &&
              entry.value.takePath != null &&
              entry.value.takePath!.isNotEmpty)
            p.basename(entry.value.takePath!),
      };
      if (!env.isMounted || env.currentUserId != userId) return;
      await for (final entity in dir.list()) {
        if (!env.isMounted || env.currentUserId != userId) return;
        if (entity is! File) continue;
        final name = p.basename(entity.path);
        final isTake = name.endsWith('.wav') || name.endsWith('.wav.part');
        if (isTake && !referenced.contains(name)) {
          await deleteFileIfExists(entity.path, log: _takeLog);
        }
      }
    } on Object catch (e, st) {
      _takeLog.fine('sweep orphaned Mini-Echo takes failed: $e', e, st);
    }
  }

  Future<CraftMiniEchoFeedback?> stopAndAssess(
    CraftEntryModel entry, {
    required bool Function() isRecordingEntry,
    required Future<CraftCapturedEchoTake?> Function() stopCapture,
  }) async {
    if (!isRecordingEntry() || _assessingEntryId != null) return null;
    _focusEntry(entry.id);
    _assessingEntryId = entry.id;
    env.patchState(
      (state) => state.copyWith(
        assessingEchoEntryId: entry.id,
        echoFeedbackByEntry: {...state.echoFeedbackByEntry}..remove(entry.id),
      ),
    );
    try {
      final captured = await stopCapture();
      if (captured == null) return null;
      return await assessRecordedTake(
        entry,
        wavPath: captured.wavPath,
        originatingUserId: captured.originatingUserId,
        referenceVariant: captured.referenceVariant,
        referenceText: captured.referenceText,
      );
    } finally {
      _assessingEntryId = null;
      if (env.isMounted) {
        env.patchState(
          (state) => state.assessingEchoEntryId == entry.id
              ? state.copyWith(clearAssessingEchoEntryId: true)
              : state,
        );
      }
    }
  }

  Future<CraftMiniEchoFeedback?> assessRecordedTake(
    CraftEntryModel entry, {
    required String wavPath,
    required String originatingUserId,
    CraftVariant? referenceVariant,
    String? referenceText,
  }) async {
    final variant = referenceVariant ?? entry.activeVariant;
    final refText = referenceText ?? entry.textForVariant(variant);
    final managesAssessing = _assessingEntryId == null;
    if (managesAssessing) {
      _assessingEntryId = entry.id;
      env.patchState(
        (state) => state.copyWith(
          assessingEchoEntryId: entry.id,
          echoFeedbackByEntry: {...state.echoFeedbackByEntry}..remove(entry.id),
        ),
      );
    }
    try {
      if (!env.isMounted || env.currentUserId != originatingUserId) {
        return null;
      }
      final retainedPath = await retainEchoTake(
        entry.id,
        wavPath,
        userId: originatingUserId,
      );
      if (!env.isMounted ||
          retainedPath == null ||
          env.currentUserId != originatingUserId) {
        return null;
      }
      await env.readDatabase().craftEntryDao.updateLastAssessment(
        entry.id,
        assessmentJson: null,
        assessmentVariant: variant.wireName,
        takePath: retainedPath,
      );
      if (!env.isMounted || env.currentUserId != originatingUserId) {
        return null;
      }
      final feedback = await _assessTake(
        entry,
        retainedPath,
        takePath: retainedPath,
        referenceVariant: variant,
        referenceText: refText,
        originatingUserId: originatingUserId,
      );
      if (feedback == null && env.currentUserId == originatingUserId) {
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
      if (managesAssessing) {
        _assessingEntryId = null;
        if (env.isMounted) {
          env.patchState(
            (state) => state.assessingEchoEntryId == entry.id
                ? state.copyWith(clearAssessingEchoEntryId: true)
                : state,
          );
        }
      }
    }
  }

  Future<CraftMiniEchoFeedback?> assessRetained(CraftEntryModel entry) async {
    if (entry.lastAssessmentVariant != null &&
        entry.lastAssessmentVariant != entry.activeVariant) {
      return null;
    }
    if (_isCaptureBusy() || _assessingEntryId != null) {
      return null;
    }
    final takePath = takePathFor(entry);
    if (takePath == null || takePath.isEmpty) return null;
    final originatingUserId = env.currentUserId;
    if (originatingUserId == null) return null;
    _focusEntry(entry.id);
    _assessingEntryId = entry.id;
    env.patchState(
      (state) =>
          state.copyWith(assessingEchoEntryId: entry.id, clearFailure: true),
    );
    try {
      if (!await File(takePath).exists()) return null;
      if (!env.isMounted || env.currentUserId != originatingUserId) {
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
      _assessingEntryId = null;
      if (env.isMounted) {
        env.patchState(
          (state) => state.assessingEchoEntryId == entry.id
              ? state.copyWith(clearAssessingEchoEntryId: true)
              : state,
        );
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
      if (env.currentUserId != originatingUserId) return null;
      final AssessmentResult result;
      try {
        result = await _readAssessmentService().assess(
          AssessmentRequest(
            audioPath: audioPath,
            referenceText: referenceText,
            language: entry.targetLanguage,
          ),
        );
      } on Object catch (e, st) {
        _echoLog.warning('Mini-Echo assessment failed: $e', e, st);
        if (env.isMounted && env.currentUserId == originatingUserId) {
          env.patchState(
            (state) =>
                state.copyWith(failure: mapCraftFailure(e, isVoice: true)),
          );
        }
        return null;
      }
      if (!env.isMounted) return null;
      if (env.currentUserId != originatingUserId) {
        _echoLog.info('discarding Mini-Echo result after account switch');
        return null;
      }
      final dao = env.readDatabase().craftEntryDao;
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
      _updateKnownEntry(updated);
      unawaited(
        env.enqueueSync(SyncEntityType.craftEntry, entry.id, SyncAction.update),
      );
      if (!env.isMounted) return feedback;
      env.patchState(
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
      if (env.isMounted) {
        env.patchState(
          (state) => state.copyWith(failure: mapCraftFailure(e, isVoice: true)),
        );
      }
      return null;
    }
  }

  RecordingPreviewPlayback _ensureTakePreview() {
    final existing = _takePreview;
    if (existing != null) return existing;
    final preview = _readPreviewPlayer();
    _takePreview = preview;
    _takePlayingSub = preview.playing.listen((playing) {
      if (!env.isMounted || playing) return;
      if (_playingTakeEntryId != null) {
        _playingTakeEntryId = null;
        env.patchState(
          (state) => state.copyWith(clearPlayingTakeEntryId: true),
        );
      }
    });
    return preview;
  }

  Future<void> stopTakePreview() async {
    _previewGeneration++;
    _playingTakeEntryId = null;
    final preview = _takePreview;
    if (preview == null) return;
    await preview.stop();
    if (env.isMounted) {
      env.patchState(
        (state) => state.playingTakeEntryId == null
            ? state
            : state.copyWith(clearPlayingTakeEntryId: true),
      );
    }
  }

  Future<void> toggleTakePreview(CraftEntryModel entry) async {
    _focusEntry(entry.id);
    final generation = ++_previewGeneration;
    final userId = env.currentUserId;
    await _stopCardPlayback();
    if (!env.isMounted ||
        generation != _previewGeneration ||
        env.currentUserId != userId) {
      return;
    }
    final takePath = takePathFor(entry);
    if (takePath == null || takePath.isEmpty) return;
    if (!await File(takePath).exists()) return;
    if (!env.isMounted ||
        generation != _previewGeneration ||
        env.currentUserId != userId) {
      return;
    }
    final preview = _ensureTakePreview();
    try {
      if (_playingTakeEntryId == entry.id &&
          preview.loadedPath != null &&
          p.equals(p.absolute(preview.loadedPath!), p.absolute(takePath))) {
        await preview.playOrPauseTake(takePath);
        if (!env.isMounted ||
            generation != _previewGeneration ||
            env.currentUserId != userId) {
          await preview.stop();
        }
        return;
      }
      await preview.play(takePath);
      if (!env.isMounted ||
          generation != _previewGeneration ||
          env.currentUserId != userId) {
        await preview.stop();
        return;
      }
      _playingTakeEntryId = entry.id;
      env.patchState((state) => state.copyWith(playingTakeEntryId: entry.id));
    } on Object catch (e, st) {
      _takePreviewLog.warning('Mini-Echo take playback failed: $e', e, st);
      _playingTakeEntryId = null;
      if (env.isMounted) {
        env.patchState(
          (state) => state.copyWith(clearPlayingTakeEntryId: true),
        );
      }
    }
  }

  Future<void> dispose() async {
    _previewGeneration++;
    _playingTakeEntryId = null;
    _assessingEntryId = null;
    _liveTakePathByEntry.clear();
    await _takePlayingSub?.cancel();
    _takePlayingSub = null;
    await _takePreview?.stop();
    _takePreview = null;
  }
}
