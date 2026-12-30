/// Playback state and broadcast streams for [YoutubePlayerEngine].
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/features/player/application/engines/youtube/youtube_audible_playback_policy.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_js_channel.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_monotonic_clock.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_play_retry_policy.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_session_contracts.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_webview_poll_loop.dart';

part 'youtube_session_transport.dart';

/// Per-session WebView attachment contract.
class YoutubeSessionWebAttachment {
  YoutubeSessionWebAttachment({
    required this.jsChannel,
    required this.onFirstPlaying,
    required this.reapplyVolume,
    required this.healPlay,
  });

  final YoutubeJsChannel? Function() jsChannel;
  final void Function() onFirstPlaying;
  final Future<void> Function() reapplyVolume;
  final Future<void> Function() healPlay;
}

/// Run-scoped state shared by every session concern mixin.
mixin YoutubeSessionBase {
  late final YouTubePlayRetryPolicy playRetry;

  String _videoId = '';
  String? _posterUrl;
  bool _disposed = false;
  bool _playbackCompleted = false;
  bool _playing = false;
  bool _buffering = true;
  bool _explicitPlayAttempted = false;
  int _pausedPollStreak = 0;

  late final YoutubeAudiblePlaybackPolicy _audibility;
  YoutubeWebViewPollLoop? _pollLoop;
  YoutubeSessionWebAttachment? _webAttachment;

  String get videoId => _videoId;
  String? get posterUrl => _posterUrl;
  bool get playing => _playing;
  bool get buffering => _buffering;
  bool get disposed => _disposed;
  bool get playbackCompleted => _playbackCompleted;
  bool get explicitPlayAttempted => _explicitPlayAttempted;
  YoutubeAudiblePlaybackPolicy get audibility => _audibility;

  /// DOM poll/interpolation loop. Throws [StateError] before [attachWebView].
  YoutubeWebViewPollLoop get pollLoop {
    final loop = _pollLoop;
    if (loop == null) {
      throw StateError('YoutubeSession.pollLoop accessed before attachWebView');
    }
    return loop;
  }

  /// True when a pause confirmation arrives soon after playback started.
  bool isImmediatePause() => playRetry.isImmediatePause();
}

/// WebView mount/unmount lifecycle and open-time init instrumentation.
mixin YoutubeSessionWebViewLifecycle on YoutubeSessionBase {
  final GlobalKey webViewHostKey = GlobalKey();
  final ValueNotifier<int> _mountTick = ValueNotifier(0);

  bool _mountRequested = false;
  bool _webViewMounted = false;
  Completer<void>? _surfaceDetached;
  Completer<void>? _webViewMountedWaiter;
  Stopwatch? _initStopwatch;

  ValueListenable<int> get mountTick => _mountTick;
  bool get shouldMountWebView => _mountRequested && !_disposed;
  bool get webViewMounted => _webViewMounted;

  void noteWebViewMounted() {
    _webViewMounted = true;
    final waiter = _webViewMountedWaiter;
    _webViewMountedWaiter = null;
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete();
    }
  }

  void noteWebViewUnmounted() {
    _webViewMounted = false;
    final waiter = _surfaceDetached;
    _surfaceDetached = null;
    if (waiter != null && !waiter.isCompleted) {
      waiter.complete();
    }
  }

  Future<void> awaitWebViewMounted() {
    if (_webViewMounted) return Future<void>.value();
    return (_webViewMountedWaiter ??= Completer<void>()).future;
  }

  Future<void> awaitSurfaceDetached() async {
    if (!_webViewMounted) return;
    final waiter = _surfaceDetached ??= Completer<void>();
    return waiter.future;
  }

  void requestMount() {
    if (_disposed || _mountRequested) return;
    _mountRequested = true;
    bumpMountTick();
  }

  void bumpMountTick() => _mountTick.value++;

  void scheduleMountTickBump() {
    scheduleMicrotask(bumpMountTick);
  }

  void startInitTiming() => _initStopwatch = Stopwatch()..start();

  void logInitPhase(String phase, void Function(String message) log) {
    final ms = _initStopwatch?.elapsedMilliseconds;
    final message = 'youtube init $phase${ms != null ? ' +${ms}ms' : ''}';
    if (phase == 'load_stop' || phase == 'first_playing') {
      log(message);
    }
  }
}

/// Watch-document navigation expectations.
mixin YoutubeSessionWatchNavigation on YoutubeSessionBase {
  final ValueNotifier<bool> _loggedFirstPlayingNotifier = ValueNotifier<bool>(
    false,
  );
  bool _watchPageLoadStopReceived = false;
  bool _awaitingColdInitialNavigation = false;
  bool _nonWatchRecoveryScheduled = false;

  ValueListenable<bool> get loggedFirstPlayingListenable =>
      _loggedFirstPlayingNotifier;
  bool get loggedFirstPlaying => _loggedFirstPlayingNotifier.value;
  bool get _loggedFirstPlaying => _loggedFirstPlayingNotifier.value;
  set _loggedFirstPlaying(bool value) {
    if (_disposed) return;
    _loggedFirstPlayingNotifier.value = value;
  }

  bool get watchPageLoadStopReceived => _watchPageLoadStopReceived;
  bool get awaitingColdInitialNavigation => _awaitingColdInitialNavigation;
  bool get nonWatchRecoveryScheduled => _nonWatchRecoveryScheduled;

  void resetWatchPageExpectations({required bool firstPlaying}) {
    _watchPageLoadStopReceived = false;
    _awaitingColdInitialNavigation = false;
    _nonWatchRecoveryScheduled = false;
    if (firstPlaying) {
      _loggedFirstPlaying = false;
    }
  }

  void noteWatchPageLoaded() {
    _awaitingColdInitialNavigation = false;
    _watchPageLoadStopReceived = true;
    _nonWatchRecoveryScheduled = false;
  }

  void noteAwaitingColdInitialNavigation() =>
      _awaitingColdInitialNavigation = true;

  void clearAwaitingColdInitialNavigation() =>
      _awaitingColdInitialNavigation = false;

  void markFirstPlayingLogged() => _loggedFirstPlaying = true;

  void scheduleNonWatchRecovery() => _nonWatchRecoveryScheduled = true;
}

/// Tap-to-play hint / recovery-overlay choreography.
mixin YoutubeSessionHint
    on
        YoutubeSessionBase,
        YoutubeSessionWatchNavigation,
        YoutubeSessionWebViewLifecycle {
  bool _tapToPlayHintActive = false;
  Timer? _tapToPlayHintTimer;

  bool get tapToPlayHintActive => _tapToPlayHintActive;

  void _scheduleHint() {
    if (_disposed) return;
    final allowRecovery = _explicitPlayAttempted && !_playing && !_buffering;
    if (_loggedFirstPlaying && !allowRecovery) return;
    _tapToPlayHintTimer?.cancel();
    _tapToPlayHintTimer = Timer(YoutubeSession.tapToPlayHintDelay, () {
      _tapToPlayHintTimer = null;
      if (_disposed || _playing || _buffering) return;
      if (_loggedFirstPlaying && !_explicitPlayAttempted) return;
      if (!_tapToPlayHintActive) {
        _tapToPlayHintActive = true;
        bumpMountTick();
      }
    });
  }

  void scheduleRecoveryHint() {
    if (_disposed || _playing) return;
    _scheduleHint();
  }

  void _cancelHint() {
    _tapToPlayHintTimer?.cancel();
    _tapToPlayHintTimer = null;
  }
}

/// Owns YouTube open state, transport snapshot, and engine event streams.
class YoutubeSession
    with
        YoutubeSessionBase,
        YoutubeSessionWebViewLifecycle,
        YoutubeSessionWatchNavigation,
        YoutubeSessionHint,
        YoutubeSessionEvents,
        YoutubeSessionVolumeRestore,
        YoutubeSessionTransport
    implements YoutubeAudibilitySession, YoutubePollSession {
  YoutubeSession({
    YouTubePlayRetryPolicy? playRetry,
    MonotonicClock? audibilityClock,
    Duration? volumeRestoreDelay,
    Duration? volumeRestoreFallback,
    Duration? postRestoreHealDelay,
  }) {
    this.playRetry = playRetry ?? YouTubePlayRetryPolicy();
    _audibility = YoutubeAudiblePlaybackPolicy(
      session: this,
      reapplyVolume: _reapplyVolumeViaAttachment,
      healPlay: _healPlayViaAttachment,
      clock: audibilityClock,
      volumeRestoreDelay: volumeRestoreDelay,
      volumeRestoreFallback: volumeRestoreFallback,
      postRestoreHealDelay: postRestoreHealDelay,
    );
  }

  static const Duration tapToPlayHintDelay = Duration(milliseconds: 1200);
  static const int progressConfirmTicks = 2;
  static const int pauseConfirmPollTicks = kYoutubePauseConfirmPollTicks;

  void attachWebView(YoutubeSessionWebAttachment attachment) {
    _webAttachment = attachment;
    _pollLoop?.stop();
    _pollLoop = YoutubeWebViewPollLoop(
      session: this,
      jsChannel: attachment.jsChannel,
      onFirstPlaying: attachment.onFirstPlaying,
      onPlaybackProgress: _audibility.onPlaybackProgress,
    );
  }

  Future<void> _reapplyVolumeViaAttachment() async {
    final attachment = _webAttachment;
    if (attachment == null) return;
    await attachment.reapplyVolume();
  }

  Future<void> _healPlayViaAttachment() async {
    final attachment = _webAttachment;
    if (attachment == null) return;
    await attachment.healPlay();
  }

  void setPosterUrl(String? url) => _posterUrl = url;
}
