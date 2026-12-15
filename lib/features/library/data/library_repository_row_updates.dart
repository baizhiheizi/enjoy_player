part of 'library_repository.dart';

extension _LibraryRepositoryRowUpdates on MediaLibraryRepository {
  Future<void> _touchMediaUpdatedAt(String mediaId) async {
    try {
      await _registry.touchUpdatedAt(mediaId);
    } on Object catch (e, st) {
      MediaLibraryRepository._log.warning(
        'touchMediaUpdatedAt failed for $mediaId',
        e,
        st,
      );
    }
  }

  Future<void> _deleteMedia(String id) async {
    String? localUri;
    await _db.transaction(() async {
      localUri = await _registry.localUriOf(id);
      final kind = await _registry.deleteById(id);
      if (kind != null) {
        await _enqueueSync?.call(
          MediaRegistry.syncEntityTypeOf(kind),
          id,
          SyncAction.delete,
        );
      }
    });
    await _maybeDeleteAppManagedMedia(localUri);
  }

  Future<void> _maybeDeleteAppManagedMedia(String? fileUri) {
    return deleteAppManagedMediaIfUnreferenced(
      db: _db,
      storage: _storage,
      fileUri: fileUri,
    );
  }

  Future<void> _updateMediaLanguage(String id, String language) async {
    final canonical = canonicalMediaLanguageTag(language);
    final hit = await _registry.probeBoth(id);
    final current = hit.video?.language ?? hit.audio?.language;
    if (hit.video == null && hit.audio == null) {
      throw const FileFailure('Media not found.');
    }
    if (tagsEqual(current!, canonical)) return;
    final kind = await _registry.updateLanguage(id, canonical, probed: hit);
    if (kind == null) throw const FileFailure('Media not found.');
    if (kind == MediaKind.video) {
      await _db.transcriptFetchStateDao.clearForTarget(
        MediaKind.video.dexieTargetType,
        id,
      );
    }
    await _enqueueSync?.call(
      MediaRegistry.syncEntityTypeOf(kind),
      id,
      SyncAction.update,
    );
  }

  Future<void> _updateMediaTitle(String id, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      throw const FileFailure('Title cannot be empty.');
    }
    final hit = await _registry.probeBoth(id);
    final current = hit.video?.title ?? hit.audio?.title;
    if (hit.video == null && hit.audio == null) {
      throw const FileFailure('Media not found.');
    }
    if (current == trimmed) return;
    final kind = await _registry.updateTitle(id, trimmed, probed: hit);
    if (kind == null) throw const FileFailure('Media not found.');
    await _enqueueSync?.call(
      MediaRegistry.syncEntityTypeOf(kind),
      id,
      SyncAction.update,
    );
  }
}
