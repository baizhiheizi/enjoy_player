import 'dart:async';

import 'package:enjoy_player/core/riverpod/app_provider_observer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

final _namedFailingProvider = FutureProvider<int>(
  (ref) async => throw StateError('failed for learner@example.com'),
  name: 'namedFailingProbe',
);

final _unnamedFailingProvider = Provider<int>(
  (ref) => throw ArgumentError('boom for user@example.org'),
);

void main() {
  test('logs named async provider failures with redaction', () async {
    final records = <LogRecord>[];
    final previousLevel = Logger.root.level;
    Logger.root.level = Level.ALL;
    final sub = Logger.root.onRecord.listen((record) {
      if (record.loggerName == 'riverpod') records.add(record);
    });
    addTearDown(() async {
      Logger.root.level = previousLevel;
      await sub.cancel();
    });

    final container = ProviderContainer(
      observers: const [AppProviderObserver()],
    );
    addTearDown(container.dispose);

    final completer = Completer<void>();
    container.listen(_namedFailingProvider, (_, next) {
      if (next.hasError && !completer.isCompleted) {
        completer.complete();
      }
    });
    await completer.future;

    expect(records, hasLength(1));
    final record = records.single;
    expect(record.level, Level.WARNING);
    expect(record.message, contains('namedFailingProbe'));
    expect(record.message, contains('StateError'));
    expect(record.message, contains('[REDACTED]'));
    expect(record.message, isNot(contains('learner@example.com')));
    expect(record.error, isNull);
    expect(record.stackTrace, isNotNull);
  });

  test(
    'falls back to provider runtimeType when provider has no name',
    () async {
      final records = <LogRecord>[];
      final previousLevel = Logger.root.level;
      Logger.root.level = Level.ALL;
      final sub = Logger.root.onRecord.listen((record) {
        if (record.loggerName == 'riverpod') records.add(record);
      });
      addTearDown(() async {
        Logger.root.level = previousLevel;
        await sub.cancel();
      });

      final container = ProviderContainer(
        observers: const [AppProviderObserver()],
      );
      addTearDown(container.dispose);

      expect(
        () => container.read(_unnamedFailingProvider),
        throwsA(isA<ProviderException>()),
      );

      expect(records, hasLength(1));
      expect(records.single.message, contains('ArgumentError'));
      expect(records.single.message, contains('[REDACTED]'));
      expect(records.single.message, isNot(contains('user@example.org')));
    },
  );
}
