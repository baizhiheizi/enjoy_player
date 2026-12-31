import 'dart:async';

import 'package:enjoy_player/features/player/application/engines/youtube/youtube_audible_playback_policy.dart';
import 'package:enjoy_player/features/player/application/engines/youtube/youtube_session.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

/// Behaviour coverage for [YoutubeAudiblePlaybackPolicy] — the mute-start →
/// restore → heal choreography under Chromium's autoplay gesture lock
/// (issue #628). Drives the policy directly: no WebView, no events dispatch.
void main() {
  group('joint timing invariant', () {
    test('heal beats pause-confirmation and loses to the recovery hint', () {
      final confirmWindow =
          YoutubeAudiblePlaybackPolicy.pollTick *
          YoutubeSession.pauseConfirmPollTicks;
      expect(
        YoutubeAudiblePlaybackPolicy.defaultPostRestoreHealDelay,
        greaterThan(confirmWindow),
        reason:
            'heal must wait until a gesture-lock pause is already reflected '
            'in session.playing (~$confirmWindow)',
      );
      expect(
        YoutubeSession.tapToPlayHintDelay,
        greaterThan(YoutubeAudiblePlaybackPolicy.defaultPostRestoreHealDelay),
        reason: 'heal must recover before the tap-to-play hint shows',
      );
    });
  });

  group('progress-gated restore', () {
    test('restores volume after playback progress settles', () async {
      final session = YoutubeSession()..resetForOpen('abc12345678');
      var restoreCalls = 0;
      final policy = YoutubeAudiblePlaybackPolicy(
        session: session,
        reapplyVolume: () async => restoreCalls++,
        healPlay: () async {},
        volumeRestoreDelay: Duration.zero,
      );

      session.notePlayingConfirmed();
      policy.onPlaying();
      expect(session.volumeRestorePending, isTrue);
      expect(restoreCalls, 0);

      policy.onPlaybackProgress(const Duration(milliseconds: 100));
      expect(restoreCalls, 0);
      policy.onPlaybackProgress(const Duration(milliseconds: 200));

      expect(restoreCalls, 1);
      expect(session.volumeRestorePending, isFalse);
      await session.closeStreams();
    });

    test('restores volume via fallback when progress never arrives', () {
      fakeAsync((async) {
        final session = YoutubeSession()..resetForOpen('abc12345678');
        var restoreCalls = 0;
        final policy = YoutubeAudiblePlaybackPolicy(
          session: session,
          reapplyVolume: () async => restoreCalls++,
          healPlay: () async {},
          volumeRestoreDelay: Duration.zero,
          volumeRestoreFallback: const Duration(milliseconds: 80),
        );

        session.notePlayingConfirmed();
        policy.onPlaying();
        async.elapse(const Duration(milliseconds: 80));

        expect(restoreCalls, 1);
        unawaited(session.closeStreams());
      });
    });

    test(
      'does not touch volume on later playing in the same document',
      () async {
        final session = YoutubeSession()
          ..resetForOpen('abc12345678')
          ..noteVolumeRestored();
        var restoreCalls = 0;
        final policy = YoutubeAudiblePlaybackPolicy(
          session: session,
          reapplyVolume: () async => restoreCalls++,
          healPlay: () async {},
        );

        session.notePlayingConfirmed();
        policy.onPlaying();

        expect(restoreCalls, 0);
        expect(session.volumeRestorePending, isFalse);
        await session.closeStreams();
      },
    );

    test(
      're-arms restore for a fresh watch document (post-ad reload)',
      () async {
        final session = YoutubeSession()
          ..resetForOpen('abc12345678')
          ..noteVolumeRestored();
        var restoreCalls = 0;
        final policy = YoutubeAudiblePlaybackPolicy(
          session: session,
          reapplyVolume: () async => restoreCalls++,
          healPlay: () async {},
          volumeRestoreDelay: Duration.zero,
        );

        session.noteWatchDocumentLoaded();
        session.notePlayingConfirmed();
        policy.onPlaying();
        expect(session.volumeRestorePending, isTrue);
        expect(restoreCalls, 0);

        policy.onPlaybackProgress(const Duration(milliseconds: 100));
        policy.onPlaybackProgress(const Duration(milliseconds: 200));
        expect(restoreCalls, 1);
        await Future<void>.delayed(Duration.zero);
        expect(session.volumeRestoredDocGen, session.documentGen);
        await session.closeStreams();
      },
    );

    test('DOM pause abandons the pending restore', () {
      fakeAsync((async) {
        final session = YoutubeSession()..resetForOpen('abc12345678');
        var restoreCalls = 0;
        final policy = YoutubeAudiblePlaybackPolicy(
          session: session,
          reapplyVolume: () async => restoreCalls++,
          healPlay: () async {},
          volumeRestoreFallback: const Duration(milliseconds: 80),
        );

        session.notePlayingConfirmed();
        policy.onPlaying();
        policy.onPause();

        expect(session.volumeRestorePending, isFalse);
        async.elapse(const Duration(milliseconds: 120));
        expect(restoreCalls, 0);
        unawaited(session.closeStreams());
      });
    });
  });

  group('post-restore heal', () {
    test('heals a pause that immediately followed the volume restore', () {
      fakeAsync((async) {
        final session = YoutubeSession()..resetForOpen('abc12345678');
        var healCalls = 0;
        final policy = YoutubeAudiblePlaybackPolicy(
          session: session,
          reapplyVolume: () async {},
          healPlay: () async => healCalls++,
          volumeRestoreDelay: Duration.zero,
          postRestoreHealDelay: const Duration(milliseconds: 20),
        );

        session.notePlayingConfirmed();
        policy.onPlaying();
        policy.onPlaybackProgress(const Duration(milliseconds: 100));
        policy.onPlaybackProgress(const Duration(milliseconds: 200));

        async.flushMicrotasks();
        session.notePauseConfirmed();

        async.elapse(const Duration(milliseconds: 20));
        expect(healCalls, 1);
        unawaited(session.closeStreams());
      });
    });

    test('no heal when playback survives the volume restore', () {
      fakeAsync((async) {
        final session = YoutubeSession()..resetForOpen('abc12345678');
        var healCalls = 0;
        final policy = YoutubeAudiblePlaybackPolicy(
          session: session,
          reapplyVolume: () async {},
          healPlay: () async => healCalls++,
          volumeRestoreDelay: Duration.zero,
          postRestoreHealDelay: const Duration(milliseconds: 20),
        );

        session.notePlayingConfirmed();
        policy.onPlaying();
        policy.onPlaybackProgress(const Duration(milliseconds: 100));
        policy.onPlaybackProgress(const Duration(milliseconds: 200));

        async.elapse(const Duration(milliseconds: 60));
        expect(healCalls, 0);
        unawaited(session.closeStreams());
      });
    });

    test('stale heal is skipped when a new document re-arms restore', () {
      fakeAsync((async) {
        final session = YoutubeSession()..resetForOpen('abc12345678');
        var healCalls = 0;
        final policy = YoutubeAudiblePlaybackPolicy(
          session: session,
          reapplyVolume: () async {},
          healPlay: () async => healCalls++,
          volumeRestoreDelay: Duration.zero,
          postRestoreHealDelay: const Duration(milliseconds: 20),
        );

        session.notePlayingConfirmed();
        policy.onPlaying();
        policy.onPlaybackProgress(const Duration(milliseconds: 100));
        policy.onPlaybackProgress(const Duration(milliseconds: 200));
        async.flushMicrotasks();

        session.noteWatchDocumentLoaded();
        session.notePauseConfirmed();

        async.elapse(const Duration(milliseconds: 60));
        expect(healCalls, 0);
        unawaited(session.closeStreams());
      });
    });

    test('heal defers to a just-fired D8 retry (no double play)', () {
      fakeAsync((async) {
        final session = YoutubeSession()..resetForOpen('abc12345678');
        var healCalls = 0;
        final policy = YoutubeAudiblePlaybackPolicy(
          session: session,
          reapplyVolume: () async {},
          healPlay: () async => healCalls++,
          volumeRestoreDelay: Duration.zero,
          postRestoreHealDelay: const Duration(milliseconds: 50),
        );

        session.notePlayingConfirmed();
        policy.onPlaying();
        policy.onPlaybackProgress(const Duration(milliseconds: 100));
        policy.onPlaybackProgress(const Duration(milliseconds: 200));
        async.flushMicrotasks();
        session.notePauseConfirmed();
        session.noteAutoPlayRetry();

        async.elapse(const Duration(milliseconds: 120));
        expect(healCalls, 0);
        unawaited(session.closeStreams());
      });
    });
  });
}
