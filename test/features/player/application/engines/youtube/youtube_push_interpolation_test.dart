import 'dart:async';

import 'package:enjoy_player/features/player/application/engines/youtube/youtube_js_channel.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_session.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_webview_bridge.dart';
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

  test(
    'stale push expiry stops interpolation and fallback poll holds corrected position',
    () {
      fakeAsync((async) {
        final clock = FakeMonotonicClock();
        final session = YoutubeSession()..resetForOpen('abc12345678');
        void Function({
          required Duration position,
          Duration? newDuration,
          required bool jsPaused,
          required bool jsEnded,
        })?
        emitPoll;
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
                emitPoll = onResult;
              },
        );

        loop.notePushState(
          position: const Duration(seconds: 10),
          newDuration: const Duration(seconds: 120),
          playbackRate: 1.0,
          jsPaused: false,
          jsEnded: false,
        );
        session.emitBuffering(false);
        loop.noteBuffering(false);
        expect(loop.isInterpolating, isTrue);

        for (var i = 0; i < 82; i++) {
          clock.advance(const Duration(milliseconds: 50));
          async.elapse(const Duration(milliseconds: 50));
        }
        expect(loop.isInterpolating, isFalse);

        for (var i = 0; i < 20; i++) {
          clock.advance(const Duration(milliseconds: 50));
          async.elapse(const Duration(milliseconds: 50));
        }
        expect(emitPoll, isNotNull);

        emitPoll!(
          position: const Duration(seconds: 10),
          newDuration: const Duration(seconds: 120),
          jsPaused: false,
          jsEnded: false,
        );
        expect(session.lastPosition, const Duration(seconds: 10));
        expect(loop.isInterpolating, isFalse);

        for (var i = 0; i < 10; i++) {
          clock.advance(const Duration(milliseconds: 50));
          async.elapse(const Duration(milliseconds: 50));
        }
        expect(session.lastPosition, const Duration(seconds: 10));

        loop.stop();
        unawaited(session.closeStreams());
        async.flushMicrotasks();
      });
    },
  );

  test(
    'missing poll result after stale push expiry does not drift to end of media',
    () {
      fakeAsync((async) {
        final clock = FakeMonotonicClock();
        final session = YoutubeSession()..resetForOpen('abc12345678');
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
              }) async {},
        );

        loop.notePushState(
          position: const Duration(seconds: 10),
          newDuration: const Duration(seconds: 120),
          playbackRate: 1.0,
          jsPaused: false,
          jsEnded: false,
        );
        session.emitBuffering(false);
        loop.noteBuffering(false);

        for (var i = 0; i < 200; i++) {
          clock.advance(const Duration(milliseconds: 50));
          async.elapse(const Duration(milliseconds: 50));
        }

        expect(loop.isInterpolating, isFalse);
        expect(
          session.lastPosition,
          lessThan(const Duration(seconds: 15)),
          reason: 'position must stop advancing once pushes go stale',
        );

        loop.stop();
        unawaited(session.closeStreams());
        async.flushMicrotasks();
      });
    },
  );

  test(
    'seeking suppresses interpolation across intervening snapshots until seeked',
    () {
      fakeAsync((async) {
        final clock = FakeMonotonicClock();
        final session = YoutubeSession()..resetForOpen('abc12345678');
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
              }) async {},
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
          onSeeked: loop.noteSeeked,
          onRateChange: loop.noteRateChange,
        );

        events.handleVideoState(['{"t":10.0,"d":120.0,"r":1.0,"s":1}']);
        events.handle(['playing']);
        expect(loop.isInterpolating, isTrue);

        events.handle(['seeking', 45.0]);
        events.handleVideoState(['{"t":45.0,"d":120.0,"r":1.0,"s":1}']);
        expect(loop.isInterpolating, isFalse);

        for (var i = 0; i < 10; i++) {
          clock.advance(const Duration(milliseconds: 50));
          async.elapse(const Duration(milliseconds: 50));
          events.handleVideoState(['{"t":45.0,"d":120.0,"r":1.0,"s":1}']);
        }
        expect(loop.isInterpolating, isFalse);
        expect(session.lastPosition, const Duration(seconds: 45));

        events.handle(['seeked', 45.0]);
        events.handleVideoState(['{"t":45.0,"d":120.0,"r":1.0,"s":1}']);
        expect(loop.isInterpolating, isTrue);

        clock.advance(const Duration(milliseconds: 200));
        async.elapse(const Duration(milliseconds: 200));
        expect(
          session.lastPosition.inMilliseconds,
          inInclusiveRange(45150, 45250),
        );

        loop.stop();
        unawaited(session.closeStreams());
        async.flushMicrotasks();
      });
    },
  );

  test(
    'extreme or non-finite playbackRate values are clamped without throwing',
    () {
      expect(
        YoutubeWebViewBridge.decodePollSample(
          '{"t":1.0,"d":120.0,"r":1e308,"s":1}',
        )!.playbackRate,
        kYoutubeMaxPlaybackRate,
      );
      expect(
        YoutubeWebViewBridge.decodePollSample(
          '{"t":1.0,"d":120.0,"r":-5.0,"s":1}',
        )!.playbackRate,
        1.0,
      );
      expect(normalizeYoutubePlaybackRate(double.infinity), 1.0);
      expect(normalizeYoutubePlaybackRate(double.nan), 1.0);
      expect(normalizeYoutubePlaybackRate(0.05), kYoutubeMinPlaybackRate);

      fakeAsync((async) {
        final clock = FakeMonotonicClock();
        final session = YoutubeSession()..resetForOpen('abc12345678');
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
              }) async {},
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
          onBufferingChanged: loop.noteBuffering,
          onRateChange: loop.noteRateChange,
        );

        events.handleVideoState(['{"t":10.0,"d":120.0,"r":1e308,"s":1}']);
        events.handle(['playing']);
        expect(loop.playbackRate, kYoutubeMaxPlaybackRate);

        events.handle(['ratechange', 1e308]);
        expect(loop.playbackRate, kYoutubeMaxPlaybackRate);

        loop.noteRateChange(1e308);
        expect(loop.playbackRate, kYoutubeMaxPlaybackRate);

        for (var i = 0; i < 6; i++) {
          clock.advance(const Duration(milliseconds: 50));
          async.elapse(const Duration(milliseconds: 50));
        }
        expect(
          session.lastPosition.inMilliseconds,
          inInclusiveRange(10500, 10700),
        );

        loop.stop();
        unawaited(session.closeStreams());
        async.flushMicrotasks();
      });
    },
  );
}
