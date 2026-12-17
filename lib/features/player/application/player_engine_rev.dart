/// Change counter bumped by `PlayerEngineSlot` when the owned engine identity
/// changes, so consumers re-watch.
///
/// `PlayerSurfaceHost` and `playerEngineProvider` watch it as a reactivity
/// signal.
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'player_engine_rev.g.dart';

@Riverpod(keepAlive: true)
class PlayerEngineRev extends _$PlayerEngineRev {
  @override
  int build() => 0;

  void bump() => state++;
}
