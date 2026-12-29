/// Remote-only row for the Cloud index (not persisted until user adds to library).
library;

import 'package:enjoy_player/data/db/app_database.dart';

class RemoteLibraryItem {
  const RemoteLibraryItem({
    required this.id,
    required this.isVideo,
    required this.title,
    this.thumbnailUrl,
    required this.durationSeconds,
    required this.language,
    this.mediaUrl,
    this.md5,
    this.size,
    required this.provider,
    required this.rawJson,
    this.createdAt,
    this.updatedAt,
    this.audioRow,
    this.videoRow,
  });

  final String id;
  final bool isVideo;
  final String title;
  final String? thumbnailUrl;
  final int durationSeconds;
  final String language;
  final String? mediaUrl;
  final String? md5;
  final int? size;

  /// Row `provider` after server-json normalization (e.g. `user`, `youtube`).
  final String provider;
  final Map<String, dynamic> rawJson;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final AudioRow? audioRow;
  final VideoRow? videoRow;

  DateTime? get effectiveUpdatedAt =>
      updatedAt ??
      audioRow?.updatedAt ??
      videoRow?.updatedAt ??
      _tryParseTimestamp(rawJson['updatedAt']) ??
      _tryParseTimestamp(rawJson['updated_at']);

  DateTime? get effectiveCreatedAt =>
      createdAt ??
      audioRow?.createdAt ??
      videoRow?.createdAt ??
      _tryParseTimestamp(rawJson['createdAt']) ??
      _tryParseTimestamp(rawJson['created_at']);
}

DateTime? _tryParseTimestamp(Object? value) {
  if (value is String && value.isNotEmpty) {
    return DateTime.tryParse(value);
  }
  return null;
}
