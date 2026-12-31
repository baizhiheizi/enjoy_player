/// Owns Craft card audio playback: the single card audio engine, its
/// completion subscription, variant switches, and delegation to audio
/// resolution and background word alignment.
library;

import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/files/bounded_disk_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_audio_resolver.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

final _playbackLog = logNamed('craft.playback');

typedef _PlaybackSlot = ({
  String entryId,
  CraftVariant variant,
  double speed,
  String filePath,
});

final class CraftEntryPlaybackCoordinator {
  CraftEntryPlaybackCoordinator({
    required this.env,
    required CraftEntriesApi Function() readEntriesApi,
    required CraftAudioCache Function() readAudioCache,
    required this._readEngineFactory,
    required CraftEntryAlignFn Function() readAlignEntry,
    this._beforePlay,
  }) : _audioResolver = CraftEntryAudioResolver(
         env: env,
         readEntriesApi: readEntriesApi,
         readAudioCache: readAudioCache,
       ),
       _backgroundAligner = CraftEntryBackgroundAligner(
         env: env,
         readAlignEntry: readAlignEntry,
       );

  final CraftSessionEnv env;
  final CraftEntryAudioResolver _audioResolver;
  final CraftEntryBackgroundAligner _backgroundAligner;
  final CraftCardAudioEngine Function() Function() _readEngineFactory;
  final Future<bool> Function()? _beforePlay;

  CraftCardAudioEngine? _audioEngine;
  StreamSubscription<void>? _audioCompleteSub;
  _PlaybackSlot? _playing;
  _PlaybackSlot? _paused;
  CachedFileLease? _playingLease;
  CachedFileLease? _pausedLease;
  double _lastSpeed = kCraftNormalSpeed;
  int _playbackGeneration = 0;
  int _alignmentGeneration = 0;
  int? _engineOwnerGeneration;

  String? get pausedEntryId => _paused?.entryId;

  bool _isEpochCurrent(int generation, bool Function() currentSession) =>
      env.isMounted && generation == _playbackGeneration && currentSession();

  bool _isAlignmentCurrent(int generation, bool Function() currentSession) =>
      env.isMounted && generation == _alignmentGeneration && currentSession();

  void _cancelCompleteSub() {
    unawaited(_audioCompleteSub?.cancel());
    _audioCompleteSub = null;
  }

  bool _matchesSlot(
    _PlaybackSlot? slot,
    String entryId,
    CraftVariant variant,
    double targetSpeed,
  ) =>
      slot != null &&
      slot.entryId == entryId &&
      slot.variant == variant &&
      (slot.speed - targetSpeed).abs() < 0.01;

  void _releaseLease(CachedFileLease? lease) {
    if (lease != null) unawaited(lease.release());
  }

  void _clearPlayingState({bool clearLoading = true, CraftFailure? failure}) {
    if (!env.isMounted) return;
    env.patchState(
      (state) => state.copyWith(
        clearPlayingEntryId: true,
        clearLoadingAudioEntryId: clearLoading,
        failure: failure,
      ),
    );
  }

  void _clearPausedSlot() {
    _paused = null;
    final lease = _pausedLease;
    _pausedLease = null;
    _releaseLease(lease);
  }

  void _clearPlaybackSlots() {
    _playing = null;
    final playingLease = _playingLease;
    _playingLease = null;
    _releaseLease(playingLease);
    _clearPausedSlot();
  }

  void _failPlayback(int generation, bool Function() currentSession) {
    if (!_isEpochCurrent(generation, currentSession)) return;
    _clearPlaybackSlots();
    _clearPlayingState(failure: const CraftTtsFailure());
  }

  Future<void> togglePlay(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = kCraftNormalSpeed,
    String? selectedVoiceId,
    String? defaultVoiceId,
  }) async {
    final targetSpeed = normalizeCraftPlaybackSpeed(speed);
    final activeVariant = variant ?? entry.activeVariant;
    if (_matchesSlot(_playing, entry.id, activeVariant, targetSpeed)) {
      await pausePlayback();
      return;
    }
    if (_matchesSlot(_paused, entry.id, activeVariant, targetSpeed) &&
        _audioEngine != null) {
      await _resumePlayback();
      return;
    }
    _clearPausedSlot();
    await playEntryAudioAndAlign(
      entry,
      variant: variant,
      speed: targetSpeed,
      selectedVoiceId: selectedVoiceId,
      defaultVoiceId: defaultVoiceId,
    );
  }

  Future<void> pausePlayback() async {
    final slot = _playing;
    if (slot == null) return;
    final generation = _playbackGeneration;
    final currentSession = env.guard(env.currentUserId);
    _paused = slot;
    _pausedLease = _playingLease;
    _playing = null;
    _playingLease = null;
    _clearPlayingState(clearLoading: false);
    final engine = _audioEngine;
    try {
      await engine?.pause();
    } on Object catch (e, st) {
      _playbackLog.warning('pausePlayback failed: $e', e, st);
      if (_isEpochCurrent(generation, currentSession)) {
        try {
          await engine?.stop();
        } on Object catch (stopError, stopSt) {
          _playbackLog.fine(
            'pause stop fallback: $stopError',
            stopError,
            stopSt,
          );
        }
        if (_isEpochCurrent(generation, currentSession)) {
          _clearPausedSlot();
          _clearPlayingState(failure: const CraftTtsFailure());
        }
      }
    }
  }

  Future<(CraftEntryModel entry, CachedFileLease lease)?> ensureEntryAudioLease(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = kCraftNormalSpeed,
    String? selectedVoiceId,
    String? defaultVoiceId,
  }) => _audioResolver.ensureEntryAudioLease(
    entry,
    variant: variant,
    speed: speed,
    selectedVoiceId: selectedVoiceId,
    defaultVoiceId: defaultVoiceId,
  );

  Future<(CraftEntryModel entry, File file)?> ensureEntryAudioFile(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = kCraftNormalSpeed,
    String? selectedVoiceId,
    String? defaultVoiceId,
  }) => _audioResolver.ensureEntryAudioFile(
    entry,
    variant: variant,
    speed: speed,
    selectedVoiceId: selectedVoiceId,
    defaultVoiceId: defaultVoiceId,
  );

  Future<void> playFromOffset(
    CraftEntryModel entry,
    Duration offset, {
    CraftVariant? variant,
    double speed = kCraftNormalSpeed,
    String? selectedVoiceId,
    String? defaultVoiceId,
  }) async {
    final targetOffset = offset < Duration.zero ? Duration.zero : offset;
    final targetSpeed = normalizeCraftPlaybackSpeed(speed);
    final activeVariant = variant ?? entry.activeVariant;
    if (_matchesSlot(_playing, entry.id, activeVariant, targetSpeed) &&
        _audioEngine != null) {
      final generation = _playbackGeneration;
      final currentSession = env.guard(env.currentUserId);
      try {
        await _audioEngine!.seek(targetOffset);
      } on Object catch (e, st) {
        _playbackLog.warning('playFromOffset seek failed: $e', e, st);
        _failPlayback(generation, currentSession);
      }
      return;
    }
    if (_matchesSlot(_paused, entry.id, activeVariant, targetSpeed) &&
        _audioEngine != null) {
      await _resumePlayback(seekOffset: targetOffset);
      return;
    }
    _clearPausedSlot();
    await playEntryAudioAndAlign(
      entry,
      variant: variant,
      speed: targetSpeed,
      selectedVoiceId: selectedVoiceId,
      defaultVoiceId: defaultVoiceId,
      initialOffset: targetOffset,
    );
  }

  Future<void> _stopEngineIfOwned(
    CraftCardAudioEngine engine,
    int generation,
  ) async {
    if (_engineOwnerGeneration != generation) return;
    _engineOwnerGeneration = null;
    await engine.stop();
  }

  void _publishPlaying(
    CraftCardAudioEngine engine,
    int generation,
    _PlaybackSlot slot,
    CachedFileLease? lease,
  ) {
    _bindAudioComplete(engine, generation);
    if (!identical(_playingLease, lease)) _releaseLease(_playingLease);
    _playing = slot;
    _playingLease = lease;
    _lastSpeed = slot.speed;
    env.patchState(
      (state) => state.copyWith(
        playingEntryId: slot.entryId,
        playingSpeed: slot.speed,
        clearLoadingAudioEntryId: true,
      ),
    );
  }

  Future<void> _resumePlayback({Duration? seekOffset}) async {
    final slot = _paused;
    if (slot == null) return;
    final generation = ++_playbackGeneration;
    final currentSession = env.guard(env.currentUserId);
    if (_beforePlay != null && !await _beforePlay()) return;
    if (!_isEpochCurrent(generation, currentSession)) return;
    if (_paused != slot) return;
    final engine = _audioEngine;
    if (engine == null) {
      _clearPausedSlot();
      return;
    }
    try {
      _engineOwnerGeneration = generation;
      if (seekOffset != null) {
        await engine.seek(seekOffset);
        if (!_isEpochCurrent(generation, currentSession)) {
          await _stopEngineIfOwned(engine, generation);
          return;
        }
      }
      final started = await engine.resume();
      if (!started) {
        if (_isEpochCurrent(generation, currentSession)) {
          _clearPausedSlot();
          _clearPlayingState(clearLoading: false);
        }
        return;
      }
      if (!_isEpochCurrent(generation, currentSession)) {
        await _stopEngineIfOwned(engine, generation);
        return;
      }
      final lease = _pausedLease;
      _paused = null;
      _pausedLease = null;
      _publishPlaying(engine, generation, slot, lease);
    } on Object catch (e, st) {
      _playbackLog.warning('resumePlayback failed: $e', e, st);
      _failPlayback(generation, currentSession);
    }
  }

  Future<void> stopPlayback() async {
    final generation = ++_playbackGeneration;
    _alignmentGeneration++;
    _clearPausedSlot();
    _cancelCompleteSub();
    try {
      await _audioEngine?.stop();
    } finally {
      if (_playbackGeneration == generation) {
        _clearPlaybackSlots();
        _clearPlayingState();
      }
    }
  }

  void handleAccountSwitch() {
    _playbackGeneration++;
    _alignmentGeneration++;
    _cancelCompleteSub();
    _clearPlaybackSlots();
    _backgroundAligner.clearSession();
  }

  Future<void> playEntryAudioAndAlign(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = kCraftNormalSpeed,
    String? selectedVoiceId,
    String? defaultVoiceId,
    Duration? initialOffset,
  }) async {
    final generation = ++_playbackGeneration;
    final alignGeneration = ++_alignmentGeneration;
    _clearPausedSlot();
    final currentSession = env.guard(env.currentUserId);
    if (_beforePlay != null && !await _beforePlay()) return;
    if (!_isEpochCurrent(generation, currentSession)) return;

    final targetSpeed = normalizeCraftPlaybackSpeed(speed);
    final activeVariant = variant ?? entry.activeVariant;
    final desiredVoice = entry.voice ?? selectedVoiceId ?? defaultVoiceId;
    final resolved = await _audioResolver.resolveAndDownloadLease(
      entry: entry,
      activeVariant: activeVariant,
      desiredVoice: desiredVoice,
      speed: targetSpeed,
      isCurrent: () => _isEpochCurrent(generation, currentSession),
      updateLoadingState: true,
      clearPlaybackOnError: true,
      onClearPlaybackState: _clearPlaybackSlots,
    );
    if (resolved == null) return;
    final (currentEntry, lease) = resolved;
    if (!_isEpochCurrent(generation, currentSession)) {
      await lease.release();
      return;
    }
    final file = lease.file;
    try {
      final engine = _ensureAudioEngine();
      _cancelCompleteSub();
      _engineOwnerGeneration = generation;
      final started = await engine.playFile(file.path);
      if (!started) {
        await lease.release();
        if (_isEpochCurrent(generation, currentSession)) {
          _clearPlaybackSlots();
          _clearPlayingState();
        }
        return;
      }
      if (!_isEpochCurrent(generation, currentSession)) {
        await _stopEngineIfOwned(engine, generation);
        await lease.release();
        return;
      }
      if (initialOffset != null && initialOffset > Duration.zero) {
        await engine.seek(initialOffset);
        if (!_isEpochCurrent(generation, currentSession)) {
          await _stopEngineIfOwned(engine, generation);
          await lease.release();
          return;
        }
      }
      _clearPausedSlot();
      _publishPlaying(engine, generation, (
        entryId: currentEntry.id,
        variant: activeVariant,
        speed: targetSpeed,
        filePath: file.path,
      ), lease);
      if (activeVariant == CraftVariant.natural) {
        _backgroundAligner.maybeAlignInBackground(
          currentEntry,
          file,
          isCurrent: () => _isAlignmentCurrent(alignGeneration, currentSession),
        );
      }
    } on Object catch (e, st) {
      await lease.release();
      _playbackLog.warning('playEntryAudio failed: $e', e, st);
      _failPlayback(generation, currentSession);
    }
  }

  Future<void> switchVariant(
    CraftEntryModel entry,
    CraftVariant variant, {
    double? speed,
    String? selectedVoiceId,
    String? defaultVoiceId,
  }) async {
    final targetSpeed = normalizeCraftPlaybackSpeed(speed ?? _lastSpeed);
    if (entry.activeVariant == variant) {
      await togglePlay(
        entry,
        variant: variant,
        speed: targetSpeed,
        selectedVoiceId: selectedVoiceId,
        defaultVoiceId: defaultVoiceId,
      );
      return;
    }
    _clearPausedSlot();
    final generation = _playbackGeneration;
    final currentSession = env.guard(env.currentUserId);
    final updated = entry.copyWith(
      activeVariant: variant,
      updatedAt: DateTime.now().toUtc(),
    );
    await env.readDatabase().craftEntryDao.updateRow(
      updated.toRow(syncStatus: 'pending'),
    );
    if (!_isEpochCurrent(generation, currentSession)) return;
    unawaited(
      env.enqueueSync(SyncEntityType.craftEntry, entry.id, SyncAction.update),
    );
    await playEntryAudioAndAlign(
      updated,
      variant: variant,
      speed: targetSpeed,
      selectedVoiceId: selectedVoiceId,
      defaultVoiceId: defaultVoiceId,
    );
  }

  Future<void> dispose() async {
    _playbackGeneration++;
    _alignmentGeneration++;
    _engineOwnerGeneration = null;
    _clearPlaybackSlots();
    _backgroundAligner.clearSession();
    await _audioCompleteSub?.cancel();
    _audioCompleteSub = null;
    await _audioEngine?.dispose();
    _audioEngine = null;
  }

  CraftCardAudioEngine _ensureAudioEngine() =>
      _audioEngine ??= _readEngineFactory()();

  void _bindAudioComplete(CraftCardAudioEngine engine, int generation) {
    _cancelCompleteSub();
    _audioCompleteSub = engine.onComplete.listen((_) {
      if (generation != _playbackGeneration) return;
      _clearPlaybackSlots();
      _clearPlayingState(clearLoading: false);
    });
  }
}
