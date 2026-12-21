/// Joins incremental pulls per database and feed, serializes resets, and
/// repairs vocabulary cursors once per user.
library;

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';

final _log = logNamed('sync.pullFeed');

class SyncPullFeed {
  SyncPullFeed._(this._db);
  final AppDatabase _db;
  static final _feeds = Expando<SyncPullFeed>();
  static SyncPullFeed forDatabase(AppDatabase db) =>
      _feeds[db] ??= SyncPullFeed._(db);
  final _pending = <String, ({bool fresh, Future<SyncResult> result})>{};
  bool _vocabCursorRepairDone = false;

  Future<SyncResult> run(
    String name,
    Future<SyncResult> Function() pull, {
    bool fresh = false,
  }) {
    final previous = _pending[name];
    if (!fresh && previous != null && !previous.fresh) return previous.result;
    late final Future<SyncResult> result;
    result =
        (previous == null
                ? Future.microtask(pull)
                : previous.result.then(
                    (_) => pull(),
                    onError: (Object _, StackTrace _) => pull(),
                  ))
            .whenComplete(() {
              if (identical(_pending[name]?.result, result)) {
                _pending.remove(name);
              }
            });
    _pending[name] = (fresh: fresh, result: result);
    return result;
  }

  Future<SyncResult> vocabulary(
    bool fresh,
    Future<SyncResult> Function() pull,
  ) => run('vocabulary', () async {
    await _repairVocabularyCursorsOnce();
    return pull();
  }, fresh: fresh);

  /// Clears both vocabulary cursors once per user so affected installs re-pull
  /// the full server word book (v1: dropped rows; v2: legacy server DESC
  /// pagination stranding older web SRS updates).
  Future<void> _repairVocabularyCursorsOnce() async {
    if (_vocabCursorRepairDone) return;
    final cleared = await _db.transaction(() async {
      final repaired = await _db.settingsDao.readSetting(
        SettingsKeys.syncVocabularyCursorRepairV2,
      );
      if (repaired != null) return false;
      await _db.settingsDao.deleteSetting(
        SettingsKeys.syncCursorVocabularyItem,
      );
      await _db.settingsDao.deleteSetting(
        SettingsKeys.syncCursorVocabularyContext,
      );
      await _db.settingsDao.writeSetting(
        SettingsKeys.syncVocabularyCursorRepairV2,
        '1',
      );
      return true;
    });
    _vocabCursorRepairDone = true;
    if (cleared) {
      _log.info(
        'vocabulary cursor repair v2: cursors cleared for full re-pull',
      );
    }
  }
}
