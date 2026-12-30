import 'dart:async';

import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';

final class FakeCraftCardAudioEngine implements CraftCardAudioEngine {
  final _complete = StreamController<void>.broadcast();
  final _played = StreamController<String>.broadcast();
  final List<String> playedPaths = <String>[];
  final List<Duration> seekPositions = <Duration>[];
  int pauseCount = 0;
  int resumeCount = 0;
  int stopCount = 0;
  bool isPlaying = false;
  bool isPaused = false;
  bool allowPlay = true;
  bool allowResume = true;
  Duration position = Duration.zero;
  bool disposed = false;

  @override
  Stream<void> get onComplete => _complete.stream;

  Stream<String> get played => _played.stream;

  @override
  Future<bool> playFile(String path) async {
    if (!allowPlay) return false;
    isPlaying = true;
    isPaused = false;
    position = Duration.zero;
    playedPaths.add(path);
    if (!_played.isClosed) _played.add(path);
    return true;
  }

  @override
  Future<void> pause() async {
    pauseCount++;
    if (isPlaying) {
      isPlaying = false;
      isPaused = true;
    }
  }

  @override
  Future<bool> resume() async {
    resumeCount++;
    if (!allowResume) return false;
    if (isPaused) {
      isPaused = false;
      isPlaying = true;
    }
    return true;
  }

  @override
  Future<void> seek(Duration position) async {
    seekPositions.add(position);
    this.position = position;
  }

  @override
  Future<void> stop() async {
    stopCount++;
    isPlaying = false;
    isPaused = false;
    position = Duration.zero;
  }

  void emitComplete() {
    isPlaying = false;
    isPaused = false;
    position = Duration.zero;
    if (!_complete.isClosed) _complete.add(null);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _complete.close();
    await _played.close();
  }
}
