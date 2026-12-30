/// One microphone capture lifecycle behind the [MicRecorder] seam.
///
/// Deep module: the policies every recording surface must agree on live here —
/// microphone permission (typed [MicPermissionDeniedException]), the shared
/// 16 kHz mono WAV config (web-client and Azure-Speech aligned; see
/// [buildMicRecordConfig]), output-directory creation, and the
/// recreate-the-recorder-after-every-stop-or-failed-start Windows
/// workaround. Callers own the per-surface identity only: the directory, the
/// file naming, the chosen device, and what to do with the resulting WAV.
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';

import 'package:enjoy_player/core/audio/mic_recorder.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/file_cleanup.dart';

final _log = logNamed('MicCaptureSession');

/// Microphone permission was denied by the OS.
class MicPermissionDeniedException implements Exception {
  const MicPermissionDeniedException();

  @override
  String toString() => 'microphone permission denied';
}

/// Capture config aligned with the web client and Azure Speech expectations.
///
/// 16 kHz mono PCM16 WAV avoids stereo downmix loss (one mic channel + one
/// silent / out-of-phase channel cancelling each other to zero) and matches
/// what the Azure Speech SDK accepts directly without downstream re-encoding.
///
/// `device` is the user's chosen (or auto-picked, non-virtual) microphone —
/// this is what stops Windows from silently picking GlideX / VoiceMeeter /
/// Stereo-Mix loopback devices.
RecordConfig buildMicRecordConfig(InputDevice? device) => RecordConfig(
  encoder: AudioEncoder.wav,
  sampleRate: 16000,
  numChannels: 1,
  device: device,
);

/// Capture config for Craft 2.0 voice input (16 kHz mono PCM16 WAV).
RecordConfig buildCraftMicRecordConfig(InputDevice? device) =>
    buildMicRecordConfig(device);

/// Hands every surface its own [MicCaptureSession] so concurrently mounted
/// surfaces never share recorder state.
final micCaptureSessionFactoryProvider = Provider<MicCaptureSession Function()>(
  (ref) => MicCaptureSession.new,
);

class MicCaptureSession {
  MicCaptureSession({MicRecorder Function()? recorderFactory})
    : _recorderFactory = recorderFactory ?? PackageRecordMicRecorder.new {
    _recorder = _recorderFactory();
  }

  final MicRecorder Function() _recorderFactory;

  late MicRecorder _recorder;
  bool _active = false;
  bool _paused = false;

  /// Whether a capture is currently in flight on the microphone.
  bool get isActive => _active;

  /// Whether the active capture is currently paused.
  bool get isPaused => _paused;

  /// Begins capturing into [directory]/[filename] (the directory is created
  /// when missing). Throws [MicPermissionDeniedException] when the OS denies
  /// the microphone, or propagates recorder errors — a failed [start] also
  /// swaps in a fresh recorder so the next attempt does not reuse the
  /// possibly-stale instance.
  Future<void> start({
    required Directory directory,
    required String filename,
    InputDevice? device,
    RecordConfig? config,
  }) async {
    final granted = await _recorder.hasPermission();
    if (!granted) {
      throw const MicPermissionDeniedException();
    }
    await directory.create(recursive: true);
    try {
      await _recorder.start(
        config ?? buildMicRecordConfig(device),
        path: p.join(directory.path, filename),
      );
    } catch (e, st) {
      _log.warning('mic recorder start failed', e, st);
      await _recreateRecorder();
      rethrow;
    }
    _active = true;
    _paused = false;
  }

  /// Pauses the active capture. Returns `true` when the recorder transitioned
  /// into paused state.
  Future<bool> pause() async {
    if (!_active || _paused) return false;
    try {
      await _recorder.pause();
      _paused = true;
      return true;
    } catch (e, st) {
      _log.warning('mic recorder pause failed', e, st);
      return false;
    }
  }

  /// Resumes a paused capture. Returns `true` when the recorder transitioned
  /// back into recording state.
  Future<bool> resume() async {
    if (!_active || !_paused) return false;
    try {
      await _recorder.resume();
      _paused = false;
      return true;
    } catch (e, st) {
      _log.warning('mic recorder resume failed', e, st);
      return false;
    }
  }

  /// Ends the capture and returns the written WAV path, or `null` when
  /// nothing was captured (or no capture is active). The file is kept — the
  /// caller decides whether it is a keeper or a temp file.
  Future<String?> stop() async {
    if (!_active) return null;
    _active = false;
    _paused = false;
    final path = await _stopAndRecreate();
    return path;
  }

  /// Ends the capture and discards the written WAV.
  Future<void> cancel() async {
    if (!_active) return;
    _active = false;
    _paused = false;
    final path = await _stopAndRecreate();
    await deleteFileIfExists(path, log: _log);
  }

  /// Ends any in-flight capture (discarding its WAV) and releases the
  /// recorder. Safe to call from a widget `dispose`.
  Future<void> dispose() async {
    if (_active) {
      _active = false;
      _paused = false;
      String? path;
      try {
        path = await _recorder.stop();
      } catch (e, st) {
        _log.fine('mic recorder stop on dispose', e, st);
      }
      await deleteFileIfExists(path, log: _log);
    }
    try {
      await _recorder.dispose();
    } catch (e, st) {
      _log.fine('mic recorder dispose failed', e, st);
    }
  }

  /// Live amplitude readings while a capture is running. Subscribe after
  /// [start]; the subscription binds to the recorder instance of that capture.
  Stream<Amplitude> amplitudeEvents([
    Duration interval = const Duration(milliseconds: 100),
  ]) => _recorder.onAmplitudeChanged(interval);

  Future<String?> _stopAndRecreate() async {
    String? path;
    try {
      path = await _recorder.stop();
    } catch (e, st) {
      _log.warning('mic recorder stop failed', e, st);
    }
    await _recreateRecorder();
    return path;
  }

  /// Swaps in a fresh recorder and disposes the old one — `record` on
  /// Windows can keep stale Media Foundation state on the same instance, so
  /// reusing it after a stop or a failed start quietly produces a
  /// zero-sample WAV ("second take won't record").
  Future<void> _recreateRecorder() async {
    final old = _recorder;
    _recorder = _recorderFactory();
    try {
      await old.dispose();
    } catch (e, st) {
      _log.fine('mic recorder dispose after recreate failed', e, st);
    }
  }
}
