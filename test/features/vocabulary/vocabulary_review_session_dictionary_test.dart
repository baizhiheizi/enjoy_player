import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/ai/application/ai_capability_providers.dart';
import 'package:enjoy_player/features/ai/domain/capabilities/dictionary_capability.dart';
import 'package:enjoy_player/features/ai/domain/models/dictionary_result.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_explanation_codec.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_session_selection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final class _FakeDictionary implements DictionaryCapability {
  const _FakeDictionary();

  @override
  Future<DictionaryResult> lookupDictionary({
    required String word,
    required String sourceLanguage,
    required String targetLanguage,
    bool? forceRefresh,
  }) async {
    return DictionaryResult(
      word: word,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      senses: const [DictionarySense(definition: 'test sense')],
    );
  }
}

/// Always rejected with the worker 402 envelope.
final class _CreditsExhaustedDictionary implements DictionaryCapability {
  const _CreditsExhaustedDictionary();

  @override
  Future<DictionaryResult> lookupDictionary({
    required String word,
    required String sourceLanguage,
    required String targetLanguage,
    bool? forceRefresh,
  }) async => throw const CreditsFailure('HTTP 402');
}

/// Deletes the saved row between the lookup and the persist.
final class _DeletingDictionary implements DictionaryCapability {
  const _DeletingDictionary(this.onLookup);

  final Future<void> Function() onLookup;

  @override
  Future<DictionaryResult> lookupDictionary({
    required String word,
    required String sourceLanguage,
    required String targetLanguage,
    bool? forceRefresh,
  }) async {
    await onLookup();
    return DictionaryResult(
      word: word,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      senses: const [DictionarySense(definition: 'test sense')],
    );
  }
}

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        dictionaryCapabilityProvider.overrideWithValue(const _FakeDictionary()),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('dictionary lookup status follows the word and review run', () async {
    final first = Completer<void>();
    final retry = Completer<void>();
    var requests = 0;
    final scoped = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        dictionaryCapabilityProvider.overrideWithValue(
          _DeletingDictionary(() async {
            await (requests++ == 0 ? first.future : retry.future);
            throw const CreditsFailure('HTTP 402');
          }),
        ),
      ],
    );
    addTearDown(scoped.dispose);
    final repo = VocabularyRepository(db);
    final items = [
      for (final word in ['hello', 'world'])
        (await repo.addWithContext(
          word: word,
          language: 'en',
          targetLanguage: 'zh',
          text: word,
          sourceType: VocabularySourceType.video,
          sourceId: 'v1',
          mediaLocator: const MediaLocator(start: 0, duration: 1000),
        )).item,
    ];
    final session = scoped.read(vocabularyReviewSessionProvider.notifier);
    ReviewSessionState current() =>
        scoped.read(vocabularyReviewSessionProvider);
    session.startWithQueue(items);
    final pending = session.fetchDictionary();
    expect(current().dictionaryFetchInFlight, isTrue);

    session.skip();
    expect(current().currentItem?.word, 'world');
    expect(current().dictionaryFetchInFlight, isFalse);
    first.complete();
    await pending;
    expect(current().dictionaryError, isNull);

    session.previous();
    expect(current().currentItem?.word, 'hello');
    expect(current().dictionaryError, 'credits');
    final stale = session.fetchDictionary();
    expect(current().dictionaryFetchInFlight, isTrue);
    session.clear();
    session.startWithQueue(items);
    retry.complete();
    await stale;
    expect(current().dictionaryFetchInFlight, isFalse);
    expect(current().dictionaryError, isNull);
  });

  test('fetchDictionary persists explanation without changing SRS', () async {
    final repo = VocabularyRepository(db);
    final added = await repo.addWithContext(
      word: 'hello',
      language: 'en',
      targetLanguage: 'zh',
      text: 'Hello world.',
      sourceType: VocabularySourceType.video,
      sourceId: 'v1',
      mediaLocator: const MediaLocator(start: 0, duration: 1000),
      now: DateTime.utc(2020, 1, 1),
    );

    final session = container.read(vocabularyReviewSessionProvider.notifier);
    await session.start(
      const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
      now: DateTime.utc(2030, 1, 1),
    );
    session.flip();
    await session.fetchDictionary();

    final state = container.read(vocabularyReviewSessionProvider);
    expect(state.dictionaryFetchInFlight, isFalse);
    expect(state.dictionaryError, isNull);
    final item = state.queue.single;
    expect(item.explanation, isNotNull);
    expect(
      decodeDictionaryExplanation(item.explanation)?.senses.single.definition,
      'test sense',
    );
    expect(item.status, added.item.status);
    expect(item.reviewsCount, added.item.reviewsCount);
    expect(item.easeFactor, added.item.easeFactor);
  });

  test(
    'credits rejection sets the credits error token, not fetch_failed',
    () async {
      final creditsContainer = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          dictionaryCapabilityProvider.overrideWithValue(
            const _CreditsExhaustedDictionary(),
          ),
        ],
      );
      addTearDown(creditsContainer.dispose);

      final repo = VocabularyRepository(db);
      await repo.addWithContext(
        word: 'hello',
        language: 'en',
        targetLanguage: 'zh',
        text: 'Hello world.',
        sourceType: VocabularySourceType.video,
        sourceId: 'v1',
        mediaLocator: const MediaLocator(start: 0, duration: 1000),
        now: DateTime.utc(2020, 1, 1),
      );

      final session = creditsContainer.read(
        vocabularyReviewSessionProvider.notifier,
      );
      await session.start(
        const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
        now: DateTime.utc(2030, 1, 1),
      );
      session.flip();
      await session.fetchDictionary();

      final state = creditsContainer.read(vocabularyReviewSessionProvider);
      expect(state.dictionaryError, 'credits');
      expect(state.dictionaryFetchInFlight, isFalse);
    },
  );

  test('persist returning null sets the persist_failed token', () async {
    final repo = VocabularyRepository(db);
    final added = await repo.addWithContext(
      word: 'hello',
      language: 'en',
      targetLanguage: 'zh',
      text: 'Hello world.',
      sourceType: VocabularySourceType.video,
      sourceId: 'v1',
      mediaLocator: const MediaLocator(start: 0, duration: 1000),
      now: DateTime.utc(2020, 1, 1),
    );

    final persistContainer = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        dictionaryCapabilityProvider.overrideWithValue(
          _DeletingDictionary(
            () => db.vocabularyItemDao.deleteById(added.item.id),
          ),
        ),
      ],
    );
    addTearDown(persistContainer.dispose);

    final session = persistContainer.read(
      vocabularyReviewSessionProvider.notifier,
    );
    await session.start(
      const ReviewSelectionOptions(mode: VocabularyReviewMode.all),
      now: DateTime.utc(2030, 1, 1),
    );
    session.flip();
    await session.fetchDictionary();

    final state = persistContainer.read(vocabularyReviewSessionProvider);
    expect(state.dictionaryError, 'persist_failed');
    expect(state.dictionaryFetchInFlight, isFalse);
  });
}
