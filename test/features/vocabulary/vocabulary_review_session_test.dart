import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_session_selection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  Future<void> seedWords(int count) async {
    final repo = VocabularyRepository(db);
    for (var i = 0; i < count; i++) {
      await repo.addWithContext(
        word: 'word$i',
        language: 'en',
        targetLanguage: 'zh',
        text: 'Context for word$i',
        sourceType: VocabularySourceType.video,
        sourceId: 'v1',
        mediaLocator: MediaLocator(start: i * 1000, duration: 2000),
        now: DateTime.utc(2020, 1, 1),
      );
    }
  }

  test('flip rate skip undo and in-flight guard', () async {
    await seedWords(3);
    final session = container.read(vocabularyReviewSessionProvider.notifier);

    final started = await session.start(
      const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
      now: DateTime.utc(2030, 1, 1),
    );
    expect(started, isTrue);

    var state = container.read(vocabularyReviewSessionProvider);
    expect(state.total, 3);
    expect(state.flipped, isFalse);

    session.flip();
    state = container.read(vocabularyReviewSessionProvider);
    expect(state.flipped, isTrue);
    expect(state.remaining, 2);

    session.unflip();
    state = container.read(vocabularyReviewSessionProvider);
    expect(state.flipped, isFalse);

    session.toggleFlip();
    state = container.read(vocabularyReviewSessionProvider);
    expect(state.flipped, isTrue);

    await session.rate(VocabularyRating.know);
    state = container.read(vocabularyReviewSessionProvider);
    expect(state.index, 1);
    expect(state.ratedStack, hasLength(1));
    expect(state.flipped, isFalse);

    session.skip();
    state = container.read(vocabularyReviewSessionProvider);
    expect(state.index, 2);

    session.flip();
    await session.rate(VocabularyRating.dontKnow);
    state = container.read(vocabularyReviewSessionProvider);
    expect(state.completed, isTrue);
    expect(state.ratedStack, hasLength(2));

    await session.undo();
    state = container.read(vocabularyReviewSessionProvider);
    expect(state.completed, isFalse);
    expect(state.ratedStack, hasLength(1));
    expect(state.currentItem, isNotNull);
  });

  test('start returns false for empty due queue', () async {
    await seedWords(1);
    final session = container.read(vocabularyReviewSessionProvider.notifier);
    final started = await session.start(
      const ReviewSelectionOptions(mode: VocabularyReviewMode.due),
      now: DateTime.utc(2019, 1, 1),
    );
    expect(started, isFalse);
  });

  group('session start per-mode fetch', () {
    final base = DateTime.utc(2026, 6, 1);
    final now = DateTime.utc(2026, 7, 1);

    late _CountingItemDb countingDb;
    late ProviderContainer countingContainer;

    setUp(() {
      countingDb = _CountingItemDb(NativeDatabase.memory());
      countingContainer = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(countingDb)],
      );
    });

    tearDown(() async {
      countingContainer.dispose();
      await countingDb.close();
    });

    VocabularyItemRow itemRow(
      String id, {
      required String status,
      required String language,
      required bool due,
      DateTime? lastReviewedAt,
    }) => VocabularyItemRow(
      id: id,
      word: 'w$id',
      language: language,
      targetLanguage: 'zh',
      status: status,
      easeFactor: 2.5,
      interval: 0,
      lastReviewedAt: lastReviewedAt,
      nextReviewAt: due
          ? base.subtract(const Duration(days: 1))
          : base.add(const Duration(days: 30)),
      reviewsCount: 0,
      contextsCount: 0,
      createdAt: base,
      updatedAt: base,
    );

    /// Mixed statuses, languages, and due states in a fixed insert order.
    Future<void> seedMixed() async {
      final dao = countingDb.vocabularyItemDao;
      await dao.insertRow(
        itemRow('r1', status: 'new', language: 'en', due: true),
      );
      await dao.insertRow(
        itemRow('r2', status: 'learning', language: 'en', due: false),
      );
      await dao.insertRow(
        itemRow('r3', status: 'new', language: 'ja', due: true),
      );
      await dao.insertRow(
        itemRow(
          'r4',
          status: 'reviewing',
          language: 'ja',
          due: true,
          lastReviewedAt: base.subtract(const Duration(days: 30)),
        ),
      );
      await dao.insertRow(
        itemRow('r5', status: 'mastered', language: 'fr', due: false),
      );
      await dao.insertRow(
        itemRow('r6', status: 'new', language: 'en', due: false),
      );
      await dao.insertRow(
        itemRow('r7', status: 'learning', language: 'fr', due: true),
      );
      await dao.insertRow(
        itemRow(
          'r8',
          status: 'reviewing',
          language: 'en',
          due: false,
          lastReviewedAt: base.add(const Duration(days: 1)),
        ),
      );
    }

    Future<void> expectQueueMatchesFullScan(
      ReviewSelectionOptions options,
    ) async {
      final repo = VocabularyRepository(countingDb);
      final session = countingContainer.read(
        vocabularyReviewSessionProvider.notifier,
      );
      final started = await session.start(options, now: now);
      final actual = countingContainer
          .read(vocabularyReviewSessionProvider)
          .queue
          .map((i) => i.id)
          .toList();
      final expected = buildVocabularySessionQueue(
        items: await repo.listAll(),
        options: options,
        now: now,
      ).map((i) => i.id).toList();
      expect(started, isTrue);
      expect(actual, expected);
    }

    test(
      'due queue matches the full-scan selection, insertion order',
      () async {
        await seedMixed();
        await expectQueueMatchesFullScan(
          const ReviewSelectionOptions(mode: VocabularyReviewMode.due),
        );
      },
    );

    test(
      'byStatus queue matches the full-scan selection, insertion order',
      () async {
        await seedMixed();
        await expectQueueMatchesFullScan(
          const ReviewSelectionOptions(
            mode: VocabularyReviewMode.byStatus,
            status: VocabularyStatus.new_,
          ),
        );
      },
    );

    test(
      'byLanguage queue matches the full-scan selection, insertion order',
      () async {
        await seedMixed();
        await expectQueueMatchesFullScan(
          const ReviewSelectionOptions(
            mode: VocabularyReviewMode.byLanguage,
            language: 'en',
          ),
        );
      },
    );

    test('all queue is the whole table in insertion order', () async {
      await seedMixed();
      await expectQueueMatchesFullScan(
        const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
      );
    });

    test('due start fetches via listDue, not the full table', () async {
      await seedMixed();
      final dao = countingDb.itemDao
        ..listAllCalls = 0
        ..listDueCalls = 0
        ..listByStatusCalls = 0
        ..listByLanguageCalls = 0;
      final session = countingContainer.read(
        vocabularyReviewSessionProvider.notifier,
      );
      await session.start(
        const ReviewSelectionOptions(mode: VocabularyReviewMode.due),
        now: now,
      );
      expect(dao.listDueCalls, 1);
      expect(dao.listAllCalls, 0);
      expect(dao.listByStatusCalls, 0);
      expect(dao.listByLanguageCalls, 0);
    });

    test(
      'byStatus start fetches via listByStatus, not the full table',
      () async {
        await seedMixed();
        final dao = countingDb.itemDao
          ..listAllCalls = 0
          ..listDueCalls = 0
          ..listByStatusCalls = 0
          ..listByLanguageCalls = 0;
        final session = countingContainer.read(
          vocabularyReviewSessionProvider.notifier,
        );
        await session.start(
          const ReviewSelectionOptions(
            mode: VocabularyReviewMode.byStatus,
            status: VocabularyStatus.learning,
          ),
          now: now,
        );
        expect(dao.listByStatusCalls, 1);
        expect(dao.listAllCalls, 0);
        expect(dao.listDueCalls, 0);
        expect(dao.listByLanguageCalls, 0);
      },
    );

    test(
      'byLanguage start fetches via listByLanguage, not the full table',
      () async {
        await seedMixed();
        final dao = countingDb.itemDao
          ..listAllCalls = 0
          ..listDueCalls = 0
          ..listByStatusCalls = 0
          ..listByLanguageCalls = 0;
        final session = countingContainer.read(
          vocabularyReviewSessionProvider.notifier,
        );
        await session.start(
          const ReviewSelectionOptions(
            mode: VocabularyReviewMode.byLanguage,
            language: 'ja',
          ),
          now: now,
        );
        expect(dao.listByLanguageCalls, 1);
        expect(dao.listAllCalls, 0);
        expect(dao.listDueCalls, 0);
        expect(dao.listByStatusCalls, 0);
      },
    );

    test('random and all still select from the full table', () async {
      await seedMixed();
      final dao = countingDb.itemDao
        ..listAllCalls = 0
        ..listDueCalls = 0
        ..listByStatusCalls = 0
        ..listByLanguageCalls = 0;
      final session = countingContainer.read(
        vocabularyReviewSessionProvider.notifier,
      );
      await session.start(
        const ReviewSelectionOptions(mode: VocabularyReviewMode.random),
        now: now,
      );
      final state = countingContainer.read(vocabularyReviewSessionProvider);
      expect(state.queue, hasLength(8));
      expect(dao.listAllCalls, 1);
      expect(dao.listDueCalls, 0);
      expect(dao.listByStatusCalls, 0);
      expect(dao.listByLanguageCalls, 0);
    });
  });

  group('session start bulk context load (issue #827 B2)', () {
    late _CountingContextDb countingDb;
    late ProviderContainer countingContainer;

    setUp(() {
      countingDb = _CountingContextDb(NativeDatabase.memory());
      countingContainer = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(countingDb)],
      );
    });

    tearDown(() async {
      countingContainer.dispose();
      await countingDb.close();
    });

    test(
      'loads all contexts in one bulk query, zero per-item queries',
      () async {
        final repo = VocabularyRepository(countingDb);
        for (var i = 0; i < 4; i++) {
          await repo.addWithContext(
            word: 'word$i',
            language: 'en',
            targetLanguage: 'zh',
            text: 'Context for word$i',
            sourceType: VocabularySourceType.video,
            sourceId: 'v1',
            mediaLocator: MediaLocator(start: i * 1000, duration: 2000),
            now: DateTime.utc(2020, 1, 1),
          );
        }

        final session = countingContainer.read(
          vocabularyReviewSessionProvider.notifier,
        );
        final started = await session.start(
          const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
          now: DateTime.utc(2030, 1, 1),
        );

        expect(started, isTrue);
        expect(countingDb.contextDao.byItemIdsCalls, 1);
        expect(countingDb.contextDao.byItemIdCalls, 0);
        final state = countingContainer.read(vocabularyReviewSessionProvider);
        expect(state.contextsByItemId.keys, hasLength(4));
        for (final item in state.queue) {
          expect(state.contextsFor(item.id), hasLength(1));
        }
      },
    );

    test('sorts each item contexts by createdAt ascending', () async {
      final repo = VocabularyRepository(countingDb);
      final first = await repo.addWithContext(
        word: 'word0',
        language: 'en',
        targetLanguage: 'zh',
        text: 'later context',
        sourceType: VocabularySourceType.video,
        sourceId: 'v1',
        mediaLocator: const MediaLocator(start: 0, duration: 2000),
        now: DateTime.utc(2020, 1, 5),
      );
      final second = await repo.addWithContext(
        word: 'word0',
        language: 'en',
        targetLanguage: 'zh',
        text: 'earlier context',
        sourceType: VocabularySourceType.video,
        sourceId: 'v2',
        mediaLocator: const MediaLocator(start: 5000, duration: 2000),
        now: DateTime.utc(2020, 1, 1),
      );
      expect(second.item.id, first.item.id);

      final session = countingContainer.read(
        vocabularyReviewSessionProvider.notifier,
      );
      await session.start(
        const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
        now: DateTime.utc(2030, 1, 1),
      );

      final state = countingContainer.read(vocabularyReviewSessionProvider);
      final contexts = state.contextsFor(first.item.id);
      expect(contexts.map((c) => c.text), ['earlier context', 'later context']);
    });
  });
}

class _CountingContextDao extends VocabularyContextDao {
  _CountingContextDao(super.db);

  int byItemIdCalls = 0;
  int byItemIdsCalls = 0;

  @override
  Future<List<VocabularyContextRow>> getByItemId(String vocabularyItemId) {
    byItemIdCalls++;
    return super.getByItemId(vocabularyItemId);
  }

  @override
  Future<List<VocabularyContextRow>> getByItemIds(Iterable<String> itemIds) {
    byItemIdsCalls++;
    return super.getByItemIds(itemIds);
  }
}

class _CountingContextDb extends AppDatabase {
  _CountingContextDb(QueryExecutor executor) : super(executor: executor);

  late final _CountingContextDao contextDao = _CountingContextDao(this);

  @override
  VocabularyContextDao get vocabularyContextDao => contextDao;
}

class _CountingItemDao extends VocabularyItemDao {
  _CountingItemDao(super.db);

  int listAllCalls = 0;
  int listDueCalls = 0;
  int listByStatusCalls = 0;
  int listByLanguageCalls = 0;

  @override
  Future<List<VocabularyItemRow>> listAll() {
    listAllCalls++;
    return super.listAll();
  }

  @override
  Future<List<VocabularyItemRow>> listDue(DateTime now) {
    listDueCalls++;
    return super.listDue(now);
  }

  @override
  Future<List<VocabularyItemRow>> listByStatus(String statusWire) {
    listByStatusCalls++;
    return super.listByStatus(statusWire);
  }

  @override
  Future<List<VocabularyItemRow>> listByLanguage(String language) {
    listByLanguageCalls++;
    return super.listByLanguage(language);
  }
}

class _CountingItemDb extends AppDatabase {
  _CountingItemDb(QueryExecutor executor) : super(executor: executor);

  late final _CountingItemDao itemDao = _CountingItemDao(this);

  @override
  VocabularyItemDao get vocabularyItemDao => itemDao;
}
