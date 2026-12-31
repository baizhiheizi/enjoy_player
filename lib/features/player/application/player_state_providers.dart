/// Raw [PlayerEngine] transport streams for UI (playing / buffering).
library;

import 'package:enjoy_player/features/player/application/player_engine_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Stream<T> _seedThenFollow<T>(T seed, Stream<T> rest) async* {
  yield seed;
  yield* rest;
}

final playerIsPlayingProvider = StreamProvider<bool>((ref) {
  final engine = ref.watch(playerEngineProvider);
  final snap = engine.transportSnapshot;
  return _seedThenFollow(snap.playing, engine.playing).distinct();
});

final playerIsBufferingProvider = StreamProvider<bool>((ref) {
  final engine = ref.watch(playerEngineProvider);
  final snap = engine.transportSnapshot;
  return _seedThenFollow(snap.buffering, engine.buffering).distinct();
});
