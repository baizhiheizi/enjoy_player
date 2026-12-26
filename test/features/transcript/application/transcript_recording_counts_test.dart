import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_recording_counts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

TranscriptLine _line(int startMs, int durationMs) =>
    TranscriptLine(text: 'line', startMs: startMs, durationMs: durationMs);

RecordingRow _recording(int referenceStart, int referenceDuration) {
  return RecordingRow(
    id: 'rec-${referenceStart}ms',
    targetType: 'Video',
    targetId: 'media-1',
    referenceStart: referenceStart,
    referenceDuration: referenceDuration,
    referenceText: 'test',
    language: 'en',
    duration: referenceDuration,
    createdAt: DateTime.utc(2024),
    updatedAt: DateTime.utc(2024),
  );
}

void main() {
  group('recordingOverlapsLine', () {
    test('true when recording fully inside line', () {
      final line = _line(1000, 5000);
      final rec = _recording(2000, 1000);
      expect(recordingOverlapsLine(rec, line), isTrue);
    });

    test('true when recording partially overlaps line start', () {
      final line = _line(1000, 2000);
      final rec = _recording(500, 1000);
      expect(recordingOverlapsLine(rec, line), isTrue);
    });

    test('true when recording partially overlaps line end', () {
      final line = _line(1000, 2000);
      final rec = _recording(2500, 1000);
      expect(recordingOverlapsLine(rec, line), isTrue);
    });

    test('false when recording ends exactly at line start', () {
      final line = _line(1000, 2000);
      final rec = _recording(0, 1000);
      expect(recordingOverlapsLine(rec, line), isFalse);
    });

    test('false when recording starts exactly at line end', () {
      final line = _line(1000, 2000);
      final rec = _recording(3000, 1000);
      expect(recordingOverlapsLine(rec, line), isFalse);
    });

    test('false when completely disjoint', () {
      final line = _line(5000, 1000);
      final rec = _recording(0, 2000);
      expect(recordingOverlapsLine(rec, line), isFalse);
    });
  });

  group('countRecordingsPerLineIndex', () {
    test('returns empty map for empty lines', () {
      expect(countRecordingsPerLineIndex([], [_recording(0, 1000)]), isEmpty);
    });

    test('returns empty map for empty recordings', () {
      expect(countRecordingsPerLineIndex([_line(0, 1000)], []), isEmpty);
    });

    test('counts overlapping recordings per line', () {
      final lines = [_line(0, 2000), _line(2000, 2000), _line(4000, 2000)];
      final recordings = [
        _recording(500, 1000),
        _recording(1500, 1000),
        _recording(4500, 500),
      ];
      final counts = countRecordingsPerLineIndex(lines, recordings);
      expect(counts[0], 2);
      expect(counts[1], 1);
      expect(counts.containsKey(2), isTrue);
      expect(counts[2], 1);
    });

    test('omits lines with zero overlapping recordings', () {
      final lines = [_line(0, 1000), _line(5000, 1000)];
      final recordings = [_recording(0, 500)];
      final counts = countRecordingsPerLineIndex(lines, recordings);
      expect(counts[0], 1);
      expect(counts.containsKey(1), isFalse);
    });
  });

  group('resolveTranscriptLineRecordingCounts', () {
    test('returns null while lines are loading', () {
      final result = resolveTranscriptLineRecordingCounts(
        linesAsync: const AsyncLoading(),
        targetTypeAsync: const AsyncData('Video'),
        recordingsAsync: const AsyncData([]),
        mediaId: 'm1',
      );
      expect(result, isNull);
    });

    test('returns empty map when lines have error', () {
      final result = resolveTranscriptLineRecordingCounts(
        linesAsync: AsyncError(Exception('fail'), StackTrace.current),
        targetTypeAsync: const AsyncData('Video'),
        recordingsAsync: const AsyncData([]),
        mediaId: 'm1',
      );
      expect(result, isEmpty);
    });

    test('returns empty map when lines are empty', () {
      final result = resolveTranscriptLineRecordingCounts(
        linesAsync: const AsyncData(<TranscriptLine>[]),
        targetTypeAsync: const AsyncData('Video'),
        recordingsAsync: const AsyncData([]),
        mediaId: 'm1',
      );
      expect(result, isEmpty);
    });

    test('returns null while targetType is loading', () {
      final result = resolveTranscriptLineRecordingCounts(
        linesAsync: AsyncData([_line(0, 1000)]),
        targetTypeAsync: const AsyncLoading(),
        recordingsAsync: const AsyncData([]),
        mediaId: 'm1',
      );
      expect(result, isNull);
    });

    test('returns empty map when targetType has error', () {
      final result = resolveTranscriptLineRecordingCounts(
        linesAsync: AsyncData([_line(0, 1000)]),
        targetTypeAsync: AsyncError(Exception('x'), StackTrace.current),
        recordingsAsync: const AsyncData([]),
        mediaId: 'm1',
      );
      expect(result, isEmpty);
    });

    test('returns empty map when targetType is null', () {
      final result = resolveTranscriptLineRecordingCounts(
        linesAsync: AsyncData([_line(0, 1000)]),
        targetTypeAsync: const AsyncData(null),
        recordingsAsync: const AsyncData([]),
        mediaId: 'm1',
      );
      expect(result, isEmpty);
    });

    test('returns null while recordings are loading', () {
      final result = resolveTranscriptLineRecordingCounts(
        linesAsync: AsyncData([_line(0, 1000)]),
        targetTypeAsync: const AsyncData('Video'),
        recordingsAsync: const AsyncLoading(),
        mediaId: 'm1',
      );
      expect(result, isNull);
    });

    test('returns empty map when recordings have error', () {
      final result = resolveTranscriptLineRecordingCounts(
        linesAsync: AsyncData([_line(0, 1000)]),
        targetTypeAsync: const AsyncData('Video'),
        recordingsAsync: AsyncError(Exception('y'), StackTrace.current),
        mediaId: 'm1',
      );
      expect(result, isEmpty);
    });

    test('returns counts when all data is available', () {
      final lines = [_line(0, 2000), _line(2000, 2000)];
      final recordings = [_recording(500, 1000)];
      final result = resolveTranscriptLineRecordingCounts(
        linesAsync: AsyncData(lines),
        targetTypeAsync: const AsyncData('Video'),
        recordingsAsync: AsyncData(recordings),
        mediaId: 'm1',
      );
      expect(result, isNotNull);
      expect(result![0], 1);
      expect(result.containsKey(1), isFalse);
    });
  });

  group('recordingOverlapsLine (edge cases)', () {
    test('no overlap when ranges are adjacent', () {
      final r = _recordingWithMeta(start: 2000, duration: 1000);
      expect(recordingOverlapsLine(r, _lineA), isFalse);
    });

    test('partial overlap counts', () {
      final r = _recordingWithMeta(start: 1500, duration: 1000);
      expect(recordingOverlapsLine(r, _lineA), isTrue);
    });

    test('zero-duration line does not overlap', () {
      const zeroLine = TranscriptLine(text: 'Z', startMs: 1000, durationMs: 0);
      final r = _recordingWithMeta(start: 1000, duration: 500);
      expect(recordingOverlapsLine(r, zeroLine), isFalse);
    });

    test('zero-duration recording does not overlap', () {
      final r = _recordingWithMeta(start: 500, duration: 0);
      expect(recordingOverlapsLine(r, _lineA), isFalse);
    });
  });

  group('countRecordingsPerLineIndex (edge cases and dictations)', () {
    test('empty inputs yield empty map', () {
      expect(countRecordingsPerLineIndex(const [], const []), isEmpty);
      expect(countRecordingsPerLineIndex(const [_lineA], const []), isEmpty);
    });

    test('no overlap omits line from map', () {
      final counts = countRecordingsPerLineIndex(
        const [_lineA],
        [_recordingWithMeta(start: 5000, duration: 1000)],
      );
      expect(counts, isEmpty);
    });

    test('multiple recordings on one line', () {
      final counts = countRecordingsPerLineIndex(
        const [_lineA],
        [
          _recordingWithMeta(start: 0, duration: 500),
          _recordingWithMeta(start: 100, duration: 500),
        ],
      );
      expect(counts[0], 2);
    });

    test('one recording spanning two lines', () {
      final counts = countRecordingsPerLineIndex(
        const [_lineA, _lineB],
        [_recordingWithMeta(start: 1500, duration: 2000)],
      );
      expect(counts[0], 1);
      expect(counts[1], 1);
      expect(counts.length, 2);
    });

    test('adjacent line boundary does not double-count at edge', () {
      final counts = countRecordingsPerLineIndex(
        const [_lineA, _lineB],
        [_recordingWithMeta(start: 2000, duration: 1000)],
      );
      expect(counts.containsKey(0), isFalse);
      expect(counts[1], 1);
    });

    test('combines recordings and dictations into per-line counts', () {
      final d = DictationRow(
        id: 'd-1',
        targetType: 'Audio',
        targetId: 'media-1',
        referenceStartMs: 0,
        referenceDurationMs: 1000,
        referenceText: 'ref',
        language: 'en',
        userInput: 'input',
        accuracy: 100,
        correctWords: 1,
        missedWords: 0,
        extraWords: 0,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      final counts = countRecordingsPerLineIndex(
        const [_lineA, _lineB],
        [_recordingWithMeta(start: 2000, duration: 1000)],
        dictations: [d],
      );
      expect(counts[0], 1);
      expect(counts[1], 1);
    });

    test(
      'deduplicates companion voice dictation row matching recording take',
      () {
        final now = DateTime.utc(2026, 1, 1, 12, 0, 0);
        final r = _recordingWithMeta(start: 0, duration: 1000, createdAt: now);
        final dCompanion = DictationRow(
          id: 'd-companion',
          targetType: 'Audio',
          targetId: 'media-1',
          referenceStartMs: 0,
          referenceDurationMs: 1000,
          referenceText: 'ref',
          language: 'en',
          userInput: 'input',
          accuracy: 100,
          correctWords: 1,
          missedWords: 0,
          extraWords: 0,
          createdAt: now.add(const Duration(seconds: 2)),
          updatedAt: now.add(const Duration(seconds: 2)),
        );

        final counts = countRecordingsPerLineIndex(
          const [_lineA],
          [r],
          dictations: [dCompanion],
        );
        expect(counts[0], 1);
      },
    );
  });
}

RecordingRow _recordingWithMeta({
  required int start,
  required int duration,
  DateTime? createdAt,
}) {
  final now = createdAt ?? DateTime.utc(2026, 1, 1);
  return RecordingRow(
    id: 'r-$start',
    targetType: 'Audio',
    targetId: 'media-1',
    referenceStart: start,
    referenceDuration: duration,
    referenceText: 'ref',
    language: 'en',
    duration: duration,
    md5: null,
    audioUrl: null,
    pronunciationScore: null,
    assessmentJson: null,
    localPath: null,
    syncStatus: null,
    serverUpdatedAt: null,
    createdAt: now,
    updatedAt: now,
  );
}

const _lineA = TranscriptLine(text: 'A', startMs: 0, durationMs: 2000);
const _lineB = TranscriptLine(text: 'B', startMs: 2000, durationMs: 2000);
