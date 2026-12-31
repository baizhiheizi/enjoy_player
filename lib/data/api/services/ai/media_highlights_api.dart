/// Client for `/api/v1/ai/media_highlights` (v2 contiguous segment groups).
library;

import 'dart:convert';

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/core/utils/list_equality.dart';
import 'package:enjoy_player/data/api/rest_api.dart';

const int kMediaHighlightsMaxLines = 1500;
const int kMediaHighlightsMaxBytes = 512 * 1024;
const String kMediaHighlightsRequestVersion = 'v2';
const String kMediaHighlightsSchemaVersion = 'media_highlights:v2';

final class MediaHighlightLineInput {
  const MediaHighlightLineInput({
    required this.index,
    required this.startMs,
    required this.endMs,
    required this.text,
    this.translation,
  });

  final int index;
  final int startMs;
  final int endMs;
  final String text;
  final String? translation;

  JsonMap toJson() {
    final trimmedTranslation = translation?.trim();
    return {
      'index': index,
      'startMs': startMs,
      'endMs': endMs,
      'text': text,
      if (trimmedTranslation != null && trimmedTranslation.isNotEmpty)
        'translation': trimmedTranslation,
    };
  }
}

final class MediaHighlightSegment {
  const MediaHighlightSegment({
    required this.id,
    required this.startCueIndex,
    required this.endCueIndex,
    required this.startMs,
    required this.endMs,
    this.reusableChunk,
    this.note,
  });

  static MediaHighlightSegment? tryFromJson(JsonMap json) {
    final id = (json['id'] ?? '').toString().trim();
    final startCueIndex = intFromJson(
      json['startCueIndex'] ?? json['start_cue_index'],
    );
    final endCueIndex = intFromJson(
      json['endCueIndex'] ?? json['end_cue_index'],
    );
    final startMs = intFromJson(json['startMs'] ?? json['start_ms']);
    final endMs = intFromJson(json['endMs'] ?? json['end_ms']);
    if (id.isEmpty ||
        startCueIndex == null ||
        endCueIndex == null ||
        startMs == null ||
        endMs == null ||
        startCueIndex < 0 ||
        endCueIndex < startCueIndex ||
        startMs < 0 ||
        endMs < startMs) {
      return null;
    }
    final chunkRaw = (json['reusableChunk'] ?? json['reusable_chunk'])
        ?.toString()
        .trim();
    final noteRaw = json['note']?.toString().trim();
    return MediaHighlightSegment(
      id: id,
      startCueIndex: startCueIndex,
      endCueIndex: endCueIndex,
      startMs: startMs,
      endMs: endMs,
      reusableChunk: (chunkRaw != null && chunkRaw.isNotEmpty)
          ? chunkRaw
          : null,
      note: (noteRaw != null && noteRaw.isNotEmpty) ? noteRaw : null,
    );
  }

  final String id;
  final int startCueIndex;
  final int endCueIndex;
  final int startMs;
  final int endMs;
  final String? reusableChunk;
  final String? note;

  int get lineCount => endCueIndex - startCueIndex + 1;

  bool get isMultiLine => endCueIndex > startCueIndex;

  bool get hasInfo =>
      (reusableChunk != null && reusableChunk!.isNotEmpty) ||
      (note != null && note!.isNotEmpty);

  double get startSeconds => startMs / 1000.0;

  double get endSeconds => endMs / 1000.0;

  bool containsCue(int cueIndex) =>
      cueIndex >= startCueIndex && cueIndex <= endCueIndex;

  bool containsMs(int ms) =>
      endMs == startMs ? ms == startMs : (ms >= startMs && ms < endMs);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaHighlightSegment &&
          other.id == id &&
          other.startCueIndex == startCueIndex &&
          other.endCueIndex == endCueIndex &&
          other.startMs == startMs &&
          other.endMs == endMs &&
          other.reusableChunk == reusableChunk &&
          other.note == note;

  @override
  int get hashCode => Object.hash(
    id,
    startCueIndex,
    endCueIndex,
    startMs,
    endMs,
    reusableChunk,
    note,
  );
}

List<MediaHighlightSegment> normalizeMediaHighlightSegments(
  Iterable<MediaHighlightSegment> rawSegments, {
  int? lineCount,
}) {
  final valid = <MediaHighlightSegment>[];
  for (final seg in rawSegments) {
    if (seg.id.isEmpty ||
        seg.startCueIndex < 0 ||
        seg.endCueIndex < seg.startCueIndex ||
        seg.startMs < 0 ||
        seg.endMs < seg.startMs) {
      continue;
    }
    if (lineCount != null && seg.endCueIndex >= lineCount) {
      continue;
    }
    valid.add(seg);
  }
  valid.sort((a, b) {
    final byStartMs = a.startMs.compareTo(b.startMs);
    if (byStartMs != 0) return byStartMs;
    return a.startCueIndex.compareTo(b.startCueIndex);
  });
  final nonOverlapping = <MediaHighlightSegment>[];
  for (final seg in valid) {
    if (nonOverlapping.isNotEmpty) {
      final prev = nonOverlapping.last;
      if (seg.startCueIndex <= prev.endCueIndex || seg.startMs < prev.endMs) {
        continue;
      }
    }
    nonOverlapping.add(seg);
  }
  return List.unmodifiable(nonOverlapping);
}

List<MediaHighlightSegment> groundMediaHighlightSegments(
  List<MediaHighlightSegment> segments,
  int lineCount,
) {
  if (segments.isEmpty || lineCount <= 0) return const [];
  return normalizeMediaHighlightSegments(segments, lineCount: lineCount);
}

final class MediaHighlightsResponse {
  const MediaHighlightsResponse({
    required this.id,
    required this.cacheHit,
    required this.version,
    required this.totalCount,
    required this.segments,
  });

  factory MediaHighlightsResponse.fromJson(JsonMap json) {
    final versionRaw = json['version']?.toString().trim();
    final rawSegments = json['segments'];
    final parsed = <MediaHighlightSegment>[];
    if (rawSegments is List) {
      for (final entry in rawSegments) {
        final map = castJsonObjectOrNull(entry);
        if (map == null) continue;
        final seg = MediaHighlightSegment.tryFromJson(map);
        if (seg != null) parsed.add(seg);
      }
    }
    final segments = normalizeMediaHighlightSegments(parsed);
    final totalRaw = intFromJson(json['totalCount'] ?? json['total_count']);
    return MediaHighlightsResponse(
      id: (json['id'] ?? '').toString(),
      cacheHit: (json['cacheHit'] ?? json['cache_hit']) == true,
      version: (versionRaw != null && versionRaw.isNotEmpty)
          ? versionRaw
          : kMediaHighlightsSchemaVersion,
      totalCount: totalRaw ?? segments.length,
      segments: segments,
    );
  }

  final String id;
  final bool cacheHit;
  final String version;
  final int totalCount;
  final List<MediaHighlightSegment> segments;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MediaHighlightsResponse &&
        other.id == id &&
        other.cacheHit == cacheHit &&
        other.version == version &&
        other.totalCount == totalCount &&
        listEquals(other.segments, segments);
  }

  @override
  int get hashCode =>
      Object.hash(id, cacheHit, version, totalCount, Object.hashAll(segments));
}

final class MediaHighlightsDeleteResponse {
  const MediaHighlightsDeleteResponse({
    required this.deleted,
    required this.id,
  });

  factory MediaHighlightsDeleteResponse.fromJson(JsonMap json) =>
      MediaHighlightsDeleteResponse(
        deleted: json['deleted'] == true,
        id: (json['id'] ?? '').toString(),
      );

  final bool deleted;
  final String id;
}

/// Trims [lines] to at most [maxLines] entries and a UTF-8 JSON body within
/// [maxBytes], preserving order.
List<MediaHighlightLineInput> capMediaHighlightsLines(
  List<MediaHighlightLineInput> lines, {
  required String language,
  String? nativeLanguage,
  int maxLines = kMediaHighlightsMaxLines,
  int maxBytes = kMediaHighlightsMaxBytes,
}) {
  final effectiveNative = nativeLanguage?.trim();
  final baseEnvelope = <String, dynamic>{
    'version': kMediaHighlightsRequestVersion,
    'language': language,
    if (effectiveNative != null && effectiveNative.isNotEmpty)
      'native_language': effectiveNative,
    'lines': const <Object>[],
  };
  var usedBytes = utf8.encode(jsonEncode(baseEnvelope)).length;
  final kept = <MediaHighlightLineInput>[];
  for (final line in lines) {
    if (kept.length >= maxLines) break;
    final serialized = <String, dynamic>{
      'index': line.index,
      'start_ms': line.startMs,
      'end_ms': line.endMs,
      'text': line.text,
      if (line.translation != null && line.translation!.trim().isNotEmpty)
        'translation': line.translation!.trim(),
    };
    final entryBytes =
        utf8.encode(jsonEncode(serialized)).length + (kept.isEmpty ? 0 : 1);
    if (usedBytes + entryBytes > maxBytes) break;
    usedBytes += entryBytes;
    kept.add(line);
  }
  return kept;
}

class MediaHighlightsApi extends RestApi {
  MediaHighlightsApi(super.client);

  static const _path = '/api/v1/ai/media_highlights';

  Future<MediaHighlightsResponse> fetchHighlights({
    required String language,
    String? nativeLanguage,
    required List<MediaHighlightLineInput> lines,
  }) async {
    final trimmedNative = nativeLanguage?.trim();
    final capped = capMediaHighlightsLines(
      lines,
      language: language,
      nativeLanguage: trimmedNative,
    );
    final map = await client.postJson(
      _path,
      body: {
        'version': kMediaHighlightsRequestVersion,
        'language': language,
        if (trimmedNative != null && trimmedNative.isNotEmpty)
          'nativeLanguage': trimmedNative,
        'lines': [for (final line in capped) line.toJson()],
      },
    );
    return MediaHighlightsResponse.fromJson(map);
  }

  Future<MediaHighlightsDeleteResponse> deleteHighlights(String id) async {
    final map = await client.deleteJson('$_path/${Uri.encodeComponent(id)}');
    return MediaHighlightsDeleteResponse.fromJson(map);
  }
}
