import 'dart:async';

import 'package:enjoy_player/features/player/application/engines/youtube/youtube_js_channel.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_session.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_webview_events.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_webview_poll_loop.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_monotonic_clock.dart';

void main() {
  test('healthy JS pushes suppress 250ms polling and interpolate at 50ms', () {
    fakeAsync((async) {
      final clock = FakeMonotonicClock();
      final session = YoutubeSession()..resetForOpen('abc12345678');
      var pollCalls = 0;
      final positions = <Duration>[];
      final sub = session.position.listen(positions.add);

      final loop = YoutubeWebViewPollLoop(
        session: session,
        jsChannel: () => null,
        onFirstPlaying: session.markFirstPlayingLogged,
        clock: clock,
        pollFn:
            ({
              required bool disposed,
              required YoutubeJsChannel? channel,
              required void Function({
                required Duration position,
                Duration? newDuration,
                required bool jsPaused,
                required bool jsEnded,
              })
              onResult,
            }) async {
              pollCalls++;
            },
      );

      final events = YoutubeWebViewEvents(
        session: session,
        jsChannel: () => null,
        onFirstPlaying: session.markFirstPlayingLogged,
        startPolling: loop.start,
        stopPolling: loop.stop,
        seekTo: (_) async {},
        audibility: session.audibility,
        onPushState:
            ({
              required Duration position,
              Duration? newDuration,
              required double playbackRate,
              required bool jsPaused,
              required bool jsEnded,
            }) => loop.notePushState(
              position: position,
              newDuration: newDuration,
              playbackRate: playbackRate,
              jsPaused: jsPaused,
              jsEnded: jsEnded,
            ),
        onPauseEvent: loop.notePauseEvent,
        onBufferingChanged: loop.noteBuffering,
        onSeeking: loop.noteSeeking,
        onRateChange: loop.noteRateChange,
      );

      events.handleVideoState(['{"t":10.0,"d":120.0,"r":1.0,"s":1}']);
      events.handle(['playing']);
      expect(loop.isInterpolating, isTrue);
      expect(loop.hasFreshPush, isTrue);

      for (var step = 0; step < 40; step++) {
        clock.advance(const Duration(milliseconds: 50));
        async.elapse(const Duration(milliseconds: 50));
        if (step % 5 == 4) {
          final secs = 10.0 + (step + 1) * 0.05;
          events.handleVideoState(['{"t":$secs,"d":120.0,"r":1.0,"s":1}']);
        }
      }

      expect(
        pollCalls,
        0,
        reason: 'healthy JS timeupdate pushes must eliminate 250ms DOM polling',
      );
      expect(session.lastPosition.inMilliseconds, 12000);
      expect(positions.length, greaterThanOrEqualTo(35));

      loop.noteRateChange(2.0);
      final beforeRateAdvance = session.lastPosition;
      clock.advance(const Duration(milliseconds: 250));
      async.elapse(const Duration(milliseconds: 250));
      expect(
        (session.lastPosition - beforeRateAdvance).inMilliseconds,
        inInclusiveRange(450, 550),
      );

      events.handle(['waiting']);
      expect(loop.isInterpolating, isFalse);

      events.handle(['canplay']);
      expect(loop.isInterpolating, isTrue);

      events.handle(['seeking', 40.0]);
      expect(loop.isInterpolating, isFalse);
      expect(session.lastPosition, const Duration(seconds: 40));

      events.handle(['pause', 'vis=visible']);
      expect(loop.isInterpolating, isFalse);

      loop.stop();
      unawaited(sub.cancel());
      unawaited(session.closeStreams());
      async.flushMicrotasks();
    });
  });

  test('poll loop falls back to DOM polling when JS pushes go stale', () {
    fakeAsync((async) {
      final clock = FakeMonotonicClock();
      final session = YoutubeSession()..resetForOpen('abc12345678');
      var pollCalls = 0;
      final loop = YoutubeWebViewPollLoop(
        session: session,
        jsChannel: () => null,
        onFirstPlaying: session.markFirstPlayingLogged,
        clock: clock,
        pollFn:
            ({
              required bool disposed,
              required YoutubeJsChannel? channel,
              required void Function({
                required Duration position,
                Duration? newDuration,
                required bool jsPaused,
                required bool jsEnded,
              })
              onResult,
            }) async {
              pollCalls++;
            },
      );

      loop.notePushState(
        position: const Duration(seconds: 2),
        newDuration: const Duration(seconds: 60),
        playbackRate: 1.0,
        jsPaused: false,
        jsEnded: false,
      );
      expect(pollCalls, 0);

      clock.advance(const Duration(seconds: 6));
      async.elapse(const Duration(seconds: 6));

      expect(pollCalls, greaterThan(0));
      loop.stop();
      unawaited(session.closeStreams());
      async.flushMicrotasks();
    });
  });
}
