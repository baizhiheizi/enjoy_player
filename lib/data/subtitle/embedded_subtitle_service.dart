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

import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/transcript_row.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:enjoy_player/data/subtitle/transcript_timeline_codec.dart';
import 'subtitle_encoding.dart';
import 'subtitle_parser.dart';
import 'transcript_line.dart';

part 'embedded_subtitle_ffmpeg.dart';
part 'embedded_subtitle_srt.dart';

/// Metadata for a subtitle stream discovered in a local media container.
class EmbeddedSubtitleStreamInfo {
  const EmbeddedSubtitleStreamInfo({
    required this.index,
    this.language,
    this.codec,
    this.title,
    this.isTextSubtitle = true,
  });

  final int index;
  final String? language;
  final String? codec;
  final String? title;
  final bool isTextSubtitle;
}

const Set<String> _kBitmapSubtitleCodecs = <String>{
  'hdmv_pgs_subtitle',
  'pgssub',
  'dvd_subtitle',
  'dvdsub',
  'dvb_subtitle',
  'dvbsub',
  'vobsub',
  'xsub',
  's_hdmv/pgs',
  's_vobsub',
};

bool isTextSubtitleCodec(String? codec) {
  if (codec == null) return true;
  final normalized = codec.trim().toLowerCase();
  if (normalized.isEmpty) return true;
  return !_kBitmapSubtitleCodecs.contains(normalized);
}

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

  /// Probes container subtitle streams (e.g. MKV/MP4) without extracting them.
  Future<List<EmbeddedSubtitleStreamInfo>> probeSubtitleStreams(
    String mediaSourceUri,
  ) async {
    final mediaInput = FfmpegMediaProbe.mediaInputForFfmpeg(mediaSourceUri);
    return _probeSubtitleStreams(mediaInput);
  }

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

    List<EmbeddedSubtitleStreamInfo>? ffmpegKitProbe;
    if (_useFfmpegKit) {
      ffmpegKitProbe = await _probeSubtitleStreams(mediaInput);
      if (ffmpegKitProbe.where((s) => s.isTextSubtitle).isEmpty) {
        if (tracks.isNotEmpty) {
          _log.fine(
            'Embedded extract skipped: container has no text subtitle streams '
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
    List<EmbeddedSubtitleStreamInfo>? subtitleStreams,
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
      for (final stream in probe)
        if (stream.isTextSubtitle &&
            !existingTrackIndices.contains(stream.index))
          stream.index,
    ];
    if (streamIndices.isEmpty) return const [];
    final probeByIndex = <int, EmbeddedSubtitleStreamInfo>{
      for (final stream in probe) stream.index: stream,
    };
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

      final stream = probeByIndex[i];
      var language = stream?.language ?? 'und';
      language = allocateLanguageCode(language, seenLanguages);

      final label = trackLabelFromParts(
        stream?.title,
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
