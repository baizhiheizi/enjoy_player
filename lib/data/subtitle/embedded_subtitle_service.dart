/// Extracts embedded subtitle tracks from a media file using ffmpeg.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffprobe_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/foundation.dart' show compute, visibleForTesting;
import 'package:media_kit/media_kit.dart' show SubtitleTrack;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/ids/enjoy_ids.dart';
import '../../core/logging/log.dart';
import '../../features/transcript/data/transcript_timeline_codec.dart';
import '../db/app_database.dart';
import '../db/transcript_row.dart';
import '../files/ffmpeg_media_probe.dart';
import 'subtitle_parser.dart';
import 'transcript_line.dart';

typedef EmbeddedSubtitleProcessRunner =
    Future<ProcessResult> Function(String executable, List<String> arguments);

typedef _ParsedSrtPayload = ({
  bool isEmpty,
  String timelineJson,
  String? emptyPreview,
});

_ParsedSrtPayload _parseCleanAndEncodeSrtSync(
  ({String srtText, bool includeEmptyPreview}) arg,
) {
  final cleaned = SubtitleParserFacade.stripAssTags(arg.srtText);
  final lines = const SubtitleParserFacade().parseWithHint(
    cleaned,
    fileName: 'track.srt',
  );
  if (lines.isEmpty) {
    final preview = !arg.includeEmptyPreview
        ? null
        : (cleaned.length > 500 ? cleaned.substring(0, 500) : cleaned);
    return (isEmpty: true, timelineJson: '', emptyPreview: preview);
  }
  return (
    isEmpty: false,
    timelineJson: encodeTimelineJson(lines),
    emptyPreview: null,
  );
}

class EmbeddedSubtitleService {
  const EmbeddedSubtitleService({
    this.resolveFfmpegExecutable,
    this.runFfmpegProcess,
    this.loadIdentifyStderr,
    this.runsFfmpegKitOverride,
  });

  final Future<String?> Function()? resolveFfmpegExecutable;
  final EmbeddedSubtitleProcessRunner? runFfmpegProcess;
  final Future<String?> Function(String executable, String mediaInput)?
  loadIdentifyStderr;
  final bool? runsFfmpegKitOverride;

  static final _log = logNamed('EmbeddedSubtitleService');

  static bool get _runsFfmpegKit => FfmpegMediaProbe.ffmpegKitRegistered(
    isAndroid: Platform.isAndroid,
    isIOS: Platform.isIOS,
    isMacOS: Platform.isMacOS,
  );

  bool get _useFfmpegKit => runsFfmpegKitOverride ?? _runsFfmpegKit;

  /// Extracts text lines from [mediaSourceUri] for each [SubtitleTrack] that
  /// is embedded (not loaded from an external URI / data string).
  ///
  /// When [tracks] is empty, discovers subtitle streams from `ffmpeg -i`
  /// stderr (same order as `-map 0:s:N`). Use this when `media_kit` has not
  /// enumerated subtitles yet (e.g. duration still unknown).
  ///
  /// Already-imported embedded tracks can be excluded by passing their
  /// [existingTrackIndices] so we don't re-extract unchanged tracks.
  ///
  /// At most one row per distinct [language] in this batch (first stream wins),
  /// except probe-only paths may use `lang-2` disambiguation when ffmpeg tags
  /// duplicate or missing languages.
  ///
  /// Rows use `source: user` for parity with file imports.
  Future<List<TranscriptRow>> extractTracks({
    required String targetId,
    required String targetTypeDexie,
    required String mediaSourceUri,
    required List<SubtitleTrack> tracks,
    Set<int> existingTrackIndices = const {},
  }) async {
    final mediaInput = FfmpegMediaProbe.mediaInputForFfmpeg(mediaSourceUri);

    List<({String? language})>? ffmpegKitProbe;
    if (_useFfmpegKit) {
      ffmpegKitProbe = await _probeSubtitleStreams(mediaInput);
      if (ffmpegKitProbe.isEmpty) {
        if (tracks.isNotEmpty) {
          _log.fine(
            'Embedded extract skipped: container has no subtitle streams '
            '(${tracks.length} media_kit subtitle entries ignored)',
          );
        }
        return const [];
      }
    }

    if (tracks.isEmpty) {
      return _extractTracksViaFfmpegProbe(
        targetId: targetId,
        targetTypeDexie: targetTypeDexie,
        mediaInput: mediaInput,
        existingTrackIndices: existingTrackIndices,
        subtitleStreams: ffmpegKitProbe,
      );
    }

    final ffmpegExe = _useFfmpegKit
        ? null
        : await (resolveFfmpegExecutable ??
              FfmpegMediaProbe.resolveFfmpegExecutable)();
    if (!_useFfmpegKit && ffmpegExe == null) {
      _log.fine(
        'Embedded subtitle extraction skipped: '
        'no ffmpeg next to the app and no ffmpeg on PATH',
      );
      return const [];
    }

    final candidates =
        <({int trackListIndex, int streamOrdinal, SubtitleTrack track})>[];

    /// `media_kit` prepends [auto] and [no] entries; `-map 0:s:N` is N-th
    /// **subtitle** stream in the file (0-based), not the list index.
    var ffmpegSubtitleOrdinal = 0;
    for (var i = 0; i < tracks.length; i++) {
      final track = tracks[i];
      if (track.id == 'auto' || track.id == 'no') continue;
      if (track.uri || track.data) continue;
      if (!existingTrackIndices.contains(ffmpegSubtitleOrdinal)) {
        candidates.add((
          trackListIndex: i,
          streamOrdinal: ffmpegSubtitleOrdinal,
          track: track,
        ));
      }
      ffmpegSubtitleOrdinal++;
    }

    final extractedByOrdinal = await _extractManyAsSrt(
      ffmpegExe: ffmpegExe,
      mediaInput: mediaInput,
      streamIndices: [for (final c in candidates) c.streamOrdinal],
    );

    final results = <TranscriptRow>[];
    final seenLanguages = <String>{};
    for (final c in candidates) {
      final srtText = extractedByOrdinal[c.streamOrdinal];
      if (srtText == null || srtText.trim().isEmpty) continue;

      final parsed = await _parseCleanAndEncodeSrtGated(srtText);
      if (parsed.isEmpty) continue;

      final language = c.track.language ?? 'und';
      if (!seenLanguages.add(language)) continue;

      final label = trackLabelFromParts(
        c.track.title,
        c.track.language,
        c.trackListIndex,
      );
      results.add(
        _rowFromEncoded(
          targetId: targetId,
          targetTypeDexie: targetTypeDexie,
          language: language,
          label: label,
          trackIndex: c.streamOrdinal,
          timelineJson: parsed.timelineJson,
        ),
      );
    }

    if (results.isEmpty) {
      return _extractTracksViaFfmpegProbe(
        targetId: targetId,
        targetTypeDexie: targetTypeDexie,
        mediaInput: mediaInput,
        existingTrackIndices: existingTrackIndices,
        subtitleStreams: ffmpegKitProbe,
      );
    }
    return results;
  }

  Future<List<TranscriptRow>> _extractTracksViaFfmpegProbe({
    required String targetId,
    required String targetTypeDexie,
    required String mediaInput,
    required Set<int> existingTrackIndices,
    List<({String? language})>? subtitleStreams,
  }) async {
    final probe = subtitleStreams ?? await _probeSubtitleStreams(mediaInput);
    if (probe.isEmpty) return const [];

    final ffmpegExe = _useFfmpegKit
        ? null
        : await (resolveFfmpegExecutable ??
              FfmpegMediaProbe.resolveFfmpegExecutable)();
    if (!_useFfmpegKit && ffmpegExe == null) {
      _log.fine(
        'Embedded subtitle probe skipped: '
        'no ffmpeg next to the app and no ffmpeg on PATH',
      );
      return const [];
    }

    final streamIndices = <int>[
      for (var i = 0; i < probe.length; i++)
        if (!existingTrackIndices.contains(i)) i,
    ];
    final extractedByOrdinal = await _extractManyAsSrt(
      ffmpegExe: ffmpegExe,
      mediaInput: mediaInput,
      streamIndices: streamIndices,
    );

    final results = <TranscriptRow>[];
    final seenLanguages = <String>{};

    for (final i in streamIndices) {
      final srtText = extractedByOrdinal[i];
      if (srtText == null || srtText.trim().isEmpty) {
        _log.warning('Embedded subtitle stream $i produced no SRT text');
        continue;
      }

      final parsed = await _parseCleanAndEncodeSrtGated(
        srtText,
        includeEmptyPreview: true,
      );
      if (parsed.isEmpty) {
        _log.warning(
          'Embedded subtitle stream $i parsed to 0 cues. Preview: ${parsed.emptyPreview}',
        );
        continue;
      }

      var language = probe[i].language ?? 'und';
      language = allocateLanguageCode(language, seenLanguages);

      final label = trackLabelFromParts(
        null,
        language == 'und' ? null : language,
        i,
      );
      results.add(
        _rowFromEncoded(
          targetId: targetId,
          targetTypeDexie: targetTypeDexie,
          language: language,
          label: label,
          trackIndex: i,
          timelineJson: parsed.timelineJson,
        ),
      );
    }
    return results;
  }

  Future<_ParsedSrtPayload> _parseCleanAndEncodeSrtGated(
    String srtText, {
    bool includeEmptyPreview = false,
  }) async {
    if (srtText.length > kParseSubtitleComputeBytes) {
      return compute(_parseCleanAndEncodeSrtSync, (
        srtText: srtText,
        includeEmptyPreview: includeEmptyPreview,
      ), debugLabel: 'embedded-subtitle-parse-encode');
    }
    final cleaned = SubtitleParserFacade.stripAssTags(srtText);
    final lines = await const SubtitleParserFacade().parseWithHintGated(
      cleaned,
      fileName: 'track.srt',
    );
    if (lines.isEmpty) {
      final preview = !includeEmptyPreview
          ? null
          : (cleaned.length > 500 ? cleaned.substring(0, 500) : cleaned);
      return (isEmpty: true, timelineJson: '', emptyPreview: preview);
    }
    final timelineJson = await encodeTimelineJsonGated(lines);
    return (isEmpty: false, timelineJson: timelineJson, emptyPreview: null);
  }

  Future<List<({String? language})>> _probeSubtitleStreams(
    String mediaInput,
  ) async {
    if (!_useFfmpegKit) {
      final stderr = await _loadFfmpegIdentifyStderr(mediaInput);
      if (stderr == null || stderr.isEmpty) return const [];
      final hints = FfmpegMediaProbe.subtitleLanguageHints(stderr);
      return List.generate(
        FfmpegMediaProbe.countSubtitleStreams(stderr),
        (i) => (language: i < hints.length ? hints[i] : null),
      );
    }

    try {
      final session = await FFprobeKit.getMediaInformation(mediaInput);
      final mediaInformation = session.getMediaInformation();
      if (mediaInformation == null) {
        _log.warning(
          'Embedded subtitle probe failed: ${await session.getOutput()}',
        );
        return const [];
      }
      final streams = mediaInformation.getStreams();
      final subtitleStreams = streams
          .where((s) => s.getType() == 'subtitle')
          .toList();
      if (subtitleStreams.isEmpty) {
        final types = streams.map((s) => s.getType() ?? 'unknown').join(', ');
        _log.fine(
          'Embedded subtitle probe: 0 subtitle streams (container has [$types])',
        );
      }
      return subtitleStreams.map((s) {
        final tags = s.getTags();
        final raw = tags?['language']?.toString().trim().toLowerCase();
        final language =
            raw == null || raw.isEmpty || raw == 'und' || raw == 'unknown'
            ? null
            : raw;
        return (language: language);
      }).toList();
    } on Object catch (e, st) {
      _log.warning('FFprobe subtitle probe failed', e, st);
      return const [];
    }
  }

  /// Reserves a unique language key for [enjoyTranscriptId] (mutates [used]).
  @visibleForTesting
  static String allocateLanguageCode(String language, Set<String> used) {
    var base = language.isEmpty ? 'und' : language;
    if (!used.contains(base)) {
      used.add(base);
      return base;
    }
    var k = 2;
    while (used.contains('$base-$k')) {
      k++;
    }
    final out = '$base-$k';
    used.add(out);
    return out;
  }

  Future<String?> _loadFfmpegIdentifyStderr(String mediaInput) async {
    final ffmpegExe =
        await (resolveFfmpegExecutable ??
            FfmpegMediaProbe.resolveFfmpegExecutable)();
    if (ffmpegExe != null) {
      return (loadIdentifyStderr ?? FfmpegMediaProbe.loadIdentifyStderr)(
        ffmpegExe,
        mediaInput,
      );
    }
    if (_useFfmpegKit) {
      try {
        final session = await FFmpegKit.execute(
          '-hide_banner -i "$mediaInput"',
        );
        final logs = await session.getLogs();
        return logs.map((l) => l.getMessage()).join('\n');
      } on Object catch (e, st) {
        _log.fine('FFmpegKit identify failed', e, st);
      }
    }
    return null;
  }

  static TranscriptRow _rowFromEncoded({
    required String targetId,
    required String targetTypeDexie,
    required String language,
    required String label,
    required int trackIndex,
    required String timelineJson,
  }) {
    final now = DateTime.now();
    const source = 'user';
    final id = enjoyTranscriptId(
      targetType: targetTypeDexie,
      targetId: targetId,
      language: language,
      source: source,
    );
    return buildTranscriptRow(
      id: id,
      targetType: targetTypeDexie,
      targetId: targetId,
      language: language,
      source: source,
      timelineJson: timelineJson,
      referenceId: 'embedded:$trackIndex',
      label: label,
      trackIndex: trackIndex,
      createdAt: now,
    );
  }

  @visibleForTesting
  static TranscriptRow rowForExtracted({
    required String targetId,
    required String targetTypeDexie,
    required String language,
    required String label,
    required int trackIndex,
    required List<TranscriptLine> lines,
  }) {
    return _rowFromEncoded(
      targetId: targetId,
      targetTypeDexie: targetTypeDexie,
      language: language,
      label: label,
      trackIndex: trackIndex,
      timelineJson: encodeTimelineJson(lines),
    );
  }

  Future<ProcessResult> _execProcess(
    String executable,
    List<String> arguments,
  ) {
    final runner = runFfmpegProcess;
    if (runner != null) return runner(executable, arguments);
    return Process.run(
      executable,
      arguments,
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
  }

  Future<Map<int, String?>> _extractManyAsSrt({
    required String? ffmpegExe,
    required String mediaInput,
    required List<int> streamIndices,
  }) async {
    if (streamIndices.isEmpty) return const {};
    if (streamIndices.length == 1) {
      final idx = streamIndices.first;
      return {
        idx: _useFfmpegKit
            ? await _extractTrackAsSrtFfmpegKit(mediaInput, idx)
            : await _extractTrackAsSrtProcess(ffmpegExe!, mediaInput, idx),
      };
    }

    final batch = _useFfmpegKit
        ? await _extractBatchAsSrtFfmpegKit(mediaInput, streamIndices)
        : await _extractBatchAsSrtProcess(
            ffmpegExe!,
            mediaInput,
            streamIndices,
          );
    if (batch != null) return batch;

    final fallback = <int, String?>{};
    for (final streamIndex in streamIndices) {
      fallback[streamIndex] = _useFfmpegKit
          ? await _extractTrackAsSrtFfmpegKit(mediaInput, streamIndex)
          : await _extractTrackAsSrtProcess(
              ffmpegExe!,
              mediaInput,
              streamIndex,
            );
    }
    return fallback;
  }

  Future<Map<int, String?>?> _extractBatchAsSrtProcess(
    String ffmpegExecutable,
    String filePath,
    List<int> streamIndices,
  ) async {
    final tmpDir = await Directory.systemTemp.createTemp('enjoy_subs_batch_');
    final outPaths = <int, String>{
      for (final idx in streamIndices)
        idx: p.join(tmpDir.path, 'stream_$idx.srt'),
    };
    try {
      final args = <String>[
        '-hide_banner',
        '-nostdin',
        '-y',
        '-i',
        filePath,
        for (final idx in streamIndices) ...[
          '-map',
          '0:s:$idx',
          '-f',
          'srt',
          outPaths[idx]!,
        ],
      ];
      final result = await _execProcess(ffmpegExecutable, args);
      if (result.exitCode != 0) {
        _log.fine(
          'ffmpeg batch subtitle extract failed (exit ${result.exitCode}): '
          '${result.stderr}',
        );
        return null;
      }
      final out = <int, String?>{};
      for (final idx in streamIndices) {
        final f = File(outPaths[idx]!);
        out[idx] = await f.exists() && await f.length() > 0
            ? await f.readAsString(encoding: utf8)
            : null;
      }
      return out;
    } on Object catch (error, stackTrace) {
      _log.warning(
        'Batch embedded subtitle extraction failed',
        error,
        stackTrace,
      );
      return null;
    } finally {
      try {
        if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
      } on Object catch (_) {}
    }
  }

  Future<Map<int, String?>?> _extractBatchAsSrtFfmpegKit(
    String filePath,
    List<int> streamIndices,
  ) async {
    final tmpRoot = await getTemporaryDirectory();
    final batchDir = Directory(
      p.join(
        tmpRoot.path,
        'enjoy_subs_batch_${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    await batchDir.create(recursive: true);
    final outPaths = <int, String>{
      for (final idx in streamIndices)
        idx: p.join(batchDir.path, 'stream_$idx.srt'),
    };
    try {
      final args = <String>[
        '-hide_banner',
        '-y',
        '-i',
        filePath,
        for (final idx in streamIndices) ...[
          '-map',
          '0:s:$idx',
          '-f',
          'srt',
          outPaths[idx]!,
        ],
      ];
      final session = await FFmpegKit.executeWithArguments(args);
      final code = await session.getReturnCode();
      if (!ReturnCode.isSuccess(code)) {
        _log.warning(
          'ffmpeg batch subtitle extract failed: ${await session.getOutput()}',
        );
        return null;
      }
      final out = <int, String?>{};
      for (final idx in streamIndices) {
        final f = File(outPaths[idx]!);
        out[idx] = await f.exists() && await f.length() > 0
            ? await f.readAsString(encoding: utf8)
            : null;
      }
      return out;
    } on Object catch (error, stackTrace) {
      _log.warning(
        'Batch embedded subtitle extraction failed',
        error,
        stackTrace,
      );
      return null;
    } finally {
      try {
        if (await batchDir.exists()) await batchDir.delete(recursive: true);
      } on Object catch (_) {}
    }
  }

  Future<String?> _extractTrackAsSrtProcess(
    String ffmpegExecutable,
    String filePath,
    int streamIndex,
  ) async {
    try {
      final result = await _execProcess(ffmpegExecutable, [
        '-i',
        filePath,
        '-map',
        '0:s:$streamIndex',
        '-f',
        'srt',
        '-',
      ]);
      if (result.exitCode != 0) {
        _log.fine(
          'ffmpeg subtitle extract failed (stream $streamIndex, exit ${result.exitCode}): '
          '${result.stderr}',
        );
        return null;
      }
      return result.stdout as String;
    } on Object catch (error, stackTrace) {
      _log.warning(
        'Embedded subtitle extraction failed for stream $streamIndex',
        error,
        stackTrace,
      );
      return null;
    }
  }

  /// FFmpegKit [Session.getOutput] is log text, not process stdout; `-f srt -`
  /// would be lost on Android/iOS. Write to a temp file and read it back.
  Future<String?> _extractTrackAsSrtFfmpegKit(
    String filePath,
    int streamIndex,
  ) async {
    final tmpDir = await getTemporaryDirectory();
    if (!await tmpDir.exists()) {
      await tmpDir.create(recursive: true);
    }
    final outPath = p.join(
      tmpDir.path,
      'enjoy_subs_${DateTime.now().microsecondsSinceEpoch}_$streamIndex.srt',
    );
    try {
      final session = await FFmpegKit.executeWithArguments([
        '-hide_banner',
        '-y',
        '-i',
        filePath,
        '-map',
        '0:s:$streamIndex',
        '-f',
        'srt',
        outPath,
      ]);
      final code = await session.getReturnCode();
      if (!ReturnCode.isSuccess(code)) {
        _log.warning(
          'ffmpeg subtitle extract failed (stream $streamIndex): '
          '${await session.getOutput()}',
        );
        return null;
      }
      final f = File(outPath);
      if (!await f.exists() || await f.length() == 0) return null;
      return await f.readAsString(encoding: utf8);
    } on Object catch (error, stackTrace) {
      _log.warning(
        'Embedded subtitle extraction failed for stream $streamIndex',
        error,
        stackTrace,
      );
      return null;
    } finally {
      try {
        final f = File(outPath);
        if (await f.exists()) await f.delete();
      } on Object catch (_) {}
    }
  }

  @visibleForTesting
  static String trackLabelFromParts(
    String? title,
    String? language,
    int index,
  ) {
    final parts = <String>[];
    if (title != null && title.isNotEmpty) {
      parts.add(title);
    }
    if (language != null && language.isNotEmpty && language != 'und') {
      parts.add(language.toUpperCase());
    }
    if (parts.isEmpty) parts.add('Track ${index + 1}');
    return parts.join(' · ');
  }
}
