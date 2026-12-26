import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ui state tracks in-flight and failed line indexes', () {
    const a = AutoTranslateUiState(
      status: AutoTranslateStatus.active,
      inFlightIndexes: {1},
      failedLineIndexes: {3},
    );
    expect(a.isActive, isTrue);
    expect(a.isLineInFlight(1), isTrue);
    expect(a.isLineInFlight(2), isFalse);
    expect(a.isLineFailed(3), isTrue);
    expect(a.isLineFailed(1), isFalse);

    const b = AutoTranslateUiState(
      status: AutoTranslateStatus.active,
      inFlightIndexes: {1},
      failedLineIndexes: {3},
    );
    expect(a, b);
  });

  test('concurrency and attempt constants stay small', () {
    expect(kAutoTranslateMaxConcurrency, 2);
    expect(kAutoTranslateMaxLineAttempts, 2);
  });

  test('orderPendingLineIndexes prefers lines near anchor', () {
    final ordered = orderPendingLineIndexes(
      anchorIndex: 100,
      pending: [0, 5, 98, 101, 200],
    );
    expect(ordered.first, 101);
    expect(ordered[1], 98);
    expect(ordered.last, 200);
  });
}
