/// Single shared raw engine position stream so display/scrubber/tracker all
/// derive from one canonical source instead of subscribing independently.
library;

import 'dart:async';

import 'package:enjoy_player/features/player/application/player_engine_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final rawEnginePositionStreamProvider = Provider<Stream<Duration>>((ref) {
  final engine = ref.watch(playerEngineProvider);
  return engine.position;
});
