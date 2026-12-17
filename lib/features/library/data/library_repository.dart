/// Library write policies for local import, YouTube metadata, row updates,
/// and file relocation, with implementations in separate parts.
library;

import 'dart:async';

import 'package:cross_file/cross_file.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/utils/youtube_video_identity.dart';
import 'package:logging/logging.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/files/app_managed_media_gc.dart';
import 'package:enjoy_player/data/files/file_storage.dart';
import 'package:enjoy_player/data/files/local_media_post_write.dart';
import 'package:enjoy_player/data/files/media_duration_probe.dart';
import 'package:enjoy_player/data/files/media_resolver.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/data/youtube_oembed_api.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:http/http.dart' as http;
import 'package:meta/meta.dart';

part 'library_repository_local_import.dart';
part 'library_repository_youtube_metadata.dart';
part 'library_repository_row_updates.dart';
part 'library_repository_relocate.dart';

typedef YoutubeMetadataPatch = ({String title, String? thumbnailUrl});

class MediaLibraryRepository {
  MediaLibraryRepository(
    AppDatabase db,
    this._storage, {
    this._enqueueSync,
    this._oembedClient,
  }) : _db = db,
       _registry = MediaRegistry(db);

  static final Logger _log = logNamed('library.repository');

  final AppDatabase _db;
  final FileStorage _storage;
  final SyncEnqueueFn? _enqueueSync;
  final http.Client? _oembedClient;

  final MediaRegistry _registry;

  @visibleForTesting
  http.Client? get oembedClient => _oembedClient;

  /// Imports a local file into the signed-in user's library.
  Future<String> importMedia(
    XFile file, {
    required String signedInUserId,
    String contentLanguage = kUnknownMediaLanguageTag,
  }) => _importMedia(
    file,
    signedInUserId: signedInUserId,
    contentLanguage: contentLanguage,
  );

  /// Imports a YouTube video by pasted URL or bare video id.
  Future<String> importYoutubeVideo(
    String rawInput, {
    String? prefetchedTitle,
    String? prefetchedThumbnailUrl,
    String contentLanguage = kUnknownMediaLanguageTag,
  }) => _importYoutubeVideo(
    rawInput,
    prefetchedTitle: prefetchedTitle,
    prefetchedThumbnailUrl: prefetchedThumbnailUrl,
    contentLanguage: contentLanguage,
  );

  /// Re-fetches oEmbed when title/thumbnail are still import placeholders.
  ///
  /// A stored non-placeholder title is kept — the refresh never reverts a
  /// user rename (issue #923); it fills the placeholder and backfills a
  /// missing thumbnail.
  Future<YoutubeMetadataPatch?> refreshYoutubeMetadataIfNeeded(
    String mediaId,
  ) => _refreshYoutubeMetadataIfNeeded(mediaId);

  /// Bumps library-row [updatedAt] so Home "Recent media" ranks recently opened
  /// items without enqueueing a cloud sync update.
  ///
  /// Failures are swallowed (logged) so fire-and-forget callers from
  /// [PlayerController.openMedia] cannot fail tests or tear-down when the DB
  /// is already closed.
  Future<void> touchMediaUpdatedAt(String mediaId) =>
      _touchMediaUpdatedAt(mediaId);

  Future<void> deleteMedia(String id) => _deleteMedia(id);

  /// Updates [title] and/or content [language] on an existing audio or video
  /// row in a single probe, write, and sync enqueue.
  ///
  /// When [title] is provided, it is trimmed and a blank value throws
  /// [FileFailure]. When [language] is provided, it is canonicalized. Unchanged
  /// fields are skipped; video `transcript_fetch_states` are cleared only when
  /// the stored language actually changes.
  Future<void> updateMediaDetails(
    String id, {
    String? title,
    String? language,
  }) => _updateMediaDetails(id, title: title, language: language);

  /// Updates content language on an existing audio or video row.
  Future<void> updateMediaLanguage(String id, String language) =>
      updateMediaDetails(id, language: language);

  /// Renames an existing audio or video row.
  ///
  /// This method owns the input contract: [title] is trimmed, a blank title
  /// throws [FileFailure], a row that already holds the trimmed title is a
  /// no-op, and a missing row throws [FileFailure]. Title changes do not
  /// touch transcript fetch state (unlike [updateMediaLanguage]) — only the
  /// sync queue is notified so other devices pick the new title up.
  Future<void> updateMediaTitle(String id, String title) =>
      updateMediaDetails(id, title: title);

  /// Conditionally sets [language] on a video row when its stored tag is
  /// still unknown (`und` / invalid), returning the canonical tag written or
  /// `null` when skipped. Enqueues a cloud sync update if the row is synced.
  Future<String?> patchVideoLanguageIfUnknown(
    String mediaId,
    String language,
  ) => _patchVideoLanguageIfUnknown(mediaId, language);

  /// Backfills `duration_seconds` when still zero and enqueues a cloud sync
  /// update if the row is already tracked for sync.
  Future<void> patchMediaDurationIfZero(String mediaId, int durationSeconds) =>
      _patchMediaDurationIfZero(mediaId, durationSeconds);

  /// Link or copy a user-picked file when its chunked SHA-256 matches the
  /// row's `md5` field, then set [localUri] for playback on this device.
  Future<void> relocateLocalFile({
    required String mediaId,
    required XFile picked,
  }) => _relocateLocalFile(mediaId: mediaId, picked: picked);
}
