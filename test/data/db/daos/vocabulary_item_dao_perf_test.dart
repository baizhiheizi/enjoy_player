@Tags(['perf'])
library;

import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

const int benchWarmup = 5;
const int benchSamples = 10;
const int benchRounds = 3;
const int executionsPerPass = 20;

VocabularyItemsCompanion _row(int index, DateTime now, Random random) {
  final kind = random.nextInt(100);
  DateTime nextReviewAt;
  DateTime? lastReviewedAt;
  switch (kind) {
    case < 40:
      nextReviewAt = now.subtract(Duration(hours: 1 + random.nextInt(24 * 30)));
    case < 60:
      nextReviewAt = now.add(Duration(days: 1 + random.nextInt(60)));
      lastReviewedAt = now.subtract(
        Duration(hours: 1 + random.nextInt(24 * 10)),
      );
    case < 75:
      lastReviewedAt = now.subtract(
        Duration(minutes: 30 + random.nextInt(60 * 48)),
      );
      nextReviewAt = lastReviewedAt.subtract(
        Duration(hours: 1 + random.nextInt(24 * 30)),
      );
    default:
      nextReviewAt = now.add(Duration(days: 2 + random.nextInt(90)));
  }
  return VocabularyItemsCompanion.insert(
    id: 'row-$index',
    word: 'w$index',
    language: 'en',
    targetLanguage: 'zh',
    status: 'new',
    easeFactor: 2.5,
    interval: 0,
    nextReviewAt: nextReviewAt,
    reviewsCount: 0,
    contextsCount: 0,
    lastReviewedAt: Value(lastReviewedAt),
    createdAt: now,
    updatedAt: now,
  );
}

Future<AppDatabase> _seededDb(int count) async {
  final db = AppDatabase(executor: NativeDatabase.memory());
  final now = DateTime.now();
  final random = Random(1234);
  await db.batch((batch) {
    for (var i = 0; i < count; i++) {
      batch.insert(db.vocabularyItems, _row(i, now, random));
    }
  });
  return db;
}

Future<List<double>> _benchRoundsMs(
  AppDatabase db,
  Future<void> Function(AppDatabase, List<int>) runPass,
) async {
  final sink = [0];
  for (var warm = 0; warm < benchWarmup; warm++) {
    sink[0] = 0;
    await runPass(db, sink);
  }
  final rounds = <double>[];
  for (var round = 0; round < benchRounds; round++) {
    final samples = <double>[];
    for (var s = 0; s < benchSamples; s++) {
      final sw = Stopwatch()..start();
      sink[0] = 0;
      await runPass(db, sink);
      sw.stop();
      samples.add(sw.elapsedMicroseconds / 1000);
    }
    samples.sort();
    rounds.add(samples[samples.length ~/ 2]);
  }
  return rounds;
}

Future<void> _printBench(
  String label,
  int count,
  Future<void> Function(AppDatabase, List<int>) runPass,
) async {
  final db = await _seededDb(count);
  final rounds = await _benchRoundsMs(db, runPass);
  final sink = [0];
  await runPass(db, sink);
  await db.close();
  stdout.writeln(
    '$label ($count-row table) rounds ms '
    '${rounds.map((m) => m.toStringAsFixed(3))} sink ${sink[0]}',
  );
}

Future<void> _runLegacyPass(AppDatabase db, List<int> sink) async {
  final table = db.vocabularyItems;
  for (var i = 0; i < executionsPerPass; i++) {
    final query = db.selectOnly(table)
      ..addColumns([table.nextReviewAt, table.lastReviewedAt]);
    final rows = await query.get();
    final now = DateTime.now();
    var due = 0;
    for (final row in rows) {
      final nextReviewAt = row.read(table.nextReviewAt)!;
      if (nextReviewAt.isAfter(now)) continue;
      final lastReviewedAt = row.read(table.lastReviewedAt);
      if (lastReviewedAt == null || nextReviewAt.isAfter(lastReviewedAt)) {
        due++;
      }
    }
    sink[0] += due;
  }
}

Future<void> _runAggregatePass(AppDatabase db, List<int> sink) async {
  for (var i = 0; i < executionsPerPass; i++) {
    sink[0] += await db.vocabularyItemDao.dueCount();
  }
}

void main() {
  test(
    'bench (local only): legacy fetch-and-count due scan, 5000 rows',
    skip: true,
    () => _printBench('legacy', 5000, _runLegacyPass),
  );

  test(
    'bench (local only): sql aggregate due count, 5000 rows',
    skip: true,
    () => _printBench('aggregate', 5000, _runAggregatePass),
  );

  test(
    'bench (local only): legacy fetch-and-count due scan, 500 rows',
    skip: true,
    () => _printBench('legacy', 500, _runLegacyPass),
  );

  test(
    'bench (local only): sql aggregate due count, 500 rows',
    skip: true,
    () => _printBench('aggregate', 500, _runAggregatePass),
  );
}
