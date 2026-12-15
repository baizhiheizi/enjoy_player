/// Track hydration and primary-switch reconciliation for auto-translate.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/analytics/analytics_events.dart';
import '../../../core/analytics/analytics_provider.dart';
import '../../../core/application/app_language_catalog.dart';
import '../../../core/application/app_preferences_provider.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/riverpod/async_value_x.dart';
import '../../auth/application/auth_controller.dart';
import '../../auth/domain/auth_state.dart';
import '../domain/auto_translate.dart';
import 'active_transcript_provider.dart';
import 'auto_translate_line_queue.dart';
import 'transcript_repository_provider.dart';

class AutoTranslateHydrator {
  AutoTranslateHydrator({
    required this.ref,
    required this.mediaId,
    required this.repo,
    required this.queue,
    required this.getState,
    required this.setState,
    required this.block,
    required this.clearInFlightTracking,
  });

  final Ref ref;
  final String mediaId;
  final TranscriptRepository Function() repo;
  final AutoTranslateLineQueue queue;
  final AutoTranslateUiState Function() getState;
  final void Function(AutoTranslateUiState next) setState;
  final void Function(
    AutoTranslateBlockReason reason, {
    CreditsFailure? creditsFailure,
  })
  block;
  final void Function() clearInFlightTracking;

  var _hydrateRunId = 0;

  void bumpRunId() => _hydrateRunId++;

  Future<void> hydrateIfAiSecondaryActive({String? secondaryId}) async {
    final runId = ++_hydrateRunId;
    final id =
        secondaryId ?? ref.read(secondaryTranscriptIdProvider(mediaId)).value;
    if (id == null) return;

    final repository = repo();
    final row = await repository.transcriptRowById(id);
    if (!ref.mounted || runId != _hydrateRunId) return;
    if (row == null || row.source != 'ai') return;

    final primaryId = ref.read(activeTranscriptIdProvider(mediaId)).value;
    String? sourceLanguage;
    if (primaryId != null) {
      final primaryRow = await repository.transcriptRowById(primaryId);
      sourceLanguage = primaryRow?.language;
    }
    if (!ref.mounted || runId != _hydrateRunId) return;
    setState(
      getState().copyWith(
        status: AutoTranslateStatus.active,
        clearBlockReason: true,
        aiTranscriptId: row.id,
        primaryTranscriptId: primaryId,
        sourceLanguage: sourceLanguage,
        targetLanguage: row.language,
      ),
    );
  }

  Future<void> selectAutoTranslate() async {
    final auth = ref.read(authCtrlProvider).valueOrNull;
    if (auth is! AuthSignedIn) {
      block(AutoTranslateBlockReason.signedOut);
      return;
    }

    final native = ref
        .read(appPreferencesCtrlProvider)
        .valueOrNull
        ?.effectiveNativeLanguage;
    if (native == null || native.isEmpty) {
      block(AutoTranslateBlockReason.noPrimary);
      return;
    }

    final repository = repo();
    final primaryRow = await repository.primaryTranscriptRowForMedia(mediaId);
    if (primaryRow == null) {
      block(AutoTranslateBlockReason.noPrimary);
      return;
    }

    final primaryLines = repository.linesForRow(primaryRow);
    if (primaryLines.isEmpty) {
      block(AutoTranslateBlockReason.noPrimary);
      return;
    }

    final sourceBase = workerLanguageBase(primaryRow.language);
    final targetBase = workerLanguageBase(native);
    if (sourceBase == targetBase) {
      block(AutoTranslateBlockReason.sameLanguage);
      return;
    }

    final aiId = await repository.ensureAutoTranslateTrack(
      mediaId: mediaId,
      primaryTranscriptId: primaryRow.id,
      targetLanguage: native,
      primaryLines: primaryLines,
    );
    if (aiId == null) {
      block(AutoTranslateBlockReason.noPrimary);
      return;
    }

    await repository.setSecondaryTranscript(mediaId, aiId);
    if (!ref.mounted) return;

    queue.clearWaiting();
    _hydrateRunId++;
    final current = getState();
    setState(
      current.copyWith(
        status: AutoTranslateStatus.active,
        clearBlockReason: true,
        aiTranscriptId: aiId,
        primaryTranscriptId: primaryRow.id,
        sourceLanguage: primaryRow.language,
        targetLanguage: native,
        failedLineIndexes: current.failedLineIndexes
            .where((i) => i >= 0 && i < primaryLines.length)
            .toSet(),
      ),
    );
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

  Future<void> handlePrimaryChanged() async {
    final current = getState();
    final aiId = current.aiTranscriptId;
    final native = current.targetLanguage;
    if (aiId == null || native == null) return;

    final repository = repo();
    final primaryRow = await repository.primaryTranscriptRowForMedia(mediaId);
    if (primaryRow == null) {
      if (!ref.mounted) return;
      block(AutoTranslateBlockReason.noPrimary);
      return;
    }

    final primaryLines = repository.linesForRow(primaryRow);
    await repository.ensureAutoTranslateTrack(
      mediaId: mediaId,
      primaryTranscriptId: primaryRow.id,
      targetLanguage: native,
      primaryLines: primaryLines,
    );
    await repository.setSecondaryTranscript(mediaId, aiId);
    if (!ref.mounted) return;

    clearInFlightTracking();
    _hydrateRunId++;
    setState(
      getState().copyWith(
        status: AutoTranslateStatus.active,
        clearBlockReason: true,
        primaryTranscriptId: primaryRow.id,
        sourceLanguage: primaryRow.language,
        failedLineIndexes: const {},
      ),
    );
  }
}
