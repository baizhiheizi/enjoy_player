import 'dart:convert';

import 'package:azure_speech/azure_speech.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_ipa.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_word_ipa_layer.dart';

CraftEntryModel _entry({
  String? alignmentJson,
  String? lastAssessmentJson,
  CraftVariant activeVariant = CraftVariant.natural,
}) => CraftEntryModel(
  id: 'entry-ipa',
  inputKind: CraftInputKind.text,
  inputMode: CraftInputMode.nativeOrMixed,
  sourceText: '去喝杯咖啡吧',
  targetLanguage: 'en-US',
  naturalText: 'Grab a coffee.',
  conciseText: 'Coffee?',
  formalText: 'Shall we have coffee?',
  activeVariant: activeVariant,
  alignmentJson: alignmentJson,
  lastAssessmentJson: lastAssessmentJson,
  lastAssessmentVariant: lastAssessmentJson != null ? activeVariant : null,
  createdAt: DateTime.utc(2026, 12, 11, 9),
  updatedAt: DateTime.utc(2026, 12, 11, 9),
);

void main() {
  test('derives IPA from alignmentJson phones on natural variant', () {
    final alignmentJson = jsonEncode([
      {
        'word': 'Grab',
        'startMs': 0,
        'endMs': 250,
        'phones': ['ɡ', 'r', 'æ', 'b'],
      },
      {
        'word': 'a',
        'startMs': 250,
        'endMs': 300,
        'phones': ['ə'],
      },
      {
        'word': 'coffee',
        'startMs': 300,
        'endMs': 700,
        'phones': ['k', 'ɒ', 'f', 'i'],
      },
    ]);
    final words = craftAlignedWordsForEntry(
      _entry(alignmentJson: alignmentJson),
      null,
    );
    expect(words, isNotNull);
    expect(transcriptWordsHavePhones(words), isTrue);
    expect(words!.first.text, 'Grab');
    expect(words.last.text, 'coffee.');
    expect(words.first.phones!.map((p) => p.phone), ['ɡ', 'r', 'æ', 'b']);
  });

  test('ignores stale alignmentJson that diverges from activeText', () {
    final staleAlignmentJson = jsonEncode([
      {
        'word': 'Old',
        'startMs': 0,
        'endMs': 200,
        'phones': ['oʊ', 'l', 'd'],
      },
      {
        'word': 'phrase',
        'startMs': 200,
        'endMs': 600,
        'phones': ['f', 'r', 'eɪ', 'z'],
      },
    ]);
    expect(
      craftAlignedWordsForEntry(
        _entry(alignmentJson: staleAlignmentJson),
        null,
      ),
      isNull,
    );
  });

  test('attaches assessment phonemes positionally for duplicate words', () {
    final assessmentJson = jsonEncode({
      'NBest': [
        {
          'PronunciationAssessment': {
            'PronScore': 88,
            'AccuracyScore': 88,
            'CompletenessScore': 100,
            'FluencyScore': 90,
          },
          'Words': [
            {
              'Word': 'I',
              'PronunciationAssessment': {
                'AccuracyScore': 95,
                'ErrorType': 'None',
              },
            },
            {
              'Word': 'had',
              'PronunciationAssessment': {
                'AccuracyScore': 95,
                'ErrorType': 'None',
              },
              'Phonemes': [
                {
                  'Phoneme': 'h',
                  'PronunciationAssessment': {'AccuracyScore': 95},
                },
                {
                  'Phoneme': 'æ',
                  'PronunciationAssessment': {'AccuracyScore': 95},
                },
                {
                  'Phoneme': 'd',
                  'PronunciationAssessment': {'AccuracyScore': 95},
                },
              ],
            },
            {
              'Word': 'had',
              'PronunciationAssessment': {
                'AccuracyScore': 50,
                'ErrorType': 'Mispronunciation',
              },
              'Phonemes': [
                {
                  'Phoneme': 'h',
                  'PronunciationAssessment': {'AccuracyScore': 90},
                },
                {
                  'Phoneme': 'ə',
                  'PronunciationAssessment': {'AccuracyScore': 40},
                },
                {
                  'Phoneme': 'd',
                  'PronunciationAssessment': {'AccuracyScore': 45},
                },
              ],
            },
          ],
        },
      ],
    });
    final dupEntry = CraftEntryModel(
      id: 'entry-dup',
      inputKind: CraftInputKind.text,
      inputMode: CraftInputMode.nativeOrMixed,
      sourceText: 'dup',
      targetLanguage: 'en-US',
      naturalText: 'I had had',
      conciseText: '',
      formalText: '',
      lastAssessmentJson: assessmentJson,
      lastAssessmentVariant: CraftVariant.natural,
      createdAt: DateTime.utc(2026, 12, 11, 9),
      updatedAt: DateTime.utc(2026, 12, 11, 9),
    );
    final feedback = craftStoredMiniEchoFeedback(dupEntry);
    final words = craftAlignedWordsForEntry(dupEntry, feedback);
    expect(words, isNotNull);
    expect(words![1].phones!.map((p) => p.phone), ['h', 'æ', 'd']);
    expect(words[2].phones!.map((p) => p.phone), ['h', 'ə', 'd']);
  });

  test(
    'falls back to Azure assessment phonemes when alignment lacks phones',
    () {
      final assessmentJson = jsonEncode({
        'NBest': [
          {
            'PronunciationAssessment': {
              'PronScore': 92,
              'AccuracyScore': 94,
              'CompletenessScore': 100,
              'FluencyScore': 90,
            },
            'Words': [
              {
                'Word': 'Coffee',
                'PronunciationAssessment': {
                  'AccuracyScore': 94,
                  'ErrorType': 'None',
                },
                'Phonemes': [
                  {
                    'Phoneme': 'k',
                    'PronunciationAssessment': {'AccuracyScore': 95},
                  },
                  {
                    'Phoneme': 'ɒ',
                    'PronunciationAssessment': {'AccuracyScore': 90},
                  },
                  {
                    'Phoneme': 'f',
                    'PronunciationAssessment': {'AccuracyScore': 96},
                  },
                  {
                    'Phoneme': 'i',
                    'PronunciationAssessment': {'AccuracyScore': 93},
                  },
                ],
              },
            ],
          },
        ],
      });
      final entry = _entry(
        activeVariant: CraftVariant.concise,
        lastAssessmentJson: assessmentJson,
      );
      final feedback = craftStoredMiniEchoFeedback(entry);
      final words = craftAlignedWordsForEntry(entry, feedback);
      expect(words, isNotNull);
      expect(transcriptWordsHavePhones(words), isTrue);
      expect(words!.single.phones!.map((p) => p.phone), ['k', 'ɒ', 'f', 'i']);
    },
  );

  test('returns null when neither alignment nor assessment carries phones', () {
    final alignmentWithoutPhones = jsonEncode([
      {'word': 'Grab', 'startMs': 0, 'endMs': 250},
    ]);
    expect(
      craftAlignedWordsForEntry(
        _entry(alignmentJson: alignmentWithoutPhones),
        null,
      ),
      isNull,
    );
  });

  test('skips Azure Insertion rows without stranding reference matching', () {
    final words = [
      _azureWord('I', accuracy: 95, errorType: 'None'),
      for (var k = 0; k < 5; k++)
        _azureWord(
          k == 0 ? 'had' : 'um$k',
          accuracy: 0,
          errorType: 'Insertion',
        ),
      _azureWord('had', accuracy: 42, errorType: 'Mispronunciation'),
      _azureWord('coffee', accuracy: 92, errorType: 'None'),
    ];

    final indices = matchAzureAssessmentWordIndices(const [
      'I',
      'had',
      'coffee',
    ], words);
    expect(indices, [0, 6, 7]);
  });

  test(
    'segments unsegmented Japanese sentence along Azure word boundaries',
    () {
      final words = [
        _azureWord('今日', accuracy: 95, errorType: 'None'),
        _azureWord('は', accuracy: 95, errorType: 'None'),
        _azureWord('いい', accuracy: 95, errorType: 'None'),
        _azureWord('天気', accuracy: 45, errorType: 'Mispronunciation'),
        _azureWord('です', accuracy: 95, errorType: 'None'),
      ];

      final wrapSpans = segmentCraftSurfaceForAzure(
        '今日はいい天気です。',
        words,
        forIpaWrap: true,
      );
      expect(wrapSpans.map((s) => s.text).toList(), [
        '今日',
        'は',
        'いい',
        '天気',
        'です。',
      ]);
      expect(wrapSpans.map((s) => s.azureWordIndex).toList(), [0, 1, 2, 3, 4]);

      final richSpans = segmentCraftSurfaceForAzure(
        '今日はいい天気です。',
        words,
        forIpaWrap: false,
      );
      expect(richSpans.map((s) => s.text).join(), '今日はいい天気です。');
      final tenki = richSpans.firstWhere((s) => s.text == '天気');
      expect(tenki.azureWordIndex, 3);
    },
  );

  group('derivation memos', () {
    test('aligned words are identical for repeated same-input calls', () {
      final alignmentJson = jsonEncode([
        {
          'word': 'Grab',
          'startMs': 0,
          'endMs': 250,
          'phones': ['ɡ', 'r', 'æ', 'b'],
        },
        {
          'word': 'a',
          'startMs': 250,
          'endMs': 300,
          'phones': ['ə'],
        },
        {
          'word': 'coffee',
          'startMs': 300,
          'endMs': 700,
          'phones': ['k', 'ɒ', 'f', 'i'],
        },
      ]);
      final entry = _entry(alignmentJson: alignmentJson);
      final first = craftAlignedWordsForEntry(entry, null);
      final second = craftAlignedWordsForEntry(entry, null);
      expect(first, isNotNull);
      expect(identical(first, second), isTrue);
    });

    test('changed alignmentJson re-derives instead of serving the memo', () {
      final before = jsonEncode([
        {
          'word': 'Grab',
          'startMs': 0,
          'endMs': 250,
          'phones': ['ɡ', 'r', 'æ', 'b'],
        },
        {
          'word': 'a',
          'startMs': 250,
          'endMs': 300,
          'phones': ['ə'],
        },
        {
          'word': 'coffee',
          'startMs': 300,
          'endMs': 700,
          'phones': ['k', 'ɒ', 'f', 'i'],
        },
      ]);
      final after = jsonEncode([
        {
          'word': 'Grab',
          'startMs': 0,
          'endMs': 250,
          'phones': ['ɡ', 'r'],
        },
        {
          'word': 'a',
          'startMs': 250,
          'endMs': 300,
          'phones': ['ə'],
        },
        {
          'word': 'coffee',
          'startMs': 300,
          'endMs': 700,
          'phones': ['k', 'ɒ', 'f', 'i'],
        },
      ]);
      final first = craftAlignedWordsForEntry(
        _entry(alignmentJson: before),
        null,
      );
      final second = craftAlignedWordsForEntry(
        _entry(alignmentJson: after),
        null,
      );
      expect(identical(first, second), isFalse);
      expect(second!.first.phones!.map((p) => p.phone), ['ɡ', 'r']);
    });

    test('match indices are identical for the same azure list instance', () {
      final words = [
        _azureWord('I', accuracy: 95, errorType: 'None'),
        _azureWord('had', accuracy: 42, errorType: 'Mispronunciation'),
      ];
      final first = matchAzureAssessmentWordIndices(['I', 'had'], words);
      final second = matchAzureAssessmentWordIndices(['I', 'had'], words);
      expect(identical(first, second), isTrue);
      expect(first, [0, 1]);
    });

    test('an equal but distinct azure list misses yet derives equally', () {
      List<AzureWordAssessment> buildWords() => [
        _azureWord('I', accuracy: 95, errorType: 'None'),
        _azureWord('had', accuracy: 42, errorType: 'Mispronunciation'),
      ];
      final first = matchAzureAssessmentWordIndices(['I', 'had'], buildWords());
      final second = matchAzureAssessmentWordIndices([
        'I',
        'had',
      ], buildWords());
      expect(identical(first, second), isFalse);
      expect(second, equals(first));
    });

    test('segments are identical for repeated same-input calls', () {
      final words = [
        _azureWord('今日', accuracy: 95, errorType: 'None'),
        _azureWord('です', accuracy: 95, errorType: 'None'),
      ];
      final first = segmentCraftSurfaceForAzure(
        '今日です',
        words,
        forIpaWrap: true,
      );
      final second = segmentCraftSurfaceForAzure(
        '今日です',
        words,
        forIpaWrap: true,
      );
      expect(identical(first, second), isTrue);
    });
  });
}

AzureWordAssessment _azureWord(
  String word, {
  required double accuracy,
  required String errorType,
}) => AzureWordAssessment.fromJson({
  'Word': word,
  'PronunciationAssessment': {
    'AccuracyScore': accuracy,
    'ErrorType': errorType,
  },
});
