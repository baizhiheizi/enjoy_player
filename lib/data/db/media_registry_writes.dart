part of 'media_registry.dart';

mixin MediaRegistryWrites {
  AppDatabase get _db;

  /// Insert-or-replace write choke points. Row construction stays with the
  /// caller (the two tables have different columns); only the write crosses
  /// here so every `videos` / `audios` mutation has one owner.
  Future<void> upsertVideo(VideoRow row) => _db.videoDao.insertRow(row);

  /// See [upsertVideo].
  Future<void> upsertAudio(AudioRow row) => _db.audioDao.insertRow(row);

  /// Deletes [id] from whichever table holds it (video first).
  ///
  /// Returns the kind deleted so the caller can enqueue the matching sync
  /// entity, or `null` when neither table holds [id].
  Future<MediaKind?> deleteById(String id) async {
    if (await _db.videoDao.deleteId(id) > 0) return MediaKind.video;
    if (await _db.audioDao.deleteId(id) > 0) return MediaKind.audio;
    return null;
  }

  /// Bumps `updatedAt` on whichever table holds [id] so Home "Recent media"
  /// can resurface the row. No-op when [id] is unknown; no sync enqueue.
  Future<void> touchUpdatedAt(String id) async {
    if (await _db.videoDao.touchUpdatedAt(id) > 0) return;
    await _db.audioDao.touchUpdatedAt(id);
  }

  /// Sets display [title] and/or content [language] on whichever table holds
  /// [id] (video first), bumping `updatedAt`.
  ///
  /// Both values are written verbatim — trimming, canonicalization, and
  /// no-op guards are caller policy. Returns the kind updated, or `null` when
  /// neither table holds [id] or neither field is provided.
  Future<MediaKind?> updateDetails(
    String id, {
    String? title,
    String? language,
    ({VideoRow? video, AudioRow? audio})? probed,
  }) {
    if (title == null && language == null) {
      return Future<MediaKind?>.value(null);
    }
    return _updateFirstHit(
      probed: probed,
      video: () =>
          _db.videoDao.updateDetails(id: id, title: title, language: language),
      audio: () =>
          _db.audioDao.updateDetails(id: id, title: title, language: language),
    );
  }

  /// Sets the content language on whichever table holds [id] (video first).
  ///
  /// Writes [language] verbatim — canonicalization and the "already that
  /// language, skip the write + sync" guard are caller policy. Returns the
  /// kind updated, or `null` when neither table holds [id]. Transcript
  /// fetch-state clearing deliberately stays outside the registry: it touches
  /// the `transcript_fetch_states` table, and the registry spans only
  /// `videos` / `audios`.
  Future<MediaKind?> updateLanguage(
    String id,
    String language, {
    ({VideoRow? video, AudioRow? audio})? probed,
  }) => updateDetails(id, language: language, probed: probed);

  /// Writes the display title on whichever table holds [id] (video first),
  /// bumping `updatedAt`.
  ///
  /// Like [updateLanguage], [title] is written verbatim — trimming and the
  /// "already that title, skip the write + sync" guard are caller policy.
  /// Returns the kind updated, or `null` when neither table holds [id].
  Future<MediaKind?> updateTitle(
    String id,
    String title, {
    ({VideoRow? video, AudioRow? audio})? probed,
  }) => updateDetails(id, title: title, probed: probed);

  Future<MediaKind?> _updateFirstHit({
    ({VideoRow? video, AudioRow? audio})? probed,
    required Future<int> Function() video,
    required Future<int> Function() audio,
  }) async {
    if (probed != null) {
      if (probed.video != null) {
        await video();
        return MediaKind.video;
      }
      if (probed.audio != null) {
        await audio();
        return MediaKind.audio;
      }
      return null;
    }
    if (await video() > 0) return MediaKind.video;
    if (await audio() > 0) return MediaKind.audio;
    return null;
  }

  /// Persists a (re)located local file — `localUri` plus its trust metadata
  /// ([bookmarkData], [size], [mtimeMs]) — onto the row holding [id] (video
  /// first), bumping `updatedAt`.
  ///
  /// All four fields are applied, `null` included (a relocate without a
  /// security-scoped bookmark must clear a stale one). Returns the kind
  /// updated, or `null` when neither table holds [id].
  Future<MediaKind?> updateLocalFile(
    String id, {
    required String localUri,
    required Uint8List? bookmarkData,
    required int? size,
    required int? mtimeMs,
  }) => _updateFirstHit(
    video: () => _db.videoDao.updateLocalFileFields(
      id: id,
      localUri: localUri,
      bookmarkData: bookmarkData,
      size: size,
      mtimeMs: mtimeMs,
    ),
    audio: () => _db.audioDao.updateLocalFileFields(
      id: id,
      localUri: localUri,
      bookmarkData: bookmarkData,
      size: size,
      mtimeMs: mtimeMs,
    ),
  );

  /// One-off duration backfill: patches `durationSeconds` (bumping
  /// `updatedAt`) on whichever table holds [id] **when the stored duration is
  /// still zero** — the shared write-after-read of the ffmpeg probe
  /// (`media_duration_probe.dart`) and the engine duration listener
  /// (`player_position_tracker.dart`).
  ///
  /// Returns the kind patched, or `null` when the row is missing or already
  /// has a non-zero duration (first writer wins).
  ///
  /// Dispatches to the per-table `setDurationIfZero` DAO methods so the
  /// "still zero?" guard is a `WHERE duration_seconds = 0` clause — the
  /// conditional update is race-free (two concurrent callers cannot
  /// double-write each other's snapshots) and preserves any unrelated
  /// fields a parallel writer may have changed.
  Future<MediaKind?> patchDurationIfZero(String id, int durationSeconds) async {
    if (await _db.videoDao.existsById(id)) {
      return await _db.videoDao.setDurationIfZero(id, durationSeconds)
          ? MediaKind.video
          : null;
    }
    if (await _db.audioDao.existsById(id)) {
      return await _db.audioDao.setDurationIfZero(id, durationSeconds)
          ? MediaKind.audio
          : null;
    }
    return null;
  }

  /// Conditionally sets [language] on the video row holding [id] only when the
  /// stored language is still unknown.
  Future<bool> patchVideoLanguageIfUnknown(String id, String language) =>
      _db.videoDao.setLanguageIfUnknown(id, language);

  /// Clears Craft provenance (`provider = 'craft'` → `'user'`) on the audio row
  /// holding [id], returning `true` when updated.
  Future<bool> clearAudioCraftProvenance(String id) =>
      _db.audioDao.clearCraftProvenance(id);

  /// Writes a captured poster thumbnail onto a video row (video-only write —
  /// poster capture has no audio counterpart). Bumps `updatedAt`.
  Future<void> updateVideoThumbnail(String id, String absoluteThumbPath) =>
      _db.videoDao.updateLocalThumbnail(id, absoluteThumbPath);

  /// Patches oEmbed-resolved YouTube `title` / `thumbnailUrl` onto the video
  /// row (video-only write — YouTube rows live only in `videos`, so there is
  /// no audio counterpart to dispatch). Bumps `updatedAt`.
  ///
  /// A `null` [thumbnailUrl] leaves the stored thumbnail untouched (only the
  /// title is refreshed) — matching `VideoDao.updateYoutubeMetadata`.
  Future<void> updateYoutubeMetadata({
    required String id,
    required String title,
    String? thumbnailUrl,
  }) => _db.videoDao.updateYoutubeMetadata(
    id: id,
    title: title,
    thumbnailUrl: thumbnailUrl,
  );

  Future<bool> markAudioSyncPending(String id) =>
      _db.audioDao.markSyncPending(id);

  Future<bool> markVideoSyncPending(String id) =>
      _db.videoDao.markSyncPending(id);
}
