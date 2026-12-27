/// Client for `/api/v1/ai/media_highlights`.
library;

import 'dart:convert';

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/core/utils/list_equality.dart';
import 'package:enjoy_player/data/api/rest_api.dart';

const int kMediaHighlightsMaxLines = 1500;
const int kMediaHighlightsMaxBytes = 512 * 1024;
const int kMediaHighlightsBatchSize = 3;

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

final class MediaHighlightItem {
  const MediaHighlightItem({
    required this.id,
    required this.cueIndex,
    required this.startMs,
    required this.endMs,
    required this.text,
    this.translation,
    this.reusableChunk,
    this.difficulty,
    this.note,
  });

  factory MediaHighlightItem.fromJson(JsonMap json) {
    final translationRaw = json['translation']?.toString().trim();
    final chunkRaw = (json['reusableChunk'] ?? json['reusable_chunk'])
        ?.toString()
        .trim();
    final difficultyRaw = json['difficulty']?.toString().trim();
    final noteRaw = json['note']?.toString().trim();
    return MediaHighlightItem(
      id: (json['id'] ?? '').toString(),
      cueIndex: intFromJson(json['cueIndex'] ?? json['cue_index']) ?? 0,
      startMs: intFromJson(json['startMs'] ?? json['start_ms']) ?? 0,
      endMs: intFromJson(json['endMs'] ?? json['end_ms']) ?? 0,
      text: (json['text'] ?? '').toString(),
      translation: (translationRaw != null && translationRaw.isNotEmpty)
          ? translationRaw
          : null,
      reusableChunk: (chunkRaw != null && chunkRaw.isNotEmpty)
          ? chunkRaw
          : null,
      difficulty: (difficultyRaw != null && difficultyRaw.isNotEmpty)
          ? difficultyRaw
          : null,
      note: (noteRaw != null && noteRaw.isNotEmpty) ? noteRaw : null,
    );
  }

  final String id;
  final int cueIndex;
  final int startMs;
  final int endMs;
  final String text;
  final String? translation;
  final String? reusableChunk;
  final String? difficulty;
  final String? note;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MediaHighlightItem &&
          other.id == id &&
          other.cueIndex == cueIndex &&
          other.startMs == startMs &&
          other.endMs == endMs &&
          other.text == text &&
          other.translation == translation &&
          other.reusableChunk == reusableChunk &&
          other.difficulty == difficulty &&
          other.note == note;

  @override
  int get hashCode => Object.hash(
    id,
    cueIndex,
    startMs,
    endMs,
    text,
    translation,
    reusableChunk,
    difficulty,
    note,
  );
}

final class MediaHighlightsResponse {
  const MediaHighlightsResponse({
    required this.id,
    required this.cacheHit,
    required this.totalCount,
    required this.batchSize,
    required this.groups,
  });

  factory MediaHighlightsResponse.fromJson(JsonMap json) {
    final batchRaw = intFromJson(json['batchSize'] ?? json['batch_size']);
    final batchSize = (batchRaw != null && batchRaw > 0)
        ? batchRaw
        : kMediaHighlightsBatchSize;
    final rawGroups = json['groups'];
    final groups = <List<MediaHighlightItem>>[];
    if (rawGroups is List) {
      for (final group in rawGroups) {
        if (group is! List) continue;
        final items = <MediaHighlightItem>[];
        for (final entry in group) {
          final map = castJsonObjectOrNull(entry);
          if (map == null) continue;
          final item = MediaHighlightItem.fromJson(map);
          if (item.id.isEmpty || item.text.trim().isEmpty) continue;
          items.add(item);
        }
        if (items.isNotEmpty) groups.add(List.unmodifiable(items));
      }
    }
    final flatCount = groups.fold<int>(0, (sum, g) => sum + g.length);
    final totalRaw = intFromJson(json['totalCount'] ?? json['total_count']);
    return MediaHighlightsResponse(
      id: (json['id'] ?? '').toString(),
      cacheHit: (json['cacheHit'] ?? json['cache_hit']) == true,
      totalCount: totalRaw ?? flatCount,
      batchSize: batchSize,
      groups: List.unmodifiable(groups),
    );
  }

  final String id;
  final bool cacheHit;
  final int totalCount;
  final int batchSize;
  final List<List<MediaHighlightItem>> groups;

  List<MediaHighlightItem> get allItems => [
    for (final group in groups) ...group,
  ];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! MediaHighlightsResponse ||
        other.id != id ||
        other.cacheHit != cacheHit ||
        other.totalCount != totalCount ||
        other.batchSize != batchSize ||
        other.groups.length != groups.length) {
      return false;
    }
    for (var i = 0; i < groups.length; i++) {
      if (!listEquals(other.groups[i], groups[i])) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    cacheHit,
    totalCount,
    batchSize,
    Object.hashAll([for (final g in groups) Object.hashAll(g)]),
  );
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
