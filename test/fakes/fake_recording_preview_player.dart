import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/audio/recording_preview_player.dart';

/// Offline [RecordingPreviewPlayback] double recording preview calls and
/// emitting playback states on demand.
class FakeRecordingPreviewPlayer implements RecordingPreviewPlayback {
  FakeRecordingPreviewPlayer({
    this.throwOnPlay = false,
    this.resolveAbsolutePath = false,
    this.emitPlayingOnActions = false,
  });

  final bool resolveAbsolutePath;
  final bool emitPlayingOnActions;
  bool throwOnPlay;

  final StreamController<bool> _playing = StreamController<bool>.broadcast();
  final List<String> playOrPauseCalls = <String>[];
  String? _loaded;
  int playCalls = 0;
  int pauseCalls = 0;
  int stopCalls = 0;

  @override
  String? get loadedPath => _loaded;

  @override
  Stream<bool> get playing => _playing.stream;

  @override
  Stream<Duration> get position => const Stream<Duration>.empty();

  @override
  Stream<Duration> get duration => const Stream<Duration>.empty();

  String _normalize(String path) =>
      resolveAbsolutePath ? File(path).absolute.path : path;

  @override
  Future<void> play(String path) async {
    playCalls++;
    _loaded = _normalize(path);
    if (emitPlayingOnActions) _playing.add(true);
  }

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> playClip(String path, Duration start, Duration end) async {}

  @override
  Future<void> playOrPauseTake(String path) async {
    pauseCalls++;
    playOrPauseCalls.add(path);
    if (throwOnPlay) throw StateError('play failed');
    if (emitPlayingOnActions) {
      _playing.add(false);
    } else {
      _loaded = _normalize(path);
    }
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _loaded = null;
    if (emitPlayingOnActions) _playing.add(false);
  }

  @override
  Future<void> dispose() async {
    await _playing.close();
  }
}
