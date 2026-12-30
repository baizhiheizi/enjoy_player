/// Container-scoped [PlayerEngineSlot] shared by `playerEngineProvider` and `PlayerController`.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/features/player/application/engines/media_kit/media_kit_player_engine.dart';
import 'package:enjoy_player/features/player/application/player_engine_rev.dart';
import 'package:enjoy_player/features/player/application/player_engine_slot.dart';
import 'package:enjoy_player/features/player/application/player_engine_test_double_provider.dart';

final playerEngineSlotProvider = Provider<PlayerEngineSlot>((ref) {
  var disposed = false;
  final slot = PlayerEngineSlot(
    bumpRev: () => ref.read(playerEngineRevProvider.notifier).bump(),
    testDouble: () => ref.read(playerEngineTestDoubleProvider),
    allocateDefault: MediaKitPlayerEngine.new,
    isDisposed: () => disposed,
  );
  ref.onDispose(() {
    disposed = true;
    slot.cancelEviction();
    final engine = slot.owned;
    slot.owned = null;
    if (engine != null) {
      unawaited(engine.dispose());
    }
  });
  return slot;
});
