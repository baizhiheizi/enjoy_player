import 'dart:async';

import 'package:enjoy_player/features/pronounce/application/pronounce_audio_engine.dart';

/// In-memory fake for unit tests.
final class FakePronounceAudioEngine implements PronounceAudioEngine {
  final _complete = StreamController<void>.broadcast();
  final List<String> playedUrls = <String>[];
  int stopCount = 0;
  bool disposed = false;

  @override
  Stream<void> get onComplete => _complete.stream;

  @override
  Future<void> playUrl(String url) async {
    playedUrls.add(url);
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  void emitComplete() {
    if (!_complete.isClosed) _complete.add(null);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    await _complete.close();
  }
}
