@Tags(['perf'])
library;

import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_session_selection.dart';
import 'package:flutter_test/flutter_test.dart';

/// Session-start fetch A/B: the legacy `listAll()` + Dart-filter path against
/// the per-mode DAO pushdown ([VocabularyRepository.listDue] /
/// [listByStatus] / [listByLanguage]).
///
/// Run one arm per fresh process (JIT warm-up is not comparable across arms):
///
/// ```
/// PERF_BENCH_ARM=legacy   flutter test --run-skipped test/features/vocabulary/vocabulary_review_session_fetch_perf_test.dart --plain-name 'due mode'
/// PERF_BENCH_ARM=pushdown flutter test --run-skipped test/features/vocabulary/vocabulary_review_session_fetch_perf_test.dart --plain-name 'due mode'
/// ```
const int kBenchItems = 5000;
const int _kWarmupPasses = 5;
const int _kSamples = 10;
const int _kRounds = 3;
const int _kExecutionsPerPass = 20;

final DateTime _kNow = DateTime.utc(2026, 7, 1, 12);

/// Dictionary-result-sized payload so the fetches materialize the
/// `explanation` TEXT column the way production rows do.
const String _kExplanationBlob =
    '{"word":"bench","phonetic":"/bentʃ/","senses":['
    '{"pos":"noun","gloss":"a long seat for several people","examples":'
    '["we sat on a park bench","a bench trial at the courthouse"]},'
    '{"pos":"noun","gloss":"a worktable in a laboratory or workshop",'
    '"examples":["a chemistry bench","the judge\'s bench in court"]},'
    '{"pos":"verb","gloss":"to set aside or exclude from play",'
    '"examples":["he was benched for the second half","benched the proposal"]},'
    '{"pos":"verb","gloss":"to provide with seating",'
    '"examples":["the park was benched last year","benched along the path"]}]}';

int _rowsFetched = 0;
int _sink = 0;

enum _Arm { legacy, pushdown }

_Arm? _armFromEnv() => switch (Platform.environment['PERF_BENCH_ARM']) {
  'legacy' => _Arm.legacy,
  'pushdown' => _Arm.pushdown,
  _ => null,
};

VocabularyItemsCompanion _row(int index, Random random) {
  final statusRoll = random.nextInt(100);
  final status = switch (statusRoll) {
    < 10 => 'new',
    < 35 => 'learning',
    < 80 => 'reviewing',
    _ => 'mastered',
  };
  final languageRoll = random.nextInt(100);
  final language = switch (languageRoll) {
    < 60 => 'en',
    < 80 => 'ja',
    _ => 'fr',
  };
  final due = random.nextInt(100) < 12;
  final DateTime nextReviewAt;
  DateTime? lastReviewedAt;
  if (due) {
    nextReviewAt = _kNow.subtract(Duration(hours: 1 + random.nextInt(24 * 30)));
    lastReviewedAt = random.nextBool()
        ? nextReviewAt.subtract(const Duration(days: 5))
        : null;
  } else {
    nextReviewAt = _kNow.add(Duration(days: 1 + random.nextInt(120)));
    lastReviewedAt = random.nextBool()
        ? _kNow.subtract(Duration(hours: 1 + random.nextInt(24 * 7)))
        : null;
  }
  return VocabularyItemsCompanion.insert(
    id: 'row-$index',
    word: 'w$index',
    language: language,
    targetLanguage: 'zh',
    status: status,
    easeFactor: 2.5,
    interval: 0,
    nextReviewAt: nextReviewAt,
    reviewsCount: 0,
    contextsCount: 0,
    lastReviewedAt: Value(lastReviewedAt),
    explanation: Value(random.nextInt(100) < 70 ? _kExplanationBlob : null),
    createdAt: _kNow,
    updatedAt: _kNow,
  );
}

Future<AppDatabase> _seededDb(int count) async {
  final db = AppDatabase(executor: NativeDatabase.memory());
  final random = Random(1234);
  await db.batch((batch) {
    for (var i = 0; i < count; i++) {
      batch.insert(db.vocabularyItems, _row(i, random));
    }
  });
  return db;
}

Future<void> _benchStartFetch(
  String label,
  ReviewSelectionOptions options,
  Future<List<VocabularyItem>> Function(VocabularyRepository, DateTime)
  pushdownFetch,
) async {
  final arm = _armFromEnv();
  if (arm == null) {
    fail(
      'Set PERF_BENCH_ARM=legacy|pushdown to run the "$label" arm '
      '(one arm per fresh process).',
    );
  }
  final db = await _seededDb(kBenchItems);
  final repo = VocabularyRepository(db);

  Future<void> pass() async {
    final items = arm == _Arm.legacy
        ? await repo.listAll()
        : await pushdownFetch(repo, _kNow);
    _rowsFetched = items.length;
    final queue = buildVocabularySessionQueue(
      items: items,
      options: options,
      now: _kNow,
    );
    var s = 0;
    for (final item in queue) {
      s += item.id.length + item.word.length;
    }
    _sink = s;
  }

  for (var warm = 0; warm < _kWarmupPasses; warm++) {
    await pass();
  }
  final rounds = <double>[];
  for (var round = 0; round < _kRounds; round++) {
    final samples = <double>[];
    for (var s = 0; s < _kSamples; s++) {
      final sw = Stopwatch()..start();
      for (var i = 0; i < _kExecutionsPerPass; i++) {
        await pass();
      }
      sw.stop();
      samples.add(sw.elapsedMicroseconds / 1000 / _kExecutionsPerPass);
    }
    samples.sort();
    rounds.add(samples[samples.length ~/ 2]);
  }
  await db.close();
  // ignore: avoid_print
  print(
    '$label [${arm.name}] rounds: ${rounds.map((m) => m.toStringAsFixed(3)).join(' / ')} '
    'ms/fetch (sink=$_sink, rowsFetched=$_rowsFetched of $kBenchItems)',
  );
  expect(rounds.last, lessThan(50));
}

void main() {
  test('bench (local only): session-start fetch, due mode', () async {
    await _benchStartFetch(
      'due start fetch',
      const ReviewSelectionOptions(mode: VocabularyReviewMode.due),
      (repo, now) => repo.listDue(now: now),
    );
  }, skip: 'Local-only microbenchmark; run with --run-skipped.');

  test('bench (local only): session-start fetch, byStatus mode', () async {
    await _benchStartFetch(
      'byStatus start fetch',
      const ReviewSelectionOptions(
        mode: VocabularyReviewMode.byStatus,
        status: VocabularyStatus.reviewing,
      ),
      (repo, now) => repo.listByStatus(VocabularyStatus.reviewing),
    );
  }, skip: 'Local-only microbenchmark; run with --run-skipped.');

  test('bench (local only): session-start fetch, byLanguage mode', () async {
    await _benchStartFetch(
      'byLanguage start fetch',
      const ReviewSelectionOptions(
        mode: VocabularyReviewMode.byLanguage,
        language: 'en',
      ),
      (repo, now) => repo.listByLanguage('en'),
    );
  }, skip: 'Local-only microbenchmark; run with --run-skipped.');
}
