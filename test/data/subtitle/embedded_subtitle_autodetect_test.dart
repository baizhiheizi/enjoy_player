import 'dart:io';

import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:enjoy_player/data/subtitle/embedded_subtitle_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'probeSubtitleStreams detects text and bitmap codecs in MKV stderr',
    () async {
      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        loadIdentifyStderr: (exe, input) async => '''
Stream #0:0: Video: h264, yuv420p
Stream #0:1(eng): Audio: aac
Stream #0:2(eng): Subtitle: hdmv_pgs_subtitle
Stream #0:3(eng): Subtitle: subrip (default)
Stream #0:4(chi): Subtitle: ass
Stream #0:5(und): Subtitle: dvd_subtitle
''',
      );

      final streams = await service.probeSubtitleStreams('/tmp/movie.mkv');
      expect(streams, hasLength(4));
      expect(streams[0].index, 0);
      expect(streams[0].codec, 'hdmv_pgs_subtitle');
      expect(streams[0].isTextSubtitle, isFalse);

      expect(streams[1].index, 1);
      expect(streams[1].language, 'eng');
      expect(streams[1].codec, 'subrip');
      expect(streams[1].isTextSubtitle, isTrue);

      expect(streams[2].index, 2);
      expect(streams[2].language, 'chi');
      expect(streams[2].codec, 'ass');
      expect(streams[2].isTextSubtitle, isTrue);

      expect(streams[3].index, 3);
      expect(streams[3].language, isNull);
      expect(streams[3].codec, 'dvd_subtitle');
      expect(streams[3].isTextSubtitle, isFalse);
    },
  );

  test(
    'extractTracks skips bitmap streams and extracts text streams only',
    () async {
      final calls = <List<String>>[];
      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        loadIdentifyStderr: (exe, input) async => '''
Stream #0:2(eng): Subtitle: hdmv_pgs_subtitle
Stream #0:3(eng): Subtitle: subrip
''',
        runFfmpegProcess: (exe, args) async {
          calls.add(args);
          expect(args, contains('0:s:1'));
          expect(args, isNot(contains('0:s:0')));
          return ProcessResult(
            0,
            0,
            '1\n00:00:01,000 --> 00:00:02,500\nMKV line\n',
            '',
          );
        },
      );

      final rows = await service.extractTracks(
        targetId: 'mkv-1',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/movie.mkv',
        tracks: const [],
      );

      expect(calls, hasLength(1));
      expect(rows, hasLength(1));
      expect(rows.single.trackIndex, 1);
      expect(rows.single.language, 'eng');
    },
  );

  test(
    'extractTracks restricts protocol whitelist before -i for https inputs',
    () async {
      final calls = <List<String>>[];
      const url = 'https://example.com/movie.mkv';
      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        loadIdentifyStderr: (exe, input) async => '''
Stream #0:1(eng): Subtitle: subrip
''',
        runFfmpegProcess: (exe, args) async {
          calls.add(args);
          return ProcessResult(
            0,
            0,
            '1\n00:00:01,000 --> 00:00:02,500\nRemote line\n',
            '',
          );
        },
      );

      await service.extractTracks(
        targetId: 'remote-1',
        targetTypeDexie: 'Video',
        mediaSourceUri: url,
        tracks: const [],
      );

      expect(calls, hasLength(1));
      final args = calls.single;
      final inputIdx = args.indexOf('-i');
      expect(inputIdx, greaterThanOrEqualTo(2));
      expect(args[inputIdx - 2], '-protocol_whitelist');
      expect(args[inputIdx - 1], kFfmpegNetworkProtocolWhitelist);
      expect(args[inputIdx + 1], url);

      final batchCalls = <List<String>>[];
      final batchService = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        loadIdentifyStderr: (exe, input) async => '''
Stream #0:1(eng): Subtitle: subrip
Stream #0:2(spa): Subtitle: subrip
''',
        runFfmpegProcess: (exe, args) async {
          batchCalls.add(args);
          return ProcessResult(0, 1, '', 'fallback');
        },
      );

      await batchService.extractTracks(
        targetId: 'remote-2',
        targetTypeDexie: 'Video',
        mediaSourceUri: url,
        tracks: const [],
      );

      expect(batchCalls, isNotEmpty);
      for (final callArgs in batchCalls) {
        final idx = callArgs.indexOf('-i');
        expect(idx, greaterThanOrEqualTo(2));
        expect(callArgs[idx - 2], '-protocol_whitelist');
        expect(callArgs[idx - 1], kFfmpegNetworkProtocolWhitelist);
        expect(callArgs[idx + 1], url);
      }
    },
  );
}
