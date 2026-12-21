part of 'vocabulary_review_session.dart';

/// Async lookups: dictionary + contextual translation.
mixin VocabularyReviewSessionFetches on VocabularyReviewSessionBase {
  Future<void> fetchDictionary() async {
    final item = state.currentItem;
    if (item == null ||
        state.dictionaryFetchInFlight ||
        state.practiceSheetOpen) {
      return;
    }
    final repo = ref.read(vocabularyRepositoryProvider);
    final cached = decodeDictionaryExplanation(item.explanation);
    final refreshEmpty = cached?.senses.isEmpty == true;
    await _runAiFetch(
      key: (dictionary: true, id: item.id),
      surface: 'Dictionary fetch',
      call: () => dictionaryAttempt(
        ref,
        LookupDictionaryParams(
          text: item.word,
          sourceLanguage: item.language,
          targetLanguage: item.targetLanguage,
        ),
        refreshEmpty: refreshEmpty,
      ).run(forceRefresh: refreshEmpty),
      encode: encodeDictionaryExplanation,
      persist: (json) =>
          repo.updateItemExplanation(itemId: item.id, explanation: json),
      onPersisted: (updated) {
        final index = state.queue.indexWhere((entry) => entry.id == item.id);
        if (index < 0) return state;
        return state.copyWith(queue: List.of(state.queue)..[index] = updated);
      },
    );
  }

  Future<void> fetchContextualTranslation() async {
    final item = state.currentItem;
    final ctx = state.currentPrimaryContext;
    if (item == null ||
        ctx == null ||
        state.contextualFetchInFlight ||
        state.practiceSheetOpen) {
      return;
    }
    final repo = ref.read(vocabularyRepositoryProvider);
    await _runAiFetch(
      key: (dictionary: false, id: ctx.id),
      surface: 'Contextual translation',
      call: () => contextualAttempt(
        ref,
        LookupContextualParams(
          text: ctx.text,
          sourceLanguage: item.language,
          targetLanguage: item.targetLanguage,
          context: item.word,
        ),
      ).run(),
      encode: encodeContextualExplanation,
      persist: (json) =>
          repo.updateContextExplanation(contextId: ctx.id, explanation: json),
      onPersisted: (updated) {
        final contexts = state.contextsFor(item.id);
        final index = contexts.indexWhere((entry) => entry.id == ctx.id);
        if (index < 0) return state;
        return state.copyWith(
          contextsByItemId: {
            ...state.contextsByItemId,
            item.id: List.of(contexts)..[index] = updated,
          },
        );
      },
    );
  }

  Future<void> _runAiFetch<T, P extends Object>({
    required ({bool dictionary, String id}) key,
    required String surface,
    required Future<T> Function() call,
    required String Function(T result) encode,
    required Future<P?> Function(String json) persist,
    required ReviewSessionState Function(P persisted) onPersisted,
  }) async {
    final run = _lookupRun;
    state = state.copyWith(
      lookupRequests: {...state.lookupRequests, key: null},
    );

    void finish({String? error, P? persisted}) {
      if (!ref.mounted || !identical(run, _lookupRun)) return;
      final requests = Map.of(state.lookupRequests);
      if (error == null) {
        requests.remove(key);
      } else {
        requests[key] = error;
      }
      final next = persisted == null ? state : onPersisted(persisted);
      state = next.copyWith(lookupRequests: requests);
    }

    await runAiCall<P?>(
      logLabel: 'VocabularyReviewSession',
      surface: surface,
      call: () async {
        final result = await call();
        if (!ref.mounted || !identical(run, _lookupRun)) return null;
        return persist(encode(result));
      },
      onSuccess: (persisted) => persisted == null
          ? finish(error: kVocabularyAiErrorPersistFailed)
          : finish(persisted: persisted),
      onCredits: (failure, st) {
        finish(error: kVocabularyAiErrorCredits);
        return null;
      },
      onGeneric: (e, st) {
        finish(error: kVocabularyAiErrorFetchFailed);
        return null;
      },
    );
  }
}
