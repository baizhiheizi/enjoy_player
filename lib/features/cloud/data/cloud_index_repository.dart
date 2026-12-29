/// Fetches remote audio/video index pages (metadata only; no Drift writes).
library;

import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/features/cloud/domain/cloud_pagination.dart';
import 'package:enjoy_player/features/cloud/domain/cloud_sort_order.dart';
import 'package:enjoy_player/features/cloud/domain/remote_library_item.dart';
import 'package:enjoy_player/features/sync/data/sync_serializers.dart';

class CloudIndexRepository {
  CloudIndexRepository({required this._audioApi, required this._videoApi});

  final AudioApi _audioApi;
  final VideoApi _videoApi;

  static const pageSize = kCloudIndexPageSize;

  Future<List<RemoteLibraryItem>> fetchAudios({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    final raw = await _audioApi.audios(
      limit: pageSize,
      page: page,
      sort: sortOrder.sortParam,
      direction: sortOrder.directionParam,
    );
    return raw.where(_isActiveRow).map(_audioToItem).toList();
  }

  Future<List<RemoteLibraryItem>> fetchVideos({
    int page = 1,
    CloudSortOrder sortOrder = CloudSortOrder.defaultOrder,
  }) async {
    final raw = await _videoApi.videos(
      limit: pageSize,
      page: page,
      sort: sortOrder.sortParam,
      direction: sortOrder.directionParam,
      includeDeleted: false,
    );
    return raw.where(_isActiveRow).map(_videoToItem).toList();
  }

  static bool _isActiveRow(Map<String, dynamic> m) {
    final deletedAt = m['deletedAt'];
    if (deletedAt == null) return true;
    return deletedAt is String && deletedAt.trim().isEmpty;
  }

  RemoteLibraryItem _audioToItem(Map<String, dynamic> m) {
    final row = audioRowFromServerJson(m);
    return RemoteLibraryItem(
      id: row.id,
      isVideo: false,
      title: row.title,
      thumbnailUrl: row.thumbnailUrl,
      durationSeconds: row.durationSeconds,
      language: row.language,
      mediaUrl: row.mediaUrl,
      md5: row.md5,
      size: row.size,
      provider: row.provider,
      rawJson: m,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      audioRow: row,
    );
  }

  RemoteLibraryItem _videoToItem(Map<String, dynamic> m) {
    final row = videoRowFromServerJson(m);
    return RemoteLibraryItem(
      id: row.id,
      isVideo: true,
      title: row.title,
      thumbnailUrl: row.thumbnailUrl,
      durationSeconds: row.durationSeconds,
      language: row.language,
      mediaUrl: row.mediaUrl,
      md5: row.md5,
      size: row.size,
      provider: row.provider,
      rawJson: m,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      videoRow: row,
    );
  }
}
