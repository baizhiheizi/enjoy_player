/// Track preparation, hydration, rebinding, cache reuse, attempt execution,
/// and verified pair caching for `AutoTranslateCtrl`.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import 'package:enjoy_player/core/analytics/analytics_events.dart';
import 'package:enjoy_player/core/analytics/analytics_provider.dart';
import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/ai/application/ai_services.dart';
import 'package:enjoy_player/features/transcript/data/transcript_repository.dart';
import 'package:enjoy_player/features/transcript/domain/auto_translate.dart';

class AutoTranslateVerifiedPair {
  const AutoTranslateVerifiedPair({
    required this.sourceLanguage,
    required this.primaryLines,
    required this.aiLines,
  });

  final String sourceLanguage;
  final List<TranscriptLine> primaryLines;
  final List<TranscriptLine> aiLines;
}

class AutoTranslateLineAttempt {
  const AutoTranslateLineAttempt({
    required this.repository,
    required this.aiId,
    required this.lineIndex,
    required this.attempt,
    required this.plainText,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.sourceKey,
    required this.forceRefresh,
  });

  final TranscriptRepository repository;
  final String aiId;
  final int lineIndex;
  final int attempt;
  final String plainText;
  final String sourceLanguage;
  final String targetLanguage;
  final String sourceKey;
  final bool forceRefresh;
}

class AutoTranslatePairCache {
  ({
    String primaryId,
    String aiId,
    String? aiReferenceId,
    List<TranscriptLine> primaryLines,
    List<TranscriptLine> aiLines,
  })?
  _cached;

  void invalidate() => _cached = null;

  Future<({AutoTranslateVerifiedPair? pair, bool stale})> loadVerified({
    required TranscriptRepository repository,
    required String primaryId,
    required String aiId,
    required int lineIndex,
  }) async {
    final (primary, ai) = await (
      repository.contentById(primaryId),
      repository.contentById(aiId),
    ).wait;
    if (primary == null || ai == null) {
      return (pair: null, stale: false);
    }
    final primaryLines = primary.lines;
    if (lineIndex >= primaryLines.length) {
      return (pair: null, stale: false);
    }

    final aiLines = ai.lines;
    final cachedPair = _cached;
    final alreadyVerified =
        cachedPair != null &&
        cachedPair.primaryId == primaryId &&
        cachedPair.aiId == aiId &&
        cachedPair.aiReferenceId == ai.referenceId &&
        identical(cachedPair.primaryLines, primaryLines) &&
        identical(cachedPair.aiLines, aiLines);
    if (!alreadyVerified) {
      if (repository.isAutoTranslateTrackStale(
        aiReferenceId: ai.referenceId,
        primaryId: primaryId,
        primaryLines: primaryLines,
        aiLines: aiLines,
      )) {
        _cached = null;
        return (pair: null, stale: true);
      }
      _cached = (
        primaryId: primaryId,
        aiId: aiId,
        aiReferenceId: ai.referenceId,
        primaryLines: primaryLines,
        aiLines: aiLines,
      );
    }

    return (
      pair: AutoTranslateVerifiedPair(
        sourceLanguage: primary.language,
        primaryLines: primaryLines,
        aiLines: aiLines,
      ),
      stale: false,
    );
  }
}

class AutoTranslateTrackSelection {
  const AutoTranslateTrackSelection({
    this.blockReason,
    this.aiId,
    this.primaryId,
    this.sourceLanguage,
    this.primaryLineCount = 0,
  });

  final AutoTranslateBlockReason? blockReason;
  final String? aiId;
  final String? primaryId;
  final String? sourceLanguage;
  final int primaryLineCount;
}

sealed class AutoTranslateAttemptOutcome {
  const AutoTranslateAttemptOutcome();
}

final class AutoTranslateAttemptDone extends AutoTranslateAttemptOutcome {
  const AutoTranslateAttemptDone();
}

final class AutoTranslateAttemptRetry extends AutoTranslateAttemptOutcome {
  const AutoTranslateAttemptRetry();
}

final class AutoTranslateAttemptAuthFailed extends AutoTranslateAttemptOutcome {
  const AutoTranslateAttemptAuthFailed();
}

final class AutoTranslateAttemptCreditsFailed
    extends AutoTranslateAttemptOutcome {
  const AutoTranslateAttemptCreditsFailed(this.failure);

  final CreditsFailure failure;
}

final class AutoTranslateAttemptExhausted extends AutoTranslateAttemptOutcome {
  const AutoTranslateAttemptExhausted();
}

Future<
  ({
    String aiId,
    String? primaryId,
    String? sourceLanguage,
    String targetLanguage,
  })?
>
hydrateAiSecondaryTrack({
  required TranscriptRepository repository,
  required String secondaryId,
  required String? Function() readPrimaryId,
  required bool Function() isStale,
}) async {
  final row = await repository.transcriptRowById(secondaryId);
  if (isStale()) return null;
  if (row == null || row.source != 'ai') return null;

  final primaryId = readPrimaryId();
  String? sourceLanguage;
  if (primaryId != null) {
    final primaryRow = await repository.transcriptRowById(primaryId);
    sourceLanguage = primaryRow?.language;
  }
  if (isStale()) return null;
  return (
    aiId: row.id,
    primaryId: primaryId,
    sourceLanguage: sourceLanguage,
    targetLanguage: row.language,
  );
}

Future<AutoTranslateTrackSelection> prepareAutoTranslateTrack({
  required TranscriptRepository repository,
  required String mediaId,
  required String targetLanguage,
}) async {
  final primaryRow = await repository.primaryTranscriptRowForMedia(mediaId);
  if (primaryRow == null) {
    return const AutoTranslateTrackSelection(
      blockReason: AutoTranslateBlockReason.noPrimary,
    );
  }

  final primaryLines = repository.linesForRow(primaryRow);
  if (primaryLines.isEmpty) {
    return const AutoTranslateTrackSelection(
      blockReason: AutoTranslateBlockReason.noPrimary,
    );
  }

  final sourceBase = workerLanguageBase(primaryRow.language);
  final targetBase = workerLanguageBase(targetLanguage);
  if (sourceBase == targetBase) {
    return const AutoTranslateTrackSelection(
      blockReason: AutoTranslateBlockReason.sameLanguage,
    );
  }

  final aiId = await repository.ensureAutoTranslateTrack(
    mediaId: mediaId,
    primaryTranscriptId: primaryRow.id,
    targetLanguage: targetLanguage,
    primaryLines: primaryLines,
  );
  if (aiId == null) {
    return const AutoTranslateTrackSelection(
      blockReason: AutoTranslateBlockReason.noPrimary,
    );
  }

  await repository.setSecondaryTranscript(mediaId, aiId);
  return AutoTranslateTrackSelection(
    aiId: aiId,
    primaryId: primaryRow.id,
    sourceLanguage: primaryRow.language,
    primaryLineCount: primaryLines.length,
  );
}

Future<({String primaryId, String sourceLanguage})?>
rebindAutoTranslatePrimary({
  required TranscriptRepository repository,
  required String mediaId,
  required String aiId,
  required String targetLanguage,
}) async {
  final primaryRow = await repository.primaryTranscriptRowForMedia(mediaId);
  if (primaryRow == null) return null;

  final primaryLines = repository.linesForRow(primaryRow);
  await repository.ensureAutoTranslateTrack(
    mediaId: mediaId,
    primaryTranscriptId: primaryRow.id,
    targetLanguage: targetLanguage,
    primaryLines: primaryLines,
  );
  await repository.setSecondaryTranscript(mediaId, aiId);
  return (primaryId: primaryRow.id, sourceLanguage: primaryRow.language);
}

Future<bool> clearAutoTranslateLineForRetranslate({
  required TranscriptRepository repository,
  required String primaryId,
  required String aiId,
  required int lineIndex,
}) async {
  final primary = await repository.contentById(primaryId);
  if (primary == null || lineIndex >= primary.lines.length) return false;
  await repository.updateAutoTranslateLineText(
    aiTranscriptId: aiId,
    lineIndex: lineIndex,
    text: '',
  );
  return true;
}

Future<bool> tryReuseAutoTranslateLine({
  required TranscriptRepository repository,
  required AutoTranslateVerifiedPair pair,
  required String aiId,
  required int lineIndex,
  required String targetLanguage,
  required String sourceKey,
}) async {
  final existing = resolveAutoTranslateSecondaryText(
    primaryLines: pair.primaryLines,
    aiLines: pair.aiLines,
    lineIndex: lineIndex,
    sourceLanguage: pair.sourceLanguage,
    targetLanguage: targetLanguage,
  );
  if (existing != null) return true;

  final reused = findCachedAutoTranslateText(
    aiLines: pair.aiLines,
    key: sourceKey,
  );
  if (reused != null) {
    await repository.updateAutoTranslateLineText(
      aiTranscriptId: aiId,
      lineIndex: lineIndex,
      text: reused,
      sourceKey: sourceKey,
    );
    return true;
  }
  return false;
}

Future<AutoTranslateAttemptOutcome> runAutoTranslateAttempt({
  required Ref ref,
  required AutoTranslateLineAttempt req,
  required bool Function() isSecondarySwitched,
  required Logger log,
}) async {
  try {
    final result = await ref
        .read(translationServiceProvider)
        .translate(
          text: req.plainText,
          sourceLanguage: req.sourceLanguage,
          targetLanguage: req.targetLanguage,
          forceRefresh: req.forceRefresh,
        );

    if (!ref.mounted || isSecondarySwitched()) {
      return const AutoTranslateAttemptDone();
    }

    await req.repository.updateAutoTranslateLineText(
      aiTranscriptId: req.aiId,
      lineIndex: req.lineIndex,
      text: result.translatedText,
      sourceKey: req.sourceKey,
    );
    return const AutoTranslateAttemptDone();
  } on AuthFailure {
    return const AutoTranslateAttemptAuthFailed();
  } on CreditsFailure catch (failure) {
    return AutoTranslateAttemptCreditsFailed(failure);
  } catch (e, st) {
    if (req.attempt >= kAutoTranslateMaxLineAttempts) {
      log.warning(
        'auto-translate line ${req.lineIndex} failed after '
        '$kAutoTranslateMaxLineAttempts attempts: $e',
      );
      return const AutoTranslateAttemptExhausted();
    }
    log.warning(
      'auto-translate line ${req.lineIndex} attempt ${req.attempt} failed, retrying: $e',
    );
    log.fine('auto-translate line ${req.lineIndex} stack', e, st);
    return const AutoTranslateAttemptRetry();
  }
}

void captureAutoTranslateRequested(Ref ref) {
  ref
      .read(analyticsProvider)
      .capture(
        AnalyticsEvents.translationRequested,
        properties: AnalyticsEvents.translationRequestedProps(
          kind: AnalyticsEvents.kindStandard,
          cacheHit: false,
        ),
      );
}
