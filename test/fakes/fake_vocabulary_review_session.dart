import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_review_practice.dart';

/// Stub [VocabularyReviewSession] seeded with an initial review state.
class FakeVocabularyReviewSession extends VocabularyReviewSession {
  FakeVocabularyReviewSession({ReviewSessionState? initial})
    : _seed = initial ?? const ReviewSessionState(queue: []);

  final ReviewSessionState _seed;
  int _clearPracticeCalls = 0;

  int clearPracticeCalls() => _clearPracticeCalls;

  @override
  ReviewSessionState build() => _seed;

  void setState(ReviewSessionState next) {
    state = next;
  }

  @override
  Future<void> clearPractice() async {
    _clearPracticeCalls++;
    final current = state;
    if (current.practicePhase == ReviewPracticePhase.none) return;
    state = current.copyWith(
      practicePhase: ReviewPracticePhase.none,
      clearMediaError: true,
    );
  }
}
