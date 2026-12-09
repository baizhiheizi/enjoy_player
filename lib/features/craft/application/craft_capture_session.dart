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

  /// Disposes any previous mic, starts a fresh capture into the shared
  /// directory, and — when [onAmplitude] is given — subscribes to the new
  /// mic's amplitude events. Mic start errors (including
  /// [MicPermissionDeniedException]) propagate to the caller.
  Future<void> start({
    required String filename,
    RecordConfig? Function(InputDevice? device)? buildConfig,
    CraftCaptureAmplitudeCallback? onAmplitude,
  }) async {
    await _mic?.dispose();
    final mic = _micFactory();
    _mic = mic;
    final device = _resolveDevice();
    await mic.start(
      directory: await _resolveDirectory(),
      filename: filename,
      device: device,
      config: buildConfig?.call(device),
    );
    if (onAmplitude != null) {
      _ampSub = mic.amplitudeEvents().listen(onAmplitude);
    }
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
    await _ampSub?.cancel();
    _ampSub = null;
    await _mic?.dispose();
    _mic = null;
  }
}
