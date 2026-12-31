/// Local transcript repository: track watching, resolution on open, cloud /
/// YouTube fetching, subtitle import, and auto-translate track management.
///
/// This file is the API surface: the class declaration with every public
/// member plus the module-private helpers shared by the part files. All
/// behavior lives in private part extensions on [TranscriptRepository]
/// (`_TranscriptRepositoryLines`, `_TranscriptRepositoryResolve`,
/// `_TranscriptRepositoryCloudFetch`, `_TranscriptRepositoryTracks`,
/// `_TranscriptRepositorySubtitleImport`,
/// `_TranscriptRepositoryAutoTranslate`, `_TranscriptRepositoryYoutubeFetch`,
/// `_TranscriptRepositoryYoutubeWorkerCache`); every public member forwards
/// to its extension body so fakes can override any part of the surface.
library;

import 'dart:async';
import 'dart:isolate';

import 'package:cross_file/cross_file.dart';
import 'package:drift/drift.dart' show Value;
import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_failure_reason.dart';
import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/media/playable_source.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/core/utils/youtube_video_identity.dart';
import 'package:enjoy_player/data/api/services/ai/youtube_transcripts_api.dart';
import 'package:enjoy_player/data/api/services/transcript_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/db/media_target_resolver.dart';
import 'package:enjoy_player/data/db/transcript_row.dart';
import 'package:enjoy_player/data/files/local_uri_trust.dart';
import 'package:enjoy_player/data/files/security_scoped_bookmark.dart';
import 'package:enjoy_player/data/subtitle/embedded_subtitle_service.dart';
import 'package:enjoy_player/data/subtitle/subtitle_encoding.dart';
import 'package:enjoy_player/data/subtitle/subtitle_parser.dart';
import 'package:enjoy_player/data/subtitle/subtitle_preparation.dart';
import 'package:enjoy_player/data/subtitle/transcript_timeline_codec.dart';
import 'package:enjoy_player/domain/subtitle/subtitle_filename.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/sync/data/sync_queue_snapshot.dart';
import 'package:enjoy_player/features/sync/domain/sync_queue_job.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/transcript/data/auto_translate_write_buffer.dart';
import 'package:enjoy_player/features/transcript/data/sidecar_subtitle_discovery.dart';
import 'package:enjoy_player/features/transcript/data/transcript_primary_selector.dart';
import 'package:enjoy_player/features/transcript/data/transcript_timeline_parse.dart';
import 'package:enjoy_player/features/transcript/data/youtube_caption_fetcher.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_content.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_track.dart';
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:media_kit/media_kit.dart' as mk;
import 'package:path/path.dart' as p;

part 'transcript_repository_auto_translate.dart';
part 'transcript_repository_cloud_fetch.dart';
part 'transcript_repository_lines.dart';
part 'transcript_repository_resolve.dart';
part 'transcript_repository_shared.dart';
part 'transcript_repository_subtitle_import.dart';
part 'transcript_repository_tracks.dart';
part 'transcript_repository_youtube_fetch.dart';
part 'transcript_repository_youtube_worker_cache.dart';

typedef BackfillVideoLanguageFn = Future<String?> Function(
  String mediaId,
  String language,
);

/// Owns transcript rows for a media target: watching tracks, resolving the
/// primary transcript on open, fetching cloud / YouTube transcripts,
/// importing subtitles, and managing active tracks.
class TranscriptRepository {
  TranscriptRepository(
    this._db, {
    this._transcriptApi,
    this._youtubeTranscripts,
    this._youtubeFetcher,
    SyncEnqueueJobFn? enqueueJob,
    this._backfillVideoLanguage,
    EmbeddedSubtitleService? embeddedSubtitleService,
    this._readSidecarBytes,
  }) : _enqueueSyncJob = enqueueJob,
       _embeddedSubtitleService =
           embeddedSubtitleService ?? const EmbeddedSubtitleService();

  final AppDatabase _db;
  final TranscriptApi? _transcriptApi;
  final YoutubeTranscriptsClient? _youtubeTranscripts;
  final YoutubeCaptionFetcher? _youtubeFetcher;
  final EmbeddedSubtitleService _embeddedSubtitleService;
  final Future<Uint8List> Function(String path)? _readSidecarBytes;

  /// Job-shaped sync enqueue seam entry (issue #749) — injected through the
  /// named `enqueueJob` parameter (never a positional: seam wiring mistakes
  /// must be un-transposable), wired in production by
  /// `transcriptRepositoryProvider` (`syncEnqueueJobProvider`); `null` only
  /// in tests that never reach the durable worker-upload retry — reaching
  /// that path with a null seam throws `StateError`, never a silent drop.
  final SyncEnqueueJobFn? _enqueueSyncJob;

  /// Conditional video-language backfill after YouTube caption resolution,
  /// wired in production by `transcriptRepositoryProvider` to
  /// `MediaLibraryRepository.patchVideoLanguageIfUnknown`.
  final BackfillVideoLanguageFn? _backfillVideoLanguage;

  final TranscriptTimelineCache _linesCache = TranscriptTimelineCache();

  late final AutoTranslateWriteBuffer _autoTranslateBuffer =
      AutoTranslateWriteBuffer(applyLines: _applyAutoTranslateLines, log: _log);

  /// Cancels any pending auto-translate debounce timer and triggers a guarded
  /// final flush.
  void dispose() => _autoTranslateBuffer.dispose();

  /// Decodes [row.timelineJson] with memoization on `(id, revision)` via the
  /// timeline codec's cache (issue #766; revision key: issue #810 D5) — the
  /// one decode home shared with Craft enrichment and the player's line
  /// controls. Buffered auto-translate line writes are overlaid on top, so
  /// every reader sees the logical state, not just the flushed row.
  List<TranscriptLine> linesForRow(TranscriptRow row) =>
      _linesForRow(row, _revisionOf(row));

  /// [linesForRow] with the [kPreloadTimelineJsonBytes] background pre-decode,
  /// so a first-touch decode of a large timeline also stays off the UI
  /// isolate — the gated/memoized path shared with the Craft edit source.
  Future<List<TranscriptLine>> linesForRowPreloaded(TranscriptRow row) async {
    final revision = _revisionOf(row);
    await _preloadLinesForRow(row, revision);
    return _linesForRow(row, revision);
  }

  /// Reactive lines for the active primary (shadow-reading) transcript.
  ///
  /// When [targetTypeFuture] is provided it replaces the per-watch
  /// `dexieTargetTypeForId` probe, so callers sharing one resolution (the
  /// per-open riverpod family) pay the lookup once instead of per watch.
  Stream<List<TranscriptLine>> watchPrimaryLines(
    String mediaId, {
    Future<String?>? targetTypeFuture,
  }) => _watchLines(mediaId, primary: true, targetTypeFuture: targetTypeFuture);

  /// Reactive lines for the active secondary (translation) transcript.
  ///
  /// See [watchPrimaryLines] for [targetTypeFuture].
  Stream<List<TranscriptLine>> watchSecondaryLines(
    String mediaId, {
    Future<String?>? targetTypeFuture,
  }) =>
      _watchLines(mediaId, primary: false, targetTypeFuture: targetTypeFuture);

  Future<TranscriptRow?> primaryTranscriptRowForMedia(String mediaId) =>
      _primaryTranscriptRowForMedia(mediaId);

  /// Reactive sorted track list for [mediaId].
  ///
  /// See [watchPrimaryLines] for [targetTypeFuture].
  Stream<List<TranscriptTrack>> watchTracks(
    String mediaId, {
    Future<String?>? targetTypeFuture,
  }) => _watchTracks(mediaId, targetTypeFuture: targetTypeFuture);

  /// All transcript rows for [mediaId] in the pick-first order (official >
  /// auto > ai > user, then earliest createdAt), or an empty list when the
  /// media id cannot be resolved.
  Future<List<TranscriptRow>> transcriptRowsForMedia(String mediaId) =>
      _transcriptRowsForMedia(mediaId);

  /// Orchestrates transcript resolution when media is opened.
  ///
  /// 1. Ensures a primary transcript when tracks exist.
  /// 2. Imports adjacent sidecar `.srt` / `.vtt` for local files.
  /// 3. Optionally fetches cloud / YouTube transcripts when [fetchCloud].
  ///
  /// [nativeLanguage] / [learningLanguage] are forwarded to the YouTube
  /// branch so the post-fetch primary picker can prefer tracks matching the
  /// video's content language first, then the user's learning language,
  /// then fall back to source priority.
  Future<TranscriptResolveResult> resolveOnOpen(
    String mediaId, {
    bool forceCloud = false,
    bool fetchCloud = true,
    bool bypassCache = false,
    bool preferVideoLanguagePrimary = false,
    String? nativeLanguage,
    String? learningLanguage,
  }) => _resolveOnOpen(
    mediaId,
    forceCloud: forceCloud,
    fetchCloud: fetchCloud,
    bypassCache: bypassCache,
    preferVideoLanguagePrimary: preferVideoLanguagePrimary,
    nativeLanguage: nativeLanguage,
    learningLanguage: learningLanguage,
  );

  /// Fetches transcripts from the Enjoy API and upserts them locally.
  ///
  /// When [force] is false, skips if this target was already fetched once
  /// ([TranscriptFetchStates]). On success, marks fetch state. Errors are
  /// logged and persisted as `error` when possible.
  Future<TranscriptCloudFetchResult> fetchCloudTranscripts(
    String mediaId, {
    bool force = false,
    bool bypassCache = false,
    bool preferVideoLanguagePrimary = false,
    String? nativeLanguage,
    String? learningLanguage,
  }) => _fetchCloudTranscripts(
    mediaId,
    force: force,
    bypassCache: bypassCache,
    preferVideoLanguagePrimary: preferVideoLanguagePrimary,
    nativeLanguage: nativeLanguage,
    learningLanguage: learningLanguage,
  );

  /// Whether the on-open cloud fetch is allowed to skip for [mediaId] (it
  /// was previously fetched without erroring).
  ///
  /// The single owner of the skip-once-fetched predicate (issue #718). The
  /// drain also uses this internally; the controller asks the repo instead
  /// of repeating the `getForTarget` DAO round-trip and the
  /// `lastStatus != 'error'` rule.
  Future<bool> isCloudFetchSkippable(String mediaId) =>
      _isCloudFetchSkippable(mediaId);

  /// The persisted fetch-state row (used by the controller to hydrate UI
  /// status without re-deriving the predicate).
  Future<TranscriptFetchStateRow?> readCloudFetchState(String mediaId) =>
      _readCloudFetchState(mediaId);

  /// Persists a generated `source: 'ai'` transcript for [mediaId] +
  /// [language] using a deterministic row id so re-generation upserts
  /// in place (SC-004 / FR-010).
  ///
  /// When [activateAsPrimary] is true (default), the new track is set
  /// as the session primary (FR-021). The prior `label` is preserved
  /// across re-generations so the user keeps a familiar name (FR-022).
  /// Returns the row id, or null when the media id cannot be resolved.
  Future<String?> upsertAsrGeneratedTrack({
    required String mediaId,
    required String language,
    required List<TranscriptLine> lines,
    String? label,
    bool activateAsPrimary = true,
  }) => _upsertAsrGeneratedTrack(
    mediaId: mediaId,
    language: language,
    lines: lines,
    label: label,
    activateAsPrimary: activateAsPrimary,
  );

  Future<void> setActiveTranscript(String mediaId, String transcriptId) =>
      _setActiveTranscript(mediaId, transcriptId);

  Future<void> setSecondaryTranscript(String mediaId, String? transcriptId) =>
      _setSecondaryTranscript(mediaId, transcriptId);

  Future<void> deleteTranscript(String transcriptId) =>
      _deleteTranscript(transcriptId);

  Future<TranscriptRow?> transcriptRowById(String transcriptId) =>
      _transcriptRowById(transcriptId);

  /// Metadata plus decoded lines for [transcriptId], reading `timeline_json`
  /// only when the revision-keyed memo misses.
  Future<TranscriptContent?> contentById(String transcriptId) =>
      _contentById(transcriptId);

  /// Replaces [timelineJson] on an existing primary row in place.
  ///
  /// Preserves id, source, language, label, and target. Returns false when
  /// the row is missing.
  Future<bool> replaceTimeline({
    required String transcriptId,
    required List<TranscriptLine> lines,
  }) => _replaceTimeline(transcriptId: transcriptId, lines: lines);

  /// Imports a user-supplied subtitle file (`.srt` / `.vtt` / `.ass` / `.ssa`)
  /// as a `source: user` track, detecting UTF-8, UTF-16, or GBK/GB18030 bytes.
  Future<void> importSubtitle({
    required String mediaId,
    required XFile file,
    required String language,
    String? label,
  }) => _importSubtitle(
    mediaId: mediaId,
    file: file,
    language: language,
    label: label,
  );

  /// Persists pre-parsed primary (practice) lines and optional secondary
  /// (translation) lines as separate `source: user` tracks.
  Future<void> importSubtitleLines({
    required String mediaId,
    required List<TranscriptLine> primaryLines,
    required String primaryLanguage,
    String? primaryLabel,
    List<TranscriptLine>? secondaryLines,
    String? secondaryLanguage,
    String? secondaryLabel,
    bool overrideActiveTracks = true,
  }) => _importSubtitleLines(
    mediaId: mediaId,
    primaryLines: primaryLines,
    primaryLanguage: primaryLanguage,
    primaryLabel: primaryLabel,
    secondaryLines: secondaryLines,
    secondaryLanguage: secondaryLanguage,
    secondaryLabel: secondaryLabel,
    overrideActiveTracks: overrideActiveTracks,
  );

  /// Imports adjacent sidecars and, for local videos with no tracks yet,
  /// auto-extracts text subtitle streams embedded in the container.
  Future<int> autoDetectLocalSubtitlesIfMissing(
    String mediaId, {
    String? nativeLanguage,
    String? learningLanguage,
  }) => _autoDetectLocalSubtitlesIfMissing(
    mediaId,
    nativeLanguage: nativeLanguage,
    learningLanguage: learningLanguage,
  );

  /// Extracts embedded subtitle streams via ffmpeg; stored as `source: user`.
  ///
  /// Returns the number of new/updated transcript rows written.
  ///
  /// [playerSubtitleTracks] may be empty: subtitle streams are then discovered
  /// via `ffmpeg -i` (see [EmbeddedSubtitleService.extractTracks]).
  Future<int> extractEmbeddedTracks({
    required String mediaId,
    required String sourceUri,
    List<mk.SubtitleTrack> playerSubtitleTracks = const [],
  }) => _extractEmbeddedTracks(
    mediaId: mediaId,
    sourceUri: sourceUri,
    playerSubtitleTracks: playerSubtitleTracks,
  );

  /// Ensures a durable `source: ai` track exists with a timing skeleton for
  /// auto-translate. Returns the track id, or null when the target is unknown.
  ///
  /// When a non-stale AI track already exists for the same primary, its
  /// translated texts are **preserved** (no rewrite). Stale tracks are rebuilt
  /// as an empty skeleton so mismatched bilingual pairs are never shown.
  Future<String?> ensureAutoTranslateTrack({
    required String mediaId,
    required String primaryTranscriptId,
    required String targetLanguage,
    required List<TranscriptLine> primaryLines,
  }) => _ensureAutoTranslateTrack(
    mediaId: mediaId,
    primaryTranscriptId: primaryTranscriptId,
    targetLanguage: targetLanguage,
    primaryLines: primaryLines,
  );

  /// Buffers one translated line for the AI track timeline.
  ///
  /// The buffer is flushed by [flushAutoTranslateWrites] after
  /// [kAutoTranslateFlushInterval], so a burst of translated lines rewrites
  /// the row once instead of per line (issue #810 D1). Reads via
  /// [linesForRow] see the buffered line immediately.
  Future<void> updateAutoTranslateLineText({
    required String aiTranscriptId,
    required int lineIndex,
    required String text,
    String? sourceKey,
  }) => _updateAutoTranslateLineText(
    aiTranscriptId: aiTranscriptId,
    lineIndex: lineIndex,
    text: text,
    sourceKey: sourceKey,
  );

  /// Persists every buffered auto-translate line now (screen exit, track
  /// close, or an explicit drain point).
  Future<void> flushAutoTranslateWrites() => _flushAutoTranslateWrites();

  /// Whether the AI track is out of sync with the current primary transcript.
  bool isAutoTranslateTrackStale({
    required String? aiReferenceId,
    required String primaryId,
    required List<TranscriptLine> primaryLines,
    required List<TranscriptLine> aiLines,
  }) => _isAutoTranslateTrackStale(
    aiReferenceId: aiReferenceId,
    primaryId: primaryId,
    primaryLines: primaryLines,
    aiLines: aiLines,
  );
}
