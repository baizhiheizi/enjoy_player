import 'package:enjoy_player/features/player/application/player_preferences_provider.dart';
import 'package:enjoy_player/features/player/domain/player_settings.dart'
    as player_settings;

/// Stub [PlayerPreferencesCtrl] holding an in-memory playback rate and volume.
class FakePlayerPreferencesCtrl extends PlayerPreferencesCtrl {
  FakePlayerPreferencesCtrl({double initialRate = 1.0, this.volume = 1.0})
    : _rate = initialRate;

  double _rate;
  final double volume;
  final List<double> setPlaybackRateCalls = <double>[];

  @override
  player_settings.PlayerPreferences build() =>
      player_settings.PlayerPreferences(
        volume: volume,
        playbackRate: _rate,
        repeatMode: player_settings.RepeatMode.none,
        videoTranscriptSplitWidthPx: null,
      );

  void setRate(double rate) {
    _rate = rate;
    state = state.copyWith(playbackRate: rate);
  }

  @override
  Future<void> setPlaybackRate(double rate) async {
    setPlaybackRateCalls.add(rate);
    setRate(rate.clamp(0.25, 2));
  }
}
