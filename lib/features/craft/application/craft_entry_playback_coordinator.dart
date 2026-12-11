/// Owns Craft card audio playback: the single card audio engine, its
/// completion subscription, on-demand synthesis, the cache fetch, variant
/// switches, and background word alignment.
///
/// Mirrors the player's `PlayerOpenCoordinator` shape: a PORO over a narrow
/// scope seam — closures over live state reads/writes and lazy provider
/// reads, never a raw `Ref`. Mounted-gating stays controller policy inside
/// those closures.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

final _playbackLog = logNamed('craft.playback');

/// The state + dependency seam between [CraftEntryPlaybackCoordinator] and
/// the owning controller: closures the controller binds to its own live
/// state and provider reads — never a raw `Ref`.
final class CraftPlaybackScope {
  CraftPlaybackScope({
    required this.isMounted,
    required this.readSelectedVoiceId,
    required this.readActiveVoice,
    required this.readPlayingEntryId,
    required this.readPlayingSpeed,
    required this.updateState,
    required this.readEntriesApi,
    required this.readAudioCache,
    required this.readEngineFactory,
    required this.readDatabase,
    required this.enqueueSync,
    required this.readAlignEntry,
    this.beforePlay,
  });

  /// Whether the controller is still mounted; the coordinator skips
  /// non-state side effects when it is not.
  final bool Function() isMounted;

  final String? Function() readSelectedVoiceId;

  final CraftVoiceSpec? Function() readActiveVoice;

  final String? Function() readPlayingEntryId;

  final double Function() readPlayingSpeed;

  /// Applies [patch] to the live state; mounted-gating is controller policy.
  final void Function(
    CraftEntriesState Function(CraftEntriesState current) patch,
  )
  updateState;

  final CraftEntriesApi Function() readEntriesApi;

  final CraftAudioCache Function() readAudioCache;

  final CraftCardAudioEngine Function() Function() readEngineFactory;

  final AppDatabase Function() readDatabase;

  final Future<void> Function(SyncEntityType type, String id, SyncAction action)
  enqueueSync;

  final CraftEntryAlignFn Function() readAlignEntry;

  /// Runs before any card TTS playback starts (stops take-preview audio).
  final Future<void> Function()? beforePlay;
}

final class CraftEntryPlaybackCoordinator {
  CraftEntryPlaybackCoordinator({required this.scope});

  final CraftPlaybackScope scope;

  CraftCardAudioEngine? _audioEngine;
  StreamSubscription<void>? _audioCompleteSub;
  final Set<String> _alignedThisSession = {};

  Future<void> togglePlay(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
  }) async {
    final targetSpeed = (speed - 0.85).abs() < 0.01 ? 0.85 : 1.0;
    if (scope.readPlayingEntryId() == entry.id &&
        (scope.readPlayingSpeed() - targetSpeed).abs() < 0.01 &&
        variant == null) {
      await stopPlayback();
      return;
    }
    await playEntryAudioAndAlign(entry, variant: variant, speed: targetSpeed);
  }

  Future<void> stopPlayback() async {
    await _audioEngine?.stop();
    scope.updateState(
      (state) => state.copyWith(
        clearPlayingEntryId: true,
        clearLoadingAudioEntryId: true,
      ),
    );
  }

  Future<void> playEntryAudioAndAlign(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = 1.0,
  }) async {
    await scope.beforePlay?.call();
    final activeVariant = variant ?? entry.activeVariant;
    final desiredVoice =
        entry.voice ??
        scope.readSelectedVoiceId() ??
        scope.readActiveVoice()?.id;
    var meta = entry.resolveAudioVariant(
      variant: activeVariant,
      voiceOverride: desiredVoice,
      speed: speed,
    );

    var currentEntry = entry;
    if (meta == null) {
      scope.updateState(
        (state) =>
            state.copyWith(loadingAudioEntryId: entry.id, clearFailure: true),
      );
      try {
        final res = await scope.readEntriesApi().synthesize(
          entry.id,
          variant: activeVariant.wireName,
          voice: desiredVoice,
          speed: speed,
        );
        if (!scope.isMounted()) return;
        final updatedMap = res['entry'];
        if (updatedMap is Map<String, dynamic>) {
          final dao = scope.readDatabase().craftEntryDao;
          final freshRow = await dao.getById(entry.id);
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
        scope.updateState(
          (state) => state.copyWith(
            clearLoadingAudioEntryId: true,
            failure: mapCraftFailure(e, isVoice: false),
          ),
        );
        return;
      }
    }

    if (meta.audioUrl.isEmpty) {
      scope.updateState(
        (state) => state.copyWith(clearLoadingAudioEntryId: true),
      );
      return;
    }

    scope.updateState(
      (state) =>
          state.copyWith(loadingAudioEntryId: entry.id, clearFailure: true),
    );
    try {
      final file = await scope.readAudioCache().getOrDownload(meta.audioUrl);
      if (!scope.isMounted()) return;
      final engine = _ensureAudioEngine();
      await engine.playFile(file.path);
      if (!scope.isMounted()) return;
      scope.updateState(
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
        unawaited(_alignEntryAudioInBackground(currentEntry, file));
      }
    } on Object catch (e, st) {
      _playbackLog.warning('playEntryAudio failed: $e', e, st);
      scope.updateState(
        (state) => state.copyWith(
          clearPlayingEntryId: true,
          clearLoadingAudioEntryId: true,
          failure: const CraftTtsFailure(),
        ),
      );
    }
  }

  Future<void> switchVariant(
    CraftEntryModel entry,
    CraftVariant variant,
  ) async {
    if (entry.activeVariant == variant) {
      await togglePlay(
        entry,
        variant: variant,
        speed: scope.readPlayingSpeed(),
      );
      return;
    }
    final updated = entry.copyWith(
      activeVariant: variant,
      updatedAt: DateTime.now().toUtc(),
    );
    await scope.readDatabase().craftEntryDao.updateRow(
      updated.toRow(syncStatus: 'pending'),
    );
    unawaited(
      scope.enqueueSync(SyncEntityType.craftEntry, entry.id, SyncAction.update),
    );
    await playEntryAudioAndAlign(updated, variant: variant, speed: 1.0);
  }

  /// Releases the engine and its completion subscription.
  Future<void> dispose() async {
    await _audioCompleteSub?.cancel();
    _audioCompleteSub = null;
    await _audioEngine?.dispose();
    _audioEngine = null;
  }

  CraftCardAudioEngine _ensureAudioEngine() {
    final existing = _audioEngine;
    if (existing != null) return existing;
    final engine = scope.readEngineFactory()();
    _audioEngine = engine;
    _audioCompleteSub = engine.onComplete.listen((_) {
      scope.updateState((state) => state.copyWith(clearPlayingEntryId: true));
    });
    return engine;
  }

  Future<void> _alignEntryAudioInBackground(
    CraftEntryModel entry,
    File mp3File,
  ) async {
    final text = entry.textForVariant(CraftVariant.natural);
    if (text.isEmpty) return;
    try {
      final words = await scope.readAlignEntry()(
        audioFile: mp3File,
        text: text,
        language: entry.targetLanguage,
      );
      if (!scope.isMounted() || words == null) return;
      final payload = jsonEncode(words);
      await scope.readDatabase().craftEntryDao.updateAlignmentJson(
        entry.id,
        payload,
      );
    } on Object catch (e, st) {
      _playbackLog.fine('background alignment skipped: $e', e, st);
    }
  }
}
