/// Active [PlayerEngine] — swapped when opening YouTube vs local/URL media (ADR-0015).
library;

import 'package:enjoy_player/features/player/application/player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_rev.dart';
import 'package:enjoy_player/features/player/application/player_engine_slot_provider.dart';
import 'package:enjoy_player/features/player/application/player_engine_test_double_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final playerEngineProvider = Provider<PlayerEngine>((ref) {
  ref.watch(playerEngineRevProvider);
  ref.watch(playerEngineTestDoubleProvider);
  return ref.read(playerEngineSlotProvider).resolve();
});
