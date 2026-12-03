part of 'library_repository.dart';

extension _LibraryRepositoryRelocate on MediaLibraryRepository {
  Future<void> _relocateLocalFile({
    required String mediaId,
    required XFile picked,
  }) async {
    try {
      final hit = await _registry.probeBoth(mediaId);
      final video = hit.video;
      final audio = hit.audio;
      if (video == null && audio == null) {
        throw const FileFailure('Media not found.');
      }
      final kind = video != null ? MediaKind.video : MediaKind.audio;
      await _relocateLinkedFile(
        mediaId: mediaId,
        md5: video?.md5 ?? audio?.md5,
        previousUri: video?.localUri ?? audio?.localUri,
        kind: kind,
        picked: picked,
        persist: (result) async {
          await _registry.updateLocalFile(
            mediaId,
            localUri: result.fileUri,
            bookmarkData: result.bookmarkData,
            size: result.fileSize,
            mtimeMs: result.mtimeMs,
          );
        },
      );
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      Error.throwWithStackTrace(FileFailure('Relocate failed: $e'), st);
    }
  }

  Future<void> _relocateLinkedFile({
    required String mediaId,
    required String? md5,
    required String? previousUri,
    required MediaKind kind,
    required XFile picked,
    required Future<void> Function(FileImportResult result) persist,
  }) async {
    final hash = md5;
    if (hash == null || hash.isEmpty) {
      throw const FileFailure(
        'Cannot locate file: this item has no content fingerprint.',
      );
    }
    final result = await _storage.importOrLinkPickedFile(
      picked,
      expectedHashHex: hash,
    );
    await persist(result);
    if (previousUri != null && previousUri != result.fileUri) {
      await _maybeDeleteAppManagedMedia(previousUri);
    }
    await _enqueueSync?.call(
      MediaRegistry.syncEntityTypeOf(kind),
      mediaId,
      SyncAction.update,
    );
  }
}
