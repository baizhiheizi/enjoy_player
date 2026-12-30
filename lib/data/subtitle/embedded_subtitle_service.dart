/// Extracts embedded subtitle tracks from a media file using ffmpeg.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffprobe_kit.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:media_kit/media_kit.dart' show SubtitleTrack;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/transcript_row.dart';
import 'package:enjoy_player/data/files/ffmpeg_argv_runner.dart';
import 'package:enjoy_player/data/files/ffmpeg_media_probe.dart';
import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:enjoy_player/data/subtitle/subtitle_parser.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/data/subtitle/transcript_timeline_codec.dart';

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

typedef EmbeddedSubtitleKitRunner =
    Future<FfmpegRunResult> Function({
      required List<String> args,
      required String failLabel,
      Duration? timeout,
      FfmpegCancellation? cancellation,
    });

typedef EmbeddedSubtitleProbeRunner =
    Future<List<EmbeddedSubtitleStreamInfo>> Function(String mediaInput);

typedef _ExtractedTrackSpec = ({
  int streamOrdinal,
  int labelIndex,
  String? title,
  String? language,
});

final _log = logNamed('EmbeddedSubtitleService');

class EmbeddedSubtitleService {
  const EmbeddedSubtitleService({
    this.resolveFfmpegExecutable,
    this.runFfmpegProcess,
    this.runFfmpegKit,
    this.probeStreams,
    this.loadIdentifyStderr,
    this.runsFfmpegKitOverride,
    this.timeout = kFfmpegDefaultTimeout,
    this.cancellation,
  });

  final Future<String?> Function()? resolveFfmpegExecutable;
  final EmbeddedSubtitleProcessRunner? runFfmpegProcess;
  final EmbeddedSubtitleKitRunner? runFfmpegKit;
  final EmbeddedSubtitleProbeRunner? probeStreams;
  final Future<String?> Function(String executable, String mediaInput)?
  loadIdentifyStderr;
  final bool? runsFfmpegKitOverride;
  final Duration timeout;
  final FfmpegCancellation? cancellation;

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

    final specs = <_ExtractedTrackSpec>[];

    /// `media_kit` prepends [auto] and [no] entries; `-map 0:s:N` is N-th
    /// **subtitle** stream in the file (0-based), not the list index.
    var ffmpegSubtitleOrdinal = 0;
    for (var i = 0; i < tracks.length; i++) {
      final track = tracks[i];
      if (track.id == 'auto' || track.id == 'no') continue;
      if (track.uri || track.data) continue;
      if (!existingTrackIndices.contains(ffmpegSubtitleOrdinal)) {
        specs.add((
          streamOrdinal: ffmpegSubtitleOrdinal,
          labelIndex: i,
          title: track.title,
          language: track.language,
        ));
      }
      ffmpegSubtitleOrdinal++;
    }

    final extractedByOrdinal = await _extractManyAsSrt(
      ffmpegExe: ffmpegExe,
      mediaInput: mediaInput,
      streamIndices: [for (final spec in specs) spec.streamOrdinal],
    );

    final results = await _buildRowsFromExtractedSrt(
      targetId: targetId,
      targetTypeDexie: targetTypeDexie,
      specs: specs,
      extractedByOrdinal: extractedByOrdinal,
      disambiguateLanguages: false,
      logEmptyStreams: false,
    );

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

    final specs = <_ExtractedTrackSpec>[
      for (final stream in probe)
        if (stream.isTextSubtitle &&
            !existingTrackIndices.contains(stream.index))
          (
            streamOrdinal: stream.index,
            labelIndex: stream.index,
            title: stream.title,
            language: stream.language,
          ),
    ];
    if (specs.isEmpty) return const [];

    final extractedByOrdinal = await _extractManyAsSrt(
      ffmpegExe: ffmpegExe,
      mediaInput: mediaInput,
      streamIndices: [for (final spec in specs) spec.streamOrdinal],
    );

    return _buildRowsFromExtractedSrt(
      targetId: targetId,
      targetTypeDexie: targetTypeDexie,
      specs: specs,
      extractedByOrdinal: extractedByOrdinal,
      disambiguateLanguages: true,
      logEmptyStreams: true,
    );
  }

  Future<List<TranscriptRow>> _buildRowsFromExtractedSrt({
    required String targetId,
    required String targetTypeDexie,
    required List<_ExtractedTrackSpec> specs,
    required Map<int, String?> extractedByOrdinal,
    required bool disambiguateLanguages,
    required bool logEmptyStreams,
  }) async {
    final nonEmpty = <({_ExtractedTrackSpec spec, String srtText})>[];
    for (final spec in specs) {
      final srtText = extractedByOrdinal[spec.streamOrdinal];
      if (srtText == null || srtText.trim().isEmpty) {
        if (logEmptyStreams) {
          _log.warning(
            'Embedded subtitle stream ${spec.streamOrdinal} produced no SRT text',
          );
        }
        continue;
      }
      nonEmpty.add((spec: spec, srtText: srtText));
    }

    final parsedPayloads = await _parseCleanAndEncodeBatch([
      for (final item in nonEmpty) item.srtText,
    ], includeEmptyPreview: logEmptyStreams);

    final results = <TranscriptRow>[];
    final seenLanguages = <String>{};
    for (var i = 0; i < nonEmpty.length; i++) {
      final parsed = parsedPayloads[i];
      final spec = nonEmpty[i].spec;
      if (parsed.isEmpty) {
        if (logEmptyStreams) {
          _log.warning(
            'Embedded subtitle stream ${spec.streamOrdinal} parsed to 0 cues. '
            'Preview: ${parsed.emptyPreview}',
          );
        }
        continue;
      }

      final rawLanguage = spec.language ?? 'und';
      final String language;
      final String? labelLanguage;
      if (disambiguateLanguages) {
        language = allocateLanguageCode(rawLanguage, seenLanguages);
        labelLanguage = language == 'und' ? null : language;
      } else {
        language = rawLanguage;
        if (!seenLanguages.add(language)) continue;
        labelLanguage = spec.language;
      }

      final label = trackLabelFromParts(
        spec.title,
        labelLanguage,
        spec.labelIndex,
      );
      results.add(
        _rowFromEncodedSubtitle(
          targetId: targetId,
          targetTypeDexie: targetTypeDexie,
          language: language,
          label: label,
          trackIndex: spec.streamOrdinal,
          timelineJson: parsed.timelineJson,
        ),
      );
    }
    return results;
  }

  /// Reserves a unique language key for [enjoyTranscriptId] (mutates [used]).
  @visibleForTesting
  static String allocateLanguageCode(String language, Set<String> used) {
    final base = language.isEmpty ? 'und' : language;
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
