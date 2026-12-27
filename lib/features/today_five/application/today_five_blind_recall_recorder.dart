/// Ephemeral microphone capture and preview-playback helper for blind recall.
library;

import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:enjoy_player/core/audio/recording_preview_player.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';

final _log = logNamed('today5min');

final class TodayFiveBlindRecallRecorder {
  TodayFiveBlindRecallRecorder({
    required this._micFactory,
    required this._resolveCaptureDir,
    required this._readPreviewPlayer,
    required this._onPlayingChanged,
  });

  final MicCaptureSession Function() _micFactory;
  final Future<Directory> Function() _resolveCaptureDir;
  final RecordingPreviewPlayback Function() _readPreviewPlayer;
  final void Function(bool playing) _onPlayingChanged;

  MicCaptureSession? _mic;
  RecordingPreviewPlayback? _previewPlayer;
  StreamSubscription<bool>? _previewSub;
  String? _takePath;
  int _generation = 0;
  bool _disposed = false;

  String? get takePath => _takePath;
  bool get hasTake => _takePath != null;

  /// Begins recording a temporary take; returns `false` if unavailable or stale.
  Future<({bool started, bool micUnavailable})> startCapture() async {
    await discard();
    if (_disposed) return (started: false, micUnavailable: false);
    final gen = ++_generation;
    final mic = _micFactory();
    _mic = mic;
    try {
      final dir = await _resolveCaptureDir();
      if (_disposed || gen != _generation) {
        await _disposeMic(mic);
        return (started: false, micUnavailable: false);
      }
      final filename =
          'blind_recall_${DateTime.now().microsecondsSinceEpoch}.wav';
      await mic.start(directory: dir, filename: filename);
      if (_disposed || gen != _generation) {
        await _cancelAndDisposeMic(mic);
        return (started: false, micUnavailable: false);
      }
      return (started: true, micUnavailable: false);
    } on MicPermissionDeniedException {
      if (identical(_mic, mic)) _mic = null;
      await _disposeMic(mic);
      return (started: false, micUnavailable: !_disposed && gen == _generation);
    } on Object catch (e, st) {
      _log.warning('blind recall mic start failed', e, st);
      if (identical(_mic, mic)) _mic = null;
      await _disposeMic(mic);
      return (started: false, micUnavailable: !_disposed && gen == _generation);
    }
  }

  /// Stops the active capture and retains the written WAV path for preview.
  Future<bool> stopCapture() async {
    final gen = ++_generation;
    final mic = _mic;
    _mic = null;
    if (mic == null) return false;
    String? savedPath;
    try {
      savedPath = await mic.stop();
    } on Object catch (e, st) {
      _log.warning('blind recall mic stop failed', e, st);
    }
    await _disposeMic(mic);
    if (_disposed || gen != _generation) {
      await deleteFileIfExists(savedPath, log: _log);
      return false;
    }
    _takePath = savedPath;
    return true;
  }

  /// Starts playback of the retained take through the shared preview owner.
  Future<bool> playTake() async {
    final path = _takePath;
    if (path == null || _disposed) return false;
    final preview = _previewPlayer ??= _readPreviewPlayer();
    await _previewSub?.cancel();
    _previewSub = preview.playing.listen((playing) {
      if (!_disposed) _onPlayingChanged(playing);
    });
    try {
      await preview.play(path);
      return !_disposed;
    } on Object catch (e, st) {
      _log.warning('blind recall take playback failed', e, st);
      await stopPreview();
      return false;
    }
  }

  /// Stops preview playback when it was started by this helper.
  Future<void> stopPreview() async {
    await _previewSub?.cancel();
    _previewSub = null;
    final preview = _previewPlayer;
    if (preview != null) {
      try {
        await preview.stop();
      } on Object catch (e, st) {
        _log.fine('blind recall preview stop failed', e, st);
      }
    }
    if (!_disposed) _onPlayingChanged(false);
  }

  /// Cancels any active capture, stops preview playback, and deletes the take.
  Future<void> discard() async {
    _generation++;
    await stopPreview();
    final mic = _mic;
    _mic = null;
    if (mic != null) {
      await _cancelAndDisposeMic(mic);
    }
    final path = _takePath;
    _takePath = null;
    await deleteFileIfExists(path, log: _log);
  }

  /// Releases all resources permanently; safe from `State.dispose`.
  void dispose() {
    _disposed = true;
    _generation++;
    unawaited(_previewSub?.cancel());
    _previewSub = null;
    final preview = _previewPlayer;
    _previewPlayer = null;
    if (preview != null) unawaited(preview.stop());
    final mic = _mic;
    _mic = null;
    if (mic != null) unawaited(mic.dispose());
    final path = _takePath;
    _takePath = null;
    if (path != null) unawaited(deleteFileIfExists(path, log: _log));
  }

  Future<void> _cancelAndDisposeMic(MicCaptureSession mic) async {
    try {
      await mic.cancel();
    } on Object catch (e, st) {
      _log.fine('blind recall mic cancel failed', e, st);
    }
    await _disposeMic(mic);
  }

  Future<void> _disposeMic(MicCaptureSession mic) async {
    try {
      await mic.dispose();
    } on Object catch (e, st) {
      _log.fine('blind recall mic dispose failed', e, st);
    }
  }
}
