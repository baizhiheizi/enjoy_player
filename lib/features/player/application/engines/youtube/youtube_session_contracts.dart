/// Leaf contracts decoupling YouTube audibility and poll loops from [YoutubeSession].
library;

import 'package:enjoy_player/features/player/application/engines/youtube/youtube_play_retry_policy.dart';

/// Shared YouTube poll/hint timing constants.
const int kYoutubePauseConfirmPollTicks = 3;

/// Session surface consumed by `YoutubeAudiblePlaybackPolicy`.
abstract interface class YoutubeAudibilitySession {
  String get videoId;
  bool get disposed;
  bool get playing;
  bool get playbackCompleted;
  bool get needsVolumeRestore;
  bool get volumeRestorePending;
  Duration get lastPosition;
  YouTubePlayRetryPolicy get playRetry;

  void armVolumeRestorePending({required Duration baseline});
  void clearVolumeRestorePending();
  bool noteProgressForVolumeRestore(Duration position);
  void noteVolumeRestored();
}

/// Session surface consumed by `YoutubeWebViewPollLoop`.
abstract interface class YoutubePollSession {
  String get videoId;
  bool get disposed;
  bool get playing;
  bool get buffering;
  bool get playbackCompleted;
  bool get explicitPlayAttempted;
  int get pausedPollStreak;
  Duration get lastPosition;
  Duration get lastDuration;
  YouTubePlayRetryPolicy get playRetry;

  bool isImmediatePause();
  void emitPosition(Duration d);
  void emitDuration(Duration d);
  void emitBuffering(bool v);
  void noteEnded();
  void notePlayingConfirmed();
  void notePauseStreak(int streak);
  void resetPauseStreak();
  void notePauseConfirmed();
  void clearUserPlayInFlight();
  void noteAutoPlayRetry();
  void scheduleRecoveryHint();
}
