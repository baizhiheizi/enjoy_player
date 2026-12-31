/// Value objects for an active Vocabulary review run.
library;

import 'package:flutter/foundation.dart' show listEquals, mapEquals;

import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_review_practice.dart';

/// One step in the session navigation history (for ← previous).
final class ReviewHistoryEntry {
  const ReviewHistoryEntry({required this.itemId, required this.wasRated});

  final String itemId;
  final bool wasRated;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReviewHistoryEntry &&
          other.itemId == itemId &&
          other.wasRated == wasRated;

  @override
  int get hashCode => Object.hash(itemId, wasRated);
}

bool _contextsMapEquals(
  Map<String, List<VocabularyContext>> a,
  Map<String, List<VocabularyContext>> b,
) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    final other = b[entry.key];
    if (other == null || !listEquals(entry.value, other)) return false;
  }
  return true;
}

const Object _unset = Object();

/// Mutable UI state for an active review run.
final class ReviewSessionState {
  const ReviewSessionState({
    required this.queue,
    this.index = 0,
    this.flipped = false,
    this.ratingInFlight = false,
    this.lookupRequests = const {},
    this.mediaError,
    this.ratedStack = const [],
    this.history = const [],
    this.completed = false,
    this.contextsByItemId = const {},
    this.activeContextIndexByItemId = const {},
    this.practicePhase = ReviewPracticePhase.none,
  });

  final List<VocabularyItem> queue;
  final int index;
  final bool flipped;
  final bool ratingInFlight;
  final Map<({bool dictionary, String id}), String?> lookupRequests;

  ({bool dictionary, String id})? get _dictionaryKey {
    final id = currentItem?.id;
    return id == null ? null : (dictionary: true, id: id);
  }

  ({bool dictionary, String id})? get _contextualKey {
    final id = currentPrimaryContext?.id;
    return id == null ? null : (dictionary: false, id: id);
  }

  bool _isFetching(Object? key) =>
      lookupRequests.containsKey(key) && lookupRequests[key] == null;

  bool get dictionaryFetchInFlight => _isFetching(_dictionaryKey);
  bool get contextualFetchInFlight => _isFetching(_contextualKey);
  String? get dictionaryError => lookupRequests[_dictionaryKey];
  String? get contextualError => lookupRequests[_contextualKey];

  final String? mediaError;
  final List<String> ratedStack;
  final List<ReviewHistoryEntry> history;
  final bool completed;
  final Map<String, List<VocabularyContext>> contextsByItemId;
  final Map<String, int> activeContextIndexByItemId;
  final ReviewPracticePhase practicePhase;

  bool get hasActiveSession => queue.isNotEmpty;

  bool get canUndo => ratedStack.isNotEmpty && !ratingInFlight;

  ReviewPracticeMode get practiceMode => practicePhase.asMode;

  bool get practiceSheetOpen => practicePhase.overlayOpen;

  /// True while clip practice is open (suppress mini-bar).
  bool get practiceOwnsVideoStage => practicePhase.isClip;

  bool get clipPlayInFlight => practicePhase == ReviewPracticePhase.clipOpening;

  bool get claimsVideoSurface => practicePhase.claimsVideoSurface;

  VocabularyItem? get currentItem {
    if (completed || index < 0 || index >= queue.length) return null;
    return queue[index];
  }

  /// Active context for the current card (earliest by default; pager may change).
  VocabularyContext? get currentPrimaryContext {
    final item = currentItem;
    if (item == null) return null;
    return primaryContextFor(item.id);
  }

  List<VocabularyContext> contextsFor(String itemId) =>
      contextsByItemId[itemId] ?? const [];

  int activeContextIndexFor(String itemId) {
    final list = contextsFor(itemId);
    if (list.isEmpty) return 0;
    final raw = activeContextIndexByItemId[itemId] ?? 0;
    if (raw < 0) return 0;
    if (raw >= list.length) return list.length - 1;
    return raw;
  }

  int get currentContextsCount {
    final item = currentItem;
    if (item == null) return 0;
    return contextsFor(item.id).length;
  }

  int get currentActiveContextIndex {
    final item = currentItem;
    if (item == null) return 0;
    return activeContextIndexFor(item.id);
  }

  int get total => queue.length;

  int get displayCurrent => completed ? total : (index + 1).clamp(1, total);

  /// Cards left after the current one (0 when complete or on the last card).
  int get remaining => completed ? 0 : (total - displayCurrent).clamp(0, total);

  VocabularyContext? primaryContextFor(String itemId) {
    final list = contextsFor(itemId);
    if (list.isEmpty) return null;
    return list[activeContextIndexFor(itemId)];
  }

  ReviewSessionState copyWith({
    List<VocabularyItem>? queue,
    int? index,
    bool? flipped,
    bool? ratingInFlight,
    Map<({bool dictionary, String id}), String?>? lookupRequests,
    Object? mediaError = _unset,
    bool clearMediaError = false,
    List<String>? ratedStack,
    List<ReviewHistoryEntry>? history,
    bool? completed,
    Map<String, List<VocabularyContext>>? contextsByItemId,
    Map<String, int>? activeContextIndexByItemId,
    ReviewPracticePhase? practicePhase,
  }) {
    return ReviewSessionState(
      queue: queue ?? this.queue,
      index: index ?? this.index,
      flipped: flipped ?? this.flipped,
      ratingInFlight: ratingInFlight ?? this.ratingInFlight,
      lookupRequests: lookupRequests ?? this.lookupRequests,
      mediaError: clearMediaError
          ? null
          : identical(mediaError, _unset)
          ? this.mediaError
          : mediaError as String?,
      ratedStack: ratedStack ?? this.ratedStack,
      history: history ?? this.history,
      completed: completed ?? this.completed,
      contextsByItemId: contextsByItemId ?? this.contextsByItemId,
      activeContextIndexByItemId:
          activeContextIndexByItemId ?? this.activeContextIndexByItemId,
      practicePhase: practicePhase ?? this.practicePhase,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReviewSessionState &&
          listEquals(other.queue, queue) &&
          other.index == index &&
          other.flipped == flipped &&
          other.ratingInFlight == ratingInFlight &&
          mapEquals(other.lookupRequests, lookupRequests) &&
          other.mediaError == mediaError &&
          listEquals(other.ratedStack, ratedStack) &&
          listEquals(other.history, history) &&
          other.completed == completed &&
          _contextsMapEquals(other.contextsByItemId, contextsByItemId) &&
          mapEquals(
            other.activeContextIndexByItemId,
            activeContextIndexByItemId,
          ) &&
          other.practicePhase == practicePhase;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(queue),
    index,
    flipped,
    ratingInFlight,
    Object.hashAllUnordered(
      lookupRequests.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    mediaError,
    Object.hashAll(ratedStack),
    Object.hashAll(history),
    completed,
    Object.hashAllUnordered(
      contextsByItemId.entries.map(
        (e) => Object.hash(e.key, Object.hashAll(e.value)),
      ),
    ),
    Object.hashAllUnordered(
      activeContextIndexByItemId.entries.map(
        (e) => Object.hash(e.key, e.value),
      ),
    ),
    practicePhase,
  );
}
