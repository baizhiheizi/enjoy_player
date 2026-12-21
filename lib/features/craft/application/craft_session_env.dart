/// Narrow environment seam shared by Craft 2.0 coordinators and services.
library;

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

abstract interface class CraftSessionEnv {
  int get accountEpoch;
  bool get isMounted;

  String? get currentUserId;

  /// Reads the active user database lazily so auth-switch DB swaps stay race-free.
  AppDatabase readDatabase();

  void patchState(CraftEntriesState Function(CraftEntriesState current) patch);

  Future<void> enqueueSync(SyncEntityType type, String id, SyncAction action);
}

extension CraftSessionActions on CraftSessionEnv {
  bool Function() guard(String? owner) {
    final epoch = accountEpoch;
    return () => isMounted && epoch == accountEpoch && currentUserId == owner;
  }
}
