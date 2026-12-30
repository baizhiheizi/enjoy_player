part of 'youtube_session.dart';

/// Session event bus: broadcast streams, emit verbs, and teardown.
mixin YoutubeSessionEvents
    on YoutubeSessionBase, YoutubeSessionWebViewLifecycle, YoutubeSessionHint {
  final StreamController<Duration> positionCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<Duration> durationCtrl =
      StreamController<Duration>.broadcast();
  final StreamController<bool> playingCtrl = StreamController<bool>.broadcast();
  final StreamController<bool> bufferingCtrl =
      StreamController<bool>.broadcast();
  final StreamController<void> completedCtrl =
      StreamController<void>.broadcast();

  Duration _lastPosition = Duration.zero;
  Duration _lastDuration = Duration.zero;
  bool _firstBufferingOffReceived = false;

  Stream<Duration> get position => positionCtrl.stream;
  Stream<Duration> get duration => durationCtrl.stream;
  Stream<bool> get playingStream => playingCtrl.stream;
  Stream<bool> get bufferingStream => bufferingCtrl.stream;
  Stream<void> get completed => completedCtrl.stream;

  Duration get lastPosition => _lastPosition;
  Duration get lastDuration => _lastDuration;

  ({bool playing, bool buffering}) get transportSnapshot =>
      (playing: _playing, buffering: _buffering);

  void emitPosition(Duration d) {
    if (_disposed || positionCtrl.isClosed) return;
    if (d == _lastPosition) return;
    _lastPosition = d;
    positionCtrl.add(d);
  }

  void emitDuration(Duration d) {
    if (_disposed || durationCtrl.isClosed) return;
    if (d == _lastDuration) return;
    _lastDuration = d;
    durationCtrl.add(d);
  }

  void emitPlaying(bool v) {
    if (_disposed || playingCtrl.isClosed) return;
    if (v == _playing) return;
    _playing = v;
    playingCtrl.add(v);
    playRetry.notePlayingTransition(v);
    if (v) {
      _cancelHint();
      if (_tapToPlayHintActive) {
        _tapToPlayHintActive = false;
        bumpMountTick();
      }
    }
  }

  void emitBuffering(bool v) {
    if (_disposed || bufferingCtrl.isClosed) return;
    if (v == _buffering) return;
    _buffering = v;
    bufferingCtrl.add(v);
    if (!v && !_firstBufferingOffReceived) {
      _firstBufferingOffReceived = true;
      bumpMountTick();
    }
    if (v) {
      _cancelHint();
      if (_tapToPlayHintActive) {
        _tapToPlayHintActive = false;
        bumpMountTick();
      }
    } else {
      _scheduleHint();
    }
  }

  Future<void> closeStreams() async {
    _cancelHint();
    _disposed = true;
    _mountRequested = false;
    bumpMountTick();
    await positionCtrl.close();
    await durationCtrl.close();
    await playingCtrl.close();
    await bufferingCtrl.close();
    await completedCtrl.close();
  }
}

/// First-play unmute state machine and page-side seek hand-off.
mixin YoutubeSessionVolumeRestore on YoutubeSessionBase {
  bool _volumeRestorePending = false;
  Duration? _volumeRestoreBaselinePosition;
  int _progressAdvanceTicks = 0;
  int _documentGen = 0;
  int _volumeRestoredDocGen = -1;
  double _volumeNormalized = 1;
  double? _pendingSeekSeconds;

  bool get volumeRestorePending => _volumeRestorePending;
  int get documentGen => _documentGen;
  int get volumeRestoredDocGen => _volumeRestoredDocGen;
  double get volumeNormalized => _volumeNormalized;

  bool get needsVolumeRestore =>
      _volumeRestoredDocGen != _documentGen && !_disposed;

  void clearVolumeRestorePending() {
    _volumeRestorePending = false;
    _volumeRestoreBaselinePosition = null;
    _progressAdvanceTicks = 0;
  }

  void noteVolumeRestored() => _volumeRestoredDocGen = _documentGen;

  void noteWatchDocumentLoaded() => _documentGen++;

  void armVolumeRestorePending({required Duration baseline}) {
    _volumeRestorePending = true;
    _volumeRestoreBaselinePosition = baseline;
    _progressAdvanceTicks = 0;
  }

  bool noteProgressForVolumeRestore(Duration position) {
    if (!_volumeRestorePending) return false;
    final baseline = _volumeRestoreBaselinePosition ?? Duration.zero;
    if (position > baseline) {
      _progressAdvanceTicks++;
      _volumeRestoreBaselinePosition = position;
    }
    return _progressAdvanceTicks >= YoutubeSession.progressConfirmTicks;
  }

  double storeVolumeNormalized(double volume) {
    _volumeNormalized = volume.clamp(0, 1);
    return _volumeNormalized;
  }

  void setPendingSeekSeconds(double? seconds) => _pendingSeekSeconds = seconds;

  double? takePendingSeekSeconds() {
    final seconds = _pendingSeekSeconds;
    _pendingSeekSeconds = null;
    return seconds;
  }
}

/// Transport command orchestration and end-of-media latch.
mixin YoutubeSessionTransport
    on
        YoutubeSessionBase,
        YoutubeSessionEvents,
        YoutubeSessionWatchNavigation,
        YoutubeSessionVolumeRestore,
        YoutubeSessionHint,
        YoutubeSessionWebViewLifecycle {
  bool get userPlayInFlight => playRetry.userPlayInFlight;

  int get pausedPollStreak => _pausedPollStreak;

  void markCompleted() {
    if (_playbackCompleted) return;
    _playbackCompleted = true;
    if (!_disposed && !completedCtrl.isClosed) {
      completedCtrl.add(null);
    }
  }

  void resetCompletionFlag() => _playbackCompleted = false;

  void _resetTransportLatches({required String videoId}) {
    _cancelHint();
    _tapToPlayHintActive = false;
    _explicitPlayAttempted = false;
    playRetry.reset();
    clearVolumeRestorePending();
    _volumeRestoredDocGen = -1;
    _videoId = videoId;
    _playbackCompleted = false;
    resetWatchPageExpectations(firstPlaying: false);
  }

  void resetForOpen(String newVideoId) {
    _resetTransportLatches(videoId: newVideoId);
    _loggedFirstPlaying = false;
    _firstBufferingOffReceived = false;
    noteWatchDocumentLoaded();
    emitBuffering(true);
    emitPlaying(false);
    emitPosition(Duration.zero);
    emitDuration(Duration.zero);
  }

  void resetForClear({bool keepMounted = false}) {
    _resetTransportLatches(videoId: '');
    _mountRequested = keepMounted;
    emitPlaying(false);
    emitBuffering(false);
    emitPosition(Duration.zero);
    bumpMountTick();
  }

  void beginUserPlay() {
    playRetry.beginUserPlay();
    if (_buffering && !_playing) {
      emitBuffering(false);
    }
  }

  void noteUserPauseCommand() => playRetry.noteUserPauseCommand();

  void beginPlayAfterEnd() {
    emitPlaying(false);
    beginUserPlay();
    emitBuffering(true);
  }

  void stopPlayback() {
    noteUserPauseCommand();
    emitPlaying(false);
    emitBuffering(false);
    emitPosition(Duration.zero);
    resetCompletionFlag();
  }

  void noteCommandFailed() {
    playRetry.noteUserPlayUnresolved();
    emitBuffering(false);
  }

  void noteAutoPlayRetry() => playRetry.noteAutoPlayRetry();

  void notePlayingConfirmed() {
    _pausedPollStreak = 0;
    _playbackCompleted = false;
    emitPlaying(true);
  }

  void noteUserPlayUnresolved() {
    playRetry.noteUserPlayUnresolved();
    emitPlaying(false);
    emitBuffering(false);
  }

  void noteEnded() {
    _pausedPollStreak = 0;
    playRetry.noteEnded();
    markCompleted();
    emitPlaying(false);
    emitBuffering(false);
  }

  void notePauseConfirmed() {
    _pausedPollStreak = 0;
    emitPlaying(false);
    emitBuffering(false);
  }

  void clearUserPlayInFlight() => playRetry.consumeBudget();

  void markExplicitPlayAttempt() => _explicitPlayAttempted = true;

  void notePauseStreak(int streak) => _pausedPollStreak = streak;

  void resetPauseStreak() => _pausedPollStreak = 0;
}
