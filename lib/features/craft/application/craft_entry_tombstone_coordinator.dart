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
    this.onDeleteFinalized,
    this.debounce = const Duration(seconds: 5),
    this._timerFactory = Timer.new,
  });

  /// How long an undo is offered before the deletion is enqueued.
  final Duration debounce;

  final Future<void> Function(String id) _markTombstone;
  final Future<void> Function(String id) _restoreTombstone;
  final Future<void> Function(String id) _enqueueDelete;

  /// Runs once a tombstone is finalized (debounce elapsed without undo, or
  /// flushed by [dispose]); never runs for an undone delete.
  final Future<void> Function(String id)? onDeleteFinalized;

  final Timer Function(Duration, void Function()) _timerFactory;

  final Map<String, Timer> _pending = <String, Timer>{};

  /// Whether [entryId] currently has an active undo debounce timer.
  bool hasPendingTimer(String entryId) => _pending.containsKey(entryId);

  /// Tombstones [entryId] and (re)arms the delete debounce for it.
  Future<void> softDelete(String entryId) async {
    await _markTombstone(entryId);
    _pending[entryId]?.cancel();
    _pending[entryId] = _timerFactory(debounce, () {
      _pending.remove(entryId);
      unawaited(_finalize(entryId));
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

  Future<void> _finalize(String id) async {
    try {
      await _enqueueDelete(id);
    } on Object catch (e, st) {
      _tombstoneLog.fine('enqueueDelete failed: $e', e, st);
    }
    try {
      await onDeleteFinalized?.call(id);
    } on Object catch (e, st) {
      _tombstoneLog.fine('onDeleteFinalized failed: $e', e, st);
    }
  }

  Future<void> _flush(String id) => _finalize(id);
}
