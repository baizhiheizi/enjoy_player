/// Playback engine contract for Craft 2.0 MP3 clips.
library;

import 'dart:async';

abstract interface class CraftCardAudioEngine {
  Future<bool> playFile(String path);
  Future<void> pause();
  Future<bool> resume();
  Future<void> seek(Duration position);
  Future<void> stop();
  Stream<void> get onComplete;
  FutureOr<void> dispose();
}
