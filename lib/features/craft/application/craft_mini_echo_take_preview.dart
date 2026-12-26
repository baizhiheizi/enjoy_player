/// Mini-Echo retained take preview playback lifecycle.
library;

import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';

final _takePreviewLog = logNamed('craft.takePlayback');

final class CraftMiniEchoTakePreview {
  CraftMiniEchoTakePreview({
    required this.env,
    required this._readPreviewPlayer,
    required this._beforePreview,
    required this._focusEntry,
    required this._takePathFor,
  });

  final CraftSessionEnv env;
  final RecordingPreviewPlayback Function() _readPreviewPlayer;
  final Future<void> Function() _beforePreview;
  final void Function(String entryId) _focusEntry;
  final String? Function(CraftEntryModel entry) _takePathFor;

  RecordingPreviewPlayback? _takePreview;
  StreamSubscription<bool>? _takePlayingSub;
  int _previewGeneration = 0;
  String? _playingTakeEntryId;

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

  Future<void> stop() async {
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

  Future<void> toggle(CraftEntryModel entry) async {
    _focusEntry(entry.id);
    final generation = ++_previewGeneration;
    final userId = env.currentUserId;
    final currentSession = env.guard(userId);
    await _beforePreview();
    if (!env.isMounted ||
        generation != _previewGeneration ||
        !currentSession()) {
      return;
    }
    final takePath = _takePathFor(entry);
    if (takePath == null || takePath.isEmpty) return;
    if (!await File(takePath).exists()) return;
    if (!env.isMounted ||
        generation != _previewGeneration ||
        !currentSession()) {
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
            !currentSession()) {
          await preview.stop();
        }
        return;
      }
      await preview.play(takePath);
      if (!env.isMounted ||
          generation != _previewGeneration ||
          !currentSession()) {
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
    await _takePlayingSub?.cancel();
    _takePlayingSub = null;
    await _takePreview?.stop();
    _takePreview = null;
  }
}
