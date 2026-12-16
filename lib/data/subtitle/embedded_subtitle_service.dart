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

part 'embedded_subtitle_ffmpeg.dart';
part 'embedded_subtitle_srt.dart';

typedef EmbeddedSubtitleProcessRunner =
    Future<ProcessResult> Function(String executable, List<String> arguments);

final _log = logNamed('EmbeddedSubtitleService');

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

    final nonEmpty =
        <
          ({
            ({int trackListIndex, int streamOrdinal, SubtitleTrack track})
            candidate,
            String srtText,
          })
        >[];
    for (final c in candidates) {
      final srtText = extractedByOrdinal[c.streamOrdinal];
      if (srtText == null || srtText.trim().isEmpty) continue;
      nonEmpty.add((candidate: c, srtText: srtText));
    }

    final parsedPayloads = await _parseCleanAndEncodeBatch([
      for (final item in nonEmpty) item.srtText,
    ]);

    final results = <TranscriptRow>[];
    final seenLanguages = <String>{};
    for (var i = 0; i < nonEmpty.length; i++) {
      final parsed = parsedPayloads[i];
      if (parsed.isEmpty) continue;

      final c = nonEmpty[i].candidate;
      final language = c.track.language ?? 'und';
      if (!seenLanguages.add(language)) continue;

      final label = trackLabelFromParts(
        c.track.title,
        c.track.language,
        c.trackListIndex,
      );
      results.add(
        _rowFromEncodedSubtitle(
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

    final nonEmpty = <({int streamIndex, String srtText})>[];
    for (final i in streamIndices) {
      final srtText = extractedByOrdinal[i];
      if (srtText == null || srtText.trim().isEmpty) {
        _log.warning('Embedded subtitle stream $i produced no SRT text');
        continue;
      }
      nonEmpty.add((streamIndex: i, srtText: srtText));
    }

    final parsedPayloads = await _parseCleanAndEncodeBatch([
      for (final item in nonEmpty) item.srtText,
    ], includeEmptyPreview: true);

    final results = <TranscriptRow>[];
    final seenLanguages = <String>{};

    for (var j = 0; j < nonEmpty.length; j++) {
      final i = nonEmpty[j].streamIndex;
      final parsed = parsedPayloads[j];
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
        _rowFromEncodedSubtitle(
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

  @visibleForTesting
  static TranscriptRow rowForExtracted({
    required String targetId,
    required String targetTypeDexie,
    required String language,
    required String label,
    required int trackIndex,
    required List<TranscriptLine> lines,
  }) {
    return _rowFromEncodedSubtitle(
      targetId: targetId,
      targetTypeDexie: targetTypeDexie,
      language: language,
      label: label,
      trackIndex: trackIndex,
      timelineJson: encodeTimelineJson(lines),
    );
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
