@Tags(['perf'])
library;

import 'dart:convert';

import 'package:azure_speech/azure_speech.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_ipa.dart';

const int _kWarmupPasses = 30;
const int _kSamples = 100;
const int _kRounds = 3;
const int _kEntries = 40;
const int _kWordsPerEntry = 12;

const List<String> _kWords = [
  'keep',
  'practicing',
  'and',
  'the',
  'vowels',
  'will',
  'settle',
  'before',
  'the',
  'recording',
  'session',
  'starts',
];

({CraftEntryModel model, CraftMiniEchoFeedback? feedback}) _benchEntry(
  int index,
) {
  final words = [
    for (var w = 0; w < _kWordsPerEntry; w++) '${_kWords[w]}$index',
  ];
  final text = '${words.join(' ')}.';

  if (index.isEven) {
    final alignmentJson = jsonEncode([
      for (var w = 0; w < words.length; w++)
        {
          'word': words[w],
          'startMs': w * 200,
          'endMs': w * 200 + 150,
          'phones': ['p$w', 'ə', 't$w'],
        },
    ]);
    return (
      model: CraftEntryModel(
        id: 'ipa-bench-$index',
        inputKind: CraftInputKind.text,
        inputMode: CraftInputMode.nativeOrMixed,
        sourceText: 'source $index',
        targetLanguage: 'en-US',
        naturalText: text,
        conciseText: '',
        formalText: '',
        alignmentJson: alignmentJson,
        createdAt: DateTime.utc(2026, 12, 1, 9),
        updatedAt: DateTime.utc(2026, 12, 1, 9),
      ),
      feedback: null,
    );
  }

  final assessmentJson = jsonEncode({
    'NBest': [
      {
        'PronunciationAssessment': {
          'PronScore': 90,
          'AccuracyScore': 90,
          'CompletenessScore': 100,
          'FluencyScore': 90,
        },
        'Words': [
          for (final word in words)
            {
              'Word': word,
              'PronunciationAssessment': {
                'AccuracyScore': 90,
                'ErrorType': 'None',
              },
              'Phonemes': [
                for (var p = 0; p < 3; p++)
                  {
                    'Phoneme': 'p$p',
                    'PronunciationAssessment': {'AccuracyScore': 90},
                  },
              ],
            },
        ],
      },
    ],
  });
  final model = CraftEntryModel(
    id: 'ipa-bench-$index',
    inputKind: CraftInputKind.text,
    inputMode: CraftInputMode.nativeOrMixed,
    sourceText: 'source $index',
    targetLanguage: 'en-US',
    naturalText: text,
    conciseText: '',
    formalText: '',
    lastAssessmentJson: assessmentJson,
    lastAssessmentVariant: CraftVariant.natural,
    createdAt: DateTime.utc(2026, 12, 1, 9),
    updatedAt: DateTime.utc(2026, 12, 1, 9),
  );
  return (model: model, feedback: craftStoredMiniEchoFeedback(model));
}

void main() {
  test('craft IPA derivation per feed rebuild (local only)', () {
    final entries = [for (var i = 0; i < _kEntries; i++) _benchEntry(i)];

    var sink = 0;
    void pass() {
      for (final entry in entries) {
        final words = craftAlignedWordsForEntry(entry.model, entry.feedback);
        sink += words?.length ?? 0;
        if (words != null) {
          final azureWords =
              entry.feedback?.detail?.primaryNBest?.words ??
              const <AzureWordAssessment>[];
          final indices = matchAzureAssessmentWordIndices([
            for (final w in words) w.text,
          ], azureWords);
          sink += indices.whereType<int>().length;
        }
      }
    }

    final medians = <double>[];
    for (var round = 0; round < _kRounds; round++) {
      for (var i = 0; i < _kWarmupPasses; i++) {
        pass();
      }
      final samples = <double>[];
      for (var i = 0; i < _kSamples; i++) {
        final sw = Stopwatch()..start();
        pass();
        sw.stop();
        samples.add(sw.elapsedMicroseconds / 1000);
      }
      samples.sort();
      medians.add(samples[samples.length ~/ 2]);
    }

    // ignore: avoid_print
    print(
      'craft IPA derivation bench: '
      '${medians.map((m) => m.toStringAsFixed(3)).join("/")} ms/rebuild '
      '($_kEntries entries) sink=$sink',
    );
    expect(sink, greaterThan(0));
  }, skip: 'Local-only microbenchmark; run with --run-skipped.');
}
