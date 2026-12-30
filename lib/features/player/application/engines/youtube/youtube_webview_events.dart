/// DOM `<video>` event dispatch for [YoutubeWebViewController].
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_audible_playback_policy.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_js_channel.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_session.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_video_event.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_webview_bridge.dart';

final _logEvents = logNamed('YouTubeWebViewEvents');

typedef YoutubeSeekFn = Future<void> Function(Duration target);
typedef YoutubePollStartFn = void Function();
typedef YoutubePollStopFn = void Function();
typedef YoutubePushStateFn =
    void Function({
      required Duration position,
      Duration? newDuration,
      required double playbackRate,
      required bool jsPaused,
      required bool jsEnded,
    });

/// Handles `onVideoEvent` and `onVideoState` callbacks from the watch page.
class YoutubeWebViewEvents {
  YoutubeWebViewEvents({
    required this.session,
    required this.jsChannel,
    required this.onFirstPlaying,
    required this.startPolling,
    required this.stopPolling,
    required this.seekTo,
    required this.audibility,
    this.onPushState,
    this.onPauseEvent,
    this.onBufferingChanged,
    this.onSeeking,
    this.onSeeked,
    this.onRateChange,
  });

  final YoutubeSession session;
  final YoutubeJsChannel? Function() jsChannel;
  final YoutubeFirstPlayingFn onFirstPlaying;
  final YoutubePollStartFn startPolling;
  final YoutubePollStopFn stopPolling;
  final YoutubeSeekFn seekTo;
  final YoutubeAudiblePlaybackPolicy audibility;
  final YoutubePushStateFn? onPushState;
  final void Function()? onPauseEvent;
  final void Function(bool buffering)? onBufferingChanged;
  final void Function(Duration? position)? onSeeking;
  final void Function(Duration? position)? onSeeked;
  final void Function(double rate)? onRateChange;

  Duration? _durationArg(List<dynamic> args) {
    if (args.length <= 1 || args[1] is! num) return null;
    final secs = (args[1] as num).toDouble();
    if (!secs.isFinite || secs < 0) return null;
    return Duration(milliseconds: (secs * 1000).round());
  }

  dynamic handleVideoState(List<dynamic> args) {
    if (args.isEmpty) return null;
    final sample = decodeYoutubePollSample(args[0]);
    if (sample == null) return null;
    final push = onPushState;
    if (push != null) {
      push(
        position: sample.position,
        newDuration: sample.duration,
        playbackRate: sample.playbackRate,
        jsPaused: sample.paused,
        jsEnded: sample.ended,
      );
      return null;
    }
    session.emitPosition(sample.position);
    final dur = sample.duration;
    if (dur != null && dur > Duration.zero && dur != session.lastDuration) {
      session.emitDuration(dur);
    }
    if (sample.ended) {
      session.noteEnded();
      stopPolling();
    } else if (!sample.paused) {
      session.notePlayingConfirmed();
      onFirstPlaying();
    }
    return null;
  }

  dynamic handle(List<dynamic> args) {
    if (args.isEmpty) return null;
    final event = args[0] as String;
    switch (event) {
      case YoutubeVideoEventName.play:
        _logEvents.fine('youtube video play requested vid=${session.videoId}');
      case YoutubeVideoEventName.playing:
        session.notePlayingConfirmed();
        onFirstPlaying();
        session.emitBuffering(false);
        onBufferingChanged?.call(false);
        if (onPushState == null) {
          startPolling();
        }
        applyPendingSeek();
        audibility.onPlaying();
        _logEvents.fine('youtube video playing vid=${session.videoId}');
      case YoutubeVideoEventName.pause:
        audibility.onPause();
        onPauseEvent?.call();
        final context = args.length > 1 ? '${args[1]}' : '';
        _logEvents.fine(
          'youtube video paused vid=${session.videoId}'
          '${context.isEmpty ? '' : ' ctx=$context'}',
        );
      case YoutubeVideoEventName.playRejected:
        audibility.cancelPending();
        onPauseEvent?.call();
        session.noteUserPlayUnresolved();
        final reason = args.length > 1 ? '${args[1]}' : 'unknown';
        _logEvents.warning(
          'youtube play rejected vid=${session.videoId} reason=$reason '
          'explicitPlay=${session.explicitPlayAttempted}',
        );
        startPolling();
        session.scheduleRecoveryHint();
      case YoutubeVideoEventName.ended:
        audibility.cancelPending();
        session.noteEnded();
        stopPolling();
        unawaited(YoutubeWebViewBridge.pause(jsChannel()));
      case YoutubeVideoEventName.waiting:
        session.emitBuffering(true);
        onBufferingChanged?.call(true);
        _logEvents.fine('youtube video waiting vid=${session.videoId}');
      case YoutubeVideoEventName.canplay:
        if (session.buffering) {
          session.emitBuffering(false);
        }
        onBufferingChanged?.call(false);
      case YoutubeVideoEventName.loadedmetadata:
        if (onPushState == null) {
          startPolling();
        }
        if (args.length > 1 && args[1] is num) {
          final dur = (args[1] as num).toDouble();
          if (dur > 0 && dur.isFinite) {
            session.emitDuration(Duration(milliseconds: (dur * 1000).round()));
            applyPendingSeek();
          }
        }
      case YoutubeVideoEventName.seeking:
        onSeeking?.call(_durationArg(args));
      case YoutubeVideoEventName.seeked:
        final pos = _durationArg(args);
        if (onSeeked != null) {
          onSeeked!(pos);
        } else if (pos != null) {
          session.emitPosition(pos);
        }
      case YoutubeVideoEventName.ratechange:
        if (args.length > 1 && args[1] is num) {
          final rate = normalizeYoutubePlaybackRate(
            (args[1] as num).toDouble(),
          );
          onRateChange?.call(rate);
        }
      case YoutubeVideoEventName.error:
        audibility.cancelPending();
        onPauseEvent?.call();
        _logEvents.warning('YouTube video element error');
        session.noteUserPlayUnresolved();
      default:
        _logEvents.warning('youtube unknown video event name=$event');
    }
    return null;
  }

  void applyPendingSeek() {
    final secs = session.takePendingSeekSeconds();
    if (secs == null || secs <= 0) return;
    unawaited(seekTo(Duration(milliseconds: (secs * 1000).round())));
  }
}
