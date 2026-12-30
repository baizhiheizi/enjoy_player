/// Preview playback interfaces and clip-boundary watcher (ADR-0003).
library;

import 'dart:async';

/// Arms a one-shot listener that invokes [onEnd] when [position] reaches [end].
///
/// Used by `RecordingPreviewPlayer.playClip`; exposed for unit tests without
/// constructing a native media_kit player.
StreamSubscription<Duration> armClipEndWatcher({
  required Stream<Duration> position,
  required Duration end,
  required void Function() onEnd,
}) {
  var done = false;
  late final StreamSubscription<Duration> sub;
  sub = position.listen((pos) {
    if (done) return;
    if (pos >= end) {
      done = true;
      onEnd();
    }
  });
  return sub;
}

/// Take-preview API used by shadow-reading UI (ADR-0003 second player).
///
/// Production impl: `RecordingPreviewPlayer`. Tests may stub this without
/// constructing a native media_kit player.
abstract class RecordingPreviewPlayback {
  String? get loadedPath;
  Stream<Duration> get position;
  Stream<Duration> get duration;
  Stream<bool> get playing;

  Future<void> play(String path);
  Future<void> seek(Duration position);
  Future<void> playClip(String path, Duration start, Duration end);
  Future<void> playOrPauseTake(String path);
  Future<void> stop();
  Future<void> dispose();
}

/// Extended preview transport adding pause/resume, completion, and URL replay
/// without widening [RecordingPreviewPlayback] for take-preview stubs.
abstract interface class RecordingPreviewTransport
    implements RecordingPreviewPlayback {
  Stream<void> get completed;
  Future<void> pause();

  /// Returns `true` when playback resumed, or `false` when focus was denied or
  /// nothing is allocated.
  Future<bool> resume();

  /// Returns `true` when playback started, or `false` when focus was denied.
  Future<bool> playUrl(String url);

  /// Returns `true` when local file playback started, or `false` when focus
  /// was denied.
  Future<bool> playFile(String path);
}

/// Broadcast stream controllers kept alive across idle native player disposal.
final class PreviewStreamBundle {
  final StreamController<Duration> position =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> duration =
      StreamController<Duration>.broadcast();
  final StreamController<bool> playing = StreamController<bool>.broadcast();
  final StreamController<void> completed = StreamController<void>.broadcast();
  final List<StreamSubscription<Object?>> _subs =
      <StreamSubscription<Object?>>[];

  void replaceSubs(Iterable<StreamSubscription<Object?>> subs) {
    unawaited(cancelSubs());
    _subs.addAll(subs);
  }

  Future<void> cancelSubs() async {
    if (_subs.isEmpty) return;
    final copy = List<StreamSubscription<Object?>>.of(_subs);
    _subs.clear();
    await Future.wait(copy.map((sub) => sub.cancel()));
  }

  Future<void> closeAll() => Future.wait([
    if (!position.isClosed) position.close(),
    if (!duration.isClosed) duration.close(),
    if (!playing.isClosed) playing.close(),
    if (!completed.isClosed) completed.close(),
  ]);
}
