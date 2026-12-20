/// Owns Craft card audio playback: the single card audio engine, its
/// completion subscription, on-demand synthesis, the cache fetch, variant
/// switches, and background word alignment.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

final _playbackLog = logNamed('craft.playback');

final class CraftEntryPlaybackCoordinator {
  CraftEntryPlaybackCoordinator({
    required this.env,
    required this._readEntriesApi,
    required this._readAudioCache,
    required this._readEngineFactory,
    required this._readAlignEntry,
    this._beforePlay,
  });

  final CraftSessionEnv env;
  final CraftEntriesApi Function() _readEntriesApi;
  final CraftAudioCache Function() _readAudioCache;
  final CraftCardAudioEngine Function() Function() _readEngineFactory;
  final CraftEntryAlignFn Function() _readAlignEntry;
  final Future<void> Function()? _beforePlay;

  CraftCardAudioEngine? _audioEngine;
  StreamSubscription<void>? _audioCompleteSub;
  final Set<String> _alignedThisSession = {};
  String? _playingEntryId;
  CraftVariant? _playingVariant;
  double _playingSpeed = 1.0;
  String? _playingFilePath;
  String? _pausedEntryId;
  CraftVariant? _pausedVariant;
  double? _pausedSpeed;
  String? _pausedFilePath;
  int _playbackGeneration = 0;

  String? get pausedEntryId => _pausedEntryId;

  bool _isEpochCurrent(int generation, String? originatingUserId) =>
      env.isMounted &&
      generation == _playbackGeneration &&
      env.currentUserId == originatingUserId;

  double _normalizeSpeed(double speed) =>
      (speed - 0.85).abs() < 0.01 ? 0.85 : 1.0;

  void _clearPausedState() {
    _pausedEntryId = null;
    _pausedVariant = null;
    _pausedSpeed = null;
    _pausedFilePath = null;
  }

  void _clearPlayingState() {
    _playingEntryId = null;
    _playingVariant = null;
    _playingFilePath = null;
  }

  Future<void> togglePlay(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
    String? selectedVoiceId,
    String? defaultVoiceId,
  }) async {
    final targetSpeed = _normalizeSpeed(speed);
    final activeVariant = variant ?? entry.activeVariant;
    if (_playingEntryId == entry.id &&
        _playingVariant == activeVariant &&
        (_playingSpeed - targetSpeed).abs() < 0.01) {
      await pausePlayback();
      return;
    }
    if (_pausedEntryId == entry.id &&
        _pausedVariant == activeVariant &&
        _pausedSpeed != null &&
        (_pausedSpeed! - targetSpeed).abs() < 0.01 &&
        _pausedFilePath != null &&
        _audioEngine != null) {
      await _resumePlayback();
      return;
    }
    _clearPausedState();
    await playEntryAudioAndAlign(
      entry,
      variant: variant,
      speed: targetSpeed,
      selectedVoiceId: selectedVoiceId,
      defaultVoiceId: defaultVoiceId,
    );
  }

  Future<void> pausePlayback() async {
    final entryId = _playingEntryId;
    if (entryId == null) return;
    final pausedVariant = _playingVariant;
    final pausedSpeed = _playingSpeed;
    final pausedFilePath = _playingFilePath;
    final generation = _playbackGeneration;
    final originatingUserId = env.currentUserId;
    _pausedEntryId = entryId;
    _pausedVariant = pausedVariant;
    _pausedSpeed = pausedSpeed;
    _pausedFilePath = pausedFilePath;
    _clearPlayingState();
    if (env.isMounted) {
      env.patchState((state) => state.copyWith(clearPlayingEntryId: true));
    }
    final engine = _audioEngine;
    try {
      await engine?.pause();
    } on Object catch (e, st) {
      _playbackLog.warning('pausePlayback failed: $e', e, st);
      if (_isEpochCurrent(generation, originatingUserId)) {
        try {
          await engine?.stop();
        } on Object catch (stopError, stopSt) {
          _playbackLog.fine(
            'pausePlayback stop fallback failed: $stopError',
            stopError,
            stopSt,
          );
        }
        if (_isEpochCurrent(generation, originatingUserId)) {
          _clearPausedState();
          env.patchState(
            (state) => state.copyWith(
              clearPlayingEntryId: true,
              failure: const CraftTtsFailure(),
            ),
          );
        }
      }
    }
  }

  Future<void> _resumePlayback() async {
    final entryId = _pausedEntryId;
    final variant = _pausedVariant;
    final speed = _pausedSpeed;
    final filePath = _pausedFilePath;
    if (entryId == null ||
        variant == null ||
        speed == null ||
        filePath == null) {
      return;
    }
    final generation = _playbackGeneration;
    final originatingUserId = env.currentUserId;
    await _beforePlay?.call();
    if (!_isEpochCurrent(generation, originatingUserId)) return;
    if (_pausedEntryId != entryId ||
        _pausedVariant != variant ||
        _pausedSpeed != speed ||
        _pausedFilePath != filePath) {
      return;
    }
    final engine = _audioEngine;
    if (engine == null) {
      _clearPausedState();
      return;
    }
    try {
      await engine.resume();
      if (!_isEpochCurrent(generation, originatingUserId)) {
        await engine.stop();
        return;
      }
      _playingEntryId = entryId;
      _playingVariant = variant;
      _playingSpeed = speed;
      _playingFilePath = filePath;
      _clearPausedState();
      env.patchState(
        (state) => state.copyWith(
          playingEntryId: entryId,
          playingSpeed: speed,
          clearLoadingAudioEntryId: true,
        ),
      );
    } on Object catch (e, st) {
      _playbackLog.warning('resumePlayback failed: $e', e, st);
      if (_isEpochCurrent(generation, originatingUserId)) {
        _clearPlayingState();
        _clearPausedState();
        env.patchState(
          (state) => state.copyWith(
            clearPlayingEntryId: true,
            clearLoadingAudioEntryId: true,
            failure: const CraftTtsFailure(),
          ),
        );
      }
    }
  }

  Future<void> stopPlayback() async {
    final generation = ++_playbackGeneration;
    _clearPausedState();
    try {
      await _audioEngine?.stop();
    } finally {
      if (_playbackGeneration == generation) {
        _clearPlayingState();
        _clearPausedState();
        if (env.isMounted) {
          env.patchState(
            (state) => state.copyWith(
              clearPlayingEntryId: true,
              clearLoadingAudioEntryId: true,
            ),
          );
        }
      }
    }
  }

  void handleAccountSwitch() {
    _playbackGeneration++;
    _clearPlayingState();
    _clearPausedState();
    _alignedThisSession.clear();
  }

  Future<void> playEntryAudioAndAlign(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
    String? selectedVoiceId,
    String? defaultVoiceId,
  }) async {
    final generation = ++_playbackGeneration;
    _clearPausedState();
    final originatingUserId = env.currentUserId;
    await _beforePlay?.call();
    if (!_isEpochCurrent(generation, originatingUserId)) return;

    final activeVariant = variant ?? entry.activeVariant;
    final desiredVoice = entry.voice ?? selectedVoiceId ?? defaultVoiceId;
    var meta = entry.resolveAudioVariant(
      variant: activeVariant,
      voiceOverride: desiredVoice,
      speed: speed,
    );

    var currentEntry = entry;
    if (meta == null) {
      env.patchState(
        (state) =>
            state.copyWith(loadingAudioEntryId: entry.id, clearFailure: true),
      );
      try {
        final res = await _readEntriesApi().synthesize(
          entry.id,
          variant: activeVariant.wireName,
          voice: desiredVoice,
          speed: speed,
        );
        if (!_isEpochCurrent(generation, originatingUserId)) return;
        final updatedMap = res['entry'];
        if (updatedMap is Map<String, dynamic>) {
          final dao = env.readDatabase().craftEntryDao;
          final freshRow = await dao.getById(entry.id);
          if (!_isEpochCurrent(generation, originatingUserId)) return;
          if (freshRow != null && freshRow.deletedAt == null) {
            final fresh = CraftEntryModel.fromRow(freshRow);
            currentEntry = CraftEntryModel.fromWireJson(updatedMap).copyWith(
              alignmentJson: fresh.alignmentJson ?? entry.alignmentJson,
              lastAssessmentJson: fresh.lastAssessmentJson,
              lastAssessmentVariant: fresh.lastAssessmentVariant,
              lastTakePath: fresh.lastTakePath,
            );
            await dao.updateRow(
              currentEntry.toRow(serverUpdatedAt: currentEntry.updatedAt),
            );
            if (!_isEpochCurrent(generation, originatingUserId)) return;
          } else {
            currentEntry = CraftEntryModel.fromWireJson(updatedMap).copyWith(
              alignmentJson: entry.alignmentJson,
              lastAssessmentJson: entry.lastAssessmentJson,
              lastAssessmentVariant: entry.lastAssessmentVariant,
              lastTakePath: entry.lastTakePath,
            );
          }
        }
        meta = CraftAudioVariantMeta(
          audioUrl: (res['audioUrl'] ?? res['audio_url'] ?? '').toString(),
          durationMs: (res['durationMs'] ?? res['duration_ms']) is num
              ? ((res['durationMs'] ?? res['duration_ms']) as num).toInt()
              : null,
        );
      } on Object catch (e, st) {
        _playbackLog.warning('on-demand synthesize failed: $e', e, st);
        if (_isEpochCurrent(generation, originatingUserId)) {
          env.patchState(
            (state) => state.copyWith(
              clearLoadingAudioEntryId: true,
              failure: mapCraftFailure(e, isVoice: false),
            ),
          );
        }
        return;
      }
    }

    if (meta.audioUrl.isEmpty) {
      if (_isEpochCurrent(generation, originatingUserId)) {
        env.patchState(
          (state) => state.copyWith(clearLoadingAudioEntryId: true),
        );
      }
      return;
    }

    env.patchState(
      (state) =>
          state.copyWith(loadingAudioEntryId: entry.id, clearFailure: true),
    );
    try {
      final file = await _readAudioCache().getOrDownload(meta.audioUrl);
      if (!_isEpochCurrent(generation, originatingUserId)) return;
      final engine = _ensureAudioEngine();
      await engine.playFile(file.path);
      if (!_isEpochCurrent(generation, originatingUserId)) {
        await engine.stop();
        return;
      }
      _playingEntryId = currentEntry.id;
      _playingVariant = activeVariant;
      _playingSpeed = speed;
      _playingFilePath = file.path;
      _clearPausedState();
      env.patchState(
        (state) => state.copyWith(
          playingEntryId: currentEntry.id,
          playingSpeed: speed,
          clearLoadingAudioEntryId: true,
        ),
      );
      final alignment = currentEntry.alignmentJson;
      final needsPhoneBackfill =
          alignment != null &&
          !alignment.contains('"phones"') &&
          !_alignedThisSession.contains(currentEntry.id);
      if (alignment == null || needsPhoneBackfill) {
        _alignedThisSession.add(currentEntry.id);
        unawaited(
          _alignEntryAudioInBackground(
            currentEntry,
            file,
            generation: generation,
            originatingUserId: originatingUserId,
          ),
        );
      }
    } on Object catch (e, st) {
      _playbackLog.warning('playEntryAudio failed: $e', e, st);
      if (_isEpochCurrent(generation, originatingUserId)) {
        _clearPlayingState();
        _clearPausedState();
        env.patchState(
          (state) => state.copyWith(
            clearPlayingEntryId: true,
            clearLoadingAudioEntryId: true,
            failure: const CraftTtsFailure(),
          ),
        );
      }
    }
  }

  Future<void> switchVariant(
    CraftEntryModel entry,
    CraftVariant variant, {
    String? selectedVoiceId,
    String? defaultVoiceId,
  }) async {
    if (entry.activeVariant == variant) {
      await togglePlay(
        entry,
        variant: variant,
        speed: _playingSpeed,
        selectedVoiceId: selectedVoiceId,
        defaultVoiceId: defaultVoiceId,
      );
      return;
    }
    _clearPausedState();
    final generation = _playbackGeneration;
    final originatingUserId = env.currentUserId;
    final updated = entry.copyWith(
      activeVariant: variant,
      updatedAt: DateTime.now().toUtc(),
    );
    await env.readDatabase().craftEntryDao.updateRow(
      updated.toRow(syncStatus: 'pending'),
    );
    if (!_isEpochCurrent(generation, originatingUserId)) return;
    unawaited(
      env.enqueueSync(SyncEntityType.craftEntry, entry.id, SyncAction.update),
    );
    await playEntryAudioAndAlign(
      updated,
      variant: variant,
      speed: 1.0,
      selectedVoiceId: selectedVoiceId,
      defaultVoiceId: defaultVoiceId,
    );
  }

  Future<void> dispose() async {
    _playbackGeneration++;
    _clearPlayingState();
    _clearPausedState();
    _alignedThisSession.clear();
    await _audioCompleteSub?.cancel();
    _audioCompleteSub = null;
    await _audioEngine?.dispose();
    _audioEngine = null;
  }

  CraftCardAudioEngine _ensureAudioEngine() {
    final existing = _audioEngine;
    if (existing != null) return existing;
    final engine = _readEngineFactory()();
    _audioEngine = engine;
    _audioCompleteSub = engine.onComplete.listen((_) {
      _clearPlayingState();
      _clearPausedState();
      if (env.isMounted) {
        env.patchState((state) => state.copyWith(clearPlayingEntryId: true));
      }
    });
    return engine;
  }

  Future<void> _alignEntryAudioInBackground(
    CraftEntryModel entry,
    File mp3File, {
    required int generation,
    required String? originatingUserId,
  }) async {
    if (!_isEpochCurrent(generation, originatingUserId)) {
      _alignedThisSession.remove(entry.id);
      return;
    }
    final text = entry.textForVariant(CraftVariant.natural);
    if (text.isEmpty) return;
    try {
      final words = await _readAlignEntry()(
        audioFile: mp3File,
        text: text,
        language: entry.targetLanguage,
      );
      if (!_isEpochCurrent(generation, originatingUserId)) {
        _alignedThisSession.remove(entry.id);
        return;
      }
      if (words == null) return;
      final payload = jsonEncode(words);
      await env.readDatabase().craftEntryDao.updateAlignmentJson(
        entry.id,
        payload,
      );
    } on Object catch (e, st) {
      _playbackLog.fine('background alignment skipped: $e', e, st);
    }
  }
}
