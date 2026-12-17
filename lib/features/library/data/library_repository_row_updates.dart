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
      if (kind == null) return;
      final targetType = kind.dexieTargetType;
      await _db.transcriptDao.deleteForTarget(targetType, id);
      await _db.transcriptFetchStateDao.clearForTarget(targetType, id);
      await _db.echoSessionDao.deleteForTarget(targetType, id);
      await _enqueueSync?.call(
        MediaRegistry.syncEntityTypeOf(kind),
        id,
        SyncAction.delete,
      );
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

  Future<void> _updateMediaDetails(
    String id, {
    String? title,
    String? language,
  }) async {
    final trimmedTitle = title?.trim();
    if (trimmedTitle != null && trimmedTitle.isEmpty) {
      throw const FileFailure('Title cannot be empty.');
    }
    if (trimmedTitle == null && language == null) return;
    final canonicalLanguage = language == null
        ? null
        : canonicalMediaLanguageTag(language);

    final hit = await _registry.probeBoth(id);
    final video = hit.video;
    final audio = hit.audio;
    if (video == null && audio == null) {
      throw const FileFailure('Media not found.');
    }
    final currentTitle = video?.title ?? audio!.title;
    final currentLanguage = video?.language ?? audio!.language;

    final nextTitle = trimmedTitle != null && trimmedTitle != currentTitle
        ? trimmedTitle
        : null;
    final nextLanguage =
        canonicalLanguage != null &&
            !tagsEqual(currentLanguage, canonicalLanguage)
        ? canonicalLanguage
        : null;
    if (nextTitle == null && nextLanguage == null) return;

    final kind = await _registry.updateDetails(
      id,
      title: nextTitle,
      language: nextLanguage,
      probed: hit,
    );
    if (kind == null) throw const FileFailure('Media not found.');
    if (nextLanguage != null && kind == MediaKind.video) {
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

  Future<String?> _patchVideoLanguageIfUnknown(
    String mediaId,
    String language,
  ) async {
    if (!isValidLanguageTag(language)) return null;
    final canonical = canonicalMediaLanguageTag(language);
    if (isUnknownMediaLanguageTag(canonical)) return null;
    final resolved = matchSupportedTag(kKnownLanguageTags, canonical);
    if (resolved == null) return null;

    final updated = await _registry.patchVideoLanguageIfUnknown(
      mediaId,
      resolved,
    );
    if (!updated) return null;

    final fresh = await _registry.getVideoById(mediaId);
    if (fresh != null) {
      await _enqueueIfSynced(
        entityType: SyncEntityType.video,
        id: mediaId,
        syncStatus: fresh.syncStatus,
      );
    }
    return resolved;
  }

  Future<void> _patchMediaDurationIfZero(
    String mediaId,
    int durationSeconds,
  ) async {
    if (durationSeconds <= 0) return;
    final kind = await _registry.patchDurationIfZero(mediaId, durationSeconds);
    if (kind == null) return;
    final syncStatus = kind == MediaKind.video
        ? (await _registry.getVideoById(mediaId))?.syncStatus
        : (await _registry.getAudioById(mediaId))?.syncStatus;
    await _enqueueIfSynced(
      entityType: MediaRegistry.syncEntityTypeOf(kind),
      id: mediaId,
      syncStatus: syncStatus,
    );
  }

  Future<void> _enqueueIfSynced({
    required SyncEntityType entityType,
    required String id,
    required String? syncStatus,
  }) async {
    final status = syncStatus?.trim();
    if (status == null || status.isEmpty) return;
    await _enqueueSync?.call(entityType, id, SyncAction.update);
  }
}
