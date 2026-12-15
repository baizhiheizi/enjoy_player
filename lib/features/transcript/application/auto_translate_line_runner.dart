/// Per-line translation execution and retry handling for auto-translate.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../../core/errors/app_failure.dart';
import '../../../data/subtitle/subtitle_markup_parser.dart';
import '../../../data/subtitle/transcript_line.dart';
import '../../ai/application/ai_services.dart';
import '../domain/auto_translate.dart';
import 'active_transcript_provider.dart';
import 'auto_translate_line_queue.dart';
import 'transcript_repository_provider.dart';

class AutoTranslateLineRunner {
  AutoTranslateLineRunner({
    required this.ref,
    required this.mediaId,
    required this.repo,
    required this.queue,
    required this.log,
    required this.getState,
    required this.setState,
    required this.block,
    required this.enqueueWaiting,
  });

  final Ref ref;
  final String mediaId;
  final TranscriptRepository Function() repo;
  final AutoTranslateLineQueue queue;
  final Logger log;
  final AutoTranslateUiState Function() getState;
  final void Function(AutoTranslateUiState next) setState;
  final void Function(
    AutoTranslateBlockReason reason, {
    CreditsFailure? creditsFailure,
  })
  block;
  final void Function(int lineIndex, {bool preferFront}) enqueueWaiting;

  ({
    String primaryId,
    String aiId,
    String? aiReferenceId,
    List<TranscriptLine> primaryLines,
    List<TranscriptLine> aiLines,
  })?
  _verifiedNonStalePair;

  Future<void> retranslateLine(int lineIndex) async {
    final current = getState();
    final aiId = current.aiTranscriptId;
    final primaryId = current.primaryTranscriptId;
    if (aiId == null || primaryId == null) return;
    if (lineIndex < 0) return;
    if (current.status != AutoTranslateStatus.active) return;

    final repository = repo();
    final primary = await repository.contentById(primaryId);
    if (primary == null) return;
    final primaryLines = primary.lines;
    if (lineIndex >= primaryLines.length) return;

    await repository.updateAutoTranslateLineText(
      aiTranscriptId: aiId,
      lineIndex: lineIndex,
      text: '',
    );
    if (!ref.mounted) return;

    final latest = getState();
    final nextFailed = Set<int>.from(latest.failedLineIndexes)
      ..remove(lineIndex);
    queue.removeWaiting(lineIndex);
    queue.markForceRefresh(lineIndex);
    setState(latest.copyWith(failedLineIndexes: nextFailed));

    if (queue.isInFlight(lineIndex)) return;
    if (!queue.hasFreeSlot) {
      enqueueWaiting(lineIndex, preferFront: true);
      return;
    }
    unawaited(translateLine(lineIndex, forceRefresh: true));
  }

  Future<void> translateLine(
    int lineIndex, {
    required bool forceRefresh,
  }) async {
    final initial = getState();
    final aiId = initial.aiTranscriptId;
    final primaryId = initial.primaryTranscriptId;
    final targetLang = initial.targetLanguage;
    if (aiId == null || primaryId == null || targetLang == null) return;

    queue.markInFlight(lineIndex);
    try {
      for (
        var attempt = 1;
        attempt <= kAutoTranslateMaxLineAttempts;
        attempt++
      ) {
        if (!ref.mounted) return;
        if (getState().status != AutoTranslateStatus.active) return;
        final secondaryNow = ref
            .read(secondaryTranscriptIdProvider(mediaId))
            .value;
        if (secondaryNow != null && secondaryNow != aiId) return;

        final repository = repo();
        final (primary, ai) = await (
          repository.contentById(primaryId),
          repository.contentById(aiId),
        ).wait;
        if (primary == null || ai == null) return;
        final primaryLines = primary.lines;
        if (lineIndex >= primaryLines.length) return;

        final aiLines = ai.lines;
        final cachedPair = _verifiedNonStalePair;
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
            _verifiedNonStalePair = null;
            if (!ref.mounted) return;
            block(AutoTranslateBlockReason.stalePrimary);
            return;
          }
          _verifiedNonStalePair = (
            primaryId: primaryId,
            aiId: aiId,
            aiReferenceId: ai.referenceId,
            primaryLines: primaryLines,
            aiLines: aiLines,
          );
        }

        final sourceLang = primary.language;
        final primaryLine = primaryLines[lineIndex];
        final plain = plainTextFromSubtitleMarkup(primaryLine.text).trim();
        if (plain.isEmpty) {
          return;
        }

        final sourceKey = autoTranslateSourceKey(
          primaryText: primaryLine.text,
          sourceLanguage: sourceLang,
          targetLanguage: targetLang,
        );

        final useForce = forceRefresh || queue.consumeForceRefresh(lineIndex);
        if (!useForce) {
          final existing = resolveAutoTranslateSecondaryText(
            primaryLines: primaryLines,
            aiLines: aiLines,
            lineIndex: lineIndex,
            sourceLanguage: sourceLang,
            targetLanguage: targetLang,
          );
          if (existing != null) return;

          final reused = findCachedAutoTranslateText(
            aiLines: aiLines,
            key: sourceKey,
          );
          if (reused != null) {
            await repository.updateAutoTranslateLineText(
              aiTranscriptId: aiId,
              lineIndex: lineIndex,
              text: reused,
              sourceKey: sourceKey,
            );
            return;
          }
        }

        try {
          final result = await ref
              .read(translationServiceProvider)
              .translate(
                text: plain,
                sourceLanguage: sourceLang,
                targetLanguage: targetLang,
                forceRefresh: useForce,
              );

          if (!ref.mounted) return;
          final secondaryAfter = ref
              .read(secondaryTranscriptIdProvider(mediaId))
              .value;
          if (secondaryAfter != null && secondaryAfter != aiId) return;

          await repository.updateAutoTranslateLineText(
            aiTranscriptId: aiId,
            lineIndex: lineIndex,
            text: result.translatedText,
            sourceKey: sourceKey,
          );
          return;
        } on AuthFailure {
          if (!ref.mounted) return;
          block(AutoTranslateBlockReason.auth);
          return;
        } on CreditsFailure catch (failure) {
          if (!ref.mounted) return;
          block(AutoTranslateBlockReason.credits, creditsFailure: failure);
          return;
        } catch (e, st) {
          if (attempt >= kAutoTranslateMaxLineAttempts) {
            log.warning(
              'auto-translate line $lineIndex failed after '
              '$kAutoTranslateMaxLineAttempts attempts: $e',
            );
            if (!ref.mounted) return;
            final latest = getState();
            final nextFailed = Set<int>.from(latest.failedLineIndexes)
              ..add(lineIndex);
            setState(latest.copyWith(failedLineIndexes: nextFailed));
            return;
          }
          log.warning(
            'auto-translate line $lineIndex attempt $attempt failed, retrying: $e',
          );
          log.fine('auto-translate line $lineIndex stack', e, st);
        }
      }
    } finally {
      queue.releaseInFlight(lineIndex);
      if (ref.mounted) {
        queue.drain();
      }
    }
  }
}
