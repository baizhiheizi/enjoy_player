/// Artwork helpers scoped to library [Media] rows.
library;

import 'dart:io' show File;

import 'package:enjoy_player/core/utils/local_thumbnail.dart';
import 'package:enjoy_player/core/utils/remote_thumbnail_url.dart';
import 'package:enjoy_player/features/library/domain/media.dart';

/// Network artwork for a library [Media] row (YouTube prefers 16:9 CDN URLs).
String? networkThumbnailForMedia(Media media) {
  return remoteThumbnailForCard(
    media.thumbnailPath,
    youtubeVideoId: media.provider == 'youtube' ? media.contentHash : null,
    mediaUrl: media.mediaUrl,
  );
}

/// Stored thumbnail path a card can render as a local file for [media], or
/// `null` when a remote YouTube URL supersedes local artwork or the path is
/// remote.
String? localThumbnailPathForMedia(Media media) {
  if (media.provider == 'youtube' && networkThumbnailForMedia(media) != null) {
    return null;
  }
  return localThumbnailPathForCard(media.thumbnailPath);
}

/// Local artwork file when not superseded by a better remote YouTube URL.
File? localThumbnailFileForMedia(Media media) {
  return localThumbnailFile(localThumbnailPathForMedia(media));
}

/// Async counterpart of [localThumbnailFileForMedia].
Future<File?> resolveLocalThumbnailFileForMedia(Media media) {
  return resolveLocalThumbnailFile(localThumbnailPathForMedia(media));
}
