import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

Future<int> _legacyDueCount(AppDatabase db) async {
  final rows = await db.vocabularyItemDao.listAll();
  final now = DateTime.now();
  var due = 0;
  for (final row in rows) {
    final nextReviewAt = row.nextReviewAt;
    if (nextReviewAt.isAfter(now)) continue;
    final lastReviewedAt = row.lastReviewedAt;
    if (lastReviewedAt == null || nextReviewAt.isAfter(lastReviewedAt)) {
      due++;
    }
  }
  return due;
}

Future<void> _waitForEmissions(List<int> emissions, int count) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (emissions.length < count && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  await Future<void>.delayed(const Duration(milliseconds: 150));
}

VocabularyItemRow _vocabItem({
  String id = 'vi-1',
  String word = 'hello',
  String language = 'en',
  String targetLanguage = 'zh',
  String status = 'new',
  double easeFactor = 2.5,
  int interval = 0,
  DateTime? lastReviewedAt,
  DateTime? nextReviewAt,
  int reviewsCount = 0,
  int contextsCount = 0,
}) {
  final now = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  return VocabularyItemRow(
    id: id,
    word: word,
    language: language,
    targetLanguage: targetLanguage,
    status: status,
    easeFactor: easeFactor,
    interval: interval,
    lastReviewedAt: lastReviewedAt,
    nextReviewAt: nextReviewAt ?? now,
    reviewsCount: reviewsCount,
    contextsCount: contextsCount,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('VocabularyItemDao', () {
    test('insertRow persists and getById reads it back', () async {
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'a'));
      final found = await db.vocabularyItemDao.getById('a');
      expect(found, isNotNull);
      expect(found!.word, 'hello');
    });

    test('getById returns null for missing id', () async {
      expect(await db.vocabularyItemDao.getById('missing'), isNull);
    });

    test(
      'getManyByIds returns a map keyed by id, missing ids omitted',
      () async {
        await db.vocabularyItemDao.insertRow(_vocabItem(id: 'a'));
        await db.vocabularyItemDao.insertRow(
          _vocabItem(id: 'b', word: 'world'),
        );
        final found = await db.vocabularyItemDao.getManyByIds([
          'b',
          'nope',
          'a',
        ]);
        expect(found.keys.toSet(), {'a', 'b'});
        expect(found['b']!.word, 'world');
      },
    );

    test('getManyByIds with empty input returns an empty map', () async {
      expect(await db.vocabularyItemDao.getManyByIds([]), isEmpty);
    });

    test('upsertRows matches updateRow insert-or-replace semantics', () async {
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'a', word: 'old'));
      await db.vocabularyItemDao.upsertRows([
        _vocabItem(id: 'a', word: 'new'),
        _vocabItem(id: 'z', word: 'fresh'),
      ]);
      expect((await db.vocabularyItemDao.getById('a'))!.word, 'new');
      expect((await db.vocabularyItemDao.getById('z'))!.word, 'fresh');
    });

    test('upsertRows with empty input is a no-op', () async {
      await db.vocabularyItemDao.upsertRows([]);
      expect(await db.vocabularyItemDao.getById('a'), isNull);
    });

    test('getByWordLanguageTarget filters by all three fields', () async {
      await db.vocabularyItemDao.insertRow(
        _vocabItem(
          id: 'a',
          word: 'hello',
          language: 'en',
          targetLanguage: 'zh',
        ),
      );
      await db.vocabularyItemDao.insertRow(
        _vocabItem(
          id: 'b',
          word: 'world',
          language: 'en',
          targetLanguage: 'zh',
        ),
      );
      await db.vocabularyItemDao.insertRow(
        _vocabItem(
          id: 'c',
          word: 'hello',
          language: 'en',
          targetLanguage: 'ja',
        ),
      );
      await db.vocabularyItemDao.insertRow(
        _vocabItem(
          id: 'd',
          word: 'hello',
          language: 'fr',
          targetLanguage: 'zh',
        ),
      );
      final found = await db.vocabularyItemDao.getByWordLanguageTarget(
        word: 'hello',
        language: 'en',
        targetLanguage: 'zh',
      );
      expect(found, isNotNull);
      expect(found!.id, 'a');
    });

    test('getByWordLanguageTarget returns null when no match', () async {
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'a'));
      expect(
        await db.vocabularyItemDao.getByWordLanguageTarget(
          word: 'missing',
          language: 'en',
          targetLanguage: 'zh',
        ),
        isNull,
      );
    });

    test('updateRow replaces by primary key', () async {
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'a', word: 'first'));
      await db.vocabularyItemDao.updateRow(_vocabItem(id: 'a', word: 'second'));
      final found = await db.vocabularyItemDao.getById('a');
      expect(found!.word, 'second');
    });

    test('deleteById removes the row', () async {
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'kill'));
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'keep'));
      final deleted = await db.vocabularyItemDao.deleteById('kill');
      expect(deleted, 1);
      expect(await db.vocabularyItemDao.getById('kill'), isNull);
      expect(await db.vocabularyItemDao.getById('keep'), isNotNull);
    });

    test('listAll returns every row', () async {
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'a'));
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'b'));
      final all = await db.vocabularyItemDao.listAll();
      expect(all.map((r) => r.id), unorderedEquals(['a', 'b']));
    });

    test('watchAll emits a stream of all rows', () async {
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'a'));
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'b'));
      final list = await db.vocabularyItemDao.watchAll().first;
      expect(list.map((r) => r.id), unorderedEquals(['a', 'b']));
    });

    test('watchAll omits the explanation blob (issue #810 G)', () async {
      final row = _vocabItem(id: 'blob');
      await db.vocabularyItemDao.insertRow(
        VocabularyItemRow(
          id: row.id,
          word: row.word,
          language: row.language,
          targetLanguage: row.targetLanguage,
          status: row.status,
          easeFactor: row.easeFactor,
          interval: row.interval,
          lastReviewedAt: row.lastReviewedAt,
          nextReviewAt: row.nextReviewAt,
          reviewsCount: row.reviewsCount,
          contextsCount: row.contextsCount,
          explanation: '{"senses":[{"gloss":"你好"}]}',
          createdAt: row.createdAt,
          updatedAt: row.updatedAt,
        ),
      );

      final watched = await db.vocabularyItemDao.watchAll().first;
      expect(watched, hasLength(1));
      expect(watched.single.explanation, isNull);
      expect(watched.single.word, 'hello');
      expect(watched.single.nextReviewAt, row.nextReviewAt);

      final fetched = await db.vocabularyItemDao.getById('blob');
      expect(fetched!.explanation, isNotNull);
    });

    test('listDue returns rows with nextReviewAt <= now', () async {
      final now = DateTime.utc(2026, 7, 1);
      await db.vocabularyItemDao.insertRow(
        _vocabItem(
          id: 'due-1',
          nextReviewAt: now.subtract(const Duration(days: 2)),
        ),
      );
      await db.vocabularyItemDao.insertRow(
        _vocabItem(id: 'due-2', nextReviewAt: now),
      );
      await db.vocabularyItemDao.insertRow(
        _vocabItem(
          id: 'future',
          nextReviewAt: now.add(const Duration(days: 5)),
        ),
      );
      final due = await db.vocabularyItemDao.listDue(now);
      expect(due.map((r) => r.id), unorderedEquals(['due-1', 'due-2']));
    });

    test(
      'listDue filters rows whose nextReviewAt is not after lastReviewedAt',
      () async {
        final now = DateTime.utc(2026, 7, 1);
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'reviewed-due',
            nextReviewAt: now.subtract(const Duration(days: 1)),
            lastReviewedAt: now.subtract(const Duration(days: 5)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'reviewed-not-scheduled',
            nextReviewAt: now.subtract(const Duration(days: 1)),
            lastReviewedAt: now.subtract(const Duration(hours: 1)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'reviewed-future-skip',
            nextReviewAt: now.add(const Duration(days: 10)),
            lastReviewedAt: now,
          ),
        );
        final due = await db.vocabularyItemDao.listDue(now);
        expect(due.map((r) => r.id), ['reviewed-due']);
      },
    );

    test('listDue preserves insertion order among due rows', () async {
      final now = DateTime.utc(2026, 7, 1);
      await db.vocabularyItemDao.insertRow(
        _vocabItem(
          id: 'due-a',
          nextReviewAt: now.subtract(const Duration(days: 2)),
        ),
      );
      await db.vocabularyItemDao.insertRow(
        _vocabItem(
          id: 'future',
          nextReviewAt: now.add(const Duration(days: 5)),
        ),
      );
      await db.vocabularyItemDao.insertRow(
        _vocabItem(id: 'due-b', nextReviewAt: now),
      );
      final due = await db.vocabularyItemDao.listDue(now);
      expect(due.map((r) => r.id), ['due-a', 'due-b']);
    });

    test('listByStatus returns matching rows in insertion order', () async {
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'a', status: 'new'));
      await db.vocabularyItemDao.insertRow(
        _vocabItem(id: 'b', status: 'reviewing'),
      );
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'c', status: 'new'));
      await db.vocabularyItemDao.insertRow(
        _vocabItem(id: 'd', status: 'mastered'),
      );
      final rows = await db.vocabularyItemDao.listByStatus('new');
      expect(rows.map((r) => r.id), ['a', 'c']);
    });

    test('listByLanguage returns matching rows in insertion order', () async {
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'a'));
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'b', language: 'ja'));
      await db.vocabularyItemDao.insertRow(_vocabItem(id: 'c'));
      final rows = await db.vocabularyItemDao.listByLanguage('en');
      expect(rows.map((r) => r.id), ['a', 'c']);
    });

    test(
      'watchDueCount matches the Dart due predicate on boundaries',
      () async {
        final now = DateTime.now();
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'due-never',
            nextReviewAt: now.subtract(const Duration(days: 2)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'due-after-review',
            nextReviewAt: now.subtract(const Duration(days: 1)),
            lastReviewedAt: now.subtract(const Duration(days: 5)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'not-due-reviewed-later',
            nextReviewAt: now.subtract(const Duration(days: 1)),
            lastReviewedAt: now.subtract(const Duration(hours: 1)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'not-due-future',
            nextReviewAt: now.add(const Duration(days: 5)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'not-due-equal',
            nextReviewAt: now.subtract(const Duration(days: 3)),
            lastReviewedAt: now.subtract(const Duration(days: 3)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'due-ancient',
            nextReviewAt: DateTime.fromMillisecondsSinceEpoch(1000),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'not-due-future-null',
            nextReviewAt: now.add(const Duration(days: 30)),
          ),
        );
        expect(await db.vocabularyItemDao.watchDueCount().first, 3);
        expect(await _legacyDueCount(db), 3);
      },
    );

    test(
      'watchDueCount matches the Dart due predicate on sub-second schedules',
      () async {
        final n = DateTime.now().toUtc();
        final base = DateTime.utc(
          n.year,
          n.month,
          n.day,
          n.hour,
          n.minute,
          n.second,
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'sub-due-plain',
            nextReviewAt: base
                .subtract(const Duration(days: 2))
                .add(const Duration(milliseconds: 500)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'sub-due-after-review',
            nextReviewAt: base
                .subtract(const Duration(days: 3))
                .add(const Duration(milliseconds: 100)),
            lastReviewedAt: base
                .subtract(const Duration(days: 10))
                .add(const Duration(milliseconds: 900)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'sub-same-second',
            nextReviewAt: base
                .subtract(const Duration(days: 4))
                .add(const Duration(milliseconds: 500)),
            lastReviewedAt: base
                .subtract(const Duration(days: 4))
                .add(const Duration(milliseconds: 999)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'sub-1ms-earlier',
            nextReviewAt: base
                .subtract(const Duration(days: 4))
                .add(const Duration(milliseconds: 500)),
            lastReviewedAt: base
                .subtract(const Duration(days: 4))
                .add(const Duration(milliseconds: 499)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'sub-1s-earlier',
            nextReviewAt: base
                .subtract(const Duration(days: 4))
                .add(const Duration(milliseconds: 500)),
            lastReviewedAt: base
                .subtract(const Duration(days: 4))
                .subtract(const Duration(milliseconds: 1)),
          ),
        );
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'sub-future',
            nextReviewAt: base
                .add(const Duration(days: 2))
                .add(const Duration(milliseconds: 750)),
          ),
        );
        final watched = await db.vocabularyItemDao.watchDueCount().first;
        expect(watched, 3);
        expect(await _legacyDueCount(db), watched);
      },
    );

    test(
      'watchDueCount re-evaluates with the current clock on later writes',
      () async {
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'a',
            nextReviewAt: DateTime.now().add(const Duration(seconds: 2)),
          ),
        );
        final emissions = <int>[];
        final sub = db.vocabularyItemDao.watchDueCount().listen(emissions.add);
        await _waitForEmissions(emissions, 1);
        expect(emissions, [0]);
        await Future<void>.delayed(const Duration(milliseconds: 2500));
        await db.vocabularyItemDao.insertRow(
          _vocabItem(
            id: 'unrelated',
            nextReviewAt: DateTime.now().add(const Duration(days: 400)),
          ),
        );
        await _waitForEmissions(emissions, 2);
        expect(emissions, [0, 1]);
        await sub.cancel();
      },
    );

    test('watchDueCount emits on reschedule and delete', () async {
      await db.vocabularyItemDao.insertRow(
        _vocabItem(
          id: 'a',
          nextReviewAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
      );
      final emissions = <int>[];
      final sub = db.vocabularyItemDao.watchDueCount().listen(emissions.add);
      await _waitForEmissions(emissions, 1);
      expect(emissions, [1]);
      await db.vocabularyItemDao.updateRow(
        _vocabItem(
          id: 'a',
          nextReviewAt: DateTime.now().add(const Duration(days: 7)),
        ),
      );
      await _waitForEmissions(emissions, 2);
      expect(emissions, [1, 0]);
      await db.vocabularyItemDao.updateRow(
        _vocabItem(
          id: 'a',
          nextReviewAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
      );
      await _waitForEmissions(emissions, 3);
      expect(emissions, [1, 0, 1]);
      await db.vocabularyItemDao.deleteById('a');
      await _waitForEmissions(emissions, 4);
      expect(emissions, [1, 0, 1, 0]);
      await sub.cancel();
    });
  });
}
