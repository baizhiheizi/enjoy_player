/// Shared server-JSON to Drift row mappers for audio and video rows.
library;

import 'package:enjoy_player/core/utils/youtube_video_identity.dart';
import 'package:enjoy_player/data/db/app_database.dart';

DateTime? parseIsoDate(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}

DateTime requireIsoDate(Object? value, DateTime fallback) =>
    parseIsoDate(value) ?? fallback;

int durationSecondsFromJson(Map<String, dynamic> json) {
  final v = json['durationSeconds'] ?? json['duration'];
  if (v is int) return v;
  if (v is num) return v.round();
  return 0;
}

AudioRow audioRowFromServerJson(Map<String, dynamic> json) {
  final now = DateTime.now();
  final updatedAt = requireIsoDate(json['updatedAt'], now);
  final createdAt = requireIsoDate(json['createdAt'], updatedAt);
  return AudioRow(
    id: json['id'] as String,
    aid: json['aid'] as String? ?? json['id'] as String,
    provider: json['provider'] as String? ?? 'user',
    title: json['title'] as String? ?? '',
    description: json['description'] as String?,
    thumbnailUrl: json['thumbnailUrl'] as String?,
    durationSeconds: durationSecondsFromJson(json),
    language: json['language'] as String? ?? 'und',
    translationKey: json['translationKey'] as String?,
    sourceText: json['sourceText'] as String?,
    voice: json['voice'] as String?,
    source: json['source'] as String?,
    localUri: null,
    md5: json['md5'] as String?,
    size: json['size'] as int?,
    mediaUrl: json['mediaUrl'] as String?,
    syncStatus: json['syncStatus'] as String? ?? 'synced',
    serverUpdatedAt: parseIsoDate(json['serverUpdatedAt']),
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

VideoRow videoRowFromServerJson(Map<String, dynamic> json) {
  final now = DateTime.now();
  final updatedAt = requireIsoDate(json['updatedAt'], now);
  final createdAt = requireIsoDate(json['createdAt'], updatedAt);
  final vid = json['vid'] as String? ?? json['id'] as String;
  final mediaUrl = json['mediaUrl'] as String?;
  final source = json['source'] as String?;
  final provider = normalizeServerVideoProviderFields(
    rawProvider: json['provider'] as String?,
    vid: vid,
    mediaUrl: mediaUrl,
    source: source,
  );
  return VideoRow(
    id: json['id'] as String,
    vid: vid,
    provider: provider,
    title: json['title'] as String? ?? '',
    description: json['description'] as String?,
    thumbnailUrl: json['thumbnailUrl'] as String?,
    durationSeconds: durationSecondsFromJson(json),
    language: json['language'] as String? ?? 'und',
    source: json['source'] as String?,
    localUri: null,
    md5: json['md5'] as String?,
    size: json['size'] as int?,
    mediaUrl: json['mediaUrl'] as String?,
    syncStatus: json['syncStatus'] as String? ?? 'synced',
    serverUpdatedAt: parseIsoDate(json['serverUpdatedAt']),
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
