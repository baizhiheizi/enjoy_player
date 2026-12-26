import 'package:enjoy_player/features/asr/domain/asr_estimate.dart';
import 'package:enjoy_player/features/ai/domain/models/asr_long_form_constants.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('estimates short clips with non-zero ETA and credits', () {
    final estimate = estimateAsrCostAndEta(120);
    expect(estimate.isLongForm, isFalse);
    expect(estimate.estimatedSeconds, 30);
    expect(estimate.estimatedCredits, 2 * kEstimatedAsrCreditsPerMinute);
    expect(estimate.estimatedCredits, 1280);
  });

  test('clamps unknown zero-duration clips safely', () {
    final estimate = estimateAsrCostAndEta(0);
    expect(estimate.isLongForm, isFalse);
    expect(estimate.estimatedSeconds, greaterThan(0));
    expect(estimate.estimatedCredits, kEstimatedAsrCreditsPerMinute);
  });

  test('flags long-form clips at or above threshold', () {
    final estimate = estimateAsrCostAndEta(kLongFormMinDurationSeconds);
    expect(estimate.isLongForm, isTrue);
    expect(estimate.mediaMinutes, 15);
    expect(estimate.estimatedSeconds, 108);
    expect(estimate.estimatedCredits, 15 * kEstimatedAsrCreditsPerMinute);
  });
}
