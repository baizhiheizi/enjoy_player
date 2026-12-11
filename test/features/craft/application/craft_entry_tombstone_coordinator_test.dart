import 'dart:async';

import 'package:enjoy_player/features/craft/application/craft_entry_tombstone_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTimer implements Timer {
  _FakeTimer(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;
  int cancelCount = 0;
  bool _active = true;
  bool fired = false;

  void fire() {
    if (!_active) return;
    _active = false;
    fired = true;
    callback();
  }

  @override
  int get tick => 0;

  @override
  void cancel() {
    cancelCount++;
    _active = false;
  }

  @override
  bool get isActive => _active;
}

void main() {
  late final markers = <String>[];
  late final restores = <String>[];
  late final deletes = <String>[];
  late final timers = <_FakeTimer>[];
  late CraftEntryTombstoneCoordinator coordinator;

  setUp(() {
    markers.clear();
    restores.clear();
    deletes.clear();
    timers.clear();
    coordinator = CraftEntryTombstoneCoordinator(
      markTombstone: (id) async => markers.add(id),
      restoreTombstone: (id) async => restores.add(id),
      enqueueDelete: (id) async => deletes.add(id),
      timerFactory: (duration, callback) {
        final timer = _FakeTimer(duration, callback);
        timers.add(timer);
        return timer;
      },
    );
  });

  test('softDelete marks the row and arms the 5s debounce', () async {
    await coordinator.softDelete('entry-1');
    expect(markers, ['entry-1']);
    expect(deletes, isEmpty);
    expect(timers.single.duration, const Duration(seconds: 5));
  });

  test('the debounce callback enqueues the delete exactly once', () async {
    await coordinator.softDelete('entry-1');
    timers.single.fire();
    timers.single.fire();
    await Future<void>.delayed(Duration.zero);
    expect(deletes, ['entry-1']);
  });

  test('a second softDelete of the same entry re-arms the debounce', () async {
    await coordinator.softDelete('entry-1');
    await coordinator.softDelete('entry-1');
    expect(timers, hasLength(2));
    expect(timers.first.cancelCount, 1);
    timers.first.fire();
    expect(deletes, isEmpty);
    timers.last.fire();
    await Future<void>.delayed(Duration.zero);
    expect(deletes, ['entry-1']);
  });

  test('undo cancels the pending timer and restores the row', () async {
    await coordinator.softDelete('entry-1');
    await coordinator.undo('entry-1');
    expect(restores, ['entry-1']);
    expect(timers.single.cancelCount, 1);
    timers.single.fire();
    await Future<void>.delayed(Duration.zero);
    expect(deletes, isEmpty);
  });

  test('undo of an unknown entry only hits the restore path', () async {
    await coordinator.undo('ghost');
    expect(restores, ['ghost']);
    expect(deletes, isEmpty);
  });

  test('dispose flushes each pending delete once and cancels timers', () async {
    await coordinator.softDelete('entry-1');
    await coordinator.softDelete('entry-2');
    coordinator.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(deletes, containsAll(['entry-1', 'entry-2']));
    expect(deletes, hasLength(2));
    for (final timer in timers) {
      expect(timer.cancelCount, 1);
    }
    timers.first.fire();
    timers.last.fire();
    await Future<void>.delayed(Duration.zero);
    expect(deletes, hasLength(2));
  });

  test('onDeleteFinalized runs only after the debounce fires', () async {
    final finalized = <String>[];
    final coordinator = CraftEntryTombstoneCoordinator(
      markTombstone: (id) async => markers.add(id),
      restoreTombstone: (id) async => restores.add(id),
      enqueueDelete: (id) async => deletes.add(id),
      onDeleteFinalized: (id) async => finalized.add(id),
      timerFactory: (duration, callback) {
        final timer = _FakeTimer(duration, callback);
        timers.add(timer);
        return timer;
      },
    );

    await coordinator.softDelete('entry-1');
    expect(finalized, isEmpty);
    timers.single.fire();
    await Future<void>.delayed(Duration.zero);
    expect(finalized, ['entry-1']);
  });

  test('onDeleteFinalized never runs for an undone delete', () async {
    final finalized = <String>[];
    final coordinator = CraftEntryTombstoneCoordinator(
      markTombstone: (id) async => markers.add(id),
      restoreTombstone: (id) async => restores.add(id),
      enqueueDelete: (id) async => deletes.add(id),
      onDeleteFinalized: (id) async => finalized.add(id),
      timerFactory: (duration, callback) {
        final timer = _FakeTimer(duration, callback);
        timers.add(timer);
        return timer;
      },
    );

    await coordinator.softDelete('entry-1');
    await coordinator.undo('entry-1');
    timers.single.fire();
    await Future<void>.delayed(Duration.zero);
    expect(finalized, isEmpty);
  });

  test('onDeleteFinalized runs for deletes flushed by dispose', () async {
    final finalized = <String>[];
    final coordinator = CraftEntryTombstoneCoordinator(
      markTombstone: (id) async => markers.add(id),
      restoreTombstone: (id) async => restores.add(id),
      enqueueDelete: (id) async => deletes.add(id),
      onDeleteFinalized: (id) async => finalized.add(id),
      timerFactory: (duration, callback) {
        final timer = _FakeTimer(duration, callback);
        timers.add(timer);
        return timer;
      },
    );

    await coordinator.softDelete('entry-1');
    coordinator.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(finalized, ['entry-1']);
  });

  test('the debounce duration is injectable', () async {
    final coordinator = CraftEntryTombstoneCoordinator(
      markTombstone: (id) async => markers.add(id),
      restoreTombstone: (id) async => restores.add(id),
      enqueueDelete: (id) async => deletes.add(id),
      debounce: const Duration(milliseconds: 250),
      timerFactory: (duration, callback) {
        final timer = _FakeTimer(duration, callback);
        timers.add(timer);
        return timer;
      },
    );
    await coordinator.softDelete('entry-1');
    expect(timers.last.duration, const Duration(milliseconds: 250));
  });

  test(
    'hasPendingTimer clears on finalize and onDeleteFinalized runs even if enqueueDelete throws',
    () async {
      final finalized = <String>[];
      final coordinator = CraftEntryTombstoneCoordinator(
        markTombstone: (id) async => markers.add(id),
        restoreTombstone: (id) async => restores.add(id),
        enqueueDelete: (_) async => throw StateError('signed out'),
        onDeleteFinalized: (id) async => finalized.add(id),
        timerFactory: (duration, callback) {
          final timer = _FakeTimer(duration, callback);
          timers.add(timer);
          return timer;
        },
      );

      await coordinator.softDelete('entry-1');
      expect(coordinator.hasPendingTimer('entry-1'), isTrue);

      timers.single.fire();
      await Future<void>.delayed(Duration.zero);

      expect(coordinator.hasPendingTimer('entry-1'), isFalse);
      expect(finalized, ['entry-1']);
    },
  );
}
