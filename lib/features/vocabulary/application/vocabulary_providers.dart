/// Riverpod access to [VocabularyRepository] and derived vocabulary UI state.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_list_controller.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_due_preview.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_filters.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_stats.dart';

part 'vocabulary_providers.g.dart';

@Riverpod(keepAlive: true)
VocabularyRepository vocabularyRepository(Ref ref) {
  final db = ref.watch(appDatabaseProvider);
  return VocabularyRepository(db, enqueueSync: ref.read(syncEnqueueProvider));
}

/// Live list of all vocabulary items (updates after add/rate/delete).
@riverpod
Stream<List<VocabularyItem>> vocabularyItems(Ref ref) {
  return ref.watch(vocabularyRepositoryProvider).watchAll();
}

/// Live count of items currently due for review.
@riverpod
Stream<int> vocabularyDueCount(Ref ref) {
  return ref.watch(vocabularyRepositoryProvider).watchDueCount();
}

/// Aggregated stats for the Vocabulary stats strip.
@riverpod
VocabularyStats vocabularyStats(Ref ref) {
  final items = ref.watch(vocabularyItemsProvider).valueOrNull ?? const [];
  return computeVocabularyStats(items, now: DateTime.now());
}

/// Distinct, sorted languages across all items for the word-list filter
/// menu (issue #827 C2). Re-runs on every `vocabularyItemsProvider`
/// emission — each emission carries a fresh list — and the result is
/// cached between emissions, so word-list rebuilds that are unrelated to
/// the items (filter toggles, keystroke setStates) stop re-deriving it.
@riverpod
List<String> vocabularyListLanguages(Ref ref) {
  final items =
      ref.watch(vocabularyItemsProvider).valueOrNull ??
      const <VocabularyItem>[];
  return items.map((i) => i.language).toSet().toList()..sort();
}

/// [filterVocabularyItems] keyed on `(items, filters)` (issue #827 C2) —
/// the word list watches this instead of re-filtering inside `build` on
/// every rebuild. Re-runs when the items stream emits or the filters
/// change; cached otherwise.
@riverpod
List<VocabularyItem> vocabularyVisibleItems(Ref ref) {
  final items =
      ref.watch(vocabularyItemsProvider).valueOrNull ??
      const <VocabularyItem>[];
  return filterVocabularyItems(items, ref.watch(vocabularyListFiltersProvider));
}

/// Due count + preview words for the Review tab's due card — same
/// `isVocabularyItemDue` predicate and item order as the due-mode session
/// queue, cached between `vocabularyItemsProvider` emissions so rebuilds
/// unrelated to the items stop re-deriving the full due queue.
@riverpod
VocabularyDuePreview vocabularyDuePreview(Ref ref) {
  final items =
      ref.watch(vocabularyItemsProvider).valueOrNull ??
      const <VocabularyItem>[];
  return buildVocabularyDuePreview(items: items, now: DateTime.now());
}

final class _VocabularyContextKeyList {
  const _VocabularyContextKeyList(this.keys);

  final List<(String, int)> keys;

  @override
  bool operator ==(Object other) =>
      other is _VocabularyContextKeyList && listEquals(other.keys, keys);

  @override
  int get hashCode => Object.hashAll(keys);
}

/// Earliest saved context sentence per visible word (the word list's second
/// line).
///
/// One bulk read for the whole filtered list. The previous per-row family
/// provider issued one query per rendered row and re-queried every row that
/// scrolled back into view.
@riverpod
Future<Map<String, String>> vocabularyFirstContexts(Ref ref) async {
  final keyList = ref.watch(
    vocabularyItemsProvider.select(
      (asyncItems) => _VocabularyContextKeyList([
        for (final item in asyncItems.valueOrNull ?? const <VocabularyItem>[])
          (item.id, item.contextsCount),
      ]),
    ),
  );
  if (keyList.keys.isEmpty) return const {};
  return ref.watch(vocabularyRepositoryProvider).firstContextTextsForItems([
    for (final (id, _) in keyList.keys) id,
  ]);
}
