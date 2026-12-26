library;

import 'dart:io';

import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_request.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_diff.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

part 'dictation_providers.g.dart';

bool _isCurrentDatabase(Ref ref, AppDatabase database) {
  if (!ref.mounted) return false;
  try {
    return identical(ref.read(appDatabaseProvider), database);
  } on Object catch (e, st) {
    logNamed(
      'DictationProviders',
    ).warning('appDatabaseProvider read failed', e, st);
    return false;
  }
}

final dictationVoiceTakeDispatcherProvider =
    Provider<Future<void> Function(EchoRegionKey, RecordingRow)>((ref) {
      final database = ref.watch(appDatabaseProvider);
      return (region, take) async {
        if (!_isCurrentDatabase(ref, database)) return;
        final provider = dictationSessionCtrlProvider(region);
        final subscription = ref.container.listen(provider, (_, _) {});
        try {
          await ref.read(provider.notifier).onVoiceTakeRecorded(take);
        } finally {
          subscription.close();
        }
      };
    });

typedef _HistoryWindow = ({
  String targetType,
  String targetId,
  int startMs,
  int durationMs,
});

StreamProvider<List<DictationRow>> dictationEchoRegionHistoryProvider(
  EchoRegionKey region,
) => _historyByWindow((
  targetType: region.targetType,
  targetId: region.targetId,
  startMs: region.startMs,
  durationMs: region.durationMs,
));

final _historyByWindow = StreamProvider.autoDispose
    .family<List<DictationRow>, _HistoryWindow>((ref, arg) {
      final db = ref.watch(appDatabaseProvider);
      return db.dictationDao
          .watchByEchoRegion(
            arg.targetType,
            arg.targetId,
            arg.startMs,
            arg.durationMs,
          )
          .distinctBy(listEquals);
    });

@riverpod
class DictationSessionCtrl extends _$DictationSessionCtrl {
  static const _uuid = Uuid();

  late AppDatabase _database;
  bool _disposed = false;
  int _transcriptionGeneration = 0;
  bool _isCheckingText = false;

  @override
  DictationSessionState build(EchoRegionKey region) {
    _database = ref.watch(appDatabaseProvider);
    _disposed = false;
    _isCheckingText = false;
    ref.onDispose(_markDisposed);
    return const DictationSessionState();
  }

  void _markDisposed() {
    _disposed = true;
  }

  DictationScope get scope => DictationScope(
    targetType: region.targetType,
    targetId: region.targetId,
    referenceStartMs: region.startMs,
    referenceDurationMs: region.durationMs,
    referenceText: region.referenceText,
    language: region.language,
  );

  void setInputMode(DictationInputMode mode) {
    if (_disposed) return;
    if (state.mode == mode) return;
    state = state.copyWith(mode: mode);
  }

  void updateTextDraft(String text) {
    if (_disposed) return;
    state = state.copyWith(textDraft: text);
  }

  void tryAgain() {
    if (_disposed) return;
    state = state.copyWith(
      status: DictationAttemptStatus.idle,
      activeDiff: () => null,
      selectedHistoricalAttempt: () => null,
      error: () => null,
    );
  }

  void selectHistoricalAttempt(DictationRow? attempt) {
    if (_disposed) return;
    if (attempt == null) {
      state = state.copyWith(selectedHistoricalAttempt: () => null);
      return;
    }

    final diff = computeDictationDiff(attempt.referenceText, attempt.userInput);
    _applyChecked(attempt, diff);
  }

  Future<void> checkTextAnswer() async {
    if (_disposed || _isCheckingText) return;
    final text = state.textDraft.trim();
    if (text.isEmpty) return;

    final operationRef = ref;
    final database = _database;
    bool stillCurrent() =>
        !_disposed && _isCurrentDatabase(operationRef, database);
    if (!stillCurrent()) return;

    _isCheckingText = true;
    try {
      final diff = computeDictationDiff(region.referenceText, text);
      final row = _dictationRow(userInput: text, diff: diff);
      await _persistAndApplyChecked(row, diff, stillCurrent, database);
    } catch (e, st) {
      logNamed('DictationSessionCtrl').warning('checkTextAnswer failed', e, st);
      if (stillCurrent()) {
        state = state.copyWith(
          status: DictationAttemptStatus.failed,
          error: () => DictationError.saveFailed,
        );
      }
    } finally {
      if (operationRef.mounted) _isCheckingText = false;
    }
  }

  Future<void> onVoiceTakeRecorded(RecordingRow take) => _transcribeTake(take);

  Future<void> retryVoiceTranscription() async {
    if (_disposed) return;
    final take = state.lastVoiceRecording;
    if (take == null) return;

    await _transcribeTake(take);
  }

  DictationRow _dictationRow({
    required String userInput,
    required DictationDiffResult diff,
  }) {
    final now = DateTime.now();
    return DictationRow(
      id: _uuid.v4(),
      targetType: region.targetType,
      targetId: region.targetId,
      referenceStartMs: region.startMs,
      referenceDurationMs: region.durationMs,
      referenceText: region.referenceText,
      language: region.language,
      userInput: userInput,
      accuracy: diff.accuracy,
      correctWords: diff.correctWords,
      missedWords: diff.missedWords,
      extraWords: diff.extraWords,
      createdAt: now,
      updatedAt: now,
      serverUpdatedAt: null,
      syncStatus: 'local',
    );
  }

  void _applyChecked(DictationRow row, DictationDiffResult diff) {
    state = state.copyWith(
      status: DictationAttemptStatus.checked,
      activeDiff: () => diff,
      selectedHistoricalAttempt: () => row,
      error: () => null,
    );
  }

  Future<void> _persistAndApplyChecked(
    DictationRow row,
    DictationDiffResult diff,
    bool Function() stillCurrent,
    AppDatabase database,
  ) async {
    await database.dictationDao.insertRow(row);

    if (!stillCurrent()) return;
    _applyChecked(row, diff);
  }

  Future<void> _transcribeTake(RecordingRow take) async {
    if (_disposed) return;
    final operationRef = ref;
    final database = _database;
    if (!_isCurrentDatabase(operationRef, database)) return;
    final generation = ++_transcriptionGeneration;
    bool stillCurrent() =>
        !_disposed &&
        generation == _transcriptionGeneration &&
        _isCurrentDatabase(operationRef, database);

    state = state.copyWith(
      status: DictationAttemptStatus.transcribingVoice,
      lastVoiceRecording: () => take,
      selectedTake: () => take,
      error: () => null,
    );

    try {
      final localPath = take.localPath;
      if (localPath == null || localPath.isEmpty) {
        throw Exception('Audio path is empty');
      }
      final file = File(localPath);
      if (!await file.exists()) {
        throw Exception('Audio file not found: $localPath');
      }
      final bytes = await file.readAsBytes();
      if (!stillCurrent()) return;

      final asr = operationRef.read(asrServiceProvider);
      final asrResult = await asr.transcribe(
        AsrRequest(
          audioBytes: bytes,
          filename: file.uri.pathSegments.isNotEmpty
              ? file.uri.pathSegments.last
              : 'take.wav',
          language: region.language.isNotEmpty ? region.language : null,
          mimeType: 'audio/wav',
        ),
      );

      if (!stillCurrent()) return;

      final recognizedText = asrResult.text.trim();
      if (recognizedText.isEmpty) {
        state = state.copyWith(
          status: DictationAttemptStatus.failed,
          error: () => DictationError.noSpeechDetected,
        );
        return;
      }

      final diff = computeDictationDiff(region.referenceText, recognizedText);
      final row = _dictationRow(userInput: recognizedText, diff: diff);
      await _persistAndApplyChecked(row, diff, stillCurrent, database);
    } catch (e, st) {
      logNamed(
        'DictationSessionCtrl',
      ).warning('ASR transcription failed', e, st);
      if (!stillCurrent()) return;
      state = state.copyWith(
        status: DictationAttemptStatus.failed,
        error: () => DictationError.transcriptionFailed,
      );
    }
  }
}
