part of 'library_repository.dart';

extension _LibraryRepositoryLocalImport on MediaLibraryRepository {
  Future<String> _importMedia(
    XFile file, {
    required String signedInUserId,
    String contentLanguage = kUnknownMediaLanguageTag,
  }) async {
    try {
      if (!isImportableLocalMediaFileName(file.name)) {
        throw const UnsupportedImportFileFailure();
      }
      final result = await _storage.importOrLinkPickedFile(file);
      final kind = isVideoFileName(file.name)
          ? MediaKind.video
          : MediaKind.audio;
      return await _importLocalFile(
        kind: kind,
        result: result,
        signedInUserId: signedInUserId,
        contentLanguage: contentLanguage,
      );
    } on AppFailure {
      rethrow;
    } catch (e, st) {
      Error.throwWithStackTrace(FileFailure('Import failed: $e'), st);
    }
  }

  Future<String> _importLocalFile({
    required MediaKind kind,
    required FileImportResult result,
    required String signedInUserId,
    required String contentLanguage,
  }) async {
    final now = DateTime.now();
    final contentHash = result.contentHashHex;
    final language = canonicalMediaLanguageTag(contentLanguage);
    final isVideo = kind == MediaKind.video;

    final contentKey = isVideo
        ? enjoyLocalVideoVid(
            contentHashHex: contentHash,
            userId: signedInUserId,
          )
        : enjoyLocalAudioAid(
            contentHashHex: contentHash,
            userId: signedInUserId,
          );
    final id = isVideo
        ? enjoyVideoId(vid: contentKey)
        : enjoyAudioId(aid: contentKey);
    final existingVideo = isVideo ? await _registry.getVideoById(id) : null;
    final existingAudio = isVideo ? null : await _registry.getAudioById(id);
    final isUpdate = existingVideo != null || existingAudio != null;
    final previousUri = existingVideo?.localUri ?? existingAudio?.localUri;
    final description =
        existingVideo?.description ?? existingAudio?.description;
    final thumbnailUrl =
        existingVideo?.thumbnailUrl ?? existingAudio?.thumbnailUrl;
    final durationSeconds =
        existingVideo?.durationSeconds ?? existingAudio?.durationSeconds ?? 0;
    final source = existingVideo?.source ?? existingAudio?.source;
    final mediaUrl = existingVideo?.mediaUrl ?? existingAudio?.mediaUrl;
    final serverUpdatedAt =
        existingVideo?.serverUpdatedAt ?? existingAudio?.serverUpdatedAt;
    final createdAt =
        existingVideo?.createdAt ?? existingAudio?.createdAt ?? now;

    if (isVideo) {
      await _registry.upsertVideo(
        VideoRow(
          id: id,
          vid: contentKey,
          provider: 'user',
          title: result.title,
          description: description,
          thumbnailUrl: thumbnailUrl,
          durationSeconds: durationSeconds,
          language: language,
          source: source,
          localUri: result.fileUri,
          bookmarkData: result.bookmarkData,
          md5: contentHash,
          size: result.fileSize,
          localMtimeMs: result.mtimeMs,
          mediaUrl: mediaUrl,
          syncStatus: 'pending',
          serverUpdatedAt: serverUpdatedAt,
          createdAt: createdAt,
          updatedAt: now,
        ),
      );
    } else {
      await _registry.upsertAudio(
        AudioRow(
          id: id,
          aid: contentKey,
          provider: 'user',
          title: result.title,
          description: description,
          thumbnailUrl: thumbnailUrl,
          durationSeconds: durationSeconds,
          language: language,
          translationKey: existingAudio?.translationKey,
          sourceText: existingAudio?.sourceText,
          voice: existingAudio?.voice,
          source: source,
          localUri: result.fileUri,
          bookmarkData: result.bookmarkData,
          md5: contentHash,
          size: result.fileSize,
          localMtimeMs: result.mtimeMs,
          mediaUrl: mediaUrl,
          syncStatus: 'pending',
          serverUpdatedAt: serverUpdatedAt,
          createdAt: createdAt,
          updatedAt: now,
        ),
      );
    }

    return finalizeLocalMediaWrite(
      db: _db,
      storage: _storage,
      id: id,
      entityType: MediaRegistry.syncEntityTypeOf(kind),
      previousUri: previousUri,
      currentUri: result.fileUri,
      durationProbeInput: result.fileUri,
      isUpdate: isUpdate,
      enqueueSync: _enqueueSync,
    );
  }
}
