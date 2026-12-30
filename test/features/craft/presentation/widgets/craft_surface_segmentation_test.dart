import 'package:azure_speech/azure_speech.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/craft/presentation/widgets/craft_surface_segmentation.dart';

AzureWordAssessment _azureWord(
  String word, {
  double accuracyScore = 90,
  String errorType = 'None',
}) {
  return AzureWordAssessment(
    word: word,
    offset: 0,
    duration: 1000,
    pronunciationAssessment: AzureWordPronunciationAssessment(
      accuracyScore: accuracyScore,
      errorType: errorType,
    ),
  );
}

void main() {
  group('normalizeCraftWord', () {
    test('lowercases ASCII and strips punctuation', () {
      expect(normalizeCraftWord('Hello, World!'), 'helloworld');
      expect(normalizeCraftWord('... --- '), '');
    });

    test(
      'preserves Unicode letters and numbers while stripping apostrophes',
      () {
        expect(normalizeCraftWord('Café-2026!'), 'café2026');
        expect(normalizeCraftWord("don't"), 'dont');
        expect(normalizeCraftWord('we’re'), 'were');
        expect(normalizeCraftWord('日本語。'), '日本語');
        expect(normalizeCraftWord('こんにちは！'), 'こんにちは');
      },
    );
  });

  group('matchAzureAssessmentWordIndices', () {
    test(
      'returns empty list for empty tokens and nulls for empty azureWords',
      () {
        expect(
          matchAzureAssessmentWordIndices([], [_azureWord('hello')]),
          isEmpty,
        );
        expect(matchAzureAssessmentWordIndices(['hello', 'world'], []), [
          null,
          null,
        ]);
      },
    );

    test(
      'matches sequentially, skips insertions, and preserves original indices',
      () {
        final azureWords = [
          _azureWord('hello'),
          _azureWord('uh', errorType: 'Insertion'),
          _azureWord('world'),
        ];

        expect(
          matchAzureAssessmentWordIndices([
            'Hello,',
            '...',
            'world!',
          ], azureWords),
          [0, null, 2],
        );
      },
    );

    test('uses lookahead window of at most 3 reference words', () {
      final withinWindow = [
        _azureWord('one'),
        _azureWord('two'),
        _azureWord('three'),
        _azureWord('target'),
      ];
      final outsideWindow = [
        _azureWord('one'),
        _azureWord('two'),
        _azureWord('three'),
        _azureWord('four'),
        _azureWord('target'),
      ];

      expect(matchAzureAssessmentWordIndices(['target'], withinWindow), [3]);
      expect(matchAzureAssessmentWordIndices(['target'], outsideWindow), [
        null,
      ]);
    });

    test('matches combined multi-word refs and picks worst accuracy index', () {
      final secondWorst = [
        _azureWord('can', accuracyScore: 95),
        _azureWord('not', accuracyScore: 52),
      ];
      final firstWorst = [
        _azureWord('can', accuracyScore: 41),
        _azureWord('not', accuracyScore: 88),
      ];
      final mismatch = [
        _azureWord('can', accuracyScore: 80),
        _azureWord('yes', accuracyScore: 50),
      ];

      expect(matchAzureAssessmentWordIndices(['cannot'], secondWorst), [1]);
      expect(matchAzureAssessmentWordIndices(['cannot'], firstWorst), [0]);
      expect(matchAzureAssessmentWordIndices(['cannot'], mismatch), [null]);
    });

    test('returns memoized result for identical azureWords list identity', () {
      final sharedWords = [_azureWord('alpha'), _azureWord('beta')];
      final separateWords = [_azureWord('alpha'), _azureWord('beta')];

      final first = matchAzureAssessmentWordIndices([
        'alpha',
        'beta',
      ], sharedWords);
      final second = matchAzureAssessmentWordIndices([
        'alpha',
        'beta',
      ], sharedWords);
      final third = matchAzureAssessmentWordIndices([
        'alpha',
        'beta',
      ], separateWords);

      expect(identical(first, second), isTrue);
      expect(identical(first, third), isFalse);
      expect(third, [0, 1]);
    });
  });

  group('segmentCraftSurfaceForAzure', () {
    test('handles empty and whitespace-only strings for both modes', () {
      final words = [_azureWord('hello')];

      expect(segmentCraftSurfaceForAzure('', words, forIpaWrap: true), isEmpty);
      expect(
        segmentCraftSurfaceForAzure('   \t  ', words, forIpaWrap: true),
        isEmpty,
      );
      expect(
        segmentCraftSurfaceForAzure('', words, forIpaWrap: false),
        isEmpty,
      );
      expect(segmentCraftSurfaceForAzure('   ', words, forIpaWrap: false), [
        (text: '   ', azureWordIndex: null),
      ]);
    });

    test(
      'segments whitespace tokens for IPA wrap and rich tokens otherwise',
      () {
        final words = [_azureWord('hello'), _azureWord('world')];

        expect(
          segmentCraftSurfaceForAzure('Hello, world!', words, forIpaWrap: true),
          [
            (text: 'Hello,', azureWordIndex: 0),
            (text: 'world!', azureWordIndex: 1),
          ],
        );
        expect(
          segmentCraftSurfaceForAzure(
            'Hello, world!',
            words,
            forIpaWrap: false,
          ),
          [
            (text: 'Hello', azureWordIndex: 0),
            (text: ',', azureWordIndex: null),
            (text: ' ', azureWordIndex: null),
            (text: 'world', azureWordIndex: 1),
            (text: '!', azureWordIndex: null),
          ],
        );
      },
    );

    test('returns null indices when refWords is empty or only insertions', () {
      final onlyInsertions = [_azureWord('um', errorType: 'Insertion')];

      expect(
        segmentCraftSurfaceForAzure(
          'One two',
          onlyInsertions,
          forIpaWrap: true,
        ),
        [
          (text: 'One', azureWordIndex: null),
          (text: 'two', azureWordIndex: null),
        ],
      );
    });

    test(
      'sub-segments unsegmented CJK and kana runs with trailing unmatched slice',
      () {
        final azureWords = [
          _azureWord('今日'),
          _azureWord('あ', errorType: 'Insertion'),
          _azureWord('は'),
          _azureWord('いい'),
        ];

        expect(
          segmentCraftSurfaceForAzure(
            '今日はいい天気ですね',
            azureWords,
            forIpaWrap: false,
          ),
          [
            (text: '今日', azureWordIndex: 0),
            (text: 'は', azureWordIndex: 2),
            (text: 'いい', azureWordIndex: 3),
            (text: '天気ですね', azureWordIndex: null),
          ],
        );
      },
    );

    test('uses combined multi-word fallback when direct match fails', () {
      final azureWords = [
        _azureWord('want', accuracyScore: 92),
        _azureWord('to', accuracyScore: 48),
      ];

      expect(
        segmentCraftSurfaceForAzure('wantto', azureWords, forIpaWrap: false),
        [(text: 'wantto', azureWordIndex: 1)],
      );
    });

    test(
      'memoizes segmentation per (forIpaWrap, text) and word list identity',
      () {
        final words = [_azureWord('good'), _azureWord('morning')];

        final first = segmentCraftSurfaceForAzure(
          'Good morning',
          words,
          forIpaWrap: false,
        );
        final second = segmentCraftSurfaceForAzure(
          'Good morning',
          words,
          forIpaWrap: false,
        );
        final wrapped = segmentCraftSurfaceForAzure(
          'Good morning',
          words,
          forIpaWrap: true,
        );

        expect(identical(first, second), isTrue);
        expect(identical(first, wrapped), isFalse);
      },
    );
  });
}
