/// Craft card export flows: saving a card to the library with enriched
/// word-aligned timeline and exporting/sharing its cached MP3.
library;

import 'dart:typed_data';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/platform/file_share_export.dart';
import 'package:enjoy_player/data/files/bounded_disk_cache.dart';
import 'package:enjoy_player/data/subtitle/transcript_timeline_codec.dart';
import 'package:enjoy_player/features/craft/application/craft_failure_mapper.dart';
import 'package:enjoy_player/features/craft/application/craft_session_env.dart';
import 'package:enjoy_player/features/craft/application/craft_timeline_enricher.dart';
import 'package:enjoy_player/features/craft/data/craft_library_repository.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_sentence_splitter.dart';
import 'package:enjoy_player/features/craft/domain/word_boundary_segmenter.dart';

final _log = logNamed('craft.entries');

typedef CraftEnsureEntryAudioLeaseFn =
    Future<(CraftEntryModel entry, CachedFileLease lease)?> Function(
      CraftEntryModel entry, {
      CraftVariant? variant,
      required double speed,
      String? selectedVoiceId,
      String? defaultVoiceId,
    });

typedef CraftSaveOrShareFileFn =
    Future<FileShareOutcome> Function({
      required String sourcePath,
      required String fileName,
      required String mimeType,
      String? dialogTitle,
    });

final class CraftEntryExportService {
  CraftEntryExportService({
    required this.env,
    required this._ensureEntryAudioLease,
    required this._readTimelineEnricher,
    required this._readLibraryRepository,
    required this._readSaveOrShareFile,
  });

  final CraftSessionEnv env;
  final CraftEnsureEntryAudioLeaseFn _ensureEntryAudioLease;
  final CraftTimelineEnricher Function() _readTimelineEnricher;
  final CraftLibraryRepository Function() _readLibraryRepository;
  final CraftSaveOrShareFileFn Function() _readSaveOrShareFile;

  Future<String?> saveEntryToLibrary(
    CraftEntryModel entry, {
    required String? selectedVoiceId,
    required String? defaultVoiceId,
  }) async {
    final userId = env.currentUserId;
    if (userId == null) {
      env.patchState(
        (state) => state.copyWith(failure: const CraftSignInRequiredFailure()),
      );
      return null;
    }
    final currentSession = env.guard(userId);
    CachedFileLease? lease;
    try {
      final audioResult = await _ensureEntryAudioLease(
        entry,
        variant: entry.activeVariant,
        speed: kCraftNormalSpeed,
        selectedVoiceId: selectedVoiceId,
        defaultVoiceId: defaultVoiceId,
      );
      if (audioResult == null) return null;
      final (resolvedEntry, resolvedLease) = audioResult;
      lease = resolvedLease;
      if (!currentSession()) {
        return null;
      }
      final activeText = resolvedEntry.activeText;
      if (activeText.trim().isEmpty) return null;
      final audioBytes = await resolvedLease.file.readAsBytes();
      await resolvedLease.release();
      if (audioBytes.isEmpty || !currentSession()) {
        return null;
      }
      final desiredVoice =
          resolvedEntry.voice ?? selectedVoiceId ?? defaultVoiceId;
      final primaryTimelineJson = await _buildEnrichedCardTimeline(
        entry: resolvedEntry,
        activeText: activeText,
        audioBytes: audioBytes,
        desiredVoice: desiredVoice,
      );
      if (!currentSession()) return null;
      return await _readLibraryRepository().importCraftedFromText(
        audioBytes: audioBytes,
        audioFormat: 'mp3',
        learningLanguage: resolvedEntry.targetLanguage,
        text: resolvedEntry.sourceText,
        normalizedText: activeText,
        primaryTimelineJson: primaryTimelineJson,
        voice: resolvedEntry.voice ?? selectedVoiceId,
        sourceFlag: 'craft-card',
        signedInUserId: userId,
      );
    } on Object catch (e, st) {
      _log.warning('saveEntryToLibrary failed: $e', e, st);
      if (currentSession()) {
        env.patchState(
          (state) =>
              state.copyWith(failure: mapCraftFailure(e, isVoice: false)),
        );
      }
      return null;
    } finally {
      await lease?.release();
    }
  }

  Future<String?> _buildEnrichedCardTimeline({
    required CraftEntryModel entry,
    required String activeText,
    required Uint8List audioBytes,
    required String? desiredVoice,
  }) async {
    final sentences = splitCraftSentences(activeText);
    if (sentences.isEmpty) return null;
    final meta = entry.resolveAudioVariant(
      variant: entry.activeVariant,
      voiceOverride: desiredVoice,
      speed: kCraftNormalSpeed,
    );
    final initialSegments = _buildInitialCardSegments(
      sentences,
      meta?.durationMs,
    );
    final initialTimelineJson = segmentsToTimelineJson(initialSegments);
    final enriched = await _readTimelineEnricher().enrich(
      timelineJson: initialTimelineJson,
      audioBytes: audioBytes,
      language: entry.targetLanguage,
    );
    if (enriched == null || enriched == initialTimelineJson) return null;
    final lines = tryDecodeTimelineJson(enriched);
    if (lines == null || lines.isEmpty) return null;
    final hasWordTimings = lines.any(
      (line) => line.timeline != null && line.timeline!.isNotEmpty,
    );
    return hasWordTimings ? enriched : null;
  }

  Future<FileShareOutcome> exportEntryAudio(
    CraftEntryModel entry, {
    required String? selectedVoiceId,
    required String? defaultVoiceId,
  }) async {
    final originatingUserId = env.currentUserId;
    final currentSession = env.guard(originatingUserId);
    final audioResult = await _ensureEntryAudioLease(
      entry,
      variant: entry.activeVariant,
      speed: kCraftNormalSpeed,
      selectedVoiceId: selectedVoiceId,
      defaultVoiceId: defaultVoiceId,
    );
    if (audioResult == null) {
      return FileShareOutcome.failed;
    }
    final (resolvedEntry, lease) = audioResult;
    try {
      if (!currentSession()) {
        return FileShareOutcome.failed;
      }
      final fileName = _craftExportFileName(
        resolvedEntry,
        resolvedEntry.activeText,
      );
      return await _readSaveOrShareFile()(
        sourcePath: lease.file.path,
        fileName: fileName,
        mimeType: 'audio/mpeg',
      );
    } on Object catch (e, st) {
      _log.warning('exportEntryAudio failed: $e', e, st);
      return FileShareOutcome.failed;
    } finally {
      await lease.release();
    }
  }
}

final RegExp _craftExportUnsafeChars = RegExp(r'[\\/:*?"<>|\r\n]+');
final RegExp _craftExportEdgeDotsOrSpaces = RegExp(r'^[.\s]+|[.\s]+$');

List<TranscriptSegment> _buildInitialCardSegments(
  List<String> sentences,
  int? totalDurationMs,
) {
  if (totalDurationMs == null || totalDurationMs <= 0) {
    return [
      for (final sentence in sentences)
        TranscriptSegment(text: sentence, startMs: 0, durationMs: 0),
    ];
  }
  final totalChars = sentences.fold<int>(0, (sum, s) => sum + s.length);
  final segments = <TranscriptSegment>[];
  var cursorMs = 0;
  for (var i = 0; i < sentences.length; i++) {
    final sentence = sentences[i];
    final isLast = i == sentences.length - 1;
    final remainingMs = totalDurationMs - cursorMs;
    final allocatedMs = isLast
        ? (remainingMs > 0 ? remainingMs : 0)
        : (totalChars > 0
              ? ((totalDurationMs * sentence.length) / totalChars).round()
              : (totalDurationMs / sentences.length).round());
    final durationMs = allocatedMs > 0 ? allocatedMs : 0;
    segments.add(
      TranscriptSegment(
        text: sentence,
        startMs: cursorMs,
        durationMs: durationMs,
      ),
    );
    cursorMs += durationMs;
  }
  return segments;
}

String _craftExportFileName(CraftEntryModel entry, String activeText) {
  final cleaned = activeText
      .replaceAll(_craftExportUnsafeChars, ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final truncated = cleaned.length > 40
      ? String.fromCharCodes(cleaned.runes.take(40)).trim()
      : cleaned;
  final fallback = 'craft-${entry.id}'.replaceAll(_craftExportUnsafeChars, '-');
  final prefix = truncated.isEmpty ? fallback : truncated;
  final safePrefix = prefix
      .replaceAll(_craftExportUnsafeChars, '-')
      .replaceAll(_craftExportEdgeDotsOrSpaces, '');
  return '${safePrefix.isEmpty ? 'craft-audio' : safePrefix}.mp3';
}
