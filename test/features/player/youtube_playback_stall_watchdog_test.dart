import 'package:enjoy_player/features/player/application/engines/youtube/youtube_playback_stall_watchdog.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('YoutubePlaybackStallWatchdog', () {
    test('fires onStall after timeout when first playing never arrives', () {
      fakeAsync((async) {
        final stalled = <String>[];
        final watchdog = YoutubePlaybackStallWatchdog(
          timeout: const Duration(milliseconds: 20),
          onStall: stalled.add,
        );

        watchdog.onLoadStop('abc12345678');
        async.elapse(const Duration(milliseconds: 20));
        expect(stalled, ['abc12345678']);
      });
    });

    test('does not fire when first playing arrives in time', () {
      fakeAsync((async) {
        final stalled = <String>[];
        final watchdog = YoutubePlaybackStallWatchdog(
          timeout: const Duration(milliseconds: 50),
          onStall: stalled.add,
        );

        watchdog.onLoadStop('abc12345678');
        watchdog.onFirstPlaying();
        async.elapse(const Duration(milliseconds: 60));
        expect(stalled, isEmpty);
      });
    });

    test('cancel clears pending stall', () {
      fakeAsync((async) {
        final stalled = <String>[];
        final watchdog = YoutubePlaybackStallWatchdog(
          timeout: const Duration(milliseconds: 20),
          onStall: stalled.add,
        );

        watchdog.onLoadStop('abc12345678');
        watchdog.cancel();
        async.elapse(const Duration(milliseconds: 30));
        expect(stalled, isEmpty);
      });
    });

    test('new load_stop resets previous timer', () {
      fakeAsync((async) {
        final stalled = <String>[];
        final watchdog = YoutubePlaybackStallWatchdog(
          timeout: const Duration(milliseconds: 30),
          onStall: stalled.add,
        );

        watchdog.onLoadStop('first-video');
        async.elapse(const Duration(milliseconds: 15));
        watchdog.onLoadStop('second-video');
        async.elapse(const Duration(milliseconds: 20));
        expect(stalled, isEmpty);
        async.elapse(const Duration(milliseconds: 20));
        expect(stalled, ['second-video']);
      });
    });
  });
}
