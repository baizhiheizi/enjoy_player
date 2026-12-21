import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/data/sync_vocabulary_serializers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_srs.dart';

void main() {
  late AppDatabase db;
  late List<(SyncEntityType, String, SyncAction)> enqueued;
  late VocabularyRepository repo;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    enqueued = [];
    repo = VocabularyRepository(
      db,
      enqueueSync: (type, id, action) async {
        enqueued.add((type, id, action));
      },
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<AddVocabularyWordResult> addWord({
    String word = 'Serendipity!',
    String language = 'en-US',
    String targetLanguage = 'zh-CN',
    String? sentence,
    DateTime? now,
  }) => repo.addWord(
    word: word,
    language: language,
    targetLanguage: targetLanguage,
    sentence: sentence,
    now: now,
  );

  group('addWord', () {
    test(
      'manual sentences round-trip, deduplicate and preserve progress',
      () async {
        final first = await addWord(sentence: '  ');
        expect(first.item.contextsCount, 0);
        final rated = await repo.markReviewed(
          itemId: first.item.id,
          rating: VocabularyRating.know,
        );
        enqueued.clear();
        final added = await addWord(sentence: ' Pure serendipity. ');
        expect(added.created, isFalse);
        expect(added.sentenceAdded, isTrue);
        expect(added.item.nextReviewAt.toUtc(), rated!.nextReviewAt.toUtc());
        expect(added.item.reviewsCount, 1);
        final ctx = (await repo.getContextsForItem(first.item.id)).single;
        expect(ctx.ebookLocator!.isManual, isTrue);
        expect(ctx.locator, isNull);
        final row = await db.vocabularyContextDao.getById(ctx.id);
        final wire = prepareForSyncVocabularyContextMap(row!);
        expect(wire['sourceType'], 'Ebook');
        final synced = vocabularyContextRowFromServerJson(wire);
        expect(synced.contextText, 'Pure serendipity.');
        expect(synced.locatorJson, row.locatorJson);
        expect(enqueued, [
          (SyncEntityType.vocabularyContext, ctx.id, SyncAction.create),
          (SyncEntityType.vocabularyItem, first.item.id, SyncAction.update),
        ]);
        enqueued.clear();
        final duplicate = await addWord(sentence: 'Pure serendipity.');
        expect(duplicate.sentenceAdded, isFalse);
        expect(enqueued, isEmpty);
        expect(
          (await addWord(sentence: 'By serendipity.')).item.contextsCount,
          2,
        );
      },
    );

    test('creates a context-less item with the new-item defaults', () async {
      final at = DateTime.utc(2026, 12, 4, 9, 30);
      final result = await addWord(now: at);

      expect(result.created, isTrue);
      expect(
        result.item.id,
        enjoyVocabularyItemId(
          normalizedWord: 'serendipity',
          language: 'en-US',
          targetLanguage: 'zh-CN',
        ),
      );
      expect(result.item.word, 'serendipity');
      expect(result.item.language, 'en-US');
      expect(result.item.targetLanguage, 'zh-CN');
      expect(result.item.status, VocabularyStatus.new_);
      expect(result.item.easeFactor, kDefaultEaseFactor);
      expect(result.item.interval, 0);
      expect(result.item.reviewsCount, 0);
      expect(result.item.lastReviewedAt, isNull);
      expect(result.item.contextsCount, 0);
      expect(result.item.nextReviewAt, newItemNextReviewAt(at));
      expect(result.item.createdAt, at);
      expect(result.item.updatedAt, at);
      expect(result.item.syncStatus, 'local');
      expect(result.item.explanation, isNull);

      final loaded = await repo.getItem(result.item.id);
      expect(loaded, isNotNull);
      expect(loaded!.contextsCount, 0);
      expect(await repo.getContextsForItem(result.item.id), isEmpty);
      expect(enqueued, [
        (SyncEntityType.vocabularyItem, result.item.id, SyncAction.create),
      ]);
    });

    test(
      'shows up in the live list, the due query and the first-context map',
      () async {
        final added = await addWord(now: DateTime.utc(2000, 1, 1));

        final all = await repo.listAll();
        expect(all.map((item) => item.id), [added.item.id]);

        final due = await repo.listDue(now: DateTime.utc(2026, 12, 4));
        expect(due.map((item) => item.id), [added.item.id]);

        expect(await repo.firstContextTextsForItems([added.item.id]), isEmpty);
      },
    );

    test('returns the existing item untouched with created false', () async {
      final first = await addWord();
      await repo.addWithContext(
        word: 'serendipity',
        language: 'en-US',
        targetLanguage: 'zh-CN',
        text: 'A happy accident.',
        sourceType: VocabularySourceType.video,
        sourceId: 'v1',
        mediaLocator: const MediaLocator(start: 0, duration: 1000),
        now: DateTime.utc(2026, 12, 5),
      );
      enqueued.clear();

      final second = await addWord(word: '  SERENDIPITY  ');

      expect(second.created, isFalse);
      expect(second.item.id, first.item.id);
      expect(second.item.contextsCount, 1);
      expect(await repo.listAll(), hasLength(1));
      expect(enqueued, isEmpty);
    });

    test('a different language pair is a separate item', () async {
      final zh = await addWord();
      final en = await addWord(targetLanguage: 'ja-JP');
      final ja = await addWord(language: 'ja-JP', targetLanguage: 'zh-CN');

      expect({zh.item.id, en.item.id, ja.item.id}, hasLength(3));
      expect(await repo.listAll(), hasLength(3));
    });

    test('rejects input without a letter or a digit', () async {
      await expectLater(addWord(word: '   '), throwsArgumentError);
      await expectLater(addWord(word: '!?—'), throwsArgumentError);
      await expectLater(addWord(word: ' !? — '), throwsArgumentError);
      expect(await repo.listAll(), isEmpty);
      expect(enqueued, isEmpty);
    });

    test('a transcript context attaches to the manual item', () async {
      final manual = await addWord();
      final withContext = await repo.addWithContext(
        word: 'Serendipity',
        language: 'en-US',
        targetLanguage: 'zh-CN',
        text: 'A happy accident.',
        sourceType: VocabularySourceType.video,
        sourceId: 'v1',
        mediaLocator: const MediaLocator(start: 0, duration: 1000),
      );

      expect(withContext.item.id, manual.item.id);
      expect(withContext.isNewContext, isTrue);
      expect(withContext.item.contextsCount, 1);

      final loaded = await repo.getItem(manual.item.id);
      expect(loaded!.contextsCount, 1);
      expect(
        (await repo.getContextsForItem(manual.item.id)).single.text,
        'A happy accident.',
      );
    });
  });
}
