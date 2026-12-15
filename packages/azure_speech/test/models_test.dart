import 'dart:convert';

import 'package:azure_speech/azure_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('primaryNBest returns the first hypothesis', () {
    const json = '''
{
  "RecognitionStatus": "Success",
  "Offset": 0,
  "Duration": 10000000,
  "DisplayText": "Hello.",
  "NBest": [
    {
      "Confidence": 0.9,
      "Lexical": "hello",
      "ITN": "hello",
      "MaskedITN": "hello",
      "Display": "Hello.",
      "PronunciationAssessment": {
        "AccuracyScore": 90,
        "FluencyScore": 88,
        "CompletenessScore": 95,
        "PronScore": 91
      },
      "Words": []
    }
  ]
}''';
    final result = AzurePronunciationAssessmentResult.fromJson(
      jsonDecode(json) as Map<String, dynamic>,
    );

    expect(result.primaryNBest, same(result.nBest.first));
    expect(
      result.primaryScores,
      same(result.primaryNBest!.pronunciationAssessment),
    );
  });

  test('primaryNBest is null when nBest is empty', () {
    const json = '''
{
  "RecognitionStatus": "Success",
  "Offset": 0,
  "Duration": 0,
  "DisplayText": "",
  "NBest": []
}''';
    final result = AzurePronunciationAssessmentResult.fromJson(
      jsonDecode(json) as Map<String, dynamic>,
    );

    expect(result.nBest, isEmpty);
    expect(result.primaryNBest, isNull);
    expect(result.primaryScores, isNull);
  });

  test(
    'skips malformed non-map entries in syllables, phonemes, nBestPhonemes',
    () {
      final word = AzureWordAssessment.fromJson(<String, dynamic>{
        'Word': 'hello',
        'Offset': 0,
        'Duration': 1000,
        'PronunciationAssessment': {'AccuracyScore': 88, 'ErrorType': 'None'},
        'Syllables': [
          'not-a-map',
          42,
          {
            'Syllable': 'hel',
            'Offset': 0,
            'Duration': 500,
            'PronunciationAssessment': {'AccuracyScore': 90},
            'Phonemes': [
              null,
              {
                'Phoneme': 'h',
                'Offset': 0,
                'Duration': 200,
                'PronunciationAssessment': {'AccuracyScore': 95},
              },
            ],
          },
        ],
        'Phonemes': [
          'bad-phoneme',
          {
            'Phoneme': 'h',
            'Offset': 0,
            'Duration': 200,
            'PronunciationAssessment': {
              'AccuracyScore': 95,
              'NBestPhonemes': [
                'bad-nbest',
                {'Phoneme': 'h', 'Score': 95},
              ],
            },
          },
        ],
      });

      expect(word.syllables, hasLength(1));
      expect(word.syllables!.single.syllable, 'hel');
      expect(word.syllables!.single.phonemes, hasLength(1));
      expect(word.syllables!.single.phonemes!.single.phoneme, 'h');
      expect(word.phonemes, hasLength(1));
      expect(word.phonemes!.single.phoneme, 'h');
      expect(
        word.phonemes!.single.pronunciationAssessment.nBestPhonemes,
        hasLength(1),
      );
      expect(
        word
            .phonemes!
            .single
            .pronunciationAssessment
            .nBestPhonemes!
            .single
            .phoneme,
        'h',
      );
    },
  );

  test('non-list syllables/phonemes/nBestPhonemes decode as null', () {
    final word = AzureWordAssessment.fromJson(<String, dynamic>{
      'Word': 'hello',
      'Offset': 0,
      'Duration': 1000,
      'Syllables': 'unexpected-string',
      'Phonemes': {'Phoneme': 'h'},
    });
    final pron = AzurePhonemePronunciationAssessment.fromJson(<String, dynamic>{
      'AccuracyScore': 90,
      'NBestPhonemes': 123,
    });

    expect(word.syllables, isNull);
    expect(word.phonemes, isNull);
    expect(pron.nBestPhonemes, isNull);
  });
}
