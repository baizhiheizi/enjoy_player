import 'dart:io';

import 'package:enjoy_player/data/files/ffmpeg_argv_runner.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_ffmpeg_runner.dart';
import 'package:enjoy_player/features/transcript/application/highlight_clip_rebase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('runHighlightClipFfmpeg', () {
    late Directory tempDir;
    late File sourceFile;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('hl_ffmpeg_test_');
      sourceFile = File(p.join(tempDir.path, 'source.mp4'));
      await sourceFile.writeAsBytes([1, 2, 3, 4]);
    });

    tearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('exports a single segment directly without concat step', () async {
      final calls = <List<String>>[];
      final outputPath = p.join(tempDir.path, 'clip.m4a');

      final written = await runHighlightClipFfmpeg(
        HighlightClipFfmpegRequest(
          inputPath: sourceFile.path,
          outputPath: outputPath,
          workDirPath: tempDir.path,
          ranges: const [ClipAudioRange(startMs: 1500, endMs: 4000)],
        ),
        runStep:
            ({
              required args,
              required failLabel,
              required outputPath,
              timeout,
            }) async {
              calls.add(args);
              await File(outputPath).writeAsBytes([10, 20, 30]);
              return const FfmpegRunResult.success();
            },
      );

      expect(written, outputPath);
      expect(calls, hasLength(1));
      expect(calls.first, containsAllInOrder(['-ss', '1.5000']));
      expect(calls.first, containsAllInOrder(['-t', '2.5000']));
      expect(calls.first, contains('-vn'));
    });

    test(
      'extracts multiple segments and concatenates via concat demuxer',
      () async {
        final calls = <List<String>>[];
        final outputPath = p.join(tempDir.path, 'clip.m4a');

        final written = await runHighlightClipFfmpeg(
          HighlightClipFfmpegRequest(
            inputPath: sourceFile.path,
            outputPath: outputPath,
            workDirPath: tempDir.path,
            ranges: const [
              ClipAudioRange(startMs: 1000, endMs: 3000),
              ClipAudioRange(startMs: 8000, endMs: 10500),
            ],
          ),
          runStep:
              ({
                required args,
                required failLabel,
                required outputPath,
                timeout,
              }) async {
                calls.add(args);
                await File(outputPath).writeAsBytes([1, 2, 3]);
                return const FfmpegRunResult.success();
              },
        );

        expect(written, outputPath);
        expect(calls, hasLength(3));
        expect(calls[2], containsAllInOrder(['-f', 'concat', '-safe', '0']));
        final listText = await File(
          p.join(tempDir.path, 'concat.txt'),
        ).readAsString();
        expect(listText, contains('seg_0.m4a'));
        expect(listText, contains('seg_1.m4a'));
      },
    );

    test('throws sourceMissing when local input does not exist', () async {
      expect(
        () => runHighlightClipFfmpeg(
          HighlightClipFfmpegRequest(
            inputPath: p.join(tempDir.path, 'missing.mp4'),
            outputPath: p.join(tempDir.path, 'clip.m4a'),
            workDirPath: tempDir.path,
            ranges: const [ClipAudioRange(startMs: 0, endMs: 1000)],
          ),
        ),
        throwsA(
          isA<HighlightClipExportException>().having(
            (e) => e.reason,
            'reason',
            HighlightClipExportFailureReason.sourceMissing,
          ),
        ),
      );
    });

    test('maps unavailable outcome to ffmpegMissing', () async {
      expect(
        () => runHighlightClipFfmpeg(
          HighlightClipFfmpegRequest(
            inputPath: sourceFile.path,
            outputPath: p.join(tempDir.path, 'clip.m4a'),
            workDirPath: tempDir.path,
            ranges: const [ClipAudioRange(startMs: 0, endMs: 1000)],
          ),
          runStep:
              ({
                required args,
                required failLabel,
                required outputPath,
                timeout,
              }) async =>
                  const FfmpegRunResult(outcome: FfmpegOutcome.unavailable),
        ),
        throwsA(
          isA<HighlightClipExportException>().having(
            (e) => e.reason,
            'reason',
            HighlightClipExportFailureReason.ffmpegMissing,
          ),
        ),
      );
    });

    test('throws emptyOutput when FFmpeg succeeds with empty file', () async {
      final outputPath = p.join(tempDir.path, 'clip.m4a');
      expect(
        () => runHighlightClipFfmpeg(
          HighlightClipFfmpegRequest(
            inputPath: sourceFile.path,
            outputPath: outputPath,
            workDirPath: tempDir.path,
            ranges: const [ClipAudioRange(startMs: 0, endMs: 1000)],
          ),
          runStep:
              ({
                required args,
                required failLabel,
                required outputPath,
                timeout,
              }) async {
                await File(outputPath).writeAsBytes(const []);
                return const FfmpegRunResult.success();
              },
        ),
        throwsA(
          isA<HighlightClipExportException>().having(
            (e) => e.reason,
            'reason',
            HighlightClipExportFailureReason.emptyOutput,
          ),
        ),
      );
    });
  });
}
