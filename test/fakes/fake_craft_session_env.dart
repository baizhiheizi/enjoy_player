import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

/// In-memory [CraftSessionEnv] double recording enqueued sync mutations.
final class FakeCraftSessionEnv implements CraftSessionEnv {
  FakeCraftSessionEnv(
    this.db, {
    this.userId = 'u1',
    this.accountEpoch = 0,
    CraftEntriesState? state,
  }) : state = state ?? const CraftEntriesState();

  final AppDatabase db;
  String? userId;
  bool mounted = true;
  CraftEntriesState state;
  final List<(SyncEntityType, String, SyncAction)> enqueued = [];

  @override
  final int accountEpoch;

  @override
  bool get isMounted => mounted;

  @override
  String? get currentUserId => userId;

  @override
  AppDatabase readDatabase() => db;

  @override
  void patchState(CraftEntriesState Function(CraftEntriesState current) patch) {
    state = patch(state);
  }

  @override
  Future<void> enqueueSync(
    SyncEntityType type,
    String id,
    SyncAction action,
  ) async {
    enqueued.add((type, id, action));
  }
}
