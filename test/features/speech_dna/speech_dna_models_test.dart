import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/speech_dna/domain/speech_dna_models.dart';
import 'package:enjoy_player/features/speech_dna/domain/speech_dna_text_highlight.dart';

void main() {
  test('parses insufficient_sample overview and hides home entry', () {
    final overview = SpeechDnaOverview.fromJson({
      'status': 'insufficient_sample',
      'language': 'en-US',
      'currentSamples': 3,
      'requiredSamples': 10,
      'focus': null,
      'activeRound': null,
      'history': <Object?>[],
    });

    expect(overview.status, SpeechDnaStatus.insufficientSample);
    expect(overview.isReady, isFalse);
    expect(overview.shouldShowHomeEntry, isFalse);
    expect(overview.currentSamples, 3);
    expect(overview.requiredSamples, 10);
  });

  test(
    'shows home entry when activeRound exists even if status is insufficient',
    () {
      final overview = SpeechDnaOverview.fromJson({
        'status': 'insufficient_sample',
        'language': 'en-US',
        'activeRound': {
          'id': 'r-active',
          'targetPhoneme': 'θ',
          'status': 'in_progress',
        },
      });

      expect(overview.shouldShowHomeEntry, isTrue);
      expect(overview.activeRound?.id, 'r-active');
    },
  );

  test('preserves original drill index in toPatchJson', () {
    final round = SpeechDnaRound.fromJson({
      'id': 'r1',
      'targetPhoneme': 'θ',
      'status': 'in_progress',
      'baselineScore': 54,
      'retestScore': 72,
      'drillsJson': [
        {
          'index': 5,
          'sentence': 'Think through it.',
          'targetWords': ['Think'],
          'tip': 'Soft airflow.',
          'completed': true,
          'score': 80,
        },
        {
          'index': 9,
          'sentence': 'Three thin paths.',
          'targetWords': ['Three'],
          'completed': false,
        },
      ],
    });

    expect(round.drills[0].index, 5);
    expect(round.drills[0].toPatchJson(), {
      'index': 5,
      'completed': true,
      'score': 80.0,
    });
    expect(round.drills[1].toPatchJson(), {'index': 9, 'completed': false});
    expect(round.effectiveDelta, 18.0);
  });

  test('parses ingest result', () {
    final result = SpeechDnaIngestResult.fromJson({
      'ingestedCount': 3,
      'language': 'en-US',
      'status': 'ready',
      'currentSamples': 11,
    });

    expect(result.ingestedCount, 3);
    expect(result.status, SpeechDnaStatus.ready);
    expect(result.currentSamples, 11);
  });

  test('splitHighlightedText marks whole-word matches case-insensitively', () {
    final segments = splitHighlightedText(
      'I think they thought about thinking.',
      ['think', 'thought'],
    );

    final highlighted = segments
        .where((segment) => segment.highlighted)
        .map((segment) => segment.text)
        .toList();
    expect(highlighted, ['think', 'thought']);
    expect(
      segments.map((segment) => segment.text).join(),
      'I think they thought about thinking.',
    );
  });
}
