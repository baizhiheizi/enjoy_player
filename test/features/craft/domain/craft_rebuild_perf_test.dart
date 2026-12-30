@Tags(['perf'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:flutter_test/flutter_test.dart';

const int _kWarmupPasses = 30;
const int _kSamples = 100;
const int _kRounds = 3;

CraftEntryRow _benchRow(int index) {
  final highlights = [
    for (var h = 0; h < 5; h++)
      '{"phrase":"phrase $h entry $index","note":"usage note $h for entry $index"}',
  ];
  final variants = <String, String>{
    'natural:en-US-AvaMultilingualNeural:100':
        '{"audio_url":"https://cdn.example/entry-$index-natural.mp3","duration_ms":${4200 + index},"format":"mp3"}',
    'concise:en-US-AvaMultilingualNeural:85':
        '{"audio_url":"https://cdn.example/entry-$index-concise.mp3","duration_ms":${2600 + index},"provider":"azure"}',
  };
  final contextRef =
      '{"mediaId":"media-$index","origin":"library","variant":"natural"}';
  return CraftEntryRow(
    id: 'entry-$index',
    inputKind: 'text',
    inputMode: 'native_or_mixed',
    sourceText: 'source text for entry $index',
    reRewriteWaiverAvailable: false,
    sourceLanguage: 'en',
    targetLanguage: 'en-US',
    nativeLanguage: 'zh',
    naturalText: 'natural rewrite for entry $index',
    conciseText: 'concise rewrite for entry $index',
    formalText: 'formal rewrite for entry $index',
    activeVariant: 'natural',
    highlightsJson: '[${highlights.join(',')}]',
    tip: null,
    voice: 'en-US-AvaMultilingualNeural',
    audioVariantsJson:
        '{${variants.entries.map((e) => '"${e.key}":${e.value}').join(',')}}',
    alignmentJson: null,
    bestPronunciationScore: 88.5,
    practiceCount: index,
    contextRefJson: contextRef,
    deletedAt: null,
    syncStatus: 'synced',
    serverUpdatedAt: null,
    createdAt: DateTime.utc(2026, 12, 1, 9, index % 60),
    updatedAt: DateTime.utc(2026, 12, 1, 10, index % 60),
  );
}

CraftEntryModel _fromRowLegacy(CraftEntryRow row) => CraftEntryModel(
  id: row.id,
  inputKind: row.inputKind == 'voice'
      ? CraftInputKind.voice
      : CraftInputKind.text,
  inputMode: row.inputMode == 'l2_polish'
      ? CraftInputMode.l2Polish
      : CraftInputMode.nativeOrMixed,
  sourceText: row.sourceText,
  sourceLanguage: row.sourceLanguage,
  targetLanguage: row.targetLanguage,
  nativeLanguage: row.nativeLanguage,
  naturalText: row.naturalText,
  conciseText: row.conciseText,
  formalText: row.formalText,
  activeVariant: CraftVariantWire.parse(row.activeVariant),
  highlights: _decodeHighlightsLegacy(row.highlightsJson),
  tip: row.tip,
  voice: row.voice,
  audioVariants: _decodeAudioVariantsLegacy(row.audioVariantsJson),
  alignmentJson: row.alignmentJson,
  bestPronunciationScore: row.bestPronunciationScore,
  practiceCount: row.practiceCount,
  contextRef: _decodeContextRefLegacy(row.contextRefJson),
  deletedAt: row.deletedAt,
  createdAt: row.createdAt,
  updatedAt: row.updatedAt,
);

List<CraftHighlight> _decodeHighlightsLegacy(String raw) {
  if (raw.isEmpty) return const [];
  try {
    return decodeCraftHighlightsDynamic(jsonDecode(raw));
  } on FormatException {
    return const [];
  }
}

Map<String, CraftAudioVariantMeta> _decodeAudioVariantsLegacy(String raw) {
  if (raw.isEmpty) return const {};
  try {
    return decodeCraftAudioVariantsDynamic(jsonDecode(raw));
  } on FormatException {
    return const {};
  }
}

Map<String, dynamic> _decodeContextRefLegacy(String raw) {
  if (raw.isEmpty) return const {};
  try {
    return decodeCraftContextRefDynamic(jsonDecode(raw));
  } on FormatException {
    return const {};
  }
}

final RegExp _benchTokenPattern = RegExp(r"([A-Za-z']+|\S+|\s+)");

final RegExp _benchWordStripPattern = RegExp(r'[^\w]');

String _annotatedText() {
  const words = [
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
  final pieces = <String>[];
  for (var i = 0; i < 5; i++) {
    for (var w = 0; w < words.length; w++) {
      pieces.add(w.isEven && i.isOdd ? '${words[w]},' : words[w]);
      pieces.add(' ');
    }
  }
  return pieces.join();
}

Map<String, ({double accuracy, String errorType})> _benchWordsMap() => {
  'keep': (accuracy: 72, errorType: 'Mispronunciation'),
  'practicing': (accuracy: 91, errorType: 'None'),
  'vowels': (accuracy: 55, errorType: 'Mispronunciation'),
  'recording': (accuracy: 88, errorType: 'None'),
  'session': (accuracy: 80, errorType: 'None'),
  'settle': (accuracy: 40, errorType: 'Omission'),
  'starts': (accuracy: 95, errorType: 'None'),
  'will': (accuracy: 99, errorType: 'None'),
  'before': (accuracy: 84, errorType: 'None'),
  'and': (accuracy: 93, errorType: 'None'),
  'the': (accuracy: 97, errorType: 'None'),
  'th,': (accuracy: 60, errorType: 'Mispronunciation'),
};

int _classifyTokensLegacy(String text) {
  final wordsMap = _benchWordsMap();
  final tokens = RegExp(r"([A-Za-z']+|\S+|\s+)").allMatches(text);
  var flagged = 0;
  for (final m in tokens) {
    final token = m.group(0)!;
    final raw = token.toLowerCase();
    final match =
        wordsMap[raw] ?? wordsMap[raw.replaceAll(RegExp(r'[^\w]'), '')];
    final isFlagged =
        match != null &&
        (match.accuracy < 75 ||
            match.errorType == 'Mispronunciation' ||
            match.errorType == 'Omission');
    if (isFlagged) flagged++;
  }
  return flagged;
}

int _classifyTokensHoisted(String text) {
  final wordsMap = _benchWordsMap();
  final tokens = _benchTokenPattern.allMatches(text);
  var flagged = 0;
  for (final m in tokens) {
    final token = m.group(0)!;
    final raw = token.toLowerCase();
    final match =
        wordsMap[raw] ?? wordsMap[raw.replaceAll(_benchWordStripPattern, '')];
    final isFlagged =
        match != null &&
        (match.accuracy < 75 ||
            match.errorType == 'Mispronunciation' ||
            match.errorType == 'Omission');
    if (isFlagged) flagged++;
  }
  return flagged;
}

void main() {
  test('fromRow decode A/B (local only)', () {
    final rows = [for (var i = 0; i < 60; i++) _benchRow(i)];
    final mode = Platform.environment['CRAFT_FROMROW_BENCH_MODE'] ?? 'memo';
    final fromRow = mode == 'legacy' ? _fromRowLegacy : CraftEntryModel.fromRow;

    var sink = 0;
    void pass() {
      for (final row in rows) {
        final model = fromRow(row);
        sink += model.highlights.length + model.audioVariants.length;
        sink += model.contextRef.length;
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
      'craft fromRow bench ($mode): '
      '${medians.map((m) => m.toStringAsFixed(3)).join("/")} ms/emission '
      'sink=$sink',
    );
    expect(medians, isNotEmpty);
  }, skip: 'Local-only microbenchmark; run with --run-skipped.');

  test('annotated-token classify A/B (local only)', () {
    final text = _annotatedText();
    final mode = Platform.environment['CRAFT_TOKENIZE_BENCH_MODE'] ?? 'hoisted';
    final classify = mode == 'legacy'
        ? _classifyTokensLegacy
        : _classifyTokensHoisted;

    var sink = 0;
    const rebuildsPerPass = 20;
    void pass() {
      for (var i = 0; i < rebuildsPerPass; i++) {
        sink += classify(text);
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
        samples.add(sw.elapsedMicroseconds / rebuildsPerPass);
      }
      samples.sort();
      medians.add(samples[samples.length ~/ 2]);
    }

    // ignore: avoid_print
    print(
      'craft tokenize bench ($mode): '
      '${medians.map((m) => m.toStringAsFixed(2)).join("/")} us/rebuild '
      'sink=$sink',
    );
    expect(medians, isNotEmpty);
  }, skip: 'Local-only microbenchmark; run with --run-skipped.');
}
