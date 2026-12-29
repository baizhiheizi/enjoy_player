/// One Craft microphone capture channel (voice dock or Mini-Echo take).
///
/// Owns the per-take mic lifecycle — a fresh [MicCaptureSession] on every
/// `start`, the shared temp capture directory, the user's chosen input
/// device, and the amplitude subscription — so the owning controller only
/// maps outcomes into `CraftEntriesState` and routes the finished file.
library;

import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/audio/mic_capture_session.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Directory shared by all Craft captures under the OS temp dir.
Future<Directory> defaultCraftCaptureDirectory() async {
  final tmp = await getTemporaryDirectory();
  final dir = Directory(p.join(tmp.path, 'craft_captures'));
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

typedef CraftCaptureAmplitudeCallback = void Function(Amplitude amplitude);

final class CraftCaptureSession {
  CraftCaptureSession({
    MicCaptureSession Function()? micFactory,
    Future<Directory> Function()? resolveDirectory,
    InputDevice? Function()? resolveDevice,
  }) : _micFactory = micFactory ?? MicCaptureSession.new,
       _resolveDirectory = resolveDirectory ?? defaultCraftCaptureDirectory,
       _resolveDevice = resolveDevice ?? (() => null);

  final MicCaptureSession Function() _micFactory;
  final Future<Directory> Function() _resolveDirectory;
  final InputDevice? Function() _resolveDevice;

  MicCaptureSession? _mic;
  StreamSubscription<Amplitude>? _ampSub;
  final Set<MicCaptureSession> _startingMics =
      Set<MicCaptureSession>.identity();
  bool _disposed = false;

  /// Starts a fresh capture into the shared directory using a dedicated
  /// [MicCaptureSession] handle, returning that handle so callers can cancel a
  /// stale start without touching a newer capture. Only binds [onAmplitude]
  /// when [mic] is still the active handle after `mic.start` resolves.
  Future<MicCaptureSession> start({
    required String filename,
    RecordConfig? Function(InputDevice? device)? buildConfig,
    CraftCaptureAmplitudeCallback? onAmplitude,
  }) async {
    await _ampSub?.cancel();
    _ampSub = null;
    final previous = _mic;
    if (previous != null && !_startingMics.contains(previous)) {
      await previous.dispose();
    }
    final mic = _micFactory();
    _mic = mic;
    _startingMics.add(mic);
    final device = _resolveDevice();
    try {
      await mic.start(
        directory: await _resolveDirectory(),
        filename: filename,
        device: device,
        config: buildConfig?.call(device),
      );
    } catch (_) {
      _startingMics.remove(mic);
      if (identical(_mic, mic)) {
        _mic = null;
      }
      await mic.dispose();
      rethrow;
    }
    _startingMics.remove(mic);
    if (_disposed) {
      if (identical(_mic, mic)) {
        _mic = null;
      }
      await mic.cancel();
      await mic.dispose();
      return mic;
    }
    if (onAmplitude != null && identical(_mic, mic)) {
      _ampSub = mic.amplitudeEvents().listen(onAmplitude);
    }
    return mic;
  }

  /// Cancels and disposes a specific [mic] handle returned by [start] without
  /// disturbing a newer capture on this channel.
  Future<void> cancelMic(MicCaptureSession mic) async {
    if (identical(_mic, mic)) {
      await _ampSub?.cancel();
      _ampSub = null;
      _mic = null;
    }
    await mic.cancel();
    await mic.dispose();
  }

  /// Pauses the active capture on this channel.
  Future<bool> pause() async {
    final mic = _mic;
    if (mic == null) return false;
    return mic.pause();
  }

  /// Resumes a paused capture on this channel.
  Future<bool> resume() async {
    final mic = _mic;
    if (mic == null) return false;
    return mic.resume();
  }

  /// Ends the capture (dropping the amplitude subscription) and returns the
  /// recorded file path, or `null` when nothing was captured.
  Future<String?> stop() async {
    await _ampSub?.cancel();
    _ampSub = null;
    return _mic?.stop();
  }

  /// Ends the capture and discards the recorded file.
  Future<void> cancel() async {
    await _ampSub?.cancel();
    _ampSub = null;
    await _mic?.cancel();
  }

  /// Ends any in-flight capture and releases the mic.
  Future<void> dispose() async {
    _disposed = true;
    await _ampSub?.cancel();
    _ampSub = null;
    final mic = _mic;
    _mic = null;
    if (mic != null && !_startingMics.contains(mic)) {
      await mic.dispose();
    }
  }
}
