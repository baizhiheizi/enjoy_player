import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:enjoy_player/features/asr/data/asr_audio_extractor.dart';
import 'package:enjoy_player/features/asr/domain/asr_audio_extraction_failure.dart';

import '../../../helpers/temp_dir_cleanup.dart';

void main() {
  group('AsrAudioExtractor — audio path', () {
    test('audio-only: reads source bytes directly', () async {
      final tmp = Directory.systemTemp.createTempSync('asr_test_audio_');
      final file = File('${tmp.path}/sample.wav')..writeAsBytesSync([1, 2, 3]);
      addTearDown(() => deleteTempDir(tmp));

      final bytes = await const AsrAudioExtractor().extractAudio(
        mediaSourceUri: file.path,
        kind: MediaKind.audio,
      );

      expect(bytes, equals(Uint8List.fromList([1, 2, 3])));
    });

    test('audio: oversized file → fileTooLarge', () async {
      final tmp = Directory.systemTemp.createTempSync('asr_test_big_');
      final file = File('${tmp.path}/big.wav')
        ..writeAsBytesSync(List.filled(4096, 0));
      addTearDown(() => deleteTempDir(tmp));

      expect(
        () => const AsrAudioExtractor().extractAudio(
          mediaSourceUri: file.path,
          kind: MediaKind.audio,
          maxBytes: 1024,
        ),
        throwsA(
          isA<AsrAudioExtractionException>()
              .having(
                (e) => e.reason,
                'reason',
                AsrAudioExtractionFailureReason.fileTooLarge,
              )
              .having((e) => e.message, 'message', contains('Audio file is')),
        ),
      );
    });

    test('audio: missing file → unsupportedSource', () async {
      expect(
        () => const AsrAudioExtractor().extractAudio(
          mediaSourceUri: '/definitely/does/not/exist.mp3',
          kind: MediaKind.audio,
        ),
        throwsA(
          isA<AsrAudioExtractionException>().having(
            (e) => e.reason,
            'reason',
            AsrAudioExtractionFailureReason.unsupportedSource,
          ),
        ),
      );
    });

    test('audio: whitespace URI → unsupportedSource', () async {
      expect(
        () => const AsrAudioExtractor().extractAudio(
          mediaSourceUri: '   ',
          kind: MediaKind.audio,
        ),
        throwsA(
          isA<AsrAudioExtractionException>().having(
            (e) => e.reason,
            'reason',
            AsrAudioExtractionFailureReason.unsupportedSource,
          ),
        ),
      );
    });

    test('audio: large but within maxBytes reads the full file', () async {
      final tmp = Directory.systemTemp.createTempSync('asr_test_fit_');
      final bytes = List<int>.filled(2048, 7);
      final file = File('${tmp.path}/fit.wav')..writeAsBytesSync(bytes);
      addTearDown(() => deleteTempDir(tmp));

      final out = await const AsrAudioExtractor().extractAudio(
        mediaSourceUri: file.path,
        kind: MediaKind.audio,
        maxBytes: 4096,
      );
      expect(out, equals(Uint8List.fromList(bytes)));
    });
  });

  group('AsrAudioExtractor — video path failure modes', () {
    test('missing file → unsupportedSource', () async {
      expect(
        () => const AsrAudioExtractor().extractAudio(
          mediaSourceUri: '/definitely/does/not/exist.mp4',
          kind: MediaKind.video,
        ),
        throwsA(
          isA<AsrAudioExtractionException>().having(
            (e) => e.reason,
            'reason',
            AsrAudioExtractionFailureReason.unsupportedSource,
          ),
        ),
      );
    });

    test('empty URI → unsupportedSource', () async {
      expect(
        () => const AsrAudioExtractor().extractAudio(
          mediaSourceUri: '',
          kind: MediaKind.video,
        ),
        throwsA(
          isA<AsrAudioExtractionException>().having(
            (e) => e.reason,
            'reason',
            AsrAudioExtractionFailureReason.unsupportedSource,
          ),
        ),
      );
    });

    test('oversized video file → fileTooLarge', () async {
      final tmp = Directory.systemTemp.createTempSync('asr_test_video_big_');
      final file = File('${tmp.path}/big.mp4')
        ..writeAsBytesSync(List.filled(4096, 0));
      addTearDown(() => deleteTempDir(tmp));

      expect(
        () => const AsrAudioExtractor().extractAudio(
          mediaSourceUri: file.path,
          kind: MediaKind.video,
          maxBytes: 1024,
        ),
        throwsA(
          isA<AsrAudioExtractionException>()
              .having(
                (e) => e.reason,
                'reason',
                AsrAudioExtractionFailureReason.fileTooLarge,
              )
              .having((e) => e.message, 'message', contains('Video file is')),
        ),
      );
    });
  });

  group('AsrAudioExtractor.extractAudioFile', () {
    test(
      'audio source returns existing file path without deleteAfterUse',
      () async {
        final tmp = Directory.systemTemp.createTempSync('asr_test_file_');
        final file = File('${tmp.path}/clip.m4a')
          ..writeAsBytesSync([9, 8, 7, 6]);
        addTearDown(() => deleteTempDir(tmp));

        final extracted = await const AsrAudioExtractor().extractAudioFile(
          mediaSourceUri: file.path,
          kind: MediaKind.audio,
        );

        expect(extracted.filePath, file.path);
        expect(extracted.byteLength, 4);
        expect(extracted.deleteAfterUse, isFalse);
        await extracted.cleanup();
        expect(file.existsSync(), isTrue);
      },
    );
  });
}
