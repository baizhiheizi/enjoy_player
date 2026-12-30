/// On-demand audio variant synthesis and disk-cache fetch for Craft cards.
library;

import 'dart:io';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/files/bounded_disk_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';

final _playbackLog = logNamed('craft.playback');

final class CraftEntryAudioResolver {
  CraftEntryAudioResolver({
    required this.env,
    required this._readEntriesApi,
    required this._readAudioCache,
  });

  final CraftSessionEnv env;
  final CraftEntriesApi Function() _readEntriesApi;
  final CraftAudioCache Function() _readAudioCache;

  Future<(CraftEntryModel entry, CachedFileLease lease)?> ensureEntryAudioLease(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = kCraftNormalSpeed,
    String? selectedVoiceId,
    String? defaultVoiceId,
  }) async {
    final targetSpeed = normalizeCraftPlaybackSpeed(speed);
    final currentSession = env.guard(env.currentUserId);
    final activeVariant = variant ?? entry.activeVariant;
    final desiredVoice = entry.voice ?? selectedVoiceId ?? defaultVoiceId;
    return resolveAndDownloadLease(
      entry: entry,
      activeVariant: activeVariant,
      desiredVoice: desiredVoice,
      speed: targetSpeed,
      isCurrent: currentSession,
      updateLoadingState: false,
      clearPlaybackOnError: false,
    );
  }

  Future<(CraftEntryModel entry, File file)?> ensureEntryAudioFile(
    CraftEntryModel entry, {
    CraftVariant? variant,
    double speed = kCraftNormalSpeed,
    String? selectedVoiceId,
    String? defaultVoiceId,
  }) async {
    final targetSpeed = normalizeCraftPlaybackSpeed(speed);
    final currentSession = env.guard(env.currentUserId);
    final activeVariant = variant ?? entry.activeVariant;
    final desiredVoice = entry.voice ?? selectedVoiceId ?? defaultVoiceId;
    return resolveAndDownload(
      entry: entry,
      activeVariant: activeVariant,
      desiredVoice: desiredVoice,
      speed: targetSpeed,
      isCurrent: currentSession,
      updateLoadingState: false,
      clearPlaybackOnError: false,
    );
  }

  Future<(CraftEntryModel entry, File file)?> resolveAndDownload({
    required CraftEntryModel entry,
    required CraftVariant activeVariant,
    required String? desiredVoice,
    required double speed,
    required bool Function() isCurrent,
    required bool updateLoadingState,
    required bool clearPlaybackOnError,
    void Function()? onClearPlaybackState,
  }) async {
    final resolved = await resolveAndDownloadLease(
      entry: entry,
      activeVariant: activeVariant,
      desiredVoice: desiredVoice,
      speed: speed,
      isCurrent: isCurrent,
      updateLoadingState: updateLoadingState,
      clearPlaybackOnError: clearPlaybackOnError,
      onClearPlaybackState: onClearPlaybackState,
      allowOversized: false,
    );
    return resolved == null ? null : (resolved.$1, resolved.$2.file);
  }

  Future<(CraftEntryModel entry, CachedFileLease lease)?>
  resolveAndDownloadLease({
    required CraftEntryModel entry,
    required CraftVariant activeVariant,
    required String? desiredVoice,
    required double speed,
    required bool Function() isCurrent,
    required bool updateLoadingState,
    required bool clearPlaybackOnError,
    void Function()? onClearPlaybackState,
    bool allowOversized = true,
  }) async {
    var meta = entry.resolveAudioVariant(
      variant: activeVariant,
      voiceOverride: desiredVoice,
      speed: speed,
    );

    var currentEntry = entry;
    if (meta == null) {
      if (updateLoadingState) {
        env.patchState(
          (state) =>
              state.copyWith(loadingAudioEntryId: entry.id, clearFailure: true),
        );
      }
      try {
        final res = await _readEntriesApi().synthesize(
          entry.id,
          variant: activeVariant.wireName,
          voice: desiredVoice,
          speed: speed,
        );
        if (!isCurrent()) return null;
        final updatedMap = res['entry'];
        if (updatedMap is Map<String, dynamic>) {
          final dao = env.readDatabase().craftEntryDao;
          final freshRow = await dao.getById(entry.id);
          if (!isCurrent()) return null;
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
            if (!isCurrent()) return null;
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
        if (isCurrent()) {
          env.patchState(
            (state) => state.copyWith(
              clearLoadingAudioEntryId: updateLoadingState,
              failure: mapCraftFailure(e, isVoice: false),
            ),
          );
        }
        return null;
      }
    }

    if (meta.audioUrl.isEmpty) {
      if (isCurrent() && updateLoadingState) {
        env.patchState(
          (state) => state.copyWith(clearLoadingAudioEntryId: true),
        );
      }
      return null;
    }

    if (updateLoadingState) {
      env.patchState(
        (state) =>
            state.copyWith(loadingAudioEntryId: entry.id, clearFailure: true),
      );
    }
    try {
      final lease = await _readAudioCache().acquireLease(
        meta.audioUrl,
        allowOversized: allowOversized,
      );
      if (!isCurrent()) {
        await lease.release();
        return null;
      }
      return (currentEntry, lease);
    } on Object catch (e, st) {
      _playbackLog.warning('playEntryAudio failed: $e', e, st);
      if (isCurrent()) {
        if (clearPlaybackOnError) {
          onClearPlaybackState?.call();
        }
        env.patchState(
          (state) => state.copyWith(
            clearPlayingEntryId: clearPlaybackOnError,
            clearLoadingAudioEntryId: updateLoadingState,
            failure: const CraftTtsFailure(),
          ),
        );
      }
      return null;
    }
  }
}
