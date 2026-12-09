/// Owns soft-delete tombstones and the five-second undo debounce for Craft
/// entries.
///
/// The persistence ops arrive as injected closures; the debounce [Timer] is
/// injectable too so tests can drive the clock without `fakeAsync`.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';

final _tombstoneLog = logNamed('craft.tombstones');

final class CraftEntryTombstoneCoordinator {
  CraftEntryTombstoneCoordinator({
    required this._markTombstone,
    required this._restoreTombstone,
    required this._enqueueDelete,
    this.debounce = const Duration(seconds: 5),
    this._timerFactory = Timer.new,
  });

  /// How long an undo is offered before the deletion is enqueued.
  final Duration debounce;

  final Future<void> Function(String id) _markTombstone;
  final Future<void> Function(String id) _restoreTombstone;
  final Future<void> Function(String id) _enqueueDelete;
  final Timer Function(Duration, void Function()) _timerFactory;

  final Map<String, Timer> _pending = <String, Timer>{};

  /// Tombstones [entryId] and (re)arms the delete debounce for it.
  Future<void> softDelete(String entryId) async {
    await _markTombstone(entryId);
    _pending[entryId]?.cancel();
    _pending[entryId] = _timerFactory(debounce, () {
      _pending.remove(entryId);
      unawaited(_enqueueDelete(entryId));
    });
  }

  /// Cancels the pending delete for [entryId] and restores the row.
  Future<void> undo(String entryId) async {
    _pending.remove(entryId)?.cancel();
    await _restoreTombstone(entryId);
  }

  /// Cancels every pending timer and flushes each pending delete once —
  /// fire-and-forget, matching the controller's dispose semantics.
  void dispose() {
    for (final timer in _pending.values) {
      timer.cancel();
    }
    for (final id in _pending.keys.toList()) {
      unawaited(_flush(id));
    }
    _pending.clear();
  }

  Future<void> _flush(String id) async {
    try {
      await _enqueueDelete(id);
    } on Object catch (e, st) {
      _tombstoneLog.fine('flushPendingDelete failed: $e', e, st);
    }
  }
}
