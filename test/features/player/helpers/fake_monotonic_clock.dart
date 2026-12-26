import 'package:enjoy_player/features/player/application/engines/youtube/youtube_monotonic_clock.dart';

/// A [MonotonicClock] the test owns. Production code never sees this.
final class FakeMonotonicClock implements MonotonicClock {
  Duration _now = Duration.zero;

  /// Moves the clock forward by [delta]. Never backwards.
  void advance(Duration delta) => _now += delta;

  @override
  Duration now() => _now;
}
