/// Playback, karaoke highlight, and audio-mutex controller for
/// [AssessmentResultBody].
library;

import 'dart:async';
import 'dart:io';

import 'package:azure_speech/azure_speech.dart';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/pronounce/application/pronounce_playback_controller.dart';
import 'package:enjoy_player/features/shadow_reading/domain/assessment_word_timing.dart';

final _log = logNamed('assessmentResult');

enum AssessmentTakePlayMode { idle, fullTake, wordClip }

class AssessmentPlaybackController {
  AssessmentPlaybackController({
    required this.isMounted,
    required this.onStateChanged,
    required this.currentRecordingPath,
  });

  final bool Function() isMounted;
  final VoidCallback onStateChanged;
  final String? Function() currentRecordingPath;

  final ValueNotifier<int?> karaokeWordIndex = ValueNotifier<int?>(null);

  PronouncePlaybackController? _pronounce;
  RecordingPreviewPlayback? _preview;
  AssessmentTakePlayMode mode = AssessmentTakePlayMode.idle;
  bool recordingPlayable = false;

  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<bool>? _playingSub;

  void attachServices({
    required PronouncePlaybackController pronounce,
    required RecordingPreviewPlayback preview,
  }) {
    _pronounce ??= pronounce;
    _preview ??= preview;
  }

  void handleRecordingPathChanged(String? path) {
    final trimmed = path?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      recordingPlayable = false;
      return;
    }
    recordingPlayable = false;
    unawaited(probeRecordingPlayable(trimmed));
  }

  Future<void> probeRecordingPlayable(String path) async {
    final exists = await File(path).exists();
    if (!isMounted() || currentRecordingPath()?.trim() != path) return;
    if (exists != recordingPlayable) {
      recordingPlayable = exists;
      onStateChanged();
    }
  }

  void dispose() {
    karaokeWordIndex.dispose();
    unawaited(_positionSub?.cancel() ?? Future<void>.value());
    unawaited(_playingSub?.cancel() ?? Future<void>.value());
    _positionSub = null;
    _playingSub = null;
    final preview = _preview;
    if (preview != null) {
      unawaited(
        preview.stop().catchError((Object e, StackTrace st) {
          _log.fine('preview stop on dispose failed', e, st);
        }),
      );
    }
    final pronounce = _pronounce;
    if (pronounce != null) {
      unawaited(
        pronounce.stop().catchError((Object e, StackTrace st) {
          _log.fine('pronounce stop on dispose failed', e, st);
        }),
      );
    }
  }

  Future<void> _cancelPreviewSubs() async {
    await _positionSub?.cancel();
    _positionSub = null;
    await _playingSub?.cancel();
    _playingSub = null;
  }

  void stopPronounce(PronouncePlaybackController Function() readPronounce) {
    try {
      final ctrl = readPronounce();
      _pronounce = ctrl;
      unawaited(
        ctrl.stop().catchError((Object e, StackTrace st) {
          _log.fine('pronounce stop failed', e, st);
        }),
      );
    } on Object catch (e, st) {
      _log.fine('pronounce stop skipped', e, st);
    }
  }

  Future<void> stopPreviewPlayback({bool clearKaraoke = true}) async {
    await _cancelPreviewSubs();
    final preview = _preview;
    if (preview != null) {
      try {
        await preview.stop();
      } on Object catch (e, st) {
        _log.warning('preview stop failed', e, st);
      }
    }
    if (!isMounted()) return;
    if (clearKaraoke) karaokeWordIndex.value = null;
    mode = AssessmentTakePlayMode.idle;
    onStateChanged();
  }

  void _listenPlayingEnded(RecordingPreviewPlayback preview) {
    unawaited(_playingSub?.cancel());
    _playingSub = preview.playing.listen((playing) {
      if (!isMounted()) return;
      if (!playing && mode != AssessmentTakePlayMode.idle) {
        karaokeWordIndex.value = null;
        mode = AssessmentTakePlayMode.idle;
        onStateChanged();
        unawaited(_cancelPreviewSubs());
      }
    });
  }

  Future<void> toggleFullTake({
    required List<AzureWordAssessment> words,
    required PronouncePlaybackController Function() readPronounce,
  }) async {
    final path = currentRecordingPath()?.trim();
    final preview = _preview;
    if (path == null || path.isEmpty || !recordingPlayable || preview == null) {
      return;
    }

    if (mode == AssessmentTakePlayMode.fullTake) {
      await stopPreviewPlayback();
      return;
    }

    stopPronounce(readPronounce);
    await _cancelPreviewSubs();
    try {
      await preview.play(path);
    } on Object catch (e, st) {
      _log.warning('full take play failed', e, st);
      final playable = await File(path).exists();
      if (!isMounted()) return;
      karaokeWordIndex.value = null;
      mode = AssessmentTakePlayMode.idle;
      recordingPlayable = playable;
      onStateChanged();
      return;
    }
    if (!isMounted()) return;
    karaokeWordIndex.value = activeWordIndex(words, 0);
    mode = AssessmentTakePlayMode.fullTake;
    onStateChanged();
    _positionSub = preview.position.listen((pos) {
      if (!isMounted() || mode != AssessmentTakePlayMode.fullTake) return;
      final next = activeWordIndex(words, pos.inMilliseconds);
      if (next != karaokeWordIndex.value) {
        karaokeWordIndex.value = next;
      }
    });
    _listenPlayingEnded(preview);
  }

  Future<void> toggleWordClip({
    required AzureWordAssessment word,
    required PronouncePlaybackController Function() readPronounce,
  }) async {
    final path = currentRecordingPath()?.trim();
    final bounds = wordClipBounds(word);
    final preview = _preview;
    if (path == null ||
        path.isEmpty ||
        !recordingPlayable ||
        bounds == null ||
        preview == null) {
      return;
    }

    if (mode == AssessmentTakePlayMode.wordClip) {
      await stopPreviewPlayback();
      return;
    }

    stopPronounce(readPronounce);
    await _cancelPreviewSubs();
    try {
      await preview.playClip(path, bounds.start, bounds.end);
    } on Object catch (e, st) {
      _log.warning('word clip play failed', e, st);
      if (!isMounted()) return;
      karaokeWordIndex.value = null;
      mode = AssessmentTakePlayMode.idle;
      onStateChanged();
      return;
    }
    if (!isMounted()) return;
    karaokeWordIndex.value = null;
    mode = AssessmentTakePlayMode.wordClip;
    onStateChanged();
    _listenPlayingEnded(preview);
  }

  void stopForWordSelect(PronouncePlaybackController Function() readPronounce) {
    stopPronounce(readPronounce);
    final preview = _preview;
    if (preview != null) {
      unawaited(
        preview.stop().catchError((Object e, StackTrace st) {
          _log.fine('preview stop on chip select failed', e, st);
        }),
      );
    }
    unawaited(_cancelPreviewSubs());
    karaokeWordIndex.value = null;
    mode = AssessmentTakePlayMode.idle;
  }

  static Logger get log => _log;
}
