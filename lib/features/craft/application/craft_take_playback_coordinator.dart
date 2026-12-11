/// Retained-take preview playback: the shared take-preview player, its
/// playing subscription, and the generation guards that discard stale or
/// cross-account toggles.
///
/// A PORO over a narrow scope seam — closures over live state reads/writes
/// and lazy provider reads, never a raw `Ref`.
library;

import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';

final _takePreviewLog = logNamed('craft.takePlayback');

/// The state + dependency seam between [CraftTakePlaybackCoordinator] and
/// the owning controller: closures the controller binds to its own live
/// state and provider reads — never a raw `Ref`.
final class CraftTakePlaybackScope {
  CraftTakePlaybackScope({
    required this.isMounted,
    required this.readCurrentUserId,
    required this.readState,
    required this.updateState,
    required this.readPreviewPlayer,
    required this.stopPlayback,
    required this.focusEntry,
    required this.readKnownEntry,
  });

  /// Whether the controller is still mounted; the coordinator skips
  /// non-state side effects when it is not.
  final bool Function() isMounted;

  final String? Function() readCurrentUserId;

  final CraftEntriesState Function() readState;

  /// Applies [patch] to the live state; mounted-gating is controller policy.
  final void Function(
    CraftEntriesState Function(CraftEntriesState current) patch,
  )
  updateState;

  final RecordingPreviewPlayback Function() readPreviewPlayer;

  /// Stops card TTS playback; runs before a take preview starts.
  final Future<void> Function() stopPlayback;

  final void Function(String entryId) focusEntry;

  final CraftEntryModel? Function(String entryId) readKnownEntry;
}

final class CraftTakePlaybackCoordinator {
  CraftTakePlaybackCoordinator({required this.scope});

  final CraftTakePlaybackScope scope;

  RecordingPreviewPlayback? _takePreview;
  StreamSubscription<bool>? _takePlayingSub;
  int _generation = 0;

  RecordingPreviewPlayback _ensureTakePreview() {
    final existing = _takePreview;
    if (existing != null) return existing;
    final preview = scope.readPreviewPlayer();
    _takePreview = preview;
    _takePlayingSub = preview.playing.listen((playing) {
      if (!scope.isMounted() || playing) return;
      if (scope.readState().playingTakeEntryId != null) {
        scope.updateState(
          (state) => state.copyWith(clearPlayingTakeEntryId: true),
        );
      }
    });
    return preview;
  }

  /// Stops take-preview audio and clears the playing-take indicator.
  Future<void> stop() async {
    _generation++;
    final preview = _takePreview;
    if (preview == null) return;
    await preview.stop();
    if (scope.isMounted() && scope.readState().playingTakeEntryId != null) {
      scope.updateState(
        (state) => state.copyWith(clearPlayingTakeEntryId: true),
      );
    }
  }

  Future<void> toggle(CraftEntryModel entry) async {
    scope.focusEntry(entry.id);
    final generation = ++_generation;
    final userId = scope.readCurrentUserId();
    await scope.stopPlayback();
    if (!scope.isMounted() ||
        generation != _generation ||
        scope.readCurrentUserId() != userId) {
      return;
    }
    final takePath =
        scope.readState().echoFeedbackByEntry[entry.id]?.takePath ??
        entry.lastTakePath ??
        scope.readKnownEntry(entry.id)?.lastTakePath;
    if (takePath == null || takePath.isEmpty) return;
    if (!await File(takePath).exists()) return;
    if (!scope.isMounted() ||
        generation != _generation ||
        scope.readCurrentUserId() != userId) {
      return;
    }
    final preview = _ensureTakePreview();
    try {
      if (scope.readState().playingTakeEntryId == entry.id &&
          preview.loadedPath != null &&
          p.equals(p.absolute(preview.loadedPath!), p.absolute(takePath))) {
        await preview.playOrPauseTake(takePath);
        if (!scope.isMounted() ||
            generation != _generation ||
            scope.readCurrentUserId() != userId) {
          await preview.stop();
        }
        return;
      }
      await preview.play(takePath);
      if (!scope.isMounted() ||
          generation != _generation ||
          scope.readCurrentUserId() != userId) {
        await preview.stop();
        return;
      }
      scope.updateState(
        (state) => state.copyWith(playingTakeEntryId: entry.id),
      );
    } on Object catch (e, st) {
      _takePreviewLog.warning('Mini-Echo take playback failed: $e', e, st);
      if (scope.isMounted()) {
        scope.updateState(
          (state) => state.copyWith(clearPlayingTakeEntryId: true),
        );
      }
    }
  }

  /// Releases the playing subscription and stops preview audio.
  Future<void> dispose() async {
    _generation++;
    await _takePlayingSub?.cancel();
    _takePlayingSub = null;
    await _takePreview?.stop();
    _takePreview = null;
  }
}
