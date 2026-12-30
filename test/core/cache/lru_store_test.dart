import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ttl = Duration(seconds: 1);

  group('L1Store', () {
    test('peek returns cached value after put', () {
      final store = L1Store<String, int>(capacity: 4, ttl: ttl);
      store.put('a', 1);
      expect(store.peek('a'), 1);
      expect(store.size, 1);
    });

    test('peek returns null on miss', () {
      final store = L1Store<String, int>(capacity: 4, ttl: ttl);
      expect(store.peek('nope'), isNull);
    });

    test('lru evicts oldest on overflow', () {
      final store = L1Store<String, int>(capacity: 3, ttl: ttl);
      store.put('a', 1);
      store.put('b', 2);
      store.put('c', 3);
      store.put('d', 4);
      expect(store.peek('a'), isNull);
      expect(store.peek('b'), 2);
      expect(store.peek('c'), 3);
      expect(store.peek('d'), 4);
      expect(store.size, 3);
    });

    test('peek updates lru position so a touched entry survives eviction', () {
      final store = L1Store<String, int>(capacity: 3, ttl: ttl);
      store.put('a', 1);
      store.put('b', 2);
      store.put('c', 3);
      expect(store.peek('a'), 1);
      store.put('d', 4);
      expect(store.peek('a'), 1);
      expect(store.peek('b'), isNull);
      expect(store.peek('c'), 3);
      expect(store.peek('d'), 4);
    });

    test('peek returns null after ttl elapses and removes the entry', () {
      fakeAsync((async) {
        final clock = async.getClock(DateTime.utc(2026, 1, 1));
        final store = L1Store<String, int>(
          capacity: 4,
          ttl: const Duration(milliseconds: 10),
          now: clock.now,
        );
        store.put('a', 1);
        expect(store.peek('a'), 1);
        async.elapse(const Duration(milliseconds: 10));
        expect(store.peek('a'), isNull);
        expect(store.size, 0);
      });
    });

    test('put overwrites existing key and resets position', () {
      final store = L1Store<String, int>(capacity: 3, ttl: ttl);
      store.put('a', 1);
      store.put('b', 2);
      store.put('c', 3);
      store.put('a', 99);
      store.put('d', 4);
      expect(store.peek('a'), 99);
      expect(store.peek('b'), isNull);
      expect(store.peek('c'), 3);
      expect(store.peek('d'), 4);
    });

    test('clear drops every entry', () {
      final store = L1Store<String, int>(capacity: 4, ttl: ttl);
      store.put('a', 1);
      store.put('b', 2);
      store.clear();
      expect(store.size, 0);
      expect(store.peek('a'), isNull);
      expect(store.peek('b'), isNull);
    });

    test('invalidate removes a single entry', () {
      final store = L1Store<String, int>(capacity: 4, ttl: ttl);
      store.put('a', 1);
      store.put('b', 2);
      store.invalidate('a');
      expect(store.peek('a'), isNull);
      expect(store.peek('b'), 2);
      expect(store.size, 1);
    });

    test('invalidate is a no-op for absent key', () {
      final store = L1Store<String, int>(capacity: 4, ttl: ttl);
      store.invalidate('nope');
      expect(store.size, 0);
    });

    test('size returns current entry count', () {
      final store = L1Store<String, int>(capacity: 4, ttl: ttl);
      expect(store.size, 0);
      store.put('a', 1);
      expect(store.size, 1);
      store.put('b', 2);
      expect(store.size, 2);
      store.invalidate('a');
      expect(store.size, 1);
    });

    test('asserts on non-positive capacity', () {
      expect(
        () => L1Store<String, int>(capacity: 0, ttl: ttl),
        throwsA(isA<AssertionError>()),
      );
    });

    test('asserts on negative ttl', () {
      expect(
        () =>
            L1Store<String, int>(capacity: 4, ttl: const Duration(seconds: -1)),
        throwsA(isA<AssertionError>()),
      );
    });

    test('zero ttl expires on any subsequent read', () {
      final store = L1Store<String, int>(capacity: 4, ttl: Duration.zero);
      store.put('a', 1);
      expect(store.peek('a'), isNull);
    });
  });

  group('L1Store without ttl', () {
    test('peek does not age-expire entries or consult the clock', () {
      fakeAsync((async) {
        var clockCalls = 0;
        final clock = async.getClock(DateTime.utc(2026, 1, 1));
        final store = L1Store<String, int>(
          capacity: 4,
          now: () {
            clockCalls++;
            return clock.now();
          },
        );
        store.put('a', 1);
        async.elapse(const Duration(hours: 24));
        expect(store.peek('a'), 1);
        expect(store.size, 1);
        expect(clockCalls, 0);
      });
    });

    test('still evicts the lru tail on overflow', () {
      final store = L1Store<String, int>(capacity: 2);
      store.put('a', 1);
      store.put('b', 2);
      store.put('c', 3);
      expect(store.peek('a'), isNull);
      expect(store.peek('b'), 2);
      expect(store.peek('c'), 3);
      expect(store.size, 2);
    });

    test('accepts an explicit null ttl', () {
      final store = L1Store<String, int>(capacity: 4, ttl: null);
      store.put('a', 1);
      expect(store.peek('a'), 1);
    });
  });

  group('L1Store.peekNoTouch', () {
    test('returns the value without changing lru order', () {
      final store = L1Store<String, int>(capacity: 3, ttl: ttl);
      store.put('a', 1);
      store.put('b', 2);
      store.put('c', 3);
      expect(store.peekNoTouch('a'), 1);
      store.put('d', 4);
      expect(store.peekNoTouch('a'), isNull);
      expect(store.peekNoTouch('b'), 2);
      expect(store.peekNoTouch('c'), 3);
      expect(store.peekNoTouch('d'), 4);
    });

    test('returns null on miss', () {
      final store = L1Store<String, int>(capacity: 4, ttl: ttl);
      expect(store.peekNoTouch('nope'), isNull);
    });

    test('treats an expired entry as a miss but leaves it in place', () {
      fakeAsync((async) {
        final clock = async.getClock(DateTime.utc(2026, 1, 1));
        final store = L1Store<String, int>(
          capacity: 4,
          ttl: const Duration(milliseconds: 10),
          now: clock.now,
        );
        store.put('a', 1);
        async.elapse(const Duration(milliseconds: 10));
        expect(store.peekNoTouch('a'), isNull);
        expect(store.size, 1);
        expect(store.peek('a'), isNull);
        expect(store.size, 0);
      });
    });

    test('does not age-expire on a no-ttl store', () {
      fakeAsync((async) {
        final clock = async.getClock(DateTime.utc(2026, 1, 1));
        final store = L1Store<String, int>(capacity: 4, now: clock.now);
        store.put('a', 1);
        async.elapse(const Duration(hours: 24));
        expect(store.peekNoTouch('a'), 1);
      });
    });
  });

  group('L1Store.onEvict, remove, and values', () {
    test('onEvict fires on capacity overflow after removal', () {
      final evicted = <(String, int)>[];
      int? sizeDuringCallback;
      late final L1Store<String, int> store;
      store = L1Store<String, int>(
        capacity: 2,
        onEvict: (key, value) {
          evicted.add((key, value));
          sizeDuringCallback = store.size;
        },
      );
      store.put('a', 1);
      store.put('b', 2);
      store.put('c', 3);
      expect(evicted, [('a', 1)]);
      expect(sizeDuringCallback, 2);
      expect(store.values.toList(), [2, 3]);
    });

    test('onEvict fires on ttl expiry in peek', () {
      fakeAsync((async) {
        final clock = async.getClock(DateTime.utc(2026, 1, 1));
        final evicted = <(String, int)>[];
        final store = L1Store<String, int>(
          capacity: 2,
          ttl: const Duration(milliseconds: 10),
          onEvict: (key, value) => evicted.add((key, value)),
          now: clock.now,
        );
        store.put('a', 1);
        async.elapse(const Duration(milliseconds: 10));
        expect(store.peek('a'), isNull);
        expect(evicted, [('a', 1)]);
      });
    });

    test('remove returns removed value without invoking onEvict', () {
      final evicted = <(String, int)>[];
      final store = L1Store<String, int>(
        capacity: 3,
        onEvict: (key, value) => evicted.add((key, value)),
      );
      store.put('a', 1);
      store.put('b', 2);
      expect(store.remove('a'), 1);
      expect(store.remove('missing'), isNull);
      store.invalidate('b');
      store.put('c', 3);
      store.clear();
      expect(evicted, isEmpty);
      expect(store.size, 0);
      expect(store.values, isEmpty);
    });
  });
}
