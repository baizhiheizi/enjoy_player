import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:enjoy_player/data/files/ffmpeg_argv_runner.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:enjoy_player/data/subtitle/embedded_subtitle_service.dart';
import 'package:enjoy_player/data/subtitle/subtitle_parser.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart' show SubtitleTrack;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../support/test_path_provider.dart';

String _srtSample(String text, {int startSec = 1}) {
  final s = startSec.toString().padLeft(2, '0');
  final e = (startSec + 1).toString().padLeft(2, '0');
  return '1\n00:00:$s,000 --> 00:00:$e,000\n$text\n';
}

Map<int, String> _parseBatchOutputPaths(List<String> args) {
  final out = <int, String>{};
  for (var i = 0; i < args.length - 4; i++) {
    if (args[i] == '-map' && args[i + 1].startsWith('0:s:')) {
      final streamIdx = int.parse(args[i + 1].substring(4));
      final outPath = args[i + 4];
      out[streamIdx] = outPath;
    }
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'extractTracks runs 1 batch FFmpeg call for K streams and preserves order',
    () async {
      final calls = <List<String>>[];
      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        runFfmpegProcess: (exe, args) async {
          calls.add(args);
          final outs = _parseBatchOutputPaths(args);
          expect(outs.keys, orderedEquals([0, 1, 2]));
          await File(
            outs[0]!,
          ).writeAsString(_srtSample(r'{\an8}Hello English'));
          await File(outs[1]!).writeAsString(_srtSample('Dup English'));
          await File(outs[2]!).writeAsString(_srtSample('Bonjour'));
          return ProcessResult(0, 0, '', '');
        },
      );

      final rows = await service.extractTracks(
        targetId: 'vid-batch-1',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/movie.mkv',
        tracks: [
          SubtitleTrack.auto(),
          SubtitleTrack.no(),
          const SubtitleTrack('s0', 'Main', 'eng'),
          const SubtitleTrack('s1', 'Alt', 'eng'),
          const SubtitleTrack('s2', 'French', 'fra'),
        ],
      );

      expect(calls, hasLength(1));
      expect(rows, hasLength(2));
      expect(rows[0].language, 'eng');
      expect(rows[0].trackIndex, 0);
      expect(rows[0].label, 'Main · ENG');
      final decoded0 = jsonDecode(rows[0].timelineJson) as List<dynamic>;
      expect((decoded0.first as Map<String, dynamic>)['text'], 'Hello English');

      expect(rows[1].language, 'fra');
      expect(rows[1].trackIndex, 2);
      expect(rows[1].label, 'French · FRA');
    },
  );

  test(
    'extractTracks skips existingTrackIndices in batch invocation',
    () async {
      final calls = <List<String>>[];
      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        runFfmpegProcess: (exe, args) async {
          calls.add(args);
          final outs = _parseBatchOutputPaths(args);
          expect(outs.keys, orderedEquals([1, 2]));
          await File(outs[1]!).writeAsString(_srtSample('Second'));
          await File(outs[2]!).writeAsString(_srtSample('Third'));
          return ProcessResult(0, 0, '', '');
        },
      );

      final rows = await service.extractTracks(
        targetId: 'vid-batch-skip',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/movie.mkv',
        existingTrackIndices: const {0},
        tracks: const [
          SubtitleTrack('s0', 'Eng', 'eng'),
          SubtitleTrack('s1', 'Spa', 'spa'),
          SubtitleTrack('s2', 'Deu', 'deu'),
        ],
      );

      expect(calls, hasLength(1));
      expect(rows.map((r) => r.trackIndex), orderedEquals([1, 2]));
    },
  );

  test(
    'extractTracks falls back per-stream on batch failure (mixed PGS + SRT)',
    () async {
      final calls = <List<String>>[];
      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        runFfmpegProcess: (exe, args) async {
          calls.add(args);
          if (args.contains('-y')) {
            return ProcessResult(0, 1, '', 'bitmap subtitle cannot encode srt');
          }
          final mapIdx = args.indexOf('-map');
          final streamIdx = int.parse(args[mapIdx + 1].substring(4));
          if (streamIdx == 0) {
            return ProcessResult(0, 1, '', 'pgs stream failed');
          }
          return ProcessResult(
            0,
            0,
            streamIdx == 1
                ? _srtSample('English text')
                : _srtSample('Japanese text'),
            '',
          );
        },
      );

      final rows = await service.extractTracks(
        targetId: 'vid-fallback-1',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/mixed.mkv',
        tracks: const [
          SubtitleTrack('s0', 'PGS', 'eng'),
          SubtitleTrack('s1', 'SRT', 'eng'),
          SubtitleTrack('s2', 'JPN', 'jpn'),
        ],
      );

      expect(calls, hasLength(4));
      expect(rows, hasLength(2));
      expect(rows[0].language, 'eng');
      expect(rows[0].trackIndex, 1);
      expect(rows[1].language, 'jpn');
      expect(rows[1].trackIndex, 2);
    },
  );

  test(
    'probe fallback path uses 1 batch call and allocateLanguageCode order',
    () async {
      final calls = <List<String>>[];
      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        loadIdentifyStderr: (exe, input) async =>
            'Stream #0:1(eng): Subtitle: subrip\n'
            'Stream #0:2(eng): Subtitle: subrip\n'
            'Stream #0:3: Subtitle: subrip\n',
        runFfmpegProcess: (exe, args) async {
          calls.add(args);
          final outs = _parseBatchOutputPaths(args);
          await File(outs[0]!).writeAsString(_srtSample('First English'));
          await File(outs[1]!).writeAsString(_srtSample('Second English'));
          await File(outs[2]!).writeAsString(_srtSample('Unknown lang'));
          return ProcessResult(0, 0, '', '');
        },
      );

      final rows = await service.extractTracks(
        targetId: 'vid-probe-1',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/probe.mkv',
        tracks: const [],
      );

      expect(calls, hasLength(1));
      expect(
        rows.map((r) => r.language),
        orderedEquals(['eng', 'eng-2', 'und']),
      );
      expect(rows.map((r) => r.trackIndex), orderedEquals([0, 1, 2]));
    },
  );

  test(
    'large SRT parses and encodes off main isolate with identical output',
    () async {
      final buf = StringBuffer();
      var idx = 1;
      while (buf.length <= kParseSubtitleComputeBytes + 1024) {
        final totalSec = idx;
        final sMin = (totalSec ~/ 60).toString().padLeft(2, '0');
        final sSec = (totalSec % 60).toString().padLeft(2, '0');
        buf.writeln('$idx');
        buf.writeln('00:$sMin:$sSec,000 --> 00:$sMin:$sSec,500');
        buf.writeln(
          r'{\an8}'
          'Cue line number $idx',
        );
        buf.writeln();
        idx++;
      }
      final largeSrt = buf.toString();

      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        runFfmpegProcess: (exe, args) async =>
            ProcessResult(0, 0, largeSrt, ''),
      );

      final rows = await service.extractTracks(
        targetId: 'vid-large-1',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/large.mkv',
        tracks: const [SubtitleTrack('s0', 'Large', 'eng')],
      );

      expect(rows, hasLength(1));
      final decoded = jsonDecode(rows.single.timelineJson) as List<dynamic>;
      expect(decoded, hasLength(idx - 1));
      expect(
        (decoded.first as Map<String, dynamic>)['text'],
        'Cue line number 1',
      );
    },
  );

  test(
    'batch and per-stream fallback produce identical timelineJson and metadata',
    () async {
      const tracks = [
        SubtitleTrack('s0', 'English', 'eng'),
        SubtitleTrack('s1', 'Spanish', 'spa'),
      ];
      final srt0 = _srtSample(r'{\an8}Hello');
      final srt1 = _srtSample('Hola', startSec: 3);

      final batchService = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        runFfmpegProcess: (exe, args) async {
          final outs = _parseBatchOutputPaths(args);
          await File(outs[0]!).writeAsString(srt0);
          await File(outs[1]!).writeAsString(srt1);
          return ProcessResult(0, 0, '', '');
        },
      );
      final fallbackService = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        runFfmpegProcess: (exe, args) async {
          if (args.contains('-y')) {
            return ProcessResult(0, 1, '', 'batch error');
          }
          final mapIdx = args.indexOf('-map');
          final streamIdx = int.parse(args[mapIdx + 1].substring(4));
          return ProcessResult(0, 0, streamIdx == 0 ? srt0 : srt1, '');
        },
      );

      final batchRows = await batchService.extractTracks(
        targetId: 'vid-parity',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/parity.mkv',
        tracks: tracks,
      );
      final fallbackRows = await fallbackService.extractTracks(
        targetId: 'vid-parity',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/parity.mkv',
        tracks: tracks,
      );

      expect(batchRows, hasLength(2));
      expect(fallbackRows, hasLength(2));
      for (var i = 0; i < 2; i++) {
        expect(batchRows[i].id, fallbackRows[i].id);
        expect(batchRows[i].language, fallbackRows[i].language);
        expect(batchRows[i].label, fallbackRows[i].label);
        expect(batchRows[i].trackIndex, fallbackRows[i].trackIndex);
        expect(batchRows[i].referenceId, fallbackRows[i].referenceId);
        expect(batchRows[i].timelineJson, fallbackRows[i].timelineJson);
      }
    },
  );

  test(
    'single-stream extract decodes raw GBK/GB18030 bytes instead of forcing UTF-8',
    () async {
      final gbkBytes = Uint8List.fromList([
        ...ascii.encode('1\n00:00:01,000 --> 00:00:02,000\n'),
        0xC4, 0xE3, 0xBA, 0xC3, // 你好 in GBK
        0x0A,
      ]);
      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => 'stub-ffmpeg',
        runFfmpegProcess: (exe, args) async =>
            ProcessResult(0, 0, gbkBytes, ''),
      );

      final rows = await service.extractTracks(
        targetId: 'vid-gbk',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/gbk.mkv',
        tracks: const [SubtitleTrack('s0', 'Chinese', 'zho')],
      );

      expect(rows, hasLength(1));
      final decoded = jsonDecode(rows.single.timelineJson) as List<dynamic>;
      expect((decoded.first as Map<String, dynamic>)['text'], '你好');
    },
  );

  test(
    'default CLI path routes single-stream extract through runFfmpegArgv binary stdout',
    () async {
      if (Platform.isWindows) return;
      final dir = await Directory.systemTemp.createTemp('enjoy_sub_stub_');
      addTearDown(() async {
        FfmpegMediaProbe.debugExecutableOverride = null;
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final script = File('${dir.path}/stub_ffmpeg.sh');
      await script.writeAsString(
        '#!/bin/sh\n'
        'printf "1\\n00:00:01,000 --> 00:00:02,000\\n\\304\\343\\272\\303\\n"\n',
      );
      await Process.run('chmod', ['+x', script.path]);
      FfmpegMediaProbe.debugExecutableOverride = script.path;

      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: false,
        resolveFfmpegExecutable: () async => script.path,
      );

      final rows = await service.extractTracks(
        targetId: 'vid-argv-gbk',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/gbk.mkv',
        tracks: const [SubtitleTrack('s0', 'Chinese', 'zho')],
      );

      expect(rows, hasLength(1));
      final decoded = jsonDecode(rows.single.timelineJson) as List<dynamic>;
      expect((decoded.first as Map<String, dynamic>)['text'], '你好');
    },
  );

  test(
    'FFmpegKit cancelled batch stops immediately with no per-track fallback sessions',
    () async {
      final originalPathProvider = PathProviderPlatform.instance;
      final tmpRoot = await Directory.systemTemp.createTemp('enjoy_kit_sub_');
      PathProviderPlatform.instance = TestPathProvider(tmpRoot.path);
      addTearDown(() async {
        PathProviderPlatform.instance = originalPathProvider;
        if (await tmpRoot.exists()) await tmpRoot.delete(recursive: true);
      });

      final token = _StubCancellation();
      var kitCalls = 0;
      final service = EmbeddedSubtitleService(
        runsFfmpegKitOverride: true,
        cancellation: token,
        timeout: const Duration(seconds: 7),
        probeStreams: (_) async => const [
          EmbeddedSubtitleStreamInfo(index: 0, language: 'eng'),
          EmbeddedSubtitleStreamInfo(index: 1, language: 'spa'),
        ],
        runFfmpegKit:
            ({required args, required failLabel, timeout, cancellation}) async {
              kitCalls++;
              expect(timeout, const Duration(seconds: 7));
              expect(identical(cancellation, token), isTrue);
              token.cancel();
              return const FfmpegRunResult(outcome: FfmpegOutcome.cancelled);
            },
      );

      final rows = await service.extractTracks(
        targetId: 'vid-kit-cancel',
        targetTypeDexie: 'Video',
        mediaSourceUri: '/tmp/movie.mkv',
        tracks: const [
          SubtitleTrack('s0', 'Eng', 'eng'),
          SubtitleTrack('s1', 'Spa', 'spa'),
        ],
      );

      expect(rows, isEmpty);
      expect(
        kitCalls,
        1,
        reason: 'batch cancel must not start per-track fallback sessions',
      );
    },
  );
}

final class _StubCancellation implements FfmpegCancellation {
  bool _cancelled = false;
  final List<void Function()> _handlers = [];

  @override
  bool get isCancelled => _cancelled;

  @override
  void onCancel(void Function() handler) {
    if (_cancelled) {
      handler();
      return;
    }
    _handlers.add(handler);
  }

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final h in List<void Function()>.of(_handlers)) {
      h();
    }
  }
}
