import 'dart:math';

import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:flutter_test/flutter_test.dart';

String _cueText(int index, int seed) {
  const words = [
    'alignment',
    'caption',
    'timeline',
    'worker',
    'upload',
    'retry',
    'payload',
    'transcript',
    'segment',
    'offset',
  ];
  final count = 4 + (index + seed) % 6;
  return [
    for (var i = 0; i < count; i++) words[(seed + index + i) % words.length],
  ].join(' ');
}

SyncYoutubeUploadRetry _buildRetry(int entries, int seed) {
  return SyncYoutubeUploadRetry(
    videoId: 'dQw4w9WgXcQ',
    language: 'en',
    source: 'official',
    timeline: [
      for (var i = 0; i < entries; i++)
        <String, dynamic>{
          'text': _cueText(i, seed),
          'start': i * 1500,
          'duration': 1400 + (i * 7 + seed) % 200,
        },
    ],
  );
}

final class _RetryRow {
  _RetryRow(int entries, int seed)
    : retry = _buildRetry(entries, seed),
      storedPayloadJson = _buildRetry(entries, seed).encode().payloadJson!;

  final SyncYoutubeUploadRetry retry;
  final String storedPayloadJson;
}

List<_RetryRow> _corpus(int entries) => [
  for (var i = 0; i < 8; i++) _RetryRow(entries, 7001 + i),
];

Future<void> _runLegacyPass(List<_RetryRow> rows, List<int> sink) async {
  for (final row in rows) {
    await Future<bool>.value(true);
    final expected = row.retry.encode().payloadJson;
    if (expected == null) {
      throw StateError('legacy derivation must produce a payload');
    }
    sink[0] += expected.length;
  }
}

Future<void> _runPassthroughPass(List<_RetryRow> rows, List<int> sink) async {
  for (final row in rows) {
    await Future<bool>.value(true);
    sink[0] += row.storedPayloadJson.length;
  }
}

void main() {
  group(
    'differential: stored snapshot equals the decode-to-encode derivation',
    () {
      test('seeded fuzz timelines round-trip byte-stably', () async {
        final random = Random(414);
        for (var testCase = 0; testCase < 200; testCase++) {
          final entries = 1 + random.nextInt(40);
          final retry = _buildRetry(entries, 9000 + testCase);
          final stored = retry.encode().payloadJson;
          final decoded = await SyncQueueJob.decodeYoutubeUploadRetry(stored);
          expect(decoded, isNotNull, reason: 'case $testCase');
          expect(
            decoded!.encode().payloadJson,
            stored,
            reason: 'case $testCase',
          );

          String? removed;
          await retry.processRetry(
            rowId: 5,
            storedPayloadJson: stored,
            upload: Future<bool>.value(true),
            removeByIdIfPayload: (id, expectedPayloadJson) async {
              removed = expectedPayloadJson;
            },
          );
          expect(removed, stored, reason: 'case $testCase');
        }
      });
    },
  );

  const int benchWarmup = 5;
  const int benchSamples = 10;
  const int benchRounds = 3;
  const int largeEntries = 5000;
  const int smallEntries = 500;

  Future<List<double>> benchRoundsMs(
    int entries,
    Future<void> Function(List<_RetryRow>, List<int>) runPass,
  ) async {
    final corpus = _corpus(entries);
    final sink = [0];
    for (var warm = 0; warm < benchWarmup; warm++) {
      sink[0] = 0;
      await runPass(corpus, sink);
    }
    final rounds = <double>[];
    for (var round = 0; round < benchRounds; round++) {
      final samples = <double>[];
      for (var s = 0; s < benchSamples; s++) {
        final sw = Stopwatch()..start();
        sink[0] = 0;
        await runPass(corpus, sink);
        sw.stop();
        samples.add(sw.elapsedMicroseconds / 1000);
      }
      samples.sort();
      rounds.add(samples[samples.length ~/ 2]);
    }
    return rounds;
  }

  Future<void> printBench(
    String label,
    int entries,
    Future<void> Function(List<_RetryRow>, List<int>) runPass,
  ) async {
    final rounds = await benchRoundsMs(entries, runPass);
    final sink = [0];
    await runPass(_corpus(entries), sink);
    // ignore: avoid_print
    print(
      '$label ($entries-entry timelines) rounds ms '
      '${rounds.map((m) => m.toStringAsFixed(3))} sink ${sink[0]}',
    );
  }

  test(
    'bench (local only): legacy encode-derived expected, ~1MB corpus',
    skip: true,
    () => printBench('legacy', largeEntries, _runLegacyPass),
  );

  test(
    'bench (local only): stored-passthrough expected, ~1MB corpus',
    skip: true,
    () => printBench('passthrough', largeEntries, _runPassthroughPass),
  );

  test(
    'bench (local only): legacy encode-derived expected, ~100KB corpus',
    skip: true,
    () => printBench('legacy', smallEntries, _runLegacyPass),
  );

  test(
    'bench (local only): stored-passthrough expected, ~100KB corpus',
    skip: true,
    () => printBench('passthrough', smallEntries, _runPassthroughPass),
  );
}
